#ifndef AE_SAFETENSORS_CUH
#define AE_SAFETENSORS_CUH

#include <cuda_bf16.h>
#include <cuda_fp16.h>
#include <cuda_runtime.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#include <string>
#include <unordered_map>
#include <vector>

#include "alien_embed_cuda.h"

/* Minimal, strict, overflow-safe Safetensors reader supporting single-file
 * model.safetensors and multi-shard model.safetensors.index.json.
 * Rejects duplicate tensor names across shards, out-of-bounds spans, and
 * mismatched element counts or dtypes atomically. */

enum AeStDtype {
    AE_ST_UNKNOWN = 0,
    AE_ST_BF16 = 1,
    AE_ST_F16 = 2,
    AE_ST_F32 = 3,
    AE_ST_I8 = 4
};

struct AeStTensorInfo {
    std::string name;
    int shard_idx;
    AeStDtype dtype;
    std::vector<uint64_t> shape;
    uint64_t data_off;   /* byte offset from start of tensor data region */
    uint64_t byte_len;
};

struct AeStShard {
    std::string path;
    void *base;
    size_t file_size;
    uint64_t data_start; /* 8 + header_len */
};

struct AeStArchive {
    std::vector<AeStShard> shards;
    std::unordered_map<std::string, AeStTensorInfo> tensors;

    void close() {
        for (auto &sh : shards) {
            if (sh.base && sh.base != MAP_FAILED) {
                munmap(sh.base, sh.file_size);
                sh.base = nullptr;
            }
        }
        shards.clear();
        tensors.clear();
    }
    ~AeStArchive() { close(); }
};

static inline void ae_skip_ws(const char *s, size_t n, size_t &p) {
    while (p < n && (s[p] == ' ' || s[p] == '\t' || s[p] == '\r' || s[p] == '\n')) p++;
}

static inline bool ae_parse_jstr(const char *s, size_t n, size_t &p, std::string &out) {
    ae_skip_ws(s, n, p);
    if (p >= n || s[p] != '"') return false;
    p++;
    out.clear();
    while (p < n) {
        char c = s[p++];
        if (c == '"') return true;
        if (c == '\\') {
            if (p >= n) return false;
            char e = s[p++];
            if (e == '"' || e == '\\' || e == '/') out.push_back(e);
            else if (e == 'n') out.push_back('\n');
            else if (e == 't') out.push_back('\t');
            else if (e == 'r') out.push_back('\r');
            else out.push_back(e);
        } else {
            out.push_back(c);
        }
    }
    return false;
}

static inline bool ae_parse_ju64(const char *s, size_t n, size_t &p, uint64_t &out) {
    ae_skip_ws(s, n, p);
    if (p >= n || s[p] < '0' || s[p] > '9') return false;
    uint64_t v = 0;
    while (p < n && s[p] >= '0' && s[p] <= '9') {
        uint64_t d = (uint64_t)(s[p++] - '0');
        if (v > (UINT64_MAX - d) / 10u) return false;
        v = v * 10u + d;
    }
    out = v;
    return true;
}

static inline bool ae_skip_jval(const char *s, size_t n, size_t &p, int depth = 0) {
    if (depth > 64) return false;
    ae_skip_ws(s, n, p);
    if (p >= n) return false;
    if (s[p] == '"') { std::string tmp; return ae_parse_jstr(s, n, p, tmp); }
    if (s[p] == '{') {
        p++;
        ae_skip_ws(s, n, p);
        if (p < n && s[p] == '}') { p++; return true; }
        while (p < n) {
            std::string k;
            if (!ae_parse_jstr(s, n, p, k)) return false;
            ae_skip_ws(s, n, p);
            if (p >= n || s[p] != ':') return false;
            p++;
            if (!ae_skip_jval(s, n, p, depth + 1)) return false;
            ae_skip_ws(s, n, p);
            if (p < n && s[p] == ',') { p++; continue; }
            if (p < n && s[p] == '}') { p++; return true; }
            return false;
        }
        return false;
    }
    if (s[p] == '[') {
        p++;
        ae_skip_ws(s, n, p);
        if (p < n && s[p] == ']') { p++; return true; }
        while (p < n) {
            if (!ae_skip_jval(s, n, p, depth + 1)) return false;
            ae_skip_ws(s, n, p);
            if (p < n && s[p] == ',') { p++; continue; }
            if (p < n && s[p] == ']') { p++; return true; }
            return false;
        }
        return false;
    }
    while (p < n && s[p] != ',' && s[p] != '}' && s[p] != ']' &&
           s[p] != ' ' && s[p] != '\t' && s[p] != '\r' && s[p] != '\n') p++;
    return true;
}

