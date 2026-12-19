#include "alien_serve_cuda.h"
#include "as_tp_helpers.cuh"
#include "as_kernels.cuh"
#include "as_awq_decode.cuh"
#include "as_awq_prefill.cuh"
#include "as_awq_hopper.cuh"
#include "as_decode_attn.cuh"
#include "as_fused_epilogue.cuh"
#include "as_tp_engine.cuh"
#include <cstddef>
#include <map>
#include <thread>

#include <cublasLt.h>
#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <cuda_fp16.h>

#ifdef AS_MOCK_CUDA_RUNTIME_H
static inline __half __float2half_rn(float a) { return __float2half(a); }
#endif

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <climits>
#include <cerrno>
#include <cmath>
#include <ctime>
#include <string>
#include <vector>
#include <unordered_map>
#include <map>
#include <algorithm>
#include <fstream>
#include <sstream>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <dirent.h>

/* ============================================================================
 * Error checking & wall-clock timer
 * ============================================================================ */
#define CUDA_CHECK(call) do { \
    cudaError_t _e = (call); \
    if (_e != cudaSuccess) { \
        fprintf(stderr, "[AlienServe CUDA ERROR] %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); \
        return nullptr; \
    } \
} while (0)

#define CUDA_CHECK_INT(call) do { \
    cudaError_t _e = (call); \
    if (_e != cudaSuccess) { \
        fprintf(stderr, "[AlienServe CUDA ERROR] %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); \
        return -1; \
    } \
} while (0)

static double now_ms() {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1e3 + (double)ts.tv_nsec * 1e-6;
}

/* ============================================================================
 * Minimal Self-Contained JSON Parser (handles config.json & safetensors hdr)
 * ============================================================================ */
namespace mini_json {
struct Value {
    enum Type { J_NULL, J_BOOL, J_NUM, J_STR, J_ARR, J_OBJ } type = J_NULL;
    bool b = false;
    bool is_int = false;
    int64_t i64 = 0;
    double num = 0.0;
    bool is_strict_int = false;
    int64_t raw_i64 = 0;
    std::string str;
    std::vector<Value> arr;
    std::map<std::string, Value> obj;

    bool has(const char* k) const { return type == J_OBJ && obj.find(k) != obj.end(); }
    const Value& operator[](const char* k) const {
        static Value empty;
        if (type != J_OBJ) return empty;
        auto it = obj.find(k);
        return (it != obj.end()) ? it->second : empty;
    }
    int64_t as_i64(int64_t def = 0) const {
        if (type != J_NUM) return def;
        if (is_int) return i64;
        if (!std::isfinite(num) || num < -9007199254740992.0 || num > 9007199254740992.0 || std::trunc(num) != num) {
            return def;
        }
        return (int64_t)num;
    }
    double as_f64(double def = 0.0) const { return (type == J_NUM && std::isfinite(num)) ? num : def; }
    std::string as_str(const std::string& def = "") const { return (type == J_STR) ? str : def; }
};

struct Parser {
    static constexpr int kMaxDepth = 128;
    const char* s;
    size_t len, pos;
    Parser(const char* p, size_t n) : s(p), len(n), pos(0) {}
    void skip_ws() {
        while (pos < len && (s[pos] == ' ' || s[pos] == '\t' || s[pos] == '\r' || s[pos] == '\n')) pos++;
    }
    static int hex_val(char c) {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return 10 + (c - 'a');
        if (c >= 'A' && c <= 'F') return 10 + (c - 'A');
        return -1;
    }
    static void append_utf8(std::string& out, uint32_t cp) {
        if (cp < 0x80u) {
            out.push_back((char)cp);
        } else if (cp < 0x800u) {
            out.push_back((char)(0xC0u | (cp >> 6)));
            out.push_back((char)(0x80u | (cp & 0x3Fu)));
        } else if (cp < 0x10000u) {
            out.push_back((char)(0xE0u | (cp >> 12)));
            out.push_back((char)(0x80u | ((cp >> 6) & 0x3Fu)));
            out.push_back((char)(0x80u | (cp & 0x3Fu)));
        } else {
            out.push_back((char)(0xF0u | (cp >> 18)));
            out.push_back((char)(0x80u | ((cp >> 12) & 0x3Fu)));
            out.push_back((char)(0x80u | ((cp >> 6) & 0x3Fu)));
            out.push_back((char)(0x80u | (cp & 0x3Fu)));
        }
    }
    bool parse_str(std::string& out) {
        if (pos >= len || s[pos] != '"') return false;
        pos++;
        out.clear();
        while (pos < len && s[pos] != '"') {
            if (s[pos] == '\\') {
                if (pos + 1 >= len) return false;
                pos++;
                char c = s[pos++];
                if (c == 'n') out.push_back('\n');
                else if (c == 'r') out.push_back('\r');
                else if (c == 't') out.push_back('\t');
                else if (c == 'b') out.push_back('\b');
                else if (c == 'f') out.push_back('\f');
                else if (c == '"' || c == '\\' || c == '/') out.push_back(c);
                else if (c == 'u') {
                    if (pos + 4 > len) return false;
                    uint32_t cp = 0;
                    for (int k = 0; k < 4; ++k) {
                        int hv = hex_val(s[pos++]);
                        if (hv < 0) return false;
                        cp = (cp << 4) | (uint32_t)hv;
                    }
                    if (cp >= 0xD800u && cp <= 0xDBFFu && pos + 6 <= len && s[pos] == '\\' && s[pos + 1] == 'u') {
                        uint32_t lo = 0;
                        bool ok = true;
                        for (int k = 0; k < 4; ++k) {
                            int hv = hex_val(s[pos + 2 + k]);
                            if (hv < 0) { ok = false; break; }
                            lo = (lo << 4) | (uint32_t)hv;
                        }
                        if (ok && lo >= 0xDC00u && lo <= 0xDFFFu) {
                            pos += 6;
                            cp = 0x10000u + (((cp - 0xD800u) << 10) | (lo - 0xDC00u));
                        } else {
                            cp = 0xFFFDu;
                        }
                    } else if (cp >= 0xD800u && cp <= 0xDFFFu) {
                        cp = 0xFFFDu;
                    }
                    append_utf8(out, cp);
                } else {
                    return false;
                }
            } else {
                out.push_back(s[pos++]);
            }
        }
        if (pos >= len || s[pos] != '"') return false;
        pos++;
        return true;
    }
    bool parse_val(Value& out, int depth = 0) {
        if (depth > kMaxDepth) return false;
        skip_ws();
        if (pos >= len) return false;
        char c = s[pos];
        if (c == '"') {
            out.type = Value::J_STR;
            return parse_str(out.str);
        } else if (c == '{') {
            out.type = Value::J_OBJ;
            pos++;
            skip_ws();
            if (pos < len && s[pos] == '}') { pos++; return true; }
            while (pos < len) {
                skip_ws();
                std::string k;
                if (!parse_str(k)) return false;
                skip_ws();
                if (pos >= len || s[pos] != ':') return false;
                pos++;
                Value v;
                if (!parse_val(v, depth + 1)) return false;
                out.obj[std::move(k)] = std::move(v);
                skip_ws();
                if (pos < len && s[pos] == ',') { pos++; continue; }
                if (pos < len && s[pos] == '}') { pos++; return true; }
                return false;
            }
            return false;
        } else if (c == '[') {
            out.type = Value::J_ARR;
            pos++;
            skip_ws();
            if (pos < len && s[pos] == ']') { pos++; return true; }
            while (pos < len) {
                Value v;
                if (!parse_val(v, depth + 1)) return false;
                out.arr.push_back(std::move(v));
                skip_ws();
                if (pos < len && s[pos] == ',') { pos++; continue; }
                if (pos < len && s[pos] == ']') { pos++; return true; }
                return false;
            }
            return false;
        } else if (c == 't' && pos + 4 <= len && memcmp(s + pos, "true", 4) == 0) {
            out.type = Value::J_BOOL; out.b = true; pos += 4; return true;
        } else if (c == 'f' && pos + 5 <= len && memcmp(s + pos, "false", 5) == 0) {
            out.type = Value::J_BOOL; out.b = false; pos += 5; return true;
        } else if (c == 'n' && pos + 4 <= len && memcmp(s + pos, "null", 4) == 0) {
            out.type = Value::J_NULL; pos += 4; return true;
        } else if (c == '-' || (c >= '0' && c <= '9')) {
            size_t start = pos;
            bool is_float = false;
            while (pos < len) {
                char nc = s[pos];
                if ((nc >= '0' && nc <= '9') || nc == '-' || nc == '+' || nc == '.' || nc == 'e' || nc == 'E') {
                    if (nc == '.' || nc == 'e' || nc == 'E') is_float = true;
                    pos++;
                } else {
                    break;
                }
            }
            size_t nlen = pos - start;
            if (nlen == 0 || nlen >= 64) return false;
            char nbuf[64];
            memcpy(nbuf, s + start, nlen);
            nbuf[nlen] = '\0';
            char* endp = nullptr;
            out.type = Value::J_NUM;
            out.is_int = false;
            out.is_strict_int = false;
            out.raw_i64 = 0;
            if (!is_float) {
                errno = 0;
                long long iv = strtoll(nbuf, &endp, 10);
                if (endp == nbuf + nlen && errno != ERANGE) {
                    out.is_int = true;
                    out.i64 = (int64_t)iv;
                    out.num = (double)iv;
                    int64_t strict_iv = 0;
                    if (as_json_read_exact_i64(nbuf, nlen, &strict_iv)) {
                        out.is_strict_int = true;
                        out.raw_i64 = strict_iv;
                    }
                    return true;
                }
            }
            errno = 0;
            out.num = strtod(nbuf, &endp);
            if (!endp || endp != nbuf + nlen || !std::isfinite(out.num)) return false;
            return true;
        }
        return false;
    }
};

static bool parse(const char* buf, size_t len, Value& out) {
    Parser p(buf, len);
    if (!p.parse_val(out, 0)) return false;
    p.skip_ws();
    return p.pos == p.len;
}
} /* namespace mini_json */

/* ============================================================================
 * Safetensors Zero-Copy MMAP Loader
 * ============================================================================ */
struct TensorView {
    const uint8_t* ptr = nullptr;
    size_t nbytes = 0;
    std::string dtype; /* "BF16", "F16", "I32" */
    std::vector<int64_t> shape;
};

struct MappedShard {
    int fd = -1;
    void* base = MAP_FAILED;
    size_t size = 0;
    ~MappedShard() {
        if (base != MAP_FAILED) munmap(base, size);
        if (fd >= 0) close(fd);
    }
};

struct SafetensorsRepo {
    std::vector<MappedShard*> shards;
    std::unordered_map<std::string, TensorView> tensors;

    ~SafetensorsRepo() {
        for (auto* s : shards) delete s;
    }

    bool open_dir(const std::string& dir) {
        std::vector<std::string> files;
        DIR* d = opendir(dir.c_str());
        if (!d) return false;
        struct dirent* ent;
        while ((ent = readdir(d)) != nullptr) {
            std::string fn = ent->d_name;
            if (fn.size() > 12 && fn.compare(fn.size() - 12, 12, ".safetensors") == 0) {
                files.push_back(dir + "/" + fn);
            }
        }
        closedir(d);
        std::sort(files.begin(), files.end());
        if (files.empty()) return false;

        for (const auto& path : files) {
            int fd = open(path.c_str(), O_RDONLY);
            if (fd < 0) return false;
            struct stat st;
            if (fstat(fd, &st) != 0 || st.st_size < 8) { close(fd); return false; }
            void* base = mmap(nullptr, (size_t)st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
            if (base == MAP_FAILED) { close(fd); return false; }
            madvise(base, (size_t)st.st_size, MADV_SEQUENTIAL);

            auto* ms = new MappedShard();
            ms->fd = fd; ms->base = base; ms->size = (size_t)st.st_size;
            shards.push_back(ms);

            uint64_t hlen = 0;
            memcpy(&hlen, base, 8);
            if (hlen == 0 || hlen > (256ULL << 20) || hlen > (uint64_t)st.st_size - 8) return false;
            mini_json::Value hdr;
            if (!mini_json::parse((const char*)base + 8, (size_t)hlen, hdr) || hdr.type != mini_json::Value::J_OBJ) {
                return false;
            }
            const uint8_t* data_base = (const uint8_t*)base + 8 + hlen;
            uint64_t data_size = (uint64_t)st.st_size - 8 - hlen;
            for (const auto& kv : hdr.obj) {
                if (kv.first == "__metadata__") continue;
                const auto& tmeta = kv.second;
                if (tmeta.type != mini_json::Value::J_OBJ) return false;
                if (tmeta["dtype"].type != mini_json::Value::J_STR ||
                    tmeta["shape"].type != mini_json::Value::J_ARR ||
                    tmeta["data_offsets"].type != mini_json::Value::J_ARR) {
                    return false;
                }
                TensorView tv;
                tv.dtype = tmeta["dtype"].as_str();
                const auto& sh = tmeta["shape"].arr;
                for (const auto& dim : sh) {
                    int64_t dv = dim.as_i64(-1);
                    if (dv < 0) return false;
                    tv.shape.push_back(dv);
                }
                const auto& offs = tmeta["data_offsets"].arr;
                if (offs.size() != 2) return false;
                int64_t s_i64 = offs[0].as_i64(-1);
                int64_t e_i64 = offs[1].as_i64(-1);
                if (s_i64 < 0 || e_i64 < s_i64 || (uint64_t)e_i64 > data_size) return false;
                tv.ptr = data_base + (size_t)s_i64;
                tv.nbytes = (size_t)(e_i64 - s_i64);
                tensors[kv.first] = std::move(tv);
            }
        }
        return true;
    }

    const TensorView* find(const std::string& name) const {
        auto it = tensors.find(name);
        return (it != tensors.end()) ? &it->second : nullptr;
    }
};

/* Single-GPU decoded graph buckets (origin/main 18-bucket ladder) */
static const int32_t kGraphBuckets[] = {1, 2, 4, 8, 12, 16, 20, 24, 28, 32, 36, 40, 48, 64, 96, 128, 192, 256};
static const int32_t kNumGraphBuckets = (int32_t)(sizeof(kGraphBuckets) / sizeof(kGraphBuckets[0]));

/* ============================================================================
 * Helpers: Upload BF16 / F16->BF16 and Exact-FP16-Scale AWQ Repack
 * ============================================================================ */
static bool upload_as_bf16(const TensorView* tv, __nv_bfloat16* d_dst, size_t expected_elems, cudaStream_t stream) {
    if (!tv) return false;
    size_t elems = 1;
    for (int64_t d : tv->shape) {
        if (d < 0 || (d > 0 && elems > SIZE_MAX / (size_t)d)) return false;
        elems *= (size_t)d;
    }
    if (elems != expected_elems || tv->nbytes != elems * 2) {
        fprintf(stderr, "[AlienServe] Shape/byte mismatch: elems=%zu expected=%zu nbytes=%zu\n", elems, expected_elems, tv->nbytes);
        return false;
    }
    if (tv->dtype == "BF16") {
        return cudaMemcpyAsync(d_dst, tv->ptr, elems * 2, cudaMemcpyHostToDevice, stream) == cudaSuccess;
    } else if (tv->dtype == "F16") {
        __half* d_tmp = nullptr;
        if (cudaMalloc(&d_tmp, elems * 2) != cudaSuccess) return false;
        if (cudaMemcpyAsync(d_tmp, tv->ptr, elems * 2, cudaMemcpyHostToDevice, stream) != cudaSuccess) {
            cudaFree(d_tmp); return false;
        }
        int threads = 256;
        int blocks = (int)((elems + threads - 1) / threads);
        k_f16_to_bf16<<<blocks, threads, 0, stream>>>(d_dst, d_tmp, elems);
        cudaStreamSynchronize(stream);
        cudaFree(d_tmp);
        return cudaGetLastError() == cudaSuccess;
    }
    fprintf(stderr, "[AlienServe] Unsupported tensor dtype: %s\n", tv->dtype.c_str());
    return false;
}

static bool load_and_repack_awq_part(
    const SafetensorsRepo& repo,
    const std::string& prefix,
    uint32_t* d_qw_dst,
    float*    d_sc_dst,
    uint8_t*  d_zp_dst,
    int32_t N, int32_t K,
    cudaStream_t stream
) {
    const TensorView* t_qw = repo.find(prefix + ".qweight");
    const TensorView* t_qz = repo.find(prefix + ".qzeros");
    const TensorView* t_sc = repo.find(prefix + ".scales");
    if (!t_qw || !t_qz || !t_sc) {
        fprintf(stderr, "[AlienServe] Missing AWQ tensors for %s\n", prefix.c_str());
        return false;
    }
    size_t exp_qw = (size_t)K * (N / 8) * 4;
    size_t exp_qz = (size_t)(K / 128) * (N / 8) * 4;
    size_t sc_elems = (size_t)(K / 128) * N;
    size_t exp_sc = sc_elems * ((t_sc->dtype == "F32") ? 4 : 2);
    if (t_qw->dtype != "I32" || t_qz->dtype != "I32" ||
        (t_sc->dtype != "F16" && t_sc->dtype != "BF16" && t_sc->dtype != "F32") ||
        t_qw->shape.size() != 2 || t_qw->shape[0] != K || t_qw->shape[1] != N / 8 || t_qw->nbytes != exp_qw ||
        t_qz->shape.size() != 2 || t_qz->shape[0] != K / 128 || t_qz->shape[1] != N / 8 || t_qz->nbytes != exp_qz ||
        t_sc->shape.size() != 2 || t_sc->shape[0] != K / 128 || t_sc->shape[1] != N || t_sc->nbytes != exp_sc) {
        fprintf(stderr, "[AlienServe] AWQ shape/dtype contract violation for %s (sc_dtype=%s)\n", prefix.c_str(), t_sc->dtype.c_str());
        return false;
    }

    /* Losslessly widen F16/BF16 scales to FP32 and verify finite FP16 representability for production Marlin/lop3 path */
    std::vector<float> h_sc(sc_elems);
    if (t_sc->dtype == "F16") {
        const __half* p16 = reinterpret_cast<const __half*>(t_sc->ptr);
        for (size_t i = 0; i < sc_elems; ++i) h_sc[i] = __half2float(p16[i]);
    } else if (t_sc->dtype == "BF16") {
        const uint16_t* pb = reinterpret_cast<const uint16_t*>(t_sc->ptr);
        for (size_t i = 0; i < sc_elems; ++i) {
            uint32_t u = (uint32_t)pb[i] << 16;
            memcpy(&h_sc[i], &u, 4);
        }
    } else {
        memcpy(h_sc.data(), t_sc->ptr, sc_elems * 4);
    }
    for (size_t i = 0; i < sc_elems; ++i) {
        /* 4096.0 * 15 = 61,440 < 65,504 guarantees every dequantized (q-z)*scale stays finite in FP16! */
        if (!std::isfinite(h_sc[i]) || fabsf(h_sc[i]) > 4096.0f) {
            fprintf(stderr, "[AlienServe] AWQ scale out of finite FP16 dequant range (|s|<=4096) for %s (val=%g)\n", prefix.c_str(), h_sc[i]);
            return false;
        }
    }

    int32_t* d_qw_raw = nullptr;
    int32_t* d_qz_raw = nullptr;
    float*   d_sc_raw = nullptr;
    if (cudaMalloc(&d_qw_raw, exp_qw) != cudaSuccess ||
        cudaMalloc(&d_qz_raw, exp_qz) != cudaSuccess ||
        cudaMalloc(&d_sc_raw, sc_elems * 4) != cudaSuccess) {
        cudaFree(d_qw_raw); cudaFree(d_qz_raw); cudaFree(d_sc_raw);
        return false;
    }
    if (cudaMemcpyAsync(d_qw_raw, t_qw->ptr, exp_qw, cudaMemcpyHostToDevice, stream) != cudaSuccess ||
        cudaMemcpyAsync(d_qz_raw, t_qz->ptr, exp_qz, cudaMemcpyHostToDevice, stream) != cudaSuccess ||
        cudaMemcpyAsync(d_sc_raw, h_sc.data(), sc_elems * 4, cudaMemcpyHostToDevice, stream) != cudaSuccess) {
        cudaFree(d_qw_raw); cudaFree(d_qz_raw); cudaFree(d_sc_raw);
        return false;
    }

    dim3 blk(256);
    dim3 grd(N, ((K / 8) + 255) / 256);
    k_awq_repack<<<grd, blk, 0, stream>>>(d_qw_dst, d_sc_dst, d_zp_dst, d_qw_raw, d_qz_raw, d_sc_raw, N, K);
    cudaStreamSynchronize(stream);
    cudaFree(d_qw_raw); cudaFree(d_qz_raw); cudaFree(d_sc_raw);
    return cudaGetLastError() == cudaSuccess;
}

static bool build_awq_col_view(AwqMatrix& m, cudaStream_t stream) {
    dim3 g(m.N, ((m.K / 32) + 255) / 256);
    k_awq_build_marlin<<<g, 256, 0, stream>>>(m.qw_marlin, m.sz_col, m.sz_row, m.qw, m.scales, m.zeros, m.N, m.K);
    return cudaGetLastError() == cudaSuccess;
}

static bool alloc_awq_matrix(AwqMatrix& m, int32_t N, int32_t K, int64_t& byte_acc) {
    m.N = N; m.K = K;
    size_t b_qw = (size_t)N * (K / 8) * sizeof(uint32_t);
    size_t b_sc = (size_t)N * (K / 128) * sizeof(float);
    size_t b_zp = (size_t)N * (K / 128) * sizeof(uint8_t);
    size_t b_sz = (size_t)(K / 128) * N * sizeof(uint32_t);
    if (cudaMalloc(&m.qw, b_qw) != cudaSuccess ||
        cudaMalloc(&m.qw_marlin, b_qw) != cudaSuccess ||
        cudaMalloc(&m.scales, b_sc) != cudaSuccess ||
        cudaMalloc(&m.zeros, b_zp) != cudaSuccess ||
        cudaMalloc(&m.sz_col, b_sz) != cudaSuccess ||
        cudaMalloc(&m.sz_row, b_sz) != cudaSuccess) {
        return false;
    }
    byte_acc += (int64_t)(2 * b_qw + b_sc + b_zp + 2 * b_sz);
    return true;
}

/* ============================================================================
 * cuBLASLt BF16 GEMM wrapper: C[M, N] = A[M, K] * W[N, K]^T (all row-major)
 * In column-major cuBLASLt terms: C_col[N, M] = W_col[K, N]^T * A_col[K, M]
 * ============================================================================ */
static void run_cublaslt_bf16(
    AsEngine* eng,
    __nv_bfloat16* C,          /* [M, N] row-major */
    const __nv_bfloat16* A,    /* [M, K] row-major */
    const __nv_bfloat16* W,    /* [N, K] row-major */
    int32_t M, int32_t N, int32_t K
) {
    if (M <= 0) return;
    /* Bucket-round M_eff to pre-tuned shapes => ZERO runtime autotune stalls + peak Tensor Core TFLOPS! */
    int32_t M_eff = M;
    if (M > 32 && M <= AS_MAX_TOKENS) {
        /* Fine buckets through 1536 eliminate large mixed-prefill padding cliffs (e.g. 1309 -> 1344 vs 1536)! */
        static const int32_t kBuckets[] = {
            36, 40, 48, 64, 96, 128, 160, 192, 256, 288, 320, 352, 384, 416, 448, 480,
            512, 544, 576, 608, 640, 672, 704, 736, 768, 800, 832, 896, 960,
            1024, 1088, 1152, 1216, 1280, 1344, 1408, 1472, 1536, 1792, 2048, 2112, 2304, 2560, 3072, 3584, 4096
        };
        for (int b : kBuckets) { if (M <= b) { M_eff = b; break; } }
    }
    LtPlanKey key{M_eff, N, K};
    auto it = eng->lt_cache.find(key);
    LtPlan* plan = nullptr;
    if (it == eng->lt_cache.end()) {
        LtPlan p{};
        cublasOperation_t trans_t = CUBLAS_OP_T;
        cublasOperation_t trans_n = CUBLAS_OP_N;
        cublasLtMatmulDescCreate(&p.op_desc, CUBLAS_COMPUTE_32F, CUDA_R_32F);
        cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSA, &trans_t, sizeof(trans_t));
        cublasLtMatmulDescSetAttribute(p.op_desc, CUBLASLT_MATMUL_DESC_TRANSB, &trans_n, sizeof(trans_n));
        cublasLtMatrixLayoutCreate(&p.a_desc, CUDA_R_16BF, K, N, K);
        cublasLtMatrixLayoutCreate(&p.b_desc, CUDA_R_16BF, K, M_eff, K);
        cublasLtMatrixLayoutCreate(&p.c_desc, CUDA_R_16BF, N, M_eff, N);

        cublasLtMatmulPreference_t pref;
        cublasLtMatmulPreferenceCreate(&pref);
        cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_MAX_WORKSPACE_BYTES,
                                             &eng->lt_workspace_bytes, sizeof(eng->lt_workspace_bytes));
#ifndef AS_MOCK_CUDA_RUNTIME_H
        uint32_t red_mask = CUBLASLT_REDUCTION_SCHEME_NONE |
                            CUBLASLT_REDUCTION_SCHEME_COMPUTE_TYPE |
                            CUBLASLT_REDUCTION_SCHEME_OUTPUT_TYPE;
        cublasLtMatmulPreferenceSetAttribute(pref, CUBLASLT_MATMUL_PREF_REDUCTION_SCHEME_MASK,
                                             &red_mask, sizeof(red_mask));
#endif
        cublasLtMatmulHeuristicResult_t heur[32]{};
        int returned = 0;
        cublasStatus_t heur_rc = cublasLtMatmulAlgoGetHeuristic(
            eng->lt_handle, p.op_desc, p.a_desc, p.b_desc, p.c_desc, p.c_desc,
            pref, 32, heur, &returned);
        cublasLtMatmulPreferenceDestroy(pref);
        if (heur_rc != CUBLAS_STATUS_SUCCESS || returned <= 0) {
            cublasLtMatmulDescDestroy(p.op_desc);
            cublasLtMatrixLayoutDestroy(p.a_desc);
            cublasLtMatrixLayoutDestroy(p.b_desc);
            cublasLtMatrixLayoutDestroy(p.c_desc);
            eng->last_err = -201;
            return;
        }
        int best_idx = -1;
        int32_t min_sk = 1000000;
        int32_t cand_sk[32];
        bool    cand_valid[32];
        bool    cand_ok[32];
        bool    cand_is_fp32[32];
        bool any_fp32 = false;
        for (int i = 0; i < returned; ++i) {
            int32_t sk_val = 0; uint32_t rscheme = 0; size_t sz_out = 0, sz_r = 0;
            bool got_r = (cublasLtMatmulAlgoConfigGetAttribute(&heur[i].algo, CUBLASLT_ALGO_CONFIG_REDUCTION_SCHEME,
                                                               &rscheme, sizeof(rscheme), &sz_r) == CUBLAS_STATUS_SUCCESS &&
                          sz_r == sizeof(rscheme));
            /* Fail closed on reduction-scheme query failure and NEVER allow CUBLASLT_REDUCTION_SCHEME_INPLACE! */
            bool no_atomic = (got_r && rscheme != CUBLASLT_REDUCTION_SCHEME_INPLACE);
            bool is_fp32 = (got_r && (rscheme == CUBLASLT_REDUCTION_SCHEME_NONE || rscheme == CUBLASLT_REDUCTION_SCHEME_COMPUTE_TYPE));
            cand_valid[i] = (heur[i].state == CUBLAS_STATUS_SUCCESS &&
                             no_atomic &&
                             cublasLtMatmulAlgoConfigGetAttribute(&heur[i].algo, CUBLASLT_ALGO_CONFIG_SPLITK_NUM,
                                                                  &sk_val, sizeof(sk_val), &sz_out) == CUBLAS_STATUS_SUCCESS &&
                             sz_out == sizeof(sk_val));
            cand_ok[i] = cand_valid[i];
            cand_is_fp32[i] = is_fp32;
            cand_sk[i] = sk_val;
            if (cand_valid[i] && is_fp32) any_fp32 = true;
        }
        for (int i = 0; i < returned; ++i) {
            if (!cand_ok[i]) continue;
            if (any_fp32 && !cand_is_fp32[i]) {
                cand_ok[i] = false;
                continue;
            }
            if (cand_sk[i] < min_sk) min_sk = cand_sk[i];
        }
        /* For M < 64, enforce sk <= 2 whenever available; for prefill M >= 64, allow deterministic
         * FP32 non-atomic workspace split-K up to sk <= 8 (zero float atomics!) for peak Tensor Core TFLOPS. */
        int32_t sk_lim = (M_eff >= 64) ? 8 : 2;
        int32_t sk_cap = (min_sk <= sk_lim) ? sk_lim : min_sk;
        for (int i = 0; i < returned; ++i) {
            if (cand_ok[i] && cand_sk[i] <= sk_cap) { best_idx = i; break; }
        }
        if (best_idx < 0) {
            cublasLtMatmulDescDestroy(p.op_desc);
            cublasLtMatrixLayoutDestroy(p.a_desc);
            cublasLtMatrixLayoutDestroy(p.b_desc);
            cublasLtMatrixLayoutDestroy(p.c_desc);
            eng->last_err = -200;
            return;
        }
        cudaStreamCaptureStatus cap_st = cudaStreamCaptureStatusNone;
        cudaStreamIsCapturing(eng->stream, &cap_st);
        if (returned >= 1 && cap_st == cudaStreamCaptureStatusNone && (M_eff >= 6 || !any_fp32) && eng->startup_tuning) {
            /* Strictly startup-only empirical autotuning over verified sk <= sk_cap candidates
             * plus explicit deterministic FP32 non-atomic workspace split-K on top valid algos
             * (and unconditional FP32 COMPUTE_TYPE upgrade probes for any OUTPUT_TYPE parent, even M_eff < 6)! */
            float alpha_t = 1.0f, beta_t = 0.0f;
            float best_ms = 1e9f;
            bool have_best = false;
            bool best_is_fp32 = false;
            cublasLtMatmulAlgo_t best_algo = heur[best_idx].algo;
            cudaEvent_t e0 = nullptr, e1 = nullptr;
            if (cudaEventCreate(&e0) == cudaSuccess && cudaEventCreate(&e1) == cudaSuccess) {
                auto bench_algo = [&](const cublasLtMatmulAlgo_t& algo) -> float {
                    for (int w = 0; w < 2; ++w) {
                        if (cublasLtMatmul(eng->lt_handle, p.op_desc, &alpha_t, W, p.a_desc, A, p.b_desc,
                                           &beta_t, C, p.c_desc, C, p.c_desc, &algo,
                                           eng->lt_workspace, eng->lt_workspace_bytes, eng->stream) != CUBLAS_STATUS_SUCCESS)
                            return 1e9f;
                    }
                    if (cudaEventRecord(e0, eng->stream) != cudaSuccess) return 1e9f;
                    for (int it = 0; it < 4; ++it) {
                        if (cublasLtMatmul(eng->lt_handle, p.op_desc, &alpha_t, W, p.a_desc, A, p.b_desc,
                                           &beta_t, C, p.c_desc, C, p.c_desc, &algo,
                                           eng->lt_workspace, eng->lt_workspace_bytes, eng->stream) != CUBLAS_STATUS_SUCCESS)
                            return 1e9f;
                    }
                    if (cudaEventRecord(e1, eng->stream) != cudaSuccess ||
                        cudaEventSynchronize(e1) != cudaSuccess)
                        return 1e9f;
                    float ms = 1e9f;
                    if (cudaEventElapsedTime(&ms, e0, e1) != cudaSuccess) return 1e9f;
                    return ms;
                };
                auto consider_cand = [&](const cublasLtMatmulAlgo_t& algo, bool is_fp32_cand, float ms) {
                    if (ms >= 1e8f) return;
                    /* Strictly prefer FP32 reduction tier over BF16 OUTPUT_TYPE; apply 0.95 margin within same tier */
                    if (!have_best || (is_fp32_cand && !best_is_fp32) ||
                        (is_fp32_cand == best_is_fp32 && ms < best_ms * 0.95f)) {
                        best_ms = ms; best_algo = algo; have_best = true; best_is_fp32 = is_fp32_cand;
                    }
                };
#ifndef AS_MOCK_CUDA_RUNTIME_H
                int probed_valid = 0;
#endif
                for (int i = 0; i < returned; ++i) {
                    if (!cand_valid[i]) continue;
                    if (M_eff >= 6 && cand_ok[i] && cand_sk[i] <= sk_cap) {
                        consider_cand(heur[i].algo, cand_is_fp32[i], bench_algo(heur[i].algo));
                    }
#ifndef AS_MOCK_CUDA_RUNTIME_H
                    /* Probe explicit FP32 COMPUTE_TYPE split-K on top 6 valid parents for large prefill,
                     * AND always probe COMPUTE_TYPE on any non-FP32 (OUTPUT_TYPE) valid parent (respecting sk_cap)
                     * so BF16 reduction is never accepted when an FP32 COMPUTE_TYPE variant exists! */
                    bool probe_large = (probed_valid < 6 && M_eff >= 256 && K >= 4096);
                    bool probe_upgrade = (!cand_is_fp32[i]);
                    if (probe_large || probe_upgrade) {
                        int sk_list[4] = {2, 3, 4, (cand_sk[i] > 1 && cand_sk[i] <= sk_cap) ? cand_sk[i] : 0};
                        for (int si = 0; si < 4; ++si) {
                            int sk_try = sk_list[si];
                            if (sk_try <= 1 || sk_try > sk_cap) continue;
                            bool dup = false;
                            for (int sj = 0; sj < si; ++sj) if (sk_list[sj] == sk_try) dup = true;
                            if (dup) continue;
                            cublasLtMatmulAlgo_t a2 = heur[i].algo;
                            uint32_t rs_fp32 = CUBLASLT_REDUCTION_SCHEME_COMPUTE_TYPE;
                            if (cublasLtMatmulAlgoConfigSetAttribute(&a2, CUBLASLT_ALGO_CONFIG_SPLITK_NUM, &sk_try, sizeof(sk_try)) == CUBLAS_STATUS_SUCCESS &&
                                cublasLtMatmulAlgoConfigSetAttribute(&a2, CUBLASLT_ALGO_CONFIG_REDUCTION_SCHEME, &rs_fp32, sizeof(rs_fp32)) == CUBLAS_STATUS_SUCCESS) {
                                cublasLtMatmulHeuristicResult_t chk{};
                                if (cublasLtMatmulAlgoCheck(eng->lt_handle, p.op_desc, p.a_desc, p.b_desc, p.c_desc, p.c_desc, &a2, &chk) == CUBLAS_STATUS_SUCCESS &&
                                    chk.workspaceSize <= eng->lt_workspace_bytes) {
                                    consider_cand(a2, true, bench_algo(a2));
                                }
                            }
                        }
                    }
                    ++probed_valid;
#endif
                }
            }
            if (e0) cudaEventDestroy(e0);
            if (e1) cudaEventDestroy(e1);
            p.algo = best_algo;
        } else {
            p.algo = heur[best_idx].algo;
        }
        p.has_algo = true;
        auto res = eng->lt_cache.emplace(key, p);
        plan = &res.first->second;
    } else {
        plan = &it->second;
    }

    float alpha = 1.0f, beta = 0.0f;
    cublasStatus_t st = cublasLtMatmul(eng->lt_handle, plan->op_desc, &alpha, W, plan->a_desc, A, plan->b_desc,
                   &beta, C, plan->c_desc, C, plan->c_desc,
                   plan->has_algo ? &plan->algo : nullptr,
                   eng->lt_workspace, eng->lt_workspace_bytes, eng->stream);
    if (st != CUBLAS_STATUS_SUCCESS) eng->last_err = -100 - (int32_t)st;
}

/* Single source-of-truth predicate: whether AWQ run_linear consumes FP16 (d_x_f16) via Marlin/WGMMA
 * vs BF16 via dequant+cuBLASLt. Shared by every producer (RMSNorm/SwiGLU/Attention) and run_linear! */
static inline bool awq_uses_marlin(int32_t cuda_arch, int32_t M_bucket, int32_t N, int32_t K) {
    if (M_bucket <= 1) return true;
    int32_t max_m = (cuda_arch >= 900) ? 256 : ((K >= 8192 && N <= 6144) ? 384 : 512);
    return M_bucket <= max_m;
}

/* Unified Linear Dispatch (BF16 or AWQ W4A16) for fixed M_bucket (graph-safe!) */
static void run_linear(
    AsEngine* eng,
    __nv_bfloat16* Y,
    const __nv_bfloat16* X,
    const __nv_bfloat16* W_bf16,
    const AwqMatrix* W_awq,
    const AsStepDesc* d_desc,
    int32_t M_bucket,
    int32_t M_override,
    int32_t N, int32_t K,
    bool x_f16_ready = false,
    int32_t* out_deferred_sk = nullptr
) {
    if (out_deferred_sk) *out_deferred_sk = 0;
    if (W_awq != nullptr && W_awq->qw != nullptr) {
        if (M_bucket == 1) {
            if (!x_f16_ready) {
                k_bf16_to_f16_vec<<<((K / 8) + 255) / 256, 256, 0, eng->stream>>>(eng->d_x_f16, X, K);
            }
            if (eng->cuda_arch >= 900 && N > 6144) {
                /* H100 GateUp M=1: lop3<2> hits 33.0us (1.78 TB/s) vs hfma2<4> 34.7us */
                k_awq_gemv_m1_lop3<2><<<(N + 7) / 8, 128, 0, eng->stream>>>(Y, eng->d_x_f16, W_awq->qw, W_awq->sz_row, N, K);
            } else if (eng->cuda_arch < 900 && N >= 6144) {
                dim3 grd((N + 15) / 16, 1);
                k_awq_gemv_m1_hfma2<4><<<grd, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw, W_awq->sz_row, N, K, 1);
            } else {
                dim3 grd((N + 7) / 8, 1);
                k_awq_gemv_m1_hfma2<2><<<grd, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw, W_awq->sz_row, N, K, 1);
            }
        } else if (awq_uses_marlin(eng->cuda_arch, M_bucket, N, K)) {
            /* Fused Marlin 4-blk/SM (M<=512 Ampere, Down M<=384) / Hopper WGMMA (M<=256 H100): ZERO HBM dequant! */
            if (!x_f16_ready) {
                k_bf16_to_f16_vec<<<(((M_bucket * K) / 8) + 255) / 256, 256, 0, eng->stream>>>(eng->d_x_f16, X, M_bucket * K);
            }
            int32_t max_g = K >> 7;
            int32_t sk = 1;
            const bool is_hopper = (eng->cuda_arch >= 900);
            if (M_bucket <= 16) {
                if (!is_hopper && N <= 4096 && K <= 4096 && (N & 63) == 0) {
                    /* High-occupancy BN=64 Outer-128 on O (4096x4096): 14.2us vs 16.7us! */
                    sk = 8;
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 63) / 64, 1, sk);
                    k_awq_marlin_outer128_bn64<1><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                } else if ((!is_hopper && N <= 6144) || (is_hopper && K >= 8192 && N <= 6144)) {
                    sk = (is_hopper) ? 16 : ((N <= 4096) ? 12 : 8);
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 127) / 128, 1, sk);
                    k_awq_marlin_outer128<1><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                } else {
                    sk = (K >= 8192 && N <= 6144) ? 16 : ((N <= 4096) ? 12 : ((N <= 6144) ? 8 : 3));
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 127) / 128, 1, sk);
                    k_awq_marlin_v4<1><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                }
            } else if (M_bucket <= 32) {
                if (is_hopper && N > 6144 && (N & 63) == 0) {
                    sk = 1;
                    dim3 g((N + 63) / 64, 1, 1);
                    k_awq_hopper_wgmma_bn64<32><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, 1);
                } else if (N <= 4096 && K <= 4096 && (N & 63) == 0) {
                    /* High-occupancy BN=64 Outer-128 on O (4096x4096): 17.2us A100 / 13.5us H100! */
                    sk = 8;
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 63) / 64, 1, sk);
                    k_awq_marlin_outer128_bn64<2><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                } else {
                    /* Outer-128<2> on QKV/GateUp/Down: A100 GateUp sk=5, H100 QKV sk=10 / Down sk=16! */
                    sk = is_hopper ? ((N <= 4096) ? 16 : 10) : ((N <= 4096) ? 12 : ((N <= 6144) ? 8 : 5));
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 127) / 128, 1, sk);
                    k_awq_marlin_outer128<2><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                }
            } else if (M_bucket <= 48) {
                if (is_hopper && N > 6144 && (N & 63) == 0) {
                    sk = 1;
                    dim3 g((N + 63) / 64, 1, 1);
                    k_awq_hopper_wgmma_bn64<64><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, 1);
                } else if (N <= 6144 && (N & 63) == 0 && (!is_hopper || N <= 4096)) {
                    /* High-occupancy BN=64 Outer-128 on QKV/O/Down (A100) and O/Down (H100) */
                    sk = is_hopper ? 8 : ((N <= 4096) ? 6 : 4);
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 63) / 64, 1, sk);
                    k_awq_marlin_outer128_bn64<3><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                } else if (N <= 6144 && (N & 63) == 0) {
                    sk = 4;
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 63) / 64, 1, sk);
                    k_awq_marlin_v7_bn64<3><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                } else {
                    sk = 3;
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 127) / 128, 1, sk);
                    k_awq_marlin_v4<3><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                }
            } else if (is_hopper && M_bucket <= 64 && (N & 63) == 0) {
                sk = (K >= 8192 && N <= 6144) ? 6 : ((N <= 4096) ? 4 : ((N <= 6144) ? 3 : 1));
                if (sk > max_g) sk = max_g;
                dim3 g((N + 63) / 64, 1, sk);
                k_awq_hopper_wgmma_bn64<64><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
            } else if (is_hopper && M_bucket > 64 && (N & 127) == 0) {
                int32_t gy = (M_bucket + 127) / 128;
                sk = (M_bucket <= 128 && N <= 6144) ? 4 : ((M_bucket <= 256 && N <= 4096) ? 2 : 1);
                if (sk > max_g) sk = max_g;
                const size_t sm128 = 3 * 128 * 64 * 2 + 3 * 2 * 128 * 16 + 2 * 128 * 4 + 1024;
                dim3 g((N + 127) / 128, gy, sk);
                k_awq_hopper_wgmma_bn128<128><<<g, 256, sm128, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
            } else {
                int32_t gy = (M_bucket + 63) / 64;
                if (M_bucket <= 64 && N <= 6144 && (N & 63) == 0) {
                    sk = (K >= 8192) ? 4 : ((N <= 4096) ? 4 : 3);
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 63) / 64, 1, sk);
                    k_awq_marlin_v7_bn64<4><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                } else {
                    if (M_bucket <= 64)       sk = (K >= 8192 && N <= 6144) ? 8 : ((N <= 4096) ? 6 : ((N <= 6144) ? 4 : 1));
                    else if (M_bucket <= 128) sk = (K >= 8192 && N <= 6144) ? 4 : ((N <= 6144) ? 3 : 1);
                    else if (M_bucket <= 256) sk = (K >= 8192 && N <= 6144) ? 4 : ((N <= 4096) ? 2 : 1);
                    else                      sk = 1;
                    if (sk > max_g) sk = max_g;
                    dim3 g((N + 127) / 128, gy, sk);
                    if (is_hopper) {
                        k_awq_marlin_v4<4><<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                    } else {
                        k_awq_marlin_v4_4blk<<<g, 128, 0, eng->stream>>>(Y, eng->d_gemv_partial, eng->d_x_f16, W_awq->qw_marlin, W_awq->sz_col, d_desc, M_bucket, N, K, sk);
                    }
                }
            }
            if (sk > 1) {
                if (out_deferred_sk != nullptr) {
                    *out_deferred_sk = sk;
                } else {
                    dim3 rg(((N / 4) + 255) / 256, M_bucket);
                    k_marlin_splitk_reduce<<<rg, 256, 0, eng->stream>>>(Y, eng->d_gemv_partial, d_desc, M_bucket, N, sk);
                }
            }
        } else {
            /* Large Prefill (> awq_uses_marlin cutoff: M > 256 Hopper, M > 384/512 Ampere):
             * 100%-coalesced vectorized lop3 dequant + startup-autotuned cuBLASLt */
            dim3 dgrd(N, ((K / 8) + 255) / 256);
            k_awq_dequant_to_bf16<<<dgrd, 256, 0, eng->stream>>>(eng->d_awq_dequant, W_awq->qw, W_awq->sz_row, N, K);
            run_cublaslt_bf16(eng, Y, X, eng->d_awq_dequant, M_bucket, N, K);
        }
    } else {
        if (M_bucket == 1 && M_override == 0) {
            if (N >= 12288) {
                /* 4-row-per-warp direct BF16 GEMV: 4x A reuse, zero partial buffer! */
                dim3 grd((N + 15) / 16);
                k_bf16_gemv_m1_2row<<<grd, 128, 0, eng->stream>>>(Y, X, W_bf16, N, K);
            } else {
                int32_t split_k = (K >= 8192) ? 8 : 4;
                dim3 grd((N + 3) / 4, split_k);
                k_bf16_gemv_m1_splitk<<<grd, 128, 0, eng->stream>>>(eng->d_gemv_partial, X, W_bf16, N, K, split_k);
                k_splitk_reduce_m1<<<(N + 255) / 256, 256, 0, eng->stream>>>(Y, eng->d_gemv_partial, N, split_k);
            }
        } else if (M_bucket <= 4 && M_override == 0) {
            dim3 grd((N + 3) / 4);
            k_bf16_gemv_direct<4><<<grd, 128, 0, eng->stream>>>(Y, X, W_bf16, d_desc, M_override, N, K);
        } else {
            run_cublaslt_bf16(eng, Y, X, W_bf16, M_bucket, N, K);
        }
    }
}

