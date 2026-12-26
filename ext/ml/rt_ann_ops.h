#ifndef ALIEN_ML_RT_ANN_OPS_H
#define ALIEN_ML_RT_ANN_OPS_H

#include "rt_common.h"

#if defined(__SSE2__)
#include <immintrin.h>
#endif
#if defined(__SSE4_2__) && defined(__x86_64__)
#include <nmmintrin.h>
#elif defined(__ARM_FEATURE_CRC32)
#include <arm_acle.h>
#endif

/* The SEQ/L16 numeric contract below forbids FMA contraction regardless of the caller's
 * -ffp-contract flag (Clang defaults to "on", GCC's GNU modes to "fast"), so it is pinned
 * off for this header only and restored at its end. */
#if defined(__clang__)
#pragma float_control(push)
#pragma clang fp contract(off)
/* Clang's module-level -ffp-contract=fast (AllowFPOpFusion::Fast in SelectionDAG) overrides
 * `contract(off)`, `#pragma STDC FP_CONTRACT OFF` and `float_control(precise, on)`, and silently
 * fused the kernels below into FMAs, breaking the bit-identical AVX-512 / scalar contract. Strict
 * exception semantics inhibit that fusion, so the contract holds whatever the caller passes. It also
 * stops Clang auto-vectorizing the scalar tails of these headers (measured on this host: +9% on
 * rt_tbe_fwd_one_bag and 2x on rt_ann_t16_raw against Clang without it, both then matching GCC,
 * which the daemon builder prefers and whose own pragma costs nothing). */
#pragma clang fp exceptions(strict)
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

#if defined(__AVX512F__)
/* The AVX-512 paths below are guarded by __AVX512F__ alone, so they must not use AVX-512DQ forms
 * (_mm512_extractf32x8_ps, _mm512_xor_ps): Knights Landing and -mavx512f -mno-avx512dq builds lack
 * them. These AVX-512F equivalents (vextractf64x4, vpxord) move the same bits. */
static inline __m256 rt_ann_hi256_ps(__m512 v) {
    return _mm256_castpd_ps(_mm512_extractf64x4_pd(_mm512_castps_pd(v), 1));
}

static inline __m512 rt_ann_xor512_ps(__m512 a, __m512 b) {
    return _mm512_castsi512_ps(_mm512_xor_si512(_mm512_castps_si512(a), _mm512_castps_si512(b)));
}
#endif

/* -------------------------------------------------------------------------
 * CPU Approximate Nearest Neighbor (ANN) retrieval engine
 *
 * Open-source parallels: FAISS IndexFlat / IndexIVFFlat / IndexIVFPQ /
 * IndexHNSWFlat and hnswlib. Index types:
 *   flat      exact brute force (one list, no coarse quantizer)
 *   ivf_flat  k-means coarse quantizer + inverted lists of raw vectors
 *   ivf_pq    residual product quantization, M x 8-bit codes, ADC lookup
 *             tables, optional exact re-ranking from stored/external vectors
 *   hnsw      hierarchical navigable small world graph (flat storage)
 *
 * Numeric contract (bit-reproducible on every build and thread count):
 *   - SEQ order: a vector distance is one f32 accumulator summed over
 *     j = 0..d-1 in ascending order, without FMA. The AVX-512 kernels keep
 *     this order by vectorizing ACROSS 16 vectors stored in transposed
 *     "T16" blocks (float blk[d][16]); the scalar fallback is identical.
 *     Flat, IVF-Flat, k-means, PQ tables and PQ re-ranking use SEQ order,
 *     so the pure references in lib/ml/ann.aln reproduce them exactly.
 *   - L16 order (HNSW only): 16 strided f32 partial sums then a fixed
 *     pairwise tree, identical in the AVX-512 and scalar paths.
 *   - Internally every metric is minimized: score = squared L2, or -dot
 *     for inner product. NaN scores are mapped to +inf. Ties between equal
 *     scores are broken by the smaller id (or list / centroid index).
 *   - k-means: fixed seed MINSTD partial Fisher-Yates init, fixed iteration
 *     count, centroid sums in f64 in point order, deterministic empty
 *     cluster split. HNSW insertion runs in fixed batches whose searches
 *     read a frozen graph and whose reverse links are applied per target
 *     in insertion order, so the graph does not depend on thread count.
 *   Consequently SET_DETERMINISTIC needs no special ANN mode.
 *
 * Index handles live in a small per-daemon table, independent of the tensor
 * slot table and of epochs, and are generation tagged so a stale or freed
 * handle never names a later index.
 * ------------------------------------------------------------------------- */

#define RT_ANN_MAX_INDEXES 64
#define RT_ANN_HANDLE_SLOT_BITS 6
#define RT_ANN_MAX_D 65536
#define RT_ANN_MAX_NLIST (1 << 20)
#define RT_ANN_MAX_NTOTAL ((int64_t)INT32_MAX - 64)
#define RT_ANN_MAX_K 65536
#define RT_ANN_MAX_EF 65536
/* Ids stay below 2^60 so they round-trip through Alien 61-bit fixnums. */
#define RT_ANN_MAX_ID ((int64_t)(((uint64_t)1 << 60) - 1))
#define RT_ANN_MAX_ITERS 1000
#define RT_ANN_HNSW_MAX_LEVEL 24
#define RT_ANN_HNSW_MAX_M 256
#define RT_ANN_HNSW_MAX_BATCH 4096
#define RT_ANN_PQ_KSUB 256
#define RT_ANN_PQ_MAX_M 256
#define RT_ANN_FILE_HDR 128
#define RT_ANN_SEC_HDR 64
#define RT_ANN_TRAILER 16
#define RT_ANN_FLAT_QTILE 60

#ifndef ALIEN_ML_HAVE_W7_TBE_ANN_LEAVES
#error "ext/ml/rt_ann_ops.h requires -DALIEN_ML_HAVE_W7_TBE_ANN_LEAVES + rt_w7_ann_leaves_{a,b}.o + rt_ann_ops_leaves.o"
#endif

#if defined(__has_feature)
#if __has_feature(memory_sanitizer)
#include <sanitizer/msan_interface.h>
#define RT_W7_ANN_UNPOISON(p, n) __msan_unpoison((p), (size_t)(n))
#endif
#endif
#ifndef RT_W7_ANN_UNPOISON
#define RT_W7_ANN_UNPOISON(p, n) ((void)0)
#endif

typedef struct {
    int64_t nc, id_bytes, main_bytes, old_bytes, raw_bytes;
} W7AnnListPlan;

typedef struct {
    int64_t nc, v_bytes, id_bytes, lv_bytes, l0_bytes, up_off_bytes;
} W7AnnHnswPlan;

typedef struct {
    int64_t qtile, ntile, nblk, b_chunk;
} W7AnnFlatTilePlan;

typedef struct {
    int64_t off_ids, off_vec, off_lev, off_l0, off_lu, off_cent, off_lsiz, off_cbk;
    int64_t off_code, off_raw, max_id, ids_unsorted, total_blocks, up_bytes, vec_bytes, end_off;
} W7AnnLoadPlan;

typedef struct {
    int64_t type, metric, d, nlist, pq_m, pq_nbits, store, hnsw_m, efc, seed, iters;
} W7AnnCreateCfg;

typedef struct {
    int64_t nq, k, nprobe, ef, rerank, cnt, outn, filter_fbits, rr_rows, has_filter, has_rr_src, pad;
} W7AnnSearchCfg;

/* Freestanding Typed Alien-S leaves (ext/ml/kernels/rt_w7_ann_leaves_{a,b}.aln). */
extern int64_t w7_ann_check_finite_f32(const uint8_t *buf, int64_t buf_len, int64_t n);
extern int64_t w7_ann_crc32c_init_tabs(uint8_t *tab, int64_t tab_len);
extern int64_t w7_ann_crc32c_sw_update(int64_t crc_in, const uint8_t *buf, int64_t buf_len,
                                       const uint8_t *tab, int64_t tab_len);
extern int64_t w7_ann_make_handle(int64_t slot, int64_t gen);
extern int64_t w7_ann_decode_handle(int64_t h, uint8_t *out, int64_t out_len);
extern int64_t w7_ann_next_gen(int64_t cur_gen, int64_t seed);
extern int64_t w7_ann_ptr_in_range(int64_t base, int64_t map_len, int64_t p);
extern int64_t w7_ann_splitmix64(int64_t z_in);
extern int64_t w7_ann_emit_sorted(const uint8_t *s, int64_t s_len, const uint8_t *id, int64_t id_len,
                                  int64_t n, int64_t k, int64_t metric,
                                  uint8_t *out_d, int64_t od_len, uint8_t *out_l, int64_t ol_len);
extern int64_t w7_ann_minq_grow_plan(int64_t cur_cap, uint8_t *out, int64_t out_len);
extern int64_t w7_ann_pack_t16_u32(const uint8_t *src, int64_t src_len, uint8_t *dst, int64_t dst_len,
                                   int64_t n, int64_t d);
extern int64_t w7_ann_put_t16_u8_one(const uint8_t *code, int64_t code_len, uint8_t *dst, int64_t dst_len,
                                     int64_t p, int64_t pq_m);
extern int64_t w7_ann_kmeans_init_perm(uint8_t *perm, int64_t perm_len, const uint8_t *x, int64_t x_len,
                                       uint8_t *cent, int64_t cent_len, int64_t n, int64_t d, int64_t k, int64_t seed);
extern int64_t w7_ann_kmeans_build_csr(const uint8_t *assign, int64_t a_len, uint8_t *cnt, int64_t c_len,
                                       uint8_t *off, int64_t o_len, uint8_t *member, int64_t m_len,
                                       int64_t n, int64_t k);
extern int64_t w7_ann_kmeans_find_splits(uint8_t *cnt, int64_t c_len, int64_t k,
                                         uint8_t *heap_scratch, int64_t h_len, uint8_t *out_pairs, int64_t p_len);
extern int64_t w7_ann_ivf_count_assign(const uint8_t *assign, int64_t a_len, uint8_t *cnt, int64_t c_len,
                                       int64_t n, int64_t nlist);
extern int64_t w7_ann_plan_list_reserve(int64_t cur_cap, int64_t need, int64_t d, int64_t idx_type,
                                        int64_t pq_m, int64_t store_raw, int64_t readonly,
                                        uint8_t *out, int64_t out_len);
extern int64_t w7_ann_plan_hnsw_reserve(int64_t cur_cap, int64_t need, int64_t d, int64_t m0,
                                        int64_t readonly, uint8_t *out, int64_t out_len);
extern int64_t w7_ann_plan_hnsw_up(const uint8_t *levels, int64_t lev_len, uint8_t *up_off, int64_t off_len,
                                   int64_t p0, int64_t p1, int64_t cur_cap, int64_t hnsw_m,
                                   uint8_t *out, int64_t out_len);
extern int64_t w7_ann_plan_flat_tile(int64_t nq, int64_t n_vecs, int64_t d, int64_t nthreads,
                                     uint8_t *out, int64_t out_len);
extern int64_t w7_ann_bytes_lists(const uint8_t *lists, int64_t lists_len, int64_t nlist, int64_t d, int64_t pq_m);
extern int64_t w7_ann_bytes_hnsw(int64_t cap, int64_t up_cap, int64_t d, int64_t m, int64_t m0);
extern int64_t w7_ann_validate_ids(const uint8_t *ids_in, int64_t in_len, uint8_t *ids_out, int64_t out_len,
                                   int64_t n, int64_t base, int64_t max_id_in, int64_t prev_id,
                                   int64_t has_prev, uint8_t *out_info, int64_t info_len);
extern int64_t w7_ann_hnsw_sort_levels(const uint8_t *levels, int64_t lev_len, int64_t p0, int64_t p1,
                                       uint8_t *ord, int64_t ord_len, uint8_t *cnt_scratch, int64_t cnt_len);
extern int64_t w7_ann_hnsw_batch_end(int64_t in_graph, int64_t entry, int64_t oi, int64_t nn);
extern int64_t w7_ann_hnsw_collect_edges(const uint32_t *ord, const uint32_t *levels, const uint32_t *link0,
                                         const uint32_t *up, const int64_t *up_off, int64_t up_cap, int64_t b0,
                                         int64_t b1, int64_t m, int64_t top, uint8_t *edges, int64_t e_len);
extern int64_t w7_ann_hnsw_sort_group_edges(uint8_t *edges, int64_t e_len, uint8_t *tmp, int64_t t_len,
                                            uint8_t *gstart, int64_t g_len, uint8_t *hist, int64_t h_len, int64_t ne);
extern int64_t w7_ann_hnsw_link_fast_add(uint8_t *lk, int64_t lk_len, int64_t src, int64_t maxm);
extern int64_t w7_ann_visited_next_tag(uint8_t *visited, int64_t v_len, int64_t cur_tag);
extern int64_t w7_ann_validate_path(const uint8_t *path, int64_t path_len, int64_t max_len);
extern int64_t w7_ann_encode_file_hdr(const uint8_t *cfg, int64_t cfg_len, int64_t ntotal,
                                      int64_t hnsw_max_level, int64_t hnsw_entry, uint8_t *out_hdr, int64_t hdr_len);
extern int64_t w7_ann_encode_sec_hdr(int64_t tag, int64_t payload_len, int64_t cur_off,
                                     uint8_t *out_sec, int64_t sec_len);
extern int64_t w7_ann_encode_trailer(int64_t cur_off, int64_t crc_state, uint8_t *out_tr, int64_t tr_len);
extern int64_t w7_ann_save_calc_hnsw_up(const uint8_t *levels, int64_t lev_len, int64_t n, int64_t hnsw_m);
extern int64_t w7_ann_save_calc_list_blocks(const uint8_t *lists, int64_t lists_len, int64_t nlist);
extern int64_t w7_ann_load_check_hdr(const uint8_t *buf, int64_t buf_len, int64_t calc_crc,
                                     uint8_t *out_hdr, int64_t hdr_len);
extern int64_t w7_ann_load_validate(const uint8_t *buf, int64_t buf_len, const uint8_t *hdr, int64_t hdr_len,
                                    uint8_t *out_plan, int64_t plan_len);
extern int64_t w7_ann_match_verb(const uint8_t *verb, int64_t verb_len);
extern int64_t w7_ann_parse_handle_tok(const uint8_t *tok, int64_t tok_len, uint8_t *out, int64_t out_len);
extern int64_t w7_ann_parse_create_base(const uint8_t *t_tok, int64_t t_len, const uint8_t *m_tok, int64_t m_len,
                                        const uint8_t *d_tok, int64_t d_len, uint8_t *out_cfg, int64_t cfg_len);
extern int64_t w7_ann_parse_create_opt(const uint8_t *tok, int64_t tok_len, uint8_t *cfg, int64_t cfg_len);
extern int64_t w7_ann_finalize_create(const uint8_t *cfg, int64_t cfg_len);
extern int64_t w7_ann_parse_load_opt(const uint8_t *tok, int64_t tok_len, uint8_t *out_mm, int64_t mm_len);
extern int64_t w7_ann_parse_search_opt(const uint8_t *tok, int64_t tok_len, uint8_t *cfg, int64_t cfg_len);
extern int64_t w7_ann_validate_search(int64_t ix_type, int64_t trained, int64_t ntotal, int64_t d,
                                      int64_t nlist, int64_t store_raw, int64_t max_id, uint8_t *cfg, int64_t cfg_len);
extern int64_t w7_ann_validate_train_add(int64_t is_add, int64_t readonly, int64_t d, int64_t n,
                                         uint8_t *out_cnt, int64_t cnt_len);
extern int64_t w7_ann_validate_export(const uint8_t *tok, int64_t tok_len, int64_t trained, int64_t has_cent,
                                      int64_t has_cbk, int64_t nlist, int64_t d, int64_t pq_m, int64_t pq_dsub,
                                      uint8_t *out_cnt, int64_t cnt_len);

enum { RT_ANN_FLAT = 0, RT_ANN_IVF_FLAT = 1, RT_ANN_IVF_PQ = 2, RT_ANN_HNSW = 3 };
enum { RT_ANN_L2 = 0, RT_ANN_IP = 1 };

_Static_assert(sizeof(int) == 4 && sizeof(size_t) == 8 && sizeof(void *) == 8, "W7 ANN ABI widths");
_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 &&
               DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9, "W7 ANN DT values");
_Static_assert(RT_ANN_FLAT == 0 && RT_ANN_IVF_FLAT == 1 && RT_ANN_IVF_PQ == 2 && RT_ANN_HNSW == 3 &&
               RT_ANN_L2 == 0 && RT_ANN_IP == 1 && RT_ANN_MAX_INDEXES == 64 && RT_ANN_HANDLE_SLOT_BITS == 6 &&
               RT_ANN_MAX_D == 65536 && RT_ANN_MAX_NLIST == 1048576 && RT_ANN_MAX_NTOTAL == 2147483583 &&
               ((RT_ANN_MAX_NTOTAL + 15) & ~(int64_t)15) == 2147483584LL &&
               RT_ANN_MAX_K == 65536 && RT_ANN_MAX_EF == 65536 && RT_ANN_MAX_ID == 1152921504606846975LL &&
               RT_ANN_MAX_ITERS == 1000 && RT_ANN_HNSW_MAX_LEVEL == 24 && RT_ANN_HNSW_MAX_M == 256 &&
               RT_ANN_HNSW_MAX_BATCH == 4096 && RT_ANN_PQ_KSUB == 256 && RT_ANN_PQ_MAX_M == 256 &&
               RT_ANN_FILE_HDR == 128 && RT_ANN_SEC_HDR == 64 && RT_ANN_TRAILER == 16 &&
               RT_ANN_FLAT_QTILE == 60, "W7 ANN constants");
_Static_assert(sizeof(W7AnnListPlan) == 40 && offsetof(W7AnnListPlan, nc) == 0 &&
               offsetof(W7AnnListPlan, id_bytes) == 8 && offsetof(W7AnnListPlan, main_bytes) == 16 &&
               offsetof(W7AnnListPlan, old_bytes) == 24 && offsetof(W7AnnListPlan, raw_bytes) == 32,
               "W7AnnListPlan");
_Static_assert(sizeof(W7AnnHnswPlan) == 48 && offsetof(W7AnnHnswPlan, nc) == 0 &&
               offsetof(W7AnnHnswPlan, v_bytes) == 8 && offsetof(W7AnnHnswPlan, id_bytes) == 16 &&
               offsetof(W7AnnHnswPlan, lv_bytes) == 24 && offsetof(W7AnnHnswPlan, l0_bytes) == 32 &&
               offsetof(W7AnnHnswPlan, up_off_bytes) == 40, "W7AnnHnswPlan");
_Static_assert(sizeof(W7AnnFlatTilePlan) == 32 && offsetof(W7AnnFlatTilePlan, qtile) == 0 &&
               offsetof(W7AnnFlatTilePlan, ntile) == 8 && offsetof(W7AnnFlatTilePlan, nblk) == 16 &&
               offsetof(W7AnnFlatTilePlan, b_chunk) == 24, "W7AnnFlatTilePlan");
_Static_assert(sizeof(W7AnnLoadPlan) == 128 && offsetof(W7AnnLoadPlan, off_ids) == 0 &&
               offsetof(W7AnnLoadPlan, off_vec) == 8 && offsetof(W7AnnLoadPlan, off_lev) == 16 &&
               offsetof(W7AnnLoadPlan, off_l0) == 24 && offsetof(W7AnnLoadPlan, off_lu) == 32 &&
               offsetof(W7AnnLoadPlan, off_cent) == 40 && offsetof(W7AnnLoadPlan, off_lsiz) == 48 &&
               offsetof(W7AnnLoadPlan, off_cbk) == 56 && offsetof(W7AnnLoadPlan, off_code) == 64 &&
               offsetof(W7AnnLoadPlan, off_raw) == 72 && offsetof(W7AnnLoadPlan, max_id) == 80 &&
               offsetof(W7AnnLoadPlan, ids_unsorted) == 88 && offsetof(W7AnnLoadPlan, total_blocks) == 96 &&
               offsetof(W7AnnLoadPlan, up_bytes) == 104 && offsetof(W7AnnLoadPlan, vec_bytes) == 112 &&
               offsetof(W7AnnLoadPlan, end_off) == 120, "W7AnnLoadPlan");
_Static_assert(sizeof(W7AnnCreateCfg) == 88 && offsetof(W7AnnCreateCfg, type) == 0 &&
               offsetof(W7AnnCreateCfg, metric) == 8 && offsetof(W7AnnCreateCfg, d) == 16 &&
               offsetof(W7AnnCreateCfg, nlist) == 24 && offsetof(W7AnnCreateCfg, pq_m) == 32 &&
               offsetof(W7AnnCreateCfg, pq_nbits) == 40 && offsetof(W7AnnCreateCfg, store) == 48 &&
               offsetof(W7AnnCreateCfg, hnsw_m) == 56 && offsetof(W7AnnCreateCfg, efc) == 64 &&
               offsetof(W7AnnCreateCfg, seed) == 72 && offsetof(W7AnnCreateCfg, iters) == 80,
               "W7AnnCreateCfg");
_Static_assert(sizeof(W7AnnSearchCfg) == 96 && offsetof(W7AnnSearchCfg, nq) == 0 &&
               offsetof(W7AnnSearchCfg, k) == 8 && offsetof(W7AnnSearchCfg, nprobe) == 16 &&
               offsetof(W7AnnSearchCfg, ef) == 24 && offsetof(W7AnnSearchCfg, rerank) == 32 &&
               offsetof(W7AnnSearchCfg, cnt) == 40 && offsetof(W7AnnSearchCfg, outn) == 48 &&
               offsetof(W7AnnSearchCfg, filter_fbits) == 56 && offsetof(W7AnnSearchCfg, rr_rows) == 64 &&
               offsetof(W7AnnSearchCfg, has_filter) == 72 && offsetof(W7AnnSearchCfg, has_rr_src) == 80 &&
               offsetof(W7AnnSearchCfg, pad) == 88, "W7AnnSearchCfg");

