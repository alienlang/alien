/* AlienVLM Transactional Single-FD Safetensors Loader (<= 350 lines). */
#ifndef ALIEN_VLM_SAFETENSORS_CUH
#define ALIEN_VLM_SAFETENSORS_CUH

#include <cerrno>
#include <climits>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <dirent.h>
#include <algorithm>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>
#include "vlm_internal.cuh"
#include "vlm_json_strict.cuh"

static inline uint16_t vlm_f32_to_bf16_rne(float x, int *ok) {
    uint32_t u = 0; memcpy(&u, &x, sizeof(u));
    if (((u >> 23) & 0xFFu) == 0xFFu) { *ok = 0; return 0u; }
    uint32_t r = u + 0x7FFFu + ((u >> 16) & 1u);
    uint16_t bf = (uint16_t)(r >> 16);
    if ((bf & 0x7F80u) == 0x7F80u) { *ok = 0; return 0u; }
    return bf;
}
static inline int vlm_check_bf16_finite(const uint16_t *p, size_t n) {
    for (size_t i = 0; i < n; ++i) if ((p[i] & 0x7F80u) == 0x7F80u) return 0;
    return 1;
}
static inline int vlm_pread_exact(int fd, void *buf, size_t n, uint64_t off) {
    if (n == 0u) return 1;
    if (!buf || off > (uint64_t)INT64_MAX || (uint64_t)n > (uint64_t)INT64_MAX - off) return 0;
    uint8_t *dst = (uint8_t *)buf; size_t done = 0;
    while (done < n) {
        ssize_t r = pread(fd, dst + done, n - done, (off_t)(off + done));
        if (r < 0 && errno == EINTR) continue;
        if (r <= 0) return 0;
        done += (size_t)r;
    }
    return 1;
}
struct VlmStEntry { std::string shard_path; uint32_t dtype; uint64_t data_off, byte_len; std::vector<uint64_t> shape; };

static inline uint64_t vlm_safetensors_dtype_bytes(const std::string &dt, uint32_t *code) {
    if (dt == "BF16") { *code = 0u; return 2ULL; }
    if (dt == "F32")  { *code = 1u; return 4ULL; }
    if (dt == "F16")  { *code = 2u; return 2ULL; }
    *code = 99u;
    if (dt == "BOOL" || dt == "U8" || dt == "I8" || dt == "F8_E4M3" || dt == "F8_E5M2") return 1ULL;
    if (dt == "I16" || dt == "U16") return 2ULL;
    if (dt == "I32" || dt == "U32") return 4ULL;
    if (dt == "F64" || dt == "I64" || dt == "U64") return 8ULL;
    return 0ULL;
}