/* ============================================================================
 * Core Forward Pass Execution (used both eagerly AND inside CUDA Graph capture)
 * ============================================================================ */
/* Occupancy-aware fused4w decode gate: guarantees active CTAs (live_B * KV) saturate SMs
 * and falls back to multi-split FlashDecoding for undersubscribed or long-context (>4096) batches. */
static inline bool should_use_fused4w(
    int32_t cuda_arch, int32_t kv_heads, int32_t live_B, int32_t max_kv_len
) {
    int32_t sm_floor = (cuda_arch >= 900) ? 128 : 96;
    int32_t active_ctas = live_B * kv_heads;
    if (active_ctas < sm_floor) return false;
    if (max_kv_len > 4096 && active_ctas < 2 * sm_floor) return false;
    return true;
}

static void execute_forward_pass(
    AsEngine* eng,
    int32_t slot,
    int32_t T_bucket,
    int32_t B_decode_bucket,
    int32_t num_prefill_seqs,
    int32_t max_prefill_len,
    int32_t B_logits_bucket,
    bool    use_cascade = false,
    bool    allow_fused4w = false
) {
    const AsModelInfo& inf = eng->info;
    const AsStepDesc* d_desc = eng->d_desc[slot];
    const int32_t* d_prev_sampled = eng->d_sampled[slot ^ 1];
    int32_t H = inf.hidden_size;
    int32_t FFN = inf.intermediate_size;
    int32_t Q = inf.num_attention_heads;
    int32_t KV = inf.num_kv_heads;
    int32_t QKV_N = (Q + 2 * KV) * AS_HEAD_DIM;
    float sm_scale = 1.0f / sqrtf((float)AS_HEAD_DIM);
    bool is_awq = (inf.quant_mode == AS_QUANT_AWQ_INT4);

    /* 1. Apply incremental block-table deltas + stream-ordered FSM slot bindings (sequential last-write-wins!) */
    k_apply_block_deltas<<<4, 256, 0, eng->stream>>>(eng->d_block_table, d_desc);
    k_apply_fsm_binds<<<1, 1, 0, eng->stream>>>(
        eng->d_fsm_schema_id, eng->d_fsm_state, eng->fsm.d_tables, d_desc);
    if (use_cascade && B_decode_bucket >= 16) {
        k_detect_shared_prefix<<<1, 128, 0, eng->stream>>>(eng->d_shared_blks, eng->d_block_table, d_desc);
    }

    /* 2. Embedding lookup (with GPU-to-GPU prev_out forwarding) */
    k_embed_tokens<<<T_bucket, 256, 0, eng->stream>>>(eng->d_hidden, eng->d_embed, d_desc, d_prev_sampled, H, inf.vocab_size);

    /* 3. Initial RMSNorm for Layer 0 (exact per-projection FP16 handoff matching run_linear!) */
    const bool qkv_f16  = is_awq && awq_uses_marlin(eng->cuda_arch, T_bucket, QKV_N, H);
    const bool o_f16    = is_awq && awq_uses_marlin(eng->cuda_arch, T_bucket, H, Q * AS_HEAD_DIM);
    const bool gu_f16   = is_awq && awq_uses_marlin(eng->cuda_arch, T_bucket, 2 * FFN, H);
    const bool down_f16 = is_awq && awq_uses_marlin(eng->cuda_arch, T_bucket, H, FFN);
    k_rmsnorm<<<T_bucket, 256, 0, eng->stream>>>(
        eng->d_norm_buf, qkv_f16 ? eng->d_x_f16 : nullptr,
        eng->d_hidden, eng->layers[0].input_ln, d_desc, H, inf.rms_norm_eps);

    /* 4. Transformer Layers 0 .. L-1 (Layer-outermost KV cache!) */
    size_t kv_layer_elems = (size_t)inf.num_kv_blocks * 2 * KV * AS_BLOCK_SIZE * AS_HEAD_DIM;
    for (int32_t L = 0; L < inf.num_hidden_layers; ++L) {
        const LayerWeights& lw = eng->layers[L];
        __nv_bfloat16* kv_layer = eng->d_kv_cache + (size_t)L * kv_layer_elems;

        /* 4a. Fused QKV Projection + 4b. Fused Split-K Reduce + QK-Norm + RoPE + KV Scatter */
        int32_t qkv_sk = 0;
        run_linear(eng, eng->d_qkv, eng->d_norm_buf,
                   lw.w_qkv, is_awq ? &lw.awq_qkv : nullptr,
                   d_desc, T_bucket, 0, QKV_N, H, qkv_f16, &qkv_sk);

        dim3 qk_grd(T_bucket, Q + KV);
        if (qkv_sk > 1) {
            k_splitk_reduce_rope_kv_scatter<<<qk_grd, 64, 0, eng->stream>>>(
                eng->d_q, kv_layer, eng->d_gemv_partial,
                lw.q_norm, lw.k_norm, eng->d_inv_freq, eng->d_block_table,
                d_desc, T_bucket, Q, KV, qkv_sk, inf.rms_norm_eps);
        } else {
            k_qknorm_rope_kv_scatter<<<qk_grd, 64, 0, eng->stream>>>(
                eng->d_q, kv_layer, eng->d_qkv,
                lw.q_norm, lw.k_norm, eng->d_inv_freq, eng->d_block_table,
                d_desc, Q, KV, inf.rms_norm_eps);
        }

        /* 4c. Attention: Decode rows (occupancy-gated fused4w, multi-split FlashDecoding, or 8-Way Shared-Prefix Cascade) */
        bool o_f16_ready = (o_f16 && num_prefill_seqs == 0 && B_decode_bucket == T_bucket);
        if (B_decode_bucket > 0) {
            bool do_cascade = (use_cascade && B_decode_bucket >= 16);
            if (!do_cascade && allow_fused4w) {
                dim3 f_grd(KV, B_decode_bucket);
                k_gqa_flash_decode_fused4w<<<f_grd, 128, 0, eng->stream>>>(
                    eng->d_attn_out, o_f16_ready ? eng->d_x_f16 : nullptr,
                    eng->d_q, kv_layer, eng->d_block_table, d_desc, Q, KV, sm_scale);
            } else {
                int32_t dec_splits = do_cascade
                    ? ((B_decode_bucket <= 64) ? 8 : 4)
                    : ((B_decode_bucket <= 8) ? 16 : ((B_decode_bucket <= 16) ? 8 : 4));
                const int32_t* sb_ptr = do_cascade ? eng->d_shared_blks : nullptr;
                if (sb_ptr != nullptr) {
                    dim3 c_grd(KV, (B_decode_bucket + 7) / 8, dec_splits);
                    k_gqa_flash_decode_cascade<<<c_grd, 256, 0, eng->stream>>>(
                        eng->d_dec_o, eng->d_dec_m, eng->d_dec_l,
                        eng->d_q, kv_layer, eng->d_block_table, eng->d_shared_blks,
                        d_desc, Q, KV, dec_splits, sm_scale);
                }
                dim3 d_grd(KV, B_decode_bucket, dec_splits);
                k_gqa_flash_decode_splitk<<<d_grd, 32, 0, eng->stream>>>(
                    eng->d_dec_o, eng->d_dec_m, eng->d_dec_l,
                    eng->d_q, kv_layer, eng->d_block_table, sb_ptr,
                    d_desc, Q, KV, dec_splits, sm_scale);
                dim3 r_grd(Q, B_decode_bucket);
                k_gqa_flash_decode_reduce<<<r_grd, AS_HEAD_DIM, 0, eng->stream>>>(
                    eng->d_attn_out, o_f16_ready ? eng->d_x_f16 : nullptr,
                    eng->d_dec_o, eng->d_dec_m, eng->d_dec_l, sb_ptr, d_desc, Q, dec_splits);
            }
        }

        /* 4d. Attention: Prefill sequences (GQA-4 2-Stage cp.async + __expf FlashAttention-2!) */
        if (num_prefill_seqs > 0 && max_prefill_len > 0) {
            if (Q == KV * 4) {
                int32_t max_q_blks = (max_prefill_len + 15) / 16;
                dim3 p_grd(num_prefill_seqs, max_q_blks, KV);
                k_paged_flash_prefill_gqa4<<<p_grd, 128, 0, eng->stream>>>(
                    eng->d_attn_out, eng->d_q, kv_layer, eng->d_block_table,
                    d_desc, Q, KV, sm_scale);
            } else {
                int32_t max_q_blks = (max_prefill_len + 63) / 64;
                dim3 p_grd(Q, max_q_blks, num_prefill_seqs);
                k_paged_flash_prefill_mma<<<p_grd, 128, 0, eng->stream>>>(
                    eng->d_attn_out, eng->d_q, kv_layer, eng->d_block_table,
                    d_desc, Q, KV, sm_scale);
            }
        }

        /* 4e. O Projection + 4f. Fused Split-K Reduce + Residual Add + Post-Attention RMSNorm */
        int32_t o_sk = 0;
        run_linear(eng, eng->d_proj_out, eng->d_attn_out,
                   lw.w_o, is_awq ? &lw.awq_o : nullptr,
                   d_desc, T_bucket, 0, H, Q * AS_HEAD_DIM, o_f16_ready, &o_sk);

        if (o_sk > 1) {
            k_splitk_reduce_add_rmsnorm<<<T_bucket, 256, 0, eng->stream>>>(
                eng->d_hidden, eng->d_norm_buf, gu_f16 ? eng->d_x_f16 : nullptr, eng->d_gemv_partial, lw.post_attn_ln,
                d_desc, T_bucket, H, o_sk, inf.rms_norm_eps);
        } else {
            k_add_rmsnorm<<<T_bucket, 256, 0, eng->stream>>>(
                eng->d_norm_buf, gu_f16 ? eng->d_x_f16 : nullptr, eng->d_hidden, eng->d_proj_out, lw.post_attn_ln, d_desc, H, inf.rms_norm_eps);
        }

        /* 4g. Fused Gate+Up Projection + 4h. Fused Split-K Reduce + SwiGLU */
        int32_t gu_sk = 0;
        run_linear(eng, eng->d_gate_up, eng->d_norm_buf,
                   lw.w_gate_up, is_awq ? &lw.awq_gate_up : nullptr,
                   d_desc, T_bucket, 0, 2 * FFN, H, gu_f16, &gu_sk);

        if (gu_sk > 1) {
            dim3 s_grd(((FFN / 4) + 255) / 256, T_bucket);
            k_splitk_reduce_silu_f16<<<s_grd, 256, 0, eng->stream>>>(
                eng->d_mlp_act, down_f16 ? eng->d_x_f16 : nullptr, eng->d_gemv_partial,
                d_desc, T_bucket, FFN, gu_sk);
        } else {
            dim3 s_grd(((FFN / 8) + 255) / 256, T_bucket);
            k_silu_mul<<<s_grd, 256, 0, eng->stream>>>(eng->d_mlp_act, down_f16 ? eng->d_x_f16 : nullptr, eng->d_gate_up, d_desc, FFN);
        }

        /* 4i. Down Projection + 4j. Fused Split-K Reduce + Residual Add + Next Layer RMSNorm */
        int32_t dn_sk = 0;
        bool fuse_dn = (L + 1 < inf.num_hidden_layers);
        run_linear(eng, eng->d_proj_out, eng->d_mlp_act,
                   lw.w_down, is_awq ? &lw.awq_down : nullptr,
                   d_desc, T_bucket, 0, H, FFN, down_f16, fuse_dn ? &dn_sk : nullptr);

        if (fuse_dn) {
            if (dn_sk > 1) {
                k_splitk_reduce_add_rmsnorm<<<T_bucket, 256, 0, eng->stream>>>(
                    eng->d_hidden, eng->d_norm_buf, qkv_f16 ? eng->d_x_f16 : nullptr, eng->d_gemv_partial,
                    eng->layers[L + 1].input_ln, d_desc, T_bucket, H, dn_sk, inf.rms_norm_eps);
            } else {
                k_add_rmsnorm<<<T_bucket, 256, 0, eng->stream>>>(
                    eng->d_norm_buf, qkv_f16 ? eng->d_x_f16 : nullptr, eng->d_hidden, eng->d_proj_out,
                    eng->layers[L + 1].input_ln, d_desc, H, inf.rms_norm_eps);
            }
        } else {
            if (B_logits_bucket > 0) {
                k_gather_final_rmsnorm<<<B_logits_bucket, 256, 0, eng->stream>>>(
                    eng->d_logits_hidden, eng->d_hidden, eng->d_proj_out,
                    eng->d_norm, d_desc, H, inf.rms_norm_eps);
            }
        }
    }

    /* 5. Selective LM Head + On-GPU Sampling (2-row-per-warp GEMV for B=1, direct for B<=4, cached cuBLASLt for B>4) */
    if (B_logits_bucket > 0) {
        if (B_logits_bucket == 1) {
            dim3 grd((inf.vocab_size + 15) / 16);
            k_bf16_gemv_m1_2row<<<grd, 128, 0, eng->stream>>>(eng->d_logits, eng->d_logits_hidden, eng->d_lm_head, inf.vocab_size, H);
        } else if (B_logits_bucket <= 4) {
            dim3 grd((inf.vocab_size + 3) / 4);
            int32_t lm_ovr = (B_logits_bucket == T_bucket) ? 0 : B_logits_bucket;
            k_bf16_gemv_direct<4><<<grd, 128, 0, eng->stream>>>(eng->d_logits, eng->d_logits_hidden, eng->d_lm_head, d_desc, lm_ovr, inf.vocab_size, H);
        } else {
            run_cublaslt_bf16(eng, eng->d_logits, eng->d_logits_hidden, eng->d_lm_head, B_logits_bucket, inf.vocab_size, H);
        }

        k_fsm_apply_mask_bf16<<<B_logits_bucket, 256, 0, eng->stream>>>(
            eng->d_logits, eng->d_fsm_schema_id, eng->d_fsm_state, eng->fsm.d_tables, d_desc, inf.vocab_size,
            (inf.num_eos_ids > 0) ? inf.eos_ids[0] : 0);
        k_sample_rows<<<B_logits_bucket, 512, 0, eng->stream>>>(
            eng->d_sampled[slot], eng->d_logits, d_desc, inf.vocab_size);
        k_fsm_advance_state<<<1, B_logits_bucket, 0, eng->stream>>>(
            eng->d_fsm_state, eng->d_fsm_schema_id, eng->fsm.d_tables,
            eng->d_sampled[slot], d_desc, inf.vocab_size);
        k_spec_verify_accept<<<1, 256, 0, eng->stream>>>(
            eng->d_spec_out[slot], eng->d_sampled[slot], eng->d_logits, d_desc, inf.vocab_size);
    }
}

/* ============================================================================
 * Sharded Weight Upload Helpers (BF16 / F16 -> BF16, strict 1D/2D shape checks)
 * ============================================================================ */

/* Uploads the sub-block [row_off, row_off + row_cnt) x [col_off, col_off + col_cnt)
 * of a row-major tensor whose exact expected shape is [rows, cols] (or [rows] when
 * is_1d). Accepts BF16 directly and widens F16 -> BF16 on device. */
static bool upload_bf16_block(
    const TensorView* tv, const char* name, bool is_1d,
    int64_t rows, int64_t cols,
    int64_t row_off, int64_t row_cnt, int64_t col_off, int64_t col_cnt,
    __nv_bfloat16* d_dst, cudaStream_t stream
) {
    if (!tv) {
        fprintf(stderr, "[AlienServe] Missing tensor %s\n", name);
        return false;
    }
    const bool shape_ok = is_1d
        ? (tv->shape.size() == 1 && tv->shape[0] == rows && cols == 1)
        : (tv->shape.size() == 2 && tv->shape[0] == rows && tv->shape[1] == cols);
    uint64_t elems = 0;
    if (!shape_ok || !as_checked_mul_u64((uint64_t)rows, (uint64_t)cols, &elems) ||
        tv->nbytes != (size_t)elems * 2 ||
        row_off < 0 || row_cnt <= 0 || row_off + row_cnt > rows ||
        col_off < 0 || col_cnt <= 0 || col_off + col_cnt > cols) {
        fprintf(stderr, "[AlienServe] Shape/byte/slice contract violation for %s\n", name);
        return false;
    }
    const uint8_t* src = tv->ptr + ((size_t)row_off * (size_t)cols + (size_t)col_off) * 2;
    const size_t spitch = (size_t)cols * 2;
    const size_t width  = (size_t)col_cnt * 2;
    const size_t height = (size_t)row_cnt;
    if (tv->dtype == "BF16") {
        if (width == spitch) {
            return cudaMemcpyAsync(d_dst, src, width * height, cudaMemcpyHostToDevice, stream) == cudaSuccess;
        }
        return cudaMemcpy2DAsync(d_dst, width, src, spitch, width, height, cudaMemcpyHostToDevice, stream) == cudaSuccess;
    }
    if (tv->dtype == "F16") {
        const size_t n = (size_t)row_cnt * (size_t)col_cnt;
        __half* d_tmp = nullptr;
        if (cudaMalloc(&d_tmp, n * 2) != cudaSuccess) return false;
        bool ok = (width == spitch)
            ? (cudaMemcpyAsync(d_tmp, src, width * height, cudaMemcpyHostToDevice, stream) == cudaSuccess)
            : (cudaMemcpy2DAsync(d_tmp, width, src, spitch, width, height, cudaMemcpyHostToDevice, stream) == cudaSuccess);
        if (ok) {
            k_f16_to_bf16<<<(unsigned)((n + 255) / 256), 256, 0, stream>>>(d_dst, d_tmp, n);
            ok = (cudaGetLastError() == cudaSuccess) && (cudaStreamSynchronize(stream) == cudaSuccess);
        }
        cudaFree(d_tmp);
        return ok;
    }
    fprintf(stderr, "[AlienServe] Unsupported tensor dtype %s for %s\n", tv->dtype.c_str(), name);
    return false;
}

/* Loads one AutoAWQ GEMM projection slice and repacks it on device.
 * col_split: column-parallel (split N across ranks); otherwise row-parallel (split K). */
static bool load_awq_slice(
    const SafetensorsRepo& repo, const std::string& prefix,
    int32_t N_full, int32_t K_full, bool col_split, int32_t rank, int32_t tp,
    uint32_t* d_qw_dst, float* d_sc_dst, uint8_t* d_zp_dst, cudaStream_t stream
) {
    const TensorView* t_qw = repo.find(prefix + ".qweight");
    const TensorView* t_qz = repo.find(prefix + ".qzeros");
    const TensorView* t_sc = repo.find(prefix + ".scales");
    if (!t_qw || !t_qz || !t_sc) {
        fprintf(stderr, "[AlienServe] Missing AWQ tensors for %s\n", prefix.c_str());
        return false;
    }
    const int32_t N_loc = col_split ? N_full / tp : N_full;
    const int32_t K_loc = col_split ? K_full : K_full / tp;
    const int32_t n_off = col_split ? rank * N_loc : 0;
    const int32_t k_off = col_split ? 0 : rank * K_loc;
    if ((N_full % 8) != 0 || (K_full % 128) != 0 || (N_loc % 8) != 0 || (K_loc % 128) != 0 ||
        (n_off % 8) != 0 || (k_off % 128) != 0) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] AWQ shard geometry not 8/128-aligned for %s\n", prefix.c_str());
        return false;
    }
    const size_t N8 = (size_t)N_full / 8, G = (size_t)K_full / 128;
    /* Scales: native F16 (AutoAWQ default), or BF16 (e.g. Qwen/Qwen3-32B-AWQ @ 0499c3ac ships BF16
     * scales) admitted ONLY when every element is exactly representable in FP16 (bitwise
     * BF16 -> FP16 -> BF16 round trip), so the FP16 production dequant/Marlin path stays lossless. */
    const bool sc_f16 = (t_sc->dtype == "F16");
    const bool sc_bf16 = (t_sc->dtype == "BF16");
    if (t_qw->dtype != "I32" || t_qz->dtype != "I32" || (!sc_f16 && !sc_bf16) ||
        t_qw->shape.size() != 2 || t_qw->shape[0] != K_full || t_qw->shape[1] != (int64_t)N8 ||
        t_qw->nbytes != (size_t)K_full * N8 * 4 ||
        t_qz->shape.size() != 2 || t_qz->shape[0] != (int64_t)G || t_qz->shape[1] != (int64_t)N8 ||
        t_qz->nbytes != G * N8 * 4 ||
        t_sc->shape.size() != 2 || t_sc->shape[0] != (int64_t)G || t_sc->shape[1] != N_full ||
        t_sc->nbytes != G * (size_t)N_full * 2) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] AWQ shape/dtype contract violation for %s (strict F16 / FP16-exact BF16 scales, got %s)\n",
                prefix.c_str(), t_sc->dtype.c_str());
        return false;
    }

    const size_t N8_loc = (size_t)N_loc / 8, G_loc = (size_t)K_loc / 128;
    const size_t g_off = (size_t)k_off / 128;
    std::vector<float> h_sc(G_loc * (size_t)N_loc);
    const __half* p16 = reinterpret_cast<const __half*>(t_sc->ptr);
    const uint16_t* pb16 = reinterpret_cast<const uint16_t*>(t_sc->ptr);
    for (size_t g = 0; g < G_loc; ++g) {
        for (size_t n = 0; n < (size_t)N_loc; ++n) {
            const size_t idx = (g_off + g) * (size_t)N_full + (size_t)n_off + n;
            float v;
            if (sc_f16) {
                v = __half2float(p16[idx]);
            } else {
                const uint32_t bits = (uint32_t)pb16[idx] << 16;
                std::memcpy(&v, &bits, sizeof(v));
                if (std::isfinite(v) && __half2float(__float2half_rn(v)) != v) {
                    fprintf(stderr, "[AlienServe FAIL-CLOSED] BF16 AWQ scale not exactly FP16-representable for %s (val=%g)\n",
                            prefix.c_str(), v);
                    return false;
                }
            }
            if (!std::isfinite(v) || fabsf(v) > 4096.0f) {
                fprintf(stderr, "[AlienServe FAIL-CLOSED] AWQ scale out of finite FP16 dequant range for %s (val=%g)\n",
                        prefix.c_str(), v);
                return false;
            }
            h_sc[g * (size_t)N_loc + n] = v;
        }
    }

    int32_t* d_qw_raw = nullptr;
    int32_t* d_qz_raw = nullptr;
    float*   d_sc_raw = nullptr;
    const size_t b_qw = (size_t)K_loc * N8_loc * 4;
    const size_t b_qz = G_loc * N8_loc * 4;
    const size_t b_sc = h_sc.size() * 4;
    bool ok = (cudaMalloc(&d_qw_raw, b_qw) == cudaSuccess &&
               cudaMalloc(&d_qz_raw, b_qz) == cudaSuccess &&
               cudaMalloc(&d_sc_raw, b_sc) == cudaSuccess);
    if (ok) {
        const uint8_t* qw_src = t_qw->ptr + ((size_t)k_off * N8 + (size_t)n_off / 8) * 4;
        const uint8_t* qz_src = t_qz->ptr + (g_off * N8 + (size_t)n_off / 8) * 4;
        ok = cudaMemcpy2DAsync(d_qw_raw, N8_loc * 4, qw_src, N8 * 4, N8_loc * 4, (size_t)K_loc,
                               cudaMemcpyHostToDevice, stream) == cudaSuccess &&
             cudaMemcpy2DAsync(d_qz_raw, N8_loc * 4, qz_src, N8 * 4, N8_loc * 4, G_loc,
                               cudaMemcpyHostToDevice, stream) == cudaSuccess &&
             cudaMemcpyAsync(d_sc_raw, h_sc.data(), b_sc, cudaMemcpyHostToDevice, stream) == cudaSuccess;
    }
    if (ok) {
        dim3 grd((unsigned)N_loc, (unsigned)(((K_loc / 8) + 255) / 256));
        k_awq_repack<<<grd, 256, 0, stream>>>(d_qw_dst, d_sc_dst, d_zp_dst, d_qw_raw, d_qz_raw, d_sc_raw, N_loc, K_loc);
        ok = (cudaGetLastError() == cudaSuccess) && (cudaStreamSynchronize(stream) == cudaSuccess);
    }
    cudaFree(d_qw_raw);
    cudaFree(d_qz_raw);
    cudaFree(d_sc_raw);
    return ok;
}


static void free_awq_matrix(AwqMatrix& m) {
    cudaFree(m.qw); cudaFree(m.qw_marlin); cudaFree(m.scales);
    cudaFree(m.zeros); cudaFree(m.sz_col); cudaFree(m.sz_row);
    m = AwqMatrix{};
}

/* ============================================================================
 * Per-Rank Weight Loader (runs on its own worker thread for TP=2)
 * Replicated: embed, final norm, inv_freq, layer norms, QK norms.
 * Sharded: column-parallel QKV / Gate+Up, row-parallel O / Down, vocab-sharded LM head.
 * ============================================================================ */