typedef struct {
    int64_t n;      /* live vectors */
    int64_t cap;    /* capacity in vectors (multiple of 16); 0 when borrowed from an mmap */
    float *vec;     /* flat / IVF-Flat: cap/16 T16 blocks of d*16 floats */
    uint8_t *codes; /* IVF-PQ: cap/16 T16 blocks of M*16 bytes */
    float *raw;     /* IVF-PQ store=1: row-major n x d */
    int64_t *ids;
} RtAnnList;

_Static_assert(sizeof(RtAnnList) == 48 && offsetof(RtAnnList, n) == 0 && offsetof(RtAnnList, cap) == 8 &&
               offsetof(RtAnnList, vec) == 16 && offsetof(RtAnnList, codes) == 24 &&
               offsetof(RtAnnList, raw) == 32 && offsetof(RtAnnList, ids) == 40, "RtAnnList");

typedef struct {
    int M, M0, efc;
    int max_level;
    int32_t entry; /* -1 when empty */
    int64_t cap;
    float *vec;    /* row-major cap x d (borrowed when mapped) */
    int64_t *ids;  /* borrowed when mapped */
    int32_t *levels;
    int32_t *link0;  /* cap x (M0 + 1): count then neighbors */
    int32_t *up;     /* upper link rows of M + 1 words, levels[i] rows per node in node order */
    int64_t *up_off; /* cap + 1: first row of each node in up */
    int64_t up_cap;  /* rows allocated in up */
    bool ids_unsorted; /* false while ids strictly increase with position (pos order == id order) */
} RtAnnHnsw;

typedef struct {
    bool in_use;
    uint64_t gen;
    int type, metric;
    int64_t d;
    bool trained, readonly;
    int64_t ntotal;
    int64_t max_id;
    uint64_t seed;
    int iters;
    int64_t nlist;
    float *centroids; /* nlist x d */
    float *cent_t16;  /* ceil(nlist/16) T16 blocks */
    RtAnnList *lists;
    int pq_m, pq_nbits, pq_dsub;
    bool store_raw;
    float *codebooks; /* M x 256 x dsub */
    float *cb_t16;    /* M x 16 T16 blocks of dsub x 16 */
    RtAnnHnsw hnsw;
    void *map_base;
    size_t map_len;
    uint8_t *visited[RT_POOL_MAX_THREADS];
    uint8_t visit_tag[RT_POOL_MAX_THREADS];
    int64_t visited_cap[RT_POOL_MAX_THREADS];
    const void *owner; /* creating in-process context (g_rt_reg_owner), NULL in the daemon */
} RtAnnIndex;

static RtAnnIndex g_rt_ann[RT_ANN_MAX_INDEXES];
static uint64_t g_rt_ann_gen_seed;

