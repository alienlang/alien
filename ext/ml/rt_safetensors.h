#ifndef ALIEN_ML_RT_SAFETENSORS_H
#define ALIEN_ML_RT_SAFETENSORS_H

/* -------------------------------------------------------------------------
 * Zero-copy safetensors loader / writer (Wave 3 B1)
 *
 * File layout: u64 LE header length N, N bytes of UTF-8 JSON, then the raw tensor bytes.
 * The file is mmap'd read-only. The header is validated strictly before any tensor can
 * be addressed:
 *   - 2 <= N <= 100 MiB and N <= file size - 8; the JSON starts with '{' and may only be
 *     followed by whitespace padding;
 *   - one top-level object, member names are validated UTF-8 JSON strings of at most 4096 bytes
 *     (escapes and surrogate pairs decoded, raw control characters / U+0000 / overlong forms
 *     rejected); metadata strings are validated the same way and bounded only by the header size;
 *   - "__metadata__" must map strings to strings; every other member is a tensor object
 *     with exactly the keys "dtype", "shape" and "data_offsets" (each once);
 *   - dtype is a safetensors dtype, rank <= 8, dims and offsets are plain JSON unsigned
 *     integers (no sign, fraction, exponent or leading zeros), prod(shape) * itemsize is
 *     computed with overflow checks and must equal end - begin;
 *   - tensor names are unique, and the data offsets tile [0, data_len) exactly in order
 *     (no gaps, overlaps or trailing bytes: the reference implementation's rule).
 * Reads from the mapping run under a SIGBUS guard and re-check the file size, so a file
 * truncated after SAFETENSORS_OPEN fails the request instead of killing the daemon.
 *
 * Uploads stream the mapping through two pinned staging buffers (cuMemAllocHost) with
 * cuMemcpyHtoDAsync double buffering on the session stream. LOAD_QUANT_W4 quantizes
 * rows on the GPU (symmetric INT4, per-group FP32 scale = amax / 7, zero point 8) and
 * packs them with the S18 W4T packer, so the result feeds W4T_GEMV and L3_W4_GEMM directly.
 *
 * RPC verbs (rt_safetensors_try_dispatch). Path and name tokens are percent-decoded;
 * "#<i>" addresses tensor i in header order.
 *   SAFETENSORS_OPEN path                      -> "fid ntensors data_bytes header_bytes"
 *   SAFETENSORS_LIST fid start max             -> "total next {i:name:DTYPE:d0xd1:nbytes}..."
 *   SAFETENSORS_INFO fid name                  -> "i DTYPE rank d0xd1 nbytes file_offset"
 *   SAFETENSORS_LOAD fid name dtype|raw        -> new slot handle (f32/bf16/f16 converted on GPU)
 *   SAFETENSORS_LOAD_INTO fid name dst elem_off-> copies into an existing slot at an element offset
 *   SAFETENSORS_LOAD_QUANT_W4 fid packed scales codes group name...  (rows concatenated)
 *   SAFETENSORS_CLOSE fid
 *   SAFETENSORS_SAVE_BEGIN path               -> "wid"
 *   SAFETENSORS_SAVE_ADD wid name[:d0xd1...] handle
 *   SAFETENSORS_SAVE_COMMIT wid               -> "total_bytes" (tmp file + rename)
 *   SAFETENSORS_SAVE_ABORT wid
 *   SAFETENSORS_STAT                          -> open files, writers, bytes/time loaded, pinned bytes
 * None of these verbs may run during CUDA Graph capture.
 *
 * File paths (OPEN, SAVE_BEGIN/COMMIT) are confined by rt_path_guard.h: relative paths resolve beneath the session
 * directory, and absolute paths must lie under the session dir, /tmp, $TMPDIR or $ALIEN_ML_PATH_ROOTS, with no ".."
 * and no symlinks below the root (ALIEN_ML_ALLOW_UNSAFE_PATHS=1 restores unconfined paths). Saved files are created
 * 0600 and only replace an absent file or a regular file the daemon owns. SAVE_ADD keeps a running lower bound of the
 * header size and rejects a writer whose header would exceed the 100 MiB loader limit; duplicate names are found
 * through a hash index.
 *
 * Pure-Alien PTX emitted into build-time overlay rt_safetensors_ptx.h by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_safetensors.aln;
 * 2 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include "rt_path_guard.h"
#include <setjmp.h>
#include <stddef.h>
#include <sys/mman.h>

#define RT_ST_MAX_FILES 16
#define RT_ST_MAX_SHARDS 256u
#define RT_ST_MAX_WRITERS 4
#define RT_ST_MAX_WRITER_TENSORS 65536
#define RT_ST_MAX_HEADER (100ULL * 1024ULL * 1024ULL)
#define RT_ST_MAX_TENSORS 1048576u
#define RT_ST_MAX_RANK 8
#define RT_ST_MAX_NAME 4096u
#define RT_ST_CHUNK ((size_t)32 * 1024 * 1024)
#define RT_ST_PAYLOAD 65536
#define RT_ST_IDX_POOL_HDR 141600u

#ifndef RT_CUDA_ERROR_DIST_TIMEOUT
#define RT_CUDA_ERROR_DIST_TIMEOUT ((CUresult)0x7fff0d17)
#endif

#if defined(__GNUC__) || defined(__clang__)
#define RT_ST_UNUSED __attribute__((unused))
#else
#define RT_ST_UNUSED
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_safetensors_ptx.h"
#endif

/* ---------------------------------------------------------------------------
 * Pinned flat C-ABI structs shared with rt_safetensors_*leaves.aln
 * ------------------------------------------------------------------------- */
typedef struct {
    uint64_t pos, out_len;
    int64_t err_code;
    uint64_t val;
} RtStpLexState;
typedef struct {
    int64_t err_code;
    uint64_t n_tensors, name_bytes, n_shards, shard_bytes;
} RtStpPrescanOut;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, shard, dtype, rank;
    uint64_t shape[RT_ST_MAX_RANK], numel, begin, end;
} RtStpTensorRec;
typedef struct {
    int64_t err_code;
    uint64_t err_idx, err_a, err_b;
} RtStpParseDiag;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, shard;
} RtStpIdxEnt;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, pad;
} RtStpShardRec;

typedef struct {
    int64_t src_dtype, dst_dtype, dst_flags;
    uint64_t dst_numel, t_numel, elem_off, t_nbytes, pad;
} RtStLoadReq;
typedef struct {
    int64_t err_code, same, sc, dc;
    uint64_t threads;
} RtStLoadPlan;
typedef struct {
    uint64_t rows, src_row_bytes, col_byte_off, copy_bytes, dst_row_bytes, map_len_rem;
} RtStStridedReq;
typedef struct {
    uint64_t base_len;
    int64_t sliced;
    uint64_t r0, nr, c0, nc;
} RtStQuantTok;
typedef struct {
    int64_t dtype, rank;
    uint64_t s0, s1, nr, nc;
} RtStQuantSrcDesc;
typedef struct {
    uint64_t slot_id, dev_ptr, nbytes, numel;
    int64_t flags_dt;
} RtStQuantSlotDesc;
typedef struct {
    int64_t group, nnames;
    RtStQuantSlotDesc packed, scales, codes;
} RtStQuantW4Req;
typedef struct {
    int64_t err_code, err_idx;
    uint64_t n_rows, k_cols, padded_k, words, code_words, nscales, max_bytes;
} RtStQuantW4Plan;
typedef struct {
    int64_t group, t_dtype, t_rank;
    uint64_t t_s0, t_s1, r0, nr, c0, nc;
    RtStQuantSlotDesc codes, scales;
} RtStQuantSliceReq;
typedef struct {
    int64_t err_code, sdt;
    uint64_t code_words, nscales, es, dst_row_bytes, src_row_bytes, chunk_rows;
    int64_t full_cols;
} RtStQuantSlicePlan;
typedef struct {
    int64_t t_dtype, t_rank;
    uint64_t t_s0, t_s1, r0, nr, c0, nc, dst_numel;
    int64_t dst_dtype, dst_flags;
    uint64_t pad;
} RtStLoadSliceReq;
typedef struct {
    int64_t err_code;
    uint64_t es, src_row_bytes, copy_bytes;
    int64_t full_cols;
} RtStLoadSlicePlan;
typedef struct {
    uint64_t name_off;
    uint32_t name_len, rank;
    uint64_t shape[RT_ST_MAX_RANK], handle;
} RtStWriterRec;
typedef struct {
    char *name;
    uint32_t name_len;
    uint8_t rank;
    uint64_t shape[RT_ST_MAX_RANK];
    uint64_t handle;
} RtStWriterEntry;
typedef struct {
    int64_t dtype;
    uint64_t numel, nbytes;
} RtStWriteSlot;
typedef struct {
    int64_t err_code;
    uint64_t err_idx, err_a, err_b, header_len, data_bytes;
} RtStWritePlan;
typedef struct {
    uint64_t idx;
    uint32_t dtype, rank;
    uint64_t shape[RT_ST_MAX_RANK], nbytes, file_off;
} RtStFmtTensor;

_Static_assert(sizeof(RtStpLexState) == 32 && offsetof(RtStpLexState, val) == 24, "StpLexState layout");
_Static_assert(sizeof(RtStpPrescanOut) == 40 && offsetof(RtStpPrescanOut, shard_bytes) == 32, "StpPrescanOut layout");
_Static_assert(sizeof(RtStpTensorRec) == 112 && offsetof(RtStpTensorRec, name_off) == 0 &&
                   offsetof(RtStpTensorRec, name_len) == 8 && offsetof(RtStpTensorRec, shard) == 12 &&
                   offsetof(RtStpTensorRec, dtype) == 16 && offsetof(RtStpTensorRec, rank) == 20 &&
                   offsetof(RtStpTensorRec, shape) == 24 && offsetof(RtStpTensorRec, numel) == 88 &&
                   offsetof(RtStpTensorRec, begin) == 96 && offsetof(RtStpTensorRec, end) == 104,
               "StpTensorRec layout");
_Static_assert(sizeof(RtStpParseDiag) == 32 && offsetof(RtStpParseDiag, err_b) == 24, "StpParseDiag layout");
_Static_assert(sizeof(RtStpIdxEnt) == 16 && offsetof(RtStpIdxEnt, name_off) == 0 &&
                   offsetof(RtStpIdxEnt, name_len) == 8 && offsetof(RtStpIdxEnt, shard) == 12,
               "StpIdxEnt layout");
_Static_assert(sizeof(RtStpShardRec) == 16 && offsetof(RtStpShardRec, name_len) == 8, "StpShardRec layout");
_Static_assert(sizeof(RtStLoadReq) == 64 && sizeof(RtStLoadPlan) == 40, "StLoadReq/Plan layout");
_Static_assert(sizeof(RtStStridedReq) == 48 && sizeof(RtStQuantTok) == 48, "StStridedReq/StQuantTok layout");
_Static_assert(sizeof(RtStQuantSrcDesc) == 48 && sizeof(RtStQuantSlotDesc) == 40, "StQuantSrc/SlotDesc layout");
_Static_assert(sizeof(RtStQuantW4Req) == 136 && offsetof(RtStQuantW4Req, packed) == 16 && sizeof(RtStQuantW4Plan) == 72,
               "StQuantW4Req/Plan layout");
_Static_assert(sizeof(RtStQuantSliceReq) == 152 && offsetof(RtStQuantSliceReq, codes) == 72 &&
                   sizeof(RtStQuantSlicePlan) == 72,
               "StQuantSliceReq/Plan layout");
_Static_assert(sizeof(RtStLoadSliceReq) == 96 && sizeof(RtStLoadSlicePlan) == 40, "StLoadSliceReq/Plan layout");
_Static_assert(sizeof(RtStWriterRec) == 88 && offsetof(RtStWriterRec, name_off) == 0 &&
                   offsetof(RtStWriterRec, name_len) == 8 && offsetof(RtStWriterRec, rank) == 12 &&
                   offsetof(RtStWriterRec, shape) == 16 && offsetof(RtStWriterRec, handle) == 80,
               "StWriterEntry layout");
_Static_assert(sizeof(RtStWriteSlot) == 24 && sizeof(RtStWritePlan) == 48, "StWriteSlot/Plan layout");
_Static_assert(sizeof(RtStFmtTensor) == 96 && offsetof(RtStFmtTensor, idx) == 0 &&
                   offsetof(RtStFmtTensor, dtype) == 8 && offsetof(RtStFmtTensor, rank) == 12 &&
                   offsetof(RtStFmtTensor, shape) == 16 && offsetof(RtStFmtTensor, nbytes) == 80 &&
                   offsetof(RtStFmtTensor, file_off) == 88,
               "StFmtTensor layout");

#ifndef ALIEN_ML_HAVE_W3A_LEAVES
#error                                                                                                                 \
    "ext/ml/rt_safetensors.h requires -DALIEN_ML_HAVE_W3A_LEAVES + rt_safetensors_parse_leaves.o + rt_safetensors_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES
#error                                                                                                                 \
    "ext/ml/rt_safetensors.h requires -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES + rt_w8e_io_ckpt_leaves_{a,b,c}.o"
#endif
typedef struct {
    uint32_t off, slen;
} W8eStSpan;
_Static_assert(sizeof(W8eStSpan) == 8 && offsetof(W8eStSpan, slen) == 4, "W8eStSpan layout");
_Static_assert(RT_ST_MAX_FILES == 16 && RT_ST_MAX_SHARDS == 256u && RT_ST_MAX_WRITERS == 4 &&
                   RT_ST_MAX_WRITER_TENSORS == 65536 && RT_ST_MAX_HEADER == 100ULL * 1024ULL * 1024ULL &&
                   RT_ST_MAX_TENSORS == 1048576u && RT_ST_IDX_POOL_HDR == 141600u,
               "RtSt W8E constants pin");
_Static_assert(sizeof(RtSlot) == 224 && RT_MAX_SLOTS == 32768 && RT_HANDLE_SLOT_BITS == 15 &&
                   offsetof(RtSlot, in_use) == 0 && offsetof(RtSlot, gen) == 8 && offsetof(RtSlot, dtype) == 20 &&
                   offsetof(RtSlot, numel) == 24 && offsetof(RtSlot, nbytes) == 32 &&
                   offsetof(RtSlot, is_cuda) == 48 && offsetof(RtSlot, is_kv_pool) == 49 &&
                   offsetof(RtSlot, is_mmap) == 52 && offsetof(RtSlot, is_readonly) == 54 &&
                   offsetof(RtSlot, is_optim_state) == 56 && offsetof(RtSlot, host_ptr) == 96 &&
                   offsetof(RtSlot, dev_ptr) == 104 && offsetof(RtSlot, last_use_epoch) == 160,
               "RtSlot ABI layout for W8E safetensors leaves");
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 &&
                   DT_BOOL == 6 && DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9,
               "RtDtype enum pin for W8E safetensors leaves");