static bool load_rank_weights(AsEngine* eng, int32_t r, const SafetensorsRepo& repo, const float* h_inv_freq) {
    AsRankState& rk = eng->ranks[r];
    if (cudaSetDevice(rk.dev_id) != cudaSuccess) return false;
    cudaStream_t st = rk.compute_stream;
    const AsModelInfo& inf = eng->info;
    const int32_t tp = eng->tp_size;
    const int64_t H = inf.hidden_size, FFN = inf.intermediate_size, V = inf.vocab_size;
    const int64_t Q_dim = (int64_t)inf.num_attention_heads * AS_HEAD_DIM;
    const int64_t KV_dim = (int64_t)inf.num_kv_heads * AS_HEAD_DIM;
    const int64_t Qd_loc = (int64_t)eng->Q_local * AS_HEAD_DIM;
    const int64_t KVd_loc = (int64_t)eng->KV_local * AS_HEAD_DIM;
    const int64_t FFN_loc = eng->FFN_local;
    const int64_t QKV_N_loc = Qd_loc + 2 * KVd_loc;
    int64_t wb = 0;

    auto dalloc = [&](void** p, size_t n) -> bool {
        if (cudaMalloc(p, n) != cudaSuccess) {
            fprintf(stderr, "[AlienServe] rank %d: OOM allocating %zu weight bytes\n", r, n);
            return false;
        }
        wb += (int64_t)n;
        return true;
    };

    if (!dalloc((void**)&rk.d_inv_freq, (AS_HEAD_DIM / 2) * sizeof(float)) ||
        cudaMemcpyAsync(rk.d_inv_freq, h_inv_freq, (AS_HEAD_DIM / 2) * sizeof(float), cudaMemcpyHostToDevice, st) != cudaSuccess) {
        return false;
    }
    if (!dalloc((void**)&rk.d_embed, (size_t)V * H * 2) ||
        !dalloc((void**)&rk.d_norm, (size_t)H * 2) ||
        !dalloc((void**)&rk.d_lm_head, (size_t)rk.v_local * H * 2)) {
        return false;
    }
    const TensorView* emb = repo.find("model.embed_tokens.weight");
    const TensorView* lm  = repo.find("lm_head.weight");
    if (!lm) lm = emb;
    if (!upload_bf16_block(emb, "model.embed_tokens.weight", false, V, H, 0, V, 0, H, rk.d_embed, st) ||
        !upload_bf16_block(repo.find("model.norm.weight"), "model.norm.weight", true, H, 1, 0, H, 0, 1, rk.d_norm, st) ||
        !upload_bf16_block(lm, "lm_head.weight", false, V, H, rk.v_off, rk.v_local, 0, H, rk.d_lm_head, st)) {
        return false;
    }

    rk.layers.assign((size_t)inf.num_hidden_layers, LayerWeights{});
    for (int32_t L = 0; L < inf.num_hidden_layers; ++L) {
        LayerWeights& lw = rk.layers[L];
        const std::string p = "model.layers." + std::to_string(L);
        if (!dalloc((void**)&lw.input_ln, (size_t)H * 2) || !dalloc((void**)&lw.post_attn_ln, (size_t)H * 2)) return false;
        if (!upload_bf16_block(repo.find(p + ".input_layernorm.weight"), "input_layernorm", true, H, 1, 0, H, 0, 1, lw.input_ln, st) ||
            !upload_bf16_block(repo.find(p + ".post_attention_layernorm.weight"), "post_attention_layernorm", true, H, 1, 0, H, 0, 1, lw.post_attn_ln, st)) {
            return false;
        }
        if (inf.has_qk_norm) {
            if (!dalloc((void**)&lw.q_norm, AS_HEAD_DIM * 2) || !dalloc((void**)&lw.k_norm, AS_HEAD_DIM * 2)) return false;
            if (!upload_bf16_block(repo.find(p + ".self_attn.q_norm.weight"), "q_norm", true, AS_HEAD_DIM, 1, 0, AS_HEAD_DIM, 0, 1, lw.q_norm, st) ||
                !upload_bf16_block(repo.find(p + ".self_attn.k_norm.weight"), "k_norm", true, AS_HEAD_DIM, 1, 0, AS_HEAD_DIM, 0, 1, lw.k_norm, st)) {
                return false;
            }
        }

        if (inf.quant_mode == AS_QUANT_BF16) {
            if (!dalloc((void**)&lw.w_qkv, (size_t)QKV_N_loc * H * 2) ||
                !dalloc((void**)&lw.w_o, (size_t)H * Qd_loc * 2) ||
                !dalloc((void**)&lw.w_gate_up, (size_t)2 * FFN_loc * H * 2) ||
                !dalloc((void**)&lw.w_down, (size_t)H * FFN_loc * 2)) {
                return false;
            }
            if (!upload_bf16_block(repo.find(p + ".self_attn.q_proj.weight"), "q_proj", false, Q_dim, H,
                                   (int64_t)r * Qd_loc, Qd_loc, 0, H, lw.w_qkv, st) ||
                !upload_bf16_block(repo.find(p + ".self_attn.k_proj.weight"), "k_proj", false, KV_dim, H,
                                   (int64_t)r * KVd_loc, KVd_loc, 0, H, lw.w_qkv + (size_t)Qd_loc * H, st) ||
                !upload_bf16_block(repo.find(p + ".self_attn.v_proj.weight"), "v_proj", false, KV_dim, H,
                                   (int64_t)r * KVd_loc, KVd_loc, 0, H, lw.w_qkv + (size_t)(Qd_loc + KVd_loc) * H, st) ||
                !upload_bf16_block(repo.find(p + ".self_attn.o_proj.weight"), "o_proj", false, H, Q_dim,
                                   0, H, (int64_t)r * Qd_loc, Qd_loc, lw.w_o, st) ||
                !upload_bf16_block(repo.find(p + ".mlp.gate_proj.weight"), "gate_proj", false, FFN, H,
                                   (int64_t)r * FFN_loc, FFN_loc, 0, H, lw.w_gate_up, st) ||
                !upload_bf16_block(repo.find(p + ".mlp.up_proj.weight"), "up_proj", false, FFN, H,
                                   (int64_t)r * FFN_loc, FFN_loc, 0, H, lw.w_gate_up + (size_t)FFN_loc * H, st) ||
                !upload_bf16_block(repo.find(p + ".mlp.down_proj.weight"), "down_proj", false, H, FFN,
                                   0, H, (int64_t)r * FFN_loc, FFN_loc, lw.w_down, st)) {
                fprintf(stderr, "[AlienServe] rank %d: failed to upload BF16 layer %d weights\n", r, L);
                return false;
            }
        } else {
            if (!alloc_awq_matrix(lw.awq_qkv, (int32_t)QKV_N_loc, (int32_t)H, wb) ||
                !alloc_awq_matrix(lw.awq_o, (int32_t)H, (int32_t)Qd_loc, wb) ||
                !alloc_awq_matrix(lw.awq_gate_up, (int32_t)(2 * FFN_loc), (int32_t)H, wb) ||
                !alloc_awq_matrix(lw.awq_down, (int32_t)H, (int32_t)FFN_loc, wb)) {
                fprintf(stderr, "[AlienServe] rank %d: OOM allocating AWQ weights\n", r);
                return false;
            }
            const size_t h_k8 = (size_t)H / 8, h_g = (size_t)H / 128;
            AwqMatrix& q = lw.awq_qkv;
            AwqMatrix& gu = lw.awq_gate_up;
            if (!load_awq_slice(repo, p + ".self_attn.q_proj", (int32_t)Q_dim, (int32_t)H, true, r, tp,
                                q.qw, q.scales, q.zeros, st) ||
                !load_awq_slice(repo, p + ".self_attn.k_proj", (int32_t)KV_dim, (int32_t)H, true, r, tp,
                                q.qw + Qd_loc * h_k8, q.scales + Qd_loc * h_g, q.zeros + Qd_loc * h_g, st) ||
                !load_awq_slice(repo, p + ".self_attn.v_proj", (int32_t)KV_dim, (int32_t)H, true, r, tp,
                                q.qw + (Qd_loc + KVd_loc) * h_k8, q.scales + (Qd_loc + KVd_loc) * h_g,
                                q.zeros + (Qd_loc + KVd_loc) * h_g, st) ||
                !load_awq_slice(repo, p + ".self_attn.o_proj", (int32_t)H, (int32_t)Q_dim, false, r, tp,
                                lw.awq_o.qw, lw.awq_o.scales, lw.awq_o.zeros, st) ||
                !load_awq_slice(repo, p + ".mlp.gate_proj", (int32_t)FFN, (int32_t)H, true, r, tp,
                                gu.qw, gu.scales, gu.zeros, st) ||
                !load_awq_slice(repo, p + ".mlp.up_proj", (int32_t)FFN, (int32_t)H, true, r, tp,
                                gu.qw + FFN_loc * h_k8, gu.scales + FFN_loc * h_g, gu.zeros + FFN_loc * h_g, st) ||
                !load_awq_slice(repo, p + ".mlp.down_proj", (int32_t)H, (int32_t)FFN, false, r, tp,
                                lw.awq_down.qw, lw.awq_down.scales, lw.awq_down.zeros, st)) {
                fprintf(stderr, "[AlienServe] rank %d: failed to load/repack AWQ layer %d\n", r, L);
                return false;
            }
            if (!build_awq_col_view(lw.awq_qkv, st)) return false;
            if (!build_awq_col_view(lw.awq_o, st)) return false;
            if (!build_awq_col_view(lw.awq_gate_up, st)) return false;
            if (!build_awq_col_view(lw.awq_down, st)) return false;
        }
    }
    if (cudaGetLastError() != cudaSuccess || cudaStreamSynchronize(st) != cudaSuccess) return false;
    rk.weight_bytes = wb;
    return true;
}

/* ============================================================================
 * Per-Rank Scratch, Descriptor, Event & Collective Slab Allocation
 * ============================================================================ */
static bool alloc_rank_scratch(AsEngine* eng, int32_t r) {
    AsRankState& rk = eng->ranks[r];
    if (cudaSetDevice(rk.dev_id) != cudaSuccess) return false;
    const AsModelInfo& inf = eng->info;
    const size_t H = (size_t)inf.hidden_size;
    const size_t V = (size_t)inf.vocab_size;
    const size_t MM = (size_t)eng->max_m_eff;
    const size_t Q_loc = (size_t)eng->Q_local;
    const size_t Qd_loc = Q_loc * AS_HEAD_DIM;
    const size_t QKV_N_loc = Qd_loc + 2 * (size_t)eng->KV_local * AS_HEAD_DIM;
    const size_t FFN_loc = (size_t)eng->FFN_local;
    int64_t sb = (int64_t)rk.lt_workspace_bytes;

    auto alloc_s = [&](void** p, size_t n) -> bool {
        if (cudaMalloc(p, n) != cudaSuccess) {
            fprintf(stderr, "[AlienServe] rank %d: OOM allocating %zu scratch bytes\n", r, n);
            return false;
        }
        sb += (int64_t)n;
        return true;
    };

    const size_t max_lin_k = std::max(std::max(H, FFN_loc), Qd_loc);
    const size_t max_lin_n = std::max(std::max(H, (size_t)rk.v_local), std::max(QKV_N_loc, 2 * FFN_loc));
    const size_t max_partial = std::max((size_t)AS_GEMV_MAX_SPLITK * 32 * max_lin_n,
                                        (size_t)8 * AS_MAX_BATCH * max_lin_n);
    if (!alloc_s((void**)&rk.d_block_table, (size_t)AS_MAX_BATCH * AS_MAX_BLOCKS_PER_SEQ * sizeof(int32_t)) ||
        !alloc_s((void**)&rk.d_hidden, MM * H * 2) ||
        !alloc_s((void**)&rk.d_norm_buf, MM * H * 2) ||
        !alloc_s((void**)&rk.d_qkv, MM * QKV_N_loc * 2) ||
        !alloc_s((void**)&rk.d_q, MM * Qd_loc * 2) ||
        !alloc_s((void**)&rk.d_attn_out, MM * Qd_loc * 2) ||
        !alloc_s((void**)&rk.d_gate_up, MM * 2 * FFN_loc * 2) ||
        !alloc_s((void**)&rk.d_mlp_act, MM * FFN_loc * 2) ||
        !alloc_s((void**)&rk.d_x_f16, (size_t)512 * max_lin_k * sizeof(__half)) ||
        !alloc_s((void**)&rk.d_logits_hidden, (size_t)AS_MAX_BATCH * H * 2) ||
        !alloc_s((void**)&rk.d_logits_local, (size_t)AS_MAX_BATCH * (size_t)rk.v_local * 2) ||
        !alloc_s((void**)&rk.d_gemv_partial, max_partial * sizeof(float)) ||
        !alloc_s((void**)&rk.d_dec_o, (size_t)AS_MAX_BATCH * Q_loc * AS_DECODE_SPLITS * AS_HEAD_DIM * sizeof(float)) ||
        !alloc_s((void**)&rk.d_dec_m, (size_t)AS_MAX_BATCH * Q_loc * AS_DECODE_SPLITS * sizeof(float)) ||
        !alloc_s((void**)&rk.d_dec_l, (size_t)AS_MAX_BATCH * Q_loc * AS_DECODE_SPLITS * sizeof(float)) ||
        !alloc_s((void**)&rk.d_shared_blks, sizeof(int32_t))) {
        return false;
    }
    if (eng->tp_size == 1) {
        if (!alloc_s((void**)&rk.d_proj_out, MM * H * 2)) return false;
    } else if (r == 0) {
        if (!alloc_s((void**)&rk.d_logits_full, (size_t)AS_MAX_BATCH * V * 2)) return false;
    }
    if (inf.quant_mode == AS_QUANT_AWQ_INT4) {
        const size_t max_w = std::max(std::max(2 * FFN_loc * H, H * FFN_loc), std::max(QKV_N_loc * H, H * Qd_loc));
        if (!alloc_s((void**)&rk.d_awq_dequant, max_w * 2)) return false;
    }
    for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
        if (!alloc_s((void**)&rk.d_desc[s], sizeof(AsStepDesc)) ||
            !alloc_s((void**)&rk.d_tp_meta[s], sizeof(AsTpStepMeta)) ||
            !alloc_s((void**)&rk.d_sampled[s], AS_MAX_BATCH * sizeof(int32_t))) {
            return false;
        }
        if (cudaMemset(rk.d_sampled[s], 0, AS_MAX_BATCH * sizeof(int32_t)) != cudaSuccess ||
            cudaMemset(rk.d_tp_meta[s], 0, sizeof(AsTpStepMeta)) != cudaSuccess) {
            return false;
        }
    }

    if (eng->tp_size > 1) {
        const AsCommSlabPlan& sp = eng->slab_plan;
        if (!alloc_s((void**)&rk.d_comm_slab, (size_t)sp.total_bytes)) return false;
        rk.p2p_stage     = reinterpret_cast<__nv_bfloat16*>(rk.d_comm_slab + sp.p2p_stage_off);
        rk.d_proj_o      = reinterpret_cast<__nv_bfloat16*>(rk.d_comm_slab + sp.proj_o_off);
        rk.d_proj_d      = reinterpret_cast<__nv_bfloat16*>(rk.d_comm_slab + sp.proj_d_off);
        rk.dma_recv_o    = reinterpret_cast<__nv_bfloat16*>(rk.d_comm_slab + sp.dma_recv_o_off);
        rk.dma_recv_d    = reinterpret_cast<__nv_bfloat16*>(rk.d_comm_slab + sp.dma_recv_d_off);
        rk.d_fused_flags = reinterpret_cast<AsTpPaddedU32*>(rk.d_comm_slab + sp.fused_flags_off);
        rk.d_dma_flags   = reinterpret_cast<AsTpPaddedU32*>(rk.d_comm_slab + sp.dma_flags_off);
        if (!alloc_s((void**)&rk.d_local_abort, sizeof(uint32_t)) ||
            !alloc_s((void**)&rk.d_fused_epoch, AS_TP_MAX_FUSED_ROWS * sizeof(uint32_t)) ||
            !alloc_s((void**)&rk.d_dma_sig_ep, 4 * sizeof(uint32_t)) ||
            !alloc_s((void**)&rk.d_dma_wait_ep, 4 * sizeof(uint32_t))) {
            return false;
        }
        if (cudaMemset(rk.d_comm_slab, 0, (size_t)sp.total_bytes) != cudaSuccess) return false;
    }
    if (cudaDeviceSynchronize() != cudaSuccess) return false;
    rk.scratch_bytes = sb;
    return true;
}

/* Maps every portable pinned host control buffer into rank r's device address space. */
static bool map_host_ctrl_for_rank(AsEngine* eng, int32_t r) {
    AsRankState& rk = eng->ranks[r];
    if (cudaSetDevice(rk.dev_id) != cudaSuccess) return false;
    auto map = [&](void** dev, void* host) -> bool {
        if (!host) { *dev = nullptr; return true; }
        return cudaHostGetDevicePointer(dev, host, 0) == cudaSuccess;
    };
    return map((void**)&rk.h_abort_dev, (void*)&eng->h_abort_host->v) &&
           map((void**)&rk.h_host_stage_dev, eng->h_host_stage) &&
           map((void**)&rk.h_host_flags_dev, eng->h_host_flags) &&
           map((void**)&rk.h_argmax_buf_dev, eng->h_argmax_buf) &&
           map((void**)&rk.h_argmax_flags_dev, eng->h_argmax_flags) &&
           map((void**)&rk.h_sampled_shared_dev, eng->h_sampled_shared) &&
           map((void**)&rk.h_sampled_flag_dev, eng->h_sampled_flag);
}

/* Startup-only cuBLASLt plan pre-tuning for every reachable M_eff on rank r (zero runtime autotune stalls). */
static bool pretune_rank_gemms(AsEngine* eng, int32_t r) {
    AsRankState& rk = eng->ranks[r];
    if (cudaSetDevice(rk.dev_id) != cudaSuccess) return false;
    const AsModelInfo& inf = eng->info;
    const int32_t H = inf.hidden_size;
    const int32_t Qd_loc = eng->Q_local * AS_HEAD_DIM;
    const int32_t QKV_N_loc = Qd_loc + 2 * eng->KV_local * AS_HEAD_DIM;
    const int32_t FFN_loc = eng->FFN_local;
    const bool bf16 = (inf.quant_mode == AS_QUANT_BF16);
    const __nv_bfloat16* wqkv = bf16 ? rk.layers[0].w_qkv : rk.d_awq_dequant;
    const __nv_bfloat16* wo   = bf16 ? rk.layers[0].w_o : rk.d_awq_dequant;
    const __nv_bfloat16* wgu  = bf16 ? rk.layers[0].w_gate_up : rk.d_awq_dequant;
    const __nv_bfloat16* wdn  = bf16 ? rk.layers[0].w_down : rk.d_awq_dequant;
    __nv_bfloat16* proj_out = (eng->tp_size == 1) ? rk.d_proj_out : rk.d_proj_o;
    static const int32_t kTuneM[] = {
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16,
        17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32,
        48, 64, 96, 128, 160, 192, 256, 320, 384, 448, 512, 544, 576, 640, 768, 896,
        1024, 1088, 1152, 1280, 1536, 1792, 2048, 2112, 2304, 2560, 3072, 3584, 4096
    };
    for (int32_t tm : kTuneM) {
        if (tm > eng->max_m_eff) break;
        run_cublaslt_bf16_rank(eng, rk, rk.d_qkv, rk.d_norm_buf, wqkv, tm, QKV_N_loc, H);
        run_cublaslt_bf16_rank(eng, rk, proj_out, rk.d_attn_out, wo, tm, H, Qd_loc);
        run_cublaslt_bf16_rank(eng, rk, rk.d_gate_up, rk.d_norm_buf, wgu, tm, 2 * FFN_loc, H);
        run_cublaslt_bf16_rank(eng, rk, proj_out, rk.d_mlp_act, wdn, tm, H, FFN_loc);
        if (tm <= AS_MAX_BATCH) {
            run_cublaslt_bf16_rank(eng, rk, rk.d_logits_local, rk.d_logits_hidden, rk.d_lm_head, tm, rk.v_local, H);
        }
        if (rk.last_err != 0) {
            fprintf(stderr, "[AlienServe] rank %d: cuBLASLt startup plan validation failed (err=%d, M=%d)\n",
                    r, rk.last_err, tm);
            return false;
        }
    }
    return cudaStreamSynchronize(rk.compute_stream) == cudaSuccess;
}

/* Fills slot s with a race-free B-row greedy decode warmup descriptor (distinct KV write slots). */
static void fill_warmup_desc(AsStepDesc* h, int32_t s, int32_t B) {
    memset(h, 0, sizeof(AsStepDesc));
    h->slot = s;
    h->is_pure_decode = 1;
    h->num_tokens = B;
    h->num_decode_rows = B;
    h->num_logits_rows = B;
    h->max_kv_len = 16;
    h->num_block_deltas = B;
    for (int r = 0; r < B; ++r) {
        int32_t pb = r >> 4;
        int32_t pos = r & 15;
        h->block_deltas[r] = {r, 0, pb};
        h->token_ids[r] = 1;
        h->token_pos[r] = pos;
        h->token_seq_slot[r] = r;
        h->token_prev_out[r] = -1;
        h->decode_seq_slot[r] = r;
        h->decode_kv_len[r] = pos + 1;
        h->logits_tok_idx[r] = r;
        h->sample_temp[r] = 0.0f;
        h->sample_top_p[r] = 1.0f;
        h->sample_top_k[r] = 0;
    }
}

/* Enqueues fn(r) for every rank concurrently from one host thread per rank (rank 0 on the caller).
 * Per-rank whole-model eager enqueues MUST NOT be serialized from a single host thread: once a
 * rank's stream fills the driver's pending-launch queue, cudaLaunchKernel blocks the host while
 * that rank's GPU spins in a collective waiting on a peer whose work has not been enqueued yet. */
template <typename F>
static void as_enqueue_all_ranks_parallel(AsEngine* eng, F&& fn) {
    auto body = [&](int32_t r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) {
            if (rk.last_err == 0) rk.last_err = -21;
            return;
        }
        fn(r);
        if (cudaGetLastError() != cudaSuccess && rk.last_err == 0) rk.last_err = -20;
    };
    if (eng->tp_size == 1) { body(0); return; }
    std::vector<std::thread> workers;
    workers.reserve((size_t)eng->tp_size - 1);
    for (int32_t r = 1; r < eng->tp_size; ++r) workers.emplace_back(body, r);
    body(0);
    for (auto& w : workers) w.join();
}

/* Emits one decode-only TP step body (up to run_lm_head_rank + ev_comm_join) for rank r under `rt`.
 * Greedy argmax or stochastic sampling tail runs immediately after cudaGraphLaunch so both greedy
 * and stochastic decode share the exact same captured body graphs with zero extra capture time/VRAM. */
static int32_t emit_tp_decode_rank(AsEngine* eng, int32_t r, int32_t slot, const AsStepRoute& rt) {
    const int32_t B = rt.B_bucket;
    if (rt.schedule == AS_TP_SCHED_DMA_MB2) {
        execute_tp_forward_mb2_rank(eng, r, slot, B, false);
    } else {
        execute_tp_forward_single_rank(eng, r, slot, B, B, 0, 0, B, rt.schedule, rt.use_host_fused, false);
    }
    return eng->ranks[r].last_err;
}

static int32_t launch_tp_greedy_tail(AsEngine* eng, int32_t slot, int32_t num_logits_rows, int32_t sched) {
    if (num_logits_rows <= 0) return 0;
    const int32_t tp = eng->tp_size;
    const uint64_t timeout_ns = (uint64_t)eng->timeout_ms * 1000000ULL;
    const bool use_local_ab = (sched == AS_TP_SCHED_DMA_SINGLE || sched == AS_TP_SCHED_DMA_MB2);
    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -21;
        AsTpArgmaxCand* abuf_r = rk.h_argmax_buf_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
        AsTpPaddedU64*  aflg_r = rk.h_argmax_flags_dev + ((size_t)slot * tp + r) * AS_MAX_BATCH;
        k_local_argmax_row<<<num_logits_rows, 512, 0, rk.compute_stream>>>(
            abuf_r, aflg_r, rk.d_logits_local, rk.d_desc[slot], rk.d_tp_meta[slot],
            rk.v_off, rk.v_local, use_local_ab ? rk.d_local_abort : nullptr);
    }
    AsRankState& r0 = eng->ranks[0];
    if (cudaSetDevice(r0.dev_id) != cudaSuccess) return -21;
    k_reduce_global_argmax<<<1, 256, 0, r0.compute_stream>>>(
        r0.h_sampled_shared_dev + (size_t)slot * AS_MAX_BATCH,
        r0.d_sampled[slot],
        &r0.h_sampled_flag_dev[slot],
        r0.h_argmax_buf_dev + (size_t)slot * tp * AS_MAX_BATCH,
        r0.h_argmax_flags_dev + (size_t)slot * tp * AS_MAX_BATCH,
        r0.d_desc[slot], r0.d_tp_meta[slot], r0.h_abort_dev, tp, timeout_ns);
    return 0;
}

/* Eagerly loads EVERY kernel of this module on the current device. CUDA 12 defaults to lazy (per-kernel)
 * module loading; loading a never-launched kernel can require a context-wide synchronization, which
 * deadlocks (until the collective timeout -> poison) when another kernel on the same device is
 * spin-waiting on work that the to-be-loaded kernel (or a later stream op) must produce, e.g. the
 * PeerDMA self-test, mb=2 split O/D waits, or HostFused/P2PFused flags. compute-sanitizer instruments
 * kernels at load time and hits the same hazard deterministically. */
static bool as_preload_all_kernels() {
    const void* const kKernels[] = {
        (const void*)k_add_multi_only, (const void*)k_add_multi_rmsnorm, (const void*)k_add_rmsnorm,
        (const void*)k_apply_block_deltas, (const void*)k_awq_build_marlin, (const void*)k_awq_dequant_to_bf16,
        (const void*)k_awq_dequant_to_fp32, (const void*)k_awq_repack, (const void*)k_awq_w4a16_gemv_m1_splitk,
        (const void*)k_bf16_gemv_m1_2row, (const void*)k_bf16_gemv_m1_splitk, (const void*)k_bf16_to_f16_vec,
        (const void*)k_detect_shared_prefix, (const void*)k_embed_tokens, (const void*)k_f16_to_bf16,
        (const void*)k_gather_final_rmsnorm, (const void*)k_gather_final_rmsnorm_ro,
        (const void*)k_gqa_flash_decode_cascade, (const void*)k_gqa_flash_decode_reduce,
        (const void*)k_gqa_flash_decode_splitk, (const void*)k_inc_u32, (const void*)k_local_argmax_row,
        (const void*)k_marlin_splitk_reduce, (const void*)k_paged_flash_prefill_gqa4,
        (const void*)k_paged_flash_prefill_gqa8, (const void*)k_paged_flash_prefill_mma,
        (const void*)k_publish_u64_flag, (const void*)k_qknorm_rope_kv_scatter, (const void*)k_reduce_global_argmax,
        (const void*)k_rmsnorm, (const void*)k_sample_rows, (const void*)k_sample_rows_tp_finite, (const void*)k_selftest_dma_gen,
        (const void*)k_selftest_u64_reader, (const void*)k_selftest_u64_writer, (const void*)k_silu_mul,
        (const void*)k_spin_delay_ns, (const void*)k_splitk_reduce_m1, (const void*)k_tp_ar_add_rmsnorm,
        (const void*)k_tp_embed_tokens, (const void*)k_wait_dma_flag, (const void*)k_zero_bf16_rows,
        (const void*)static_cast<void(*)(__nv_bfloat16*, const __nv_bfloat16*, const uint32_t*, const uint32_t*, int32_t, int32_t)>(k_awq_gemv_m1_lop3<2>), (const void*)static_cast<void(*)(__nv_bfloat16*, const __half*, const uint32_t*, const uint32_t*, int32_t, int32_t)>(k_awq_gemv_m1_lop3<2>), (const void*)k_awq_marlin_v4<1>, (const void*)k_awq_marlin_v4<2>,
        (const void*)k_awq_marlin_v4<3>, (const void*)k_awq_marlin_v4<4>, (const void*)k_bf16_gemv_direct<4>,
        (const void*)k_bf16_gemv_tc<1, 2>, (const void*)k_bf16_gemv_tc<1, 4>, (const void*)k_bf16_gemv_tc<2, 2>,
        (const void*)k_bf16_gemv_m1_fp32<4, 8>,
    };
    for (const void* k : kKernels) {
        cudaFuncAttributes fa{};
        if (cudaFuncGetAttributes(&fa, k) != cudaSuccess) return false;
    }
    return true;
}

/* Process-wide refcounted peer-access registry. Peer access is per-process context state that outlives
 * an engine; the first acquirer enables it (and owns it only if cudaDeviceEnablePeerAccess succeeded,
 * never when a third party had already enabled it), the last releaser of an owned pair disables it.
 * This keeps create -> destroy -> create in one process free of cudaErrorPeerAccessAlreadyEnabled and
 * never tears down peer mappings still used by a concurrently live engine. */
struct AsPeerRef { int32_t refs = 0; bool owned = false; };
static std::mutex g_peer_mu;
static std::map<std::pair<int32_t, int32_t>, AsPeerRef> g_peer_refs;

static bool as_peer_acquire(int32_t dev, int32_t peer) {
    std::lock_guard<std::mutex> lk(g_peer_mu);
    AsPeerRef& e = g_peer_refs[std::make_pair(dev, peer)];
    if (e.refs == 0) {
        if (cudaSetDevice(dev) != cudaSuccess) return false;
        const cudaError_t pe = cudaDeviceEnablePeerAccess(peer, 0);
        if (pe == cudaSuccess) {
            e.owned = true;
        } else if (pe == cudaErrorPeerAccessAlreadyEnabled) {
            (void)cudaGetLastError();
            e.owned = false;
        } else {
            (void)cudaGetLastError();
            return false;
        }
    }
    ++e.refs;
    return true;
}

static void as_peer_release(int32_t dev, int32_t peer) {
    std::lock_guard<std::mutex> lk(g_peer_mu);
    auto it = g_peer_refs.find(std::make_pair(dev, peer));
    if (it == g_peer_refs.end() || it->second.refs <= 0) return;
    if (--it->second.refs == 0) {
        if (it->second.owned && cudaSetDevice(dev) == cudaSuccess) {
            (void)cudaDeviceDisablePeerAccess(peer);
            (void)cudaGetLastError();
        }
        g_peer_refs.erase(it);
    }
}

static int32_t parse_test_env(const char* name, int64_t lo, int64_t hi, int64_t* out) {
    int64_t v = 0;
    int32_t st = as_read_env_i64_strict(name, &v);
    if (st < 0) return -1;
    if (st == 0) { *out = 0; return 0; }
    if (v < lo || v > hi) return -1;
    *out = v;
    return 1;
}


extern "C" int32_t as_engine_get_tp_info(AsEngine* eng, AsTpInfo* out);
static void as_engine_destroy_single_gpu(AsEngine* eng);
static void as_engine_destroy_tp_multi(AsEngine* eng);