static bool rt_ann_err(char *errcode, char *errbuf, size_t errsz, const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

/* The error out-parameters every fallible function ends with. */
#define ANN_ERRS errcode, errbuf, errsz
#define ANN_ERR(c, m) rt_ann_err(ANN_ERRS, (c), (m))

static inline float rt_ann_fix_nan(float s) {
    return (s != s) ? INFINITY : s;
}

/* True when all cnt floats are finite (inputs, trained state and loaded payloads must be). */
static bool rt_ann_check_finite(const float *x, int64_t cnt) {
    return w7_ann_check_finite_f32((const uint8_t *)x, cnt * 4, cnt) == 1;
}

/* -------------------------------------------------------------------------
 * Distance kernels
 * ------------------------------------------------------------------------- */

#if defined(__AVX512F__)
/* Live-lane mask of T16 block `b` of a kernel call covering `live` real vectors from its first block
 * (0xFFFF when the block is full, 0 when it lies entirely past the end). */
static inline __mmask16 rt_ann_blk_mask(int64_t live, int b) {
    int64_t rem = live - (int64_t)b * 16;
    if (rem >= 16) return (__mmask16)0xFFFFu;
    if (rem <= 0) return (__mmask16)0u;
    return (__mmask16)((1u << (unsigned)rem) - 1u);
}

/* Accumulates one dimension of a PARTIALLY live T16 block under live-lane mask `m`.
 * A block holding fewer than 16 real vectors is zero padded, and `q[j] - 0` squared overflows to
 * +inf for a large coordinate (q = 2e20), so the unmasked kernels raised FE_OVERFLOW on lanes whose
 * scores are discarded, killing a daemon that traps FE_INVALID | FE_OVERFLOW. The padding lanes are
 * zeroed first (BOTH operands: Clang 22 lowers a maskz op to an unmasked op plus a blend) and the
 * arithmetic is hardware masked: dead lanes only compute 0 - 0, 0 * 0 and acc + 0. Live lanes are bit-identical to the
 * unmasked kernels, and the dead lanes they leave in `acc` stay +0.0. */
static inline __m512 rt_ann_t16_acc_masked(__m512 acc, __m512 qj, const float *row,
                                           __mmask16 m, int metric) {
#if defined(__clang__)
#pragma clang fp exceptions(strict)
#endif
    __m512 v = _mm512_maskz_loadu_ps(m, row);
    __m512 qm = _mm512_maskz_mov_ps(m, qj);
    if (metric == RT_ANN_L2) {
        __m512 t = _mm512_maskz_sub_ps(m, qm, v);
        return _mm512_mask_add_ps(acc, m, acc, _mm512_maskz_mul_ps(m, t, t));
    }
    return _mm512_mask_add_ps(acc, m, acc, _mm512_maskz_mul_ps(m, qm, v));
}

/* A wholly dead block returns +0 without reading either input. */
static inline __m512 rt_ann_t16_masked_block(const float *q, const float *blk, int64_t d,
                                             __mmask16 m, int metric) {
    __m512 a = _mm512_setzero_ps();
    if (!m) return a;
    for (int64_t j = 0; j < d; ++j) {
        a = rt_ann_t16_acc_masked(a, _mm512_set1_ps(q[j]), blk + j * 16, m, metric);
    }
    return a;
}
#endif

/* One ADC accumulation step over a T16 code block under live-lane mask `m16`: a partly filled block
 * pads with code 0, so an unmasked gather+add summed M copies of lut[m][0] on lanes whose scores the
 * caller discards, overflowing to +inf for a large table entry and raising FE_OVERFLOW. A dead lane
 * keeps its `init` and is never accumulated into; live lanes are bit-identical to the unmasked form. */
#if defined(__AVX512F__)
static inline __m512 rt_ann_adc_step(__m512 acc, __m512i idx, const float *lut_m, __mmask16 m16) {
#if defined(__clang__)
#pragma clang fp exceptions(strict)
#endif
    if (m16 == (__mmask16)0xFFFFu) return _mm512_add_ps(acc, _mm512_i32gather_ps(idx, lut_m, 4));
    return _mm512_mask_add_ps(acc, m16, acc,
                              _mm512_mask_i32gather_ps(_mm512_setzero_ps(), m16, idx, lut_m, 4));
}
#endif

/* Hidden freestanding ABI (rt_ann_ops_leaves.aln). The runtime owns storage;
 * d and db count floats, while the checked append takes byte extents. */
extern float ann_seq_raw(const float *, int64_t, const float *, int64_t, int64_t);
extern int64_t ann_seq_pair(const float *, const float *, const float *, int64_t, int64_t, float *);
extern float ann_l16_score(const float *, int64_t, const float *, int64_t, int64_t);
extern int64_t ann_t16_raw(const float *, const float *, int64_t, int64_t, int64_t, int64_t, float *);
extern int64_t ann_adc16(const uint8_t *, const float *, int64_t, int64_t, float, float *);
extern int64_t ann_append_t16(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t ann_visited_capacity(int64_t, int64_t);
extern int64_t ann_split(float *, const int64_t *, int64_t, int64_t, int64_t);
extern int64_t ann_residual(const float *, const float *, const uint32_t *, float *, int64_t, int64_t, int64_t);

/* Short rows cannot amortize a leaf call. Until Typed Alien-S supports a
 * two-input lane shuffle, interleave products in registers as [a,a,b,b].
 * Duplicate only live lanes, preserving both SEQ order and FP exceptions. */
static inline void rt_ann_seq_pair(const float *q, const float *a, const float *b,
                                   int64_t d, int metric, float *out) {
#if defined(__SSE2__)
    if (d <= 64) {
        __m128 s = _mm_setzero_ps();
        int64_t j = 0;
        for (; j + 4 <= d; j += 4) {
            __m128 v = _mm_loadu_ps(q + j), x = _mm_loadu_ps(a + j), y = _mm_loadu_ps(b + j);
            if (metric == RT_ANN_L2) {
                x = _mm_sub_ps(v, x); y = _mm_sub_ps(v, y);
                x = _mm_mul_ps(x, x); y = _mm_mul_ps(y, y);
            } else {
                x = _mm_mul_ps(v, x); y = _mm_mul_ps(v, y);
            }
            s = _mm_add_ps(s, _mm_shuffle_ps(x, y, 0x00));
            s = _mm_add_ps(s, _mm_shuffle_ps(x, y, 0x55));
            s = _mm_add_ps(s, _mm_shuffle_ps(x, y, 0xaa));
            s = _mm_add_ps(s, _mm_shuffle_ps(x, y, 0xff));
        }
        for (; j < d; ++j) {
            __m128 v = _mm_set1_ps(q[j]), w = _mm_set_ps(b[j], b[j], a[j], a[j]);
            if (metric == RT_ANN_L2) v = w = _mm_sub_ps(v, w);
            s = _mm_add_ps(s, _mm_mul_ps(v, w));
        }
        out[0] = _mm_cvtss_f32(s);
        out[1] = _mm_cvtss_f32(_mm_movehl_ps(s, s));
        return;
    }
#endif
    (void)ann_seq_pair(q, a, b, d, metric, out);
    RT_W7_ANN_UNPOISON(out, 2 * sizeof(float));
}

static inline float rt_ann_raw_to_score(float raw, int metric) {
    return rt_ann_fix_nan(metric == RT_ANN_L2 ? raw : -raw);
}

#if defined(__AVX512F__)
/* Full tiles only. Specialize the metric outside the dimension loop, then unroll the
 * fixed tile axes, never the SEQ dependency along j. Keep mul and add separate. */
static inline __m512 rt_ann_acc512(__m512 a, __m512 q, __m512 v, bool l2) {
    if (l2) {
        __m512 t = _mm512_sub_ps(q, v);
        return _mm512_add_ps(a, _mm512_mul_ps(t, t));
    }
    return _mm512_add_ps(a, _mm512_mul_ps(q, v));
}

/* Callers supply constant (queries, blocks): 1 x {8,16}, 8 x {1,2}, 6 x 4.
 * One load per block and one broadcast per query, with query-major accumulators. */
static inline __attribute__((always_inline)) void
rt_ann_t16_tile(const float *q, int64_t stride, const float *blk, int64_t d,
                int nq, int nb, bool l2, __m512 *a) {
#pragma GCC unroll 24
    for (int i = 0; i < nq * nb; ++i) a[i] = _mm512_setzero_ps();
    for (int64_t j = 0; j < d; ++j) {
        __m512 v[16];
#pragma GCC unroll 16
        for (int b = 0; b < nb; ++b) v[b] = _mm512_loadu_ps(blk + (b * d + j) * 16);
#pragma GCC unroll 8
        for (int r = 0; r < nq; ++r) {
            __m512 w = _mm512_set1_ps(q[r * stride + j]);
#pragma GCC unroll 16
            for (int b = 0; b < nb; ++b) {
                int i = r * nb + b;
                a[i] = rt_ann_acc512(a[i], w, v[b], l2);
            }
        }
    }
}

static inline __attribute__((always_inline)) void
rt_ann_t16_full(const float *q, int64_t stride, const float *blk, int64_t d,
                int nq, int nb, int metric, __m512 *a) {
    if (metric == RT_ANN_L2) rt_ann_t16_tile(q, stride, blk, d, nq, nb, true, a);
    else rt_ann_t16_tile(q, stride, blk, d, nq, nb, false, a);
}

/* The float-output kernels have at most 16 accumulators. */
static inline __attribute__((always_inline)) void
rt_ann_t16_store(const float *q, int64_t stride, const float *blk, int64_t d,
                 int nq, int nb, int metric, float *out) {
    __m512 a[16];
    rt_ann_t16_full(q, stride, blk, d, nq, nb, metric, a);
#pragma GCC unroll 16
    for (int i = 0; i < nq * nb; ++i) _mm512_storeu_ps(out + 16 * i, a[i]);
}
#endif

/* SEQ-order raw distances from q to nb (1..4) consecutive T16 blocks; out[nb*16].
 * `live` counts the real vectors from the first block: lanes past it are zero padding whose
 * arithmetic is masked off (`rt_ann_t16_acc_masked`) and whose `out` slots read +0.0. */
static void rt_ann_t16_raw(const float *q, const float *blk, int64_t d, int nb, int64_t live,
                           int metric, float *out) {
#if defined(__AVX512F__)
    const int64_t bs = d * 16;
    if (nb == 4 && live >= 64) {
        __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
        __m512 a2 = _mm512_setzero_ps(), a3 = _mm512_setzero_ps();
        const float *b0 = blk, *b1 = blk + bs, *b2 = blk + 2 * bs, *b3 = blk + 3 * bs;
        if (metric == RT_ANN_L2) {
            for (int64_t j = 0; j < d; ++j) {
                __m512 qj = _mm512_set1_ps(q[j]);
                __m512 t0 = _mm512_sub_ps(qj, _mm512_loadu_ps(b0 + j * 16));
                __m512 t1 = _mm512_sub_ps(qj, _mm512_loadu_ps(b1 + j * 16));
                __m512 t2 = _mm512_sub_ps(qj, _mm512_loadu_ps(b2 + j * 16));
                __m512 t3 = _mm512_sub_ps(qj, _mm512_loadu_ps(b3 + j * 16));
                a0 = _mm512_add_ps(a0, _mm512_mul_ps(t0, t0));
                a1 = _mm512_add_ps(a1, _mm512_mul_ps(t1, t1));
                a2 = _mm512_add_ps(a2, _mm512_mul_ps(t2, t2));
                a3 = _mm512_add_ps(a3, _mm512_mul_ps(t3, t3));
            }
        } else {
            for (int64_t j = 0; j < d; ++j) {
                __m512 qj = _mm512_set1_ps(q[j]);
                a0 = _mm512_add_ps(a0, _mm512_mul_ps(qj, _mm512_loadu_ps(b0 + j * 16)));
                a1 = _mm512_add_ps(a1, _mm512_mul_ps(qj, _mm512_loadu_ps(b1 + j * 16)));
                a2 = _mm512_add_ps(a2, _mm512_mul_ps(qj, _mm512_loadu_ps(b2 + j * 16)));
                a3 = _mm512_add_ps(a3, _mm512_mul_ps(qj, _mm512_loadu_ps(b3 + j * 16)));
            }
        }
        _mm512_storeu_ps(out, a0);
        _mm512_storeu_ps(out + 16, a1);
        _mm512_storeu_ps(out + 32, a2);
        _mm512_storeu_ps(out + 48, a3);
        return;
    }
    for (int b = 0; b < nb; ++b) {
        const float *bb = blk + (int64_t)b * bs;
        __mmask16 m = rt_ann_blk_mask(live, b);
        __m512 a0 = _mm512_setzero_ps();
        if (m == (__mmask16)0xFFFFu) {
            if (metric == RT_ANN_L2) {
                for (int64_t j = 0; j < d; ++j) {
                    __m512 t0 = _mm512_sub_ps(_mm512_set1_ps(q[j]), _mm512_loadu_ps(bb + j * 16));
                    a0 = _mm512_add_ps(a0, _mm512_mul_ps(t0, t0));
                }
            } else {
                for (int64_t j = 0; j < d; ++j) {
                    a0 = _mm512_add_ps(a0, _mm512_mul_ps(_mm512_set1_ps(q[j]), _mm512_loadu_ps(bb + j * 16)));
                }
            }
        } else if (m != (__mmask16)0u) {
            for (int64_t j = 0; j < d; ++j) {
                a0 = rt_ann_t16_acc_masked(a0, _mm512_set1_ps(q[j]), bb + j * 16, m, metric);
            }
        }
        _mm512_storeu_ps(out + b * 16, a0);
    }
#else
    (void)ann_t16_raw(q, blk, d, nb, live, metric, out);
    RT_W7_ANN_UNPOISON(out, (size_t)nb * 16 * sizeof(float));
#endif
}

#if defined(__AVX512F__)
/* L16 shares q across 1, 2 or 4 neighbors. Both tail operands are zero-filled;
 * the fixed tree reduces 16 -> 8 -> 4 before the batched transpose or scalar finish. */
static inline __attribute__((always_inline)) void
rt_ann_l16_batch(const float *q, const float *const *b, int n, int64_t d, bool l2, __m512 *a) {
    const int64_t end = d & ~(int64_t)15;
#pragma GCC unroll 2
    for (int64_t j = 0; j < end; j += 16) {
        __m512 qv = _mm512_loadu_ps(q + j);
#pragma GCC unroll 4
        for (int r = 0; r < n; ++r) a[r] = rt_ann_acc512(a[r], qv, _mm512_loadu_ps(b[r] + j), l2);
    }
    if (end < d) {
        __mmask16 m = (__mmask16)((1u << (unsigned)(d - end)) - 1u);
        __m512 qv = _mm512_maskz_loadu_ps(m, q + end);
#pragma GCC unroll 4
        for (int r = 0; r < n; ++r) a[r] = rt_ann_acc512(a[r], qv, _mm512_maskz_loadu_ps(m, b[r] + end), l2);
    }
}

static inline __attribute__((always_inline)) void
rt_ann_l16_scores(const float *q, const float *const *b, int n, int64_t d, int metric, float *out) {
    __m512 a[4] = {0};
    __m128 s[4];
    if (metric == RT_ANN_L2) rt_ann_l16_batch(q, b, n, d, true, a);
    else rt_ann_l16_batch(q, b, n, d, false, a);
#pragma GCC unroll 4
    for (int r = 0; r < n; ++r) {
        __m256 s8 = _mm256_add_ps(_mm512_castps512_ps256(a[r]), rt_ann_hi256_ps(a[r]));
        s[r] = _mm_add_ps(_mm256_castps256_ps128(s8), _mm256_extractf128_ps(s8, 1));
    }
    if (n == 4) {
        _MM_TRANSPOSE4_PS(s[0], s[1], s[2], s[3]);
        __m128 raw4 = _mm_add_ps(_mm_add_ps(s[0], s[2]), _mm_add_ps(s[1], s[3]));
        float raw[4];
        _mm_storeu_ps(raw, raw4);
        for (int r = 0; r < 4; ++r) out[r] = rt_ann_raw_to_score(raw[r], metric);
    } else {
        for (int r = 0; r < n; ++r) {
            __m128 s2 = _mm_add_ps(s[r], _mm_movehl_ps(s[r], s[r]));
            __m128 s1 = _mm_add_ss(s2, _mm_shuffle_ps(s2, s2, 1));
            out[r] = rt_ann_raw_to_score(_mm_cvtss_f32(s1), metric);
        }
    }
}
#endif

/* L16-order score (HNSW): lane l sums j = l, l+16, ...; then a fixed pairwise tree. */
static float rt_ann_l16_score(const float *a, const float *b, int64_t d, int metric) {
#if defined(__AVX512F__)
    float score;
    rt_ann_l16_scores(a, &b, 1, d, metric, &score);
    return score;
#else
    return ann_l16_score(a, d, b, d, metric);
#endif
}

static inline void rt_ann_prefetch_vec(const float *v, int64_t d) {
    const char *pv = (const char *)v;
    int64_t bytes = d * (int64_t)sizeof(float);
    if (bytes > 512) bytes = 512;
    for (int64_t off = 0; off < bytes; off += 64) __builtin_prefetch(pv + off, 0, 3);
}

/* L16-order scores from q to rows ids[0..n) of vec. AVX-512 shares the q loads across 4 (or 2) overlapping
 * neighbor streams, and every build prefetches one group ahead. */
static void rt_ann_l16_many(const float *q, const float *vec, int64_t d, const int32_t *ids, int64_t n,
                            int metric, float *out) {
    for (int64_t i = 0; i < n; i += 4) {
        const float *rows[4];
        int64_t w = n - i < 4 ? n - i : 4, r = 0;
        for (int64_t p = i + 4; p < i + 8 && p < n; ++p) rt_ann_prefetch_vec(vec + (int64_t)ids[p] * d, d);
        for (int64_t u = 0; u < w; ++u) rows[u] = vec + (int64_t)ids[i + u] * d;
#if defined(__AVX512F__)
        if (w == 4) rt_ann_l16_scores(q, rows, 4, d, metric, out + i);
        else if (w >= 2) rt_ann_l16_scores(q, rows, 2, d, metric, out + i);
        r = w & ~(int64_t)1;
#endif
        for (; r < w; ++r) out[i + r] = rt_ann_l16_score(q, rows[r], d, metric);
    }
}

#if !defined(__AVX512F__)
/* ADC: 16 codes of one T16 code block (layout [m][16]), acc = init + sum_m lut[m][code] in m order,
 * over the block's first `lim` live lanes. */
static void rt_ann_adc16(const uint8_t *cblk, const float *lut, int M, int lim, float init, float *out) {
    (void)ann_adc16(cblk, lut, M, lim, init, out);
    RT_W7_ANN_UNPOISON(out, 16 * sizeof(float));
}
#endif

/* -------------------------------------------------------------------------
 * Bounded top-k max-heap with deterministic (score, id) order
 * ------------------------------------------------------------------------- */

typedef struct {
    float *s;
    int64_t *id;
    int64_t *aux;
    int64_t n, k;
} RtAnnHeap;

/* True when (s1, i1) ranks strictly after (s2, i2): larger score, then larger id. */
static inline bool rt_ann_after(float s1, int64_t i1, float s2, int64_t i2) {
    return s1 > s2 || (s1 == s2 && i1 > i2);
}

static inline void rt_ann_heap_sift_down(RtAnnHeap *h, int64_t i) {
    float rs = h->s[i];
    int64_t ri = h->id[i];
    int64_t ra = h->aux[i];
    int64_t n = h->n;
    for (;;) {
        int64_t l = 2 * i + 1;
        if (l >= n) break;
        int64_t w = l;
        int64_t r = l + 1;
        if (r < n && rt_ann_after(h->s[r], h->id[r], h->s[l], h->id[l])) w = r;
        if (!rt_ann_after(h->s[w], h->id[w], rs, ri)) break;
        h->s[i] = h->s[w]; h->id[i] = h->id[w]; h->aux[i] = h->aux[w];
        i = w;
    }
    h->s[i] = rs; h->id[i] = ri; h->aux[i] = ra;
}

static inline void rt_ann_heap_push(RtAnnHeap *h, float s, int64_t id, int64_t aux) {
    if (h->k <= 0) return;
    if (h->n < h->k) {
        int64_t i = h->n++;
        while (i > 0) {
            int64_t p = (i - 1) / 2;
            if (!rt_ann_after(s, id, h->s[p], h->id[p])) break;
            h->s[i] = h->s[p]; h->id[i] = h->id[p]; h->aux[i] = h->aux[p];
            i = p;
        }
        h->s[i] = s; h->id[i] = id; h->aux[i] = aux;
        return;
    }
    if (!rt_ann_after(h->s[0], h->id[0], s, id)) return;
    h->s[0] = s; h->id[0] = id; h->aux[0] = aux;
    rt_ann_heap_sift_down(h, 0);
}

/* Fast reject test: false when (s, id) cannot enter a full heap. */
static inline bool rt_ann_heap_admits(const RtAnnHeap *h, float s, int64_t id) {
    return h->n < h->k || rt_ann_after(h->s[0], h->id[0], s, id);
}

/* Sorts the heap contents ascending by (score, id) in place (heap is consumed). */
static inline void rt_ann_heap_sort(RtAnnHeap *h) {
    int64_t n = h->n;
    while (h->n > 1) {
        int64_t last = h->n - 1;
        float ts = h->s[0]; h->s[0] = h->s[last]; h->s[last] = ts;
        int64_t ti = h->id[0]; h->id[0] = h->id[last]; h->id[last] = ti;
        int64_t ta = h->aux[0]; h->aux[0] = h->aux[last]; h->aux[last] = ta;
        h->n--;
        rt_ann_heap_sift_down(h, 0);
    }
    h->n = n;
}

static bool rt_ann_heap_alloc(RtAnnHeap *h, int64_t k) {
    /* One allocation per heap. Put both 64-bit arrays first for alignment. */
    *h = (RtAnnHeap){.k = k};
    size_t kk = (size_t)(k > 0 ? k : 1);
    size_t stride = 2 * sizeof(int64_t) + sizeof(float);
    if (kk > SIZE_MAX / stride || !(h->id = (int64_t *)malloc(kk * stride))) return false;
    h->aux = h->id + kk;
    h->s = (float *)(h->aux + kk);
    return true;
}

static void rt_ann_heap_free(RtAnnHeap *h) {
    free(h->id);
    *h = (RtAnnHeap){0};
}

static inline bool rt_ann_allowed(const uint8_t *bm, int64_t bits, int64_t id) {
    if (!bm) return true;
    if (id < 0 || id >= bits) return false;
    return ((bm[id >> 3] >> (id & 7)) & 1u) != 0;
}

/* -------------------------------------------------------------------------
 * CRC32C (Castagnoli, polynomial 0x82F63B78), hardware SSE4.2 / ARM CRC32
 * with a race-free freestanding Typed Alien-S slicing-by-4 fallback
 * ------------------------------------------------------------------------- */

static inline uint32_t rt_ann_crc32c_sw_update(uint32_t crc, const uint8_t *p, size_t n) {
    static uint32_t g_tabs[1024];
    static _Atomic int g_state = 0;
    if (__builtin_expect(atomic_load_explicit(&g_state, memory_order_acquire) != 2, 0)) {
        int expected = 0;
        if (atomic_compare_exchange_strong_explicit(&g_state, &expected, 1,
                                                    memory_order_acq_rel, memory_order_acquire)) {
            (void)w7_ann_crc32c_init_tabs((uint8_t *)g_tabs, (int64_t)sizeof(g_tabs));
            RT_W7_ANN_UNPOISON(g_tabs, sizeof(g_tabs));
            atomic_store_explicit(&g_state, 2, memory_order_release);
        } else {
            while (atomic_load_explicit(&g_state, memory_order_acquire) != 2) {}
        }
    }
    return (uint32_t)w7_ann_crc32c_sw_update((int64_t)crc, p, (int64_t)n,
                                             (const uint8_t *)g_tabs, (int64_t)sizeof(g_tabs));
}

/* Updates a running (pre-inverted) CRC32C state. */
static uint32_t rt_ann_crc_update(uint32_t crc, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
#if defined(__SSE4_2__) && defined(__x86_64__)
    uint64_t c64 = crc;
    while (n >= 8) {
        uint64_t v;
        memcpy(&v, p, 8);
        c64 = _mm_crc32_u64(c64, v);
        p += 8; n -= 8;
    }
    crc = (uint32_t)c64;
    while (n > 0) { crc = _mm_crc32_u8(crc, *p++); n--; }
    return crc;
#elif defined(__ARM_FEATURE_CRC32)
    while (n >= 8) {
        uint64_t v;
        memcpy(&v, p, 8);
        crc = __crc32cd(crc, v);
        p += 8; n -= 8;
    }
    while (n > 0) { crc = __crc32cb(crc, *p++); n--; }
    return crc;
#else
    return rt_ann_crc32c_sw_update(crc, p, n);
#endif
}

/* -------------------------------------------------------------------------
 * Index table and lifecycle
 * ------------------------------------------------------------------------- */

static uint64_t rt_ann_make_handle(int slot, uint64_t gen) {
    return (uint64_t)w7_ann_make_handle((int64_t)slot, (int64_t)gen);
}

static RtAnnIndex *rt_ann_lookup(uint64_t h) {
    int64_t sg[2] = {0, 0};
    if (w7_ann_decode_handle((int64_t)h, (uint8_t *)sg, 16) != 1) return NULL;
    RtAnnIndex *ix = &g_rt_ann[sg[0]];
    if (!ix->in_use || ix->gen != (uint64_t)sg[1] || ix->owner != g_rt_reg_owner) return NULL;
    return ix;
}

/* Frees p unless it is borrowed from the index's mapping. */
static void rt_ann_free_owned(const RtAnnIndex *ix, void *p) {
    if (!w7_ann_ptr_in_range((int64_t)(uintptr_t)ix->map_base, (int64_t)ix->map_len, (int64_t)(uintptr_t)p)) free(p);
}

/* Frees an index and its slot. Only the generation survives, so old handles go stale. */
static void rt_ann_release(RtAnnIndex *ix) {
    free(ix->centroids);
    free(ix->cent_t16);
    free(ix->codebooks);
    free(ix->cb_t16);
    if (ix->lists) {
        for (int64_t l = 0; l < ix->nlist; ++l) {
            RtAnnList *L = &ix->lists[l];
            rt_ann_free_owned(ix, L->vec);
            rt_ann_free_owned(ix, L->codes);
            rt_ann_free_owned(ix, L->raw);
            rt_ann_free_owned(ix, L->ids);
        }
        free(ix->lists);
    }
    RtAnnHnsw *g = &ix->hnsw;
    rt_ann_free_owned(ix, g->vec);
    rt_ann_free_owned(ix, g->ids);
    free(g->levels);
    free(g->link0);
    free(g->up);
    free(g->up_off);
    for (int t = 0; t < RT_POOL_MAX_THREADS; ++t) free(ix->visited[t]);
    if (ix->map_base) munmap(ix->map_base, ix->map_len);
    uint64_t gen = ix->gen;
    memset(ix, 0, sizeof(*ix));
    ix->gen = gen;
}

/* Releases the indexes one in-process context created (its destroy while other contexts stay live). */
static void rt_ann_release_owner(const void *owner) {
    for (int s = 0; s < RT_ANN_MAX_INDEXES; ++s) {
        if (g_rt_ann[s].in_use && g_rt_ann[s].owner == owner) rt_ann_release(&g_rt_ann[s]);
    }
}

/* Releases every live index (heap buffers and mmap regions); called on daemon shutdown. */
static void rt_ann_release_all(void) {
    for (int s = 0; s < RT_ANN_MAX_INDEXES; ++s) {
        if (g_rt_ann[s].in_use) rt_ann_release(&g_rt_ann[s]);
    }
}

static int rt_ann_alloc_index(RtState *st) {
    if (g_rt_ann_gen_seed == 0) g_rt_ann_gen_seed = (st->handle_seed & 0xFFFFu) + 1u;
    for (int s = 1; s < RT_ANN_MAX_INDEXES; ++s) {
        RtAnnIndex *ix = &g_rt_ann[s];
        if (ix->in_use) continue;
        uint64_t gen = ix->gen, seed = gen == 0 ? g_rt_ann_gen_seed++ : 0;
        *ix = (RtAnnIndex){.in_use = true, .gen = (uint64_t)w7_ann_next_gen((int64_t)gen, (int64_t)seed),
                           .owner = g_rt_reg_owner, .max_id = -1, .hnsw = {.entry = -1}};
        return s;
    }
    return -1;
}

static int rt_ann_threads(RtState *st) {
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads;
    return nt < 1 ? 1 : nt > RT_POOL_MAX_THREADS ? RT_POOL_MAX_THREADS : nt;
}

/* Claims the next [*i0, *i1) chunk of n work items; false when none remain. */
static inline bool rt_ann_take(_Atomic int64_t *next, int64_t step, int64_t n, int64_t *i0, int64_t *i1) {
    *i0 = atomic_fetch_add_explicit(next, step, memory_order_relaxed);
    *i1 = *i0 + step < n ? *i0 + step : n;
    return *i0 < n;
}

/* Runs fn on up to nt pool threads; a NULL state (inside a pool worker) keeps it on the caller thread. */
static void rt_ann_run(RtState *st, int nt, RtPoolTaskFn fn, void *ctx) {
    rt_pool_run(st ? &st->pool : NULL, nt, fn, ctx);
}

/* Packs n row-major vectors (dim d) into ceil(n/16) zero-padded T16 blocks. */
static float *rt_ann_pack_t16(const float *x, int64_t n, int64_t d) {
    int64_t nb = (n + 15) / 16;
    size_t cnt = 0;
    if (__builtin_mul_overflow((size_t)(nb > 0 ? nb : 1), (size_t)d * 16u, &cnt)) return NULL;
    float *out = (float *)calloc(cnt, sizeof(float));
    if (!out) return NULL;
    if (w7_ann_pack_t16_u32((const uint8_t *)x, n * d * 4, (uint8_t *)out, (int64_t)(cnt * 4u), n, d) != 0) {
        free(out);
        return NULL;
    }
    return out;
}

/* -------------------------------------------------------------------------
 * Deterministic k-means (shared by the IVF coarse quantizer and PQ codebooks)
 * ------------------------------------------------------------------------- */

typedef struct {
    const float *x;
    int64_t n, d, k;
    const float *ct16;
    int metric;
    int32_t *assign;
    _Atomic int64_t next;
} RtAnnAssignCtx;

#if defined(__AVX512F__)
/* 8 queries x 1 PARTIALLY live T16 block into `out[r * ostride + 0..15]`, masking the block's zero
 * padding lanes so their arithmetic raises no FP exception (`rt_ann_t16_acc_masked`). */
RT_NOINLINE static void rt_ann_t16_raw_q8_blk_masked(const float *q0, int64_t qstride, const float *b0,
                                                int64_t d, __mmask16 m, int metric,
                                                float *out, int64_t ostride) {
    __m512 a[8];
    for (int r = 0; r < 8; ++r) a[r] = _mm512_setzero_ps();
    if (m != (__mmask16)0u) {
        for (int64_t j = 0; j < d; ++j) {
            const float *row = b0 + j * 16;
            for (int r = 0; r < 8; ++r) {
                a[r] = rt_ann_t16_acc_masked(a[r], _mm512_set1_ps(q0[(int64_t)r * qstride + j]), row, m, metric);
            }
        }
    }
    for (int r = 0; r < 8; ++r) _mm512_storeu_ps(out + (int64_t)r * ostride, a[r]);
}

/* SEQ-order raw distances from 8 queries (stride qstride) to 2 consecutive T16 blocks;
 * out[r * 32 + 0..31] gets block 0 and block 1 for query r. Non-FMA, bit-identical to rt_ann_t16_raw.
 * `live` counts the real vectors from block 0; a partially live block takes the masked path. */
static inline void rt_ann_t16_raw_q8_b2(const float *q0, int64_t qstride, const float *blk,
                                        int64_t d, int64_t live, int metric, float *out) {
    if (live < 32) {
        rt_ann_t16_raw_q8_blk_masked(q0, qstride, blk, d, rt_ann_blk_mask(live, 0), metric, out, 32);
        rt_ann_t16_raw_q8_blk_masked(q0, qstride, blk + d * 16, d, rt_ann_blk_mask(live, 1), metric, out + 16, 32);
        return;
    }
    rt_ann_t16_store(q0, qstride, blk, d, 8, 2, metric, out);
}

/* SEQ-order raw distances from 8 queries (stride qstride) to 1 T16 block; out[r * 16 + 0..15].
 * `live` counts the block's real vectors; a partially live block takes the masked path. */
static inline void rt_ann_t16_raw_q8_b1(const float *q0, int64_t qstride, const float *b0,
                                        int64_t d, int64_t live, int metric, float *out) {
    if (live < 16) {
        rt_ann_t16_raw_q8_blk_masked(q0, qstride, b0, d, rt_ann_blk_mask(live, 0), metric, out, 16);
        return;
    }
    rt_ann_t16_store(q0, qstride, b0, d, 8, 1, metric, out);
}

/* Visit blocks in index order. Strict comparison keeps the earlier id on a lane tie;
 * the final reduction also breaks ties between lanes by the smaller centroid id. */
static inline void rt_ann_centroid_step(__m512 *best, __m512i *idx, const float *raw,
                                        int base, __mmask16 live, int metric) {
    __m512 s = _mm512_loadu_ps(raw);
    if (metric != RT_ANN_L2) s = rt_ann_xor512_ps(s, _mm512_set1_ps(-0.0f));
    __mmask16 lt = _mm512_mask_cmp_ps_mask(live, s, *best, _CMP_LT_OQ);
    if (!lt) return;
    const __m512i lanes = _mm512_setr_epi32(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15);
    *best = _mm512_mask_mov_ps(*best, lt, s);
    *idx = _mm512_mask_mov_epi32(*idx, lt, _mm512_add_epi32(_mm512_set1_epi32(base), lanes));
}

static inline int32_t rt_ann_centroid_finish(__m512 vbest, __m512i vidx) {
    float ls[16];
    int32_t li[16];
    _mm512_storeu_ps(ls, vbest);
    _mm512_storeu_si512((void *)li, vidx);
    float bs = INFINITY;
    int32_t bc = 0;
    for (int l = 0; l < 16; ++l) {
        float s = ls[l];
        int32_t id = li[l];
        if (s < bs || (s == bs && id < bc)) { bs = s; bc = id; }
    }
    return bc;
}
#endif

/* Returns the index of the best centroid for one point (ties: smaller index). */
static int32_t rt_ann_best_centroid(const float *xi, const float *ct16, int64_t d, int64_t k, int metric) {
    int64_t nblk = (k + 15) / 16;
#if defined(__AVX512F__)
    __m512 vbest = _mm512_set1_ps(INFINITY);
    __m512i vidx = _mm512_setzero_si512();
    float tmp[64];
    for (int64_t b = 0; b < nblk; b += 4) {
        int nb = (int)((nblk - b) < 4 ? (nblk - b) : 4);
        rt_ann_t16_raw(xi, ct16 + b * d * 16, d, nb, k - b * 16, metric, tmp);
        for (int u = 0; u < nb; ++u) {
            int64_t base = (b + u) * 16;
            rt_ann_centroid_step(&vbest, &vidx, tmp + u * 16, (int)base, rt_ann_blk_mask(k - base, 0), metric);
        }
    }
    return rt_ann_centroid_finish(vbest, vidx);
#else
    float tmp[64];
    float bs = INFINITY;
    int32_t bc = 0;
    bool have = false;
    for (int64_t b = 0; b < nblk; b += 4) {
        int nb = (int)((nblk - b) < 4 ? (nblk - b) : 4);
        rt_ann_t16_raw(xi, ct16 + b * d * 16, d, nb, k - b * 16, metric, tmp);
        for (int t = 0; t < nb * 16; ++t) {
            int64_t c = b * 16 + t;
            if (c >= k) break;
            float s = rt_ann_raw_to_score(tmp[t], metric);
            if (!have || s < bs) { bs = s; bc = (int32_t)c; have = true; }
        }
    }
    return bc;
#endif
}

#if defined(__AVX512F__)
/* Assigns 8 consecutive points (stride xstride) to their nearest centroids in ct16; bit-identical to
 * 8 calls to rt_ann_best_centroid while reusing each centroid block across all 8 points. */
static void rt_ann_best_centroid_q8(const float *x0, int64_t xstride, const float *ct16,
                                    int64_t d, int64_t k, int metric, int32_t out_assign[8]) {
    int64_t nblk = (k + 15) / 16;
    __m512 vbest[8];
    __m512i vidx[8];
    for (int q = 0; q < 8; ++q) {
        vbest[q] = _mm512_set1_ps(INFINITY);
        vidx[q] = _mm512_setzero_si512();
    }
    float tmp[8 * 32];
    int64_t b = 0;
    for (; b + 2 <= nblk; b += 2) {
        rt_ann_t16_raw_q8_b2(x0, xstride, ct16 + b * d * 16, d, k - b * 16, metric, tmp);
        int base = (int)(b * 16);
        __mmask16 last = rt_ann_blk_mask(k - base, 1);
        for (int q = 0; q < 8; ++q) {
            rt_ann_centroid_step(&vbest[q], &vidx[q], tmp + q * 32, base, 0xFFFFu, metric);
            rt_ann_centroid_step(&vbest[q], &vidx[q], tmp + q * 32 + 16, base + 16, last, metric);
        }
    }
    if (b < nblk) {
        rt_ann_t16_raw_q8_b1(x0, xstride, ct16 + b * d * 16, d, k - b * 16, metric, tmp);
        __mmask16 last = rt_ann_blk_mask(k - b * 16, 0);
        for (int q = 0; q < 8; ++q) {
            rt_ann_centroid_step(&vbest[q], &vidx[q], tmp + q * 16, (int)(b * 16), last, metric);
        }
    }
    for (int q = 0; q < 8; ++q) out_assign[q] = rt_ann_centroid_finish(vbest[q], vidx[q]);
}
#endif

static void rt_ann_assign_worker(void *vctx, int tid, int nthreads) {
    (void)tid; (void)nthreads;
    RtAnnAssignCtx *c = (RtAnnAssignCtx *)vctx;
    for (int64_t i, i1; rt_ann_take(&c->next, 64, c->n, &i, &i1);) {
#if defined(__AVX512F__)
        for (; i + 8 <= i1; i += 8) {
            rt_ann_best_centroid_q8(c->x + i * c->d, c->d, c->ct16, c->d, c->k, c->metric, c->assign + i);
        }
#endif
        for (; i < i1; ++i) {
            c->assign[i] = rt_ann_best_centroid(c->x + i * c->d, c->ct16, c->d, c->k, c->metric);
        }
    }
}

static void rt_ann_assign_all(RtState *st, const float *x, int64_t n, int64_t d, const float *ct16, int64_t k,
                              int metric, int32_t *assign) {
    RtAnnAssignCtx c = {.x = x, .n = n, .d = d, .k = k, .ct16 = ct16, .metric = metric, .assign = assign};
    bool par = st && (double)n * (double)k * (double)d >= 262144.0;
    rt_ann_run(st, par ? rt_ann_threads(st) : 1, rt_ann_assign_worker, &c);
}

typedef struct {
    const float *x;
    int64_t d, k;
    const int64_t *off;    /* k+1 CSR offsets */
    const int64_t *member; /* point indices grouped by cluster, ascending */
    float *cent;
    _Atomic int64_t next;
    _Atomic int oom;
} RtAnnUpdateCtx;

static void rt_ann_update_worker(void *vctx, int tid, int nthreads) {
    (void)tid; (void)nthreads;
    RtAnnUpdateCtx *c = (RtAnnUpdateCtx *)vctx;
    double *acc = (double *)malloc((size_t)c->d * sizeof(double));
    if (!acc) { atomic_store(&c->oom, 1); return; }
    for (int64_t cl, end; rt_ann_take(&c->next, 1, c->k, &cl, &end);) {
        int64_t a = c->off[cl], b = c->off[cl + 1];
        if (a == b) continue;
        memset(acc, 0, (size_t)c->d * sizeof(double));
        for (int64_t p = a; p < b; ++p) {
            const float *xi = c->x + c->member[p] * c->d;
            int64_t j = 0;
#if defined(__AVX512F__)
            for (; j + 8 <= c->d; j += 8) {
                __m512d va = _mm512_loadu_pd(acc + j);
                __m512d vx = _mm512_cvtps_pd(_mm256_loadu_ps(xi + j));
                _mm512_storeu_pd(acc + j, _mm512_add_pd(va, vx));
            }
#endif
            for (; j < c->d; ++j) acc[j] = acc[j] + (double)xi[j];
        }
        double cnt = (double)(b - a);
        float *ce = c->cent + cl * c->d;
        for (int64_t j = 0; j < c->d; ++j) ce[j] = (float)(acc[j] / cnt);
    }
    free(acc);
}

/* Deterministic k-means; writes k x d centroids into cent. Requires n >= k >= 1.
 * A NULL state keeps both phases on the caller thread (inside a PQ pool worker). */
static bool rt_ann_kmeans(RtState *st, const float *x, int64_t n, int64_t d, int64_t k, int iters, uint64_t seed,
                          int metric, float *cent, char *errcode, char *errbuf, size_t errsz) {
    if (k < 1 || n < k) return ANN_ERR("ERR_INVALID_ARG", "k-means needs n >= k >= 1 training points");
    /* One block: perm[n], off[k + 1], cnt[k], splits[2k], assign[n]. The leaves initialize every array. */
    size_t km_bytes = ((size_t)n + 4u * (size_t)k + 1u) * sizeof(int64_t) + (size_t)n * sizeof(int32_t);
    int64_t *perm = (int64_t *)malloc(km_bytes);
    if (!perm) return ANN_ERR("ERR_OOM", "OOM in k-means");
    int64_t *off = perm + n, *cnt = off + k + 1, *splits = cnt + k;
    int32_t *assign = (int32_t *)(splits + 2 * k);
    (void)w7_ann_kmeans_init_perm((uint8_t *)perm, n * 8, (const uint8_t *)x, n * d * 4,
                                  (uint8_t *)cent, k * d * 4, n, d, k, (int64_t)seed);
    RT_W7_ANN_UNPOISON(perm, (size_t)n * 8u);
    RT_W7_ANN_UNPOISON(cent, (size_t)k * (size_t)d * 4u);
    /* After the init, perm is reused as the cluster-grouped member list. */
    bool ok = true;
    for (int it = 0; it < iters && ok; ++it) {
        float *ct16 = rt_ann_pack_t16(cent, k, d);
        RtAnnUpdateCtx uc = {.x = x, .d = d, .k = k, .off = off, .member = perm, .cent = cent, .oom = !ct16};
        if (ct16) {
            rt_ann_assign_all(st, x, n, d, ct16, k, metric, assign);
            free(ct16);
            (void)w7_ann_kmeans_build_csr((const uint8_t *)assign, n * 4, (uint8_t *)cnt, k * 8,
                                          (uint8_t *)off, (k + 1) * 8, (uint8_t *)perm, n * 8, n, k);
            RT_W7_ANN_UNPOISON(off, (size_t)(k + 1) * 8u);
            RT_W7_ANN_UNPOISON(perm, (size_t)n * 8u);
            rt_ann_run(st, st && n * d >= (int64_t)1 << 16 ? rt_ann_threads(st) : 1, rt_ann_update_worker, &uc);
        }
        if (atomic_load(&uc.oom)) {
            ok = ANN_ERR("ERR_OOM", "OOM in k-means");
            break;
        }
        /* Empty clusters: split the largest cluster (smallest index on ties), FAISS style, O(k + E log k).
         * Reuses `off` ((k+1)*8 bytes, dead after rt_ann_update_worker) as the binary max-heap scratch. */
        int64_t ns = w7_ann_kmeans_find_splits((uint8_t *)cnt, k * 8, k, (uint8_t *)off, (k + 1) * 8,
                                               (uint8_t *)splits, k * 16);
        if (ns > 0 && ann_split(cent, splits, ns, d, k) != 0)
            ok = ANN_ERR("ERR_RANGE", "invalid k-means split");
    }
    free(perm);
    return ok;
}

/* -------------------------------------------------------------------------
 * List storage helpers
 * ------------------------------------------------------------------------- */

/* Grows f to nb bytes and zeroes everything past the first ob; returns false from the caller on OOM. */
#define RT_ANN_GROW(f, nb, ob) do { \
    void *p_ = realloc((f), (size_t)(nb)); \
    if (!p_) return false; \
    (f) = p_; \
    if ((size_t)(nb) > (size_t)(ob)) memset((uint8_t *)p_ + (ob), 0, (size_t)(nb) - (size_t)(ob)); \
} while (0)

static bool rt_ann_list_reserve(RtAnnIndex *ix, RtAnnList *L, int64_t need) {
    W7AnnListPlan pl = {0};
    int64_t rc = w7_ann_plan_list_reserve(L->cap, need, ix->d, ix->type, ix->pq_m,
                                          ix->store_raw ? 1 : 0, ix->readonly ? 1 : 0,
                                          (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc <= 0) return rc == 0;
    if (ix->type == RT_ANN_IVF_PQ) {
        RT_ANN_GROW(L->codes, pl.main_bytes, pl.old_bytes);
        if (ix->store_raw) RT_ANN_GROW(L->raw, pl.raw_bytes, pl.raw_bytes);
    } else {
        RT_ANN_GROW(L->vec, pl.main_bytes, pl.old_bytes);
    }
    RT_ANN_GROW(L->ids, pl.id_bytes, pl.id_bytes);
    L->cap = pl.nc;
    return true;
}

/* -------------------------------------------------------------------------
 * Training
 * ------------------------------------------------------------------------- */

typedef struct {
    RtState *st; /* NULL when subquantizers already run in parallel */
    const float *res;
    int64_t n, d, M, ds;
    int iters;
    uint64_t seed;
    float *cb;
    _Atomic int64_t next;
    _Atomic int oom;
} RtAnnPqTrainCtx;

/* Trains independent PQ subquantizers in parallel without nested pool dispatches; each subquantizer
 * runs deterministic single-threaded k-means, producing bit-identical codebooks for any thread count. */
static void rt_ann_pq_train_worker(void *vctx, int tid, int nthreads) {
    (void)tid; (void)nthreads;
    RtAnnPqTrainCtx *c = (RtAnnPqTrainCtx *)vctx;
    float *sub = (float *)malloc((size_t)c->n * (size_t)c->ds * sizeof(float));
    if (!sub) { atomic_store(&c->oom, 1); return; }
    for (int64_t m, end; !atomic_load(&c->oom) && rt_ann_take(&c->next, 1, c->M, &m, &end);) {
        for (int64_t i = 0; i < c->n; ++i) {
            memcpy(sub + i * c->ds, c->res + i * c->d + m * c->ds, (size_t)c->ds * sizeof(float));
        }
        if (!rt_ann_kmeans(c->st, sub, c->n, c->ds, RT_ANN_PQ_KSUB, c->iters, c->seed + 1u + (uint64_t)m, RT_ANN_L2,
                           c->cb + m * RT_ANN_PQ_KSUB * c->ds, NULL, NULL, 0)) atomic_store(&c->oom, 1);
    }
    free(sub);
}

static bool rt_ann_train_pq(RtState *st, const RtAnnIndex *ix, const float *cent, const float *ct16,
                            const float *x, int64_t n, float **out_cb, float **out_cbt,
                            char *errcode, char *errbuf, size_t errsz) {
    int64_t d = ix->d, M = ix->pq_m, ds = ix->pq_dsub;
    int32_t *assign = (int32_t *)malloc((size_t)n * sizeof(int32_t));
    float *res = (float *)malloc((size_t)n * (size_t)d * sizeof(float));
    float *cb = (float *)malloc((size_t)M * RT_ANN_PQ_KSUB * (size_t)ds * sizeof(float)), *cbt = NULL;
    const char *code = "ERR_OOM", *why = "OOM in PQ training";
    if (assign && res && cb) {
        rt_ann_assign_all(st, x, n, d, ct16, ix->nlist, ix->metric, assign);
        if (ann_residual(x, cent, (const uint32_t *)assign, res, n, d, ix->nlist)) {
            code = "ERR_RANGE";
            why = "IVF-PQ residuals overflow f32 (|x - centroid| > FLT_MAX)";
        } else {
            RT_W7_ANN_UNPOISON(res, (size_t)n * (size_t)d * sizeof(float));
            int nt = rt_ann_threads(st);
            if (nt > (int)M) nt = (int)M;
            /* Subquantizers too large to copy per thread run one by one, each with parallel k-means. */
            bool par = nt >= 2 && (size_t)n * (size_t)ds * sizeof(float) <= (32u << 20);
            RtAnnPqTrainCtx pc = {.st = par ? NULL : st, .res = res, .n = n, .d = d, .M = M, .ds = ds,
                                  .iters = ix->iters, .seed = ix->seed, .cb = cb};
            rt_ann_run(st, par ? nt : 1, rt_ann_pq_train_worker, &pc);
            /* Each 256-row sub-codebook starts on a T16 boundary. Pack all in one call. */
            if (!atomic_load(&pc.oom)) cbt = rt_ann_pack_t16(cb, M * RT_ANN_PQ_KSUB, ds);
        }
    }
    free(assign);
    free(res);
    if (!cbt) { free(cb); return ANN_ERR(code, why); }
    *out_cb = cb;
    *out_cbt = cbt;
    return true;
}

static bool rt_ann_train(RtState *st, RtAnnIndex *ix, const float *x, int64_t n,
                         char *errcode, char *errbuf, size_t errsz) {
    if (ix->type == RT_ANN_FLAT || ix->type == RT_ANN_HNSW) return true;
    if (ix->ntotal > 0) return ANN_ERR("ERR_INVALID_ARG", "cannot retrain a non-empty IVF index");
    if (n < ix->nlist) return ANN_ERR("ERR_INVALID_ARG", "IVF training needs n >= nlist");
    if (ix->type == RT_ANN_IVF_PQ && n < RT_ANN_PQ_KSUB)
        return ANN_ERR("ERR_INVALID_ARG", "IVF-PQ training needs n >= 256");
    float *cent = (float *)malloc((size_t)ix->nlist * (size_t)ix->d * sizeof(float));
    float *ct16 = NULL, *cb = NULL, *cbt = NULL;
    if (!cent) return ANN_ERR("ERR_OOM", "OOM allocating centroids");
    if (!rt_ann_kmeans(st, x, n, ix->d, ix->nlist, ix->iters, ix->seed, ix->metric, cent, ANN_ERRS) ||
        !((ct16 = rt_ann_pack_t16(cent, ix->nlist, ix->d)) ||
          ANN_ERR("ERR_OOM", "OOM packing centroids")) ||
        (ix->type == RT_ANN_IVF_PQ && !rt_ann_train_pq(st, ix, cent, ct16, x, n, &cb, &cbt, ANN_ERRS))) {
        free(cent);
        free(ct16);
        return false;
    }
    free(ix->centroids); free(ix->cent_t16); free(ix->codebooks); free(ix->cb_t16);
    ix->centroids = cent;
    ix->cent_t16 = ct16;
    ix->codebooks = cb;
    ix->cb_t16 = cbt;
    ix->trained = true;
    return true;
}

/* -------------------------------------------------------------------------
 * HNSW construction
 * ------------------------------------------------------------------------- */

static int rt_ann_hnsw_level(uint64_t seed, int64_t pos, int M) {
    uint64_t r = (uint64_t)w7_ann_splitmix64((int64_t)seed ^ w7_ann_splitmix64(pos + 0x51ED2701));
    double u = (double)(r >> 11) * (1.0 / 9007199254740992.0);
    if (u <= 0.0) u = 1.0 / 9007199254740992.0;
    double ml = 1.0 / log((double)M);
    int lv = (int)floor(-log(u) * ml);
    if (lv < 0) lv = 0;
    if (lv > RT_ANN_HNSW_MAX_LEVEL) lv = RT_ANN_HNSW_MAX_LEVEL;
    return lv;
}

static inline int32_t *rt_ann_hnsw_links(const RtAnnHnsw *g, int32_t pos, int level) {
    if (level == 0) return g->link0 + (int64_t)pos * (g->M0 + 1);
    return g->up + (g->up_off[pos] + level - 1) * (g->M + 1);
}

static bool rt_ann_hnsw_reserve(RtAnnIndex *ix, int64_t need) {
    RtAnnHnsw *g = &ix->hnsw;
    W7AnnHnswPlan pl = {0};
    int64_t rc = w7_ann_plan_hnsw_reserve(g->cap, need, ix->d, g->M0, ix->readonly ? 1 : 0,
                                          (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc <= 0) return rc == 0;
    RT_ANN_GROW(g->vec, pl.v_bytes, pl.v_bytes);
    RT_ANN_GROW(g->ids, pl.id_bytes, pl.id_bytes);
    RT_ANN_GROW(g->levels, pl.lv_bytes, pl.lv_bytes);
    /* Zero the new link rows: unused slots are saved verbatim, so they must never carry heap bytes. */
    RT_ANN_GROW(g->link0, pl.l0_bytes, (size_t)g->cap * ((size_t)g->M0 + 1u) * sizeof(int32_t));
    RT_ANN_GROW(g->up_off, pl.up_off_bytes, g->cap ? (size_t)(g->cap + 1) * sizeof(int64_t) : 0u);
    g->cap = pl.nc;
    return true;
}

/* Lays out upper link rows for new nodes [p0, p1), growing the shared pool geometrically. Rows past the last
 * linked node are always zero: they come from here, and nothing writes them until the build commits. */
static bool rt_ann_hnsw_up_reserve(RtAnnHnsw *g, int64_t p0, int64_t p1) {
    int64_t pl[3] = {0, 0, 0};
    int64_t rc = w7_ann_plan_hnsw_up((const uint8_t *)g->levels, p1 * 4, (uint8_t *)g->up_off,
                                     (p1 + 1) * 8, p0, p1, g->up_cap, g->M, (uint8_t *)pl, 24);
    if (rc < 0) return false;
    RT_W7_ANN_UNPOISON(g->up_off + p0 + 1, (size_t)(p1 - p0) * sizeof(int64_t));
    if (rc == 0) return true;
    RT_W7_ANN_UNPOISON(pl, sizeof(pl));
    RT_ANN_GROW(g->up, pl[1], pl[2]);
    g->up_cap = pl[0];
    return true;
}

/* Growable min-heap of HNSW candidates. Integer order on a key is (score, pos) order: the score bits biased to
 * sort as unsigned (scores are never NaN, and -0.0 is stored as +0.0), then the position. */
typedef struct {
    uint64_t *key;
    int64_t n, cap;
} RtAnnMinQ;

static inline float rt_ann_minq_score(uint64_t key) {
    uint32_t u = (uint32_t)(key >> 32);
    float s;
    u = (u >> 31) ? u ^ 0x80000000u : ~u;
    memcpy(&s, &u, sizeof(s));
    return s;
}

static inline bool rt_ann_minq_push(RtAnnMinQ *q, float s, int32_t p) {
    if (__builtin_expect(q->n == q->cap, 0)) {
        int64_t pl[3] = {0, 0, 0};
        if (w7_ann_minq_grow_plan(q->cap, (uint8_t *)pl, 24) != 1) return false;
        RT_W7_ANN_UNPOISON(pl, sizeof(pl));
        RT_ANN_GROW(q->key, (size_t)pl[0] * 8u, (size_t)pl[0] * 8u);
        q->cap = pl[0];
    }
    uint32_t u;
    if (s == 0.0f) s = 0.0f;
    memcpy(&u, &s, sizeof(u));
    uint64_t key = (uint64_t)((u >> 31) ? ~u : u ^ 0x80000000u) << 32 | (uint32_t)p;
    int64_t i = q->n++;
    for (int64_t par; i > 0 && q->key[par = (i - 1) / 2] > key; i = par) q->key[i] = q->key[par];
    q->key[i] = key;
    return true;
}

static inline uint64_t rt_ann_minq_pop(RtAnnMinQ *q) {
    uint64_t *k = q->key, top = k[0], last = k[--q->n];
    int64_t i = 0;
    for (int64_t w; (w = 2 * i + 1) < q->n; i = w) {
        if (w + 1 < q->n && k[w + 1] < k[w]) w++;
        if (k[w] >= last) break;
        k[i] = k[w];
    }
    k[i] = last;
    return top;
}

/* Per-thread HNSW scratch: candidate queue and result heap. Padded to 128B so 16B-aligned calloc never false-shares. */
typedef struct {
    RtAnnMinQ cand;
    RtAnnHeap res;
    uint8_t pad[64];
} RtAnnHnswScratch;
_Static_assert(sizeof(RtAnnHnswScratch) == 128, "RtAnnHnswScratch cache-line pad");

static bool rt_ann_visited_prepare(RtAnnIndex *ix, int tid, int64_t n) {
    int64_t nc = ann_visited_capacity(ix->visited_cap[tid], n);
    if (nc < 0) return false;
    if (nc > ix->visited_cap[tid]) {
        uint8_t *nv = (uint8_t *)calloc((size_t)nc, sizeof(uint8_t));
        if (!nv) return false;
        free(ix->visited[tid]);
        ix->visited[tid] = nv;
        ix->visited_cap[tid] = nc;
        ix->visit_tag[tid] = 0;
    }
    return true;
}

/* Allocates one scratch per thread, each with a k-entry result heap, and visited tags for n nodes. */
static RtAnnHnswScratch *rt_ann_scratch_alloc(RtAnnIndex *ix, int nt, int64_t k, int64_t n) {
    RtAnnHnswScratch *sc = (RtAnnHnswScratch *)calloc(RT_POOL_MAX_THREADS, sizeof(*sc));
    bool ok = sc != NULL;
    for (int t = 0; t < nt && ok; ++t) ok = rt_ann_visited_prepare(ix, t, n) && rt_ann_heap_alloc(&sc[t].res, k);
    if (ok) return sc;
    for (int t = 0; sc && t < nt; ++t) rt_ann_heap_free(&sc[t].res);
    free(sc);
    return NULL;
}

static void rt_ann_scratch_free(RtAnnHnswScratch *sc) {
    for (int t = 0; sc && t < RT_POOL_MAX_THREADS; ++t) {
        free(sc[t].cand.key);
        rt_ann_heap_free(&sc[t].res);
    }
    free(sc);
}

/* Greedy descent at one upper level from *cur (ties: smaller pos). */
static void rt_ann_hnsw_greedy(const RtAnnIndex *ix, const float *q, int level, int32_t *cur, float *cur_s) {
    const RtAnnHnsw *g = &ix->hnsw;
    float s[2 * RT_ANN_HNSW_MAX_M];
    for (bool changed = true; changed;) {
        const int32_t *lk = rt_ann_hnsw_links(g, *cur, level);
        rt_ann_l16_many(q, g->vec, ix->d, lk + 1, lk[0], ix->metric, s);
        changed = false;
        for (int32_t i = 0; i < lk[0]; ++i) {
            if (rt_ann_after(*cur_s, *cur, s[i], lk[i + 1])) { *cur = lk[i + 1]; *cur_s = s[i]; changed = true; }
        }
    }
}

/* ef-bounded best-first search on one level; results land in sc->res. The heap is keyed by
 * (score, pos) during build (live != NULL) and when ids increase with pos (then pos order is id
 * order); otherwise queries key it by (score, user id), so ties at the ef boundary keep the
 * smaller user id like Flat and IVF. */
static bool rt_ann_hnsw_search_layer(RtAnnIndex *ix, RtAnnHnswScratch *sc, int tid, const float *q,
                                     int32_t ep, float ep_s, int level, int64_t ef,
                                     const uint8_t *filter, int64_t fbits, int64_t nlimit,
                                     const uint8_t *live, int64_t live_base) {
    const RtAnnHnsw *g = &ix->hnsw;
    RtAnnHeap *res = &sc->res;
    uint8_t *visited = ix->visited[tid];
    const uint8_t tag = (uint8_t)w7_ann_visited_next_tag(visited, ix->visited_cap[tid], ix->visit_tag[tid]);
    const bool by_id = live == NULL && g->ids_unsorted;
    int32_t unv[2 * RT_ANN_HNSW_MAX_M];
    float us[2 * RT_ANN_HNSW_MAX_M];
    ix->visit_tag[tid] = tag;
    sc->cand.n = res->n = 0;
    res->k = ef;
    visited[ep] = tag;
    if (!rt_ann_minq_push(&sc->cand, ep_s, ep)) return false;
    if (rt_ann_allowed(filter, fbits, g->ids[ep])) rt_ann_heap_push(res, ep_s, by_id ? g->ids[ep] : ep, ep);
    while (sc->cand.n > 0) {
        uint64_t top = rt_ann_minq_pop(&sc->cand);
        int32_t cp = (int32_t)(uint32_t)top;
        float cs = rt_ann_minq_score(top);
        /* Queries stop only on a strictly worse score (hnswlib rule): the id key is unrelated to
         * graph position, and the queue only holds candidates that improved the heap. */
        if (res->n >= ef && (by_id ? cs > res->s[0] : rt_ann_after(cs, cp, res->s[0], res->id[0]))) break;
        if (sc->cand.n > 0) __builtin_prefetch(rt_ann_hnsw_links(g, (int32_t)(uint32_t)sc->cand.key[0], level), 0, 3);
        const int32_t *lk = rt_ann_hnsw_links(g, cp, level);
        const int32_t cnt = lk[0];
        int nunv = 0;
        /* Mark the unvisited neighbors in list order, prefetching the visited tags and the first vectors. */
        for (int32_t i = 1; i <= cnt; ++i) {
            int32_t e = lk[i];
            if (i + 3 <= cnt) {
                int32_t nx = lk[i + 3];
                if (nx >= 0 && nx < nlimit) __builtin_prefetch(visited + nx, 0, 3);
            }
            if (e < 0 || e >= nlimit || visited[e] == tag || (live && e >= live_base && !live[e - live_base])) continue;
            visited[e] = tag;
            unv[nunv++] = e;
            if (nunv <= 4) rt_ann_prefetch_vec(g->vec + (int64_t)e * ix->d, ix->d);
        }
        rt_ann_l16_many(q, g->vec, ix->d, unv, nunv, ix->metric, us);
        for (int u = 0; u < nunv; ++u) {
            int32_t e = unv[u];
            if (res->n >= ef && us[u] > res->s[0]) continue;
            int64_t key = by_id ? g->ids[e] : (int64_t)e;
            if (!rt_ann_heap_admits(res, us[u], key)) continue;
            if (!rt_ann_minq_push(&sc->cand, us[u], e)) return false;
            if (!filter || rt_ann_allowed(filter, fbits, g->ids[e])) rt_ann_heap_push(res, us[u], key, e);
        }
    }
    return true;
}

/* hnswlib heuristic: links pos to the sorted candidates in h, skipping any that is closer to a kept
 * neighbor than to pos. Like FAISS IndexHNSW, a node keeps up to 2M neighbors at level 0 and M above.
 * Clearing the tail keeps saved files canonical. */
static void rt_ann_hnsw_select(const RtAnnIndex *ix, const RtAnnHeap *h, int32_t pos, int level) {
    const RtAnnHnsw *g = &ix->hnsw;
    const int maxm = level == 0 ? g->M0 : g->M;
    int32_t *lk = rt_ann_hnsw_links(g, pos, level);
    int n = 0;
    for (int64_t i = 0; i < h->n && n < maxm; ++i) {
        const float *ve = g->vec + h->id[i] * ix->d;
        int r = 0;
        while (r < n && rt_ann_l16_score(ve, g->vec + (int64_t)lk[1 + r] * ix->d, ix->d, ix->metric) >= h->s[i]) r++;
        if (r == n) lk[1 + n++] = (int32_t)h->id[i];
    }
    lk[0] = n;
    memset(lk + 1 + n, 0, (size_t)(maxm - n) * sizeof(int32_t));
}

typedef struct {
    int32_t level;
    int32_t target;
    int32_t src;
    int32_t seq; /* insertion rank of src within its batch */
} RtAnnEdge;

_Static_assert(sizeof(RtAnnEdge) == 16 && offsetof(RtAnnEdge, level) == 0 &&
               offsetof(RtAnnEdge, target) == 4 && offsetof(RtAnnEdge, src) == 8 &&
               offsetof(RtAnnEdge, seq) == 12, "RtAnnEdge");

typedef struct {
    RtAnnIndex *ix;
    const int32_t *ord; /* insertion order (level descending, then position) */
    int64_t b0, b1;     /* batch range within ord */
    int32_t entry;
    int max_level;
    int64_t nlimit;     /* storage bound for neighbor ids */
    int64_t live_base;  /* nodes < live_base are implicitly live; live[] covers [live_base, nlimit) */
    const uint8_t *live; /* 1 for newly appended nodes already committed to the frozen graph */
    const RtAnnEdge *edges; /* reverse links of the batch, sorted into ngroups (level, target) groups */
    const int64_t *gstart;  /* group starts, ngroups+1 */
    int64_t ngroups;
    _Atomic int64_t next;
    _Atomic int oom;
    RtAnnHnswScratch *sc;
} RtAnnBuildCtx;

static bool rt_ann_hnsw_insert_one(RtAnnBuildCtx *c, int tid, int32_t pos) {
    RtAnnIndex *ix = c->ix;
    const RtAnnHnsw *g = &ix->hnsw;
    RtAnnHeap *res = &c->sc[tid].res;
    const float *q = g->vec + (int64_t)pos * ix->d;
    const int L = g->levels[pos];
    if (c->entry < 0) return true;
    int32_t cur = c->entry;
    float cur_s = rt_ann_l16_score(q, g->vec + (int64_t)cur * ix->d, ix->d, ix->metric);
    for (int l = c->max_level; l > L; --l) rt_ann_hnsw_greedy(ix, q, l, &cur, &cur_s);
    for (int l = L < c->max_level ? L : c->max_level; l >= 0; --l) {
        if (!rt_ann_hnsw_search_layer(ix, &c->sc[tid], tid, q, cur, cur_s, l, g->efc, NULL, 0,
                                      c->nlimit, c->live, c->live_base)) return false;
        rt_ann_heap_sort(res);
        rt_ann_hnsw_select(ix, res, pos, l);
        if (res->n > 0) { cur = (int32_t)res->id[0]; cur_s = res->s[0]; }
    }
    return true;
}

static void rt_ann_build_search_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtAnnBuildCtx *c = (RtAnnBuildCtx *)vctx;
    for (int64_t p, end; !atomic_load_explicit(&c->oom, memory_order_relaxed) &&
                         rt_ann_take(&c->next, 1, c->b1 - c->b0, &p, &end);) {
        if (!rt_ann_hnsw_insert_one(c, tid, c->ord[c->b0 + p])) atomic_store(&c->oom, 1);
    }
}

static void rt_ann_build_link_worker(void *vctx, int tid, int nthreads) {
    (void)nthreads;
    RtAnnBuildCtx *c = (RtAnnBuildCtx *)vctx;
    const RtAnnIndex *ix = c->ix;
    const RtAnnHnsw *g = &ix->hnsw;
    RtAnnHeap *h = &c->sc[tid].res;
    float s[2 * RT_ANN_HNSW_MAX_M];
    for (int64_t gi, end; rt_ann_take(&c->next, 1, c->ngroups, &gi, &end);) {
        for (int64_t e = c->gstart[gi]; e < c->gstart[gi + 1]; ++e) {
            const RtAnnEdge *ed = &c->edges[e];
            const int maxm = ed->level == 0 ? g->M0 : g->M;
            int32_t *lk = rt_ann_hnsw_links(g, ed->target, ed->level);
            if (w7_ann_hnsw_link_fast_add((uint8_t *)lk, ((int64_t)maxm + 1) * 4, ed->src, maxm) != 2) continue;
            /* The row is full: reselect among its neighbors and src. */
            const float *vt = g->vec + (int64_t)ed->target * ix->d;
            h->n = 0;
            h->k = (int64_t)lk[0] + 1;
            rt_ann_l16_many(vt, g->vec, ix->d, lk + 1, lk[0], ix->metric, s);
            for (int32_t i = 0; i < lk[0]; ++i) rt_ann_heap_push(h, s[i], lk[i + 1], 0);
            rt_ann_heap_push(h, rt_ann_l16_score(vt, g->vec + (int64_t)ed->src * ix->d, ix->d, ix->metric), ed->src, 0);
            rt_ann_heap_sort(h);
            rt_ann_hnsw_select(ix, h, ed->target, ed->level);
        }
    }
}

/* Applies the reverse links of batch [c->b0, c->b1), grouped by (level, target) in O(E) via stable LSB radix
 * sort so each group is one worker's and is linked in insertion order. */
static bool rt_ann_hnsw_link_batch(RtState *st, RtAnnBuildCtx *c, int nt) {
    const RtAnnHnsw *g = &c->ix->hnsw;
    uint32_t hist[256];
    if (c->entry < 0) return true;
#define ANN_EDGES(E, N) \
    w7_ann_hnsw_collect_edges((const uint32_t *)c->ord, (const uint32_t *)g->levels, (const uint32_t *)g->link0, \
                              (const uint32_t *)g->up, g->up_off, g->up_cap, c->b0, c->b1, g->M, c->max_level, \
                              (uint8_t *)(E), (N) * (int64_t)sizeof(RtAnnEdge))
    int64_t ne = ANN_EDGES(NULL, 0);
    if (ne <= 0) return ne == 0;
    RtAnnEdge *edges = (RtAnnEdge *)malloc((size_t)ne * 2u * sizeof(RtAnnEdge) + ((size_t)ne + 1u) * sizeof(int64_t));
    if (!edges) return false;
    int64_t *gstart = (int64_t *)(edges + 2 * ne);
    (void)ANN_EDGES(edges, ne);
#undef ANN_EDGES
    c->ngroups = w7_ann_hnsw_sort_group_edges((uint8_t *)edges, ne * 16, (uint8_t *)(edges + ne), ne * 16,
                                              (uint8_t *)gstart, (ne + 1) * 8, (uint8_t *)hist,
                                              (int64_t)sizeof(hist), ne);
    if (c->ngroups > 0) {
        RT_W7_ANN_UNPOISON(edges, (size_t)ne * sizeof(RtAnnEdge));
        RT_W7_ANN_UNPOISON(gstart, (size_t)(c->ngroups + 1) * 8u);
        c->edges = edges;
        c->gstart = gstart;
        atomic_store_explicit(&c->next, 0, memory_order_relaxed);
        rt_pool_run(&st->pool, c->ngroups >= 64 ? nt : 1, rt_ann_build_link_worker, c);
    }
    free(edges);
    return c->ngroups > 0;
}

/* Inserts positions [p0, p1) (vectors/ids/levels already stored) in deterministic batches.
 * Like FAISS hnsw_add_vertices, nodes are inserted highest level first (ties: position order).
 * Each batch searches a frozen graph in parallel, then reverse links are applied per
 * (level, target) group in insertion order, so the graph never depends on the thread count.
 * Every new node starts with empty link lists, so a mid-build OOM leaves a memory-safe graph
 * (unlinked nodes are simply unreachable). */
static bool rt_ann_hnsw_build(RtState *st, RtAnnIndex *ix, int64_t p0, int64_t p1,
                              char *errcode, char *errbuf, size_t errsz) {
    RtAnnHnsw *g = &ix->hnsw;
    const int64_t nn = p1 - p0, link_k = 2 * (int64_t)g->M0 + 2;
    const int nt = rt_ann_threads(st);
    int64_t level_cnt[RT_ANN_HNSW_MAX_LEVEL + 2] = {0};
    /* Nodes < p0 are implicitly live; the explicit bitmap after ord covers only [p0, p1) (O(n_new)). */
    int32_t *ord = (int32_t *)calloc((size_t)nn, sizeof(int32_t) + 1u);
    uint8_t *live = ord ? (uint8_t *)(ord + nn) : NULL;
    RtAnnBuildCtx c = {.ix = ix, .ord = ord, .nlimit = p1, .live_base = p0, .live = live,
                       .sc = rt_ann_scratch_alloc(ix, nt, g->efc > link_k ? g->efc : link_k, p1)};
    if (!ord || !c.sc || !rt_ann_hnsw_up_reserve(g, p0, p1)) {
        rt_ann_scratch_free(c.sc);
        free(ord);
        return ANN_ERR("ERR_OOM", "OOM in HNSW build setup");
    }
    /* Stable counting sort by level, highest first. */
    (void)w7_ann_hnsw_sort_levels((const uint8_t *)g->levels, p1 * 4, p0, p1,
                                  (uint8_t *)ord, nn * 4, (uint8_t *)level_cnt, (int64_t)sizeof(level_cnt));
    RT_W7_ANN_UNPOISON(ord, (size_t)nn * 4u);
    bool ok = true;
    for (; c.b0 < nn && ok; c.b0 = c.b1) {
        c.b1 = w7_ann_hnsw_batch_end(p0 + c.b0, g->entry, c.b0, nn);
        c.entry = g->entry;
        c.max_level = g->max_level;
        atomic_store_explicit(&c.next, 0, memory_order_relaxed);
        rt_pool_run(&st->pool, c.b1 - c.b0 >= 4 ? nt : 1, rt_ann_build_search_worker, &c);
        ok = !atomic_load(&c.oom) && rt_ann_hnsw_link_batch(st, &c, nt);
        for (int64_t i = c.b0; ok && i < c.b1; ++i) {
            int32_t p = ord[i];
            live[p - p0] = 1;
            if (g->entry < 0 || g->levels[p] > g->max_level) {
                g->entry = p;
                g->max_level = g->levels[p];
            }
        }
    }
    /* All new nodes are valid (possibly unlinked) graph members from here on. */
    ix->ntotal = p1;
    rt_ann_scratch_free(c.sc);
    free(ord);
    return ok || ANN_ERR("ERR_OOM", "OOM in HNSW build (graph partially linked)");
}

/* -------------------------------------------------------------------------
 * Add
 * ------------------------------------------------------------------------- */

typedef struct {
    RtAnnIndex *ix;
    const float *x;
    int64_t n;
    int32_t *assign;
    uint8_t *codes; /* n x M */
    _Atomic int64_t next;
    _Atomic int oom, range;
} RtAnnEncodeCtx;

static void rt_ann_encode_worker(void *vctx, int tid, int nthreads) {
    (void)tid; (void)nthreads;
    RtAnnEncodeCtx *c = (RtAnnEncodeCtx *)vctx;
    RtAnnIndex *ix = c->ix;
    int64_t d = ix->d, M = ix->pq_m, ds = ix->pq_dsub;
    float *res = (float *)malloc((size_t)8u * (size_t)d * sizeof(float));
    if (!res) { atomic_store(&c->oom, 1); return; }
    for (int64_t i, i1; rt_ann_take(&c->next, 32, c->n, &i, &i1);) {
#if defined(__AVX512F__)
        for (; i + 8 <= i1; i += 8) {
            rt_ann_best_centroid_q8(c->x + i * d, d, ix->cent_t16, d, ix->nlist, ix->metric, c->assign + i);
            if (ix->type != RT_ANN_IVF_PQ) continue;
            if (ann_residual(c->x + i * d, ix->centroids, (const uint32_t *)(c->assign + i), res, 8, d, ix->nlist))
                goto overflow;
            RT_W7_ANN_UNPOISON(res, 8u * (size_t)d * sizeof(float));
            for (int64_t m = 0; m < M; ++m) {
                int32_t c8[8];
                rt_ann_best_centroid_q8(res + m * ds, d, ix->cb_t16 + m * RT_ANN_PQ_KSUB * ds,
                                        ds, RT_ANN_PQ_KSUB, RT_ANN_L2, c8);
                for (int q = 0; q < 8; ++q) c->codes[(i + q) * M + m] = (uint8_t)c8[q];
            }
        }
#endif
        for (; i < i1; ++i) {
            const float *xi = c->x + i * d;
            c->assign[i] = rt_ann_best_centroid(xi, ix->cent_t16, d, ix->nlist, ix->metric);
            if (ix->type != RT_ANN_IVF_PQ) continue;
            if (ann_residual(xi, ix->centroids, (const uint32_t *)(c->assign + i), res, 1, d, ix->nlist)) goto overflow;
            RT_W7_ANN_UNPOISON(res, (size_t)d * sizeof(float));
            for (int64_t m = 0; m < M; ++m) {
                const float *cbm = ix->cb_t16 + m * RT_ANN_PQ_KSUB * ds;
                c->codes[i * M + m] = (uint8_t)rt_ann_best_centroid(res + m * ds, cbm, ds, RT_ANN_PQ_KSUB, RT_ANN_L2);
            }
        }
    }
    free(res);
    return;
overflow:
    /* Finite inputs and centroids can still produce an unrepresentable residual. */
    atomic_store_explicit(&c->range, 1, memory_order_relaxed);
    free(res);
}

/* Stores user ids, or base, base + 1, ... when the caller gave none. */
static void rt_ann_put_ids(int64_t *dst, const int64_t *ids, int64_t n, int64_t base) {
    for (int64_t i = 0; i < n; ++i) dst[i] = ids ? ids[i] : base + i;
}

/* Assigns n vectors to inverted lists and appends them. Every touched list is reserved first, so a failure
 * leaves the index unchanged. */
static bool rt_ann_add_ivf(RtState *st, RtAnnIndex *ix, const float *x, int64_t n, const int64_t *ids,
                           char *errcode, char *errbuf, size_t errsz) {
    const bool pq = ix->type == RT_ANN_IVF_PQ;
    const int64_t d = ix->d, M = pq ? ix->pq_m : 0;
    /* One block: cnt[nlist], assign[n], codes[n * M]. */
    int64_t *cnt = (int64_t *)malloc((size_t)ix->nlist * sizeof(int64_t) + (size_t)n * (sizeof(int32_t) + (size_t)M));
    if (!cnt) return ANN_ERR("ERR_OOM", "OOM in ANN_ADD");
    int32_t *assign = (int32_t *)(cnt + ix->nlist);
    uint8_t *codes = (uint8_t *)(assign + n);
    const char *code = "ERR_RANGE", *why = NULL;
    RtAnnEncodeCtx ec = {.ix = ix, .x = x, .n = n, .assign = assign, .codes = codes};
    rt_pool_run(&st->pool, n >= 64 ? rt_ann_threads(st) : 1, rt_ann_encode_worker, &ec);
    if (atomic_load(&ec.range)) {
        why = "IVF-PQ append residual overflow";
    } else if (atomic_load(&ec.oom)) {
        code = "ERR_OOM";
        why = "OOM in ANN_ADD encode";
    } else if (w7_ann_ivf_count_assign((const uint8_t *)assign, n * 4, (uint8_t *)cnt, ix->nlist * 8, n, ix->nlist)) {
        why = "IVF assignment out of range";
    }
    RT_W7_ANN_UNPOISON(cnt, (size_t)ix->nlist * sizeof(int64_t));
    for (int64_t l = 0; !why && l < ix->nlist; ++l) {
        if (cnt[l] > 0 && !rt_ann_list_reserve(ix, &ix->lists[l], ix->lists[l].n + cnt[l])) {
            code = "ERR_OOM";
            why = "OOM growing inverted list";
        }
    }
    for (int64_t i = 0; !why && i < n; ++i) {
        RtAnnList *L = &ix->lists[assign[i]];
        int64_t p = L->n;
        if (pq ? w7_ann_put_t16_u8_one(codes + i * M, M, L->codes, L->cap * M, p, M)
               : ann_append_t16((const uint8_t *)(x + i * d), d * 4, (uint8_t *)L->vec, L->cap * d * 4, p, 1, d)) {
            while (i-- > 0) ix->lists[assign[i]].n--;
            why = "IVF T16 append failed";
            break;
        }
        if (pq && ix->store_raw) memcpy(L->raw + p * d, x + i * d, (size_t)d * sizeof(float));
        L->ids[p] = ids ? ids[i] : ix->ntotal + i;
        L->n = p + 1;
    }
    free(cnt);
    return !why || ANN_ERR(code, why);
}

static bool rt_ann_add(RtState *st, RtAnnIndex *ix, const float *x, int64_t n, const int64_t *ids,
                       char *errcode, char *errbuf, size_t errsz) {
    if (ix->readonly) return ANN_ERR("ERR_INVALID_ARG", "index is read-only (mmap load)");
    if (!ix->trained) return ANN_ERR("ERR_INVALID_ARG", "index must be trained before ANN_ADD");
    if (n == 0) return true;
    if (n > RT_ANN_MAX_NTOTAL - ix->ntotal) return ANN_ERR("ERR_RANGE", "index would exceed max ntotal");
    const int64_t base = ix->ntotal, d = ix->d;
    int64_t id_info[2] = {ix->max_id, 0}; /* new max id, ids no longer increase with position */
    if (w7_ann_validate_ids((const uint8_t *)ids, ids ? n * 8 : 0, NULL, 0, n, base, ix->max_id,
                            ix->type == RT_ANN_HNSW && base > 0 ? ix->hnsw.ids[base - 1] : 0, base > 0 ? 1 : 0,
                            (uint8_t *)id_info, 16) != 0) {
        return ANN_ERR("ERR_RANGE", "ANN id out of range [0, 2^60)");
    }
    RT_W7_ANN_UNPOISON(id_info, sizeof(id_info));
    if (ix->type == RT_ANN_HNSW) {
        RtAnnHnsw *g = &ix->hnsw;
        if (!rt_ann_hnsw_reserve(ix, base + n)) return ANN_ERR("ERR_OOM", "OOM growing HNSW storage");
        memcpy(g->vec + base * d, x, (size_t)n * (size_t)d * sizeof(float));
        rt_ann_put_ids(g->ids + base, ids, n, base);
        for (int64_t i = 0; i < n; ++i) g->levels[base + i] = rt_ann_hnsw_level(ix->seed, base + i, g->M);
        if (id_info[1]) g->ids_unsorted = true;
        /* A setup failure changes no graph state, so the staged nodes past ntotal are simply forgotten. */
        bool ok = rt_ann_hnsw_build(st, ix, base, base + n, ANN_ERRS);
        if (ix->ntotal > base) ix->max_id = id_info[0];
        return ok;
    }
    if (ix->type == RT_ANN_FLAT) {
        RtAnnList *L = &ix->lists[0];
        if (!rt_ann_list_reserve(ix, L, L->n + n)) return ANN_ERR("ERR_OOM", "OOM growing flat storage");
        if (ann_append_t16((const uint8_t *)x, n * d * 4, (uint8_t *)L->vec, L->cap * d * 4, L->n, n, d))
            return ANN_ERR("ERR_RANGE", "flat T16 append failed");
        rt_ann_put_ids(L->ids + L->n, ids, n, base);
        L->n += n;
    } else if (!rt_ann_add_ivf(st, ix, x, n, ids, ANN_ERRS)) {
        return false;
    }
    ix->ntotal += n;
    ix->max_id = id_info[0];
    return true;
}

/* -------------------------------------------------------------------------
 * Search
 * ------------------------------------------------------------------------- */

typedef struct {
    RtAnnIndex *ix;
    const float *q;
    int64_t nq, k, nprobe, ef, rerank;
    const uint8_t *filter;
    int64_t fbits;
    const float *rr_src;
    int64_t rr_rows;
    float *out_d;
    int64_t *out_l;
    RtAnnHnswScratch *hsc; /* one per thread (HNSW only) */
    _Atomic int64_t next;
    _Atomic int oom;
} RtAnnSearchCtx;

static void rt_ann_emit(RtAnnSearchCtx *c, int64_t qi, RtAnnHeap *h) {
    rt_ann_heap_sort(h);
    (void)w7_ann_emit_sorted((const uint8_t *)h->s, h->n * 4, (const uint8_t *)h->id, h->n * 8,
                             h->n, c->k, c->ix->metric,
                             (uint8_t *)(c->out_d + qi * c->k), c->k * 4,
                             (uint8_t *)(c->out_l + qi * c->k), c->k * 8);
    RT_W7_ANN_UNPOISON(c->out_d + qi * c->k, (size_t)c->k * 4u);
    RT_W7_ANN_UNPOISON(c->out_l + qi * c->k, (size_t)c->k * 8u);
}

#if defined(__AVX512F__)
/* Unified SIMD top-K pruning of one 16-lane ZMM of SEQ raw distances against heap h.
 * Visits admitting lanes in ascending order for exact tie-break parity (ids_blk NULL uses
 * sequential ids starting at base_id; list_id >= 0 packs (list_id << 32) | (base_id + lane)). */
static inline void rt_ann_prune_zmm16_ex(RtAnnHeap *h, __m512 raw_v, const int64_t *ids_blk,
                                         int64_t list_id, int64_t base_id, int lim, int metric,
                                         const uint8_t *filter, int64_t fbits) {
    if (h->k <= 0 || lim <= 0) return;
    unsigned valid = (lim >= 16) ? 0xFFFFu : ((1u << (unsigned)lim) - 1u);
    unsigned mask = valid;
    if (h->n == h->k && isfinite(h->s[0])) {
        if (metric == RT_ANN_L2) {
            mask = (unsigned)_mm512_cmp_ps_mask(raw_v, _mm512_set1_ps(h->s[0]), _CMP_LE_OQ) & valid;
        } else {
            mask = (unsigned)_mm512_cmp_ps_mask(raw_v, _mm512_set1_ps(-h->s[0]), _CMP_GE_OQ) & valid;
        }
        if (mask == 0) return;
    }
    _Alignas(64) float tmp[16];
    _mm512_store_ps(tmp, raw_v);
    while (mask) {
        int lane = __builtin_ctz(mask);
        mask &= mask - 1u;
        int64_t id = ids_blk ? ids_blk[lane] : (base_id + lane);
        float s = rt_ann_raw_to_score(tmp[lane], metric);
        if (!rt_ann_heap_admits(h, s, id)) continue;
        if (filter && !rt_ann_allowed(filter, fbits, id)) continue;
        int64_t aux = (list_id >= 0) ? (int64_t)(((uint64_t)list_id << 32) | (uint64_t)(base_id + lane)) : 0;
        rt_ann_heap_push(h, s, id, aux);
    }
}

static inline void rt_ann_prune_zmm16(RtAnnHeap *h, __m512 raw_v, const int64_t *ids_blk,
                                      int lim, int metric, const uint8_t *filter, int64_t fbits) {
    rt_ann_prune_zmm16_ex(h, raw_v, ids_blk, -1, 0, lim, metric, filter, fbits);
}

static inline void rt_ann_prune_zmm16_seq(RtAnnHeap *h, __m512 raw_v, int64_t base_id, int lim, int metric) {
    rt_ann_prune_zmm16_ex(h, raw_v, NULL, -1, base_id, lim, metric, NULL, 0);
}

static inline void rt_ann_prune_zmm16_pq(RtAnnHeap *h, __m512 raw_v, const int64_t *ids_blk,
                                         int64_t list_id, int64_t base_pos, int lim, int metric,
                                         const uint8_t *filter, int64_t fbits) {
    rt_ann_prune_zmm16_ex(h, raw_v, ids_blk, list_id, base_pos, lim, metric, filter, fbits);
}

/* 8-block T16 SEQ-order raw distance kernel returning 8 live ZMMs (zero intermediate memory).
 * `live` counts the real vectors from the first block; when the last block is only partly live the
 * masked per-block path runs instead, so no zero-padding lane is ever squared. */
static inline void rt_ann_t16_raw8_zmm(const float *q, const float *blk, int64_t d, int64_t live,
                                       int metric, __m512 out[8]) {
    const int64_t bs = d * 16;
    if (live < 128) {
        for (int u = 0; u < 8; ++u) {
            __mmask16 m = rt_ann_blk_mask(live, u);
            out[u] = m ? rt_ann_t16_masked_block(q, blk + u * bs, d, m, metric) : _mm512_setzero_ps();
        }
        return;
    }
    /* A local tile keeps the caller's output out of the dimension loop. */
    __m512 a[8];
    rt_ann_t16_full(q, 0, blk, d, 1, 8, metric, a);
    out[0] = a[0]; out[1] = a[1]; out[2] = a[2]; out[3] = a[3];
    out[4] = a[4]; out[5] = a[5]; out[6] = a[6]; out[7] = a[7];
}

/* 6-query x 4-T16-block register-blocked SEQ-order microkernel with fused SIMD top-K pruning.
 * Holds 24 ZMM accumulators in registers, shares each DB vector load across 6 queries, and
 * prunes against each query's heap directly from ZMM without writing rejected scores to memory. */
static inline void rt_ann_flat_6x4_prune_avx512(const float *qbase, const float *blk,
                                                const int64_t *ids_base, int64_t rem_vecs,
                                                int64_t d, int metric, RtAnnHeap *hs,
                                                const uint8_t *filter, int64_t fbits) {
    /* A group whose last block is only partly live routes through the masked kernel, which keeps the
     * same per-(query, block) SEQ accumulation order and skips the zero-padding lanes. */
    if (rem_vecs < 64) {
        float tmp[64];
        for (int r = 0; r < 6; ++r) {
            rt_ann_t16_raw(qbase + (int64_t)r * d, blk, d, 4, rem_vecs, metric, tmp);
            for (int u = 0; u < 4; ++u) {
                int64_t rem = rem_vecs - (int64_t)u * 16;
                int lim = rem >= 16 ? 16 : (rem > 0 ? (int)rem : 0);
                rt_ann_prune_zmm16(&hs[r], _mm512_loadu_ps(tmp + u * 16), ids_base + (int64_t)u * 16,
                                   lim, metric, filter, fbits);
            }
        }
        return;
    }

    __m512 a[24];
    rt_ann_t16_full(qbase, d, blk, d, 6, 4, metric, a);
#pragma GCC unroll 6
    for (int r = 0; r < 6; ++r) {
#pragma GCC unroll 4
        for (int u = 0; u < 4; ++u) {
            rt_ann_prune_zmm16(&hs[r], a[r * 4 + u], ids_base + u * 16, 16, metric, filter, fbits);
        }
    }
}
#endif

/* Scalar twin of rt_ann_prune_zmm16_ex over lim raw distances: ids NULL uses base + v, aux0 >= 0 stores aux0 + v. */
static inline void rt_ann_prune_raw(RtAnnHeap *h, const float *raw, int64_t lim, const int64_t *ids, int64_t base,
                                    int64_t aux0, int metric, const uint8_t *filter, int64_t fbits) {
    for (int64_t v = 0; v < lim; ++v) {
        int64_t id = ids ? ids[v] : base + v;
        float s = rt_ann_raw_to_score(raw[v], metric);
        if (!rt_ann_heap_admits(h, s, id) || !rt_ann_allowed(filter, fbits, id)) continue;
        rt_ann_heap_push(h, s, id, aux0 >= 0 ? aux0 + v : 0);
    }
}

/* Selects the nprobe best lists for query q into probe_s/probe_l (ascending). */
static void rt_ann_coarse(RtAnnIndex *ix, const float *q, int64_t nprobe, RtAnnHeap *ph) {
    int64_t nblk = (ix->nlist + 15) / 16;
    ph->n = 0; ph->k = nprobe;
    int64_t b = 0;
#if defined(__AVX512F__)
    for (; b + 8 <= nblk; b += 8) {
        __m512 z[8];
        rt_ann_t16_raw8_zmm(q, ix->cent_t16 + b * ix->d * 16, ix->d, ix->nlist - b * 16, ix->metric, z);
        for (int u = 0; u < 8; ++u) {
            int64_t base_id = (b + u) * 16;
            int64_t rem = ix->nlist - base_id;
            int lim = rem >= 16 ? 16 : (int)rem;
            rt_ann_prune_zmm16_seq(ph, z[u], base_id, lim, ix->metric);
        }
    }
#endif
    float tmp[64];
    for (; b < nblk; b += 4) {
        int64_t nb = nblk - b < 4 ? nblk - b : 4, live = ix->nlist - b * 16;
        rt_ann_t16_raw(q, ix->cent_t16 + b * ix->d * 16, ix->d, (int)nb, live, ix->metric, tmp);
        rt_ann_prune_raw(ph, tmp, live < nb * 16 ? live : nb * 16, NULL, b * 16, -1, ix->metric, NULL, 0);
    }
    rt_ann_heap_sort(ph);
}

static inline void rt_ann_scan_t16_range(RtAnnSearchCtx *c, const RtAnnList *L, const float *q,
                                         int64_t b0, int64_t b1, RtAnnHeap *h) {
    int64_t d = c->ix->d;
    int metric = c->ix->metric;
    int64_t b = b0;
#if defined(__AVX512F__)
    for (; b + 8 <= b1; b += 8) {
        __m512 z[8];
        rt_ann_t16_raw8_zmm(q, L->vec + b * d * 16, d, L->n - b * 16, metric, z);
        for (int u = 0; u < 8; ++u) {
            int64_t base = (b + u) * 16;
            int64_t rem = L->n - base;
            rt_ann_prune_zmm16(h, z[u], L->ids + base, rem >= 16 ? 16 : (int)rem, metric, c->filter, c->fbits);
        }
    }
#endif
    float tmp[64];
    for (; b < b1; b += 4) {
        int64_t nb = b1 - b < 4 ? b1 - b : 4, live = L->n - b * 16;
        rt_ann_t16_raw(q, L->vec + b * d * 16, d, (int)nb, live, metric, tmp);
        rt_ann_prune_raw(h, tmp, live < nb * 16 ? live : nb * 16, L->ids + b * 16, 0, -1, metric, c->filter, c->fbits);
    }
}

typedef struct {
    RtAnnHeap h, ph, ch;
    float *lut; /* M x 256, then the d floats of rq (IVF-PQ only) */
    float *rq;
} RtAnnQScratch;

static bool rt_ann_qscratch_alloc(RtAnnQScratch *s, RtAnnSearchCtx *c) {
    memset(s, 0, sizeof(*s));
    int64_t kr = c->rerank > c->k ? c->rerank : c->k;
    bool ok = rt_ann_heap_alloc(&s->h, c->k) && rt_ann_heap_alloc(&s->ph, c->nprobe > 0 ? c->nprobe : 1) &&
              rt_ann_heap_alloc(&s->ch, kr);
    if (!ok || c->ix->type != RT_ANN_IVF_PQ) return ok;
    size_t nl = (size_t)c->ix->pq_m * RT_ANN_PQ_KSUB;
    if (!(s->lut = (float *)malloc((nl + (size_t)c->ix->d) * sizeof(float)))) return false;
    s->rq = s->lut + nl;
    return true;
}

static void rt_ann_qscratch_free(RtAnnQScratch *s) {
    rt_ann_heap_free(&s->h); rt_ann_heap_free(&s->ph); rt_ann_heap_free(&s->ch);
    free(s->lut);
}

/* Fills lut[M][256] with SEQ-order sub-distances of v (residual for L2, query for IP). */
static void rt_ann_pq_lut(RtAnnIndex *ix, const float *v, float *lut) {
    int64_t M = ix->pq_m, ds = ix->pq_dsub;
    int metric = ix->metric == RT_ANN_L2 ? RT_ANN_L2 : RT_ANN_IP;
    for (int64_t m = 0; m < M; ++m) {
        const float *cbt = ix->cb_t16 + m * RT_ANN_PQ_KSUB * ds;
        const float *vm = v + m * ds;
        float *lm = lut + m * RT_ANN_PQ_KSUB;
#if defined(__AVX512F__)
        rt_ann_t16_store(vm, 0, cbt, ds, 1, RT_ANN_PQ_KSUB / 16, metric, lm);
#else
        for (int64_t b = 0; b < RT_ANN_PQ_KSUB / 16; b += 4) {
            rt_ann_t16_raw(vm, cbt + b * ds * 16, ds, 4, RT_ANN_PQ_KSUB - b * 16, metric, lm + b * 16);
        }
#endif
    }
}

static void rt_ann_search_ivf_query(RtAnnSearchCtx *c, RtAnnQScratch *s, int64_t qi) {
    RtAnnIndex *ix = c->ix;
    const float *q = c->q + qi * ix->d;
    s->h.n = s->ph.n = 0;
    if (ix->type == RT_ANN_FLAT) s->ph.id[s->ph.n++] = 0;
    else rt_ann_coarse(ix, q, c->nprobe, &s->ph);
    if (ix->type != RT_ANN_IVF_PQ) {
        for (int64_t p = 0; p < s->ph.n; ++p) {
            const RtAnnList *L = &ix->lists[s->ph.id[p]];
            rt_ann_scan_t16_range(c, L, q, 0, (L->n + 15) / 16, &s->h);
        }
        rt_ann_emit(c, qi, &s->h);
        return;
    }
    /* IVF-PQ ADC */
    int64_t d = ix->d, M = ix->pq_m;
    RtAnnHeap *ch = c->rerank > 0 ? &s->ch : &s->h;
    ch->n = 0;
    if (ix->metric == RT_ANN_IP) rt_ann_pq_lut(ix, q, s->lut);
    float tmp[16];
    for (int64_t p = 0; p < s->ph.n; ++p) {
        int64_t l = s->ph.id[p];
        const RtAnnList *L = &ix->lists[l];
        if (L->n == 0) continue;
        float init = 0.0f;
        if (ix->metric == RT_ANN_L2) {
            const float *ce = ix->centroids + l * d;
            for (int64_t j = 0; j < d; ++j) s->rq[j] = q[j] - ce[j];
            rt_ann_pq_lut(ix, s->rq, s->lut);
        } else {
            init = -s->ph.s[p];
        }
        int64_t nblk = (L->n + 15) / 16;
        int64_t b = 0;
#if defined(__AVX512F__)
        for (; b + 2 <= nblk; b += 2) {
            const uint8_t *cb0 = L->codes + b * M * 16;
            const uint8_t *cb1 = cb0 + M * 16;
            int64_t base0 = b * 16, base1 = (b + 1) * 16;
            int lim0 = (L->n - base0 >= 16) ? 16 : (int)(L->n - base0);
            int lim1 = (L->n - base1 >= 16) ? 16 : (int)(L->n - base1);
            __mmask16 k0 = rt_ann_blk_mask(lim0, 0);
            __mmask16 k1 = rt_ann_blk_mask(lim1, 0);
            __m512 acc0 = _mm512_set1_ps(init);
            __m512 acc1 = _mm512_set1_ps(init);
            for (int64_t m = 0; m < M; ++m) {
                const float *lm = s->lut + m * RT_ANN_PQ_KSUB;
                __m512i i0 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(cb0 + m * 16)));
                __m512i i1 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(cb1 + m * 16)));
                acc0 = rt_ann_adc_step(acc0, i0, lm, k0);
                acc1 = rt_ann_adc_step(acc1, i1, lm, k1);
            }
            rt_ann_prune_zmm16_pq(ch, acc0, L->ids + base0, l, base0, lim0, ix->metric, c->filter, c->fbits);
            rt_ann_prune_zmm16_pq(ch, acc1, L->ids + base1, l, base1, lim1, ix->metric, c->filter, c->fbits);
        }
        for (; b < nblk; ++b) {
            const uint8_t *cb0 = L->codes + b * M * 16;
            int64_t base0 = b * 16;
            int lim0 = (L->n - base0 >= 16) ? 16 : (int)(L->n - base0);
            __mmask16 k0 = rt_ann_blk_mask(lim0, 0);
            __m512 acc0 = _mm512_set1_ps(init);
            for (int64_t m = 0; m < M; ++m) {
                __m512i i0 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(cb0 + m * 16)));
                acc0 = rt_ann_adc_step(acc0, i0, s->lut + m * RT_ANN_PQ_KSUB, k0);
            }
            rt_ann_prune_zmm16_pq(ch, acc0, L->ids + base0, l, base0, lim0, ix->metric, c->filter, c->fbits);
        }
        (void)tmp;