_Static_assert(offsetof(RtStWriteSlot, dtype) == 0 && offsetof(RtStWriteSlot, numel) == 8 &&
                   offsetof(RtStWriteSlot, nbytes) == 16 && offsetof(RtStQuantSlotDesc, slot_id) == 0 &&
                   offsetof(RtStQuantSlotDesc, dev_ptr) == 8 && offsetof(RtStQuantSlotDesc, nbytes) == 16 &&
                   offsetof(RtStQuantSlotDesc, numel) == 24 && offsetof(RtStQuantSlotDesc, flags_dt) == 32 &&
                   offsetof(RtStLoadReq, src_dtype) == 0 && offsetof(RtStLoadReq, dst_dtype) == 8 &&
                   offsetof(RtStLoadReq, dst_flags) == 16 && offsetof(RtStLoadReq, dst_numel) == 24 &&
                   offsetof(RtStLoadReq, t_numel) == 32 && offsetof(RtStLoadReq, elem_off) == 40 &&
                   offsetof(RtStLoadReq, t_nbytes) == 48 && offsetof(RtStLoadSliceReq, t_dtype) == 0 &&
                   offsetof(RtStLoadSliceReq, t_rank) == 8 && offsetof(RtStLoadSliceReq, t_s0) == 16 &&
                   offsetof(RtStLoadSliceReq, t_s1) == 24 && offsetof(RtStLoadSliceReq, r0) == 32 &&
                   offsetof(RtStLoadSliceReq, nr) == 40 && offsetof(RtStLoadSliceReq, c0) == 48 &&
                   offsetof(RtStLoadSliceReq, nc) == 56 && offsetof(RtStLoadSliceReq, dst_numel) == 64 &&
                   offsetof(RtStLoadSliceReq, dst_dtype) == 72 && offsetof(RtStLoadSliceReq, dst_flags) == 80,
               "RtSt W8E request/slot struct offsets");
extern int64_t w8e_st_sidetable_op(uint8_t *slots, int64_t slots_len, int64_t owner, int64_t fresh, int64_t op);
extern int64_t w8e_st_materialize_tensors(const uint8_t *recs, int64_t recs_len, uint8_t *ts_out, int64_t ts_len,
                                          int64_t n, int64_t pool_base);
extern int64_t w8e_st_table_op(const uint8_t *tbl, int64_t tbl_len, const uint8_t *tok, int64_t tok_len, uint8_t *io,
                               int64_t io_len);
extern int64_t w8e_st_parse_verb_args(const uint8_t *flat, int64_t flat_len, const uint8_t *spans, int64_t spans_len,
                                      uint8_t *out, int64_t out_len);
extern int64_t w8e_st_pread_partition(int64_t nbytes, int64_t tid, int64_t nt, uint8_t *out, int64_t out_len);
extern int64_t w8e_st_upload_plan(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len);
extern int64_t w8e_st_quant_upload_geom(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len);
extern int64_t w8e_st_join_shard_path(const uint8_t *path, int64_t path_len, const uint8_t *sname, int64_t sname_len,
                                      uint8_t *out, int64_t out_len);
extern int64_t w8e_st_index_bucket_shards(const uint8_t *ents, int64_t ents_len, uint8_t *heads, int64_t heads_len,
                                          uint8_t *nexts, int64_t nexts_len);
extern int64_t w8e_st_writer_grow_plan(const uint8_t *in, int64_t in_len, const uint8_t *tok, int64_t tok_len,
                                       uint8_t *out, int64_t out_len);
extern int64_t w8e_st_fmt_reply(const uint8_t *io, int64_t io_len, uint8_t *payload, int64_t payload_len);
extern int64_t w8e_st_lookup_name(const uint8_t *ts, int64_t tslen, const uint8_t *by, int64_t bylen,
                                  const uint8_t *pool, int64_t plen, const uint8_t *key, int64_t klen,
                                  int64_t n, int64_t pool_base, int64_t raw_hash);
extern int64_t w8e_st_bind_shard_tensors(const uint8_t *ents, int64_t elen, const uint8_t *nexts, int64_t nlen,
                                         const uint8_t *sh_ts, int64_t stlen, const uint8_t *sh_by, int64_t sblen,
                                         const uint8_t *sh_pool, int64_t splen, const uint8_t *name_pool, int64_t nplen,
                                         uint8_t *dst_ts, int64_t dtlen, const uint8_t *io, int64_t iolen);
extern int64_t w8e_st_prep_req(uint8_t *st_slots, int64_t slen, const uint8_t *tensor, int64_t tlen,
                               const uint8_t *io, int64_t iolen, uint8_t *out, int64_t olen);
extern int64_t w8e_st_resolve_slots(uint8_t *st_slots, int64_t slen, const uint8_t *src, int64_t srclen,
                                    uint8_t *out, int64_t olen, const uint8_t *io, int64_t ilen);
extern int64_t stp_as_pct_decode(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len);
extern int64_t stp_as_utf8_len(const uint8_t *in, int64_t in_len, int64_t pos);
extern int64_t stp_as_utf8_valid(const uint8_t *in, int64_t in_len);
extern int64_t stp_as_parse_hlen(const uint8_t *lenb, int64_t lenb_len, int64_t fsize);
extern int64_t stp_as_json_ws(const uint8_t *in, int64_t in_len, int64_t pos);
extern int64_t stp_as_json_string(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len, uint8_t *st,
                                  int64_t st_len);
extern int64_t stp_as_json_skip_val(const uint8_t *in, int64_t in_len, uint8_t *st, int64_t st_len, int64_t depth);
extern int64_t stp_as_hdr_prescan(const uint8_t *h, int64_t h_len, uint8_t *out, int64_t out_len);
extern int64_t stp_as_hdr_parse(const uint8_t *h, int64_t h_len, uint8_t *recs, int64_t recs_len, uint8_t *names,
                                int64_t names_len);
extern int64_t stp_as_hdr_validate_tile(uint8_t *recs, int64_t recs_len, uint8_t *order, int64_t order_len,
                                        uint8_t *diag, int64_t diag_len);
extern int64_t stp_as_sort_dedup_names(const uint8_t *recs, int64_t recs_len, const uint8_t *names, int64_t names_len,
                                       uint8_t *order, int64_t order_len);
extern int64_t stp_as_sort_dedup_idx(const uint8_t *ents, int64_t ents_len, const uint8_t *names, int64_t names_len,
                                     uint8_t *order, int64_t order_len);
extern int64_t stp_as_idx_prescan(const uint8_t *j, int64_t j_len, uint8_t *out, int64_t out_len);
extern int64_t stp_as_idx_parse(const uint8_t *j, int64_t j_len, uint8_t *ents, int64_t ents_len, uint8_t *pools,
                                int64_t pools_len);