static inline int vlm_parse_safetensors_hdr(const std::string &path, int fd, uint64_t fsize,
                                            std::unordered_map<std::string, VlmStEntry> &out, VlmError *err) {
    auto fail = [&](int code, const char *m) -> int { vlm_set_err(err, code, VLM_DMA_DRAINED, "%s (%s)", m, path.c_str()); return code; };
    uint64_t hlen = 0;
    if (fsize < 8ULL || !vlm_pread_exact(fd, &hlen, 8, 0) || hlen == 0 || hlen > (64ULL << 20) || 8ULL + hlen > fsize)
        return fail(VLM_ERR_IO, "invalid safetensors header length");
    std::string hdr((size_t)hlen, '\0');
    if (!vlm_pread_exact(fd, &hdr[0], (size_t)hlen, 8ULL)) return fail(VLM_ERR_IO, "short read on header");
    if (!vlm_valid_utf8(hdr)) return fail(VLM_ERR_IO, "invalid UTF-8 in safetensors header");
    uint64_t data_base = 8ULL + hlen;
    size_t i = 0; vlm_skip_ws(hdr, i);
    if (i >= hdr.size() || hdr[i++] != '{') return fail(VLM_ERR_IO, "malformed safetensors header root");
    std::vector<std::pair<uint64_t, uint64_t>> spans;
    std::unordered_map<std::string, VlmStEntry> local_entries;
    std::unordered_set<std::string> top_seen;
    bool root_closed = false;
    vlm_skip_ws(hdr, i);
    if (i < hdr.size() && hdr[i] == '}') { ++i; root_closed = true; }
    while (!root_closed && i < hdr.size()) {
        std::string key;
        if (!vlm_parse_json_str(hdr, i, key) || !top_seen.insert(key).second) return fail(VLM_ERR_IO, "bad or duplicate header key");
        vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != ':') return fail(VLM_ERR_IO, "expected ':'");
        if (key == "__metadata__") {
            vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != '{') return fail(VLM_ERR_IO, "__metadata__ must be object");
            vlm_skip_ws(hdr, i); std::unordered_set<std::string> mk_seen; bool m_ok = false;
            if (i < hdr.size() && hdr[i] == '}') { ++i; m_ok = true; }
            while (!m_ok && i < hdr.size()) {
                std::string mk, mv;
                if (!vlm_parse_json_str(hdr, i, mk) || !mk_seen.insert(mk).second) return fail(VLM_ERR_IO, "bad __metadata__ key");
                vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != ':') return fail(VLM_ERR_IO, "bad __metadata__ ':'");
                if (!vlm_parse_json_str(hdr, i, mv)) return fail(VLM_ERR_IO, "__metadata__ values must be strings");
                vlm_skip_ws(hdr, i); if (i >= hdr.size()) return fail(VLM_ERR_IO, "unterminated __metadata__");
                if (hdr[i] == '}') { ++i; m_ok = true; } else if (hdr[i++] != ',') return fail(VLM_ERR_IO, "expected ',' in __metadata__");
            }
            if (!m_ok) return fail(VLM_ERR_IO, "malformed __metadata__");
        } else {
            vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != '{') return fail(VLM_ERR_IO, "tensor entry must be object");
            VlmStEntry e; e.shard_path = path; e.dtype = 99u; e.data_off = 0; e.byte_len = 0;
            uint64_t o0 = 0, o1 = 0, dt_bytes = 0; unsigned seen_mask = 0u; bool obj_closed = false;
            std::unordered_set<std::string> fseen;
            vlm_skip_ws(hdr, i);
            if (i < hdr.size() && hdr[i] == '}') { ++i; obj_closed = true; }
            while (!obj_closed && i < hdr.size()) {
                std::string fk; if (!vlm_parse_json_str(hdr, i, fk) || !fseen.insert(fk).second) return fail(VLM_ERR_IO, "bad or duplicate tensor field");
                vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != ':') return fail(VLM_ERR_IO, "expected ':' in tensor");
                if (fk == "dtype") {
                    seen_mask |= 1u; std::string dt; if (!vlm_parse_json_str(hdr, i, dt)) return fail(VLM_ERR_IO, "bad dtype");
                    dt_bytes = vlm_safetensors_dtype_bytes(dt, &e.dtype);
                    if (dt_bytes == 0ULL) return fail(VLM_ERR_IO, "unknown safetensors dtype");
                } else if (fk == "shape") {
                    seen_mask |= 2u; vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != '[') return fail(VLM_ERR_IO, "bad shape");
                    vlm_skip_ws(hdr, i); bool arr_ok = false;
                    if (i < hdr.size() && hdr[i] == ']') { ++i; arr_ok = true; }
                    while (!arr_ok && i < hdr.size()) {
                        uint64_t dim = 0; if (!vlm_parse_json_u64(hdr, i, dim)) return fail(VLM_ERR_IO, "bad shape dim");
                        e.shape.push_back(dim); vlm_skip_ws(hdr, i); if (i >= hdr.size()) return fail(VLM_ERR_IO, "unterminated shape");
                        if (hdr[i] == ']') { ++i; arr_ok = true; } else if (hdr[i++] != ',') return fail(VLM_ERR_IO, "expected ',' in shape");
                    }
                    if (!arr_ok) return fail(VLM_ERR_IO, "malformed shape");
                } else if (fk == "data_offsets") {
                    seen_mask |= 4u; vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != '[') return fail(VLM_ERR_IO, "bad data_offsets");
                    if (!vlm_parse_json_u64(hdr, i, o0)) return fail(VLM_ERR_IO, "bad o0");
                    vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != ',') return fail(VLM_ERR_IO, "expected ',' in data_offsets");
                    if (!vlm_parse_json_u64(hdr, i, o1)) return fail(VLM_ERR_IO, "bad o1");
                    vlm_skip_ws(hdr, i); if (i >= hdr.size() || hdr[i++] != ']') return fail(VLM_ERR_IO, "unterminated data_offsets");
                } else return fail(VLM_ERR_IO, "unknown tensor metadata field");
                vlm_skip_ws(hdr, i); if (i >= hdr.size()) return fail(VLM_ERR_IO, "unterminated tensor object");
                if (hdr[i] == '}') { ++i; obj_closed = true; } else if (hdr[i++] != ',') return fail(VLM_ERR_IO, "expected ',' in tensor");
            }
            if (!obj_closed || seen_mask != 7u) return fail(VLM_ERR_IO, "incomplete tensor entry");
            if (o1 < o0 || data_base > fsize || o1 > fsize - data_base) return fail(VLM_ERR_BOUNDS, "tensor out of file bounds");
            uint64_t elems = 1ULL, expect_bytes = 0ULL;
            for (uint64_t d : e.shape) if (!vlm_mul_u64(elems, d, &elems)) return fail(VLM_ERR_INVALID_ARG, "shape overflow");
            if (!vlm_mul_u64(elems, dt_bytes, &expect_bytes) || expect_bytes != (o1 - o0))
                return fail(VLM_ERR_INVALID_ARG, "tensor shape/dtype byte length mismatch");
            if (out.count(key) || local_entries.count(key)) return fail(VLM_ERR_INVALID_ARG, "duplicate tensor across shards");
            spans.emplace_back(o0, o1);
            e.data_off = data_base + o0; e.byte_len = o1 - o0; local_entries.emplace(key, std::move(e));
        }
        vlm_skip_ws(hdr, i); if (i >= hdr.size()) return fail(VLM_ERR_IO, "unterminated header root");
        if (hdr[i] == '}') { ++i; root_closed = true; } else if (hdr[i++] != ',') return fail(VLM_ERR_IO, "expected ',' in root");
    }
    vlm_skip_ws(hdr, i);
    if (!root_closed || i != hdr.size()) return fail(VLM_ERR_IO, "malformed safetensors header JSON");
    std::sort(spans.begin(), spans.end());
    uint64_t payload_sz = fsize - data_base, cursor = 0ULL;
    for (const auto &sp : spans) {
        if (sp.first != cursor) return fail(VLM_ERR_INVALID_ARG, "overlapping or non-contiguous payload intervals");
        cursor = sp.second;
    }
    if (cursor != payload_sz) return fail(VLM_ERR_INVALID_ARG, "unindexed trailing payload bytes");
    for (auto &kv : local_entries) out.emplace(kv.first, std::move(kv.second));
    return VLM_OK;
}