#else
        for (; b < nblk; ++b) {
            int64_t lim = L->n - b * 16;
            if (lim > 16) lim = 16;
            rt_ann_adc16(L->codes + b * M * 16, s->lut, (int)M, (int)lim, init, tmp);
            rt_ann_prune_raw(ch, tmp, lim, L->ids + b * 16, 0, (int64_t)((uint64_t)l << 32) + b * 16, ix->metric,
                             c->filter, c->fbits);
        }
#endif
    }
    if (c->rerank > 0) {
        s->h.n = 0;
        const float *pending = NULL;
        int64_t prev = 0;
        for (int64_t i = 0; i < ch->n; ++i) {
            const float *v = NULL;
            int64_t id = ch->id[i];
            if (c->rr_src) {
                if (id < 0 || id >= c->rr_rows) continue; /* re-checked: mapped ids may change underneath */
                v = c->rr_src + id * d;
            } else {
                int64_t l = ch->aux[i] >> 32, pos = ch->aux[i] & 0xFFFFFFFFll;
                v = ix->lists[l].raw + pos * d;
            }
            if (!pending) { pending = v; prev = id; continue; }
            rt_ann_seq_pair(q, pending, v, d, ix->metric, tmp);
            rt_ann_heap_push(&s->h, rt_ann_raw_to_score(tmp[0], ix->metric), prev, 0);
            rt_ann_heap_push(&s->h, rt_ann_raw_to_score(tmp[1], ix->metric), id, 0);
            pending = NULL;
        }
        if (pending) {
            float score = rt_ann_raw_to_score(ann_seq_raw(q, d, pending, d, ix->metric), ix->metric);
            rt_ann_heap_push(&s->h, score, prev, 0);
        }
    }
    rt_ann_emit(c, qi, &s->h);
}