extern int64_t st_as_float_code(int64_t dt);
extern int64_t st_as_raw_dtype(int64_t di);
extern int64_t st_as_match_verb(const uint8_t *op, int64_t len);
extern int64_t st_as_slots_overlap(int64_t ida, int64_t pa, int64_t na, int64_t idb, int64_t pb, int64_t nb);
extern int64_t st_as_plan_strided_rows(const uint8_t *req, int64_t req_len);
extern int64_t st_as_plan_load_tensor(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_parse_quant_tok(const uint8_t *tok, int64_t tok_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_validate_quant_win(int64_t s0, int64_t s1, int64_t r0, int64_t nr, int64_t c0, int64_t nc);
extern int64_t st_as_plan_quant_w4(const uint8_t *req, int64_t req_len, const uint8_t *srcs, int64_t srcs_len,
                                   uint8_t *out, int64_t out_len);
extern int64_t st_as_plan_quant_w4_slice(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_plan_load_slice(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t st_as_json_escaped_len(const uint8_t *s, int64_t len);
extern int64_t st_as_parse_shape_spec(const uint8_t *spec, int64_t spec_len, uint8_t *ent, int64_t ent_len);
extern int64_t st_as_writer_find(const uint8_t *idx, int64_t idx_len, const uint8_t *ents, int64_t ents_len,
                                 const uint8_t *pool, int64_t pool_len);
extern int64_t st_as_writer_rehash(uint8_t *idx, int64_t idx_len, const uint8_t *ents, int64_t ents_len,
                                   const uint8_t *pool, int64_t pool_len);
extern int64_t st_as_writer_put(uint8_t *idx, int64_t idx_len, const uint8_t *ents, int64_t ents_len,
                                const uint8_t *pool, int64_t pool_len);
extern int64_t st_as_writer_plan_header(uint8_t *ents, int64_t ents_len, const uint8_t *pool, int64_t pool_len,
                                        uint8_t *sp, int64_t sp_len);
extern int64_t st_as_writer_emit_header(const uint8_t *ents, int64_t ents_len, const uint8_t *sp, int64_t sp_len,
                                        uint8_t *out, int64_t out_len);
extern int64_t st_as_fmt_list_entry(const uint8_t *name, int64_t name_len, const uint8_t *meta, int64_t meta_len,
                                    uint8_t *out, int64_t out_len);
extern int64_t st_as_fmt_info(const uint8_t *meta, int64_t meta_len, uint8_t *out, int64_t out_len);

/* ---------------------------------------------------------------------------
 * Dtype metadata (referenced by external loader headers)
 * ------------------------------------------------------------------------- */
typedef struct {
    const char *name;
    uint8_t size;
    int rt;
} RtStDtypeInfo;

static const RtStDtypeInfo rt_st_dtypes[] = {
    {"BOOL", 1, DT_BOOL}, {"U8", 1, DT_U8}, {"I8", 1, -1}, {"F8_E4M3", 1, DT_U8}, {"F8_E5M2", 1, -1},
    {"I16", 2, -1}, {"U16", 2, -1}, {"F16", 2, DT_F16}, {"BF16", 2, DT_BF16}, {"I32", 4, DT_I32},
    {"U32", 4, DT_U32}, {"F32", 4, DT_F32}, {"I64", 8, DT_I64}, {"U64", 8, DT_U64}, {"F64", 8, DT_F64},
};
#define RT_ST_NDTYPES ((int)(sizeof(rt_st_dtypes) / sizeof(rt_st_dtypes[0])))

/* f32 / bf16 / f16 kernel codes for st_convert and st_quant_w4, or -1. */
static int rt_st_float_code(RtDtype dt) {
    return (int)st_as_float_code((int64_t)dt);
}
/* True iff two live CUDA slots refer to the same slot or overlapping byte ranges (incl. distinct DLPack views). */
static inline bool rt_st_slots_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    return st_as_slots_overlap((int64_t)(uintptr_t)a, (int64_t)(uint64_t)a->dev_ptr, (int64_t)(uint64_t)a->nbytes,
                               (int64_t)(uintptr_t)b, (int64_t)(uint64_t)b->dev_ptr, (int64_t)(uint64_t)b->nbytes) != 0;
}

/* ---------------------------------------------------------------------------
 * State
 * ------------------------------------------------------------------------- */
typedef struct {
    char *name;
    uint32_t name_len, shard;
    uint8_t dtype, rank;
    uint64_t shape[RT_ST_MAX_RANK], numel, begin, end;
} RtStTensor;
_Static_assert(sizeof(RtStTensor) == 112 && offsetof(RtStTensor, name) == 0 && offsetof(RtStTensor, name_len) == 8 &&
                   offsetof(RtStTensor, shard) == 12 && offsetof(RtStTensor, dtype) == 16 &&
                   offsetof(RtStTensor, rank) == 17 && offsetof(RtStTensor, shape) == 24 &&
                   offsetof(RtStTensor, numel) == 88 && offsetof(RtStTensor, begin) == 96 &&
                   offsetof(RtStTensor, end) == 104,
               "RtStTensor ABI layout");

typedef struct {
    int fd;
    uint8_t *map;
    size_t map_len;
    uint64_t header_len, data_off, data_len;
} RtStShard;

typedef struct {
    bool in_use;
    uint32_t gen;
    RtStShard *shards;
    uint32_t nshards;
    uint64_t header_len, data_len;
    RtStTensor *tensors;
    uint32_t n;
    uint32_t *by_name;
    char *name_pool;
    size_t name_pool_len;
} RtStFile;
_Static_assert(sizeof(RtStFile) == 80 && offsetof(RtStFile, in_use) == 0 && offsetof(RtStFile, gen) == 4,
               "RtStFile ABI layout");

typedef struct {
    bool in_use;
    uint32_t gen;
    char path[PATH_MAX];
    RtStWriterRec *entries;
    uint32_t n, cap;
    uint32_t *name_index; /* hcap u32 slots + 4 u32 scratch trailer for st_as_writer_find */
    uint32_t hcap;
    char *name_pool;
    size_t name_len, name_cap;
    uint64_t header_min;
} RtStWriter;
_Static_assert(sizeof(RtStWriter) >= 8 && sizeof(RtStWriter) <= 65536 && offsetof(RtStWriter, in_use) == 0 &&
                   offsetof(RtStWriter, gen) == 4,
               "RtStWriter ABI layout");

typedef struct {
    RtStFile files[RT_ST_MAX_FILES];
    RtStWriter writers[RT_ST_MAX_WRITERS];
    uint32_t next_gen;
    CUresult (*cuMemAllocHost_v2)(void **, size_t);
    CUresult (*cuMemFreeHost)(void *);
    void *pinned[2];
    CUevent ev[2];
    bool ev_pending[2], pinned_tried;
    CUmodule mod;
    CUfunction fn_convert, fn_quant;
    uint64_t tensors_loaded, bytes_loaded, bytes_saved;
    double load_seconds;
} RtStState;

#ifndef RT_STATE_HAS_SAFETENSORS
#define RT_ST_SIDETABLE_CAP 64
static pthread_mutex_t g_rt_st_mu = PTHREAD_MUTEX_INITIALIZER;
typedef struct {
    const RtState *owner;
    RtStState *state;
} RtStSideSlot;
_Static_assert(sizeof(RtStSideSlot) == 16 && offsetof(RtStSideSlot, owner) == 0 &&
                   offsetof(RtStSideSlot, state) == 8,
               "RtStSideSlot ABI layout");
static RtStSideSlot g_rt_st_slots[RT_ST_SIDETABLE_CAP];

/* Atomic sidetable ops: op=0 get, op=1 get-or-insert (returns existing state so caller frees unused fresh,
 * else registers fresh; NULL when table full), op=2 take (detaches state so teardown frees unreachable memory). */
static RtStState *rt_st_side_op(const RtState *st, RtStState *fresh, int64_t op) {
    pthread_mutex_lock(&g_rt_st_mu);
    int64_t r = w8e_st_sidetable_op((uint8_t *)g_rt_st_slots, (int64_t)sizeof(g_rt_st_slots),
                                    (int64_t)(uintptr_t)st, (int64_t)(uintptr_t)fresh, op);
    pthread_mutex_unlock(&g_rt_st_mu);
    return (RtStState *)(uintptr_t)(uint64_t)r;
}
RT_ST_UNUSED static RtStState *rt_st_side_get(const RtState *st) {
    return rt_st_side_op(st, NULL, 0);
}
RT_ST_UNUSED static RtStState *rt_st_side_take(const RtState *st) {
    return rt_st_side_op(st, NULL, 2);
}
#endif

RT_ST_UNUSED static RtStState *rt_st_state(RtState *st) {
#ifdef RT_STATE_HAS_SAFETENSORS
    if (!st->safetensors) {
        RtStState *s = (RtStState *)calloc(1, sizeof(RtStState));
        if (!s) return NULL;
        s->next_gen = 1;
        st->safetensors = s;
    }
    return (RtStState *)st->safetensors;
#else
    RtStState *s = rt_st_side_op(st, NULL, 0);
    if (!s) {
        RtStState *fresh = (RtStState *)calloc(1, sizeof(RtStState));
        if (!fresh) return NULL;
        fresh->next_gen = 1;
        s = rt_st_side_op(st, fresh, 1);
        if (s != fresh) free(fresh);
    }
    return s;
#endif
}

static double rt_st_now(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

#if defined(__GNUC__) || defined(__clang__)
__attribute__((format(printf, 5, 6)))
#endif
static bool rt_st_errf(char *errcode, char *errbuf, size_t errsz, const char *code, const char *fmt, ...) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) {
        va_list ap;
        va_start(ap, fmt);
        vsnprintf(errbuf, errsz, fmt, ap);
        va_end(ap);
    }
    return false;
}
#define RT_ST_ERR(code, ...) rt_st_errf(errcode, errbuf, errsz, (code), __VA_ARGS__)
#define RT_ST_ERRI(code, ...) (RT_ST_ERR((code), __VA_ARGS__) ? 1 : -1)

/* ---------------------------------------------------------------------------
 * SIGBUS guard + thin Alien-S wrappers for percent/UTF-8/JSON lexing
 * ------------------------------------------------------------------------- */
static bool rt_st_guarded_copy(void *dst, const void *src, size_t n) {
    return rt_memcpy_sigbus_guarded(dst, src, n);
}

/* Copies `rows` rows of n bytes (source stride src_stride, destination stride dst_stride) out of a mapping under ONE
 * SIGBUS guard. Returns false if the pages vanished. */
static bool rt_st_guarded_copy_rows(uint8_t *dst, size_t dst_stride, const uint8_t *src, size_t src_stride, size_t n,
                                    uint64_t rows) {
    if (rows == 0 || n == 0) return true;
    if (!rt_sigbus_init()) return false;
    volatile bool ok = false;
    RT_SIGBUS_TRY_BEGIN()
        for (uint64_t i = 0; i < rows; ++i) memcpy(dst + i * dst_stride, src + i * src_stride, n);
        ok = true;
    RT_SIGBUS_CATCH()
        ok = false;
    RT_SIGBUS_TRY_END()
    return ok;
}

RT_ST_UNUSED static size_t rt_st_utf8_len(const uint8_t *p, const uint8_t *end) {
    return (size_t)stp_as_utf8_len(p, (int64_t)(end - p), 0);
}

/* Decodes %XX escapes into out (NUL-terminated); rejects %00, bad escapes and overflow. */
static bool rt_st_pct_decode(const char *in, char *out, size_t outsz, size_t *out_len) {
    int64_t r = stp_as_pct_decode((const uint8_t *)in, (int64_t)strlen(in), (uint8_t *)out, (int64_t)outsz);
    if (r < 0) return false;
    if (out_len) *out_len = (size_t)r;
    return true;
}

typedef struct {
    const uint8_t *p, *end;
    char err[160];
} RtStLex;

static const char *rt_st_parse_err_str(int64_t c) {
    static const char *const tbl[] = {"parse error",
                                      "expected string",
                                      "raw control character in string",
                                      "truncated escape",
                                      "bad \\u escape",
                                      "unpaired high surrogate",
                                      "unpaired low surrogate",
                                      "U+0000 in string",
                                      "invalid escape",
                                      "invalid UTF-8 in string",
                                      "string too long",
                                      "unterminated string",
                                      "expected unsigned integer",
                                      "leading zero in integer",
                                      "integer overflow",
                                      "non-integer number",
                                      "header must start with '{'",
                                      "expected ':' after member name",
                                      "duplicate __metadata__",
                                      "__metadata__ must be an object",
                                      "expected ':' in __metadata__",
                                      "__metadata__ values must be strings",
                                      "expected '}' after __metadata__",
                                      "too many tensors",
                                      "tensor entry must be an object",
                                      "empty tensor entry",
                                      "expected ':' in tensor entry",
                                      "duplicate dtype",
                                      "unknown dtype",
                                      "duplicate shape",
                                      "shape must be an array",
                                      "rank exceeds 8",
                                      "expected ']' after shape",
                                      "duplicate data_offsets",
                                      "data_offsets must be an array",
                                      "data_offsets needs two integers",
                                      "data_offsets needs exactly two integers",
                                      "unknown key in tensor entry",
                                      "expected '}' after tensor entry",
                                      "tensor entry needs dtype, shape and data_offsets",
                                      "expected '}' or ',' in header",
                                      "trailing bytes after header object",
                                      "shape product overflows",
                                      "tensor byte size overflows",
                                      "data_offsets outside the data section",
                                      "data_offsets span mismatch",
                                      "data_offsets gap or overlap",
                                      "unreferenced trailing bytes",
                                      "duplicate tensor name",
                                      "metadata nesting too deep",
                                      "unexpected end of JSON value",
                                      "expected ':' in metadata object",
                                      "expected '}' in metadata object",
                                      "expected ']' in metadata array",
                                      "bad JSON number",
                                      "bad JSON fraction",
                                      "bad JSON exponent",
                                      "invalid JSON value",
                                      "index JSON must start with '{'",
                                      "expected ':' in index JSON",
                                      "duplicate metadata key",
                                      "duplicate weight_map key",
                                      "weight_map must be an object",
                                      "expected ':' in weight_map",
                                      "unsafe or invalid shard filename in weight_map",
                                      "too many shards in weight_map",
                                      "too many tensors in weight_map",
                                      "expected '}' or ',' in weight_map",
                                      "unknown top-level key in index JSON",
                                      "expected '}' or ',' in index JSON",
                                      "trailing bytes after index JSON object",
                                      "index JSON must contain a non-empty weight_map",
                                      "invalid buffer capacity"};
    return (c >= 0 && (size_t)c < sizeof(tbl) / sizeof(tbl[0])) ? tbl[c] : "parse error";
}

static bool rt_st_fail(RtStLex *lx, const char *msg) {
    if (!lx->err[0]) snprintf(lx->err, sizeof(lx->err), "%s", msg);
    return false;
}

static void rt_st_ws(RtStLex *lx) {
    lx->p += (size_t)stp_as_json_ws(lx->p, (int64_t)(lx->end - lx->p), 0);
}

static bool rt_st_expect(RtStLex *lx, char c, const char *msg) {
    rt_st_ws(lx);
    if (lx->p >= lx->end || *lx->p != (uint8_t)c) return rt_st_fail(lx, msg);
    lx->p++;
    return true;
}

static bool rt_st_peek(RtStLex *lx, char c) {
    rt_st_ws(lx);
    return lx->p < lx->end && *lx->p == (uint8_t)c;
}

/* Parses one JSON string. When out is non-NULL it receives a malloc'd NUL-terminated copy. */
static bool rt_st_string(RtStLex *lx, char **out, uint32_t *out_len) {
    uint8_t tmp[RT_ST_MAX_NAME + 1];
    RtStpLexState ls = {0, 0, 0, out ? 1u : 0u};
    if (stp_as_json_string(lx->p, (int64_t)(lx->end - lx->p), tmp, out ? (int64_t)sizeof(tmp) : 0, (uint8_t *)&ls,
                           (int64_t)sizeof(ls)) < 0)
        return rt_st_fail(lx, rt_st_parse_err_str(ls.err_code));
    lx->p += (size_t)ls.pos;
    if (out) {
        char *buf = (char *)malloc((size_t)ls.out_len + 1u);
        if (!buf) return rt_st_fail(lx, "out of memory");
        memcpy(buf, tmp, (size_t)ls.out_len + 1u);
        *out = buf;
    }
    if (out_len) *out_len = (uint32_t)ls.out_len;
    return true;
}

/* Skips any valid RFC 8259 JSON value (bounded recursion depth) for the index "metadata" block. */
static bool rt_st_skip_json_val(RtStLex *lx, int depth) {
    RtStpLexState ls = {0, 0, 0, 0};
    if (stp_as_json_skip_val(lx->p, (int64_t)(lx->end - lx->p), (uint8_t *)&ls, (int64_t)sizeof(ls), (int64_t)depth) <
        0)
        return rt_st_fail(lx, rt_st_parse_err_str(ls.err_code));
    lx->p += (size_t)ls.pos;
    return true;
}

/* ---------------------------------------------------------------------------
 * Header parser (delegated to stp_as_hdr_* & stp_as_sort_dedup_names)
 * ------------------------------------------------------------------------- */
static bool rt_st_parse_header(const uint8_t *h, size_t hlen, uint64_t data_len, RtStTensor **out_t, uint32_t *out_n,
                               uint32_t **out_by_name, char **out_pool, size_t *out_pool_len, char *err, size_t errsz) {
    RtStpPrescanOut pre = {0};
    if (stp_as_hdr_prescan(h, (int64_t)hlen, (uint8_t *)&pre, (int64_t)sizeof(pre)) < 0) {
        snprintf(err, errsz, "invalid safetensors header: %s", rt_st_parse_err_str(pre.err_code));
        return false;
    }
    uint32_t n = (uint32_t)pre.n_tensors;
    size_t n_alloc = n ? (size_t)n : 1u, pool_sz = pre.name_bytes ? (size_t)pre.name_bytes : 1u;
    RtStpTensorRec *recs = (RtStpTensorRec *)calloc(n_alloc, sizeof(*recs));
    char *pool = (char *)malloc(pool_sz);
    uint32_t *order = (uint32_t *)malloc(n_alloc * 2u * sizeof(uint32_t));
    RtStTensor *ts = (RtStTensor *)calloc(n_alloc, sizeof(*ts));
    if (!recs || !pool || !order || !ts) {
        snprintf(err, errsz, "invalid safetensors header: out of memory");
        goto fail;
    }
    int64_t pr = stp_as_hdr_parse(h, (int64_t)hlen, (uint8_t *)recs, (int64_t)(n_alloc * sizeof(*recs)),
                                  (uint8_t *)pool, (int64_t)pool_sz);
    if (pr < 0 || (uint64_t)pr != (uint64_t)n) {
        snprintf(err, errsz, "invalid safetensors header: %s", rt_st_parse_err_str(pr < 0 ? -pr : 0));
        goto fail;
    }
    RtStpParseDiag diag = {0, 0, data_len, (uint64_t)n};
    if (stp_as_hdr_validate_tile((uint8_t *)recs, (int64_t)(n_alloc * sizeof(*recs)), (uint8_t *)order,
                                 (int64_t)(n_alloc * 2u * sizeof(uint32_t)), (uint8_t *)&diag,
                                 (int64_t)sizeof(diag)) < 0) {
        if (diag.err_code == 44)
            snprintf(err, errsz, "invalid safetensors header: tensor %" PRIu64 " data_offsets outside the data section",
                     diag.err_idx);
        else if (diag.err_code == 45)
            snprintf(err, errsz,
                     "invalid safetensors header: tensor %" PRIu64 " data_offsets span %" PRIu64
                     " bytes, shape needs %" PRIu64,
                     diag.err_idx, diag.err_a, diag.err_b);
        else if (diag.err_code == 46)
            snprintf(err, errsz, "invalid safetensors header: data_offsets leave a gap or overlap at byte %" PRIu64,
                     diag.err_a);
        else if (diag.err_code == 47)
            snprintf(err, errsz, "invalid safetensors header: data section has %" PRIu64 " unreferenced trailing bytes",
                     diag.err_a);
        else
            snprintf(err, errsz, "invalid safetensors header: %s", rt_st_parse_err_str(diag.err_code));
        goto fail;
    }
    if (n > 0 && stp_as_sort_dedup_names((const uint8_t *)recs, (int64_t)((size_t)n * sizeof(*recs)),
                                         (const uint8_t *)pool, (int64_t)pool_sz, (uint8_t *)order,
                                         (int64_t)((size_t)n * 2u * sizeof(uint32_t))) < 0) {
        snprintf(err, errsz, "invalid safetensors header: duplicate tensor name");
        goto fail;
    }
    if (w8e_st_materialize_tensors((const uint8_t *)recs, (int64_t)(n_alloc * sizeof(*recs)), (uint8_t *)ts,
                                   (int64_t)(n_alloc * sizeof(*ts)), (int64_t)n, (int64_t)(uintptr_t)pool) != (int64_t)n)
        goto fail;
    uint32_t *shrunk = (uint32_t *)realloc(order, n_alloc * sizeof(uint32_t));
    free(recs);
    *out_t = ts;
    *out_n = n;
    *out_by_name = shrunk ? shrunk : order;
    *out_pool = pool;
    *out_pool_len = pool_sz;
    return true;
fail:
    free(recs);
    free(pool);
    free(order);
    free(ts);
    return false;
}

/* ---------------------------------------------------------------------------
 * File table & lookup (single file or multi-shard HF index.json)
 * ------------------------------------------------------------------------- */
static void rt_st_close_shard(RtStShard *sh) {
    if (!sh) return;
    if (sh->map && sh->map != MAP_FAILED) munmap(sh->map, sh->map_len);
    if (sh->fd >= 0) close(sh->fd);
    sh->map = NULL;
    sh->map_len = 0;
    sh->fd = -1;
}

static void rt_st_close_file(RtStFile *f) {
    if (!f->in_use) return;
    if (f->shards) {
        for (uint32_t i = 0; i < f->nshards; ++i) rt_st_close_shard(&f->shards[i]);
        free(f->shards);
    }
    free(f->tensors);
    free(f->name_pool);
    free(f->by_name);
    uint32_t gen = f->gen;
    memset(f, 0, sizeof(*f));
    f->gen = gen;
}

static int64_t rt_st_tbl_op(const void *tbl, size_t tbl_sz, int64_t max_s, size_t stride, const char *tok,
                            int64_t op, int64_t sl, int64_t gen) {
    uint64_t io[7] = {(uint64_t)op, (uint64_t)max_s, (uint64_t)stride, 0, 4, (uint64_t)sl, (uint64_t)gen};
    uint8_t z = 0;
    return w8e_st_table_op((const uint8_t *)tbl, (int64_t)tbl_sz, tok ? (const uint8_t *)tok : &z,
                           tok ? (int64_t)strlen(tok) : 0, (uint8_t *)io, (int64_t)sizeof(io));
}

static RtStFile *rt_st_file(RtStState *s, const char *tok) {
    int64_t i = rt_st_tbl_op(s->files, sizeof(s->files), RT_ST_MAX_FILES, sizeof(RtStFile), tok, 0, 0, 0);
    return i >= 0 ? &s->files[i] : NULL;
}

static int rt_st_bsearch_pool(const RtStTensor *ts, const uint32_t *by_name, uint32_t n,
                              const char *pool, size_t pool_len, const char *name, size_t len, bool raw_hash) {
    uint8_t z = 0;
    return (int)w8e_st_lookup_name(ts ? (const uint8_t *)ts : &z, (int64_t)((size_t)n * sizeof(RtStTensor)),
                                   by_name ? (const uint8_t *)by_name : &z, (int64_t)((size_t)n * 4u),
                                   pool ? (const uint8_t *)pool : &z, (int64_t)pool_len,
                                   (const uint8_t *)name, (int64_t)len, (int64_t)n, (int64_t)(uintptr_t)pool,
                                   raw_hash ? 1 : 0);
}

/* External 5-arg signature retained for rt_cuda_llama3_tp4.h and rt_cuda_kimi_fp8.h. */
static int rt_st_bsearch_name(const RtStTensor *ts, const uint32_t *by_name, uint32_t n,
                              const char *name, size_t len) {
    uint32_t lo = 0, hi = n;
    while (lo < hi) {
        uint32_t mid = lo + (hi - lo) / 2u;
        const RtStTensor *a = &ts[by_name[mid]];
        size_t m = a->name_len < len ? a->name_len : len;
        int c = memcmp(a->name, name, m);
        if (c == 0) c = a->name_len < len ? -1 : a->name_len > len ? 1 : 0;
        if (c == 0) return (int)by_name[mid];
        if (c < 0)
            lo = mid + 1u;
        else
            hi = mid;
    }
    return -1;
}

static int rt_st_lookup(const RtStFile *f, const char *tok) {
    if (tok[0] == '#')
        return rt_st_bsearch_pool(f->tensors, f->by_name, f->n, f->name_pool, f->name_pool_len, tok, strlen(tok), true);
    char name[RT_ST_MAX_NAME + 1];
    size_t len = 0;
    if (!rt_st_pct_decode(tok, name, sizeof(name), &len)) return -1;
    return rt_st_bsearch_pool(f->tensors, f->by_name, f->n, f->name_pool, f->name_pool_len, name, len, false);
}

static void rt_st_fmt_u64(char *payload, size_t psz, uint64_t v) {
    uint64_t fio[6] = {2, v, 0, 0, 0, 0};
    (void)w8e_st_fmt_reply((const uint8_t *)fio, (int64_t)sizeof(fio), (uint8_t *)payload, (int64_t)psz);
}

#ifdef ALIEN_ML_RT_TEST_HOOKS
__attribute__((visibility("default"))) size_t g_rt_st_test_fail_after_bytes = 0;
#endif

/* Reads exact len bytes at file offset off via pread(2), retrying EINTR; returns false on EOF/truncation/error. */
static bool rt_st_pread_exact(int fd, uint8_t *dst, uint64_t off, size_t len) {
    size_t done = 0;
#ifdef ALIEN_ML_RT_TEST_HOOKS
    size_t inject_lim = g_rt_st_test_fail_after_bytes;
#endif
    while (done < len) {
        size_t chunk = (len - done) > (size_t)0x40000000u ? (size_t)0x40000000u : (len - done);
#ifdef ALIEN_ML_RT_TEST_HOOKS
        if (inject_lim > 0u && done + chunk > inject_lim) {
            if (done >= inject_lim) return false;
            chunk = inject_lim - done;
        }
#endif
        ssize_t r = pread(fd, dst + done, chunk, (off_t)(off + (uint64_t)done));
        if (r > 0) {
            done += (size_t)r;
#ifdef ALIEN_ML_RT_TEST_HOOKS
            if (inject_lim > 0u && done >= inject_lim) return false;
#endif
        } else if (r < 0 && errno == EINTR) {
            continue;
        } else {
            return false;
        }
    }
    return true;
}

static bool rt_st_open_reg_fd_buf(RtState *st, const char *path, const char *verb, off_t min_sz, uint64_t max_sz,
                                  int *fd_out, size_t *sz_out, char *errcode, char *errbuf, size_t errsz) {
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) return RT_ST_ERR(pcode, "%s: %s", verb, pmsg);
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return RT_ST_ERR("ERR_IO", "%s: %s", verb, RT_PG_MSG_OPEN);
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < min_sz ||
        (max_sz && (uint64_t)sb.st_size > max_sz)) {
        close(fd);
        return RT_ST_ERR("ERR_INVALID_ARG", "%s: not a valid regular file", verb);
    }
    *fd_out = fd;
    *sz_out = (size_t)sb.st_size;
    return true;
}