static inline int vlm_check_exact_shape(const std::vector<uint64_t> &got, std::initializer_list<uint64_t> want) {
    if (got.size() != want.size()) return 0;
    size_t k = 0; for (uint64_t d : want) if (got[k++] != d) return 0;
    return 1;
}

static inline int vlm_upload_tensor_bf16(VlmEngine *eng, int fd, const VlmStEntry &e,
                                         __nv_bfloat16 *dst_gpu, std::initializer_list<uint64_t> expect_shape, VlmError *err) {
    uint64_t expected_elems = 1ULL, expect_bytes = 0ULL;
    for (uint64_t d : expect_shape) if (!vlm_mul_u64(expected_elems, d, &expected_elems)) return VLM_ERR_INVALID_ARG;
    uint64_t elem_sz = (e.dtype == 0u) ? 2ULL : (e.dtype == 1u) ? 4ULL : 0ULL;
    if (elem_sz == 0ULL || !vlm_mul_u64(expected_elems, elem_sz, &expect_bytes) ||
        e.byte_len != expect_bytes || !vlm_check_exact_shape(e.shape, expect_shape)) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "tensor byte/dtype/shape mismatch"); return VLM_ERR_INVALID_ARG;
    }
    uint64_t max_chunk_elems = (e.dtype == 0u) ? (32ULL << 20) : (8ULL << 20);
    for (uint64_t done = 0; done < expected_elems; ) {
        uint64_t cnt = std::min(max_chunk_elems, expected_elems - done);
        uint8_t *slot0 = (uint8_t *)eng->h_stage;
        if (!vlm_pread_exact(fd, slot0, (size_t)(cnt * elem_sz), e.data_off + done * elem_sz)) {
            vlm_set_err(err, VLM_ERR_IO, VLM_DMA_DRAINED, "short pread during tensor upload"); return VLM_ERR_IO;
        }
        const void *h_src = slot0;
        if (e.dtype == 0u) {
            if (!vlm_check_bf16_finite((const uint16_t *)slot0, (size_t)cnt)) { vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "nonfinite BF16 weight"); return VLM_ERR_NONFINITE; }
        } else {
            uint16_t *slot1 = (uint16_t *)(slot0 + (32ULL << 20));
            const float *fsrc = (const float *)slot0; int ok = 1;
            for (uint64_t k = 0; k < cnt; ++k) { slot1[k] = vlm_f32_to_bf16_rne(fsrc[k], &ok); if (!ok) { vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "nonfinite F32 weight"); return VLM_ERR_NONFINITE; } }
            h_src = slot1;
        }
        if (cudaMemcpyAsync(dst_gpu + done, h_src, (size_t)(cnt * 2ULL), cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) {
            eng->dma_quarantined = 1u; eng->poisoned = 1u;
            vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE, "H2D upload enqueue failed"); return VLM_ERR_CUDA;
        }
        int rc = vlm_drain_stream(eng, err, "vlm_upload_tensor_bf16");
        if (rc != VLM_OK) return rc;
        done += cnt;
    }
    return VLM_OK;
}