static inline bool ae_st_safe_shard_name(const std::string &fn) {
    if (fn.empty() || fn == "." || fn == "..") return false;
    for (char c : fn) {
        if (c == '/' || c == '\\' || c == '\0') return false;
    }
    if (fn.find("..") != std::string::npos) return false;
    return true;
}

static inline int32_t ae_st_add_shard(AeStArchive &ar, const std::string &path, std::string &err_msg) {
    int fd = open(path.c_str(), O_RDONLY);
    if (fd < 0) { err_msg = "failed to open safetensors shard: " + path; return AE_ERR_CHECKPOINT_IO; }
    struct stat st;
    if (fstat(fd, &st) != 0 || st.st_size < 16) {
        close(fd);
        err_msg = "invalid safetensors file size: " + path;
        return AE_ERR_CHECKPOINT_IO;
    }
    size_t fsz = (size_t)st.st_size;
    void *base = mmap(nullptr, fsz, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    if (base == MAP_FAILED) {
        err_msg = "mmap failed for: " + path;
        return AE_ERR_CHECKPOINT_IO;
    }
    uint64_t hdr_len = 0;
    memcpy(&hdr_len, base, 8);
    if (hdr_len == 0 || hdr_len > (100u << 20) || 8u + hdr_len > fsz) {
        munmap(base, fsz);
        err_msg = "corrupt safetensors header length: " + path;
        return AE_ERR_CHECKPOINT_IO;
    }
    uint64_t data_start = 8u + hdr_len;
    uint64_t data_bytes = (uint64_t)fsz - data_start;

    int sh_idx = (int)ar.shards.size();
    ar.shards.push_back(AeStShard{path, base, fsz, data_start});

    const char *hdr = (const char *)base + 8;
    size_t p = 0, n = (size_t)hdr_len;
    ae_skip_ws(hdr, n, p);
    if (p >= n || hdr[p++] != '{') { err_msg = "expected JSON object in header"; return AE_ERR_CHECKPOINT_IO; }

    ae_skip_ws(hdr, n, p);
    if (p < n && hdr[p] == '}') return AE_OK;

    while (p < n) {
        std::string tname;
        if (!ae_parse_jstr(hdr, n, p, tname)) { err_msg = "bad tensor key"; return AE_ERR_CHECKPOINT_IO; }
        ae_skip_ws(hdr, n, p);
        if (p >= n || hdr[p++] != ':') { err_msg = "expected ':'"; return AE_ERR_CHECKPOINT_IO; }
        if (tname == "__metadata__") {
            if (!ae_skip_jval(hdr, n, p)) { err_msg = "bad __metadata__"; return AE_ERR_CHECKPOINT_IO; }
        } else {
            ae_skip_ws(hdr, n, p);
            if (p >= n || hdr[p++] != '{') { err_msg = "expected tensor obj"; return AE_ERR_CHECKPOINT_IO; }
            AeStTensorInfo ti;
            ti.name = tname;
            ti.shard_idx = sh_idx;
            ti.dtype = AE_ST_UNKNOWN;
            uint64_t off0 = 0, off1 = 0;
            bool got_off = false, got_dt = false, got_sh = false;

            while (p < n) {
                std::string fk;
                if (!ae_parse_jstr(hdr, n, p, fk)) { err_msg = "bad field key"; return AE_ERR_CHECKPOINT_IO; }
                ae_skip_ws(hdr, n, p);
                if (p >= n || hdr[p++] != ':') { err_msg = "expected ':'"; return AE_ERR_CHECKPOINT_IO; }
                if (fk == "dtype") {
                    std::string dts;
                    if (!ae_parse_jstr(hdr, n, p, dts)) return AE_ERR_CHECKPOINT_IO;
                    if (dts == "BF16") ti.dtype = AE_ST_BF16;
                    else if (dts == "F16") ti.dtype = AE_ST_F16;
                    else if (dts == "F32") ti.dtype = AE_ST_F32;
                    else if (dts == "I8") ti.dtype = AE_ST_I8;
                    got_dt = true;
                } else if (fk == "shape") {
                    ae_skip_ws(hdr, n, p);
                    if (p >= n || hdr[p++] != '[') return AE_ERR_CHECKPOINT_IO;
                    ae_skip_ws(hdr, n, p);
                    if (p < n && hdr[p] == ']') { p++; }
                    else {
                        while (p < n) {
                            uint64_t dim = 0;
                            if (!ae_parse_ju64(hdr, n, p, dim)) return AE_ERR_CHECKPOINT_IO;
                            ti.shape.push_back(dim);
                            ae_skip_ws(hdr, n, p);
                            if (p < n && hdr[p] == ',') { p++; continue; }
                            if (p < n && hdr[p] == ']') { p++; break; }
                            return AE_ERR_CHECKPOINT_IO;
                        }
                    }
                    got_sh = true;
                } else if (fk == "data_offsets") {
                    ae_skip_ws(hdr, n, p);
                    if (p >= n || hdr[p++] != '[') return AE_ERR_CHECKPOINT_IO;
                    if (!ae_parse_ju64(hdr, n, p, off0)) return AE_ERR_CHECKPOINT_IO;
                    ae_skip_ws(hdr, n, p);
                    if (p >= n || hdr[p++] != ',') return AE_ERR_CHECKPOINT_IO;
                    if (!ae_parse_ju64(hdr, n, p, off1)) return AE_ERR_CHECKPOINT_IO;
                    ae_skip_ws(hdr, n, p);
                    if (p >= n || hdr[p++] != ']') return AE_ERR_CHECKPOINT_IO;
                    got_off = true;
                } else {
                    if (!ae_skip_jval(hdr, n, p)) return AE_ERR_CHECKPOINT_IO;
                }
                ae_skip_ws(hdr, n, p);
                if (p < n && hdr[p] == ',') { p++; continue; }
                if (p < n && hdr[p] == '}') { p++; break; }
                return AE_ERR_CHECKPOINT_IO;
            }
            if (!got_dt || !got_sh || !got_off || off1 < off0 || off1 > data_bytes) {
                err_msg = "invalid tensor span for " + tname;
                return AE_ERR_CHECKPOINT_IO;
            }
            ti.data_off = off0;
            ti.byte_len = off1 - off0;
            if (ar.tensors.find(tname) != ar.tensors.end()) {
                err_msg = "duplicate tensor across shards: " + tname;
                return AE_ERR_DUP_TENSOR;
            }
            ar.tensors.emplace(tname, std::move(ti));
        }
        ae_skip_ws(hdr, n, p);
        if (p < n && hdr[p] == ',') { p++; continue; }
        if (p < n && hdr[p] == '}') break;
        err_msg = "malformed safetensors header";
        return AE_ERR_CHECKPOINT_IO;
    }
    return AE_OK;
}

static inline int32_t ae_st_open_dir(AeStArchive &ar, const char *dir_path, std::string &err_msg) {
    std::string dir(dir_path);
    std::string idx_path = dir + "/model.safetensors.index.json";
    FILE *f = fopen(idx_path.c_str(), "rb");
    if (f) {
        fseek(f, 0, SEEK_END);
        long sz = ftell(f);
        fseek(f, 0, SEEK_SET);
        if (sz <= 0 || sz > (64 << 20)) { fclose(f); err_msg = "bad index.json"; return AE_ERR_CHECKPOINT_IO; }
        std::string buf((size_t)sz, '\0');
        if (fread(&buf[0], 1, (size_t)sz, f) != (size_t)sz) { fclose(f); return AE_ERR_CHECKPOINT_IO; }
        fclose(f);
        /* Parse top-level JSON object properly so decoy "weight_map" inside metadata is ignored */
        std::vector<std::string> files;
        std::unordered_map<std::string, bool> seen;
        const char *cs = buf.c_str();
        const size_t n = buf.size();
        size_t pos = 0;
        ae_skip_ws(cs, n, pos);
        if (pos >= n || cs[pos++] != '{') {
            err_msg = "index.json must start with JSON object";
            return AE_ERR_CHECKPOINT_IO;
        }
        bool found_wm = false;
        bool top_closed = false;
        ae_skip_ws(cs, n, pos);
        if (pos < n && cs[pos] == '}') {
            pos++;
            top_closed = true;
        } else {
            while (pos < n) {
                std::string tk;
                if (!ae_parse_jstr(cs, n, pos, tk)) {
                    err_msg = "malformed top-level key in index.json";
                    return AE_ERR_CHECKPOINT_IO;
                }
                ae_skip_ws(cs, n, pos);
                if (pos >= n || cs[pos++] != ':') {
                    err_msg = "expected ':' after top-level key in index.json";
                    return AE_ERR_CHECKPOINT_IO;
                }
                if (tk == "weight_map") {
                    if (found_wm) {
                        err_msg = "duplicate weight_map in index.json";
                        return AE_ERR_CHECKPOINT_IO;
                    }
                    found_wm = true;
                    ae_skip_ws(cs, n, pos);
                    if (pos >= n || cs[pos++] != '{') {
                        err_msg = "index.json weight_map must be a JSON object";
                        return AE_ERR_CHECKPOINT_IO;
                    }
                    ae_skip_ws(cs, n, pos);
                    bool wm_closed = false;
                    if (pos < n && cs[pos] == '}') {
                        pos++;
                        wm_closed = true;
                    } else {
                        while (pos < n) {
                            std::string k, v;
                            if (!ae_parse_jstr(cs, n, pos, k)) {
                                err_msg = "malformed weight_map key in index.json";
                                return AE_ERR_CHECKPOINT_IO;
                            }
                            ae_skip_ws(cs, n, pos);
                            if (pos >= n || cs[pos++] != ':') {
                                err_msg = "expected ':' in index.json weight_map";
                                return AE_ERR_CHECKPOINT_IO;
                            }
                            if (!ae_parse_jstr(cs, n, pos, v)) {
                                err_msg = "malformed weight_map value in index.json";
                                return AE_ERR_CHECKPOINT_IO;
                            }
                            if (!ae_st_safe_shard_name(v)) {
                                err_msg = "unsafe shard filename in index.json: " + v;
                                return AE_ERR_CHECKPOINT_IO;
                            }
                            if (!seen[v]) { seen[v] = true; files.push_back(v); }
                            ae_skip_ws(cs, n, pos);
                            if (pos < n && cs[pos] == ',') { pos++; continue; }
                            if (pos < n && cs[pos] == '}') { pos++; wm_closed = true; break; }
                            err_msg = "malformed weight_map separator in index.json";
                            return AE_ERR_CHECKPOINT_IO;
                        }
                    }
                    if (!wm_closed) {
                        err_msg = "unterminated weight_map in index.json";
                        return AE_ERR_CHECKPOINT_IO;
                    }
                } else {
                    if (!ae_skip_jval(cs, n, pos)) {
                        err_msg = "malformed top-level value in index.json";
                        return AE_ERR_CHECKPOINT_IO;
                    }
                }
                ae_skip_ws(cs, n, pos);
                if (pos < n && cs[pos] == ',') { pos++; continue; }
                if (pos < n && cs[pos] == '}') { pos++; top_closed = true; break; }
                err_msg = "malformed top-level separator in index.json";
                return AE_ERR_CHECKPOINT_IO;
            }
        }
        ae_skip_ws(cs, n, pos);
        if (!top_closed || pos != n || !found_wm || files.empty()) {
            err_msg = "index.json had malformed or empty weight_map";
            return AE_ERR_CHECKPOINT_IO;
        }
        for (const auto &fn : files) {
            int32_t rc = ae_st_add_shard(ar, dir + "/" + fn, err_msg);
            if (rc != AE_OK) return rc;
        }
        return AE_OK;
    }
    return ae_st_add_shard(ar, dir + "/model.safetensors", err_msg);
}

/* Upload tensor by name (trying optional prefix) into BF16 device memory, checking exact numel */
static inline int32_t ae_st_upload_bf16(
    const AeStArchive &ar, const std::string &name,
    uint16_t *d_dst, uint64_t expected_numel, std::string &err_msg)
{
    auto it = ar.tensors.find(name);
    if (it == ar.tensors.end()) {
        err_msg = "missing required tensor: " + name;
        return AE_ERR_SCHEMA_MISMATCH;
    }
    const AeStTensorInfo &ti = it->second;
    uint64_t numel = 1;
    for (uint64_t d : ti.shape) {
        if (d != 0u && numel > UINT64_MAX / d) {
            err_msg = "shape product overflow for " + name;
            return AE_ERR_SCHEMA_MISMATCH;
        }
        numel *= d;
    }
    if (numel != expected_numel || expected_numel > UINT64_MAX / 4u) {
        err_msg = "shape mismatch for " + name + ": got " + std::to_string(numel) +
                  " expected " + std::to_string(expected_numel);
        return AE_ERR_SCHEMA_MISMATCH;
    }
    const AeStShard &sh = ar.shards[ti.shard_idx];
    const uint8_t *src = (const uint8_t *)sh.base + sh.data_start + ti.data_off;

    if (ti.dtype == AE_ST_BF16) {
        if (ti.byte_len != expected_numel * 2u) {
            err_msg = "byte_len mismatch for BF16 tensor: " + name;
            return AE_ERR_SCHEMA_MISMATCH;
        }
        if (expected_numel > 0u &&
            cudaMemcpy(d_dst, src, expected_numel * 2u, cudaMemcpyHostToDevice) != cudaSuccess)
            return AE_ERR_CUDA;
        return AE_OK;
    }
    std::vector<uint16_t> tmp(expected_numel);
    if (ti.dtype == AE_ST_F32) {
        if (ti.byte_len != expected_numel * 4u) {
            err_msg = "byte_len mismatch for F32 tensor: " + name;
            return AE_ERR_SCHEMA_MISMATCH;
        }
        for (uint64_t i = 0; i < expected_numel; ++i) {
            float fv = 0.0f;
            memcpy(&fv, src + i * 4u, 4u);
            __nv_bfloat16 b = __float2bfloat16_rn(fv);
            memcpy(&tmp[i], &b, 2u);
        }
    } else if (ti.dtype == AE_ST_F16) {
        if (ti.byte_len != expected_numel * 2u) {
            err_msg = "byte_len mismatch for F16 tensor: " + name;
            return AE_ERR_SCHEMA_MISMATCH;
        }
        for (uint64_t i = 0; i < expected_numel; ++i) {
            __half hv;
            memcpy(&hv, src + i * 2u, 2u);
            __nv_bfloat16 b = __float2bfloat16_rn(__half2float(hv));
            memcpy(&tmp[i], &b, 2u);
        }
    } else {
        err_msg = "unsupported dtype for " + name;
        return AE_ERR_SCHEMA_MISMATCH;
    }
    if (expected_numel > 0u &&
        cudaMemcpy(d_dst, tmp.data(), expected_numel * 2u, cudaMemcpyHostToDevice) != cudaSuccess)
        return AE_ERR_CUDA;
    return AE_OK;
}

#endif /* AE_SAFETENSORS_CUH */