static void rt_ann_search_ivf_worker(void *vctx, int tid, int nthreads) {
    (void)tid;
    RtAnnSearchCtx *c = (RtAnnSearchCtx *)vctx;
    RtAnnQScratch s;
    if (!rt_ann_qscratch_alloc(&s, c)) { rt_ann_qscratch_free(&s); atomic_store(&c->oom, 1); return; }
    int64_t chunk = (c->nq >= (int64_t)nthreads * 32) ? 8 : 1;
    for (int64_t qi, q1; rt_ann_take(&c->next, chunk, c->nq, &qi, &q1);) {
        for (; qi < q1; ++qi) rt_ann_search_ivf_query(c, &s, qi);
    }
    rt_ann_qscratch_free(&s);
}

/* Flat search tiles up to 60 queries per task over L2-resident DB chunks with 6x4 AVX-512
 * register blocking and fused SIMD top-K pruning. */
static void rt_ann_search_flat_worker(void *vctx, int tid, int nthreads) {
    (void)tid;
    RtAnnSearchCtx *c = (RtAnnSearchCtx *)vctx;
    RtAnnIndex *ix = c->ix;
    const RtAnnList *L = &ix->lists[0];
    int64_t d = ix->d;
    W7AnnFlatTilePlan tp = {0};
    (void)w7_ann_plan_flat_tile(c->nq, L->n, d, nthreads, (uint8_t *)&tp, (int64_t)sizeof(tp));
    RT_W7_ANN_UNPOISON(&tp, sizeof(tp));
    RtAnnHeap hs[RT_ANN_FLAT_QTILE] = {{0}};
    bool ok = true;
    for (int64_t t = 0; t < tp.qtile && ok; ++t) ok = rt_ann_heap_alloc(&hs[t], c->k);
    if (!ok) atomic_store(&c->oom, 1);
    for (int64_t ti, end; ok && rt_ann_take(&c->next, 1, tp.ntile, &ti, &end);) {
        int64_t q0 = ti * tp.qtile;
        int64_t nqt = c->nq - q0 < tp.qtile ? c->nq - q0 : tp.qtile;
        for (int64_t t = 0; t < nqt; ++t) hs[t].n = 0;
        for (int64_t b0 = 0; b0 < tp.nblk; b0 += tp.b_chunk) {
            int64_t b1 = b0 + tp.b_chunk < tp.nblk ? b0 + tp.b_chunk : tp.nblk;
            int64_t t = 0;
#if defined(__AVX512F__)
            for (; t + 6 <= nqt; t += 6) {
                const float *qgrp = c->q + (q0 + t) * d;
                int64_t b = b0;
                for (; b + 4 <= b1; b += 4) {
                    rt_ann_flat_6x4_prune_avx512(qgrp, L->vec + b * d * 16, L->ids + b * 16,
                                                 L->n - b * 16, d, ix->metric, &hs[t], c->filter, c->fbits);
                }
                if (b < b1) {
                    for (int64_t u = 0; u < 6; ++u) rt_ann_scan_t16_range(c, L, qgrp + u * d, b, b1, &hs[t + u]);
                }
            }
#endif
            for (; t < nqt; ++t) rt_ann_scan_t16_range(c, L, c->q + (q0 + t) * d, b0, b1, &hs[t]);
        }
        for (int64_t t = 0; t < nqt; ++t) rt_ann_emit(c, q0 + t, &hs[t]);
    }
    for (int64_t t = 0; t < RT_ANN_FLAT_QTILE; ++t) rt_ann_heap_free(&hs[t]);
}