static inline int vlm_upload_padded_2d(VlmEngine *eng, int fd, const VlmStEntry &e,
                                       __nv_bfloat16 *dst_gpu, uint64_t rows, uint64_t src_cols,
                                       uint64_t dst_cols, std::initializer_list<uint64_t> expect_shape, VlmError *err) {
    uint64_t elem_sz = (e.dtype == 0u) ? 2ULL : (e.dtype == 1u) ? 4ULL : 0ULL;
    uint64_t expect_bytes = 0ULL, src_row_bytes = 0ULL, dst_row_bytes = 0ULL;
    if (elem_sz == 0ULL || !rows || !src_cols || dst_cols < src_cols ||
        !vlm_mul_u64(src_cols, elem_sz, &src_row_bytes) || !vlm_mul_u64(dst_cols, 2ULL, &dst_row_bytes) ||
        !vlm_mul_u64(rows, src_row_bytes, &expect_bytes) ||
        e.byte_len != expect_bytes || !vlm_check_exact_shape(e.shape, expect_shape)) {
        vlm_set_err(err, VLM_ERR_INVALID_ARG, VLM_DMA_DRAINED, "padded tensor byte/dtype/shape mismatch"); return VLM_ERR_INVALID_ARG;
    }
    uint8_t *slot0 = (uint8_t *)eng->h_stage;
    uint16_t *slot1 = (uint16_t *)(slot0 + (32ULL << 20));
    uint64_t max_rows = std::min<uint64_t>(rows, (32ULL << 20) / src_row_bytes);
    max_rows = std::min<uint64_t>(max_rows, (16ULL << 20) / dst_row_bytes);
    if (max_rows == 0ULL) {
        vlm_set_err(err, VLM_ERR_BOUNDS, VLM_DMA_DRAINED, "padded tensor row exceeds staging slot"); return VLM_ERR_BOUNDS;
    }
    for (uint64_t rdone = 0; rdone < rows; ) {
        uint64_t rcnt = std::min(max_rows, rows - rdone);
        if (!vlm_pread_exact(fd, slot0, (size_t)(rcnt * src_cols * elem_sz), e.data_off + rdone * src_cols * elem_sz)) {
            vlm_set_err(err, VLM_ERR_IO, VLM_DMA_DRAINED, "short pread during padded upload"); return VLM_ERR_IO;
        }
        memset(slot1, 0, (size_t)(rcnt * dst_cols * 2ULL));
        for (uint64_t r = 0; r < rcnt; ++r) {
            if (e.dtype == 0u) {
                const uint16_t *s = (const uint16_t *)slot0 + r * src_cols;
                if (!vlm_check_bf16_finite(s, (size_t)src_cols)) { vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "nonfinite padded BF16 weight"); return VLM_ERR_NONFINITE; }
                memcpy(slot1 + r * dst_cols, s, (size_t)(src_cols * 2ULL));
            } else {
                const float *s = (const float *)slot0 + r * src_cols; int ok = 1;
                for (uint64_t c = 0; c < src_cols; ++c) { slot1[r * dst_cols + c] = vlm_f32_to_bf16_rne(s[c], &ok); if (!ok) { vlm_set_err(err, VLM_ERR_NONFINITE, VLM_DMA_DRAINED, "nonfinite padded F32 weight"); return VLM_ERR_NONFINITE; } }
            }
        }
        if (cudaMemcpyAsync(dst_gpu + rdone * dst_cols, slot1, (size_t)(rcnt * dst_cols * 2ULL), cudaMemcpyHostToDevice, eng->stream) != cudaSuccess) {
            eng->dma_quarantined = 1u; eng->poisoned = 1u;
            vlm_set_err(err, VLM_ERR_CUDA, VLM_DMA_UNPROVEN_QUARANTINE, "padded H2D upload enqueue failed"); return VLM_ERR_CUDA;
        }
        int rc = vlm_drain_stream(eng, err, "vlm_upload_padded_2d");
        if (rc != VLM_OK) return rc;
        rdone += rcnt;
    }
    return VLM_OK;
}