static void rt_st_file_assign(RtStFile *f, RtStShard *shards, uint32_t nshards, uint64_t hdr_len, uint64_t data_len,
                              RtStTensor *ts, uint32_t n, uint32_t *by_name, char *pool, size_t pool_len) {
    uint32_t gen = f->gen;
    *f = (RtStFile){true, gen, shards, nshards, hdr_len, data_len, ts, n, by_name, pool, pool_len};
}

/* Opens, mmaps, and strictly validates a single .safetensors file into out_sh / out_ts / out_n / out_by. The path is
 * resolved with the rt_path_guard.h confinement (persist-asan): every open failure uses a fixed message, so the reply
 * is not an existence oracle; O_NONBLOCK keeps a FIFO from wedging the single-threaded daemon and S_ISREG rejects it. */
static bool rt_st_open_shard_file(RtState *st, const char *path, const char *verb, RtStShard *out_sh,
                                  RtStTensor **out_ts, uint32_t *out_n, uint32_t **out_by, char **out_pool,
                                  size_t *out_pool_len, char *errcode, char *errbuf, size_t errsz) {
    memset(out_sh, 0, sizeof(*out_sh));
    out_sh->fd = -1;
    int fd = -1;
    size_t fsize = 0, pool_len = 0;
    if (!rt_st_open_reg_fd_buf(st, path, verb, 8, 0, &fd, &fsize, errcode, errbuf, errsz)) return false;
    uint8_t *map = (uint8_t *)mmap(NULL, fsize, PROT_READ, MAP_SHARED, fd, 0);
    if (map == MAP_FAILED) {
        close(fd);
        return RT_ST_ERR("ERR_IO", "%s: mmap failed: %s", verb, strerror(errno));
    }
    uint8_t lenb[8], *hcopy = NULL;
    bool ok = rt_st_guarded_copy(lenb, map, 8);
    int64_t hlen_r = ok ? stp_as_parse_hlen(lenb, 8, (int64_t)fsize) : -1;
    char perr[256] = {0};
    RtStTensor *ts = NULL;
    uint32_t n = 0, *by_name = NULL;
    char *pool = NULL;
    if (!ok) snprintf(perr, sizeof(perr), "file truncated while reading the header length");
    else if (hlen_r < 0) snprintf(perr, sizeof(perr), "header length invalid for a %zu-byte file", fsize);
    else if (!(hcopy = (uint8_t *)malloc((size_t)hlen_r))) snprintf(perr, sizeof(perr), "out of memory");
    else if (!rt_st_guarded_copy(hcopy, map + 8, (size_t)hlen_r)) snprintf(perr, sizeof(perr), "file truncated while reading the header");
    else ok = rt_st_parse_header(hcopy, (size_t)hlen_r, (uint64_t)fsize - 8u - (uint64_t)hlen_r, &ts, &n, &by_name,
                                 &pool, &pool_len, perr, sizeof(perr));
    free(hcopy);
    if (!ok || perr[0]) {
        munmap(map, fsize);
        close(fd);
        return RT_ST_ERR("ERR_INVALID_ARG", "%s: %.200s", verb, perr);
    }
    (void)madvise(map, fsize, MADV_SEQUENTIAL);
    *out_sh = (RtStShard){fd, map, fsize, (uint64_t)hlen_r, 8u + (uint64_t)hlen_r, (uint64_t)fsize - 8u - (uint64_t)hlen_r};
    *out_ts = ts;
    *out_n = n;
    *out_by = by_name;
    *out_pool = pool;
    *out_pool_len = pool_len;
    return true;
}

/* Opens a single .safetensors file into a standalone RtStFile (caller closes with rt_st_close_file). */
static bool rt_st_open_single_into(RtState *st, const char *path, RtStFile *f, char *errcode, char *errbuf, size_t errsz) {
    RtStShard *shards = (RtStShard *)calloc(1, sizeof(RtStShard));
    if (!shards) return RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN: out of memory");
    RtStTensor *ts = NULL;
    uint32_t n = 0, *by_name = NULL;
    char *pool = NULL;
    size_t pool_len = 0;
    if (!rt_st_open_shard_file(st, path, "SAFETENSORS_OPEN", &shards[0], &ts, &n, &by_name, &pool, &pool_len,
                               errcode, errbuf, errsz)) {
        free(shards);
        return false;
    }
    rt_st_file_assign(f, shards, 1, shards[0].header_len, shards[0].data_len, ts, n, by_name, pool, pool_len);
    return true;
}

/* Opens a HuggingFace model.safetensors.index.json and all referenced shards into a standalone RtStFile. */
static bool rt_st_open_index_into(RtState *st, const char *path, RtStFile *f, char *errcode, char *errbuf,
                                  size_t errsz) {
    int fd = -1;
    size_t fsize = 0, path_len = strlen(path);
    if (!rt_st_open_reg_fd_buf(st, path, "SAFETENSORS_OPEN_INDEX", 2, RT_ST_MAX_HEADER, &fd, &fsize, errcode, errbuf, errsz))
        return false;
    uint8_t *jbuf = (uint8_t *)malloc(fsize), *pools = NULL;
    RtStpIdxEnt *ents = NULL;
    RtStShard *shards = NULL;
    RtStTensor *ts = NULL;
    uint32_t *by_name = NULL, *nexts = NULL, heads[RT_ST_MAX_SHARDS], nentries = 0, nshards = 0, opened = 0;
    char *name_pool = NULL;
    uint64_t total_data = 0, total_hdr = 0;
    RtStpPrescanOut pre = {0};
    if (!jbuf) {
        close(fd);
        return RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
    }
    bool rok = rt_st_pread_exact(fd, jbuf, 0, fsize);
    close(fd);
    if (!rok) {
        (void)RT_ST_ERR("ERR_IO", "SAFETENSORS_OPEN_INDEX: short read on the index file");
        goto fail;
    }
    if (stp_as_idx_prescan(jbuf, (int64_t)fsize, (uint8_t *)&pre, (int64_t)sizeof(pre)) < 0) {
        (void)RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: %.200s", rt_st_parse_err_str(pre.err_code));
        goto fail;
    }
    nentries = (uint32_t)pre.n_tensors;
    size_t pools_sz = RT_ST_IDX_POOL_HDR + (size_t)pre.name_bytes;
    ents = (RtStpIdxEnt *)malloc((size_t)nentries * sizeof(*ents));
    pools = (uint8_t *)malloc(pools_sz);
    if (!ents || !pools) {
        (void)RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
        goto fail;
    }
    int64_t ns_r = stp_as_idx_parse(jbuf, (int64_t)fsize, (uint8_t *)ents,
                                    (int64_t)((size_t)nentries * sizeof(*ents)), pools, (int64_t)pools_sz);
    if (ns_r <= 0) {
        (void)RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: %.200s", rt_st_parse_err_str(ns_r < 0 ? -ns_r : 0));
        goto fail;
    }
    free(jbuf);
    jbuf = NULL;
    nshards = (uint32_t)ns_r;
    shards = (RtStShard *)calloc(nshards, sizeof(*shards));
    ts = (RtStTensor *)calloc(nentries, sizeof(*ts));
    by_name = (uint32_t *)malloc((size_t)nentries * 2u * sizeof(uint32_t));
    name_pool = (char *)malloc((size_t)pre.name_bytes);
    nexts = (uint32_t *)malloc((size_t)nentries * sizeof(uint32_t));
    if (!shards || !ts || !by_name || !name_pool || !nexts) {
        (void)RT_ST_ERR("ERR_OOM", "SAFETENSORS_OPEN_INDEX: out of memory");
        goto fail;
    }
    memcpy(name_pool, pools + RT_ST_IDX_POOL_HDR, (size_t)pre.name_bytes);
    if (w8e_st_index_bucket_shards((const uint8_t *)ents, (int64_t)((size_t)nentries * sizeof(*ents)),
                                   (uint8_t *)heads, (int64_t)((size_t)nshards * 4u),
                                   (uint8_t *)nexts, (int64_t)((size_t)nentries * 4u)) < 0) {
        (void)RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: invalid shard mapping");
        goto fail;
    }
    const RtStpShardRec *srecs = (const RtStpShardRec *)(pools + 2048);
    for (uint32_t si = 0; si < nshards; ++si) {
        shards[si].fd = -1;
        const char *sn = (const char *)(pools + srecs[si].name_off);
        char spath[PATH_MAX], *sh_pool = NULL;
        RtStTensor *sh_ts = NULL;
        uint32_t sh_n = 0, *sh_by = NULL;
        size_t sh_plen = 0;
        if (w8e_st_join_shard_path((const uint8_t *)path, (int64_t)path_len, (const uint8_t *)sn,
                                   (int64_t)srecs[si].name_len, (uint8_t *)spath, (int64_t)sizeof(spath)) < 0) {
            (void)RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: shard path too long");
            goto fail;
        }
        if (!rt_st_open_shard_file(st, spath, "SAFETENSORS_OPEN_INDEX", &shards[si], &sh_ts, &sh_n, &sh_by,
                                   &sh_pool, &sh_plen, errcode, errbuf, errsz))
            goto fail;
        opened = si + 1u;
        total_data += shards[si].data_len;
        total_hdr += shards[si].header_len;
        uint64_t bio[6] = {heads[si], nentries, sh_n, (uint64_t)(uintptr_t)sh_pool,
                           (uint64_t)(uintptr_t)name_pool, si};
        uint8_t z = 0;
        int64_t brc = w8e_st_bind_shard_tensors(
            (const uint8_t *)ents, (int64_t)((size_t)nentries * sizeof(*ents)), (const uint8_t *)nexts,
            (int64_t)((size_t)nentries * 4u), sh_ts ? (const uint8_t *)sh_ts : &z,
            (int64_t)((size_t)sh_n * sizeof(*sh_ts)), sh_by ? (const uint8_t *)sh_by : &z,
            (int64_t)((size_t)sh_n * 4u), sh_pool ? (const uint8_t *)sh_pool : &z, (int64_t)sh_plen,
            (const uint8_t *)name_pool, (int64_t)pre.name_bytes, (uint8_t *)ts,
            (int64_t)((size_t)nentries * sizeof(*ts)), (const uint8_t *)bio, (int64_t)sizeof(bio));
        free(sh_ts);
        free(sh_pool);
        free(sh_by);
        if (brc < 0) {
            uint64_t bi = (brc > -2000000) ? (uint64_t)(-brc - 1) : 0u;
            const char *miss = (brc > -2000000 && bi < nentries)
                                   ? name_pool + (ents[bi].name_off - RT_ST_IDX_POOL_HDR)
                                   : "";
            (void)RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: tensor %.120s not found in shard %.80s", miss, sn);
            goto fail;
        }
    }
    int64_t dr = stp_as_sort_dedup_idx((const uint8_t *)ents, (int64_t)((size_t)nentries * sizeof(*ents)),
                                       (const uint8_t *)name_pool, (int64_t)pre.name_bytes, (uint8_t *)by_name,
                                       (int64_t)((size_t)nentries * 2u * sizeof(uint32_t)));
    if (dr < 0) {
        uint32_t dup_i = (uint32_t)(-dr - 1);
        (void)RT_ST_ERR("ERR_INVALID_ARG", "SAFETENSORS_OPEN_INDEX: duplicate tensor %.160s in weight_map",
                        dup_i < nentries ? ts[dup_i].name : "");
        goto fail;
    }
    free(nexts);
    free(ents);
    free(pools);
    uint32_t *shrunk = (uint32_t *)realloc(by_name, (size_t)nentries * sizeof(uint32_t));
    rt_st_file_assign(f, shards, nshards, total_hdr, total_data, ts, nentries, shrunk ? shrunk : by_name, name_pool,
                      (size_t)pre.name_bytes);
    return true;
fail:
    free(jbuf);
    free(nexts);
    free(ents);
    free(pools);
    if (shards) {
        for (uint32_t i = 0; i < opened; ++i) rt_st_close_shard(&shards[i]);
        free(shards);
    }
    free(ts);
    free(name_pool);
    free(by_name);
    return false;
}