/* The first k entries already form a max-heap. Feed the unread suffix into that prefix. */
static inline void rt_ann_heap_select(RtAnnHeap *h, int64_t k) {
    const int64_t n = h->n;
    if (n <= k) return;
    if (k == 1) {
        float best_s = h->s[0];
        int64_t best_id = h->id[0], best = 0;
        for (int64_t i = 1; i < n; ++i) {
            if (rt_ann_after(best_s, best_id, h->s[i], h->id[i])) {
                best_s = h->s[i]; best_id = h->id[i]; best = i;
            }
        }
        h->s[0] = best_s; h->id[0] = best_id; h->aux[0] = h->aux[best];
    } else {
        RtAnnHeap top = {h->s, h->id, h->aux, k, k};
        for (int64_t i = k; i < n; ++i) rt_ann_heap_push(&top, h->s[i], h->id[i], h->aux[i]);
    }
    h->n = k;
}

static void rt_ann_search_hnsw_worker(void *vctx, int tid, int nthreads) {
    RtAnnSearchCtx *c = (RtAnnSearchCtx *)vctx;
    RtAnnIndex *ix = c->ix;
    const RtAnnHnsw *g = &ix->hnsw;
    RtAnnHeap *h = &c->hsc[tid].res;
    const int64_t ef = c->ef > c->k ? c->ef : c->k;
    int64_t chunk = (c->nq >= (int64_t)nthreads * 64) ? 16 : ((c->nq >= (int64_t)nthreads * 32) ? 8 : 1);
    for (int64_t qi, q1; rt_ann_take(&c->next, chunk, c->nq, &qi, &q1);) {
        for (; qi < q1; ++qi) {
            const float *q = c->q + qi * ix->d;
            int32_t cur = g->entry;
            float cur_s = rt_ann_l16_score(q, g->vec + (int64_t)cur * ix->d, ix->d, ix->metric);
            for (int l = g->max_level; l > 0; --l) rt_ann_hnsw_greedy(ix, q, l, &cur, &cur_s);
            if (!rt_ann_hnsw_search_layer(ix, &c->hsc[tid], tid, q, cur, cur_s, 0, ef, c->filter, c->fbits,
                                          ix->ntotal, NULL, 0)) {
                atomic_store(&c->oom, 1);
                return;
            }
            rt_ann_heap_select(h, c->k);
            /* Position order is id order here, so mapping the keys keeps the heap valid. */
            for (int64_t i = 0; !g->ids_unsorted && i < h->n; ++i) h->id[i] = g->ids[h->id[i]];
            rt_ann_emit(c, qi, h);
        }
    }
}