static AsEngine* as_engine_create_single_gpu(
    const char* model_dir,
    float       gpu_mem_util,
    int32_t     max_kv_blocks,
    int32_t     enable_graphs,
    AsModelInfo* out_info
) {
    double t0 = now_ms();
    std::string dir(model_dir);

    /* 1. Parse config.json */
    std::ifstream cfg_f(dir + "/config.json");
    if (!cfg_f.is_open()) {
        fprintf(stderr, "[AlienServe] Cannot open %s/config.json\n", model_dir);
        return nullptr;
    }
    std::stringstream ss;
    ss << cfg_f.rdbuf();
    std::string cfg_str = ss.str();
    mini_json::Value cfg;
    if (!mini_json::parse(cfg_str.data(), cfg_str.size(), cfg)) {
        fprintf(stderr, "[AlienServe] Invalid config.json\n");
        return nullptr;
    }

    auto* eng = new AsEngine();
    (void)cudaGetLastError();
    auto fail_create = [&](const char* msg) -> AsEngine* {
        if (msg) fprintf(stderr, "[AlienServe] %s\n", msg);
        (void)cudaGetLastError();
        as_engine_destroy_single_gpu(eng);
        return nullptr;
    };
#define CREATE_CUDA_CHECK(call) do { \
    cudaError_t _e = (call); \
    if (_e != cudaSuccess) { \
        fprintf(stderr, "[AlienServe CUDA ERROR] %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); \
        (void)cudaGetLastError(); \
        as_engine_destroy_single_gpu(eng); return nullptr; \
    } \
} while (0)

    AsModelInfo& inf = eng->info;
    std::string mtype = cfg["model_type"].as_str("");
    if (mtype == "llama") {
        inf.arch = AS_ARCH_LLAMA3;
    } else if (mtype == "qwen3") {
        inf.arch = AS_ARCH_QWEN3;
    } else {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] Unsupported model_type='%s' (expected 'llama' or 'qwen3')\n", mtype.c_str());
        return fail_create(nullptr);
    }
    auto read_i32_checked = [&](const char* key, int64_t def) -> int32_t {
        int64_t v = cfg.has(key) ? cfg[key].as_i64(-1) : def;
        if (v <= 0 || v > INT32_MAX) return -1;
        return (int32_t)v;
    };
    inf.has_qk_norm = (inf.arch == AS_ARCH_QWEN3) ? 1 : 0;
    inf.hidden_size = read_i32_checked("hidden_size", -1);
    inf.intermediate_size = read_i32_checked("intermediate_size", -1);
    inf.num_hidden_layers = read_i32_checked("num_hidden_layers", -1);
    inf.num_attention_heads = read_i32_checked("num_attention_heads", -1);
    inf.num_kv_heads = read_i32_checked("num_key_value_heads", inf.num_attention_heads);
    inf.head_dim = read_i32_checked("head_dim", (inf.num_attention_heads > 0 && inf.hidden_size > 0)
                                                    ? (inf.hidden_size / inf.num_attention_heads) : -1);
    inf.vocab_size = read_i32_checked("vocab_size", -1);
    inf.max_position_emb = read_i32_checked("max_position_embeddings", -1);
    inf.rms_norm_eps = (float)cfg["rms_norm_eps"].as_f64(1e-5);
    inf.rope_theta = (float)cfg["rope_theta"].as_f64(500000.0);

    if (!std::isfinite(gpu_mem_util) || gpu_mem_util <= 0.0f || gpu_mem_util > 1.0f) {
        return fail_create("Invalid gpu_mem_util (must be finite in (0.0, 1.0])");
    }
    if (inf.hidden_size <= 0 || inf.intermediate_size <= 0 || inf.num_hidden_layers <= 0 ||
        inf.num_attention_heads <= 0 || inf.num_kv_heads <= 0 || inf.vocab_size <= 0 ||
        (inf.vocab_size % 8) != 0 ||
        inf.max_position_emb <= 0 ||
        !std::isfinite(inf.rms_norm_eps) || inf.rms_norm_eps <= 0.0f ||
        !std::isfinite(inf.rope_theta) || inf.rope_theta <= 0.0f ||
        inf.head_dim != AS_HEAD_DIM || (inf.num_attention_heads % inf.num_kv_heads) != 0 ||
        (inf.num_attention_heads / inf.num_kv_heads) > 8 ||
        (inf.hidden_size % 128) != 0 || (inf.intermediate_size % 128) != 0) {
        return fail_create("Unsupported model geometry (head_dim=128, gqa<=8, max_pos>0, H/FFN % 128 == 0, V % 8 == 0 required)");
    }
    int64_t q_dim64 = (int64_t)inf.num_attention_heads * AS_HEAD_DIM;
    int64_t kv_dim64 = (int64_t)inf.num_kv_heads * AS_HEAD_DIM;
    if (q_dim64 + 2 * kv_dim64 > INT32_MAX ||
        (int64_t)inf.intermediate_size * 2 > INT32_MAX ||
        (int64_t)inf.hidden_size * 2 > INT32_MAX ||
        (int64_t)inf.num_attention_heads + (int64_t)inf.num_kv_heads > 65535 ||
        inf.hidden_size > 134215680 || inf.intermediate_size > 134215680) {
        return fail_create("Unsupported model geometry (dimension exceeds int32 or CUDA grid limits)");
    }

    /* Parse scalar or array eos_token_id from config.json AND generation_config.json */
    for (int i = 0; i < 4; ++i) inf.eos_ids[i] = -1;
    auto add_eos = [&](int64_t eid) {
        if (eid < 0 || eid >= (int64_t)inf.vocab_size) return;
        int32_t eid32 = (int32_t)eid;
        for (int i = 0; i < inf.num_eos_ids; ++i) if (inf.eos_ids[i] == eid32) return;
        if (inf.num_eos_ids < 4) inf.eos_ids[inf.num_eos_ids++] = eid32;
    };
    auto parse_eos_field = [&](const mini_json::Value& eos_v) {
        if (eos_v.type == mini_json::Value::J_NUM) add_eos(eos_v.as_i64(-1));
        else if (eos_v.type == mini_json::Value::J_ARR) {
            for (const auto& e : eos_v.arr) add_eos(e.as_i64(-1));
        }
    };
    parse_eos_field(cfg["eos_token_id"]);
    {
        std::ifstream gcfg_f(dir + "/generation_config.json");
        if (gcfg_f.is_open()) {
            std::stringstream gss; gss << gcfg_f.rdbuf();
            std::string gstr = gss.str();
            mini_json::Value gcfg;
            if (mini_json::parse(gstr.data(), gstr.size(), gcfg) && gcfg.type == mini_json::Value::J_OBJ) {
                parse_eos_field(gcfg["eos_token_id"]);
            }
        }
    }
    if (inf.arch == AS_ARCH_LLAMA3 && inf.num_eos_ids == 1 && inf.eos_ids[0] == 128009) {
        add_eos(128001); add_eos(128008);
    }

    /* Strict fail-closed quantization contract check (no missing/mistyped defaults!) */
    inf.quant_mode = AS_QUANT_BF16;
    if (cfg.has("quantization_config") && cfg["quantization_config"].type == mini_json::Value::J_OBJ) {
        const auto& qc = cfg["quantization_config"];
        std::string qm = qc["quant_method"].as_str("");
        int64_t bits = qc["bits"].as_i64(0);
        int64_t gs = qc["group_size"].as_i64(0);
        std::string ver = qc["version"].as_str("");
        bool has_zp = (qc.has("zero_point") && qc["zero_point"].type == mini_json::Value::J_BOOL);
        bool zp = has_zp ? qc["zero_point"].b : false;
        if (qm != "awq" || bits != 4 || gs != 128 || ver != "gemm" || !has_zp || !zp) {
            fprintf(stderr, "[AlienServe FAIL-CLOSED] Unsupported quant config: method=%s bits=%lld gs=%lld ver=%s zp=%d\n",
                    qm.c_str(), (long long)bits, (long long)gs, ver.c_str(), (int)zp);
            return fail_create(nullptr);
        }
        inf.quant_mode = AS_QUANT_AWQ_INT4;
    }

    /* 2. Init CUDA stream, max SMEM carveout (3x-4x occupancy on Ampere/Hopper), & cuBLASLt */
    cudaFuncSetAttribute(k_gqa_flash_decode_cascade, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_gqa_flash_decode_splitk, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_gqa_flash_decode_fused4w, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_paged_flash_prefill_gqa4, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v4<1>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v4<2>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v4<3>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v4<4>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v4_4blk, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_outer128<1>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_outer128<2>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_outer128_bn64<1>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_outer128_bn64<2>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_outer128_bn64<3>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v7_bn64<2>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v7_bn64<3>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    cudaFuncSetAttribute(k_awq_marlin_v7_bn64<4>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
    CREATE_CUDA_CHECK(cudaStreamCreateWithFlags(&eng->stream, cudaStreamNonBlocking));
    if (cublasLtCreate(&eng->lt_handle) != CUBLAS_STATUS_SUCCESS) return fail_create("cublasLtCreate failed");
    CREATE_CUDA_CHECK(cudaMalloc(&eng->lt_workspace, eng->lt_workspace_bytes));

    /* 3. Compute exact IEEE FP32 RoPE inv_freq (with Llama-3.1 scaling if present) */
    float h_inv_freq[AS_HEAD_DIM / 2];
    bool has_llama3_rope = false;
    double rf_factor = 8.0, rf_low = 1.0, rf_high = 4.0, rf_orig = 8192.0;
    if (cfg.has("rope_scaling") && cfg["rope_scaling"].type == mini_json::Value::J_OBJ) {
        const auto& rs = cfg["rope_scaling"];
        if (rs["rope_type"].as_str() == "llama3") {
            has_llama3_rope = true;
            rf_factor = rs["factor"].as_f64(8.0);
            rf_low    = rs["low_freq_factor"].as_f64(1.0);
            rf_high   = rs["high_freq_factor"].as_f64(4.0);
            rf_orig   = rs["original_max_position_embeddings"].as_f64(8192.0);
            if (!std::isfinite(rf_factor) || !std::isfinite(rf_low) ||
                !std::isfinite(rf_high) || !std::isfinite(rf_orig) ||
                rf_factor <= 0.0 || rf_low <= 0.0 || rf_high <= rf_low || rf_orig <= 0.0) {
                return fail_create("Invalid llama3 rope_scaling parameters");
            }
        }
    }
    const double pi2 = 6.283185307179586476925286766559;
    for (int i = 0; i < AS_HEAD_DIM / 2; ++i) {
        double freq = 1.0 / pow((double)inf.rope_theta, (2.0 * i) / (double)AS_HEAD_DIM);
        if (has_llama3_rope) {
            double wavelen = pi2 / freq;
            double low_w = rf_orig / rf_low;
            double high_w = rf_orig / rf_high;
            if (wavelen > low_w) {
                freq = freq / rf_factor;
            } else if (wavelen >= high_w) {
                double smooth = (rf_orig / wavelen - rf_low) / (rf_high - rf_low);
                freq = (1.0 - smooth) * (freq / rf_factor) + smooth * freq;
            }
        }
        h_inv_freq[i] = (float)freq;
    }
    CREATE_CUDA_CHECK(cudaMalloc(&eng->d_inv_freq, sizeof(h_inv_freq)));
    CREATE_CUDA_CHECK(cudaMemcpyAsync(eng->d_inv_freq, h_inv_freq, sizeof(h_inv_freq), cudaMemcpyHostToDevice, eng->stream));

    /* 4. Open safetensors shards & upload weights */
    SafetensorsRepo repo;
    if (!repo.open_dir(dir)) return fail_create("Failed to mmap/validate safetensors");

    int32_t H = inf.hidden_size;
    int32_t FFN = inf.intermediate_size;
    int32_t Q = inf.num_attention_heads;
    int32_t KV = inf.num_kv_heads;
    int32_t V = inf.vocab_size;
    int32_t Q_dim = Q * AS_HEAD_DIM;
    int32_t KV_dim = KV * AS_HEAD_DIM;
    int32_t QKV_N = Q_dim + 2 * KV_dim;
    int32_t FFN2 = 2 * FFN;
    int32_t H2 = 2 * H;

    int64_t wbytes = 0;
    CREATE_CUDA_CHECK(cudaMalloc(&eng->d_embed, (size_t)V * H * 2)); wbytes += (int64_t)V * H2;
    CREATE_CUDA_CHECK(cudaMalloc(&eng->d_norm, (size_t)H2));         wbytes += (int64_t)H2;
    CREATE_CUDA_CHECK(cudaMalloc(&eng->d_lm_head, (size_t)V * H2));  wbytes += (int64_t)V * H2;

    if (!upload_as_bf16(repo.find("model.embed_tokens.weight"), eng->d_embed, (size_t)V * H, eng->stream) ||
        !upload_as_bf16(repo.find("model.norm.weight"), eng->d_norm, (size_t)H, eng->stream)) {
        return fail_create("Failed to upload embed/norm");
    }
    const TensorView* lm_tv = repo.find("lm_head.weight");
    if (!lm_tv) lm_tv = repo.find("model.embed_tokens.weight");
    if (!upload_as_bf16(lm_tv, eng->d_lm_head, (size_t)V * H, eng->stream)) {
        return fail_create("Failed to upload lm_head");
    }

    eng->layers.resize(inf.num_hidden_layers);
    for (int32_t L = 0; L < inf.num_hidden_layers; ++L) {
        LayerWeights& lw = eng->layers[L];
        std::string p = "model.layers." + std::to_string(L);

        CREATE_CUDA_CHECK(cudaMalloc(&lw.input_ln, (size_t)H * 2)); wbytes += H * 2;
        CREATE_CUDA_CHECK(cudaMalloc(&lw.post_attn_ln, (size_t)H * 2)); wbytes += H * 2;
        if (!upload_as_bf16(repo.find(p + ".input_layernorm.weight"), lw.input_ln, H, eng->stream) ||
            !upload_as_bf16(repo.find(p + ".post_attention_layernorm.weight"), lw.post_attn_ln, H, eng->stream)) {
            return fail_create("Failed to upload layer norms");
        }
        if (inf.has_qk_norm) {
            CREATE_CUDA_CHECK(cudaMalloc(&lw.q_norm, AS_HEAD_DIM * 2)); wbytes += AS_HEAD_DIM * 2;
            CREATE_CUDA_CHECK(cudaMalloc(&lw.k_norm, AS_HEAD_DIM * 2)); wbytes += AS_HEAD_DIM * 2;
            if (!upload_as_bf16(repo.find(p + ".self_attn.q_norm.weight"), lw.q_norm, AS_HEAD_DIM, eng->stream) ||
                !upload_as_bf16(repo.find(p + ".self_attn.k_norm.weight"), lw.k_norm, AS_HEAD_DIM, eng->stream)) {
                return fail_create("Failed to upload QK norms");
            }
        }

        if (inf.quant_mode == AS_QUANT_BF16) {
            CREATE_CUDA_CHECK(cudaMalloc(&lw.w_qkv, (size_t)QKV_N * H * 2));     wbytes += (int64_t)QKV_N * H * 2;
            CREATE_CUDA_CHECK(cudaMalloc(&lw.w_o, (size_t)H * Q_dim * 2));       wbytes += (int64_t)H * Q_dim * 2;
            CREATE_CUDA_CHECK(cudaMalloc(&lw.w_gate_up, (size_t)2 * FFN * H * 2)); wbytes += (int64_t)2 * FFN * H * 2;
            CREATE_CUDA_CHECK(cudaMalloc(&lw.w_down, (size_t)H * FFN * 2));      wbytes += (int64_t)H * FFN * 2;

            if (!upload_as_bf16(repo.find(p + ".self_attn.q_proj.weight"), lw.w_qkv, (size_t)Q_dim * H, eng->stream) ||
                !upload_as_bf16(repo.find(p + ".self_attn.k_proj.weight"), lw.w_qkv + (size_t)Q_dim * H, (size_t)KV_dim * H, eng->stream) ||
                !upload_as_bf16(repo.find(p + ".self_attn.v_proj.weight"), lw.w_qkv + (size_t)(Q_dim + KV_dim) * H, (size_t)KV_dim * H, eng->stream) ||
                !upload_as_bf16(repo.find(p + ".self_attn.o_proj.weight"), lw.w_o, (size_t)H * Q_dim, eng->stream) ||
                !upload_as_bf16(repo.find(p + ".mlp.gate_proj.weight"), lw.w_gate_up, (size_t)FFN * H, eng->stream) ||
                !upload_as_bf16(repo.find(p + ".mlp.up_proj.weight"), lw.w_gate_up + (size_t)FFN * H, (size_t)FFN * H, eng->stream) ||
                !upload_as_bf16(repo.find(p + ".mlp.down_proj.weight"), lw.w_down, (size_t)H * FFN, eng->stream)) {
                return fail_create("Failed to upload BF16 layer weights");
            }
        } else {
            if (!alloc_awq_matrix(lw.awq_qkv, QKV_N, H, wbytes) ||
                !alloc_awq_matrix(lw.awq_o, H, Q_dim, wbytes) ||
                !alloc_awq_matrix(lw.awq_gate_up, 2 * FFN, H, wbytes) ||
                !alloc_awq_matrix(lw.awq_down, H, FFN, wbytes)) {
                return fail_create("OOM allocating AWQ weights");
            }
            size_t h_k8 = (size_t)H / 8;
            size_t h_g  = (size_t)H / 128;
            if (!load_and_repack_awq_part(repo, p + ".self_attn.q_proj", lw.awq_qkv.qw, lw.awq_qkv.scales, lw.awq_qkv.zeros, Q_dim, H, eng->stream) ||
                !load_and_repack_awq_part(repo, p + ".self_attn.k_proj", lw.awq_qkv.qw + Q_dim * h_k8, lw.awq_qkv.scales + Q_dim * h_g, lw.awq_qkv.zeros + Q_dim * h_g, KV_dim, H, eng->stream) ||
                !load_and_repack_awq_part(repo, p + ".self_attn.v_proj", lw.awq_qkv.qw + (Q_dim + KV_dim) * h_k8, lw.awq_qkv.scales + (Q_dim + KV_dim) * h_g, lw.awq_qkv.zeros + (Q_dim + KV_dim) * h_g, KV_dim, H, eng->stream) ||
                !load_and_repack_awq_part(repo, p + ".self_attn.o_proj", lw.awq_o.qw, lw.awq_o.scales, lw.awq_o.zeros, H, Q_dim, eng->stream) ||
                !load_and_repack_awq_part(repo, p + ".mlp.gate_proj", lw.awq_gate_up.qw, lw.awq_gate_up.scales, lw.awq_gate_up.zeros, FFN, H, eng->stream) ||
                !load_and_repack_awq_part(repo, p + ".mlp.up_proj", lw.awq_gate_up.qw + FFN * h_k8, lw.awq_gate_up.scales + FFN * h_g, lw.awq_gate_up.zeros + FFN * h_g, FFN, H, eng->stream) ||
                !load_and_repack_awq_part(repo, p + ".mlp.down_proj", lw.awq_down.qw, lw.awq_down.scales, lw.awq_down.zeros, H, FFN, eng->stream)) {
                return fail_create("Failed to load/repack AWQ layer weights");
            }
            if (!build_awq_col_view(lw.awq_qkv, eng->stream) ||
                !build_awq_col_view(lw.awq_o, eng->stream) ||
                !build_awq_col_view(lw.awq_gate_up, eng->stream) ||
                !build_awq_col_view(lw.awq_down, eng->stream)) {
                return fail_create("Failed to build AWQ Marlin column views");
            }
        }
    }
    CREATE_CUDA_CHECK(cudaStreamSynchronize(eng->stream));
    inf.weight_bytes = wbytes;
    inf.load_time_ms = now_ms() - t0;

    /* 5. Allocate ALL scratch, descriptor, and graph buffers BEFORE sizing KV pool */
    int64_t sbytes = (int64_t)eng->lt_workspace_bytes;
    auto alloc_s = [&](void** p, size_t n) -> bool {
        if (cudaMalloc(p, n) != cudaSuccess) return false;
        sbytes += (int64_t)n;
        return true;
    };
    size_t max_lin_k = std::max(std::max((size_t)H, (size_t)FFN), (size_t)Q_dim);
    size_t max_lin_n = std::max(std::max((size_t)H, (size_t)V), std::max((size_t)QKV_N, (size_t)2 * FFN));
    size_t max_partial_elems = std::max((size_t)AS_GEMV_MAX_SPLITK * 32 * max_lin_n,
                                        (size_t)8 * AS_MAX_BATCH * max_lin_n);
    if (!alloc_s((void**)&eng->d_block_table, (size_t)AS_MAX_BATCH * AS_MAX_BLOCKS_PER_SEQ * sizeof(int32_t)) ||
        !alloc_s((void**)&eng->d_hidden, (size_t)AS_MAX_TOKENS * H * 2) ||
        !alloc_s((void**)&eng->d_norm_buf, (size_t)AS_MAX_TOKENS * H * 2) ||
        !alloc_s((void**)&eng->d_qkv, (size_t)AS_MAX_TOKENS * QKV_N * 2) ||
        !alloc_s((void**)&eng->d_q, (size_t)AS_MAX_TOKENS * Q_dim * 2) ||
        !alloc_s((void**)&eng->d_attn_out, (size_t)AS_MAX_TOKENS * Q_dim * 2) ||
        !alloc_s((void**)&eng->d_proj_out, (size_t)AS_MAX_TOKENS * H * 2) ||
        !alloc_s((void**)&eng->d_gate_up, (size_t)AS_MAX_TOKENS * FFN2 * 2) ||
        !alloc_s((void**)&eng->d_mlp_act, (size_t)AS_MAX_TOKENS * FFN * 2) ||
        !alloc_s((void**)&eng->d_x_f16, (size_t)1024 * max_lin_k * sizeof(__half)) ||
        !alloc_s((void**)&eng->d_logits_hidden, (size_t)AS_MAX_BATCH * H2) ||
        !alloc_s((void**)&eng->d_logits, (size_t)AS_MAX_BATCH * V * 2) ||
        !alloc_s((void**)&eng->d_gemv_partial, max_partial_elems * sizeof(float)) ||
        !alloc_s((void**)&eng->d_dec_o, (size_t)AS_MAX_BATCH * Q * AS_DECODE_SPLITS * AS_HEAD_DIM * sizeof(float)) ||
        !alloc_s((void**)&eng->d_dec_m, (size_t)AS_MAX_BATCH * Q * AS_DECODE_SPLITS * sizeof(float)) ||
        !alloc_s((void**)&eng->d_dec_l, (size_t)AS_MAX_BATCH * Q * AS_DECODE_SPLITS * sizeof(float)) ||
        !alloc_s((void**)&eng->d_shared_blks, sizeof(int32_t)) ||
        !alloc_s((void**)&eng->d_fsm_schema_id, AS_MAX_BATCH * sizeof(int32_t)) ||
        !alloc_s((void**)&eng->d_fsm_state, AS_MAX_BATCH * sizeof(int32_t))) {
        return fail_create("OOM allocating scratch buffers");
    }
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_norm_buf, 0, (size_t)AS_MAX_TOKENS * H * 2, eng->stream));
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_attn_out, 0, (size_t)AS_MAX_TOKENS * Q_dim * 2, eng->stream));
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_mlp_act, 0, (size_t)AS_MAX_TOKENS * FFN * 2, eng->stream));
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_logits_hidden, 0, (size_t)AS_MAX_BATCH * H2, eng->stream));
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_x_f16, 0, (size_t)1024 * max_lin_k * sizeof(__half), eng->stream));
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_fsm_schema_id, 0xFF, AS_MAX_BATCH * sizeof(int32_t), eng->stream));
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_fsm_state, 0xFF, AS_MAX_BATCH * sizeof(int32_t), eng->stream));
    for (int s = 0; s < AS_PIPELINE_SLOTS; ++s)
        for (int b = 0; b < AS_MAX_BATCH; ++b) eng->h_fsm_bind_pos[s][b] = -1;
    if (!eng->fsm.init(dir, V, inf.eos_ids, inf.num_eos_ids)) {
        fprintf(stderr, "[AlienServe WARN] AlienFSM vocab trie init skipped (tokenizer.json missing/unparsed)\n");
    }
    if (inf.quant_mode == AS_QUANT_AWQ_INT4) {
        size_t max_w = std::max(
            std::max((size_t)2 * FFN * H, (size_t)H * FFN),
            std::max((size_t)QKV_N * H, (size_t)H * Q_dim));
        if (!alloc_s((void**)&eng->d_awq_dequant, max_w * 2)) return fail_create("OOM allocating AWQ dequant scratch");
        CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_awq_dequant, 0, max_w * 2, eng->stream));
    }
    for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
        CREATE_CUDA_CHECK(cudaHostAlloc(&eng->h_desc[s], sizeof(AsStepDesc), cudaHostAllocDefault));
        CREATE_CUDA_CHECK(cudaHostAlloc(&eng->h_res[s], sizeof(AsStepResult), cudaHostAllocDefault));
        if (!alloc_s((void**)&eng->d_desc[s], sizeof(AsStepDesc)) ||
            !alloc_s((void**)&eng->d_sampled[s], AS_MAX_BATCH * sizeof(int32_t)) ||
            !alloc_s((void**)&eng->d_spec_out[s], (AS_SPEC_MAX_K + 2) * sizeof(int32_t))) {
            return fail_create("OOM allocating step descriptors");
        }
        CREATE_CUDA_CHECK(cudaEventCreateWithFlags(&eng->ev_done[s], cudaEventDisableTiming));
        memset(eng->h_desc[s], 0, sizeof(AsStepDesc));
        memset(eng->h_res[s], 0, sizeof(AsStepResult));
    }
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_block_table, 0, (size_t)AS_MAX_BATCH * AS_MAX_BLOCKS_PER_SEQ * sizeof(int32_t), eng->stream));
    inf.scratch_bytes = sbytes;

    /* 6. Size Paged KV Pool from remaining free GPU memory and zero-initialize on compute stream */
    size_t free_mem = 0, total_mem = 0;
    CREATE_CUDA_CHECK(cudaMemGetInfo(&free_mem, &total_mem));
    size_t reserve = (size_t)((1.0 - (double)gpu_mem_util) * (double)total_mem) + (512ULL * 1024 * 1024);
    size_t kv_budget = (free_mem > reserve) ? (free_mem - reserve) : 0;
    size_t kv_unit = (size_t)KV * 2 * AS_BLOCK_SIZE * AS_HEAD_DIM * 2;
    if (kv_unit == 0 || (size_t)inf.num_hidden_layers > SIZE_MAX / kv_unit) {
        return fail_create("KV block size overflow");
    }
    size_t bytes_per_block = (size_t)inf.num_hidden_layers * kv_unit;
    size_t raw_blocks = kv_budget / bytes_per_block;
    size_t max_safe_blocks = (size_t)(INT32_MAX / AS_BLOCK_SIZE);
    if (raw_blocks > max_safe_blocks) raw_blocks = max_safe_blocks;
    int32_t n_blocks = (int32_t)raw_blocks;
    if (max_kv_blocks < 0) {
        return fail_create("Invalid negative max_kv_blocks");
    }
    if (max_kv_blocks > 0 && n_blocks > max_kv_blocks) n_blocks = max_kv_blocks;
    if (n_blocks < 64) {
        fprintf(stderr, "[AlienServe] Insufficient GPU memory for KV pool (free=%zu, bpb=%zu)\n", free_mem, bytes_per_block);
        return fail_create(nullptr);
    }
    CREATE_CUDA_CHECK(cudaMalloc(&eng->d_kv_cache, (size_t)n_blocks * bytes_per_block));
    CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_kv_cache, 0, (size_t)n_blocks * bytes_per_block, eng->stream));
    CREATE_CUDA_CHECK(cudaStreamSynchronize(eng->stream));
    inf.num_kv_blocks = n_blocks;
    inf.kv_capacity_tokens = n_blocks * AS_BLOCK_SIZE;
    inf.kv_cache_bytes = (int64_t)n_blocks * (int64_t)bytes_per_block;

    /* Fail-closed GPU compute architecture detection (800=Ampere, 900=Hopper) + Hopper >48KB dynamic SMEM */
#ifdef AS_MOCK_CUDA_RUNTIME_H
    eng->cuda_arch = 800;
#else
    {
        int32_t h_arch = 0;
        k_awq_detect_arch<<<1, 1, 0, eng->stream>>>(eng->d_shared_blks);
        CREATE_CUDA_CHECK(cudaGetLastError());
        CREATE_CUDA_CHECK(cudaMemcpyAsync(&h_arch, eng->d_shared_blks, sizeof(int32_t), cudaMemcpyDeviceToHost, eng->stream));
        CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_shared_blks, 0, sizeof(int32_t), eng->stream));
        CREATE_CUDA_CHECK(cudaStreamSynchronize(eng->stream));
        if (h_arch < 800) return fail_create("GPU architecture probe failed (requires sm_80 or newer)");
        eng->cuda_arch = h_arch;
        if (eng->cuda_arch >= 900) {
            CREATE_CUDA_CHECK(cudaFuncSetAttribute(k_awq_hopper_wgmma_bn128<128>, cudaFuncAttributeMaxDynamicSharedMemorySize, 65536));
        }
    }
#endif

    /* 7. Pre-tune cuBLASLt GEMM shapes ONCE at startup for BOTH BF16 and AWQ (ZERO runtime stalls!) */
    double tg0 = now_ms();
    eng->startup_tuning = true;
    {
        const __nv_bfloat16* wqkv = (inf.quant_mode == AS_QUANT_BF16) ? eng->layers[0].w_qkv : eng->d_awq_dequant;
        const __nv_bfloat16* wo   = (inf.quant_mode == AS_QUANT_BF16) ? eng->layers[0].w_o : eng->d_awq_dequant;
        const __nv_bfloat16* wgu  = (inf.quant_mode == AS_QUANT_BF16) ? eng->layers[0].w_gate_up : eng->d_awq_dequant;
        const __nv_bfloat16* wdn  = (inf.quant_mode == AS_QUANT_BF16) ? eng->layers[0].w_down : eng->d_awq_dequant;
        /* Pre-populate EVERY reachable M_eff (all 1..32 + every kBuckets entry up to 4096) at startup! */
        static const int32_t kTuneM[] = {
            1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16,
            17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32,
            36, 40, 48, 64, 96, 128, 160, 192, 256, 288, 320, 352, 384, 416, 448, 480,
            512, 544, 576, 608, 640, 672, 704, 736, 768, 800, 832, 896, 960,
            1024, 1088, 1152, 1216, 1280, 1344, 1408, 1472, 1536, 1792, 2048, 2112, 2304, 2560, 3072, 3584, 4096
        };
        for (int32_t tm : kTuneM) {
            run_cublaslt_bf16(eng, eng->d_qkv, eng->d_norm_buf, wqkv, tm, QKV_N, H);
            run_cublaslt_bf16(eng, eng->d_proj_out, eng->d_attn_out, wo, tm, H, Q_dim);
            run_cublaslt_bf16(eng, eng->d_gate_up, eng->d_norm_buf, wgu, tm, 2 * FFN, H);
            run_cublaslt_bf16(eng, eng->d_proj_out, eng->d_mlp_act, wdn, tm, H, FFN);
            if (tm <= AS_MAX_BATCH) {
                run_cublaslt_bf16(eng, eng->d_logits, eng->d_logits_hidden, eng->d_lm_head, tm, V, H);
            }
            if (eng->last_err != 0) return fail_create("cuBLASLt startup plan validation failed");
        }
        CREATE_CUDA_CHECK(cudaStreamSynchronize(eng->stream));
    }
    eng->startup_tuning = false;
    /* Capture Decode CUDA Graphs for all buckets & both pipeline slots (race-free distinct KV slots!) */
    eng->graphs_enabled = (enable_graphs != 0);
    if (eng->graphs_enabled) {
        for (int bi = 0; bi < kNumGraphBuckets; ++bi) {
            int32_t B = kGraphBuckets[bi];
            int32_t min_live = (bi == 0) ? 1 : (kGraphBuckets[bi - 1] + 1);
            bool graph_fused4w = should_use_fused4w(eng->cuda_arch, KV, min_live, 0);
            for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
                memset(eng->h_desc[s], 0, sizeof(AsStepDesc));
                eng->h_desc[s]->slot = s;
                eng->h_desc[s]->is_pure_decode = 1;
                eng->h_desc[s]->num_tokens = B;
                eng->h_desc[s]->num_decode_rows = B;
                eng->h_desc[s]->num_logits_rows = B;
                eng->h_desc[s]->max_kv_len = 16;
                eng->h_desc[s]->num_block_deltas = B;
                for (int r = 0; r < B; ++r) {
                    /* Every warmup row maps logical block 0 to a distinct physical block (r & 63)
                     * and distinct slot (r & 15) so NO two rows ever race on the same KV address! */
                    int32_t pb = r >> 4; /* 0..15 (< 64 guaranteed) */
                    int32_t pos = r & 15;
                    eng->h_desc[s]->block_deltas[r] = {r, 0, pb};
                    eng->h_desc[s]->token_ids[r] = 1;
                    eng->h_desc[s]->token_pos[r] = pos;
                    eng->h_desc[s]->token_seq_slot[r] = r;
                    eng->h_desc[s]->token_prev_out[r] = -1;
                    eng->h_desc[s]->decode_seq_slot[r] = r;
                    eng->h_desc[s]->decode_kv_len[r] = pos + 1;
                    eng->h_desc[s]->logits_tok_idx[r] = r;
                    eng->h_desc[s]->sample_temp[r] = 0.0f;
                    eng->h_desc[s]->sample_top_p[r] = 1.0f;
                }
                CREATE_CUDA_CHECK(cudaMemcpyAsync(eng->d_desc[s], eng->h_desc[s], sizeof(AsStepDesc), cudaMemcpyHostToDevice, eng->stream));
                if (s == 0) {
                    execute_forward_pass(eng, s, B, B, 0, 0, B, false, graph_fused4w);
                    CREATE_CUDA_CHECK(cudaStreamSynchronize(eng->stream));
                }
                cudaGraph_t graph = nullptr;
                CREATE_CUDA_CHECK(cudaStreamBeginCapture(eng->stream, cudaStreamCaptureModeThreadLocal));
                execute_forward_pass(eng, s, B, B, 0, 0, B, false, graph_fused4w);
                CREATE_CUDA_CHECK(cudaStreamEndCapture(eng->stream, &graph));
                cudaError_t inst_e = cudaGraphInstantiate(&eng->decode_graphs[bi][s], graph, nullptr, nullptr, 0);
                cudaGraphDestroy(graph);
                CREATE_CUDA_CHECK(inst_e);
                if (B >= 16) {
                    cudaGraph_t cgraph = nullptr;
                    CREATE_CUDA_CHECK(cudaStreamBeginCapture(eng->stream, cudaStreamCaptureModeThreadLocal));
                    execute_forward_pass(eng, s, B, B, 0, 0, B, true, false);
                    CREATE_CUDA_CHECK(cudaStreamEndCapture(eng->stream, &cgraph));
                    cudaError_t cinst_e = cudaGraphInstantiate(&eng->decode_graphs_cascade[bi][s], cgraph, nullptr, nullptr, 0);
                    cudaGraphDestroy(cgraph);
                    CREATE_CUDA_CHECK(cinst_e);
                }
            }
        }
        /* Capture In-Graph Speculative Verification CUDA Graphs for K = 1..AS_SPEC_MAX_K (T = K + 1 tokens)! */
        for (int k = 1; k <= AS_SPEC_MAX_K; ++k) {
            int32_t T = k + 1;
            for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
                memset(eng->h_desc[s], 0, sizeof(AsStepDesc));
                eng->h_desc[s]->slot = s;
                eng->h_desc[s]->is_pure_decode = 0;
                eng->h_desc[s]->num_tokens = T;
                eng->h_desc[s]->num_decode_rows = 0;
                eng->h_desc[s]->num_prefill_seqs = 1;
                eng->h_desc[s]->num_logits_rows = T;
                eng->h_desc[s]->num_block_deltas = 1;
                eng->h_desc[s]->spec_k = k;
                eng->h_desc[s]->block_deltas[0] = {0, 0, 0};
                eng->h_desc[s]->prefill_seq_slot[0] = 0;
                eng->h_desc[s]->prefill_tok_off[0] = 0;
                eng->h_desc[s]->prefill_tok_len[0] = T;
                eng->h_desc[s]->prefill_kv_len[0] = T;
                for (int j = 0; j < T; ++j) {
                    eng->h_desc[s]->token_ids[j] = 1;
                    eng->h_desc[s]->token_pos[j] = j;
                    eng->h_desc[s]->token_seq_slot[j] = 0;
                    eng->h_desc[s]->token_prev_out[j] = -1;
                    eng->h_desc[s]->logits_tok_idx[j] = j;
                    eng->h_desc[s]->sample_temp[j] = 0.0f;
                    eng->h_desc[s]->sample_top_p[j] = 1.0f;
                }
                for (int j = 0; j < k; ++j) {
                    eng->h_desc[s]->spec_draft_tokens[j] = 1;
                    eng->h_desc[s]->spec_draft_probs[j] = 1.0f;
                }
                CREATE_CUDA_CHECK(cudaMemcpyAsync(eng->d_desc[s], eng->h_desc[s], sizeof(AsStepDesc), cudaMemcpyHostToDevice, eng->stream));
                if (s == 0) {
                    execute_forward_pass(eng, s, T, 0, 1, T, T, false);
                    CREATE_CUDA_CHECK(cudaStreamSynchronize(eng->stream));
                }
                cudaGraph_t sgraph = nullptr;
                CREATE_CUDA_CHECK(cudaStreamBeginCapture(eng->stream, cudaStreamCaptureModeThreadLocal));
                execute_forward_pass(eng, s, T, 0, 1, T, T, false);
                CREATE_CUDA_CHECK(cudaStreamEndCapture(eng->stream, &sgraph));
                cudaError_t sinst_e = cudaGraphInstantiate(&eng->spec_verify_graphs[k - 1][s], sgraph, nullptr, nullptr, 0);
                cudaGraphDestroy(sgraph);
                CREATE_CUDA_CHECK(sinst_e);
            }
        }
        /* Re-zero block table & full KV cache across ALL layers on compute stream after capture */
        CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_block_table, 0, (size_t)AS_MAX_BATCH * AS_MAX_BLOCKS_PER_SEQ * sizeof(int32_t), eng->stream));
        CREATE_CUDA_CHECK(cudaMemsetAsync(eng->d_kv_cache, 0, (size_t)n_blocks * bytes_per_block, eng->stream));
        CREATE_CUDA_CHECK(cudaStreamSynchronize(eng->stream));
    }
#undef CREATE_CUDA_CHECK
    inf.graph_capture_ms = now_ms() - tg0;
    eng->use_tp_engine = false;
    eng->tp_strict_mode = false;
    eng->tp_size = 1;
    eng->tp_cfg.struct_size = (uint32_t)sizeof(AsTpConfig);
    eng->tp_cfg.abi_version = AS_TP_ABI_VERSION;
    eng->tp_cfg.tp_size = 1;
    eng->tp_cfg.transport_mode = AS_TP_TRANSPORT_AUTO;
    eng->tp_cfg.enable_mb_overlap = 0;
    eng->tp_cfg.num_device_ids = 1;
    eng->tp_cfg.device_ids[0] = 0;
    eng->active_small_transport = AS_TP_TRANSPORT_AUTO;
    eng->tp_graph_mode = eng->graphs_enabled ? AS_TP_GRAPH_FUSED_PER_RANK : AS_TP_GRAPH_NONE;
    eng->ranks[0].dev_id = 0;
    eng->ranks[0].weight_bytes = inf.weight_bytes;
    eng->ranks[0].kv_cache_bytes = inf.kv_cache_bytes;
    eng->ranks[0].scratch_bytes = inf.scratch_bytes;
    if (out_info) *out_info = inf;
    return eng;
}

static void as_engine_destroy_single_gpu(AsEngine* eng) {
    if (!eng) return;
    if (eng->stream) cudaStreamSynchronize(eng->stream);
    for (int bi = 0; bi < kNumGraphBuckets; ++bi) {
        for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
            if (eng->decode_graphs[bi][s]) cudaGraphExecDestroy(eng->decode_graphs[bi][s]);
            if (eng->decode_graphs_cascade[bi][s]) cudaGraphExecDestroy(eng->decode_graphs_cascade[bi][s]);
        }
    }
    for (int k = 0; k < AS_SPEC_MAX_K; ++k) {
        for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
            if (eng->spec_verify_graphs[k][s]) cudaGraphExecDestroy(eng->spec_verify_graphs[k][s]);
        }
    }
    for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
        if (eng->ev_done[s]) cudaEventDestroy(eng->ev_done[s]);
        if (eng->h_desc[s]) cudaFreeHost(eng->h_desc[s]);
        if (eng->h_res[s]) cudaFreeHost(eng->h_res[s]);
        if (eng->d_desc[s]) cudaFree(eng->d_desc[s]);
        if (eng->d_sampled[s]) cudaFree(eng->d_sampled[s]);
        if (eng->d_spec_out[s]) cudaFree(eng->d_spec_out[s]);
    }
    cudaFree(eng->d_kv_cache);
    cudaFree(eng->d_block_table);
    cudaFree(eng->d_hidden);
    cudaFree(eng->d_norm_buf);
    cudaFree(eng->d_qkv);
    cudaFree(eng->d_q);
    cudaFree(eng->d_attn_out);
    cudaFree(eng->d_proj_out);
    cudaFree(eng->d_gate_up);
    cudaFree(eng->d_mlp_act);
    cudaFree(eng->d_logits_hidden);
    cudaFree(eng->d_logits);
    cudaFree(eng->d_awq_dequant);
    cudaFree(eng->d_x_f16);
    cudaFree(eng->d_gemv_partial);
    cudaFree(eng->d_dec_o);
    cudaFree(eng->d_dec_m);
    cudaFree(eng->d_dec_l);
    cudaFree(eng->d_shared_blks);
    cudaFree(eng->d_fsm_schema_id);
    cudaFree(eng->d_fsm_state);
    eng->fsm.destroy();
    cudaFree(eng->d_embed);
    cudaFree(eng->d_norm);
    cudaFree(eng->d_lm_head);
    cudaFree(eng->d_inv_freq);
    for (auto& lw : eng->layers) {
        cudaFree(lw.input_ln);
        cudaFree(lw.post_attn_ln);
        cudaFree(lw.q_norm);
        cudaFree(lw.k_norm);
        cudaFree(lw.w_qkv);
        cudaFree(lw.w_o);
        cudaFree(lw.w_gate_up);
        cudaFree(lw.w_down);
        cudaFree(lw.awq_qkv.qw); cudaFree(lw.awq_qkv.qw_marlin); cudaFree(lw.awq_qkv.scales); cudaFree(lw.awq_qkv.zeros); cudaFree(lw.awq_qkv.sz_col); cudaFree(lw.awq_qkv.sz_row);
        cudaFree(lw.awq_o.qw);   cudaFree(lw.awq_o.qw_marlin);   cudaFree(lw.awq_o.scales);   cudaFree(lw.awq_o.zeros);   cudaFree(lw.awq_o.sz_col);   cudaFree(lw.awq_o.sz_row);
        cudaFree(lw.awq_gate_up.qw); cudaFree(lw.awq_gate_up.qw_marlin); cudaFree(lw.awq_gate_up.scales); cudaFree(lw.awq_gate_up.zeros); cudaFree(lw.awq_gate_up.sz_col); cudaFree(lw.awq_gate_up.sz_row);
        cudaFree(lw.awq_down.qw);    cudaFree(lw.awq_down.qw_marlin);    cudaFree(lw.awq_down.scales);    cudaFree(lw.awq_down.zeros);    cudaFree(lw.awq_down.sz_col);    cudaFree(lw.awq_down.sz_row);
    }
    for (auto& kv : eng->lt_cache) {
        if (kv.second.op_desc) cublasLtMatmulDescDestroy(kv.second.op_desc);
        if (kv.second.a_desc) cublasLtMatrixLayoutDestroy(kv.second.a_desc);
        if (kv.second.b_desc) cublasLtMatrixLayoutDestroy(kv.second.b_desc);
        if (kv.second.c_desc) cublasLtMatrixLayoutDestroy(kv.second.c_desc);
    }
    cudaFree(eng->lt_workspace);
    if (eng->lt_handle) cublasLtDestroy(eng->lt_handle);
    if (eng->stream) cudaStreamDestroy(eng->stream);
    delete eng;
}