static bool rt_st_open_common(RtState *st, RtStState *s, const char *path_tok, bool is_idx, char *payload, size_t psz,
                              char *errcode, char *errbuf, size_t errsz) {
    const char *verb = is_idx ? "SAFETENSORS_OPEN_INDEX" : "SAFETENSORS_OPEN";
    char path[PATH_MAX];
    if (!rt_st_pct_decode(path_tok, path, sizeof(path), NULL) || !path[0])
        return RT_ST_ERR("ERR_INVALID_ARG", "%s: bad path token", verb);
    int64_t slot = rt_st_tbl_op(s->files, sizeof(s->files), RT_ST_MAX_FILES, sizeof(RtStFile), NULL, 1, 0, 0);
    if (slot < 0) return RT_ST_ERR("ERR_OOM", "%s: too many open files (max %d)", verb, RT_ST_MAX_FILES);
    RtStFile *f = &s->files[slot];
    if (!(is_idx ? rt_st_open_index_into(st, path, f, errcode, errbuf, errsz)
                 : rt_st_open_single_into(st, path, f, errcode, errbuf, errsz)))
        return false;
    f->gen++;
    uint64_t fid = (uint64_t)rt_st_tbl_op(s->files, sizeof(s->files), RT_ST_MAX_FILES, sizeof(RtStFile), NULL, 3, slot,
                                          (int64_t)f->gen);
    uint64_t fio[6] = {0, fid, f->n, f->data_len, f->header_len, 0};
    (void)w8e_st_fmt_reply((const uint8_t *)fio, (int64_t)sizeof(fio), (uint8_t *)payload, (int64_t)psz);
    return true;
}

/* Fails when the shard file shrank below the mapped size since open. */
static bool rt_st_check_size(const RtStShard *sh, char *errcode, char *errbuf, size_t errsz) {
    struct stat sb;
    if (fstat(sh->fd, &sb) != 0 || sb.st_size < 0 || (uint64_t)sb.st_size < (uint64_t)sh->map_len)
        return RT_ST_ERR("ERR_IO", "safetensors file was truncated after it was opened");
    return true;
}

/* ---------------------------------------------------------------------------
 * CUDA helpers: module, pinned staging, parallel pread & chunked upload
 * ------------------------------------------------------------------------- */
static bool rt_st_cuda_ok(const RtState *st) {
    return rt_w4t_supported(st);
}

static bool rt_st_ensure_module(RtState *st, RtStState *s, char *errcode, char *errbuf, size_t errsz) {
    if (s->mod) return true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    return RT_ST_ERR("ERR_NO_CUDA", "safetensors built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_ST_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) return RT_ST_ERR("ERR_CUDA", "cuModuleLoadDataEx(safetensors) failed: %d", r);
    if (st->cu.cuModuleGetFunction(&s->fn_convert, mod, "st_convert") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&s->fn_quant, mod, "st_quant_w4") != CUDA_SUCCESS) {
        st->cu.cuModuleUnload(mod);
        return RT_ST_ERR("ERR_CUDA", "cuModuleGetFunction(safetensors) failed");
    }
    s->mod = mod;
    return true;
#endif
}

static void rt_st_pinned_init(RtState *st, RtStState *s) {
    if (s->pinned_tried) return;
    s->pinned_tried = true;
    if (!st->cu.dl_handle || !st->cu.cuEventCreate) return;
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemAllocHost_v2", &s->cuMemAllocHost_v2);
    rt_cuda_load_opt_sym(st->cu.dl_handle, "cuMemFreeHost", &s->cuMemFreeHost);
    if (!s->cuMemAllocHost_v2 || !s->cuMemFreeHost || !st->cu.cuMemcpyHtoDAsync_v2) return;
    for (int i = 0; i < 2; ++i) {
        if (s->cuMemAllocHost_v2(&s->pinned[i], RT_ST_CHUNK) != CUDA_SUCCESS) s->pinned[i] = NULL;
        if (st->cu.cuEventCreate(&s->ev[i], 0x2) != CUDA_SUCCESS) s->ev[i] = NULL;
    }
    if (!s->pinned[0] || !s->pinned[1] || !s->ev[0] || !s->ev[1]) {
        for (int i = 0; i < 2; ++i) {
            if (s->pinned[i]) s->cuMemFreeHost(s->pinned[i]);
            if (s->ev[i]) st->cu.cuEventDestroy_v2(s->ev[i]);
            s->pinned[i] = NULL;
            s->ev[i] = NULL;
        }
    }
}

static bool rt_st_wait_buf(RtState *st, RtStState *s, int b) {
    if (!s->ev_pending[b]) return true;
    s->ev_pending[b] = false;
    if (st->cu.cuEventSynchronize(s->ev[b]) != CUDA_SUCCESS) {
        st->poisoned = true;
        return false;
    }
    return true;
}

typedef struct {
    int fd;
    uint8_t *dst;
    uint64_t file_off;
    size_t nbytes;
    int bad[64];
} RtStParPreadArgs;

static void rt_st_par_pread_worker(void *arg, int tid, int nt) {
    RtStParPreadArgs *a = (RtStParPreadArgs *)arg;
    uint64_t rng[2] = {0, 0};
    if (w8e_st_pread_partition((int64_t)a->nbytes, tid, nt, (uint8_t *)rng, (int64_t)sizeof(rng)) == 1 &&
        !rt_st_pread_exact(a->fd, a->dst + rng[0], a->file_off + rng[0], (size_t)(rng[1] - rng[0])))
        a->bad[tid] = 1;
}

/* Unified CUDA double-buffered pinned / heap H2D staging loop for contiguous (rows==0) and strided uploads. */
static bool rt_st_stage_h2d(RtState *st, RtStState *s, const uint8_t *src, CUdeviceptr dst, uint64_t total_or_rows,
                            uint64_t max_rows, uint64_t src_rb, uint64_t col_boff, uint64_t copy_b, uint64_t dst_rb,
                            char *errcode, char *errbuf, size_t errsz) {
    bool strided = max_rows > 0;
    rt_st_pinned_init(st, s);
    uint8_t *heap = s->pinned[0] ? NULL : (uint8_t *)malloc(RT_ST_CHUNK);
    if (!s->pinned[0] && !heap) return RT_ST_ERR("ERR_OOM", "staging buffer allocation failed");
    int b = 0;
    uint64_t pos = 0;
    bool ok = true;
    while (ok && pos < total_or_rows) {
        uint64_t step_lim = strided ? max_rows : (uint64_t)RT_ST_CHUNK;
        uint64_t take = (total_or_rows - pos) < step_lim ? (total_or_rows - pos) : step_lim;
        uint8_t *buf = s->pinned[0] ? (uint8_t *)s->pinned[b] : heap;
        if (s->pinned[0] && !rt_st_wait_buf(st, s, b)) {
            RT_ST_ERR("ERR_SESSION_POISONED", "staging event sync failed");
            ok = false;
            break;
        }
        bool copied = strided ? rt_st_guarded_copy_rows(buf, (size_t)dst_rb, src + pos * src_rb + col_boff,
                                                        (size_t)src_rb, (size_t)copy_b, take)
                              : rt_st_guarded_copy(buf, src + pos, (size_t)take);
        if (!copied) {
            RT_ST_ERR("ERR_IO", "safetensors file pages vanished during load (truncated?)");
            ok = false;
            break;
        }
        for (uint64_t i = 0; strided && dst_rb > copy_b && i < take; ++i)
            memset(buf + i * dst_rb + copy_b, 0, (size_t)(dst_rb - copy_b));
        size_t len = (size_t)(strided ? take * dst_rb : take);
        CUdeviceptr dp = dst + (CUdeviceptr)(strided ? pos * dst_rb : pos);
        if (s->pinned[0]) {
            CUresult cr = st->cu.cuMemcpyHtoDAsync_v2(dp, buf, len, st->cu.stream);
            if (cr == CUDA_SUCCESS) cr = st->cu.cuEventRecord(s->ev[b], st->cu.stream);
            if (cr != CUDA_SUCCESS) {
                st->poisoned = true;
                RT_ST_ERR("ERR_CUDA", "staged upload failed: %d", cr);
                ok = false;
                break;
            }
            s->ev_pending[b] = true;
            b ^= 1;
        } else if ((st->cu.cuMemcpyHtoDAsync_v2 ? st->cu.cuMemcpyHtoDAsync_v2(dp, buf, len, st->cu.stream)
                                                : st->cu.cuMemcpyHtoD_v2(dp, buf, len)) != CUDA_SUCCESS ||
                   rt_cuda_sync(st) != CUDA_SUCCESS) {
            RT_ST_ERR("ERR_CUDA", "staged upload failed");
            ok = false;
            break;
        }
        pos += take;
    }
    free(heap);
    return ok;
}

static bool rt_st_upload(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off, uint64_t nbytes,
                         CUdeviceptr dst, void *hdst, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    const uint8_t *src = sh->map + off;
    if (hdst && nbytes >= (1u << 20)) rt_pool_init(&st->pool);
    uint64_t uin[6] = {(uint64_t)sh->map_len, off, nbytes, (uint64_t)(uintptr_t)hdst, (uint64_t)(uintptr_t)src,
                       (uint64_t)(st->pool.nthreads > 0 ? st->pool.nthreads : 1)}, uout[5] = {0};
    if (w8e_st_upload_plan((const uint8_t *)uin, 48, (uint8_t *)uout, 40) < 0)
        return RT_ST_ERR("ERR_INVALID_ARG", "tensor range outside the mapping");
    double t0 = rt_st_now();
    bool ok = true;
    if (hdst) {
#ifdef MADV_HUGEPAGE
        if (uout[2]) (void)madvise((void *)(uintptr_t)uout[0], (size_t)uout[1], MADV_HUGEPAGE);
#endif
        if (uout[3]) {
            int nt = (int)uout[4];
            RtStParPreadArgs pa = {sh->fd, (uint8_t *)hdst, off, (size_t)nbytes, {0}};
            rt_pool_run(&st->pool, nt, rt_st_par_pread_worker, &pa);
            for (int i = 0; i < nt; ++i) if (pa.bad[i]) ok = false;
        } else ok = rt_st_pread_exact(sh->fd, (uint8_t *)hdst, off, (size_t)nbytes);
        if (!ok) return RT_ST_ERR("ERR_IO", "safetensors file was truncated or unreadable during load");
    } else {
        (void)madvise((void *)(uintptr_t)uout[0], (size_t)uout[1], MADV_WILLNEED);
        if (!rt_st_stage_h2d(st, s, src, dst, nbytes, 0, 0, 0, 0, 0, errcode, errbuf, errsz)) return false;
    }
    s->bytes_loaded += nbytes;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

RT_ST_UNUSED static bool rt_st_upload_strided_rows(RtState *st, RtStState *s, const RtStShard *sh, uint64_t off,
                                      uint64_t rows, uint64_t src_row_bytes, uint64_t col_byte_off,
                                      uint64_t copy_bytes, uint64_t dst_row_bytes, CUdeviceptr dst,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_check_size(sh, errcode, errbuf, errsz)) return false;
    if (rows == 0) return true;
    if (off > sh->map_len) return RT_ST_ERR("ERR_INVALID_ARG", "strided tensor slice outside the mapping");
    RtStStridedReq sreq = {rows, src_row_bytes, col_byte_off, copy_bytes, dst_row_bytes, (uint64_t)sh->map_len - off};
    int64_t max_rows_r = st_as_plan_strided_rows((const uint8_t *)&sreq, (int64_t)sizeof(sreq));
    if (max_rows_r <= 0)
        return RT_ST_ERR("ERR_INVALID_ARG", "%s",
                         max_rows_r == -2 ? "strided tensor slice outside the mapping"
                                          : max_rows_r == -3 ? "strided row exceeds staging chunk" : "invalid strided slice geometry");
    double t0 = rt_st_now();
    if (!rt_st_stage_h2d(st, s, sh->map + off, dst, rows, (uint64_t)max_rows_r, src_row_bytes, col_byte_off,
                         copy_bytes, dst_row_bytes, errcode, errbuf, errsz)) return false;
    s->bytes_loaded += rows * copy_bytes;
    s->load_seconds += rt_st_now() - t0;
    return true;
}

static int rt_st_launch(RtState *st, CUfunction fn, uint64_t threads, void **params, char *errcode, char *errbuf,
                        size_t errsz) {
    uint64_t in[10] = {2, 0, 0, 0, 0, 0, 0, 0, 0, threads}, out[8] = {0};
    if (w8e_st_quant_upload_geom((const uint8_t *)in, (int64_t)sizeof(in), (uint8_t *)out, (int64_t)sizeof(out)) < 0)
        return RT_ST_ERRI("ERR_INVALID_ARG", "safetensors kernel launch grid overflow");
    if (out[0] == 0) return 1;
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned int)out[0], 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return RT_ST_ERRI("ERR_CUDA", "safetensors kernel launch failed: %d", r);
    st->cuda_launches++;
    return 1;
}

/* ---------------------------------------------------------------------------
 * LOAD / LOAD_INTO / LOAD_QUANT_W4 / LOAD_QUANT_W4_SLICE / LOAD_SLICE_INTO
 * ------------------------------------------------------------------------- */