static bool rt_ann_search(RtState *st, RtAnnIndex *ix, RtAnnSearchCtx *c, char *errcode, char *errbuf, size_t errsz) {
    const bool hnsw = ix->type == RT_ANN_HNSW;
    const int nt = hnsw || c->nq >= 2 ? rt_ann_threads(st) : 1;
    atomic_store_explicit(&c->next, 0, memory_order_relaxed);
    atomic_store_explicit(&c->oom, 0, memory_order_relaxed);
    if (hnsw && !(c->hsc = rt_ann_scratch_alloc(ix, nt, c->ef > c->k ? c->ef : c->k, ix->ntotal)))
        return ANN_ERR("ERR_OOM", "OOM in HNSW search scratch");
    rt_pool_run(&st->pool, c->nq >= 2 ? nt : 1, hnsw ? rt_ann_search_hnsw_worker :
                ix->type == RT_ANN_FLAT && c->nq >= 2 ? rt_ann_search_flat_worker : rt_ann_search_ivf_worker, c);
    rt_ann_scratch_free(c->hsc);
    c->hsc = NULL;
    return !atomic_load(&c->oom) || ANN_ERR("ERR_OOM", "OOM in ANN search worker");
}

/* -------------------------------------------------------------------------
 * Persistence: "ALIENANN" v1, 64-byte aligned sections, CRC32C trailer
 * ------------------------------------------------------------------------- */

#define RT_ANN_TAG(a, b, c, d) ((uint32_t)(a) | ((uint32_t)(b) << 8) | ((uint32_t)(c) << 16) | ((uint32_t)(d) << 24))

typedef struct {
    int fd;
    uint32_t crc;
    uint64_t off;
    bool ok;
} RtAnnWriter;

static void rt_ann_wput(RtAnnWriter *w, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    w->off += n;
    if (!w->ok || n == 0) return;
    w->crc = rt_ann_crc_update(w->crc, buf, n);
    for (size_t chunk; n > 0 && w->ok; p += chunk, n -= chunk) {
        chunk = n > ((size_t)1 << 26) ? ((size_t)1 << 26) : n;
        w->ok = rt_write_file_all(w->fd, p, chunk);
    }
}

/* Writes a section header, 64-byte aligned, and its payload when buf is given. */
static void rt_ann_wsec(RtAnnWriter *w, uint32_t tag, const void *buf, uint64_t len) {
    static const uint8_t zeros[64] = {0};
    uint8_t h[RT_ANN_SEC_HDR] = {0};
    int64_t pad = w7_ann_encode_sec_hdr((int64_t)tag, (int64_t)len, (int64_t)w->off, h, RT_ANN_SEC_HDR);
    if (pad > 0) rt_ann_wput(w, zeros, (size_t)pad);
    rt_ann_wput(w, h, sizeof(h));
    if (buf) rt_ann_wput(w, buf, (size_t)len);
}

/* One section holding the RtAnnList pointer at field_off of every list, in list order: rows of `unit` bytes,
 * rounded up to whole T16 blocks when `blocks`. */
static void rt_ann_wsec_lists(RtAnnWriter *w, uint32_t tag, const RtAnnIndex *ix, size_t field_off,
                              uint64_t unit, bool blocks) {
    const uint64_t up = blocks ? 15u : 0u;
    uint64_t rows = blocks
        ? (uint64_t)w7_ann_save_calc_list_blocks((const uint8_t *)ix->lists,
                                                 ix->nlist * (int64_t)sizeof(RtAnnList), ix->nlist) * 16u
        : (uint64_t)ix->ntotal;
    rt_ann_wsec(w, tag, NULL, rows * unit);
    for (int64_t l = 0; l < ix->nlist; ++l) {
        const void *p;
        memcpy(&p, (const uint8_t *)&ix->lists[l] + field_off, sizeof(p));
        rt_ann_wput(w, p, (size_t)((((uint64_t)ix->lists[l].n + up) & ~up) * unit));
    }
}

typedef struct {
    char magic[8];
    uint32_t version, type, metric, flags;
    int64_t d, ntotal, nlist, pq_m, pq_nbits, hnsw_m, hnsw_m0, hnsw_efc, hnsw_max_level, hnsw_entry;
    uint64_t seed;
    int64_t iters;
} RtAnnFileHdr;

_Static_assert(sizeof(RtAnnFileHdr) == 120 && offsetof(RtAnnFileHdr, magic) == 0 &&
               offsetof(RtAnnFileHdr, version) == 8 && offsetof(RtAnnFileHdr, type) == 12 &&
               offsetof(RtAnnFileHdr, metric) == 16 && offsetof(RtAnnFileHdr, flags) == 20 &&
               offsetof(RtAnnFileHdr, d) == 24 && offsetof(RtAnnFileHdr, ntotal) == 32 &&
               offsetof(RtAnnFileHdr, nlist) == 40 && offsetof(RtAnnFileHdr, pq_m) == 48 &&
               offsetof(RtAnnFileHdr, pq_nbits) == 56 && offsetof(RtAnnFileHdr, hnsw_m) == 64 &&
               offsetof(RtAnnFileHdr, hnsw_m0) == 72 && offsetof(RtAnnFileHdr, hnsw_efc) == 80 &&
               offsetof(RtAnnFileHdr, hnsw_max_level) == 88 && offsetof(RtAnnFileHdr, hnsw_entry) == 96 &&
               offsetof(RtAnnFileHdr, seed) == 104 && offsetof(RtAnnFileHdr, iters) == 112, "RtAnnFileHdr");

static _Atomic uint64_t g_rt_ann_save_seq = 0;

/* Writes every section and the trailer of ix to w; returns the file size. */
static uint64_t rt_ann_write_index(RtAnnWriter *w, const RtAnnIndex *ix) {
    static const uint8_t zeros[64] = {0};
    const RtAnnHnsw *g = &ix->hnsw;
    const uint64_t n = (uint64_t)ix->ntotal, row = (uint64_t)ix->d * 4u;
    W7AnnCreateCfg cfg = {
        ix->type, ix->metric, ix->d, ix->nlist, ix->pq_m, ix->pq_nbits,
        ix->store_raw ? 1 : 0, g->M, g->efc, (int64_t)ix->seed, ix->iters
    };
    uint8_t hb[RT_ANN_FILE_HDR] = {0}, tr[RT_ANN_TRAILER] = {0};
    (void)w7_ann_encode_file_hdr((const uint8_t *)&cfg, (int64_t)sizeof(cfg), ix->ntotal, g->max_level, g->entry,
                                 hb, RT_ANN_FILE_HDR);
    rt_ann_wput(w, hb, sizeof(hb));
    if (ix->type == RT_ANN_HNSW) {
        uint64_t up = (uint64_t)w7_ann_save_calc_hnsw_up((const uint8_t *)g->levels, ix->ntotal * 4,
                                                         ix->ntotal, g->M);
        rt_ann_wsec(w, RT_ANN_TAG('I', 'D', 'S', ' '), g->ids, n * 8u);
        rt_ann_wsec(w, RT_ANN_TAG('V', 'E', 'C', 'R'), g->vec, n * row);
        rt_ann_wsec(w, RT_ANN_TAG('L', 'E', 'V', 'L'), g->levels, n * 4u);
        rt_ann_wsec(w, RT_ANN_TAG('L', 'N', 'K', '0'), g->link0, n * (uint64_t)(g->M0 + 1) * 4u);
        rt_ann_wsec(w, RT_ANN_TAG('L', 'N', 'K', 'U'), g->up, up);
    } else {
        if (ix->type != RT_ANN_FLAT)
            rt_ann_wsec(w, RT_ANN_TAG('C', 'E', 'N', 'T'), ix->centroids, (uint64_t)ix->nlist * row);
        rt_ann_wsec(w, RT_ANN_TAG('L', 'S', 'I', 'Z'), NULL, (uint64_t)ix->nlist * 8u);
        for (int64_t l = 0; l < ix->nlist; ++l) rt_ann_wput(w, &ix->lists[l].n, 8u);
        rt_ann_wsec_lists(w, RT_ANN_TAG('I', 'D', 'S', ' '), ix, offsetof(RtAnnList, ids), 8u, false);
        if (ix->type == RT_ANN_IVF_PQ) {
            rt_ann_wsec(w, RT_ANN_TAG('C', 'B', 'K', ' '), ix->codebooks,
                        (uint64_t)ix->pq_m * RT_ANN_PQ_KSUB * (uint64_t)ix->pq_dsub * 4u);
            rt_ann_wsec_lists(w, RT_ANN_TAG('C', 'O', 'D', 'E'), ix, offsetof(RtAnnList, codes),
                              (uint64_t)ix->pq_m, true);
            if (ix->store_raw)
                rt_ann_wsec_lists(w, RT_ANN_TAG('R', 'A', 'W', ' '), ix, offsetof(RtAnnList, raw), row, false);
        } else {
            rt_ann_wsec_lists(w, RT_ANN_TAG('V', 'E', 'C', 'T'), ix, offsetof(RtAnnList, vec), row, true);
        }
    }
    rt_ann_wput(w, zeros, (size_t)(-w->off & 63u));
    uint64_t total = (uint64_t)w7_ann_encode_trailer((int64_t)w->off, (int64_t)w->crc, tr, RT_ANN_TRAILER);
    rt_ann_wput(w, tr, sizeof(tr));
    return total;
}

static bool rt_ann_save(const RtState *st, RtAnnIndex *ix, const char *path, uint64_t *out_bytes,
                        char *errcode, char *errbuf, size_t errsz) {
    int64_t prc = w7_ann_validate_path((const uint8_t *)path, path ? (int64_t)strlen(path) : 0, PATH_MAX - 64);
    if (prc == 1) return ANN_ERR("ERR_INVALID_ARG", "ANN_SAVE path must be absolute");
    if (prc != 0) return ANN_ERR("ERR_INVALID_ARG", "ANN_SAVE path too long");
    if (!ix->trained) return ANN_ERR("ERR_INVALID_ARG", "cannot save an untrained index");
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL, *why = "ANN_SAVE cannot create temp file";
    if (!rt_pg_resolve(st, path, true, &ref, &pcode, &pmsg)) return ANN_ERR(pcode, pmsg);
    char tmp[NAME_MAX + 1];
    unsigned long long seq =
        (unsigned long long)atomic_fetch_add_explicit(&g_rt_ann_save_seq, 1u, memory_order_relaxed) + 1u;
    int fd = rt_pg_create_tmp(&ref, seq, tmp, sizeof(tmp));
    if (fd >= 0) {
        RtAnnWriter w = {fd, 0xFFFFFFFFu, 0, true};
        *out_bytes = rt_ann_write_index(&w, ix);
        if (w.ok && fsync(fd) != 0) w.ok = false;
        if (close(fd) != 0) w.ok = false;
        why = NULL;
        if (!w.ok) (void)unlinkat(ref.dirfd, tmp, 0);
        if (!w.ok || !rt_pg_commit_tmp(&ref, tmp, &why)) why = why ? why : "ANN_SAVE write failed";
    }
    rt_pg_release(&ref);
    return !why || ANN_ERR("ERR_IO", why);
}

static const char k_rt_ann_sigbus[] = "ANN_LOAD mmap I/O error (SIGBUS: backing file truncated)";

/* Copies n bytes into a new zero-padded buffer of cap >= n bytes; on failure *why says what went wrong. */
static void *rt_ann_dup(const void *src, size_t n, size_t cap, bool mmap_io, const char **why) {
    void *p = calloc(cap > 0 ? cap : 1, 1);
    if (!p) { *why = "OOM"; return NULL; }
    if (n > 0 && !(mmap_io ? rt_memcpy_sigbus_guarded(p, src, n) : (memcpy(p, src, n), true))) {
        free(p);
        *why = k_rt_ann_sigbus;
        return NULL;
    }
    return p;
}

typedef struct { const uint8_t *b; size_t fsz; uint32_t calc_crc; int64_t hrc; RtAnnFileHdr h; } RtAnnCrcProbe;
typedef struct {
    const uint8_t *b; size_t fsz; const RtAnnFileHdr *h; W7AnnLoadPlan pl; int64_t vrc;
} RtAnnValidateProbe;

static void rt_ann_read_crc(RtAnnCrcProbe *p) {
    p->calc_crc = rt_ann_crc_update(0xFFFFFFFFu, p->b, p->fsz - RT_ANN_TRAILER) ^ 0xFFFFFFFFu;
    p->hrc = w7_ann_load_check_hdr(p->b, (int64_t)p->fsz, (int64_t)p->calc_crc,
                                   (uint8_t *)&p->h, (int64_t)sizeof(p->h));
    RT_W7_ANN_UNPOISON(&p->h, sizeof(p->h));
}

static void rt_ann_validate(RtAnnValidateProbe *p) {
    p->vrc = w7_ann_load_validate(p->b, (int64_t)p->fsz, (const uint8_t *)p->h, (int64_t)sizeof(*p->h),
                                  (uint8_t *)&p->pl, (int64_t)sizeof(p->pl));
    RT_W7_ANN_UNPOISON(&p->pl, sizeof(p->pl));
}

/* Runs a probe over a mapping; false when the backing file shrank underneath it. */
#define RT_ANN_GUARDED(NAME, T, RUN) \
static bool NAME(T *volatile vp) { \
    if (!rt_sigbus_init()) return false; \
    volatile bool ok = false; \
    RT_SIGBUS_TRY_BEGIN() \
        RUN(vp); \
        ok = true; \
    RT_SIGBUS_CATCH() \
        ok = false; \
    RT_SIGBUS_TRY_END() \
    return ok; \
}
RT_ANN_GUARDED(rt_ann_read_crc_guarded, RtAnnCrcProbe, rt_ann_read_crc)
RT_ANN_GUARDED(rt_ann_validate_guarded, RtAnnValidateProbe, rt_ann_validate)
#undef RT_ANN_GUARDED

static const char *rt_ann_load_err_msg(int64_t code) {
    static const char *const k_msg[50] = {
        [1] = "bad trailer or truncated file", [2] = "checksum mismatch", [3] = "bad magic or version",
        [4] = "bad type, metric or flags", [5] = "bad d or ntotal", [6] = "bad iters",
        [10] = "bad HNSW header", [11] = "bad IDS section", [12] = "bad HNSW vector/level/link0 section",
        [13] = "non-finite HNSW vectors", [14] = "bad HNSW level", [15] = "bad HNSW entry level",
        [16] = "bad LNKU section", [17] = "bad HNSW link count", [18] = "bad HNSW link",
        [19] = "bad HNSW upper link count", [20] = "bad HNSW upper link", [21] = "bad id",
        [22] = "trailing bytes after last section", [30] = "bad nlist", [31] = "bad PQ header",
        [32] = "bad flags or PQ header", [33] = "bad CENT size", [34] = "bad CENT section",
        [35] = "non-finite centroids", [36] = "bad LSIZ section", [37] = "bad list size",
        [38] = "bad CBK size", [39] = "bad CBK section", [40] = "non-finite codebooks",
        [41] = "bad CODE section", [42] = "bad RAW size", [43] = "bad RAW section",
        [44] = "non-finite RAW vectors", [45] = "bad VECT size", [46] = "bad VECT section",
        [47] = "non-finite vectors", [48] = "list sizes do not sum to ntotal",
        [49] = "trailing bytes after last section"
    };
    return (code >= 0 && code < 50 && k_msg[code]) ? k_msg[code] : "bad ANN file";
}

extern int64_t ann_levels(const uint8_t *, int64_t, int64_t *, int64_t, int64_t, int64_t,
                          int64_t, int64_t, int64_t, int64_t);
extern int64_t ann_links(const int64_t *, uint32_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t ann_lists(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t,
                         int64_t, int64_t, int64_t, int64_t, int64_t);

/* Copies n floats (centroids or codebooks) and packs them as T16 blocks of dim d. */
static bool rt_ann_load_table(float **out, float **out_t16, const uint8_t *src, int64_t rows, int64_t d,
                              bool use_mmap, const char *bad, const char **why) {
    size_t nb = (size_t)rows * (size_t)d * sizeof(float);
    if (!(*out = (float *)rt_ann_dup(src, nb, nb, use_mmap, why))) return false;
    *why = bad;
    if (!rt_ann_check_finite(*out, rows * d)) return false;
    *why = "OOM";
    return (*out_t16 = rt_ann_pack_t16(*out, rows, d)) != NULL;
}

/* Copies all addressing metadata (HNSW levels/links, IVF LSIZ/centroids/codebooks) into stable heap
 * buffers FIRST, validates those exact heap copies, and only then wires payload slices. The payload extents
 * need no second check: pl is private memory, w7_ann_load_validate fixed each section at exactly ntotal rows or
 * total_blocks blocks, and ann_lists accepts only list sizes that add up to those totals. */
static bool rt_ann_load_materialize(RtAnnIndex *ix, const uint8_t *b, size_t fsz, const RtAnnFileHdr *h,
                                    const W7AnnLoadPlan *pl, bool use_mmap, const char **out_why) {
    const int64_t d = h->d, n = h->ntotal, nlist = h->nlist;
    int64_t rc = 0;
    ix->max_id = pl->max_id;
#define ANN_DUP(dst, off, nb) \
    do { if (!((dst) = rt_ann_dup(b + (off), (size_t)(nb), (size_t)(nb), use_mmap, out_why))) return false; } while (0)
    if (h->type == RT_ANN_HNSW) {
        RtAnnHnsw *g = &ix->hnsw;
        g->M = (int)h->hnsw_m;
        g->M0 = (int)h->hnsw_m0;
        g->efc = (int)h->hnsw_efc;
        g->max_level = (int)h->hnsw_max_level;
        g->entry = (int32_t)h->hnsw_entry;
        g->cap = n;
        g->ids_unsorted = pl->ids_unsorted != 0;
        g->up_cap = pl->up_bytes / 4 / (g->M + 1);
        ANN_DUP(g->levels, pl->off_lev, n * 4);
        ANN_DUP(g->link0, pl->off_l0, n * (g->M0 + 1) * 4);
        ANN_DUP(g->up, pl->off_lu, pl->up_bytes);
        *out_why = "OOM";
        if (!(g->up_off = (int64_t *)malloc(((size_t)n + 1u) * sizeof(int64_t)))) return false;
        rc = ann_levels((const uint8_t *)g->levels, n * 4, g->up_off, n, g->M, g->entry, g->max_level,
                        pl->off_lu, pl->up_bytes, (int64_t)(fsz - RT_ANN_TRAILER));
        RT_W7_ANN_UNPOISON(g->up_off, ((size_t)n + 1u) * sizeof(int64_t));
        if (!rc) rc = ann_links(NULL, (uint32_t *)g->link0, n, n, g->M0, 0);
        if (!rc) rc = ann_links(g->up_off, (uint32_t *)g->up, n, g->up_cap, g->M, 1);
        if (rc) { *out_why = rt_ann_load_err_msg(rc); return false; }
        if (use_mmap) {
            g->ids = (int64_t *)(uintptr_t)(b + pl->off_ids);
            g->vec = (float *)(uintptr_t)(b + pl->off_vec);
        } else {
            ANN_DUP(g->ids, pl->off_ids, n * 8);
            ANN_DUP(g->vec, pl->off_vec, pl->vec_bytes);
        }
        return true;
    }
    const int64_t M = h->type == RT_ANN_IVF_PQ ? h->pq_m : 0;
    ix->pq_m = (int)M;
    ix->pq_nbits = (int)h->pq_nbits;
    ix->pq_dsub = M ? (int)(d / M) : 0;
    if (h->type != RT_ANN_FLAT && !rt_ann_load_table(&ix->centroids, &ix->cent_t16, b + pl->off_cent, nlist, d,
                                                     use_mmap, "non-finite centroids", out_why)) return false;
    if (M && !rt_ann_load_table(&ix->codebooks, &ix->cb_t16, b + pl->off_cbk, M * RT_ANN_PQ_KSUB, ix->pq_dsub,
                                use_mmap, "non-finite codebooks", out_why)) return false;
    int64_t *lsiz = NULL;
    ANN_DUP(lsiz, pl->off_lsiz, nlist * 8);
    /* Every list borrows its rows from b here; only a mapping may keep them. */
    RtAnnList *src = (RtAnnList *)calloc((size_t)nlist, sizeof(RtAnnList));
    if (src) {
        rc = ann_lists((const uint8_t *)lsiz, nlist * 8, (uint8_t *)src, nlist * (int64_t)sizeof(RtAnnList), nlist, n,
                       pl->total_blocks, M, d, (int64_t)(uintptr_t)(b + pl->off_ids),
                       (int64_t)(uintptr_t)(b + (M ? pl->off_code : pl->off_vec)),
                       ix->store_raw ? (int64_t)(uintptr_t)(b + pl->off_raw) : 0);
    }
    free(lsiz);
    *out_why = src ? rt_ann_load_err_msg(rc) : "OOM";
    if (rc || !src) { free(src); return false; }
    RT_W7_ANN_UNPOISON(src, (size_t)nlist * sizeof(RtAnnList));
    ix->nlist = nlist;
    if (use_mmap) { ix->lists = src; return true; }
    bool ok = (ix->lists = (RtAnnList *)calloc((size_t)nlist, sizeof(RtAnnList))) != NULL;
    *out_why = "OOM";
    for (int64_t l = 0; ok && l < nlist; ++l) {
        RtAnnList *L = &ix->lists[l], s = src[l];
        size_t ln = (size_t)s.n, cap = (ln + 15u) & ~(size_t)15u, row = (size_t)d * sizeof(float);
        L->n = s.n;
        L->cap = (int64_t)cap;
        ok = (L->ids = (int64_t *)rt_ann_dup(s.ids, ln * 8u, cap * 8u, false, out_why)) != NULL;
        if (ok && M) {
            L->codes = (uint8_t *)rt_ann_dup(s.codes, cap * (size_t)M, cap * (size_t)M, false, out_why);
            ok = L->codes != NULL;
        }
        if (ok && !M) ok = (L->vec = (float *)rt_ann_dup(s.vec, cap * row, cap * row, false, out_why)) != NULL;
        if (ok && s.raw) ok = (L->raw = (float *)rt_ann_dup(s.raw, ln * row, cap * row, false, out_why)) != NULL;
    }
    free(src);
    return ok;
#undef ANN_DUP
}

/* Maps or reads all fsz bytes of fd; returns NULL or a failure message. */
static const char *rt_ann_load_bytes(int fd, size_t fsz, void **map, uint8_t **heap) {
    if (map) {
        *map = mmap(NULL, fsz, PROT_READ, MAP_PRIVATE, fd, 0);
        if (*map != MAP_FAILED) return NULL;
        *map = NULL;
        return "ANN_LOAD mmap failed";
    }
    if (!(*heap = (uint8_t *)malloc(fsz))) return "OOM";
    for (size_t got = 0; got < fsz;) {
        ssize_t nr = read(fd, *heap + got, fsz - got);
        if (nr < 0 && errno == EINTR) continue;
        if (nr <= 0) return nr < 0 ? "ANN_LOAD read failed" : "bad trailer or truncated file";
        got += (size_t)nr;
    }
    return NULL;
}

static bool rt_ann_load(RtState *st, const char *path, bool use_mmap, uint64_t *out_h,
                        char *errcode, char *errbuf, size_t errsz) {
    if (w7_ann_validate_path((const uint8_t *)path, path ? (int64_t)strlen(path) : 0, 0) != 0) {
        return ANN_ERR("ERR_INVALID_ARG", "ANN_LOAD path must be absolute");
    }
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) return ANN_ERR(pcode, pmsg);
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return ANN_ERR("ERR_IO", "ANN_LOAD cannot open file");
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < RT_ANN_FILE_HDR + RT_ANN_TRAILER ||
        (uint64_t)sb.st_size > RT_MAX_SLOT_BYTES) {
        close(fd);
        return ANN_ERR("ERR_IO", "ANN_LOAD file too small, too large, or not regular");
    }
    size_t fsz = (size_t)sb.st_size;
    void *map = NULL;
    uint8_t *hbuf = NULL;
    RtAnnIndex *ix = NULL;
    const char *why = rt_ann_load_bytes(fd, fsz, use_mmap ? &map : NULL, &hbuf);
    close(fd);
    if (why) goto fail;
    RtAnnCrcProbe pr = {.b = use_mmap ? (const uint8_t *)map : hbuf, .fsz = fsz};
    RtAnnValidateProbe vp = {.b = pr.b, .fsz = fsz, .h = &pr.h};
    why = k_rt_ann_sigbus;
    if (!use_mmap) rt_ann_read_crc(&pr);
    else if (!rt_ann_read_crc_guarded(&pr)) goto fail;
    why = rt_ann_load_err_msg(pr.hrc);
    if (pr.hrc != 0) goto fail;
    int slot = rt_ann_alloc_index(st);
    if (slot < 0) {
        why = "ANN index table full";
        goto fail;
    }
    /* Own the mapping from here on: rt_ann_release() skips borrowed pointers and unmaps it. */
    ix = &g_rt_ann[slot];
    ix->map_base = map;
    ix->map_len = map ? fsz : 0u;
    ix->type = (int)pr.h.type;
    ix->metric = (int)pr.h.metric;
    ix->d = pr.h.d;
    ix->seed = pr.h.seed;
    ix->iters = (int)pr.h.iters;
    ix->store_raw = pr.h.flags == 1u;
    ix->trained = true;
    ix->readonly = use_mmap;
    why = k_rt_ann_sigbus;
    if (!use_mmap) rt_ann_validate(&vp);
    else if (!rt_ann_validate_guarded(&vp)) goto fail;
    why = rt_ann_load_err_msg(vp.vrc);
    if (vp.vrc != 0 || !rt_ann_load_materialize(ix, vp.b, fsz, &pr.h, &vp.pl, use_mmap, &why)) goto fail;
    ix->ntotal = pr.h.ntotal;
    free(hbuf);
    *out_h = rt_ann_make_handle(slot, ix->gen);
    return true;