static int32_t as_engine_launch_step_single_gpu(AsEngine* eng, int32_t slot) {
    if (!eng || (unsigned)slot >= AS_PIPELINE_SLOTS) return -1;
    if (eng->slot_bad[slot]) return -16;
    AsStepDesc* h = eng->h_desc[slot];
    h->slot = slot;
    /* Complete ABI bounds validation BEFORE touching GPU! */
    const int32_t max_pos = std::min(eng->info.max_position_emb, AS_MAX_BLOCKS_PER_SEQ * AS_BLOCK_SIZE);
    if (h->num_tokens <= 0 || h->num_tokens > AS_MAX_TOKENS) return -2;
    if (h->num_decode_rows < 0 || h->num_decode_rows > AS_MAX_BATCH || h->num_decode_rows > h->num_tokens) return -3;
    if (h->num_prefill_seqs < 0 || h->num_prefill_seqs > AS_MAX_BATCH) return -4;
    if (h->num_logits_rows < 0 || h->num_logits_rows > AS_MAX_BATCH) return -5;
    if (h->num_block_deltas < 0 || h->num_block_deltas > AS_MAX_BLOCK_DELTAS) return -6;
    if (h->num_fsm_binds < 0 || h->num_fsm_binds > AS_MAX_BATCH) return -6;
    uint8_t eff_fsm_bound[AS_MAX_BATCH];
    memcpy(eff_fsm_bound, eng->h_fsm_bound, sizeof(eff_fsm_bound));
    for (int i = 0; i < h->num_fsm_binds; ++i) {
        const AsFsmBind& fb = h->fsm_binds[i];
        if ((unsigned)fb.seq_slot >= AS_MAX_BATCH) return -6;
        if (fb.schema_id < -1 || fb.schema_id >= AS_FSM_MAX_SCHEMAS) return -6;
        if (fb.schema_id >= 0) {
            std::lock_guard<std::mutex> lk(eng->fsm.mu);
            if (!eng->fsm.slots[fb.schema_id].valid) return -6;
            eff_fsm_bound[fb.seq_slot] = 1;
        } else {
            eff_fsm_bound[fb.seq_slot] = 0;
        }
    }
    int32_t eff_fsm_count = 0;
    for (int i = 0; i < AS_MAX_BATCH; ++i) eff_fsm_count += eff_fsm_bound[i];
    h->fsm_active = (eff_fsm_count > 0 || h->num_fsm_binds > 0) ? 1 : 0;
    /* Complete speculative descriptor ABI invariants validated BEFORE touching GPU! */
    if (h->spec_k < 0 || h->spec_k > AS_SPEC_MAX_K) return -6;
    if (h->spec_k > 0) {
        if (h->num_tokens != h->spec_k + 1 || h->num_logits_rows != h->spec_k + 1 ||
            h->num_decode_rows != 0 || h->num_prefill_seqs != 1 ||
            h->prefill_tok_off[0] != 0 || h->prefill_tok_len[0] != h->spec_k + 1)
            return -6;
        int32_t spec_ss = h->prefill_seq_slot[0];
        if ((unsigned)spec_ss >= AS_MAX_BATCH || eff_fsm_bound[spec_ss]) return -6;
        for (int i = 0; i < h->num_tokens; ++i) {
            if (h->token_seq_slot[i] != spec_ss) return -6;
            if (h->logits_tok_idx[i] != i) return -6;
            if ((int64_t)h->token_pos[i] != (int64_t)h->token_pos[0] + i) return -6;
            if (h->token_prev_out[i] >= 0) return -6;
            if (h->sample_temp[i] > 1e-5f && (h->sample_top_k[i] > 0 || h->sample_top_p[i] < 0.9999f))
                return -6;
        }
        for (int j = 0; j < h->spec_k; ++j) {
            if ((unsigned)h->spec_draft_tokens[j] >= (unsigned)eng->info.vocab_size) return -6;
            if (h->token_ids[j + 1] != h->spec_draft_tokens[j]) return -6;
            /* Residual sampler supports exact point-mass drafts (q_d == 1.0f) only */
            if (!(h->spec_draft_probs[j] == 1.0f)) return -6;
        }
    }
    for (int i = 0; i < h->num_block_deltas; ++i) {
        const AsBlockDelta& d = h->block_deltas[i];
        if ((unsigned)d.seq_slot >= AS_MAX_BATCH || (unsigned)d.logical_block >= AS_MAX_BLOCKS_PER_SEQ ||
            (unsigned)d.physical_block >= (unsigned)eng->info.num_kv_blocks) return -7;
    }
    for (int i = 0; i < h->num_tokens; ++i) {
        if ((unsigned)h->token_seq_slot[i] >= AS_MAX_BATCH || (unsigned)h->token_pos[i] >= (unsigned)max_pos) return -8;
        if (h->token_prev_out[i] >= AS_MAX_BATCH || h->token_prev_out[i] < -1) return -8;
        if (h->token_prev_out[i] < 0 && (unsigned)h->token_ids[i] >= (unsigned)eng->info.vocab_size) return -8;
    }
    int32_t eff_max_kv_len = 0;
    for (int i = 0; i < h->num_decode_rows; ++i) {
        if ((unsigned)h->decode_seq_slot[i] >= AS_MAX_BATCH || h->decode_kv_len[i] <= 0 ||
            h->decode_kv_len[i] > max_pos || h->token_seq_slot[i] != h->decode_seq_slot[i] ||
            h->decode_kv_len[i] - 1 != h->token_pos[i]) return -9;
        if (h->decode_kv_len[i] > eff_max_kv_len) eff_max_kv_len = h->decode_kv_len[i];
    }
    uint8_t prefill_used[AS_MAX_TOKENS];
    if (h->num_prefill_seqs > 0) memset(prefill_used, 0, (size_t)h->num_tokens);
    int32_t prefill_tok_sum = 0;
    for (int i = 0; i < h->num_prefill_seqs; ++i) {
        if ((unsigned)h->prefill_seq_slot[i] >= AS_MAX_BATCH ||
            h->prefill_tok_off[i] < h->num_decode_rows || h->prefill_tok_len[i] <= 0 ||
            h->prefill_tok_off[i] >= h->num_tokens ||
            h->prefill_tok_len[i] > h->num_tokens - h->prefill_tok_off[i] ||
            h->prefill_kv_len[i] < h->prefill_tok_len[i] || h->prefill_kv_len[i] > max_pos) return -10;
        int32_t off = h->prefill_tok_off[i];
        int32_t end = off + h->prefill_tok_len[i];
        int32_t base_pos = h->prefill_kv_len[i] - h->prefill_tok_len[i];
        for (int32_t t = off; t < end; ++t) {
            if (prefill_used[t] || h->token_seq_slot[t] != h->prefill_seq_slot[i] ||
                h->token_pos[t] != base_pos + (t - off)) return -10;
            prefill_used[t] = 1;
        }
        prefill_tok_sum += h->prefill_tok_len[i];
    }
    if (prefill_tok_sum != h->num_tokens - h->num_decode_rows) return -10;
    {
        uint8_t seen_fsm_slot[AS_MAX_BATCH]{};
        for (int i = 0; i < h->num_logits_rows; ++i) {
            if ((unsigned)h->logits_tok_idx[i] >= (unsigned)h->num_tokens) return -11;
            if (!std::isfinite(h->sample_temp[i]) || h->sample_temp[i] < 0.0f) return -11;
            if (!std::isfinite(h->sample_top_p[i]) || h->sample_top_p[i] <= 0.0f || h->sample_top_p[i] > 1.0f) return -11;
            if (h->fsm_active && h->spec_k == 0) {
                int32_t ss = h->token_seq_slot[h->logits_tok_idx[i]];
                if (eff_fsm_bound[ss]) {
                    if (seen_fsm_slot[ss]) return -11; /* prevent duplicate FSM logits rows racing on one slot! */
                    seen_fsm_slot[ss] = 1;
                }
            }
        }
    }
    eng->last_err = 0;
    auto drain_fail = [&](int32_t code) -> int32_t {
        cudaStreamSynchronize(eng->stream);
        return code;
    };
    static_assert(offsetof(AsStepResult, spec_accepted_tokens) ==
                  offsetof(AsStepResult, spec_accepted_cnt) + sizeof(int32_t),
                  "AsStepResult spec fields must be contiguous");
    if (cudaMemcpyAsync(eng->d_desc[slot], h, sizeof(AsStepDesc), cudaMemcpyHostToDevice, eng->stream) != cudaSuccess)
        return drain_fail(-12);
    /* Commit effective FSM bindings only after H2D descriptor upload succeeds. */
    memcpy(eng->h_fsm_bound, eff_fsm_bound, sizeof(eff_fsm_bound));
    eng->fsm_bound_count = eff_fsm_count;

    bool used_graph = false;
    bool want_cascade = (h->is_pure_decode == 2 && h->num_decode_rows >= 16);
    if (eng->graphs_enabled && h->spec_k > 0 && h->num_prefill_seqs == 1 &&
        h->num_decode_rows == 0 && h->num_tokens == h->spec_k + 1 &&
        h->num_logits_rows == h->spec_k + 1 && eng->spec_verify_graphs[h->spec_k - 1][slot]) {
        if (cudaGraphLaunch(eng->spec_verify_graphs[h->spec_k - 1][slot], eng->stream) != cudaSuccess)
            return drain_fail(-13);
        used_graph = true;
    } else if (eng->graphs_enabled && h->spec_k == 0 && h->is_pure_decode > 0 && h->num_prefill_seqs == 0 &&
        h->num_tokens == h->num_decode_rows && h->num_logits_rows == h->num_decode_rows) {
        for (int bi = 0; bi < kNumGraphBuckets; ++bi) {
            if (h->num_decode_rows <= kGraphBuckets[bi]) {
                int32_t min_live = (bi == 0) ? 1 : (kGraphBuckets[bi - 1] + 1);
                bool graph_fused4w = should_use_fused4w(eng->cuda_arch, eng->info.num_kv_heads, min_live, 0);
                bool live_fused4w  = should_use_fused4w(eng->cuda_arch, eng->info.num_kv_heads, h->num_decode_rows, eff_max_kv_len);
                /* If graph captured fused4w but long context (>4096) needs multi-split occupancy, run eager split-K */
                if (!want_cascade && graph_fused4w && !live_fused4w) break;
                cudaGraphExec_t gx = (want_cascade && eng->decode_graphs_cascade[bi][slot])
                                     ? eng->decode_graphs_cascade[bi][slot]
                                     : eng->decode_graphs[bi][slot];
                if (cudaGraphLaunch(gx, eng->stream) != cudaSuccess)
                    return drain_fail(-13);
                used_graph = true;
                break;
            }
        }
    }
    if (!used_graph) {
        int32_t max_plen = 0;
        for (int i = 0; i < h->num_prefill_seqs; ++i) {
            if (h->prefill_tok_len[i] > max_plen) max_plen = h->prefill_tok_len[i];
        }
        bool live_fused4w = (h->num_decode_rows > 0) &&
            should_use_fused4w(eng->cuda_arch, eng->info.num_kv_heads, h->num_decode_rows, eff_max_kv_len);
        execute_forward_pass(eng, slot, h->num_tokens, h->num_decode_rows,
                             h->num_prefill_seqs, max_plen, h->num_logits_rows, want_cascade, live_fused4w);
    }
    eng->last_step_used_graph.store(used_graph ? 1 : 0, std::memory_order_release);
    if (eng->last_err != 0) return drain_fail(eng->last_err);
    if (cudaGetLastError() != cudaSuccess) return drain_fail(-20);

    if (h->num_logits_rows > 0) {
        if (cudaMemcpyAsync(eng->h_res[slot]->sampled_tokens, eng->d_sampled[slot],
                            (size_t)h->num_logits_rows * sizeof(int32_t),
                            cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess)
            return drain_fail(-14);
    }
    if (h->spec_k > 0) {
        if (cudaMemcpyAsync(&eng->h_res[slot]->spec_accepted_cnt, eng->d_spec_out[slot],
                            (size_t)(h->spec_k + 2) * sizeof(int32_t),
                            cudaMemcpyDeviceToHost, eng->stream) != cudaSuccess)
            return drain_fail(-14);
    } else {
        eng->h_res[slot]->spec_accepted_cnt = 0;
    }
    eng->h_res[slot]->num_outputs = h->num_logits_rows;
    if (cudaEventRecord(eng->ev_done[slot], eng->stream) != cudaSuccess)
        return drain_fail(-15);
    return 0;
}

static int32_t as_engine_wait_step_single_gpu(AsEngine* eng, int32_t slot) {
    if (!eng || (unsigned)slot >= AS_PIPELINE_SLOTS) return -1;
    CUDA_CHECK_INT(cudaEventSynchronize(eng->ev_done[slot]));
    AsStepDesc* h = eng->h_desc[slot];
    if (h->spec_k > 0) {
        int32_t cnt = eng->h_res[slot]->spec_accepted_cnt;
        if (cnt < 1 || cnt > h->spec_k + 1) return -10;
    }
    return 0;
}

static int32_t as_engine_poll_step_single_gpu(AsEngine* eng, int32_t slot) {
    if (!eng || (unsigned)slot >= AS_PIPELINE_SLOTS) return -1;
    cudaError_t e = cudaEventQuery(eng->ev_done[slot]);
    if (e == cudaSuccess) return 1;
    if (e == cudaErrorNotReady) return 0;
    return -2;
}

static int32_t as_engine_copy_logits_fp32_single_gpu(AsEngine* eng, int32_t logit_row, float* dst_host_fp32, int32_t vocab_size) {
    if (!eng || !dst_host_fp32 || logit_row < 0 || logit_row >= AS_MAX_BATCH ||
        vocab_size <= 0 || vocab_size > eng->info.vocab_size)
        return -1;
    std::vector<__nv_bfloat16> h_bf16((size_t)vocab_size);
    CUDA_CHECK_INT(cudaStreamSynchronize(eng->stream));
    CUDA_CHECK_INT(cudaMemcpy(h_bf16.data(), eng->d_logits + (size_t)logit_row * eng->info.vocab_size,
                              (size_t)vocab_size * 2, cudaMemcpyDeviceToHost));
    for (int32_t i = 0; i < vocab_size; ++i) {
        dst_host_fp32[i] = __bfloat162float(h_bf16[i]);
    }
    return 0;
}

static float as_engine_verify_awq_dequant_single_gpu(AsEngine* eng, int32_t layer_idx, const float* ref_fp32_q_weight, int32_t rows, int32_t cols) {
    if (!eng || !ref_fp32_q_weight || eng->info.quant_mode != AS_QUANT_AWQ_INT4 ||
        layer_idx < 0 || layer_idx >= eng->info.num_hidden_layers)
        return -1.0f;
    const AwqMatrix& m = eng->layers[layer_idx].awq_qkv;
    if (rows <= 0 || rows > m.N || cols != m.K) return -2.0f;
    /* 1. Verify exact FP32 AWQ dequant matches reference oracle */
    float* d_fp32 = nullptr;
    if (cudaMalloc(&d_fp32, (size_t)m.N * m.K * sizeof(float)) != cudaSuccess) return -3.0f;
    dim3 dgrd(m.N, ((m.K / 8) + 255) / 256);
    k_awq_dequant_to_fp32<<<dgrd, 256, 0, eng->stream>>>(d_fp32, m.qw, m.scales, m.zeros, m.N, m.K);
    /* 2. Verify ACTUAL production serving path (packed FP16 sz_row + lop3 k_awq_dequant_to_bf16) matches BF16 oracle! */
    __nv_bfloat16* d_bf16 = nullptr;
    if (cudaMalloc(&d_bf16, (size_t)m.N * m.K * sizeof(__nv_bfloat16)) != cudaSuccess) {
        cudaFree(d_fp32); return -3.0f;
    }
    k_awq_dequant_to_bf16<<<dgrd, 256, 0, eng->stream>>>(d_bf16, m.qw, m.sz_row, m.N, m.K);
    if (cudaGetLastError() != cudaSuccess || cudaStreamSynchronize(eng->stream) != cudaSuccess) {
        cudaFree(d_fp32); cudaFree(d_bf16); return -6.0f;
    }
    std::vector<float> h_buf((size_t)rows * cols);
    std::vector<__nv_bfloat16> h_bf16((size_t)rows * cols);
    if (cudaMemcpy(h_buf.data(), d_fp32, (size_t)rows * cols * sizeof(float), cudaMemcpyDeviceToHost) != cudaSuccess ||
        cudaMemcpy(h_bf16.data(), d_bf16, (size_t)rows * cols * sizeof(__nv_bfloat16), cudaMemcpyDeviceToHost) != cudaSuccess) {
        cudaFree(d_fp32); cudaFree(d_bf16); return -7.0f;
    }
    cudaFree(d_fp32);
    cudaFree(d_bf16);
    float max_fp32_err = 0.0f;
    float max_prod_err = 0.0f;
    for (size_t i = 0; i < (size_t)rows * cols; ++i) {
        float r = ref_fp32_q_weight[i];
        float v32 = h_buf[i];
        float vbf = __bfloat162float(h_bf16[i]);
        /* Fail closed on any NaN or Inf so nonfinite values can never produce a false pass! */
        if (!std::isfinite(r) || !std::isfinite(v32) || !std::isfinite(vbf)) return -5.0f;
        float err = fabsf(v32 - r);
        if (err > max_fp32_err) max_fp32_err = err;
        /* Exact AutoAWQ FP16->BF16 contract: (q - z) * scale_fp16 rounded to FP16, then to BF16 */
        float ref_f16_bf = __bfloat162float(__float2bfloat16(__half2float(__float2half(r))));
        if (!std::isfinite(ref_f16_bf)) return -5.0f;
        float perr = fabsf(vbf - ref_f16_bf);
        if (perr > max_prod_err) max_prod_err = perr;
    }
    if (max_fp32_err > 1e-6f) return -4.0f - max_fp32_err;
    return max_prod_err;
}

static int64_t as_engine_gpu_mem_used_single_gpu(AsEngine* eng) {
    (void)eng;
    size_t free_b = 0, total_b = 0;
    if (cudaMemGetInfo(&free_b, &total_b) != cudaSuccess) return -1;
    return (int64_t)(total_b - free_b);
}


/* ============================================================================
 * AlienServe-Scale Multi-GPU Tensor-Parallel Engine (TP=2 & Strict TP=1)
 * ============================================================================ */
static AsEngine* as_engine_create_tp_multi(
    const char*       model_dir,
    float             gpu_mem_util,
    int32_t           max_kv_blocks,
    int32_t           enable_graphs,
    const AsTpConfig* tp_cfg,
    AsModelInfo*      out_info,
    AsTpInfo*         out_tp_info
) {
    const double t0 = now_ms();
    if (!model_dir) return nullptr;
    if (out_tp_info && out_tp_info->struct_size != (uint32_t)sizeof(AsTpInfo)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] AsTpInfo.struct_size mismatch\n");
        return nullptr;
    }
    if (enable_graphs != 0 && enable_graphs != 1) return nullptr;

    int visible = 0;
    if (cudaGetDeviceCount(&visible) != cudaSuccess || visible < 1) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] No visible CUDA devices\n");
        return nullptr;
    }
    AsTpConfig rcfg{};
    int32_t host_deadline_ms = 0;
    if (!as_validate_tp_config(tp_cfg, gpu_mem_util, max_kv_blocks, visible, &rcfg, &host_deadline_ms)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] Invalid AsTpConfig / gpu_mem_util / max_kv_blocks / env (visible GPUs=%d)\n", visible);
        return nullptr;
    }
    const int32_t tp = rcfg.tp_size;

    /* 1. Parse config.json strictly (exact integers, finite positive floats) */
    const std::string dir(model_dir);
    std::ifstream cfg_f(dir + "/config.json");
    if (!cfg_f.is_open()) {
        fprintf(stderr, "[AlienServe] Cannot open %s/config.json\n", model_dir);
        return nullptr;
    }
    std::stringstream ss;
    ss << cfg_f.rdbuf();
    const std::string cfg_str = ss.str();
    mini_json::Value cfg;
    if (!mini_json::parse(cfg_str.data(), cfg_str.size(), cfg) || cfg.type != mini_json::Value::J_OBJ) {
        fprintf(stderr, "[AlienServe] Invalid config.json\n");
        return nullptr;
    }
    AsModelInfo inf{};
    const std::string mtype = cfg["model_type"].as_str("");
    if (mtype == "llama") inf.arch = AS_ARCH_LLAMA3;
    else if (mtype == "qwen3") inf.arch = AS_ARCH_QWEN3;
    else {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] Unsupported model_type='%s' (expected 'llama' or 'qwen3')\n", mtype.c_str());
        return nullptr;
    }
    inf.has_qk_norm = (inf.arch == AS_ARCH_QWEN3) ? 1 : 0;

    AsModelGeometrySpec spec{};
    int64_t heads = 0;
    if (!as_json_read_exact_i64(cfg, "hidden_size", &spec.hidden_size) ||
        !as_json_read_exact_i64(cfg, "intermediate_size", &spec.intermediate_size) ||
        !as_json_read_exact_i64(cfg, "num_hidden_layers", &spec.num_hidden_layers) ||
        !as_json_read_exact_i64(cfg, "num_attention_heads", &heads) ||
        !as_json_read_exact_i64(cfg, "vocab_size", &spec.vocab_size) ||
        !as_json_read_exact_i64(cfg, "max_position_embeddings", &spec.max_position_emb)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] config.json missing/non-integer geometry field\n");
        return nullptr;
    }
    spec.num_attention_heads = heads;
    if (!as_json_read_exact_i64_or_default(cfg, "num_key_value_heads", heads, &spec.num_kv_heads) ||
        !as_json_read_exact_i64_or_default(cfg, "head_dim", (heads > 0) ? (spec.hidden_size / heads) : 0, &spec.head_dim)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] config.json non-integer num_key_value_heads/head_dim\n");
        return nullptr;
    }
    auto read_f64 = [&](const char* key, double def, double* out) -> bool {
        if (!cfg.has(key)) { *out = def; return true; }
        if (cfg[key].type != mini_json::Value::J_NUM) return false;
        *out = cfg[key].num;
        return true;
    };
    if (!read_f64("rms_norm_eps", 1e-5, &spec.rms_norm_eps) || !read_f64("rope_theta", 500000.0, &spec.rope_theta)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] config.json non-numeric rms_norm_eps/rope_theta\n");
        return nullptr;
    }
    spec.has_llama3_rope = false;
    spec.rf_factor = 8.0; spec.rf_low = 1.0; spec.rf_high = 4.0; spec.rf_orig = 8192.0;
    if (cfg.has("rope_scaling") && cfg["rope_scaling"].type != mini_json::Value::J_NULL) {
        if (cfg["rope_scaling"].type != mini_json::Value::J_OBJ) {
            fprintf(stderr, "[AlienServe FAIL-CLOSED] rope_scaling must be an object or null\n");
            return nullptr;
        }
        const auto& rs = cfg["rope_scaling"];
        std::string rtype;
        if (rs.has("rope_type")) {
            if (rs["rope_type"].type != mini_json::Value::J_STR) {
                fprintf(stderr, "[AlienServe FAIL-CLOSED] rope_scaling.rope_type must be a string\n");
                return nullptr;
            }
            rtype = rs["rope_type"].str;
        } else if (rs.has("type")) {
            if (rs["type"].type != mini_json::Value::J_STR) {
                fprintf(stderr, "[AlienServe FAIL-CLOSED] rope_scaling.type must be a string\n");
                return nullptr;
            }
            rtype = rs["type"].str;
        }
        auto read_rs_f64 = [&](const char* key, double def, double* out) -> bool {
            if (!rs.has(key)) { *out = def; return true; }
            if (rs[key].type != mini_json::Value::J_NUM) return false;
            *out = rs[key].num;
            return true;
        };
        if (rtype == "llama3") {
            spec.has_llama3_rope = true;
            if (!read_rs_f64("factor", 8.0, &spec.rf_factor) ||
                !read_rs_f64("low_freq_factor", 1.0, &spec.rf_low) ||
                !read_rs_f64("high_freq_factor", 4.0, &spec.rf_high) ||
                !read_rs_f64("original_max_position_embeddings", 8192.0, &spec.rf_orig)) {
                fprintf(stderr, "[AlienServe FAIL-CLOSED] rope_scaling contains non-numeric parameter\n");
                return nullptr;
            }
        } else if (!rtype.empty() && rtype != "default") {
            fprintf(stderr, "[AlienServe FAIL-CLOSED] Unsupported rope_scaling type '%s'\n", rtype.c_str());
            return nullptr;
        }
    }
    AsVocabShardPlan vplan{};
    float h_inv_freq[AS_HEAD_DIM / 2];
    if (!as_validate_model_geometry_and_rope(spec, tp, &vplan, h_inv_freq)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] Unsupported model geometry / TP sharding / RoPE scalars for tp=%d\n", tp);
        return nullptr;
    }
    inf.hidden_size = (int32_t)spec.hidden_size;
    inf.intermediate_size = (int32_t)spec.intermediate_size;
    inf.num_hidden_layers = (int32_t)spec.num_hidden_layers;
    inf.num_attention_heads = (int32_t)spec.num_attention_heads;
    inf.num_kv_heads = (int32_t)spec.num_kv_heads;
    inf.head_dim = (int32_t)spec.head_dim;
    inf.vocab_size = (int32_t)spec.vocab_size;
    inf.max_position_emb = (int32_t)spec.max_position_emb;
    inf.rms_norm_eps = (float)spec.rms_norm_eps;
    inf.rope_theta = (float)spec.rope_theta;

    for (int i = 0; i < 4; ++i) inf.eos_ids[i] = -1;
    auto add_eos = [&](int32_t eid) {
        if (eid < 0 || eid >= inf.vocab_size) return;
        for (int i = 0; i < inf.num_eos_ids; ++i) if (inf.eos_ids[i] == eid) return;
        if (inf.num_eos_ids < 4) inf.eos_ids[inf.num_eos_ids++] = eid;
    };
    auto parse_eos_field = [&](const mini_json::Value& eos_v) {
        int64_t e = 0;
        if (eos_v.type == mini_json::Value::J_NUM) {
            if (as_json_read_exact_i64(eos_v, &e) && e >= 0 && e <= INT32_MAX) add_eos((int32_t)e);
        } else if (eos_v.type == mini_json::Value::J_ARR) {
            for (const auto& ev : eos_v.arr) {
                if (as_json_read_exact_i64(ev, &e) && e >= 0 && e <= INT32_MAX) add_eos((int32_t)e);
            }
        }
    };
    parse_eos_field(cfg["eos_token_id"]);
    {
        std::ifstream gcfg_f(dir + "/generation_config.json");
        if (gcfg_f.is_open()) {
            std::stringstream gss; gss << gcfg_f.rdbuf();
            const std::string gstr = gss.str();
            mini_json::Value gcfg;
            if (mini_json::parse(gstr.data(), gstr.size(), gcfg) && gcfg.type == mini_json::Value::J_OBJ) {
                parse_eos_field(gcfg["eos_token_id"]);
            }
        }
    }
    if (inf.arch == AS_ARCH_LLAMA3 && inf.num_eos_ids == 1 && inf.eos_ids[0] == 128009) {
        add_eos(128001); add_eos(128008);
    }

    inf.quant_mode = AS_QUANT_BF16;
    if (cfg.has("quantization_config")) {
        const auto& qc = cfg["quantization_config"];
        if (qc.type != mini_json::Value::J_OBJ) {
            fprintf(stderr, "[AlienServe FAIL-CLOSED] quantization_config must be an object\n");
            return nullptr;
        }
        const std::string qm = qc["quant_method"].as_str("");
        int64_t bits = 0, gs = 0;
        const bool bits_ok = as_json_read_exact_i64(qc, "bits", &bits);
        const bool gs_ok = as_json_read_exact_i64(qc, "group_size", &gs);
        const std::string ver = qc["version"].as_str("");
        const bool has_zp = (qc.has("zero_point") && qc["zero_point"].type == mini_json::Value::J_BOOL);
        const bool zp = has_zp ? qc["zero_point"].b : false;
        if (qm != "awq" || !bits_ok || bits != 4 || !gs_ok || gs != 128 || ver != "gemm" || !has_zp || !zp) {
            fprintf(stderr, "[AlienServe FAIL-CLOSED] Unsupported quant config: method=%s bits=%lld gs=%lld ver=%s zp=%d\n",
                    qm.c_str(), (long long)bits, (long long)gs, ver.c_str(), (int)zp);
            return nullptr;
        }
        inf.quant_mode = AS_QUANT_AWQ_INT4;
    }

    /* 2. Engine shell + resolved TP fields */
    auto* eng = new AsEngine();
    auto fail_create = [&](const char* msg) -> AsEngine* {
        if (msg) fprintf(stderr, "[AlienServe] %s\n", msg);
        as_engine_destroy_tp_multi(eng);
        return nullptr;
    };
    eng->info = inf;
    eng->tp_cfg = rcfg;
    eng->tp_size = tp;
    eng->vocab_plan = vplan;
    eng->Q_local = inf.num_attention_heads / tp;
    eng->KV_local = inf.num_kv_heads / tp;
    eng->FFN_local = inf.intermediate_size / tp;
    eng->max_m_eff = ((AS_MAX_TOKENS + 63) / 64) * 64;
    eng->timeout_ms = rcfg.timeout_ms;
    eng->host_deadline_ms = host_deadline_ms;
    eng->graphs_enabled = (enable_graphs != 0);
    for (int32_t r = 0; r < tp; ++r) {
        eng->ranks[r].dev_id = rcfg.device_ids[r];
        eng->ranks[r].v_off = vplan.v_off[r];
        eng->ranks[r].v_local = vplan.v_local[r];
    }

    /* Gate A test hooks (strictly parsed; production default 0) */
    {
        int64_t v = 0;
        if (parse_test_env("ALIEN_SERVE_TEST_MIN_BUCKET", 0, 256, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_MIN_BUCKET");
        eng->test_min_bucket = (int32_t)v;
        if (parse_test_env("ALIEN_SERVE_TEST_JITTER_US", 0, 100000, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_JITTER_US");
        eng->test_jitter_us = (int32_t)v;
        if (parse_test_env("ALIEN_SERVE_TEST_STALL_RANK1_MS", 0, 600000, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_STALL_RANK1_MS");
        eng->test_stall_rank1_ms = (int32_t)v;
        if (parse_test_env("ALIEN_SERVE_TEST_HANG_MS", 0, 600000, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_HANG_MS");
        eng->test_hang_ms = (int32_t)v;
        if (parse_test_env("ALIEN_SERVE_TEST_SEED_LOGITS_GEN", 0, INT64_MAX, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_SEED_LOGITS_GEN");
        eng->test_seed_logits_gen = (uint64_t)v;
        if (parse_test_env("ALIEN_SERVE_TEST_FORCE_NO_P2P", 0, 1, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_FORCE_NO_P2P");
        eng->test_force_no_p2p = (v == 1);
        if (parse_test_env("ALIEN_SERVE_TEST_FORCE_NO_DMA_QUAL", 0, 1, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_FORCE_NO_DMA_QUAL");
        eng->test_force_no_dma_qual = (v == 1);
        /* compute-sanitizer expands each cudaGraphLaunch into individually tracked kernel launches with
         * host-side backpressure, so a sequential rank-0-then-rank-1 launch of ~1000-node decode graphs
         * blocks the host inside rank 0's launch while rank 0 waits on rank 1's (not yet launched)
         * collective -> deadlock. Launching each rank's graph from its own host thread (exactly like the
         * eager path) removes the host-side dependency; device-side work is identical. */
        if (parse_test_env("ALIEN_SERVE_TEST_THREADED_GRAPH_LAUNCH", 0, 1, &v) < 0) return fail_create("Invalid ALIEN_SERVE_TEST_THREADED_GRAPH_LAUNCH");
        eng->test_threaded_graph_launch = (v == 1);
    }

    /* 3. Per-rank device init: identical cc >= 8.0, carveouts, streams, events, cuBLASLt */
    int32_t cc_major = -1, cc_minor = -1;
    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        cudaDeviceProp prop{};
        if (cudaSetDevice(rk.dev_id) != cudaSuccess || cudaGetDeviceProperties(&prop, rk.dev_id) != cudaSuccess) {
            return fail_create("cudaSetDevice/cudaGetDeviceProperties failed");
        }
        if (prop.major < 8 || (r > 0 && (prop.major != cc_major || prop.minor != cc_minor))) {
            return fail_create("[FAIL-CLOSED] TP ranks require identical compute capability >= 8.0");
        }
        cc_major = prop.major; cc_minor = prop.minor;
        rk.sm_count = prop.multiProcessorCount;
        if (!as_preload_all_kernels()) return fail_create("Eager kernel preload (cudaFuncGetAttributes) failed");
        cudaFuncSetAttribute(k_gqa_flash_decode_cascade, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        cudaFuncSetAttribute(k_gqa_flash_decode_splitk, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        cudaFuncSetAttribute(k_paged_flash_prefill_gqa4, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        cudaFuncSetAttribute(k_paged_flash_prefill_gqa8, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        cudaFuncSetAttribute(k_awq_marlin_v4<1>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        cudaFuncSetAttribute(k_awq_marlin_v4<2>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        cudaFuncSetAttribute(k_awq_marlin_v4<3>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        cudaFuncSetAttribute(k_awq_marlin_v4<4>, cudaFuncAttributePreferredSharedMemoryCarveout, cudaSharedmemCarveoutMaxShared);
        (void)cudaGetLastError();

        if (cudaStreamCreateWithFlags(&rk.compute_stream, cudaStreamNonBlocking) != cudaSuccess ||
            cudaStreamCreateWithFlags(&rk.comm_stream, cudaStreamNonBlocking) != cudaSuccess) {
            return fail_create("cudaStreamCreate failed");
        }
        auto mk = [](cudaEvent_t* e) { return cudaEventCreateWithFlags(e, cudaEventDisableTiming) == cudaSuccess; };
        bool ev_ok = mk(&rk.ev_comm_join) && mk(&rk.ev_logits_rdy) && mk(&rk.ev_logits_d2h) &&
                     mk(&rk.ev_drain_compute) && mk(&rk.ev_drain_comm);
        for (int i = 0; i < AS_PIPELINE_SLOTS && ev_ok; ++i) ev_ok = mk(&rk.ev_done[i]);
        for (int i = 0; i < 4 && ev_ok; ++i) ev_ok = mk(&rk.ev_ready[i]) && mk(&rk.ev_src_done[i]);
        for (int i = 0; i < 2 && ev_ok; ++i) ev_ok = mk(&rk.ev_d2h[i]) && mk(&rk.ev_h2d[i]);
        if (!ev_ok) return fail_create("cudaEventCreate failed");
        if (cublasLtCreate(&rk.lt_handle) != CUBLAS_STATUS_SUCCESS) return fail_create("cublasLtCreate failed");
        if (cudaMalloc(&rk.lt_workspace, rk.lt_workspace_bytes) != cudaSuccess) return fail_create("OOM allocating cuBLASLt workspace");
    }

    /* 4. All-pairs P2P, always-on u64 atomicity self-test, PeerDMA self-test, forced-transport admission */
    eng->p2p_all_pairs = false;
    eng->peer_dma_qualified = false;
    eng->u64_atomic_ok = (tp == 1);
    if (tp > 1) {
        bool all = !eng->test_force_no_p2p;
        if (eng->test_force_no_p2p) {
            fprintf(stderr, "[AlienServe TEST] ALIEN_SERVE_TEST_FORCE_NO_P2P=1: simulating p2p_all_pairs=0\n");
        }
        for (int32_t r = 0; r < tp && all; ++r) {
            for (int32_t p = 0; p < tp && all; ++p) {
                if (p == r) continue;
                int can = 0;
                if (cudaDeviceCanAccessPeer(&can, eng->ranks[r].dev_id, eng->ranks[p].dev_id) != cudaSuccess || !can) {
                    all = false; break;
                }
                if (!as_peer_acquire(eng->ranks[r].dev_id, eng->ranks[p].dev_id)) { all = false; break; }
                eng->peer_acquired[r][p] = true;
            }
        }
        eng->p2p_all_pairs = all;

        if (!run_startup_u64_atomicity_selftest(eng)) {
            return fail_create("[FAIL-CLOSED] u64 single-copy atomicity self-test failed");
        }
        eng->u64_atomic_ok = true;

        if (eng->p2p_all_pairs) {
            const double st0 = now_ms();
            eng->peer_dma_qualified = run_startup_peerdma_selftest(eng);
            if (eng->test_force_no_dma_qual) {
                fprintf(stderr, "[AlienServe TEST] ALIEN_SERVE_TEST_FORCE_NO_DMA_QUAL=1: forcing PeerDMA self-test FAIL\n");
                eng->peer_dma_qualified = false;
            }
            fprintf(stderr, "[AlienServe] PeerDMA 16-layer B=32 self-test: %s (%.2f ms)\n",
                    eng->peer_dma_qualified ? "PASS" : "FAIL", now_ms() - st0);
            if (!eng->peer_dma_qualified) {
                fprintf(stderr, "[AlienServe WARN] PeerDMA self-test failed; AUTO falls back to StagedHostDMA/HostFused\n");
            }
        }
        const int32_t req = rcfg.transport_mode;
        if ((req == AS_TP_TRANSPORT_P2P || req == AS_TP_TRANSPORT_DMA) &&
            (!eng->p2p_all_pairs || !eng->peer_dma_qualified)) {
            fprintf(stderr, "[AlienServe FAIL-CLOSED] Forced %s transport requires p2p_all_pairs=1 && peer_dma_qualified=1 (got %d/%d)\n",
                    (req == AS_TP_TRANSPORT_P2P) ? "P2P" : "DMA", (int)eng->p2p_all_pairs, (int)eng->peer_dma_qualified);
            return fail_create(nullptr);
        }
        const bool p2p_dma_ok = eng->p2p_all_pairs && eng->peer_dma_qualified;
        eng->mb2_bucket_mask = (p2p_dma_ok && req != AS_TP_TRANSPORT_HOST)
                                   ? as_mb2_bucket_mask(rcfg.enable_mb_overlap, inf.quant_mode) : 0u;
        eng->mb_overlap_enabled = (eng->mb2_bucket_mask != 0u);

        /* Co-residency bound for the fused megakernel */
        int32_t mfr = AS_TP_MAX_FUSED_ROWS;
        for (int32_t r = 0; r < tp; ++r) {
            int b_per_sm = 0;
            if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess ||
                cudaOccupancyMaxActiveBlocksPerMultiprocessor(&b_per_sm, k_tp_ar_add_rmsnorm, 256, 0) != cudaSuccess) {
                return fail_create("cudaOccupancyMaxActiveBlocksPerMultiprocessor failed");
            }
            mfr = std::min(mfr, b_per_sm * eng->ranks[r].sm_count);
        }
        if (mfr < 1) return fail_create("[FAIL-CLOSED] k_tp_ar_add_rmsnorm has zero co-resident CTAs");
        eng->max_fused_rows = mfr;
        const int64_t cap = (int64_t)mfr * (int64_t)inf.hidden_size * 2LL;
        eng->ar_cutoff_bytes = (int32_t)std::min<int64_t>((int64_t)rcfg.ar_cutoff_bytes, cap);
        if (!as_plan_comm_slab(tp, inf.hidden_size, eng->max_m_eff, eng->max_fused_rows, &eng->slab_plan)) {
            return fail_create("[FAIL-CLOSED] packSlab plan overflow");
        }
    } else {
        eng->max_fused_rows = 0;
        eng->ar_cutoff_bytes = rcfg.ar_cutoff_bytes;
        eng->mb_overlap_enabled = false;
        eng->mb2_bucket_mask = 0u;
    }

    /* 5. Portable mapped pinned host control buffers + pinned descriptors */
    {
        const unsigned mflags = cudaHostAllocMapped | cudaHostAllocPortable;
        auto halloc = [&](void** p, size_t n) -> bool {
            if (cudaHostAlloc(p, n, mflags) != cudaSuccess) { *p = nullptr; return false; }
            memset(*p, 0, n);
            return true;
        };
        const size_t H = (size_t)inf.hidden_size;
        const size_t V = (size_t)inf.vocab_size;
        const int32_t req = rcfg.transport_mode;
        const bool p2p_dma_ok = eng->p2p_all_pairs && eng->peer_dma_qualified;
        bool ok = halloc((void**)&eng->h_abort_host, sizeof(AsTpPaddedU32)) &&
                  halloc((void**)&eng->h_argmax_buf, (size_t)AS_PIPELINE_SLOTS * tp * AS_MAX_BATCH * sizeof(AsTpArgmaxCand)) &&
                  halloc((void**)&eng->h_argmax_flags, (size_t)AS_PIPELINE_SLOTS * tp * AS_MAX_BATCH * sizeof(AsTpPaddedU64)) &&
                  halloc((void**)&eng->h_sampled_shared, (size_t)AS_PIPELINE_SLOTS * AS_MAX_BATCH * sizeof(int32_t)) &&
                  halloc((void**)&eng->h_sampled_flag, (size_t)AS_PIPELINE_SLOTS * sizeof(AsTpPaddedU64));
        if (ok && tp > 1 && (req == AS_TP_TRANSPORT_HOST || !eng->p2p_all_pairs)) {
            ok = halloc((void**)&eng->h_host_stage, (size_t)2 * tp * eng->max_fused_rows * H * 2) &&
                 halloc((void**)&eng->h_host_flags, (size_t)2 * tp * tp * eng->max_fused_rows * sizeof(AsTpPaddedU32));
        }
        if (ok && tp > 1 && (req == AS_TP_TRANSPORT_HOST || !p2p_dma_ok)) {
            ok = halloc((void**)&eng->h_dma_host_stage, (size_t)2 * tp * AS_MAX_TOKENS * H * 2);
        }
        if (ok && tp > 1 && !eng->p2p_all_pairs) {
            ok = halloc((void**)&eng->h_logits_stage, (size_t)AS_PIPELINE_SLOTS * AS_MAX_BATCH * V * 2);
        }
        for (int s = 0; s < AS_PIPELINE_SLOTS && ok; ++s) {
            ok = cudaHostAlloc(&eng->h_desc[s], sizeof(AsStepDesc), cudaHostAllocPortable) == cudaSuccess &&
                 cudaHostAlloc(&eng->h_res[s], sizeof(AsStepResult), cudaHostAllocPortable) == cudaSuccess &&
                 cudaHostAlloc(&eng->h_tp_meta[s], sizeof(AsTpStepMeta), cudaHostAllocPortable) == cudaSuccess;
            if (ok) {
                memset(eng->h_desc[s], 0, sizeof(AsStepDesc));
                memset(eng->h_res[s], 0, sizeof(AsStepResult));
                memset(eng->h_tp_meta[s], 0, sizeof(AsTpStepMeta));
            }
        }
        if (!ok) return fail_create("OOM allocating pinned host control buffers");
        eng->h_abort = &eng->h_abort_host->v;
        for (int32_t r = 0; r < tp; ++r) {
            if (!map_host_ctrl_for_rank(eng, r)) return fail_create("cudaHostGetDevicePointer failed");
        }
    }

    /* 6. Parallel per-rank weight loading (main thread joins ALL workers before unmapping) */
    {
        SafetensorsRepo repo;
        if (!repo.open_dir(dir)) return fail_create("Failed to mmap/validate safetensors");
        std::vector<int> ok((size_t)tp, 0);
        if (tp == 1) {
            ok[0] = load_rank_weights(eng, 0, repo, h_inv_freq) ? 1 : 0;
        } else {
            std::vector<std::thread> workers;
            workers.reserve((size_t)tp);
            for (int32_t r = 0; r < tp; ++r) {
                workers.emplace_back([&, r]() { ok[(size_t)r] = load_rank_weights(eng, r, repo, h_inv_freq) ? 1 : 0; });
            }
            for (auto& w : workers) w.join();
        }
        for (int32_t r = 0; r < tp; ++r) {
            if (!ok[(size_t)r]) return fail_create("Failed to load model weights");
        }
    }
    int64_t wbytes = 0;
    for (int32_t r = 0; r < tp; ++r) wbytes += eng->ranks[r].weight_bytes;
    eng->info.weight_bytes = wbytes;
    eng->info.load_time_ms = now_ms() - t0;

    /* 7. Scratch, descriptors, and collective slab BEFORE sizing the KV pool */
    for (int32_t r = 0; r < tp; ++r) {
        if (!alloc_rank_scratch(eng, r)) return fail_create("OOM allocating scratch / collective slab");
    }

    /* 8. Checked residual KV budget across ALL ranks */
    {
        uint64_t free_b[AS_TP_MAX_RANKS]{}, total_b[AS_TP_MAX_RANKS]{};
        for (int32_t r = 0; r < tp; ++r) {
            size_t f = 0, t = 0;
            if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess || cudaMemGetInfo(&f, &t) != cudaSuccess) {
                return fail_create("cudaMemGetInfo failed");
            }
            free_b[r] = f; total_b[r] = t;
        }
        int32_t n_blocks = 0;
        uint64_t bpb = 0;
        if (!as_compute_kv_block_budget_u64(free_b, total_b, tp, gpu_mem_util, inf.num_hidden_layers,
                                            eng->KV_local, max_kv_blocks, &n_blocks, &bpb)) {
            fprintf(stderr, "[AlienServe] Insufficient GPU memory for KV pool (free0=%llu)\n", (unsigned long long)free_b[0]);
            return fail_create(nullptr);
        }
        uint64_t kv_bytes = 0;
        if (!as_checked_mul_u64((uint64_t)n_blocks, bpb, &kv_bytes)) return fail_create("KV size overflow");
        for (int32_t r = 0; r < tp; ++r) {
            AsRankState& rk = eng->ranks[r];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess ||
                cudaMalloc((void**)&rk.d_kv_cache, (size_t)kv_bytes) != cudaSuccess) {
                return fail_create("OOM allocating paged KV cache");
            }
            rk.kv_cache_bytes = (int64_t)kv_bytes;
        }
        eng->info.num_kv_blocks = n_blocks;
        eng->info.kv_capacity_tokens = n_blocks * AS_BLOCK_SIZE;
        eng->info.kv_cache_bytes = (int64_t)kv_bytes * tp;
        int64_t sbytes = 0;
        for (int32_t r = 0; r < tp; ++r) sbytes += eng->ranks[r].scratch_bytes;
        eng->info.scratch_bytes = sbytes;
        if (!eng->validator.init(n_blocks, inf.vocab_size, inf.max_position_emb)) {
            return fail_create("Host block validator init failed");
        }
    }
    /* Zero KV/block tables/flags so warmup runs against a clean, -1-mapped state */
    if (!as_quiescent_reset_all_ranks(eng)) return fail_create("Pre-capture quiescent reset failed");

    /* 9. Startup cuBLASLt pre-tuning (parallel per rank) */
    const double tg0 = now_ms();
    eng->startup_tuning = true;
    {
        std::vector<int> ok((size_t)tp, 0);
        if (tp == 1) {
            ok[0] = pretune_rank_gemms(eng, 0) ? 1 : 0;
        } else {
            std::vector<std::thread> workers;
            for (int32_t r = 0; r < tp; ++r) {
                workers.emplace_back([&, r]() { ok[(size_t)r] = pretune_rank_gemms(eng, r) ? 1 : 0; });
            }
            for (auto& w : workers) w.join();
        }
        eng->startup_tuning = false;
        for (int32_t r = 0; r < tp; ++r) {
            if (!ok[(size_t)r]) return fail_create("cuBLASLt startup pre-tuning failed");
        }
    }

    /* 10. Decode CUDA Graph capture (TP=1 legacy buckets; TP=2 per-rank routed graphs) */
    if (eng->graphs_enabled) {
        if (tp == 1) {
            AsRankState& rk = eng->ranks[0];
            if (cudaSetDevice(rk.dev_id) != cudaSuccess) return fail_create("cudaSetDevice failed");
            cudaStream_t st = rk.compute_stream;
            for (int bi = 0; bi < kNumTpGraphBuckets; ++bi) {
                const int32_t B = kTpGraphBuckets[bi];
                for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
                    fill_warmup_desc(eng->h_desc[s], s, B);
                    if (cudaMemcpyAsync(rk.d_desc[s], eng->h_desc[s], sizeof(AsStepDesc), cudaMemcpyHostToDevice, st) != cudaSuccess) {
                        return fail_create("Warmup H2D failed");
                    }
                    if (s == 0) {
                        execute_forward_pass_tp1(eng, s, B, B, 0, 0, B);
                        if (rk.last_err != 0 || cudaStreamSynchronize(st) != cudaSuccess) return fail_create("TP=1 warmup failed");
                    }
                    for (int casc = 0; casc < 2; ++casc) {
                        if (casc == 1 && B < 16) break;
                        cudaGraph_t g = nullptr;
                        cudaGraphExec_t* dst = (casc == 0) ? &rk.decode_graphs[bi][s] : &rk.decode_graphs_cascade[bi][s];
                        if (cudaStreamBeginCapture(st, cudaStreamCaptureModeThreadLocal) != cudaSuccess) return fail_create("BeginCapture failed");
                        execute_forward_pass_tp1(eng, s, B, B, 0, 0, B, casc == 1);
                        cudaError_t ce = cudaStreamEndCapture(st, &g);
                        if (ce != cudaSuccess || rk.last_err != 0) {
                            if (g) cudaGraphDestroy(g);
                            return fail_create("TP=1 decode graph capture failed");
                        }
                        cudaError_t ie = cudaGraphInstantiate(dst, g, 0);
                        cudaGraphDestroy(g);
                        if (ie != cudaSuccess) return fail_create("TP=1 cudaGraphInstantiate failed");
                    }
                }
                eng->decode_graph_mode[bi] = AS_TP_GRAPH_NONE;
            }
        } else {
            uint64_t warm_gen = 0;
            for (int bi = 0; bi < kNumTpGraphBuckets; ++bi) {
                const int32_t B = kTpGraphBuckets[bi];
                const AsStepRoute rt = as_resolve_step_route(eng, B, B, true, true);
                eng->decode_graph_mode[bi] = rt.use_graph ? rt.graph_mode : AS_TP_GRAPH_NONE;
                if (!rt.use_graph || rt.bucket_idx != bi) continue;
                for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
                    fill_warmup_desc(eng->h_desc[s], s, B);
                    AsTpStepMeta* m = eng->h_tp_meta[s];
                    m->step_gen = ++warm_gen;
                    m->expected_prev_gen = 0ULL;
                    m->prev_num_outputs = 0;
                    m->_pad = 0u;
                    for (int32_t r = 0; r < tp; ++r) {
                        AsRankState& rk = eng->ranks[r];
                        if (cudaSetDevice(rk.dev_id) != cudaSuccess ||
                            cudaMemcpyAsync(rk.d_desc[s], eng->h_desc[s], sizeof(AsStepDesc), cudaMemcpyHostToDevice, rk.compute_stream) != cudaSuccess ||
                            cudaMemcpyAsync(rk.d_tp_meta[s], m, sizeof(AsTpStepMeta), cudaMemcpyHostToDevice, rk.compute_stream) != cudaSuccess ||
                            cudaStreamSynchronize(rk.compute_stream) != cudaSuccess) {
                            return fail_create("TP warmup H2D failed");
                        }
                    }
                    if (s == 0) {
                        /* Concurrent warmup across ALL ranks before synchronizing */
                        as_enqueue_all_ranks_parallel(eng, [&](int32_t r) { emit_tp_decode_rank(eng, r, s, rt); });
                        for (int32_t r = 0; r < tp; ++r) {
                            if (eng->ranks[r].last_err != 0) return fail_create("TP warmup enqueue failed");
                        }
                        for (int32_t r = 0; r < tp; ++r) {
                            if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess ||
                                cudaStreamSynchronize(eng->ranks[r].compute_stream) != cudaSuccess ||
                                cudaStreamSynchronize(eng->ranks[r].comm_stream) != cudaSuccess) {
                                return fail_create("TP warmup execution failed");
                            }
                        }
                        const uint32_t ab = as_abort_load_acquire(eng->h_abort);
                        if (ab != 0u) {
                            fprintf(stderr, "[AlienServe FAIL-CLOSED] TP warmup collective aborted/timed out "
                                            "(B=%d schedule=%d host_fused=%d h_abort=%u)\n",
                                    B, rt.schedule, (int)rt.use_host_fused, ab);
                            return fail_create(nullptr);
                        }
                    }
                    for (int32_t r = 0; r < tp; ++r) {
                        AsRankState& rk = eng->ranks[r];
                        cudaGraph_t g = nullptr;
                        if (cudaSetDevice(rk.dev_id) != cudaSuccess ||
                            cudaStreamBeginCapture(rk.compute_stream, cudaStreamCaptureModeThreadLocal) != cudaSuccess) {
                            return fail_create("TP BeginCapture failed");
                        }
                        const int32_t erc = emit_tp_decode_rank(eng, r, s, rt);
                        cudaError_t ce = cudaStreamEndCapture(rk.compute_stream, &g);
                        if (ce != cudaSuccess || erc != 0) {
                            if (g) cudaGraphDestroy(g);
                            fprintf(stderr, "[AlienServe] TP capture failed (rank=%d B=%d slot=%d err=%d cuda=%s)\n",
                                    r, B, s, erc, cudaGetErrorString(ce));
                            return fail_create(nullptr);
                        }
                        cudaError_t ie = cudaGraphInstantiate(&rk.decode_graphs[bi][s], g, 0);
                        cudaGraphDestroy(g);
                        if (ie != cudaSuccess) return fail_create("TP cudaGraphInstantiate failed");
                    }
                }
            }
        }
    }
    eng->info.graph_capture_ms = now_ms() - tg0;

    /* 11. Quiescent post-capture reset (block tables -> -1, KV/flags/epochs -> 0, validator Idle) */
    if (!as_quiescent_reset_all_ranks(eng)) return fail_create("Post-capture quiescent reset failed");
    for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
        memset(eng->h_desc[s], 0, sizeof(AsStepDesc));
        memset(eng->h_tp_meta[s], 0, sizeof(AsTpStepMeta));
    }

    /* Observability: steady-state small-batch transport & graph mode */
    if (tp > 1) {
        const AsStepRoute r1 = as_resolve_step_route(eng, 1, 1, eng->graphs_enabled, true);
        eng->active_small_transport = r1.transport;
        eng->tp_graph_mode = eng->graphs_enabled ? eng->decode_graph_mode[0] : AS_TP_GRAPH_NONE;
    } else {
        eng->active_small_transport = AS_TP_TRANSPORT_AUTO;
        eng->tp_graph_mode = AS_TP_GRAPH_NONE;
    }
    (void)cudaGetLastError();
    fprintf(stderr, "[AlienServe] Engine ready: tp=%d p2p_all_pairs=%d peer_dma_qualified=%d u64_atomic_ok=%d "
                    "max_fused_rows=%d ar_cutoff=%d mb2=%d mb2_mask=0x%x graphs=%d kv_blocks=%d load=%.0f ms capture=%.0f ms\n",
            tp, (int)eng->p2p_all_pairs, (int)eng->peer_dma_qualified, (int)eng->u64_atomic_ok,
            eng->max_fused_rows, eng->ar_cutoff_bytes, (int)eng->mb_overlap_enabled, eng->mb2_bucket_mask,
            (int)eng->graphs_enabled,
            eng->info.num_kv_blocks, eng->info.load_time_ms, eng->info.graph_capture_ms);

    eng->use_tp_engine = true;
    eng->tp_strict_mode = true;
    if (out_info) *out_info = eng->info;
    if (out_tp_info) as_engine_get_tp_info(eng, out_tp_info);
    return eng;
}

static void as_engine_destroy_tp_multi(AsEngine* eng) {
    if (!eng) return;
    for (int32_t r = 0; r < eng->tp_size; ++r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) continue;
        if (rk.compute_stream) cudaStreamSynchronize(rk.compute_stream);
        if (rk.comm_stream) cudaStreamSynchronize(rk.comm_stream);
        for (int bi = 0; bi < 16; ++bi) {
            for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
                if (rk.decode_graphs[bi][s]) cudaGraphExecDestroy(rk.decode_graphs[bi][s]);
                if (rk.decode_graphs_cascade[bi][s]) cudaGraphExecDestroy(rk.decode_graphs_cascade[bi][s]);
            }
        }
        for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
            if (rk.ev_done[s]) cudaEventDestroy(rk.ev_done[s]);
            cudaFree(rk.d_desc[s]);
            cudaFree(rk.d_tp_meta[s]);
            cudaFree(rk.d_sampled[s]);
        }
        for (int i = 0; i < 4; ++i) {
            if (rk.ev_ready[i]) cudaEventDestroy(rk.ev_ready[i]);
            if (rk.ev_src_done[i]) cudaEventDestroy(rk.ev_src_done[i]);
        }
        for (int i = 0; i < 2; ++i) {
            if (rk.ev_d2h[i]) cudaEventDestroy(rk.ev_d2h[i]);
            if (rk.ev_h2d[i]) cudaEventDestroy(rk.ev_h2d[i]);
        }
        cudaEvent_t singles[] = {rk.ev_comm_join, rk.ev_logits_rdy, rk.ev_logits_d2h, rk.ev_drain_compute, rk.ev_drain_comm};
        for (cudaEvent_t e : singles) if (e) cudaEventDestroy(e);

        void* bufs[] = {
            rk.d_embed, rk.d_norm, rk.d_lm_head, rk.d_inv_freq, rk.d_kv_cache, rk.d_block_table,
            rk.d_hidden, rk.d_norm_buf, rk.d_qkv, rk.d_q, rk.d_attn_out, rk.d_proj_out, rk.d_gate_up,
            rk.d_mlp_act, rk.d_logits_hidden, rk.d_logits_local, rk.d_logits_full, rk.d_awq_dequant,
            rk.d_x_f16, rk.d_gemv_partial, rk.d_dec_o, rk.d_dec_m, rk.d_dec_l, rk.d_shared_blks,
            rk.d_comm_slab, rk.d_local_abort, rk.d_fused_epoch, rk.d_dma_sig_ep, rk.d_dma_wait_ep,
            rk.lt_workspace
        };
        for (void* b : bufs) if (b) cudaFree(b);
        for (auto& lw : rk.layers) {
            void* lb[] = {lw.input_ln, lw.post_attn_ln, lw.q_norm, lw.k_norm, lw.w_qkv, lw.w_o, lw.w_gate_up, lw.w_down};
            for (void* b : lb) if (b) cudaFree(b);
            free_awq_matrix(lw.awq_qkv);
            free_awq_matrix(lw.awq_o);
            free_awq_matrix(lw.awq_gate_up);
            free_awq_matrix(lw.awq_down);
        }
        rk.layers.clear();
        for (auto& kv : rk.lt_cache) {
            if (kv.second.op_desc) cublasLtMatmulDescDestroy(kv.second.op_desc);
            if (kv.second.a_desc) cublasLtMatrixLayoutDestroy(kv.second.a_desc);
            if (kv.second.b_desc) cublasLtMatrixLayoutDestroy(kv.second.b_desc);
            if (kv.second.c_desc) cublasLtMatrixLayoutDestroy(kv.second.c_desc);
        }
        rk.lt_cache.clear();
        if (rk.lt_handle) cublasLtDestroy(rk.lt_handle);
        if (rk.compute_stream) cudaStreamDestroy(rk.compute_stream);
        if (rk.comm_stream) cudaStreamDestroy(rk.comm_stream);
    }
    for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
        if (eng->h_desc[s]) cudaFreeHost(eng->h_desc[s]);
        if (eng->h_res[s]) cudaFreeHost(eng->h_res[s]);
        if (eng->h_tp_meta[s]) cudaFreeHost(eng->h_tp_meta[s]);
    }
    void* hbufs[] = {
        eng->h_abort_host, eng->h_host_stage, eng->h_host_flags, eng->h_dma_host_stage,
        eng->h_argmax_buf, eng->h_argmax_flags, eng->h_sampled_shared, eng->h_sampled_flag, eng->h_logits_stage
    };
    for (void* b : hbufs) if (b) cudaFreeHost(b);
    for (int32_t r = 0; r < AS_TP_MAX_RANKS; ++r) {
        for (int32_t p = 0; p < AS_TP_MAX_RANKS; ++p) {
            if (eng->peer_acquired[r][p]) as_peer_release(eng->ranks[r].dev_id, eng->ranks[p].dev_id);
        }
    }
    (void)cudaGetLastError();
    delete eng;
}


/* ============================================================================
 * Step Launch (validated under state_mu, multi-rank enqueue serialized by launch_mu;
 * slot transitions AS_SLOT_LAUNCHING -> AS_SLOT_IN_FLIGHT strictly AFTER ev_done record)
 * ============================================================================ */
static int32_t as_engine_launch_step_tp_multi(AsEngine* eng, int32_t slot) {
    if (!eng || (uint32_t)slot >= AS_PIPELINE_SLOTS) return -1;
    std::lock_guard<std::timed_mutex> lk_launch(eng->launch_mu);
    if (eng->poisoned.load(std::memory_order_acquire) || as_abort_load_acquire(eng->h_abort) != 0u) return -301;

    AsStepDesc* h = eng->h_desc[slot];
    h->slot = slot;
    AsTpStepMeta meta{};
    uint64_t lseq = 0ULL;
    uint64_t deadline = 0ULL;
    {
        std::lock_guard<std::mutex> lk(eng->state_mu);
        const uint32_t ab = as_abort_load_acquire(eng->h_abort);
        const int32_t vrc = eng->validator.validate_and_commit(
            h, slot, eng->poisoned.load(std::memory_order_acquire), &meta, &lseq, ab);
        if (vrc != 0) return vrc;
        eng->slot_tokens[slot] = h->num_tokens;
        deadline = as_deadline_from_now_ms(eng->host_deadline_ms);
        eng->slot_deadline_ns[slot] = deadline;
    }
    *eng->h_tp_meta[slot] = meta;
    (void)cudaGetLastError();

    const int32_t nt = h->num_tokens, ndec = h->num_decode_rows, nps = h->num_prefill_seqs, nlr = h->num_logits_rows;
    int32_t max_plen = 0;
    for (int i = 0; i < nps; ++i) max_plen = std::max(max_plen, h->prefill_tok_len[i]);
    bool all_greedy = true;
    for (int i = 0; i < nlr; ++i) {
        if (h->sample_temp[i] > 1e-5f && h->sample_top_k[i] != 1) { all_greedy = false; break; }
    }
    const bool structural_decode = (eng->tp_size == 1)
        ? (nps == 0 && nt == ndec && nlr == ndec)
        : (nps == 0 && nt == ndec && nlr > 0);

    /* ---------------- TP=1 legacy single-GPU path ---------------- */
    if (eng->tp_size == 1) {
        AsRankState& rk = eng->ranks[0];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return as_trigger_poison_and_drain(eng, -21, true);
        rk.last_err = 0;
        cudaStream_t st = rk.compute_stream;
        if (cudaMemcpyAsync(rk.d_desc[slot], h, sizeof(AsStepDesc), cudaMemcpyHostToDevice, st) != cudaSuccess) {
            return as_trigger_poison_and_drain(eng, -24, true);
        }
        if (eng->test_hang_ms > 0) {
            k_spin_delay_ns<<<1, 1, 0, st>>>((uint64_t)eng->test_hang_ms * 1000000ULL, nullptr);
        }
        const bool want_cascade = (h->is_pure_decode == 2 && ndec >= 16);
        bool used_graph = false;
        if (eng->graphs_enabled && h->is_pure_decode > 0 && structural_decode) {
            for (int bi = 0; bi < kNumTpGraphBuckets; ++bi) {
                if (ndec <= kTpGraphBuckets[bi]) {
                    cudaGraphExec_t gx = (want_cascade && rk.decode_graphs_cascade[bi][slot])
                                         ? rk.decode_graphs_cascade[bi][slot] : rk.decode_graphs[bi][slot];
                    if (gx) {
                        if (cudaGraphLaunch(gx, st) != cudaSuccess) return as_trigger_poison_and_drain(eng, -26, true);
                        used_graph = true;
                    }
                    break;
                }
            }
        }
        if (!used_graph) {
            execute_forward_pass_tp1(eng, slot, nt, ndec, nps, max_plen, nlr, want_cascade);
        }
        if (rk.last_err != 0) return as_trigger_poison_and_drain(eng, rk.last_err, true);
        if (cudaGetLastError() != cudaSuccess) return as_trigger_poison_and_drain(eng, -20, true);
        if (nlr > 0 &&
            cudaMemcpyAsync(eng->h_res[slot]->sampled_tokens, rk.d_sampled[slot], (size_t)nlr * sizeof(int32_t),
                            cudaMemcpyDeviceToHost, st) != cudaSuccess) {
            return as_trigger_poison_and_drain(eng, -27, true);
        }
        if (cudaEventRecord(rk.ev_done[slot], st) != cudaSuccess) return as_trigger_poison_and_drain(eng, -28, true);
        {
            std::lock_guard<std::mutex> lk(eng->state_mu);
            eng->validator.publish_slot_in_flight(slot, lseq);
        }
        eng->last_step_transport.store(AS_TP_TRANSPORT_AUTO, std::memory_order_release);
        eng->last_step_schedule.store(AS_TP_SCHED_NONE, std::memory_order_release);
        eng->last_step_used_graph.store(used_graph ? 1 : 0, std::memory_order_release);
        return 0;
    }

    /* ---------------- TP=2 path ---------------- */
    const int32_t tp = eng->tp_size;
    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        rk.last_err = 0;
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return as_trigger_poison_and_drain(eng, -21, true);
        if (cudaMemcpyAsync(rk.d_desc[slot], h, sizeof(AsStepDesc), cudaMemcpyHostToDevice, rk.compute_stream) != cudaSuccess ||
            cudaMemcpyAsync(rk.d_tp_meta[slot], eng->h_tp_meta[slot], sizeof(AsTpStepMeta), cudaMemcpyHostToDevice, rk.compute_stream) != cudaSuccess) {
            return as_trigger_poison_and_drain(eng, -24, true);
        }
        if (r == 1 && eng->test_stall_rank1_ms > 0) {
            k_spin_delay_ns<<<1, 1, 0, rk.compute_stream>>>((uint64_t)eng->test_stall_rank1_ms * 1000000ULL, rk.h_abort_dev);
        }
        if (eng->test_hang_ms > 0) {
            /* Non-collective GPU stall: NOT abortable (h_abort == nullptr) on every rank, so only the
             * host deadline + bounded drain -> _exit(1) escalation can end it. */
            k_spin_delay_ns<<<1, 1, 0, rk.compute_stream>>>((uint64_t)eng->test_hang_ms * 1000000ULL, nullptr);
        }
    }

    const AsStepRoute rt = as_resolve_step_route(eng, nt, nlr, (h->is_pure_decode > 0 && structural_decode), all_greedy);
    int32_t rc = 0;
    bool used_graph = false;
    if (rt.use_graph && rt.bucket_idx >= 0) {
        bool have_all = true;
        for (int32_t r = 0; r < tp; ++r) have_all = have_all && (eng->ranks[r].decode_graphs[rt.bucket_idx][slot] != nullptr);
        if (have_all) {
            if (eng->test_threaded_graph_launch) {
                as_enqueue_all_ranks_parallel(eng, [&](int32_t r) {
                    AsRankState& rk = eng->ranks[r];
                    if (cudaGraphLaunch(rk.decode_graphs[rt.bucket_idx][slot], rk.compute_stream) != cudaSuccess) {
                        rk.last_err = -26;
                    }
                });
                for (int32_t r = 0; r < tp; ++r) {
                    if (eng->ranks[r].last_err != 0) return as_trigger_poison_and_drain(eng, eng->ranks[r].last_err, true);
                }
            } else {
                for (int32_t r = 0; r < tp; ++r) {
                    AsRankState& rk = eng->ranks[r];
                    if (cudaSetDevice(rk.dev_id) != cudaSuccess) return as_trigger_poison_and_drain(eng, -21, true);
                    if (cudaGraphLaunch(rk.decode_graphs[rt.bucket_idx][slot], rk.compute_stream) != cudaSuccess) {
                        return as_trigger_poison_and_drain(eng, -26, true);
                    }
                }
            }
            used_graph = true;
        }
    }
    if (!used_graph) {
        if (rt.schedule == AS_TP_SCHED_HOST_DMA) {
            rc = execute_tp_forward_staged_host_dma(eng, slot, nt, ndec, nps, max_plen, nlr, all_greedy, deadline);
        } else if (rt.schedule == AS_TP_SCHED_DMA_MB2) {
            as_enqueue_all_ranks_parallel(eng, [&](int32_t r) {
                execute_tp_forward_mb2_rank(eng, r, slot, rt.B_bucket, all_greedy);
            });
        } else {
            const int32_t sched = (rt.schedule == AS_TP_SCHED_FUSED) ? AS_TP_SCHED_FUSED : AS_TP_SCHED_DMA_SINGLE;
            as_enqueue_all_ranks_parallel(eng, [&](int32_t r) {
                execute_tp_forward_single_rank(eng, r, slot, nt, ndec, nps, max_plen, nlr,
                                               sched, rt.use_host_fused, all_greedy);
            });
        }
    } else if (all_greedy && nlr > 0) {
        rc = launch_tp_greedy_tail(eng, slot, nlr, rt.schedule);
    }
    for (int32_t r = 0; r < tp && rc == 0; ++r) {
        if (eng->ranks[r].last_err != 0) rc = eng->ranks[r].last_err;
    }
    if (rc == 0 && !all_greedy && nlr > 0) {
        rc = execute_tp_stochastic_tail(eng, slot, nlr, deadline);
    }
    if (rc == 0 && cudaGetLastError() != cudaSuccess) rc = -20;
    if (rc != 0) return as_trigger_poison_and_drain(eng, rc, true);

    AsRankState& r0 = eng->ranks[0];
    if (cudaSetDevice(r0.dev_id) != cudaSuccess) return as_trigger_poison_and_drain(eng, -21, true);
    if (nlr > 0 &&
        cudaMemcpyAsync(eng->h_res[slot]->sampled_tokens, r0.d_sampled[slot], (size_t)nlr * sizeof(int32_t),
                        cudaMemcpyDeviceToHost, r0.compute_stream) != cudaSuccess) {
        return as_trigger_poison_and_drain(eng, -27, true);
    }
    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return as_trigger_poison_and_drain(eng, -21, true);
        if (cudaEventRecord(rk.ev_done[slot], rk.compute_stream) != cudaSuccess) {
            return as_trigger_poison_and_drain(eng, -28, true);
        }
    }
    {
        std::lock_guard<std::mutex> lk(eng->state_mu);
        eng->validator.publish_slot_in_flight(slot, lseq);
    }
    eng->last_step_transport.store(rt.transport, std::memory_order_release);
    eng->last_step_schedule.store(rt.schedule, std::memory_order_release);
    eng->last_step_used_graph.store(used_graph ? 1 : 0, std::memory_order_release);
    return 0;
}

/* Bounded all-rank wait on ev_done[slot]; captures launch_seq generation before polling,
 * re-verifies slot_launch_seq == observed_gen && busy under state_mu on timeout and latches
 * poisoned/h_abort/AS_SLOT_ABORTED atomically BEFORE releasing state_mu, and commits completion
 * under state_mu ONLY if the slot still matches observed_gen && AS_SLOT_IN_FLIGHT. */
static int32_t as_engine_wait_step_tp_multi(AsEngine* eng, int32_t slot) {
    if (!eng || (uint32_t)slot >= AS_PIPELINE_SLOTS) return -1;
    uint64_t deadline = 0ULL;
    uint64_t observed_gen = 0ULL;
    for (;;) {
        AsSlotState s = AS_SLOT_IDLE;
        bool need_poison_abort = false;
        {
            std::lock_guard<std::mutex> lk(eng->state_mu);
            if (eng->poisoned.load(std::memory_order_acquire)) return -301;
            s = eng->validator.slot_state[slot];
            if (s == AS_SLOT_ABORTED) return -301;
            const uint64_t cur_gen = eng->validator.slot_launch_seq[slot];
            if (observed_gen == 0ULL) {
                observed_gen = cur_gen;
                deadline = eng->slot_deadline_ns[slot];
            } else if (cur_gen != observed_gen) {
                /* Generation observed_gen already completed and the slot was reused for a newer generation;
                 * never overwrite observed_gen or deadline with G+1. */
                if (as_abort_load_acquire(eng->h_abort) != 0u) {
                    as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                    eng->poisoned.store(true, std::memory_order_release);
                    as_abort_store_release(eng->h_abort, 1u);
                    eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                    need_poison_abort = true;
                } else {
                    return 0;
                }
            }
            if (!need_poison_abort && s != AS_SLOT_LAUNCHING && s != AS_SLOT_IN_FLIGHT) {
                /* AS_SLOT_IDLE or AS_SLOT_DONE: check h_abort under state_mu (matching poll_step) */
                if (as_abort_load_acquire(eng->h_abort) != 0u) {
                    as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                    eng->poisoned.store(true, std::memory_order_release);
                    as_abort_store_release(eng->h_abort, 1u);
                    eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                    need_poison_abort = true;
                } else {
                    return 0;
                }
            }
        }
        if (need_poison_abort) {
            return as_trigger_poison_and_drain(eng, -300, false);
        }
        if (s == AS_SLOT_LAUNCHING) {
            if (as_abort_load_acquire(eng->h_abort) != 0u) {
                {
                    std::lock_guard<std::mutex> lk(eng->state_mu);
                    as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                    eng->poisoned.store(true, std::memory_order_release);
                    as_abort_store_release(eng->h_abort, 1u);
                    eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                }
                return as_trigger_poison_and_drain(eng, -300, false);
            }
            if (as_monotonic_now_ns() >= deadline) {
                bool still_same_gen_busy = false;
                {
                    std::lock_guard<std::mutex> lk(eng->state_mu);
                    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
                    const AsSlotState cur = eng->validator.slot_state[slot];
                    if (cur == AS_SLOT_ABORTED) return -301;
                    still_same_gen_busy =
                        (eng->validator.slot_launch_seq[slot] == observed_gen) &&
                        (cur == AS_SLOT_LAUNCHING || cur == AS_SLOT_IN_FLIGHT);
                    if (still_same_gen_busy) {
                        as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                        eng->poisoned.store(true, std::memory_order_release);
                        as_abort_store_release(eng->h_abort, 1u);
                        eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                    }
                }
                if (!still_same_gen_busy) return 0;
                return as_trigger_poison_and_drain(eng, -300, false);
            }
            std::this_thread::yield();
            continue;
        }
        break;
    }
    cudaEvent_t evs[AS_TP_MAX_RANKS];
    int32_t devs[AS_TP_MAX_RANKS];
    for (int32_t r = 0; r < eng->tp_size; ++r) {
        evs[r] = eng->ranks[r].ev_done[slot];
        devs[r] = eng->ranks[r].dev_id;
    }
    const int32_t prc = as_poll_events_with_deadline(
        evs, devs, eng->tp_size, deadline, &eng->poisoned, eng->h_abort,
        &eng->validator.slot_launch_seq_atomic[slot], observed_gen);
    if (prc == 1) {
        /* Generation observed_gen already completed and the slot was reused for G+1;
         * re-check h_abort/poisoned under state_mu and return 0 without waiting on G+1. */
        bool need_poison_abort = false;
        {
            std::lock_guard<std::mutex> lk(eng->state_mu);
            if (eng->poisoned.load(std::memory_order_acquire)) return -301;
            if (eng->validator.slot_state[slot] == AS_SLOT_ABORTED) return -301;
            if (as_abort_load_acquire(eng->h_abort) != 0u) {
                as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                eng->poisoned.store(true, std::memory_order_release);
                as_abort_store_release(eng->h_abort, 1u);
                eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                need_poison_abort = true;
            }
        }
        if (need_poison_abort) {
            return as_trigger_poison_and_drain(eng, -300, false);
        }
        return 0;
    }
    if (prc != 0) {
        if (prc == -300 && as_abort_load_acquire(eng->h_abort) == 0u &&
            !eng->poisoned.load(std::memory_order_acquire)) {
            bool still_same_gen_busy = false;
            {
                std::lock_guard<std::mutex> lk(eng->state_mu);
                if (eng->poisoned.load(std::memory_order_acquire)) return -301;
                const AsSlotState cur = eng->validator.slot_state[slot];
                if (cur == AS_SLOT_ABORTED) return -301;
                still_same_gen_busy =
                    (eng->validator.slot_launch_seq[slot] == observed_gen) &&
                    (cur == AS_SLOT_LAUNCHING || cur == AS_SLOT_IN_FLIGHT);
                if (still_same_gen_busy) {
                    as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                    eng->poisoned.store(true, std::memory_order_release);
                    as_abort_store_release(eng->h_abort, 1u);
                    eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                }
            }
            if (!still_same_gen_busy) return 0;
        }
        if (prc == -300) {
            fprintf(stderr, "[AlienServe] Step wait aborted (slot=%d, h_abort=%u, poisoned=%d)\n", slot,
                    as_abort_load_acquire(eng->h_abort), (int)eng->poisoned.load());
        }
        return as_trigger_poison_and_drain(eng, prc, false);
    }
    {
        std::lock_guard<std::mutex> lk(eng->state_mu);
        if (eng->poisoned.load(std::memory_order_acquire)) return -301;
        if (eng->validator.slot_launch_seq[slot] == observed_gen &&
            eng->validator.slot_state[slot] == AS_SLOT_IN_FLIGHT) {
            const int32_t nout = eng->validator.slot_num_outputs[slot];
            eng->validator.mark_slot_done(slot);
            eng->h_res[slot]->num_outputs = nout;
            if (observed_gen > eng->last_completed_launch_seq) {
                eng->last_completed_launch_seq = observed_gen;
                eng->last_completed_tokens = eng->slot_tokens[slot];
                eng->last_completed_logits_rows = nout;
                eng->last_completed_slot = slot;
            }
        }
    }
    return 0;
}

static int32_t as_engine_poll_step_tp_multi(AsEngine* eng, int32_t slot) {
    if (!eng || (uint32_t)slot >= AS_PIPELINE_SLOTS) return -1;
    uint64_t deadline = 0ULL;
    uint64_t observed_gen = 0ULL;
    bool need_poison = false;
    bool is_done_non_inflight = false;
    bool is_launching_pending = false;
    {
        std::lock_guard<std::mutex> lk(eng->state_mu);
        if (eng->poisoned.load(std::memory_order_acquire)) return -301;
        const AsSlotState s = eng->validator.slot_state[slot];
        if (s == AS_SLOT_ABORTED) return -301;
        deadline = eng->slot_deadline_ns[slot];
        observed_gen = eng->validator.slot_launch_seq[slot];
        if (s == AS_SLOT_LAUNCHING) {
            if (as_abort_load_acquire(eng->h_abort) != 0u || as_monotonic_now_ns() >= deadline) {
                as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                eng->poisoned.store(true, std::memory_order_release);
                as_abort_store_release(eng->h_abort, 1u);
                eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                need_poison = true;
            } else {
                is_launching_pending = true;
            }
        } else if (s != AS_SLOT_IN_FLIGHT) {
            if (as_abort_load_acquire(eng->h_abort) != 0u) {
                as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                eng->poisoned.store(true, std::memory_order_release);
                as_abort_store_release(eng->h_abort, 1u);
                eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                need_poison = true;
            } else {
                is_done_non_inflight = true;
            }
        }
    }
    if (need_poison) return as_trigger_poison_and_drain(eng, -300, false);
    if (is_launching_pending) return 0;
    if (is_done_non_inflight) return 1;

    if (as_abort_load_acquire(eng->h_abort) != 0u) return as_trigger_poison_and_drain(eng, -300, false);
    for (int32_t r = 0; r < eng->tp_size; ++r) {
        if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess) return as_trigger_poison_and_drain(eng, -25, false);
        cudaError_t e = cudaEventQuery(eng->ranks[r].ev_done[slot]);
        if (e == cudaErrorNotReady) {
            if (as_monotonic_now_ns() >= deadline) {
                bool still_same_gen_busy = false;
                {
                    std::lock_guard<std::mutex> lk(eng->state_mu);
                    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
                    const AsSlotState cur = eng->validator.slot_state[slot];
                    if (cur == AS_SLOT_ABORTED) return -301;
                    still_same_gen_busy =
                        (eng->validator.slot_launch_seq[slot] == observed_gen) &&
                        (cur == AS_SLOT_LAUNCHING || cur == AS_SLOT_IN_FLIGHT);
                    if (still_same_gen_busy) {
                        as_publish_active_drain_ms(eng, as_compute_drain_budget_locked(eng));
                        eng->poisoned.store(true, std::memory_order_release);
                        as_abort_store_release(eng->h_abort, 1u);
                        eng->validator.slot_state[slot] = AS_SLOT_ABORTED;
                    }
                }
                if (!still_same_gen_busy) return 1;
                return as_trigger_poison_and_drain(eng, -300, false);
            }
            return 0;
        }
        if (e != cudaSuccess) return as_trigger_poison_and_drain(eng, -25, false);
    }
    /* Re-check h_abort and poisoned strictly AFTER cudaEventQuery returns all-done */
    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
    if (as_abort_load_acquire(eng->h_abort) != 0u) return as_trigger_poison_and_drain(eng, -300, false);
    {
        std::lock_guard<std::mutex> lk(eng->state_mu);
        if (eng->poisoned.load(std::memory_order_acquire)) return -301;
        if (eng->validator.slot_launch_seq[slot] == observed_gen &&
            eng->validator.slot_state[slot] == AS_SLOT_IN_FLIGHT) {
            const int32_t nout = eng->validator.slot_num_outputs[slot];
            eng->validator.mark_slot_done(slot);
            eng->h_res[slot]->num_outputs = nout;
            if (observed_gen > eng->last_completed_launch_seq) {
                eng->last_completed_launch_seq = observed_gen;
                eng->last_completed_tokens = eng->slot_tokens[slot];
                eng->last_completed_logits_rows = nout;
                eng->last_completed_slot = slot;
            }
        }
    }
    return 1;
}

/* ============================================================================
 * Quiescent Lock-Pinned Diagnostics
 * ============================================================================ */
static int32_t as_diag_admit_locked(AsEngine* eng) {
    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
    for (int s = 0; s < AS_PIPELINE_SLOTS; ++s) {
        if (eng->validator.is_slot_busy(s)) return -2;
    }
    return 0;
}

static int32_t as_engine_copy_logits_fp32_tp_multi(AsEngine* eng, int32_t logit_row, float* dst_host_fp32, int32_t vocab_size) {
    if (!eng || !dst_host_fp32) return -1;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    const int32_t arc = as_diag_admit_locked(eng);
    if (arc != 0) return arc;
    if (logit_row < 0 || logit_row >= eng->last_completed_logits_rows ||
        vocab_size <= 0 || vocab_size > eng->info.vocab_size) {
        return -1;
    }
    std::vector<__nv_bfloat16> buf;
    for (int32_t r = 0; r < eng->tp_size; ++r) {
        const AsRankState& rk = eng->ranks[r];
        const int32_t lo = rk.v_off;
        const int32_t hi = std::min(rk.v_off + rk.v_local, vocab_size);
        if (hi <= lo) continue;
        const size_t n = (size_t)(hi - lo);
        buf.resize(n);
        if (cudaSetDevice(rk.dev_id) != cudaSuccess ||
            cudaMemcpy(buf.data(), rk.d_logits_local + (size_t)logit_row * (size_t)rk.v_local, n * 2,
                       cudaMemcpyDeviceToHost) != cudaSuccess) {
            return -20;
        }
        for (size_t i = 0; i < n; ++i) dst_host_fp32[(size_t)lo + i] = __bfloat162float(buf[i]);
    }
    return 0;
}

extern "C" {

int32_t as_engine_verify_tp_parity(
    AsEngine* eng, int32_t num_hidden_rows, int32_t num_logits_rows,
    int32_t* out_mismatch_bits, int32_t* out_nonfinite_count
) {
    if (!eng || !out_mismatch_bits || !out_nonfinite_count) return -1;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    const int32_t arc = as_diag_admit_locked(eng);
    if (arc != 0) return arc;
    if (num_hidden_rows < 0 || num_hidden_rows > eng->last_completed_tokens ||
        num_logits_rows < 0 || num_logits_rows > eng->last_completed_logits_rows) {
        return -1;
    }
    const size_t H = (size_t)eng->info.hidden_size;
    int64_t mismatch = 0, nonfinite = 0;
    auto cmp_buffer = [&](size_t rows, __nv_bfloat16* AsRankState::*field) -> int32_t {
        if (rows == 0) return 0;
        const size_t n = rows * H;
        std::vector<uint16_t> ref(n), cur(n);
        for (int32_t r = 0; r < eng->tp_size; ++r) {
            const AsRankState& rk = eng->ranks[r];
            std::vector<uint16_t>& dst = (r == 0) ? ref : cur;
            if (cudaSetDevice(rk.dev_id) != cudaSuccess ||
                cudaMemcpy(dst.data(), rk.*field, n * 2, cudaMemcpyDeviceToHost) != cudaSuccess) {
                return -20;
            }
            for (size_t i = 0; i < n; ++i) {
                if ((dst[i] & 0x7F80u) == 0x7F80u) ++nonfinite;
                if (r > 0) mismatch += __builtin_popcount((unsigned)(dst[i] ^ ref[i]));
            }
        }
        return 0;
    };
    int32_t crc = cmp_buffer((size_t)num_hidden_rows, &AsRankState::d_hidden);
    if (crc == 0) crc = cmp_buffer((size_t)num_logits_rows, &AsRankState::d_logits_hidden);
    if (crc != 0) return crc;
    *out_mismatch_bits = (int32_t)std::min<int64_t>(mismatch, INT32_MAX);
    *out_nonfinite_count = (int32_t)std::min<int64_t>(nonfinite, INT32_MAX);
    return 0;
}

/* Verifies production AWQ dequant (FP32 oracle + FP16-then-BF16 serving path) across ALL rank shards.
 * ref_fp32 is the full unsharded fused projection in TP=1 row-major layout [rows, cols]. */
float as_engine_verify_awq_proj(
    AsEngine* eng, int32_t layer_idx, int32_t proj_id, const float* ref_fp32, int32_t rows, int32_t cols
) {
    if (!eng || !ref_fp32 || eng->info.quant_mode != AS_QUANT_AWQ_INT4 ||
        layer_idx < 0 || layer_idx >= eng->info.num_hidden_layers || proj_id < 0 || proj_id > 3) {
        return -1.0f;
    }
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (as_diag_admit_locked(eng) != 0) return -1.0f;
    const int32_t tp = eng->tp_size;
    const int32_t H = eng->info.hidden_size, FFN = eng->info.intermediate_size;
    const int32_t Qd = eng->info.num_attention_heads * AS_HEAD_DIM, KVd = eng->info.num_kv_heads * AS_HEAD_DIM;
    const int32_t Qd_l = Qd / tp, KVd_l = KVd / tp, FFN_l = FFN / tp;
    int32_t N_full = 0, K_full = 0;
    switch (proj_id) {
        case 0: N_full = Qd + 2 * KVd; K_full = H; break;
        case 1: N_full = H; K_full = Qd; break;
        case 2: N_full = 2 * FFN; K_full = H; break;
        default: N_full = H; K_full = FFN; break;
    }
    if (cols != K_full || rows <= 0 || rows > N_full || (tp > 1 && rows != N_full)) return -2.0f;

    /* Maps rank-local (n, k) -> full (row, col) */
    auto map_full = [&](int32_t r, int32_t n, int32_t k, int32_t* fr, int32_t* fc) {
        *fr = n; *fc = k;
        if (proj_id == 0) {
            if (n < Qd_l) *fr = r * Qd_l + n;
            else if (n < Qd_l + KVd_l) *fr = Qd + r * KVd_l + (n - Qd_l);
            else *fr = Qd + KVd + r * KVd_l + (n - Qd_l - KVd_l);
        } else if (proj_id == 2) {
            *fr = (n < FFN_l) ? (r * FFN_l + n) : (FFN + r * FFN_l + (n - FFN_l));
        } else if (proj_id == 1) {
            *fc = r * Qd_l + k;
        } else {
            *fc = r * FFN_l + k;
        }
    };

    float max_fp32_err = 0.0f, max_prod_err = 0.0f;
    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        const LayerWeights& lw = rk.layers[layer_idx];
        const AwqMatrix& m = (proj_id == 0) ? lw.awq_qkv : (proj_id == 1) ? lw.awq_o : (proj_id == 2) ? lw.awq_gate_up : lw.awq_down;
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -3.0f;
        const size_t ne = (size_t)m.N * (size_t)m.K;
        float* d_fp32 = nullptr;
        __nv_bfloat16* d_bf16 = nullptr;
        if (cudaMalloc(&d_fp32, ne * sizeof(float)) != cudaSuccess) return -3.0f;
        if (cudaMalloc(&d_bf16, ne * sizeof(__nv_bfloat16)) != cudaSuccess) { cudaFree(d_fp32); return -3.0f; }
        dim3 dgrd((unsigned)m.N, (unsigned)(((m.K / 8) + 255) / 256));
        k_awq_dequant_to_fp32<<<dgrd, 256, 0, rk.compute_stream>>>(d_fp32, m.qw, m.scales, m.zeros, m.N, m.K);
        k_awq_dequant_to_bf16<<<dgrd, 256, 0, rk.compute_stream>>>(d_bf16, m.qw, m.sz_row, m.N, m.K);
        std::vector<float> h32(ne);
        std::vector<__nv_bfloat16> hbf(ne);
        bool ok = cudaGetLastError() == cudaSuccess && cudaStreamSynchronize(rk.compute_stream) == cudaSuccess &&
                  cudaMemcpy(h32.data(), d_fp32, ne * sizeof(float), cudaMemcpyDeviceToHost) == cudaSuccess &&
                  cudaMemcpy(hbf.data(), d_bf16, ne * sizeof(__nv_bfloat16), cudaMemcpyDeviceToHost) == cudaSuccess;
        cudaFree(d_fp32);
        cudaFree(d_bf16);
        if (!ok) return -7.0f;
        const int32_t n_lim = (tp == 1) ? std::min(rows, m.N) : m.N;
        for (int32_t n = 0; n < n_lim; ++n) {
            for (int32_t k = 0; k < m.K; ++k) {
                int32_t fr = 0, fc = 0;
                map_full(r, n, k, &fr, &fc);
                const float ref = ref_fp32[(size_t)fr * (size_t)cols + (size_t)fc];
                const float v32 = h32[(size_t)n * m.K + k];
                const float vbf = __bfloat162float(hbf[(size_t)n * m.K + k]);
                if (!std::isfinite(ref) || !std::isfinite(v32) || !std::isfinite(vbf)) return -5.0f;
                max_fp32_err = std::max(max_fp32_err, fabsf(v32 - ref));
                const float ref_f16_bf = __bfloat162float(__float2bfloat16(__half2float(__float2half(ref))));
                if (!std::isfinite(ref_f16_bf)) return -5.0f;
                max_prod_err = std::max(max_prod_err, fabsf(vbf - ref_f16_bf));
            }
        }
    }
    if (max_fp32_err > 1e-6f) return -4.0f - max_fp32_err;
    return max_prod_err;
}


/* Quiescent diagnostic: runs the PRODUCTION AWQ linear dispatch of run_linear_rank (M=1 lop3 GEMV,
 * M=2..384 Marlin V4 + split-K reduce, M>384 dequant->BF16 + cuBLASLt) for projection proj_id
 * (0=qkv,1=o,2=gate_up,3=down) of layer_idx on EVERY rank, for M rows of input x (host FP32,
 * row-major [M, K_full], rounded to BF16 exactly like serving activations). Writes the full unsharded
 * output [M, N_full] in TP=1 row order to y_out: column-parallel shards are scattered back to their
 * full rows, row-parallel BF16 partials are summed in FP32 in ascending rank order (the AR order). */
int32_t as_engine_verify_awq_gemm(
    AsEngine* eng, int32_t layer_idx, int32_t proj_id, int32_t M, const float* x_fp32, float* y_out
) {
    if (!eng || !x_fp32 || !y_out || eng->info.quant_mode != AS_QUANT_AWQ_INT4 ||
        layer_idx < 0 || layer_idx >= eng->info.num_hidden_layers || proj_id < 0 || proj_id > 3 ||
        M < 1 || M > 512) {
        return -1;
    }
    std::lock_guard<std::mutex> lk(eng->state_mu);
    const int32_t arc = as_diag_admit_locked(eng);
    if (arc != 0) return arc;
    const int32_t tp = eng->tp_size;
    const int32_t H = eng->info.hidden_size, FFN = eng->info.intermediate_size;
    const int32_t Qd = eng->info.num_attention_heads * AS_HEAD_DIM, KVd = eng->info.num_kv_heads * AS_HEAD_DIM;
    const int32_t Qd_l = Qd / tp, KVd_l = KVd / tp, FFN_l = FFN / tp;
    int32_t N_full = 0, K_full = 0;
    switch (proj_id) {
        case 0: N_full = Qd + 2 * KVd; K_full = H; break;
        case 1: N_full = H; K_full = Qd; break;
        case 2: N_full = 2 * FFN; K_full = H; break;
        default: N_full = H; K_full = FFN; break;
    }
    const bool col_par = (proj_id == 0 || proj_id == 2);
    std::fill(y_out, y_out + (size_t)M * (size_t)N_full, 0.0f);

    for (int32_t r = 0; r < tp; ++r) {
        AsRankState& rk = eng->ranks[r];
        const LayerWeights& lw = rk.layers[layer_idx];
        const AwqMatrix& m = (proj_id == 0) ? lw.awq_qkv : (proj_id == 1) ? lw.awq_o : (proj_id == 2) ? lw.awq_gate_up : lw.awq_down;
        const int32_t N = m.N, K = m.K;
        const int32_t k_off = col_par ? 0 : r * K;
        const int32_t rows_alloc = std::max(M, as_cublaslt_m_eff(M));
        std::vector<__nv_bfloat16> hx((size_t)rows_alloc * (size_t)K, __float2bfloat16(0.0f));
        for (int32_t i = 0; i < M; ++i) {
            for (int32_t k = 0; k < K; ++k) {
                hx[(size_t)i * K + k] = __float2bfloat16(x_fp32[(size_t)i * K_full + (size_t)(k_off + k)]);
            }
        }
        if (cudaSetDevice(rk.dev_id) != cudaSuccess) return -3;
        __nv_bfloat16* d_x = nullptr;
        __nv_bfloat16* d_y = nullptr;
        AsStepDesc* d_desc_tmp = nullptr;
        const size_t bx = hx.size() * sizeof(__nv_bfloat16);
        const size_t by = (size_t)rows_alloc * (size_t)N * sizeof(__nv_bfloat16);
        bool ok = cudaMalloc(&d_x, bx) == cudaSuccess && cudaMalloc(&d_y, by) == cudaSuccess &&
                  cudaMalloc(&d_desc_tmp, sizeof(AsStepDesc)) == cudaSuccess &&
                  cudaMemsetAsync(d_desc_tmp, 0, sizeof(AsStepDesc), rk.compute_stream) == cudaSuccess &&
                  cudaMemsetAsync(d_y, 0, by, rk.compute_stream) == cudaSuccess &&
                  cudaMemcpyAsync(d_x, hx.data(), bx, cudaMemcpyHostToDevice, rk.compute_stream) == cudaSuccess &&
                  cudaMemcpyAsync(reinterpret_cast<uint8_t*>(d_desc_tmp) + offsetof(AsStepDesc, num_tokens), &M,
                                  sizeof(int32_t), cudaMemcpyHostToDevice, rk.compute_stream) == cudaSuccess;
        std::vector<__nv_bfloat16> hy((size_t)M * (size_t)N);
        if (ok) {
            rk.last_err = 0;
            run_linear_rank(eng, rk, d_y, d_x, nullptr, &m, d_desc_tmp, M, 0, N, K);
            ok = rk.last_err == 0 && cudaGetLastError() == cudaSuccess &&
                 cudaStreamSynchronize(rk.compute_stream) == cudaSuccess &&
                 cudaMemcpy(hy.data(), d_y, hy.size() * sizeof(__nv_bfloat16), cudaMemcpyDeviceToHost) == cudaSuccess;
            rk.last_err = 0;
        }
        cudaFree(d_x);
        cudaFree(d_y);
        cudaFree(d_desc_tmp);
        if (!ok) return -7;
        for (int32_t i = 0; i < M; ++i) {
            for (int32_t n = 0; n < N; ++n) {
                int32_t fr = n;
                if (proj_id == 0) {
                    if (n < Qd_l) fr = r * Qd_l + n;
                    else if (n < Qd_l + KVd_l) fr = Qd + r * KVd_l + (n - Qd_l);
                    else fr = Qd + KVd + r * KVd_l + (n - Qd_l - KVd_l);
                } else if (proj_id == 2) {
                    fr = (n < FFN_l) ? (r * FFN_l + n) : (FFN + r * FFN_l + (n - FFN_l));
                }
                const float v = __bfloat162float(hy[(size_t)i * N + n]);
                if (!std::isfinite(v)) return -5;
                if (col_par) y_out[(size_t)i * N_full + fr] = v;
                else y_out[(size_t)i * N_full + fr] += v;
            }
        }
    }
    return 0;
}

static int64_t as_engine_gpu_mem_used_tp_multi(AsEngine* eng) {
    if (!eng) return -1;
    int64_t used = 0;
    for (int32_t r = 0; r < eng->tp_size; ++r) {
        size_t free_b = 0, total_b = 0;
        if (cudaSetDevice(eng->ranks[r].dev_id) != cudaSuccess || cudaMemGetInfo(&free_b, &total_b) != cudaSuccess) return -1;
        used += (int64_t)(total_b - free_b);
    }
    return used;
}

/* ============================================================================
 * Additive TP C-ABI: info, slot release
 * ============================================================================ */
int32_t as_engine_get_tp_info(AsEngine* eng, AsTpInfo* out) {
    if (!eng || !out || out->struct_size != (uint32_t)sizeof(AsTpInfo)) return -1;
    out->abi_version = AS_TP_ABI_VERSION;
    out->tp_size = eng->tp_size;
    out->requested_transport = eng->tp_cfg.transport_mode;
    out->active_small_transport = eng->active_small_transport;
    out->tp_graph_mode = eng->tp_graph_mode;
    out->mb_overlap_enabled = eng->mb_overlap_enabled ? 1 : 0;
    out->ar_cutoff_bytes = eng->ar_cutoff_bytes;
    out->p2p_all_pairs = eng->p2p_all_pairs ? 1 : 0;
    out->poisoned = eng->poisoned.load(std::memory_order_acquire) ? 1 : 0;
    out->last_step_transport = eng->last_step_transport.load(std::memory_order_acquire);
    out->last_step_schedule = eng->last_step_schedule.load(std::memory_order_acquire);
    out->total_gpu_mem_bytes = eng->info.weight_bytes + eng->info.kv_cache_bytes + eng->info.scratch_bytes;
    return 0;
}

int32_t as_engine_clear_seq_slot(AsEngine* eng, int32_t seq_slot) {
    if (!eng || seq_slot < 0 || seq_slot >= AS_MAX_BATCH) return -1;
    if (!eng->use_tp_engine) return 0;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    return eng->validator.clear_seq_slot(seq_slot, eng->poisoned.load(std::memory_order_acquire));
}

/* Additive diagnostic (declared in the additive TP section of alien_serve_cuda.h): startup self-test outcomes. */
int32_t as_engine_get_tp_selftest_info(
    AsEngine* eng, int32_t* out_u64_atomic_ok, int32_t* out_peer_dma_qualified, int32_t* out_max_fused_rows
) {
    if (!eng) return -1;
    if (out_u64_atomic_ok) *out_u64_atomic_ok = eng->u64_atomic_ok ? 1 : 0;
    if (out_peer_dma_qualified) *out_peer_dma_qualified = eng->peer_dma_qualified ? 1 : 0;
    if (out_max_fused_rows) *out_max_fused_rows = eng->max_fused_rows;
    return 0;
}

int32_t as_engine_last_step_used_graph(AsEngine* eng) {
    if (!eng) return -1;
    return eng->last_step_used_graph.load(std::memory_order_acquire);
}

int32_t as_engine_test_sample_rows(
    const uint16_t* logits_bf16_bits,
    int32_t         num_rows,
    int32_t         vocab_size,
    const float*    sample_temp,
    const float*    sample_top_p,
    const int32_t*  sample_top_k,
    const uint64_t* sample_seed,
    const int32_t*  sample_abs_pos,
    int32_t*        out_sampled_tokens
) {
    if (!logits_bf16_bits || !sample_temp || !sample_top_p || !sample_top_k ||
        !sample_seed || !sample_abs_pos || !out_sampled_tokens) {
        return -1;
    }
    if (num_rows <= 0 || num_rows > AS_MAX_BATCH || vocab_size <= 0 || vocab_size > 2097152) {
        return -1;
    }
    if (cudaSetDevice(0) != cudaSuccess) return -21;

    AsStepDesc h_desc{};
    h_desc.num_logits_rows = num_rows;
    for (int32_t r = 0; r < num_rows; ++r) {
        h_desc.sample_temp[r]    = sample_temp[r];
        h_desc.sample_top_p[r]   = sample_top_p[r];
        h_desc.sample_top_k[r]   = sample_top_k[r];
        h_desc.sample_seed[r]    = sample_seed[r];
        h_desc.sample_abs_pos[r] = sample_abs_pos[r];
    }

    const size_t logits_bytes = (size_t)num_rows * (size_t)vocab_size * sizeof(uint16_t);
    const size_t out_bytes    = (size_t)num_rows * sizeof(int32_t);
    __nv_bfloat16* d_logits = nullptr;
    AsStepDesc*    d_desc   = nullptr;
    int32_t*       d_out    = nullptr;
    bool ok = (cudaMalloc(&d_logits, logits_bytes) == cudaSuccess &&
               cudaMalloc(&d_desc, sizeof(AsStepDesc)) == cudaSuccess &&
               cudaMalloc(&d_out, out_bytes) == cudaSuccess &&
               cudaMemcpy(d_logits, logits_bf16_bits, logits_bytes, cudaMemcpyHostToDevice) == cudaSuccess &&
               cudaMemcpy(d_desc, &h_desc, sizeof(AsStepDesc), cudaMemcpyHostToDevice) == cudaSuccess);
    if (ok) {
        k_sample_rows_tp_finite<<<num_rows, 512, 0, nullptr>>>(d_out, d_logits, d_desc, vocab_size);
        ok = (cudaGetLastError() == cudaSuccess &&
              cudaDeviceSynchronize() == cudaSuccess &&
              cudaMemcpy(out_sampled_tokens, d_out, out_bytes, cudaMemcpyDeviceToHost) == cudaSuccess);
    }
    if (d_logits) cudaFree(d_logits);
    if (d_desc)   cudaFree(d_desc);
    if (d_out)    cudaFree(d_out);
    return ok ? 0 : -20;
}

} /* extern "C" (TP diagnostics) */

extern "C" {

/* ============================================================================
 * Unified Public C-ABI Dispatchers (Single-GPU Wave 3 + Multi-GPU TP=2 Wave 1)
 * ============================================================================ */
AsEngine* as_engine_create_ex(
    const char*       model_dir,
    float             gpu_mem_util,
    int32_t           max_kv_blocks,
    int32_t           enable_graphs,
    const AsTpConfig* tp_cfg,
    AsModelInfo*      out_info,
    AsTpInfo*         out_tp_info
) {
    if (out_tp_info && out_tp_info->struct_size != (uint32_t)sizeof(AsTpInfo)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] Invalid out_tp_info.struct_size=%u (expected %zu)\n",
                out_tp_info->struct_size, sizeof(AsTpInfo));
        return nullptr;
    }
    if (tp_cfg == nullptr) {
        AsEngine* eng = as_engine_create_single_gpu(model_dir, gpu_mem_util, max_kv_blocks, enable_graphs, out_info);
        if (eng && out_tp_info) as_engine_get_tp_info(eng, out_tp_info);
        return eng;
    }
    return as_engine_create_tp_multi(model_dir, gpu_mem_util, max_kv_blocks, enable_graphs, tp_cfg, out_info, out_tp_info);
}

AsEngine* as_engine_create(
    const char*  model_dir,
    float        gpu_mem_util,
    int32_t      max_kv_blocks,
    int32_t      enable_graphs,
    AsModelInfo* out_info
) {
    return as_engine_create_single_gpu(model_dir, gpu_mem_util, max_kv_blocks, enable_graphs, out_info);
}

void as_engine_destroy(AsEngine* eng) {
    if (!eng) return;
    if (eng->use_tp_engine) as_engine_destroy_tp_multi(eng);
    else                    as_engine_destroy_single_gpu(eng);
}

AsStepDesc* as_engine_get_desc_buf(AsEngine* eng, int32_t slot) {
    return (eng && (uint32_t)slot < AS_PIPELINE_SLOTS) ? eng->h_desc[slot] : nullptr;
}

AsStepResult* as_engine_get_result_buf(AsEngine* eng, int32_t slot) {
    return (eng && (uint32_t)slot < AS_PIPELINE_SLOTS) ? eng->h_res[slot] : nullptr;
}

int32_t as_engine_launch_step(AsEngine* eng, int32_t slot) {
    if (!eng || (uint32_t)slot >= AS_PIPELINE_SLOTS) return -1;
    if (eng->slot_bad[slot]) return -16;
    if (eng->use_tp_engine) return as_engine_launch_step_tp_multi(eng, slot);
    return as_engine_launch_step_single_gpu(eng, slot);
}

int32_t as_engine_wait_step(AsEngine* eng, int32_t slot) {
    if (!eng || (uint32_t)slot >= AS_PIPELINE_SLOTS) return -1;
    if (eng->use_tp_engine) return as_engine_wait_step_tp_multi(eng, slot);
    return as_engine_wait_step_single_gpu(eng, slot);
}

int32_t as_engine_poll_step(AsEngine* eng, int32_t slot) {
    if (!eng || (uint32_t)slot >= AS_PIPELINE_SLOTS) return -1;
    if (eng->use_tp_engine) return as_engine_poll_step_tp_multi(eng, slot);
    return as_engine_poll_step_single_gpu(eng, slot);
}

int32_t as_engine_copy_logits_fp32(AsEngine* eng, int32_t logit_row, float* dst_host_fp32, int32_t vocab_size) {
    if (!eng) return -1;
    if (eng->use_tp_engine) return as_engine_copy_logits_fp32_tp_multi(eng, logit_row, dst_host_fp32, vocab_size);
    return as_engine_copy_logits_fp32_single_gpu(eng, logit_row, dst_host_fp32, vocab_size);
}

float as_engine_verify_awq_dequant(AsEngine* eng, int32_t layer_idx, const float* ref_fp32_q_weight, int32_t rows, int32_t cols) {
    if (!eng) return -1.0f;
    if (eng->use_tp_engine) return as_engine_verify_awq_proj(eng, layer_idx, 0, ref_fp32_q_weight, rows, cols);
    return as_engine_verify_awq_dequant_single_gpu(eng, layer_idx, ref_fp32_q_weight, rows, cols);
}

int64_t as_engine_gpu_mem_used(AsEngine* eng) {
    if (!eng) return 0;
    if (eng->use_tp_engine) return as_engine_gpu_mem_used_tp_multi(eng);
    return as_engine_gpu_mem_used_single_gpu(eng);
}

/* ============================================================================
 * Flat Int64 FFI Helpers for Pure-Alien (.aln) extern-c Calls
 * Combines 100% of a5ccc20bb4/136ddd10a0/b23bec2584 hardening (slot_bad -16,
 * AlienFSM, in-graph SpecDecode) AND 100% of Wave 1 TP=2 FFI controls.
 * ============================================================================ */
int64_t as_ffi_create(const char* model_dir, int64_t mem_util_milli, int64_t max_kv_blocks, int64_t enable_graphs) {
    if (!model_dir || mem_util_milli <= 0 || mem_util_milli > 1000 ||
        max_kv_blocks < 0 || max_kv_blocks > INT32_MAX) {
        return 0;
    }
    AsModelInfo info{};
    float util = (float)mem_util_milli / 1000.0f;
    AsEngine* eng = as_engine_create(model_dir, util, (int32_t)max_kv_blocks, (int32_t)(enable_graphs != 0), &info);
    return (int64_t)(uintptr_t)eng;
}

int64_t as_ffi_create_tp(
    const char* model_dir,
    int64_t     mem_util_milli,
    int64_t     max_kv_blocks,
    int64_t     enable_graphs,
    int64_t     tp_size,
    int64_t     transport_mode,
    int64_t     enable_mb_overlap,
    const char* devices_csv
) {
    AsValidatedFfiTpArgs a{};
    if (!as_validate_raw_ffi_tp_args(mem_util_milli, max_kv_blocks, enable_graphs, tp_size, transport_mode,
                                     enable_mb_overlap, &a)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] Invalid raw FFI TP create arguments\n");
        return 0;
    }
    AsTpConfig cfg{};
    cfg.struct_size       = (uint32_t)sizeof(AsTpConfig);
    cfg.abi_version       = AS_TP_ABI_VERSION;
    cfg.tp_size           = a.tp_size;
    cfg.transport_mode    = a.transport_mode;
    cfg.enable_mb_overlap = a.enable_mb_overlap;
    int32_t ndev = 0;
    if (!as_parse_devices_csv(devices_csv, AS_TP_MAX_RANKS, cfg.device_ids, &ndev)) {
        fprintf(stderr, "[AlienServe FAIL-CLOSED] Invalid --tp-devices list\n");
        return 0;
    }
    cfg.num_device_ids = ndev;
    cfg.ar_cutoff_bytes = 0;
    cfg.timeout_ms = 0;
    AsModelInfo info{};
    AsEngine* eng = as_engine_create_ex(model_dir, a.gpu_mem_util, a.max_kv_blocks, a.enable_graphs, &cfg, &info, nullptr);
    return (int64_t)(uintptr_t)eng;
}

int64_t as_ffi_get_tp_info(int64_t handle, int64_t field_idx) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng) return -1;
    AsTpInfo ti{};
    ti.struct_size = (uint32_t)sizeof(AsTpInfo);
    if (as_engine_get_tp_info(eng, &ti) != 0) return -1;
    switch (field_idx) {
        case 0:  return ti.tp_size;
        case 1:  return ti.requested_transport;
        case 2:  return ti.active_small_transport;
        case 3:  return ti.tp_graph_mode;
        case 4:  return ti.mb_overlap_enabled;
        case 5:  return ti.ar_cutoff_bytes;
        case 6:  return ti.p2p_all_pairs;
        case 7:  return ti.poisoned;
        case 8:  return ti.total_gpu_mem_bytes;
        case 9:  return ti.last_step_transport;
        case 10: return ti.last_step_schedule;
        default: return -1;
    }
}