static bool rt_st_load_tensor(RtState *st, RtStState *s, RtStFile *f, const RtStTensor *t, uint64_t dst_h,
                              uint64_t elem_off, bool atomic_stage, char *errcode, char *errbuf, size_t errsz) {
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t pio[8] = {0, dst_h, st->comp_epoch, sh->data_off, elem_off, 0, 0, 0};
    uint8_t pout[144] = {0};
    int64_t prc = w8e_st_prep_req((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)t,
                                  (int64_t)sizeof(*t), (const uint8_t *)pio, (int64_t)sizeof(pio), pout,
                                  (int64_t)sizeof(pout));
    if (prc == -2) return RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_INTO: invalid destination or offset");
    if (prc < 0) return RT_ST_ERR("ERR_INVALID_ARG", "tensor does not fit slot at offset");
    RtStLoadPlan pl = {0};
    if (st_as_plan_load_tensor(pout, (int64_t)sizeof(RtStLoadReq), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        const char *ec = pl.err_code == 2 ? "ERR_DTYPE" : pl.err_code == 4 ? "ERR_UNSUPPORTED" : "ERR_INVALID_ARG";
        static const char *const em[] = {"load failed", "cannot overwrite an mmap or kv-pool slot",
                                         "dtype mismatch for load", "tensor does not fit slot at offset",
                                         "dtype conversion requires a CUDA session"};
        return RT_ST_ERR(ec, "%s", (pl.err_code >= 1 && pl.err_code <= 4) ? em[pl.err_code] : em[0]);
    }
    if (t->numel == 0) return true;
    uint64_t meta[6];
    memcpy(meta, pout + 64, sizeof(meta));
    uint64_t file_off = meta[2], nbytes = meta[3];
    if (!meta[0]) {
        uint8_t *h = (uint8_t *)(uintptr_t)meta[1];
        if (!atomic_stage) return rt_st_upload(st, s, sh, file_off, nbytes, 0, h, errcode, errbuf, errsz);
        uint8_t *stg = (uint8_t *)malloc((size_t)nbytes);
        if (!stg) return RT_ST_ERR("ERR_OOM", "SAFETENSORS_LOAD_INTO staging buffer OOM");
        bool ok = rt_st_upload(st, s, sh, file_off, nbytes, 0, stg, errcode, errbuf, errsz);
        if (ok) {
            memcpy(h, stg, (size_t)nbytes);
            rt_wpack_invalidate_slot(st, dst_h, (void *)(uintptr_t)meta[5]);
        }
        free(stg);
        return ok;
    }
    CUdeviceptr d = (CUdeviceptr)meta[1];
    if (pl.same) return rt_st_upload(st, s, sh, file_off, nbytes, d, NULL, errcode, errbuf, errsz);
    if (!rt_st_cuda_ok(st) || !rt_st_ensure_module(st, s, errcode, errbuf, errsz)) {
        if (errcode && !errcode[0]) (void)RT_ST_ERR("ERR_UNSUPPORTED", "dtype conversion requires a real CUDA device");
        return false;
    }
    CUdeviceptr tmp = 0;
    size_t talloc = 0;
    if (!rt_cuda_alloc_dev(st, (size_t)nbytes, &tmp, &talloc))
        return RT_ST_ERR("ERR_OOM", "temporary device buffer allocation failed");
    bool ok = rt_st_upload(st, s, sh, file_off, nbytes, tmp, NULL, errcode, errbuf, errsz);
    if (ok) {
        uint64_t n = t->numel;
        int sc = (int)pl.sc, dc = (int)pl.dc;
        void *params[] = {&tmp, &d, &n, &sc, &dc};
        ok = rt_st_launch(st, s->fn_convert, pl.threads, params, errcode, errbuf, errsz) > 0;
    }
    rt_cuda_free_dev(st, tmp, talloc);
    return ok;
}

typedef struct {
    int idx;
    uint64_t r0, nr, c0, nc;
} RtStQuantSrc;

/* Resolves a name token, splitting an optional "@r0:nr:c0:nc" window (decimal, all four fields) off the end. */
static int rt_st_quant_src(const RtStFile *f, const char *tok, RtStQuantSrc *src) {
    memset(src, 0, sizeof(*src));
    src->idx = -1;
    RtStQuantTok qt = {0};
    st_as_parse_quant_tok((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)&qt, (int64_t)sizeof(qt));
    char base[RT_ST_MAX_NAME * 3 + 1];
    if (qt.sliced) {
        if (qt.base_len >= sizeof(base)) return -1;
        memcpy(base, tok, (size_t)qt.base_len);
        base[qt.base_len] = '\0';
        src->idx = rt_st_lookup(f, base);
    } else {
        src->idx = rt_st_lookup(f, tok);
    }
    if (src->idx < 0) return -1;
    const RtStTensor *t = &f->tensors[src->idx];
    if (t->rank != 2) return src->idx;
    if (!qt.sliced) {
        src->nr = t->shape[0];
        src->nc = t->shape[1];
        return src->idx;
    }
    if (st_as_validate_quant_win((int64_t)t->shape[0], (int64_t)t->shape[1], (int64_t)qt.r0, (int64_t)qt.nr,
                                 (int64_t)qt.c0, (int64_t)qt.nc) < 0)
        return -2;
    src->r0 = qt.r0;
    src->nr = qt.nr;
    src->c0 = qt.c0;
    src->nc = qt.nc;
    return src->idx;
}

static bool rt_st_quant_upload_ex(RtState *st, RtStState *s, const RtStFile *f, const RtStQuantSrc *q, CUdeviceptr raw,
                                  uint32_t group, uint64_t *qthreads_out, char *errcode, char *errbuf, size_t errsz) {
    const RtStTensor *t = &f->tensors[q->idx];
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t in[10] = {0, (uint64_t)rt_st_dtypes[t->dtype].size, t->shape[1], sh->data_off, t->begin,
                       q->r0, q->nr, q->c0, q->nc, group}, out[8] = {0};
    if (w8e_st_quant_upload_geom((const uint8_t *)in, 80, (uint8_t *)out, 64) < 0)
        return RT_ST_ERR("ERR_INVALID_ARG", "invalid quant upload geometry");
    if (qthreads_out) *qthreads_out = out[6];
    if (out[0]) return rt_st_upload(st, s, sh, out[1], out[2], raw, NULL, errcode, errbuf, errsz);
    return rt_st_upload_strided_rows(st, s, sh, out[1], q->nr, out[3], out[4], out[5], out[5], raw, errcode, errbuf, errsz);
}

/* External 8-arg signature retained for rt_cuda_deepseek_mla.h. */
static bool rt_st_quant_upload(RtState *st, RtStState *s, const RtStFile *f, const RtStQuantSrc *q, CUdeviceptr raw,
                               char *errcode, char *errbuf, size_t errsz) {
    return rt_st_quant_upload_ex(st, s, f, q, raw, 1u, NULL, errcode, errbuf, errsz);
}

static bool rt_st_quant_exec(RtState *st, RtStState *s, const RtStFile *f, bool is_slice, const RtStQuantSrc *srcs,
                             int nnames, const RtStTensor *st_t, const RtStQuantSlotDesc *sd, const uint64_t *hs,
                             int group, size_t raw_b, size_t cbuf_b, uint32_t k32, uint32_t n32, uint32_t pk32,
                             uint64_t pack_words, uint64_t row_off0, uint64_t nrows, uint64_t col_off,
                             const RtStQuantSlicePlan *spl, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) ||
        (!is_slice && !rt_w4t_ensure_module(st, errcode, errbuf, errsz)))
        return false;
    CUdeviceptr raw = 0, cbuf = 0, err = 0;
    size_t ra = 0, ca = 0, ea = 0;
    bool ok = rt_cuda_alloc_dev(st, raw_b, &raw, &ra) && rt_cuda_alloc_dev(st, 4, &err, &ea) &&
              (!cbuf_b || rt_cuda_alloc_dev(st, cbuf_b, &cbuf, &ca));
    if (!ok) RT_ST_ERR("ERR_OOM", "temporary device buffers for quantization could not be allocated");
    if (ok && st->cu.cuMemsetD32Async(err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_ST_ERR("ERR_CUDA", "cuMemsetD32Async failed");
        ok = false;
    }
    CUdeviceptr pc = is_slice ? (CUdeviceptr)sd[0].dev_ptr : (hs[2] ? (CUdeviceptr)sd[2].dev_ptr : cbuf);
    CUdeviceptr ps = (CUdeviceptr)sd[1].dev_ptr, pp = (CUdeviceptr)sd[0].dev_ptr;
    uint32_t g32 = (uint32_t)group;
    if (!is_slice) {
        uint32_t row_off = 0;
        for (int i = 0; ok && i < nnames; ++i) {
            uint64_t qthr = 0;
            ok = rt_st_quant_upload_ex(st, s, f, &srcs[i], raw, g32, &qthr, errcode, errbuf, errsz);
            if (!ok) break;
            int sdt = rt_st_float_code((RtDtype)rt_st_dtypes[f->tensors[srcs[i].idx].dtype].rt);
            uint32_t rows = (uint32_t)srcs[i].nr;
            void *params[] = {&raw, &sdt, &pc, &ps, &rows, &k32, &g32, &row_off, &err};
            ok = rt_st_launch(st, s->fn_quant, qthr, params, errcode, errbuf, errsz) > 0;
            row_off += rows;
        }
        if (ok) {
            void *params[] = {&pc, &pp, &n32, &k32, &pk32};
            ok = rt_st_launch(st, st->cu.fn_w4t_pack, pack_words, params, errcode, errbuf, errsz) > 0;
        }
    } else {
        const RtStShard *sh = &f->shards[st_t->shard];
        int sdt = (int)spl->sdt;
        uint32_t cr32 = (uint32_t)spl->chunk_rows;
        for (uint32_t r0 = 0; ok && r0 < (uint32_t)nrows; r0 += cr32) {
            uint64_t gin[10] = {1, spl->dst_row_bytes, spl->src_row_bytes, sh->data_off, st_t->begin,
                                r0, nrows, cr32, row_off0, (uint64_t)(k32 / g32)}, gout[8] = {0};
            if (w8e_st_quant_upload_geom((const uint8_t *)gin, 80, (uint8_t *)gout, 64) < 0) {
                RT_ST_ERR("ERR_INVALID_ARG", "invalid W4 slice step geometry");
                ok = false;
                break;
            }
            uint32_t take = (uint32_t)gout[0];
            ok = spl->full_cols
                     ? rt_st_upload(st, s, sh, gout[1], gout[2], raw, NULL, errcode, errbuf, errsz)
                     : rt_st_upload_strided_rows(st, s, sh, gout[1], take, spl->src_row_bytes, col_off * spl->es,
                                                 spl->dst_row_bytes, spl->dst_row_bytes, raw, errcode, errbuf, errsz);
            if (ok) {
                void *params[] = {&raw, &sdt, &pc, &ps, &take, &k32, &g32, &r0, &err};
                ok = rt_st_launch(st, s->fn_quant, gout[3], params, errcode, errbuf, errsz) > 0;
            }
        }
    }
    if (ok) {
        uint32_t flag = 0;
        bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
        CUresult sr = cp ? rt_cuda_sync(st) : CUDA_SUCCESS;
        if (cp && sr == RT_CUDA_ERROR_DIST_TIMEOUT && !st->poisoned) {
            RT_ST_ERR("ERR_DIST_TIMEOUT", "quantization error-flag readback timed out behind a comm join");
            ok = false;
        } else if (!cp || sr != CUDA_SUCCESS) {
            st->poisoned = true;
            RT_ST_ERR("ERR_SESSION_POISONED", "quantization error-flag readback failed");
            ok = false;
        } else if (flag) {
            RT_ST_ERR("ERR_INVALID_ARG", "non-finite weights found while quantizing");
            ok = false;
        }
    }
    if (!ok && !st->poisoned) (void)rt_cuda_sync(st);
    if (raw) rt_cuda_free_dev(st, raw, ra);
    if (cbuf) rt_cuda_free_dev(st, cbuf, ca);
    if (err) rt_cuda_free_dev(st, err, ea);
    if (ok) s->tensors_loaded += is_slice ? 1u : (uint64_t)nnames;
    return ok;
}

/* Shared handle-resolution + CUDA-capable preamble for QUANT_W4 and QUANT_W4_SLICE (handle check first). */
static bool rt_st_quant_prep(RtState *st, const uint64_t *hs, int k, RtStQuantSlotDesc *sd, const char *verb,
                             char *errcode, char *errbuf, size_t errsz) {
    uint64_t rio[4] = {1, (uint64_t)k, (uint64_t)(uintptr_t)st->slots, st->comp_epoch};
    if (!hs[0] || !hs[1] ||
        w8e_st_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)hs, (int64_t)k * 8,
                             (uint8_t *)sd, (int64_t)k * (int64_t)sizeof(*sd), (const uint8_t *)rio, 32) < 0)
        return RT_ST_ERR("ERR_STALE_HANDLE", "%s: invalid handle", verb);
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st))
        return RT_ST_ERR("ERR_UNSUPPORTED", "%s requires an sm_80+ CUDA device", verb);
    return true;
}