static inline int vlm_parse_generation_config(const std::string &dir, VlmEngine *eng, VlmError *err) {
    auto fail = [&](int code, const char *m) -> int { vlm_set_err(err, code, VLM_DMA_DRAINED, "%s", m); return code; };
    std::string path = dir + "/generation_config.json";
    int fd = open(path.c_str(), O_RDONLY | O_NONBLOCK);
    if (fd < 0) return fail(VLM_ERR_INVALID_ARG, "required generation_config.json missing");
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > (1 << 20)) {
        close(fd); return fail(VLM_ERR_INVALID_ARG, "invalid generation_config.json file");
    }
    std::string s((size_t)st.st_size, '\0');
    int rok = vlm_pread_exact(fd, &s[0], (size_t)st.st_size, 0); close(fd);
    if (!rok) return fail(VLM_ERR_IO, "failed to read generation_config.json");
    if (!vlm_valid_utf8(s)) return fail(VLM_ERR_INVALID_ARG, "invalid UTF-8 in generation_config.json");
    uint32_t loc_num_eos = 0u; int32_t loc_eos[8] = {0}; int32_t loc_pad = -1;
    std::unordered_set<std::string> seen;
    bool closed = false;
    size_t i = 0; vlm_skip_ws(s, i);
    if (i >= s.size() || s[i++] != '{') return fail(VLM_ERR_INVALID_ARG, "malformed generation_config.json");
    vlm_skip_ws(s, i);
    if (i < s.size() && s[i] == '}') { ++i; closed = true; }
    while (!closed && i < s.size()) {
        std::string k; if (!vlm_parse_json_str(s, i, k) || !seen.insert(k).second) return fail(VLM_ERR_INVALID_ARG, "bad or duplicate key in generation_config.json");
        vlm_skip_ws(s, i); if (i >= s.size() || s[i++] != ':') return fail(VLM_ERR_INVALID_ARG, "expected ':' in generation_config.json");
        if (k == "eos_token_id") {
            vlm_skip_ws(s, i);
            if (i < s.size() && s[i] == '[') {
                ++i; vlm_skip_ws(s, i); bool arr_ok = false;
                if (i < s.size() && s[i] == ']') { ++i; arr_ok = true; }
                while (!arr_ok && i < s.size()) {
                    uint64_t id = 0; if (!vlm_parse_json_u64(s, i, id) || id >= eng->cfg.vocab_size || loc_num_eos >= 8u) return fail(VLM_ERR_INVALID_ARG, "bad eos_token_id");
                    loc_eos[loc_num_eos++] = (int32_t)id; vlm_skip_ws(s, i); if (i >= s.size()) return fail(VLM_ERR_INVALID_ARG, "unterminated eos array");
                    if (s[i] == ']') { ++i; arr_ok = true; } else if (s[i++] != ',') return fail(VLM_ERR_INVALID_ARG, "expected ',' in eos array");
                }
                if (!arr_ok) return fail(VLM_ERR_INVALID_ARG, "malformed eos_token_id array");
            } else {
                uint64_t id = 0; if (!vlm_parse_json_u64(s, i, id) || id >= eng->cfg.vocab_size) return fail(VLM_ERR_INVALID_ARG, "bad eos_token_id");
                loc_eos[loc_num_eos++] = (int32_t)id;
            }
        } else if (k == "pad_token_id") {
            uint64_t id = 0; if (!vlm_parse_json_u64(s, i, id) || id >= eng->cfg.vocab_size) return fail(VLM_ERR_INVALID_ARG, "bad pad_token_id");
            loc_pad = (int32_t)id;
        } else if (!vlm_skip_json_val(s, i)) return fail(VLM_ERR_INVALID_ARG, "malformed value in generation_config.json");
        vlm_skip_ws(s, i); if (i >= s.size()) return fail(VLM_ERR_INVALID_ARG, "unterminated generation_config.json");
        if (s[i] == '}') { ++i; closed = true; } else if (s[i++] != ',') return fail(VLM_ERR_INVALID_ARG, "expected ',' in generation_config.json");
    }
    vlm_skip_ws(s, i);
    if (!closed || i != s.size() || loc_num_eos == 0u || loc_pad < 0) return fail(VLM_ERR_INVALID_ARG, "generation_config.json incomplete");
    eng->num_eos_ids = loc_num_eos;
    memcpy(eng->eos_ids, loc_eos, sizeof(loc_eos));
    eng->pad_id = loc_pad;
    return VLM_OK;
}

#endif /* ALIEN_VLM_SAFETENSORS_CUH */