int64_t as_ffi_clear_seq_slot(int64_t handle, int64_t seq_slot) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || seq_slot < 0 || seq_slot >= AS_MAX_BATCH) return -1;
    return as_engine_clear_seq_slot(eng, (int32_t)seq_slot);
}

void as_ffi_destroy(int64_t handle) { as_engine_destroy((AsEngine*)(uintptr_t)handle); }

int64_t as_ffi_get_info(int64_t handle, int64_t field_idx) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng) return -1;
    const AsModelInfo& inf = eng->info;
    switch (field_idx) {
        case 0: return inf.arch;
        case 1: return inf.quant_mode;
        case 2: return inf.num_kv_blocks;
        case 3: return inf.kv_capacity_tokens;
        case 4: return inf.vocab_size;
        case 5: return inf.max_position_emb;
        case 6: return inf.num_eos_ids;
        case 7: return inf.eos_ids[0];
        case 8: return inf.eos_ids[1];
        case 9: return inf.eos_ids[2];
        case 14: return inf.eos_ids[3];
        case 10: return inf.weight_bytes;
        case 11: return inf.kv_cache_bytes;
        case 12: return (int64_t)llround(inf.load_time_ms);
        case 13: return (int64_t)llround(inf.graph_capture_ms);
        default: return -1;
    }
}