static bool rt_st_quant_w4(RtState *st, RtStState *s, RtStFile *f, char **names, int nnames,
                           const uint64_t hs[3], int group, char *errcode, char *errbuf, size_t errsz) {
    RtStQuantSlotDesc sd[3];
    if (!rt_st_quant_prep(st, hs, 3, sd, "SAFETENSORS_LOAD_QUANT_W4", errcode, errbuf, errsz)) return false;
    if ((group != 32 && group != 64 && group != 128) || nnames < 1 || nnames > 64)
        return RT_ST_ERR("ERR_INVALID_ARG", "invalid group or tensor count for SAFETENSORS_LOAD_QUANT_W4");
    RtStQuantSrc src[64];
    RtStQuantSrcDesc sdesc[64];
    for (int i = 0; i < nnames; ++i) {
        int ti = rt_st_quant_src(f, names[i], &src[i]);
        if (ti < 0)
            return RT_ST_ERR(ti == -2 ? "ERR_INVALID_ARG" : "ERR_NOT_FOUND", "tensor/slice %.200s invalid or not found", names[i]);
        const RtStTensor *t = &f->tensors[ti];
        sdesc[i] = (RtStQuantSrcDesc){t->dtype, t->rank, t->shape[0], t->shape[1], src[i].nr, src[i].nc};
    }
    RtStQuantW4Req req = {group, nnames, sd[0], sd[1], sd[2]};
    RtStQuantW4Plan pl = {0};
    if (st_as_plan_quant_w4((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sdesc,
                            (int64_t)((size_t)nnames * sizeof(sdesc[0])), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        static const char *const qem[] = {"invalid quant target", "invalid quant target", "invalid quant target",
            "tensor must be a 2-D f32/bf16/f16 matrix", "tensors must share K and have rows",
            "total rows N must stay below 2^31", "K must be a positive multiple of the group size",
            "cannot overwrite an mmap or kv-pool slot"};
        return RT_ST_ERR("ERR_INVALID_ARG", "%s (words=%" PRIu64 " scales=%" PRIu64 ")",
                         (pl.err_code >= 3 && pl.err_code <= 7) ? qem[pl.err_code] : qem[0], pl.words, pl.nscales);
    }
    return rt_st_quant_exec(st, s, f, false, src, nnames, NULL, sd, hs, group, (size_t)pl.max_bytes,
                            hs[2] ? 0u : (size_t)(pl.code_words * 4u), (uint32_t)pl.k_cols, (uint32_t)pl.n_rows,
                            (uint32_t)pl.padded_k, pl.words, 0, 0, 0, NULL, errcode, errbuf, errsz);
}

static bool rt_st_quant_w4_slice(RtState *st, RtStState *s, RtStFile *f, const char *name, const uint64_t hs[2],
                                 int group, uint64_t row_off, uint64_t nrows, uint64_t col_off, uint64_t ncols,
                                 char *errcode, char *errbuf, size_t errsz) {
    RtStQuantSlotDesc sd[2];
    if (!rt_st_quant_prep(st, hs, 2, sd, "SAFETENSORS_LOAD_QUANT_W4_SLICE", errcode, errbuf, errsz)) return false;
    int ti = rt_st_lookup(f, name);
    if (ti < 0) return RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", name);
    const RtStTensor *t = &f->tensors[ti];
    RtStQuantSliceReq req = {group, t->dtype, t->rank, t->shape[0], t->shape[1], row_off, nrows, col_off, ncols, sd[0], sd[1]};
    RtStQuantSlicePlan pl = {0};
    if (st_as_plan_quant_w4_slice((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0) {
        static const char *const sem[] = {"invalid codes/scales", "group must be 32, 64 or 128",
            "tensor must be a 2-D f32/bf16/f16 matrix", "invalid W4 slice geometry",
            "cannot overwrite an mmap or kv-pool slot"};
        return RT_ST_ERR("ERR_INVALID_ARG", "%s (%.120s)", (pl.err_code >= 1 && pl.err_code <= 4) ? sem[pl.err_code] : sem[0], name);
    }
    return rt_st_quant_exec(st, s, f, true, NULL, 1, t, sd, hs, group, (size_t)(pl.chunk_rows * pl.dst_row_bytes), 0u,
                            (uint32_t)ncols, 0, 0, 0, row_off, nrows, col_off, &pl, errcode, errbuf, errsz);
}

static bool rt_st_load_slice_into(RtState *st, RtStState *s, RtStFile *f, const char *name, uint64_t dst_h,
                                  uint64_t row_off, uint64_t nrows, uint64_t col_off, uint64_t ncols,
                                  char *errcode, char *errbuf, size_t errsz) {
    uint64_t srio[4] = {2, dst_h, st->comp_epoch, 0}, sout[7] = {0};
    uint8_t z = 0;
    if (w8e_st_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), &z, 0, (uint8_t *)sout,
                             (int64_t)sizeof(sout), (const uint8_t *)srio, 32) < 0)
        return RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_SLICE_INTO: invalid destination");
    int ti = rt_st_lookup(f, name);
    if (ti < 0) return RT_ST_ERR("ERR_NOT_FOUND", "tensor %.200s not found", name);
    const RtStTensor *t = &f->tensors[ti];
    const RtStShard *sh = &f->shards[t->shard];
    uint64_t pio[8] = {1, dst_h, st->comp_epoch, sh->data_off, row_off, nrows, col_off, ncols};
    uint8_t pout[144] = {0};
    int64_t prc = w8e_st_prep_req((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)t,
                                  (int64_t)sizeof(*t), (const uint8_t *)pio, (int64_t)sizeof(pio), pout,
                                  (int64_t)sizeof(pout));
    if (prc == -2) return RT_ST_ERR("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_SLICE_INTO: invalid destination");
    if (prc < 0) return RT_ST_ERR("ERR_INVALID_ARG", "invalid slice/slot for %.200s", name);
    RtStLoadSlicePlan pl = {0};
    if (st_as_plan_load_slice(pout, (int64_t)sizeof(RtStLoadSliceReq), (uint8_t *)&pl, (int64_t)sizeof(pl)) < 0)
        return RT_ST_ERR(pl.err_code == 2 ? "ERR_DTYPE" : "ERR_INVALID_ARG", "invalid slice/slot for %.200s", name);
    uint64_t meta[3];
    memcpy(meta, pout + 96, sizeof(meta));
    uint64_t off = meta[1] + row_off * pl.src_row_bytes;
    bool ok = pl.full_cols
                  ? rt_st_upload(st, s, sh, off, nrows * pl.copy_bytes, (CUdeviceptr)meta[0], NULL, errcode, errbuf, errsz)
                  : rt_st_upload_strided_rows(st, s, sh, off, nrows, pl.src_row_bytes, col_off * pl.es, pl.copy_bytes,
                                              pl.copy_bytes, (CUdeviceptr)meta[0], errcode, errbuf, errsz);
    if (ok) s->tensors_loaded++;
    return ok;
}

/* ---------------------------------------------------------------------------
 * Writer (FNV-1a hash index, header plan & serialization delegated to st_as_*)
 * ------------------------------------------------------------------------- */
#define RT_ST_ENTRY_MIN_JSON 50u
_Static_assert(RT_ST_ENTRY_MIN_JSON == 50u, "RT_ST_ENTRY_MIN_JSON pin for w8e_st_writer_grow_plan");

/* ---------------------------------------------------------------------------
 * Writer
 * ------------------------------------------------------------------------- */
static void rt_st_writer_reset(RtStWriter *w) {
    free(w->entries);
    free(w->name_index);
    free(w->name_pool);
    uint32_t gen = w->gen;
    memset(w, 0, sizeof(*w));
    w->gen = gen;
}

static RtStWriter *rt_st_writer(RtStState *s, const char *tok) {
    int64_t i = rt_st_tbl_op(s->writers, sizeof(s->writers), RT_ST_MAX_WRITERS, sizeof(RtStWriter), tok, 0, 0, 0);
    return i >= 0 ? &s->writers[i] : NULL;
}

/* Keeps the index at most half full for n entries, rehashing to power-of-two capacity nc on growth. */
static bool rt_st_writer_index_grow(RtStWriter *w, uint32_t nc) {
    if (!nc) return true;
    uint32_t *ni = (uint32_t *)calloc((size_t)nc + 4u, sizeof(*ni));
    if (!ni) return false;
    free(w->name_index);
    w->name_index = ni;
    w->hcap = nc;
    if (w->n > 0)
        (void)st_as_writer_rehash((uint8_t *)w->name_index, (int64_t)((size_t)nc * 4u), (const uint8_t *)w->entries,
                                  (int64_t)((size_t)w->n * sizeof(*w->entries)), (const uint8_t *)w->name_pool,
                                  (int64_t)w->name_len);
    return true;
}

static bool rt_st_write_all(int fd, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    while (len > 0) {
        ssize_t n = write(fd, p, len);
        if (n < 0) {
            if (errno == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        p += n;
        len -= (size_t)n;
    }
    return true;
}

static bool rt_st_commit(RtState *st, RtStState *s, RtStWriter *w, char *payload, size_t psz,
                         char *errcode, char *errbuf, size_t errsz) {
    size_t sl_bytes = (size_t)w->n * sizeof(RtStWriteSlot);
    size_t sp_cap = sl_bytes + (w->name_len > sizeof(RtStWritePlan) ? w->name_len : sizeof(RtStWritePlan)) + 64u;
    uint8_t *sp = (uint8_t *)calloc(1, sp_cap), *hdr = NULL, *heap = NULL;
    uint8_t dummy_ent[sizeof(RtStWriterRec)] = {0}, dummy_pool[1] = {0};
    RtPathRef ref = {.dirfd = -1};
    char tmp_path[NAME_MAX + 1] = {0};
    int fd = -1;
    bool ok = sp != NULL, has_ref = false;
    RtStWritePlan plan = {0};
    size_t full_hdr_sz = 0;
    const char *pcode = NULL, *pmsg = NULL;
    if (!ok) RT_ST_ERR("ERR_OOM", "header construction failed");
    if (ok) {
        const uint8_t *pool_p = w->name_pool ? (const uint8_t *)w->name_pool : dummy_pool;
        uint8_t *ents_p = w->entries ? (uint8_t *)w->entries : dummy_ent;
        uint64_t rio[4] = {0, w->n, st->comp_epoch, 0};
        (void)w8e_st_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), ents_p,
                                   (int64_t)((size_t)w->n * sizeof(RtStWriterRec)), sp, (int64_t)sl_bytes,
                                   (const uint8_t *)rio, 32);
        int64_t pr = st_as_writer_plan_header(ents_p, (int64_t)((size_t)w->n * sizeof(RtStWriterRec)), pool_p,
                                              (int64_t)w->name_len, sp, (int64_t)(sl_bytes + sizeof(RtStWritePlan)));
        memcpy(&plan, sp + sl_bytes, sizeof(plan));
        if (pr < 0) {
            if (plan.err_code == 1)
                RT_ST_ERR("ERR_STALE_HANDLE", "tensor %" PRIu64 " of the writer references a freed slot", plan.err_idx);
            else if (plan.err_code == 2)
                RT_ST_ERR("ERR_DTYPE", "slot dtype %" PRIu64 " has no safetensors dtype", plan.err_a);
            else if (plan.err_code == 3)
                RT_ST_ERR("ERR_INVALID_ARG", "shape of tensor %" PRIu64 " overflows 64-bit element counts", plan.err_idx);
            else if (plan.err_code == 4)
                RT_ST_ERR("ERR_INVALID_ARG", "shape of tensor %" PRIu64 " has %" PRIu64 " elements, slot has %" PRIu64,
                          plan.err_idx, plan.err_a, plan.err_b);
            else
                RT_ST_ERR("ERR_INVALID_ARG", "header of %" PRIu64 " bytes exceeds the 100 MiB loader limit",
                          plan.header_len);
            ok = false;
        } else {
            if (w->name_len > 0) memcpy(sp + sl_bytes, w->name_pool, w->name_len);
            full_hdr_sz = 8u + (size_t)plan.header_len;
            hdr = (uint8_t *)malloc(full_hdr_sz);
            if (!hdr || st_as_writer_emit_header(ents_p, (int64_t)((size_t)w->n * sizeof(RtStWriterRec)), sp,
                                                 (int64_t)(sl_bytes + w->name_len), hdr,
                                                 (int64_t)full_hdr_sz) != (int64_t)full_hdr_sz) {
                RT_ST_ERR("ERR_OOM", "header construction failed");
                ok = false;
            }
        }
    }
    free(sp);
    if (ok && !(has_ref = rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg))) {
        RT_ST_ERR(pcode, "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
        ok = false;
    }
    if (ok && (fd = rt_pg_create_tmp(&ref, (unsigned long long)w->gen * RT_ST_MAX_WRITERS + (unsigned long long)(w - s->writers),
                                     tmp_path, sizeof(tmp_path))) < 0) {
        RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: cannot create the output file in its directory");
        ok = false;
    }
    if (ok && !rt_st_write_all(fd, hdr, full_hdr_sz)) {
        RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
        ok = false;
    }
    free(hdr);
    bool synced = false;
    for (uint32_t i = 0; ok && i < w->n; ++i) {
        RtSlot *sl = rt_lookup_handle(st, w->entries[i].handle);
        if (!sl->is_cuda) {
            if (!rt_st_write_all(fd, sl->host_ptr, sl->nbytes)) {
                RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
                ok = false;
            }
            continue;
        }
        if (!synced) {
            if (rt_cuda_sync(st) != CUDA_SUCCESS) {
                RT_ST_ERR("ERR_SESSION_POISONED", "stream sync before save failed");
                ok = false;
                break;
            }
            rt_st_pinned_init(st, s);
            for (int b = 0; ok && b < 2; ++b)
                if (!rt_st_wait_buf(st, s, b)) {
                    RT_ST_ERR("ERR_SESSION_POISONED", "staging buffer event wait failed during save");
                    ok = false;
                }
            if (ok && !s->pinned[0] && !(heap = (uint8_t *)malloc(RT_ST_CHUNK))) {
                RT_ST_ERR("ERR_OOM", "download buffer allocation failed");
                ok = false;
            }
            synced = true;
        }
        void *buf = s->pinned[0] ? s->pinned[0] : heap;
        for (size_t done = 0; ok && done < sl->nbytes;) {
            size_t len = (sl->nbytes - done) < RT_ST_CHUNK ? (sl->nbytes - done) : RT_ST_CHUNK;
            if (st->cu.cuMemcpyDtoH_v2(buf, sl->dev_ptr + done, len) != CUDA_SUCCESS) {
                st->poisoned = true;
                RT_ST_ERR("ERR_SESSION_POISONED", "cuMemcpyDtoH failed during save");
                ok = false;
            } else if (!rt_st_write_all(fd, buf, len)) {
                RT_ST_ERR("ERR_IO", "write failed: %s", strerror(errno));
                ok = false;
            }
            done += len;
        }
    }
    free(heap);
    if (fd >= 0 && close(fd) != 0 && ok) {
        RT_ST_ERR("ERR_IO", "close failed: %s", strerror(errno));
        ok = false;
    }
    if (ok && !rt_pg_commit_tmp(&ref, tmp_path, &pmsg)) {
        RT_ST_ERR("ERR_IO", "SAFETENSORS_SAVE_COMMIT: %s", pmsg);
        ok = false;
    }
    if (!ok && fd >= 0) unlinkat(ref.dirfd, tmp_path, 0);
    if (has_ref) rt_pg_release(&ref);
    if (!ok) return false;
    uint64_t total = (uint64_t)full_hdr_sz + plan.data_bytes;
    s->bytes_saved += total;
    rt_st_fmt_u64(payload, psz, total);
    return true;
}

static bool rt_st_parse_spec_rec(const char *tok, RtStWriterRec *e, char *name_out, size_t *name_len_out) {
    char buf[RT_ST_MAX_NAME * 3 + 512];
    size_t tl = strlen(tok);
    if (tl >= sizeof(buf)) return false;
    memcpy(buf, tok, tl + 1u);
    uint64_t gi[9] = {0}, go[5] = {0};
    int64_t cpos = w8e_st_writer_grow_plan((const uint8_t *)gi, (int64_t)sizeof(gi), (const uint8_t *)buf, (int64_t)tl,
                                           (uint8_t *)go, (int64_t)sizeof(go));
    e->rank = 0xffu;
    if (cpos >= 0) {
        buf[cpos] = '\0';
        if (st_as_parse_shape_spec((const uint8_t *)(buf + cpos + 1), (int64_t)(tl - (size_t)cpos - 1u), (uint8_t *)e,
                                   (int64_t)sizeof(*e)) < 0)
            return false;
    }
    size_t nl = 0;
    gi[1] = 1;
    if (!rt_st_pct_decode(buf, name_out, RT_ST_MAX_NAME + 1u, &nl) ||
        w8e_st_writer_grow_plan((const uint8_t *)gi, (int64_t)sizeof(gi), (const uint8_t *)name_out, (int64_t)nl,
                                (uint8_t *)go, (int64_t)sizeof(go)) < 0 ||
        !stp_as_utf8_valid((const uint8_t *)name_out, (int64_t)nl))
        return false;
    *name_len_out = nl;
    return true;
}

RT_ST_UNUSED static bool rt_st_parse_spec(const char *tok, RtStWriterEntry *e) {
    RtStWriterRec rec;
    memset(&rec, 0, sizeof(rec));
    char name_out[RT_ST_MAX_NAME + 1];
    size_t nl = 0;
    if (!rt_st_parse_spec_rec(tok, &rec, name_out, &nl)) return false;
    e->name = strdup(name_out);
    if (!e->name) return false;
    e->name_len = (uint32_t)nl;
    e->rank = (uint8_t)rec.rank;
    memcpy(e->shape, rec.shape, sizeof(e->shape));
    return true;
}

/* ---------------------------------------------------------------------------
 * Teardown & fork drop
 * ------------------------------------------------------------------------- */
RT_ST_UNUSED static void rt_safetensors_teardown(RtState *st) {
    rt_pg_cleanup_session(st);
#ifdef RT_STATE_HAS_SAFETENSORS
    RtStState *s = (RtStState *)st->safetensors;
    st->safetensors = NULL;
#else
    RtStState *s = rt_st_side_op(st, NULL, 2);
#endif
    if (!s) return;
    for (int i = 0; i < RT_ST_MAX_FILES; ++i) rt_st_close_file(&s->files[i]);
    for (int i = 0; i < RT_ST_MAX_WRITERS; ++i) rt_st_writer_reset(&s->writers[i]);
    if (st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck) {
        if (st->cu.stream) (void)rt_cuda_sync(st);
        for (int b = 0; b < 2; ++b) {
            if (s->ev_pending[b] && s->ev[b] && st->cu.cuEventSynchronize)
                (void)st->cu.cuEventSynchronize(s->ev[b]);
            if (s->ev[b] && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(s->ev[b]);
            if (s->pinned[b] && s->cuMemFreeHost) (void)s->cuMemFreeHost(s->pinned[b]);
        }
        if (s->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(s->mod);
    } else if (st->cu.is_capturing || st->cu.capture_stuck) {
        for (int b = 0; b < 2; ++b)
            if (s->pinned[b]) (void)rt_cublas_defer_stuck_handle(s->pinned[b]);
        if (s->mod) (void)rt_cublas_defer_stuck_handle((void *)s->mod);
    }
    free(s);
}

RT_ST_UNUSED static void rt_safetensors_fork_drop_all(void) {
#ifndef RT_STATE_HAS_SAFETENSORS
    pthread_mutex_lock(&g_rt_st_mu);
    for (int i = 0; i < RT_ST_SIDETABLE_CAP; ++i) {
        RtStState *s = g_rt_st_slots[i].state;
        g_rt_st_slots[i].owner = NULL;
        g_rt_st_slots[i].state = NULL;
        if (!s) continue;
        for (int f = 0; f < RT_ST_MAX_FILES; ++f) rt_st_close_file(&s->files[f]);
        for (int w = 0; w < RT_ST_MAX_WRITERS; ++w) rt_st_writer_reset(&s->writers[w]);
        free(s);
    }
    pthread_mutex_unlock(&g_rt_st_mu);
#endif
}

static int64_t rt_st_parse_verb_toks(int64_t vid, char **toks, int ntoks, uint64_t out[16]) {
    uint8_t flat[1024];
    W8eStSpan sp[16];
    int ncap = ntoks < 16 ? ntoks : 16;
    uint32_t pos = 0;
    for (int i = 0; i < ncap; ++i) {
        size_t l = toks[i] ? strlen(toks[i]) : 0;
        if (l <= 63u && pos + l <= sizeof(flat)) {
            memcpy(flat + pos, toks[i], l);
            sp[i] = (W8eStSpan){pos, (uint32_t)l};
            pos += (uint32_t)l;
        } else if (pos < sizeof(flat)) {
            flat[pos] = '!';
            sp[i] = (W8eStSpan){pos++, 1u};
        } else {
            sp[i] = (W8eStSpan){0, 0};
        }
    }
    memset(out, 0, 128u);
    out[0] = (uint64_t)vid;
    out[1] = (uint64_t)ntoks;
    return w8e_st_parse_verb_args(flat, (int64_t)pos, (const uint8_t *)sp, (int64_t)((size_t)ncap * 8u),
                                  (uint8_t *)out, 128);
}

/* ---------------------------------------------------------------------------
 * Dispatcher: 1 = handled OK, -1 = handled error, 0 = not a SAFETENSORS_ verb
 * ------------------------------------------------------------------------- */
RT_NOINLINE RT_ST_UNUSED static int rt_safetensors_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                       char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "SAFETENSORS_", 12) != 0) return 0;
    payload[0] = '\0';
    if (st->is_cuda && st->cu.is_capturing)
        return RT_ST_ERRI("ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
    RtStState *s = rt_st_state(st);
    if (!s) return RT_ST_ERRI("ERR_OOM", "safetensors state allocation failed");
    int64_t vid = st_as_match_verb((const uint8_t *)(verb + 12), (int64_t)strlen(verb + 12));
    if (vid <= 0) return RT_ST_ERRI("ERR_PARSE", "unknown SAFETENSORS verb");
    uint64_t va[16] = {0};
    int64_t vrc = 0;
    if (vid <= 7) {
        vrc = rt_st_parse_verb_toks(vid, toks, ntoks, va);
        if (vrc == -1) return RT_ST_ERRI("ERR_PARSE", "%s: invalid arguments", verb);
    }
    if (vid == 1 || vid == 2)
        return rt_st_open_common(st, s, toks[3], vid == 2, payload, psz, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 3) {
        int nf = (int)rt_st_tbl_op(s->files, sizeof(s->files), RT_ST_MAX_FILES, sizeof(RtStFile), NULL, 2, 0, 0);
        int nw = (int)rt_st_tbl_op(s->writers, sizeof(s->writers), RT_ST_MAX_WRITERS, sizeof(RtStWriter), NULL, 2, 0, 0);
        snprintf(payload, psz, "open_files=%d open_writers=%d tensors_loaded=%" PRIu64 " bytes_loaded=%" PRIu64
                 " load_ms=%.3f load_gbps=%.3f bytes_saved=%" PRIu64 " pinned_bytes=%zu",
                 nf, nw, s->tensors_loaded, s->bytes_loaded, s->load_seconds * 1e3,
                 s->load_seconds > 0 ? (double)s->bytes_loaded / s->load_seconds / 1e9 : 0.0, s->bytes_saved,
                 s->pinned[0] ? 2 * RT_ST_CHUNK : (size_t)0);
        return 1;
    }
    if (vid == 4) {
        int64_t slot = rt_st_tbl_op(s->writers, sizeof(s->writers), RT_ST_MAX_WRITERS, sizeof(RtStWriter), NULL, 1, 0, 0);
        if (slot < 0) return RT_ST_ERRI("ERR_OOM", "too many open writers");
        RtStWriter *w = &s->writers[slot];
        if (!rt_st_pct_decode(toks[3], w->path, sizeof(w->path) - 64, NULL) || !w->path[0]) {
            w->path[0] = '\0';
            return RT_ST_ERRI("ERR_INVALID_ARG", "SAFETENSORS_SAVE_BEGIN: bad path token");
        }
        RtPathRef ref;
        const char *pcode = NULL, *pmsg = NULL;
        if (!rt_pg_resolve(st, w->path, true, &ref, &pcode, &pmsg)) {
            w->path[0] = '\0';
            return RT_ST_ERRI(pcode, "SAFETENSORS_SAVE_BEGIN: %s", pmsg);
        }
        rt_pg_release(&ref);
        w->in_use = true;
        w->gen++;
        uint64_t wid = (uint64_t)rt_st_tbl_op(s->writers, sizeof(s->writers), RT_ST_MAX_WRITERS, sizeof(RtStWriter),
                                              NULL, 3, slot, (int64_t)w->gen);
        rt_st_fmt_u64(payload, psz, wid);
        return 1;
    }
    if (vid >= 5 && vid <= 7) {
        RtStWriter *w = rt_st_writer(s, toks[3]);
        if (!w) return RT_ST_ERRI("ERR_INVALID_ARG", "stale or unknown writer id");
        if (vid == 7) {
            rt_st_writer_reset(w);
            return 1;
        }
        if (vid == 6) {
            bool ok = rt_st_commit(st, s, w, payload, psz, errcode, errbuf, errsz);
            rt_st_writer_reset(w);
            return ok ? 1 : -1;
        }
        RtStWriterRec e = {0};
        char name_buf[RT_ST_MAX_NAME + 1];
        size_t nl = 0;
        if (vrc < 0 || !rt_lookup_handle(st, va[2])) return RT_ST_ERRI("ERR_STALE_HANDLE", "SAFETENSORS_SAVE_ADD: invalid handle");
        if (!rt_st_parse_spec_rec(toks[4], &e, name_buf, &nl))
            return RT_ST_ERRI("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: bad name[:d0xd1...] spec");
        uint64_t gi[9] = {2, w->n, w->cap, w->hcap, w->name_len, w->name_cap, nl, w->header_min, 0}, go[5] = {0};
        uint8_t z = 0;
        if (w8e_st_writer_grow_plan((const uint8_t *)gi, 72, &z, 0, (uint8_t *)go, 40) < 0)
            return RT_ST_ERRI("ERR_OOM", "writer name pool growth failed");
        if (go[0]) {
            char *np = (char *)realloc(w->name_pool, (size_t)go[0]);
            if (!np) return RT_ST_ERRI("ERR_OOM", "writer name pool growth failed");
            w->name_pool = np;
            w->name_cap = (size_t)go[0];
        }
        memcpy(w->name_pool + w->name_len, name_buf, nl + 1u);
        if (w->hcap > 0) {
            uint64_t key_meta[2] = {(uint64_t)w->name_len, (uint64_t)nl};
            memcpy((uint8_t *)w->name_index + (size_t)w->hcap * 4u, key_meta, 16u);
            if (st_as_writer_find((const uint8_t *)w->name_index, (int64_t)((size_t)w->hcap * 4u + 16u),
                                  (const uint8_t *)w->entries, (int64_t)((size_t)w->n * sizeof(*w->entries)),
                                  (const uint8_t *)w->name_pool, (int64_t)go[4]))
                return RT_ST_ERRI("ERR_INVALID_ARG", "SAFETENSORS_SAVE_ADD: duplicate tensor name");
        }
        gi[0] = 1;
        gi[5] = w->name_cap;
        gi[8] = (uint64_t)st_as_json_escaped_len((const uint8_t *)name_buf, (int64_t)nl);
        int64_t gr = w8e_st_writer_grow_plan((const uint8_t *)gi, 72, &z, 0, (uint8_t *)go, 40);
        if (gr < 0)
            return RT_ST_ERRI(gr == -3 ? "ERR_INVALID_ARG" : "ERR_OOM",
                              gr == -3 ? "SAFETENSORS_SAVE_ADD: header would exceed the 100 MiB loader limit"
                                       : "writer holds too many tensors");
        if (!rt_st_writer_index_grow(w, (uint32_t)go[1])) return RT_ST_ERRI("ERR_OOM", "writer index growth failed");
        if (go[2]) {
            RtStWriterRec *ne = (RtStWriterRec *)realloc(w->entries, (size_t)go[2] * sizeof(*ne));
            if (!ne) return RT_ST_ERRI("ERR_OOM", "writer growth failed");
            w->entries = ne;
            w->cap = (uint32_t)go[2];
        }
        e.name_off = (uint64_t)w->name_len;
        e.name_len = (uint32_t)nl;
        e.handle = va[2];
        w->name_len = (size_t)go[4];
        w->entries[w->n++] = e;
        (void)st_as_writer_put((uint8_t *)w->name_index, (int64_t)((size_t)w->hcap * 4u), (const uint8_t *)w->entries,
                               (int64_t)((size_t)w->n * sizeof(*w->entries)), (const uint8_t *)w->name_pool,
                               (int64_t)w->name_len);
        w->header_min = go[3];
        return 1;
    }
    if (ntoks < 4) return RT_ST_ERRI("ERR_PARSE", "%s expects a file id", verb);
    RtStFile *f = rt_st_file(s, toks[3]);
    if (!f) return RT_ST_ERRI("ERR_INVALID_ARG", "stale or unknown safetensors file id");
    vrc = rt_st_parse_verb_toks(vid, toks, ntoks, va);
    if (vrc == -1) return RT_ST_ERRI("ERR_PARSE", "%s: invalid arguments", verb);
    if (vid == 8) {
        rt_st_close_file(f);
        return 1;
    }
    if (vid == 9) {
        uint64_t start = va[2], max = va[3];
        size_t bpos = 26u;
        for (uint32_t tmp_n = f->n; tmp_n >= 10u; tmp_n /= 10u) bpos++;
        if (psz <= bpos) return RT_ST_ERRI("ERR_INTERNAL", "payload too small");
        size_t bsz = psz - bpos, bp = 0;
        char *body = payload + bpos;
        body[0] = '\0';
        uint64_t i = start;
        uint8_t pout[144] = {0}, z = 0;
        for (; i < f->n && i - start < max; ++i) {
            const RtStTensor *t = &f->tensors[i];
            uint64_t pio[8] = {2, i, 0, bp ? 1u : 0u, 0, 0, 0, 0};
            if (w8e_st_prep_req(&z, 0, (const uint8_t *)t, (int64_t)sizeof(*t), (const uint8_t *)pio, 64, pout, 144) < 0)
                return RT_ST_ERRI("ERR_INTERNAL", "SAFETENSORS_LIST: entry %" PRIu64 " format prep failed", i);
            int64_t w = st_as_fmt_list_entry((const uint8_t *)t->name, (int64_t)t->name_len, pout,
                                             (int64_t)sizeof(RtStFmtTensor), (uint8_t *)(body + bp), (int64_t)(bsz - bp));
            if (w < 0) {
                body[bp] = '\0';
                break;
            }
            bp += (size_t)w;
        }
        if (i == start && start < f->n && max > 0)
            return RT_ST_ERRI("ERR_INTERNAL", "SAFETENSORS_LIST: entry %" PRIu64 " does not fit the reply", start);
        uint64_t fio[6] = {1, f->n, i, bpos, bp, 0};
        if (w8e_st_fmt_reply((const uint8_t *)fio, 48, (uint8_t *)payload, (int64_t)psz) < 0)
            return RT_ST_ERRI("ERR_INTERNAL", "SAFETENSORS_LIST: next index formatting failed");
        return 1;
    }
    if (vid == 10) {
        int i = rt_st_lookup(f, toks[4]);
        if (i < 0) return RT_ST_ERRI("ERR_NOT_FOUND", "tensor not found");
        const RtStTensor *t = &f->tensors[i];
        uint64_t pio[8] = {2, (uint64_t)i, 0, f->shards[t->shard].data_off + t->begin, 0, 0, 0, 0};
        uint8_t pout[144] = {0}, z = 0;
        if (w8e_st_prep_req(&z, 0, (const uint8_t *)t, (int64_t)sizeof(*t), (const uint8_t *)pio, 64, pout, 144) < 0 ||
            st_as_fmt_info(pout, (int64_t)sizeof(RtStFmtTensor), (uint8_t *)payload, (int64_t)psz) < 0)
            payload[0] = '\0';
        return 1;
    }
    if (vid == 11 || vid == 12) {
        int i = rt_st_lookup(f, toks[4]);
        if (i < 0) return RT_ST_ERRI("ERR_NOT_FOUND", "tensor %.200s not found", toks[4]);
        const RtStTensor *t = &f->tensors[i];
        if (vid == 12) {
            if (vrc < 0) return RT_ST_ERRI("ERR_STALE_HANDLE", "SAFETENSORS_LOAD_INTO: invalid destination or offset");
            if (!rt_st_load_tensor(st, s, f, t, va[2], va[3], true, errcode, errbuf, errsz)) return -1;
            s->tensors_loaded++;
            return 1;
        }
        if (vrc == -2) return RT_ST_ERRI("ERR_PARSE", "bad dtype");
        int64_t rdt = va[2] == 10u ? st_as_raw_dtype((int64_t)t->dtype) : (int64_t)va[2];
        if (rdt < 0) return RT_ST_ERRI("ERR_DTYPE", "%s tensors have no runtime dtype", rt_st_dtypes[t->dtype].name);
        if (t->numel > (uint64_t)INT64_MAX) return RT_ST_ERRI("ERR_INVALID_ARG", "tensor too large");
        uint64_t h = 0;
        char aerr[128];
        int slot = rt_alloc_slot_ex(st, (RtDtype)rdt, (int64_t)t->numel, false, &h, aerr, sizeof(aerr));
        if (slot < 0) return RT_ST_ERRI("ERR_OOM", "%s", aerr);
        if (!rt_st_load_tensor(st, s, f, t, h, 0, false, errcode, errbuf, errsz)) {
            rt_free_slot_idx(st, slot);
            return -1;
        }
        s->tensors_loaded++;
        rt_st_fmt_u64(payload, psz, h);
        return 1;
    }
    if (vid == 13) {
        uint64_t hs[3] = {va[2], va[3], va[4]};
        return rt_st_quant_w4(st, s, f, toks + 8, (int)va[6], hs, (int)va[5], errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 14) {
        uint64_t hs[2] = {va[2], va[3]};
        return rt_st_quant_w4_slice(st, s, f, toks[11], hs, (int)va[4], va[5], va[6], va[7], va[8], errcode, errbuf, errsz) ? 1 : -1;
    }
    return rt_st_load_slice_into(st, s, f, toks[4], va[2], va[3], va[4], va[5], va[6], errcode, errbuf, errsz) ? 1 : -1;
}

#endif /* ALIEN_ML_RT_SAFETENSORS_H */