fail:
    free(hbuf);
    if (ix) rt_ann_release(ix);
    else if (map) munmap(map, fsz);
    return ANN_ERR(strcmp(why, "OOM") == 0 ? "ERR_OOM" :
                      strcmp(why, "ANN index table full") == 0 ? "ERR_LIMIT" : "ERR_IO", why);
}

/* -------------------------------------------------------------------------
 * RPC verbs
 * ------------------------------------------------------------------------- */

/* Resolves a CPU tensor handle of dtype dt; cnt >= 0 also requires exactly that many elements. */
static const RtSlot *rt_ann_slot_arg(RtState *st, const char *tok, RtDtype dt, int64_t cnt, const char *what,
                                     char *errcode, char *errbuf, size_t errsz) {
    uint64_t h = 0;
    const char *code = NULL;
    const RtSlot *s = NULL;
    if (w7_ann_parse_handle_tok((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)&h, 8) != 1) code = "ERR_PARSE";
    else if (!(s = rt_lookup_handle(st, h))) code = "ERR_STALE_HANDLE";
    else if (s->is_cuda || s->dtype != dt) code = "ERR_DTYPE";
    else if (cnt >= 0 && s->numel != cnt) code = "ERR_INVALID_ARG";
    if (!code) return s;
    ANN_ERR(code, what);
    return NULL;
}

static size_t rt_ann_bytes(const RtAnnIndex *ix) {
    size_t b = ix->centroids ? (size_t)ix->nlist * (size_t)ix->d * 8u : 0u;
    if (ix->codebooks) b += (size_t)ix->pq_m * RT_ANN_PQ_KSUB * (size_t)ix->pq_dsub * 8u;
    b += (size_t)w7_ann_bytes_lists((const uint8_t *)ix->lists, ix->nlist * (int64_t)sizeof(RtAnnList),
                                    ix->nlist, ix->d, ix->pq_m);
    if (ix->type == RT_ANN_HNSW) {
        const RtAnnHnsw *g = &ix->hnsw;
        b += (size_t)w7_ann_bytes_hnsw(g->cap, g->up_cap, ix->d, g->M, g->M0);
        if (g->up_off) b += sizeof(*g->up_off); /* terminal offset */
    }
    return b;
}

typedef enum {
    ANN_CREATE = 0, ANN_LOAD = 1, ANN_FREE = 2, ANN_INFO = 3, ANN_TRAIN = 4,
    ANN_ADD = 5, ANN_SEARCH = 6, ANN_SAVE = 7, ANN_EXPORT = 8
} RtAnnVerb;

#define ANN_FAIL(c, m) return (ANN_ERR(c, m), -1)
#define ANN_TOK(i) (const uint8_t *)toks[i], (int64_t)strlen(toks[i])

/* Allocates an output tensor for verb results; the failure text comes from the slot allocator. */
static void *rt_ann_out_slot(RtState *st, RtDtype dt, int64_t n, uint64_t *h,
                             char *errcode, char *errbuf, size_t errsz) {
    char eb[128];
    int s = rt_alloc_slot(st, dt, n, h, eb, sizeof(eb));
    if (s >= 0) return st->slots[s].host_ptr;
    ANN_ERR("ERR_OOM", eb);
    return NULL;
}

static int rt_ann_op_create(RtState *st, char **toks, int ntoks, char *payload, size_t psz,
                            char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_err[6][2] = {
        {NULL, NULL}, {"ERR_PARSE", "unknown ANN index type"}, {"ERR_PARSE", "unknown ANN metric (l2|ip)"},
        {"ERR_INVALID_ARG", "ANN d out of range"}, {"ERR_INVALID_ARG", "bad ANN_CREATE option"},
        {"ERR_INVALID_ARG", "IVF-PQ needs nbits=8 and d divisible by m"}
    };
    if (ntoks < 6) ANN_FAIL("ERR_PARSE", "ANN_CREATE expects type metric d [k=v...]");
    W7AnnCreateCfg cfg = {0};
    int64_t rc = w7_ann_parse_create_base(ANN_TOK(3), ANN_TOK(4), ANN_TOK(5), (uint8_t *)&cfg, (int64_t)sizeof(cfg));
    for (int i = 6; rc == 0 && i < ntoks; ++i) {
        if (w7_ann_parse_create_opt(ANN_TOK(i), (uint8_t *)&cfg, (int64_t)sizeof(cfg)) != 0) rc = 4;
    }
    if (rc == 0 && w7_ann_finalize_create((const uint8_t *)&cfg, (int64_t)sizeof(cfg)) != 0) rc = 5;
    if (rc != 0) ANN_FAIL(k_err[(rc >= 1 && rc <= 5) ? rc : 4][0], k_err[(rc >= 1 && rc <= 5) ? rc : 4][1]);
    RT_W7_ANN_UNPOISON(&cfg, sizeof(cfg));
    int slot = rt_ann_alloc_index(st);
    if (slot < 0) ANN_FAIL("ERR_LIMIT", "ANN index table full");
    RtAnnIndex *ix = &g_rt_ann[slot];
    ix->type = (int)cfg.type;
    ix->metric = (int)cfg.metric;
    ix->d = cfg.d;
    ix->seed = (uint64_t)cfg.seed;
    ix->iters = (int)cfg.iters;
    ix->nlist = (cfg.type == RT_ANN_FLAT) ? 1 : (cfg.type == RT_ANN_HNSW ? 0 : cfg.nlist);
    ix->trained = (cfg.type == RT_ANN_FLAT || cfg.type == RT_ANN_HNSW);
    if (cfg.type == RT_ANN_IVF_PQ) {
        ix->pq_m = (int)cfg.pq_m;
        ix->pq_nbits = 8;
        ix->pq_dsub = (int)(cfg.d / cfg.pq_m);
        ix->store_raw = cfg.store != 0;
    } else if (cfg.type == RT_ANN_HNSW) {
        ix->hnsw.M = (int)cfg.hnsw_m;
        ix->hnsw.M0 = (int)(2 * cfg.hnsw_m);
        ix->hnsw.efc = (int)cfg.efc;
    }
    if (ix->nlist > 0 && !(ix->lists = (RtAnnList *)calloc((size_t)ix->nlist, sizeof(RtAnnList)))) {
        rt_ann_release(ix);
        ANN_FAIL("ERR_OOM", "OOM allocating lists");
    }
    snprintf(payload, psz, "%" PRIu64, rt_ann_make_handle(slot, ix->gen));
    return 1;
}

static int rt_ann_op_search(RtState *st, RtAnnIndex *ix, char **toks, int ntoks, char *payload, size_t psz,
                            char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_err[11][2] = {
        {NULL, NULL}, {"ERR_PARSE", "ANN_SEARCH expects index q nq k [k=v...]"},
        {"ERR_INVALID_ARG", "index is not trained"},
        {"ERR_INVALID_ARG", "ANN_SEARCH needs 1 <= k <= min(ntotal, 65536)"}, {"ERR_RANGE", "nq*k overflow"},
        {"ERR_INVALID_ARG", "nprobe must be <= nlist"}, {"ERR_INVALID_ARG", "rerank only applies to ivf_pq"},
        {"ERR_INVALID_ARG", "rerank must be >= k"}, {"ERR_INVALID_ARG", "rerank needs store=1 or rerank_src"},
        {"ERR_RANGE", "rerank_src has fewer rows than max id + 1"},
        {"ERR_INVALID_ARG", "rerank_src requires rerank > 0"}
    };
    W7AnnSearchCfg sc = {.nprobe = 1, .ef = 16};
    RtAnnSearchCtx c = {.ix = ix};
    /* Shape errors come before option errors, and option errors before cross-field ones. */
#define ANN_VALIDATE() w7_ann_validate_search(ix->type, ix->trained ? 1 : 0, ix->ntotal, ix->d, ix->nlist, \
                                              ix->store_raw ? 1 : 0, ix->max_id, (uint8_t *)&sc, (int64_t)sizeof(sc))
    int64_t rc = ntoks < 7 || !rt_parse_i64(toks[5], &sc.nq) || !rt_parse_i64(toks[6], &sc.k) ? 1 : ANN_VALIDATE();
    if (rc >= 1 && rc <= 4) ANN_FAIL(k_err[rc][0], k_err[rc][1]);
    for (int i = 7; i < ntoks; ++i) {
        int64_t kind = w7_ann_parse_search_opt(ANN_TOK(i), (uint8_t *)&sc, (int64_t)sizeof(sc));
        if (kind == 0) continue;
        if (kind != 2 && kind != 3) ANN_FAIL("ERR_INVALID_ARG", "bad ANN_SEARCH option");
        const RtSlot *s = rt_ann_slot_arg(st, toks[i] + (kind == 2 ? 7 : 11), kind == 2 ? DT_U8 : DT_F32, -1,
                                          kind == 2 ? "ANN filter must be a live cpu u8 bitmap"
                                                    : "ANN rerank_src must be a live cpu f32 tensor", ANN_ERRS);
        if (!s) {
            if (errcode && strcmp(errcode, "ERR_PARSE") == 0) strcpy(errcode, "ERR_STALE_HANDLE");
            return -1;
        }
        if (kind == 2) {
            if (s->numel > (INT64_MAX / 8)) ANN_FAIL("ERR_INVALID_ARG", "bad ANN_SEARCH option");
            c.filter = (const uint8_t *)s->host_ptr;
            c.fbits = s->numel * 8;
            sc.has_filter = 1;
        } else {
            if (s->numel % ix->d != 0) ANN_FAIL("ERR_INVALID_ARG", "rerank_src numel must be rows*d");
            c.rr_src = (const float *)s->host_ptr;
            c.rr_rows = sc.rr_rows = s->numel / ix->d;
            sc.has_rr_src = 1;
        }
    }
    rc = ANN_VALIDATE();
#undef ANN_VALIDATE
    if (rc != 0) ANN_FAIL(k_err[(rc >= 1 && rc <= 10) ? rc : 1][0], k_err[(rc >= 1 && rc <= 10) ? rc : 1][1]);
    RT_W7_ANN_UNPOISON(&sc, sizeof(sc));
    c.nq = sc.nq;
    c.k = sc.k;
    c.nprobe = sc.nprobe;
    c.ef = sc.ef;
    c.rerank = sc.rerank;
    const RtSlot *q = rt_ann_slot_arg(st, toks[4], DT_F32, sc.cnt,
                                      "ANN_SEARCH q must be a cpu f32 tensor of nq*d", ANN_ERRS);
    if (!q) return -1;
    c.q = (const float *)q->host_ptr;
    if (!rt_ann_check_finite(c.q, sc.cnt)) ANN_FAIL("ERR_INVALID_ARG", "ANN_SEARCH q has non-finite values");
    uint64_t hd = 0, hl = 0;
    if ((c.out_d = (float *)rt_ann_out_slot(st, DT_F32, sc.outn, &hd, ANN_ERRS)) &&
        (c.out_l = (int64_t *)rt_ann_out_slot(st, DT_I64, sc.outn, &hl, ANN_ERRS)) &&
        rt_ann_search(st, ix, &c, ANN_ERRS)) {
        snprintf(payload, psz, "%" PRIu64 " %" PRIu64, hd, hl);
        return 1;
    }
    if (hl) rt_free_slot_idx(st, rt_handle_slot(hl));
    if (hd) rt_free_slot_idx(st, rt_handle_slot(hd));
    return -1;
}

static int rt_ann_index_op(RtState *st, RtAnnIndex *ix, RtAnnVerb op, char **toks, int ntoks,
                           char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    static const char *const k_type[4] = {"flat", "ivf_flat", "ivf_pq", "hnsw"};
    int64_t n = 0, cnt = 0, rc = 0;
    switch (op) {
    case ANN_FREE:
        if (ntoks != 4) ANN_FAIL("ERR_PARSE", "ANN_FREE expects index");
        rt_ann_release(ix);
        payload[0] = '\0';
        return 1;
    case ANN_INFO:
        if (ntoks != 4) ANN_FAIL("ERR_PARSE", "ANN_INFO expects index");
        snprintf(payload, psz,
                 "type=%s metric=%s d=%" PRId64 " ntotal=%" PRId64 " trained=%d readonly=%d nlist=%" PRId64
                 " pq_m=%d nbits=%d store=%d hnsw_m=%d efc=%d max_level=%d max_id=%" PRId64 " bytes=%zu",
                 k_type[ix->type & 3], ix->metric == RT_ANN_L2 ? "l2" : "ip", ix->d, ix->ntotal,
                 ix->trained ? 1 : 0, ix->readonly ? 1 : 0, ix->nlist, ix->pq_m, ix->pq_nbits,
                 ix->store_raw ? 1 : 0, ix->hnsw.M, ix->hnsw.efc, ix->hnsw.max_level, ix->max_id, rt_ann_bytes(ix));
        return 1;
    case ANN_TRAIN:
    case ANN_ADD: {
        const bool add = op == ANN_ADD;
        rc = ntoks == (add ? 7 : 6) && rt_parse_i64(toks[5], &n)
            ? w7_ann_validate_train_add(add ? 1 : 0, ix->readonly ? 1 : 0, ix->d, n, (uint8_t *)&cnt, 8) : 1;
        if (rc == 2) ANN_FAIL("ERR_INVALID_ARG", "index is read-only (mmap load)");
        if (rc != 0)
            ANN_FAIL("ERR_PARSE", add ? "ANN_ADD expects index x n ids|none" : "ANN_TRAIN expects index x n>=1");
        const char *xmsg = add ? "ANN_ADD x must be a cpu f32 tensor of n*d"
                               : "ANN_TRAIN x must be a cpu f32 tensor of n*d";
        const RtSlot *x = rt_ann_slot_arg(st, toks[4], DT_F32, cnt, xmsg, ANN_ERRS);
        const RtSlot *ids = NULL;
        if (!x) return -1;
        if (add && strcmp(toks[6], "none") != 0 &&
            !(ids = rt_ann_slot_arg(st, toks[6], DT_I64, n, "ANN_ADD ids must be a cpu i64 tensor of n", ANN_ERRS)))
            return -1;
        if (!rt_ann_check_finite((const float *)x->host_ptr, cnt))
            ANN_FAIL("ERR_INVALID_ARG", add ? "ANN_ADD x has non-finite values" : "ANN_TRAIN x has non-finite values");
        if (!(add ? rt_ann_add(st, ix, (const float *)x->host_ptr, n, ids ? (const int64_t *)ids->host_ptr : NULL,
                               ANN_ERRS)
                  : rt_ann_train(st, ix, (const float *)x->host_ptr, n, ANN_ERRS))) return -1;
        snprintf(payload, psz, "%" PRId64, add ? ix->ntotal : n);
        return 1;
    }
    case ANN_SEARCH:
        return rt_ann_op_search(st, ix, toks, ntoks, payload, psz, ANN_ERRS);
    case ANN_SAVE: {
        if (ntoks != 5) ANN_FAIL("ERR_PARSE", "ANN_SAVE expects index path");
        uint64_t bytes = 0;
        if (!rt_ann_save(st, ix, toks[4], &bytes, ANN_ERRS)) return -1;
        snprintf(payload, psz, "%" PRIu64, bytes);
        return 1;
    }
    case ANN_EXPORT: {
        if (ntoks != 5) ANN_FAIL("ERR_PARSE", "ANN_EXPORT expects index centroids|codebook");
        rc = w7_ann_validate_export(ANN_TOK(4), ix->trained ? 1 : 0, ix->centroids ? 1 : 0, ix->codebooks ? 1 : 0,
                                    ix->nlist, ix->d, ix->pq_m, ix->pq_dsub, (uint8_t *)&cnt, 8);
        if (rc <= 0) ANN_FAIL("ERR_INVALID_ARG", "nothing to export (untrained or wrong type)");
        uint64_t h = 0;
        void *dst = rt_ann_out_slot(st, DT_F32, cnt, &h, ANN_ERRS);
        if (!dst) return -1;
        memcpy(dst, rc == 1 ? ix->centroids : ix->codebooks, (size_t)cnt * sizeof(float));
        snprintf(payload, psz, "%" PRIu64, h);
        return 1;
    }
    default:
        ANN_FAIL("ERR_PARSE", "unknown verb");
    }
}

/* Keep the cold ANN handlers out of the common RPC stack frame. */
RT_NOINLINE static int rt_ann_dispatch_impl(RtState *st, const char *verb, char **toks, int ntoks,
                                char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    int64_t op = w7_ann_match_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (op < 0) return 0;
    if (st->is_cuda) ANN_FAIL("ERR_UNSUPPORTED", "ANN verbs require the cpu backend");
    if (op == ANN_CREATE) return rt_ann_op_create(st, toks, ntoks, payload, psz, ANN_ERRS);
    uint64_t h = 0;
    if (op == ANN_LOAD) {
        if (ntoks != 4 && ntoks != 5) ANN_FAIL("ERR_PARSE", "ANN_LOAD expects path [mmap=0|1]");
        int64_t mm = 0;
        if (ntoks == 5 && w7_ann_parse_load_opt(ANN_TOK(4), (uint8_t *)&mm, 8) != 0)
            ANN_FAIL("ERR_INVALID_ARG", "bad ANN_LOAD option");
        if (!rt_ann_load(st, toks[3], mm == 1, &h, ANN_ERRS)) return -1;
        snprintf(payload, psz, "%" PRIu64, h);
        return 1;
    }
    /* Every remaining verb names an index first. */
    if (ntoks < 4) ANN_FAIL("ERR_PARSE", "ANN verb expects an index handle");
    if (!rt_parse_u64(toks[3], &h)) ANN_FAIL("ERR_PARSE", "bad ANN index handle");
    RtAnnIndex *ix = rt_ann_lookup(h);
    if (!ix) ANN_FAIL("ERR_STALE_HANDLE", "stale ANN index handle");
    return rt_ann_index_op(st, ix, (RtAnnVerb)op, toks, ntoks, payload, psz, ANN_ERRS);
}
#undef ANN_TOK
#undef ANN_FAIL
#undef ANN_ERR

/* Returns 0 when verb is not an ANN verb, 1 on success (payload set), -1 on error. */
RT_NOINLINE static int rt_ann_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                               char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "ANN_", 4) != 0) return 0;
    if (ntoks < 3) return 0;
    return rt_ann_dispatch_impl(st, verb, toks, ntoks, payload, psz, ANN_ERRS);
}

#undef ANN_ERRS

#if defined(__clang__)
#pragma float_control(pop)
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#endif