void as_ffi_reset_step(int64_t handle, int64_t slot, int64_t is_pure_decode) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS) return;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (eng->use_tp_engine && eng->validator.is_slot_busy((int32_t)slot)) return;
    AsStepDesc* h = eng->h_desc[slot];
    h->slot = (int32_t)slot;
    h->is_pure_decode = (is_pure_decode == 2) ? 2 : (is_pure_decode != 0 ? 1 : 0);
    h->num_tokens = 0;
    h->num_decode_rows = 0;
    h->num_prefill_seqs = 0;
    h->num_logits_rows = 0;
    h->num_block_deltas = 0;
    h->max_kv_len = 0;
    h->num_fsm_binds = 0;
    h->fsm_active = 0;
    h->spec_k = 0;
    eng->slot_bad[slot] = false;
    if (!eng->use_tp_engine) {
        std::memset(eng->h_fsm_bind_pos[slot], -1, sizeof(eng->h_fsm_bind_pos[slot]));
    }
}

void as_ffi_set_pure_decode(int64_t handle, int64_t slot, int64_t is_pure_decode) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS) return;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (eng->use_tp_engine && eng->validator.is_slot_busy((int32_t)slot)) return;
    eng->h_desc[slot]->is_pure_decode = (is_pure_decode == 2) ? 2 : (is_pure_decode != 0 ? 1 : 0);
}

int64_t as_ffi_unix_time_sec(void) {
    return (int64_t)time(nullptr);
}

int64_t as_ffi_add_block_delta(int64_t handle, int64_t slot, int64_t seq_slot, int64_t logical_blk, int64_t phys_blk) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS) return -1;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
    if (eng->use_tp_engine && eng->validator.is_slot_busy((int32_t)slot)) return -12;
    if ((uint64_t)seq_slot >= AS_MAX_BATCH || (uint64_t)logical_blk >= AS_MAX_BLOCKS_PER_SEQ ||
        phys_blk < 0 || phys_blk >= eng->info.num_kv_blocks) {
        eng->slot_bad[slot] = true;
        return -2;
    }
    AsStepDesc* h = eng->h_desc[slot];
    if (h->num_block_deltas >= AS_MAX_BLOCK_DELTAS) { eng->slot_bad[slot] = true; return -1; }
    AsBlockDelta& d = h->block_deltas[h->num_block_deltas++];
    d.seq_slot = (int16_t)seq_slot;
    d.logical_block = (int16_t)logical_blk;
    d.physical_block = (int32_t)phys_blk;
    return 0;
}

int64_t as_ffi_add_token(int64_t handle, int64_t slot, int64_t tok_id, int64_t pos, int64_t seq_slot, int64_t prev_out_idx) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS) return -1;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
    if (eng->use_tp_engine && eng->validator.is_slot_busy((int32_t)slot)) return -12;
    if (pos < 0 || pos > INT32_MAX || (uint64_t)seq_slot >= AS_MAX_BATCH ||
        prev_out_idx < -1 || prev_out_idx >= AS_MAX_BATCH ||
        (prev_out_idx < 0 && (tok_id < 0 || tok_id >= eng->info.vocab_size))) {
        eng->slot_bad[slot] = true;
        return -2;
    }
    AsStepDesc* h = eng->h_desc[slot];
    if (h->num_tokens >= AS_MAX_TOKENS) { eng->slot_bad[slot] = true; return -1; }
    int32_t idx = h->num_tokens++;
    h->token_ids[idx] = (prev_out_idx < 0) ? (int32_t)tok_id : 0;
    h->token_pos[idx] = (int32_t)pos;
    h->token_seq_slot[idx] = (int32_t)seq_slot;
    h->token_prev_out[idx] = (int32_t)prev_out_idx;
    return idx;
}

int64_t as_ffi_add_decode_row(int64_t handle, int64_t slot, int64_t seq_slot, int64_t kv_len) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS) return -1;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
    if (eng->use_tp_engine && eng->validator.is_slot_busy((int32_t)slot)) return -12;
    if ((uint64_t)seq_slot >= AS_MAX_BATCH || kv_len <= 0 || kv_len > INT32_MAX) {
        eng->slot_bad[slot] = true;
        return -2;
    }
    AsStepDesc* h = eng->h_desc[slot];
    if (h->num_decode_rows >= AS_MAX_BATCH) { eng->slot_bad[slot] = true; return -1; }
    int32_t r = h->num_decode_rows++;
    h->decode_seq_slot[r] = (int32_t)seq_slot;
    h->decode_kv_len[r] = (int32_t)kv_len;
    if ((int32_t)kv_len > h->max_kv_len) h->max_kv_len = (int32_t)kv_len;
    return 0;
}

int64_t as_ffi_add_prefill_seq(int64_t handle, int64_t slot, int64_t seq_slot, int64_t tok_off, int64_t tok_len, int64_t kv_len) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS) return -1;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
    if (eng->use_tp_engine && eng->validator.is_slot_busy((int32_t)slot)) return -12;
    if ((uint64_t)seq_slot >= AS_MAX_BATCH || tok_off < 0 || tok_off > AS_MAX_TOKENS ||
        tok_len <= 0 || tok_len > AS_MAX_TOKENS || kv_len <= 0 || kv_len > INT32_MAX) {
        eng->slot_bad[slot] = true;
        return -2;
    }
    AsStepDesc* h = eng->h_desc[slot];
    if (h->num_prefill_seqs >= AS_MAX_BATCH) { eng->slot_bad[slot] = true; return -1; }
    int32_t p = h->num_prefill_seqs++;
    h->prefill_seq_slot[p] = (int32_t)seq_slot;
    h->prefill_tok_off[p] = (int32_t)tok_off;
    h->prefill_tok_len[p] = (int32_t)tok_len;
    h->prefill_kv_len[p] = (int32_t)kv_len;
    return 0;
}

int64_t as_ffi_add_logits_row(int64_t handle, int64_t slot, int64_t tok_idx, int64_t temp_milli, int64_t top_p_milli,
                              int64_t top_k, int64_t seed, int64_t abs_pos) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS) return -1;
    std::lock_guard<std::mutex> lk(eng->state_mu);
    if (eng->poisoned.load(std::memory_order_acquire)) return -301;
    if (eng->use_tp_engine && eng->validator.is_slot_busy((int32_t)slot)) return -12;
    if ((uint64_t)tok_idx >= AS_MAX_TOKENS || temp_milli < 0 || temp_milli > 1000000 ||
        top_p_milli <= 0 || top_p_milli > 1000 || top_k < 0 || top_k > INT32_MAX ||
        abs_pos < 0 || abs_pos > INT32_MAX) {
        eng->slot_bad[slot] = true;
        return -2;
    }
    AsStepDesc* h = eng->h_desc[slot];
    if (h->num_logits_rows >= AS_MAX_BATCH) { eng->slot_bad[slot] = true; return -1; }
    int32_t lr = h->num_logits_rows++;
    h->logits_tok_idx[lr] = (int32_t)tok_idx;
    h->sample_temp[lr] = (float)temp_milli / 1000.0f;
    h->sample_top_p[lr] = (float)top_p_milli / 1000.0f;
    h->sample_top_k[lr] = (int32_t)top_k;
    h->sample_seed[lr] = (uint64_t)seed;
    h->sample_abs_pos[lr] = (int32_t)abs_pos;
    return 0;
}

int64_t as_ffi_max_block_deltas(void) { return AS_MAX_BLOCK_DELTAS; }
int64_t as_ffi_max_blocks_per_seq(void) { return AS_MAX_BLOCKS_PER_SEQ; }

int64_t as_ffi_compile_fsm(int64_t handle, const char* schema_json) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || !schema_json || eng->use_tp_engine) return -1;
    return (int64_t)eng->fsm.get_or_compile(std::string(schema_json), true);
}

void as_ffi_fsm_release(int64_t handle, int64_t schema_id) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || eng->use_tp_engine || schema_id < 0 || schema_id >= AS_FSM_MAX_SCHEMAS) return;
    eng->fsm.release_ref((int32_t)schema_id);
}

int64_t as_ffi_bind_fsm(int64_t handle, int64_t slot, int64_t seq_slot, int64_t schema_id, int64_t init_state) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS || eng->use_tp_engine) return -1;
    if ((uint64_t)seq_slot >= AS_MAX_BATCH) { eng->slot_bad[slot] = true; return -1; }
    AsStepDesc* h = eng->h_desc[slot];
    if (schema_id < -1 || schema_id >= AS_FSM_MAX_SCHEMAS ||
        init_state < AS_FSM_INIT_START || init_state > INT32_MAX) {
        eng->slot_bad[slot] = true;
        return -3;
    }
    if (schema_id >= 0) {
        std::lock_guard<std::mutex> lk(eng->fsm.mu);
        if (!eng->fsm.slots[schema_id].valid) { eng->slot_bad[slot] = true; return -3; }
    }
    int32_t found = eng->h_fsm_bind_pos[slot][seq_slot];
    if (found < 0 || found >= h->num_fsm_binds || h->fsm_binds[found].seq_slot != (int16_t)seq_slot) {
        if (h->num_fsm_binds >= AS_MAX_BATCH) { eng->slot_bad[slot] = true; return -2; }
        found = h->num_fsm_binds++;
        eng->h_fsm_bind_pos[slot][seq_slot] = found;
    }
    AsFsmBind& fb = h->fsm_binds[found];
    fb.seq_slot = (int16_t)seq_slot;
    fb.schema_id = (int16_t)schema_id;
    fb.init_state = (int32_t)init_state;
    return 0;
}

int64_t as_ffi_fsm_start_state(int64_t handle, int64_t schema_id) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || eng->use_tp_engine || schema_id < 0 || schema_id >= AS_FSM_MAX_SCHEMAS) return -1;
    std::lock_guard<std::mutex> lk(eng->fsm.mu);
    if (!eng->fsm.slots[schema_id].valid) return -1;
    return (int64_t)eng->fsm.slots[schema_id].start_state;
}

int64_t as_ffi_fsm_advance_host(int64_t handle, int64_t schema_id, int64_t cur_state, int64_t tok_id) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || eng->use_tp_engine || schema_id < 0 || schema_id >= AS_FSM_MAX_SCHEMAS) return AS_FSM_STATE_DEAD;
    std::lock_guard<std::mutex> lk(eng->fsm.mu);
    const auto& cs = eng->fsm.slots[schema_id];
    if (!cs.valid) return AS_FSM_STATE_DEAD;
    if (cur_state == AS_FSM_STATE_DONE) return AS_FSM_STATE_DONE;
    if (cur_state < 0 || cur_state >= cs.num_states) return AS_FSM_STATE_DEAD;
    if (tok_id < 0 || tok_id >= eng->info.vocab_size) return AS_FSM_STATE_DEAD;
    return (int64_t)cs.h_next_state[(size_t)cur_state * eng->info.vocab_size + tok_id];
}

int64_t as_ffi_spec_add_draft(int64_t handle, int64_t slot, int64_t draft_tok, int64_t prob_milli) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS || eng->use_tp_engine) return -1;
    AsStepDesc* h = eng->h_desc[slot];
    if (h->spec_k >= AS_SPEC_MAX_K) { eng->slot_bad[slot] = true; return -2; }
    if ((uint64_t)draft_tok >= (uint64_t)eng->info.vocab_size) { eng->slot_bad[slot] = true; return -3; }
    /* Only exact point-mass drafts (1000 milli = 1.0) are supported by the lossless residual verifier */
    if (prob_milli != 1000) { eng->slot_bad[slot] = true; return -4; }
    int32_t idx = h->spec_k++;
    h->spec_draft_tokens[idx] = (int32_t)draft_tok;
    h->spec_draft_probs[idx] = 1.0f;
    return idx;
}

int64_t as_ffi_spec_get_accepted_cnt(int64_t handle, int64_t slot) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS || eng->use_tp_engine) return 0;
    return (int64_t)eng->h_res[slot]->spec_accepted_cnt;
}

int64_t as_ffi_spec_get_accepted_tok(int64_t handle, int64_t slot, int64_t idx) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS || eng->use_tp_engine ||
        (uint64_t)idx > AS_SPEC_MAX_K) return -1;
    return (int64_t)eng->h_res[slot]->spec_accepted_tokens[idx];
}

int64_t as_ffi_launch(int64_t handle, int64_t slot) {
    if (!handle || (uint64_t)slot >= AS_PIPELINE_SLOTS) return -1;
    return as_engine_launch_step((AsEngine*)(uintptr_t)handle, (int32_t)slot);
}

int64_t as_ffi_wait(int64_t handle, int64_t slot) {
    if (!handle || (uint64_t)slot >= AS_PIPELINE_SLOTS) return -1;
    return as_engine_wait_step((AsEngine*)(uintptr_t)handle, (int32_t)slot);
}

int64_t as_ffi_get_sampled(int64_t handle, int64_t slot, int64_t out_idx) {
    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    if (!eng || (uint64_t)slot >= AS_PIPELINE_SLOTS || (uint64_t)out_idx >= AS_MAX_BATCH) return -1;
    return eng->h_res[slot]->sampled_tokens[out_idx];
}

int64_t as_ffi_gpu_mem_used(int64_t handle) {
    return as_engine_gpu_mem_used((AsEngine*)(uintptr_t)handle);
}

int32_t as_engine_verify_fused_epilogues(void) {
#ifdef AS_MOCK_CUDA_RUNTIME_H
    return 0;
#else
#define V_CHK(call, code) do { if ((call) != cudaSuccess) { cleanup(); return (code); } } while (0)
    auto check_rmsnorm = [](int32_t H, bool use_f16) -> int32_t {
        const int32_t M = 2, sk = 4;
        __nv_bfloat16 *d_r1 = nullptr, *d_r2 = nullptr, *d_o1 = nullptr, *d_o2 = nullptr, *d_pbf = nullptr, *d_w = nullptr;
        __half *d_f1 = nullptr, *d_f2 = nullptr;
        float *d_p = nullptr; AsStepDesc* d_desc = nullptr;
        auto cleanup = [&]() -> int32_t {
            int32_t ferr = 0;
            auto f = [&](void* p) { if (p && cudaFree(p) != cudaSuccess) ferr = -99; };
            f(d_r1); f(d_r2); f(d_o1); f(d_o2); f(d_f1); f(d_f2); f(d_pbf); f(d_w); f(d_p); f(d_desc);
            return ferr;
        };
        V_CHK(cudaMalloc(&d_r1, M * H * 2), -1); V_CHK(cudaMalloc(&d_r2, M * H * 2), -1);
        V_CHK(cudaMalloc(&d_o1, M * H * 2), -1); V_CHK(cudaMalloc(&d_o2, M * H * 2), -1);
        V_CHK(cudaMalloc(&d_f1, M * H * 2), -1); V_CHK(cudaMalloc(&d_f2, M * H * 2), -1);
        V_CHK(cudaMalloc(&d_pbf, M * H * 2), -1); V_CHK(cudaMalloc(&d_w, H * 2), -1);
        V_CHK(cudaMalloc(&d_p, sk * M * H * 4), -1); V_CHK(cudaMalloc(&d_desc, sizeof(AsStepDesc)), -1);
        V_CHK(cudaMemset(d_o1, 0xAA, M * H * 2), -1); V_CHK(cudaMemset(d_o2, 0x55, M * H * 2), -1);
        V_CHK(cudaMemset(d_f1, 0xAA, M * H * 2), -1); V_CHK(cudaMemset(d_f2, 0x55, M * H * 2), -1);
        std::vector<__nv_bfloat16> hr(M * H, __float2bfloat16(0.0f)), hw(H, __float2bfloat16(1.0f));
        hr[0] = __float2bfloat16(4096.0f); hr[1] = __float2bfloat16(1.0f); hr[2] = __float2bfloat16(1.0f); hr[3] = __float2bfloat16(1.0f);
        for (int i = 0; i < H; ++i) hr[H + i] = __float2bfloat16((float)((i % 17) - 8) * 0.25f);
        std::vector<float> hp(sk * M * H, 0.0f);
        for (int s = 0; s < sk; ++s)
            for (int i = 0; i < H; ++i)
                hp[(s * M + 1) * H + i] = (float)((i % 11) - 5) * 0.03125f + 0.001953125f;
        AsStepDesc hd{}; hd.num_tokens = M;
        V_CHK(cudaMemcpy(d_r1, hr.data(), M * H * 2, cudaMemcpyHostToDevice), -2);
        V_CHK(cudaMemcpy(d_r2, hr.data(), M * H * 2, cudaMemcpyHostToDevice), -2);
        V_CHK(cudaMemcpy(d_w, hw.data(), H * 2, cudaMemcpyHostToDevice), -2);
        V_CHK(cudaMemcpy(d_p, hp.data(), hp.size() * 4, cudaMemcpyHostToDevice), -2);
        V_CHK(cudaMemcpy(d_desc, &hd, sizeof(AsStepDesc), cudaMemcpyHostToDevice), -2);

        k_splitk_reduce_add_rmsnorm<<<M, 256>>>(d_r1, d_o1, use_f16 ? d_f1 : nullptr, d_p, d_w, d_desc, M, H, sk, 1e-5f);
        V_CHK(cudaGetLastError(), -3);
        k_marlin_splitk_reduce<<<dim3(((H / 4) + 255) / 256, M), 256>>>(d_pbf, d_p, d_desc, M, H, sk);
        V_CHK(cudaGetLastError(), -3);
        k_add_rmsnorm<<<M, 256>>>(d_o2, use_f16 ? d_f2 : nullptr, d_r2, d_pbf, d_w, d_desc, H, 1e-5f);
        V_CHK(cudaGetLastError(), -3);
        V_CHK(cudaDeviceSynchronize(), -4);

        std::vector<uint16_t> a(M * H, 0xAAAAu), b(M * H, 0x5555u), ra(M * H, 0xAAAAu), rb(M * H, 0x5555u);
        V_CHK(cudaMemcpy(a.data(), use_f16 ? (void*)d_f1 : (void*)d_o1, M * H * 2, cudaMemcpyDeviceToHost), -5);
        V_CHK(cudaMemcpy(b.data(), use_f16 ? (void*)d_f2 : (void*)d_o2, M * H * 2, cudaMemcpyDeviceToHost), -5);
        V_CHK(cudaMemcpy(ra.data(), d_r1, M * H * 2, cudaMemcpyDeviceToHost), -5);
        V_CHK(cudaMemcpy(rb.data(), d_r2, M * H * 2, cudaMemcpyDeviceToHost), -5);
        if (cleanup() != 0) return -6;
        for (int i = 0; i < M * H; ++i) if (a[i] != b[i] || ra[i] != rb[i]) return 1;
        return 0;
    };
    if (check_rmsnorm(4096, false) != 0) return 10;
    if (check_rmsnorm(4096, true)  != 0) return 11;
    if (check_rmsnorm(8192, false) != 0) return 12;
    if (check_rmsnorm(8192, true)  != 0) return 13;

    /* SwiGLU BF16 & FP16 bit-for-bit check */
    for (int use_f16 = 0; use_f16 <= 1; ++use_f16) {
        const int32_t M = 1, FFN = 256, sk = 4;
        float* d_p = nullptr; __nv_bfloat16 *d_gu = nullptr, *d_o1 = nullptr, *d_o2 = nullptr;
        __half *d_f1 = nullptr, *d_f2 = nullptr; AsStepDesc* d_desc = nullptr;
        auto cleanup = [&]() -> int32_t {
            int32_t ferr = 0;
            auto f = [&](void* p) { if (p && cudaFree(p) != cudaSuccess) ferr = -99; };
            f(d_p); f(d_gu); f(d_o1); f(d_o2); f(d_f1); f(d_f2); f(d_desc);
            return ferr;
        };
        V_CHK(cudaMalloc(&d_p, sk * M * 2 * FFN * 4), -11); V_CHK(cudaMalloc(&d_gu, M * 2 * FFN * 2), -11);
        V_CHK(cudaMalloc(&d_o1, M * FFN * 2), -11); V_CHK(cudaMalloc(&d_o2, M * FFN * 2), -11);
        V_CHK(cudaMalloc(&d_f1, M * FFN * 2), -11); V_CHK(cudaMalloc(&d_f2, M * FFN * 2), -11);
        V_CHK(cudaMalloc(&d_desc, sizeof(AsStepDesc)), -11);
        V_CHK(cudaMemset(d_o1, 0xAA, M * FFN * 2), -11); V_CHK(cudaMemset(d_o2, 0x55, M * FFN * 2), -11);
        V_CHK(cudaMemset(d_f1, 0xAA, M * FFN * 2), -11); V_CHK(cudaMemset(d_f2, 0x55, M * FFN * 2), -11);
        std::vector<float> hp(sk * 2 * FFN, 0.0f);
        for (int s = 0; s < sk; ++s)
            for (int i = 0; i < FFN; ++i) {
                hp[s * 2 * FFN + i] = (16.0f - (float)(i % 9)) / (float)sk;
                hp[s * 2 * FFN + FFN + i] = (1.0f + 1.0f / 256.0f) / (float)sk;
            }
        AsStepDesc hd{}; hd.num_tokens = M;
        V_CHK(cudaMemcpy(d_p, hp.data(), hp.size() * 4, cudaMemcpyHostToDevice), -12);
        V_CHK(cudaMemcpy(d_desc, &hd, sizeof(AsStepDesc), cudaMemcpyHostToDevice), -12);
        k_splitk_reduce_silu_f16<<<dim3(((FFN / 4) + 255) / 256, M), 256>>>(d_o1, use_f16 ? d_f1 : nullptr, d_p, d_desc, M, FFN, sk);
        V_CHK(cudaGetLastError(), -13);
        k_marlin_splitk_reduce<<<dim3((((2 * FFN) / 4) + 255) / 256, M), 256>>>(d_gu, d_p, d_desc, M, 2 * FFN, sk);
        V_CHK(cudaGetLastError(), -13);
        k_silu_mul<<<dim3(((FFN / 8) + 255) / 256, M), 256>>>(d_o2, use_f16 ? d_f2 : nullptr, d_gu, d_desc, FFN);
        V_CHK(cudaGetLastError(), -13);
        V_CHK(cudaDeviceSynchronize(), -14);
        std::vector<uint16_t> s1(FFN, 0xAAAAu), s2(FFN, 0x5555u);
        V_CHK(cudaMemcpy(s1.data(), use_f16 ? (void*)d_f1 : (void*)d_o1, FFN * 2, cudaMemcpyDeviceToHost), -15);
        V_CHK(cudaMemcpy(s2.data(), use_f16 ? (void*)d_f2 : (void*)d_o2, FFN * 2, cudaMemcpyDeviceToHost), -15);
        if (cleanup() != 0) return -16;
        for (int i = 0; i < FFN; ++i) if (s1[i] != s2[i]) return 20 + use_f16;
    }

    /* RoPE + KV scatter (with and without QK-Norm) bit-for-bit check */
    for (int use_qkn = 0; use_qkn <= 1; ++use_qkn) {
        const int32_t Q = 4, KV = 2, sk = 4, QKV = (Q + 2 * KV) * 128;
        const size_t kv_sz = (size_t)2 * KV * 16 * 128 * 2;
        float *d_qp = nullptr, *d_inv = nullptr;
        __nv_bfloat16 *d_qkv = nullptr, *d_q1 = nullptr, *d_q2 = nullptr, *d_kv1 = nullptr, *d_kv2 = nullptr, *d_nw = nullptr;
        int32_t* d_bt = nullptr; AsStepDesc* d_desc = nullptr;
        auto cleanup = [&]() -> int32_t {
            int32_t ferr = 0;
            auto f = [&](void* p) { if (p && cudaFree(p) != cudaSuccess) ferr = -99; };
            f(d_qp); f(d_inv); f(d_qkv); f(d_q1); f(d_q2); f(d_kv1); f(d_kv2); f(d_nw); f(d_bt); f(d_desc);
            return ferr;
        };
        V_CHK(cudaMalloc(&d_qp, sk * QKV * 4), -21); V_CHK(cudaMalloc(&d_inv, 64 * 4), -21);
        V_CHK(cudaMalloc(&d_qkv, QKV * 2), -21); V_CHK(cudaMalloc(&d_q1, Q * 128 * 2), -21);
        V_CHK(cudaMalloc(&d_q2, Q * 128 * 2), -21); V_CHK(cudaMalloc(&d_kv1, kv_sz), -21);
        V_CHK(cudaMalloc(&d_kv2, kv_sz), -21); V_CHK(cudaMalloc(&d_nw, 128 * 2), -21);
        V_CHK(cudaMalloc(&d_bt, 4096 * 4), -21); V_CHK(cudaMalloc(&d_desc, sizeof(AsStepDesc)), -21);
        /* Distinct opposite device sentinels on Q and written KV slot (pos=1), plus untouched canary (0x33) elsewhere */
        V_CHK(cudaMemset(d_q1, 0xAA, Q * 128 * 2), -22); V_CHK(cudaMemset(d_q2, 0x55, Q * 128 * 2), -22);
        std::vector<uint16_t> hkv_init1(kv_sz / 2, 0x3333u), hkv_init2(kv_sz / 2, 0x3333u);
        const size_t kv_stride = (size_t)KV * 16 * 128;
        for (int kvh = 0; kvh < KV; ++kvh) {
            size_t k_off = (size_t)kvh * 16 * 128 + 1 * 128;
            size_t v_off = kv_stride + k_off;
            for (int d = 0; d < 128; ++d) {
                hkv_init1[k_off + d] = 0xAAAAu; hkv_init2[k_off + d] = 0x5555u;
                hkv_init1[v_off + d] = 0xAAAAu; hkv_init2[v_off + d] = 0x5555u;
            }
        }
        V_CHK(cudaMemcpy(d_kv1, hkv_init1.data(), kv_sz, cudaMemcpyHostToDevice), -22);
        V_CHK(cudaMemcpy(d_kv2, hkv_init2.data(), kv_sz, cudaMemcpyHostToDevice), -22);
        V_CHK(cudaMemset(d_bt, 0, 4096 * 4), -22);
        std::vector<float> hinv(64, 1.0f), hqp(sk * QKV, 0.0f);
        std::vector<__nv_bfloat16> hnw(128, __float2bfloat16(1.0f));
        for (int s = 0; s < sk; ++s)
            for (int h = 0; h < Q + 2 * KV; ++h)
                for (int d = 0; d < 128; ++d)
                    hqp[s * QKV + h * 128 + d] = ((d == 0) ? (1.0f + 1.0f / 256.0f) : (0.125f + (float)(d % 7) * 0.0625f)) / (float)sk;
        AsStepDesc hd{}; hd.num_tokens = 1; hd.token_pos[0] = 1; hd.token_seq_slot[0] = 0;
        V_CHK(cudaMemcpy(d_inv, hinv.data(), 64 * 4, cudaMemcpyHostToDevice), -23);
        V_CHK(cudaMemcpy(d_qp, hqp.data(), hqp.size() * 4, cudaMemcpyHostToDevice), -23);
        V_CHK(cudaMemcpy(d_nw, hnw.data(), 128 * 2, cudaMemcpyHostToDevice), -23);
        V_CHK(cudaMemcpy(d_desc, &hd, sizeof(AsStepDesc), cudaMemcpyHostToDevice), -23);
        const __nv_bfloat16* nw = use_qkn ? d_nw : nullptr;
        k_splitk_reduce_rope_kv_scatter<<<dim3(1, Q + KV), 64>>>(d_q1, d_kv1, d_qp, nw, nw, d_inv, d_bt, d_desc, 1, Q, KV, sk, 1e-5f);
        V_CHK(cudaGetLastError(), -24);
        k_marlin_splitk_reduce<<<dim3(((QKV / 4) + 255) / 256, 1), 256>>>(d_qkv, d_qp, d_desc, 1, QKV, sk);
        V_CHK(cudaGetLastError(), -24);
        k_qknorm_rope_kv_scatter<<<dim3(1, Q + KV), 64>>>(d_q2, d_kv2, d_qkv, nw, nw, d_inv, d_bt, d_desc, Q, KV, 1e-5f);
        V_CHK(cudaGetLastError(), -24);
        V_CHK(cudaDeviceSynchronize(), -25);
        std::vector<uint16_t> q1(Q * 128, 0xAAAAu), q2(Q * 128, 0x5555u), kv1(kv_sz / 2, 0xAAAAu), kv2(kv_sz / 2, 0x5555u);
        V_CHK(cudaMemcpy(q1.data(), d_q1, Q * 128 * 2, cudaMemcpyDeviceToHost), -26);
        V_CHK(cudaMemcpy(q2.data(), d_q2, Q * 128 * 2, cudaMemcpyDeviceToHost), -26);
        V_CHK(cudaMemcpy(kv1.data(), d_kv1, kv_sz, cudaMemcpyDeviceToHost), -26);
        V_CHK(cudaMemcpy(kv2.data(), d_kv2, kv_sz, cudaMemcpyDeviceToHost), -26);
        if (cleanup() != 0) return -27;
        for (size_t i = 0; i < q1.size(); ++i) if (q1[i] != q2[i]) return 30 + use_qkn;
        for (size_t i = 0; i < kv1.size(); ++i) {
            bool is_written = ((i < 2 * kv_stride) && (((i % (16 * 128)) / 128) == 1));
            if (is_written) {
                if (kv1[i] != kv2[i] || kv1[i] == 0xAAAAu || kv2[i] == 0x5555u) return 32 + use_qkn;
            } else {
                if (kv1[i] != 0x3333u || kv2[i] != 0x3333u) return 34 + use_qkn;
            }
        }
    }
#undef V_CHK
    return 0;
#endif
}

} /* extern "C" */
