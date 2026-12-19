#ifndef AD_SAFETENSORS_CUH
#define AD_SAFETENSORS_CUH

#include "alien_diffusion_cuda.h"

#include <algorithm>
#include <cerrno>
#include <cmath>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <limits>
#include <map>
#include <set>
#include <string>
#include <sys/stat.h>
#include <unistd.h>
#include <utility>
#include <vector>

namespace ad {

/* ==========================================================================
 * Utility Helpers
 * ========================================================================== */

static inline void set_err(char* buf, int64_t cap, const char* fmt, ...) {
    if (!buf || cap <= 0) return;
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, static_cast<size_t>(cap), fmt, ap);
    va_end(ap);
    buf[cap - 1] = '\0';
}

static inline uint64_t align_up_256(uint64_t n) {
    if (n > std::numeric_limits<uint64_t>::max() - 255ULL) return n;
    return ((n + 255ULL) / 256ULL) * 256ULL;
}

static inline bool checked_mul_u64(uint64_t a, uint64_t b, uint64_t* out) {
    return !__builtin_mul_overflow(a, b, out);
}

static inline bool checked_add_u64(uint64_t a, uint64_t b, uint64_t* out) {
    return !__builtin_add_overflow(a, b, out);
}

static inline bool checked_align_up_256(uint64_t n, uint64_t* out) {
    uint64_t tmp = 0;
    if (!checked_add_u64(n, 255ULL, &tmp)) return false;
    *out = (tmp / 256ULL) * 256ULL;
    return true;
}

/* ==========================================================================
 * Descriptor-Relative Path Confinement & Checked pread() (Zero mmap)
 * ========================================================================== */

struct ScopedFd {
    int fd = -1;
    ScopedFd() = default;
    explicit ScopedFd(int f) : fd(f) {}
    ~ScopedFd() { if (fd >= 0) ::close(fd); }
    ScopedFd(const ScopedFd&) = delete;
    ScopedFd& operator=(const ScopedFd&) = delete;
    ScopedFd(ScopedFd&& o) noexcept : fd(o.fd) { o.fd = -1; }
    ScopedFd& operator=(ScopedFd&& o) noexcept {
        if (this != &o) { if (fd >= 0) ::close(fd); fd = o.fd; o.fd = -1; }
        return *this;
    }
};

static inline bool is_safe_basename(const char* name) {
    if (!name || name[0] == '\0') return false;
    if (std::strcmp(name, ".") == 0 || std::strcmp(name, "..") == 0) return false;
    for (const unsigned char* p = reinterpret_cast<const unsigned char*>(name); *p; ++p) {
        if (*p == '/' || *p == '\\' || *p < 0x20) return false;
    }
    return true;
}

static inline bool is_safe_basename_str(const std::string& name) {
    if (name.empty() || name.find('\0') != std::string::npos) return false;
    return is_safe_basename(name.c_str());
}

static inline bool checked_f64_to_f32(double v, float* out) {
    if (!std::isfinite(v)) return false;
    if (std::fabs(v) > static_cast<double>(std::numeric_limits<float>::max())) return false;
    *out = static_cast<float>(v);
    return true;
}

static inline bool checked_i64_to_i32(int64_t v, int32_t* out) {
    if (v < std::numeric_limits<int32_t>::min() || v > std::numeric_limits<int32_t>::max()) return false;
    *out = static_cast<int32_t>(v);
    return true;
}

/* Allowlisted component subdirectories under model_dir */
static inline bool is_allowed_component_dir(const char* sub) {
    static const char* kAllowed[] = {
        "transformer", "vae", "scheduler", "text_encoder", "text_encoder_2",
        "tokenizer", "tokenizer_2"
    };
    if (!is_safe_basename(sub)) return false;
    for (const char* a : kAllowed) {
        if (std::strcmp(sub, a) == 0) return true;
    }
    return false;
}

/* Allowlisted tokenizer leaf files for ad_ffi_read_model_file */
static inline bool is_allowed_tokenizer_file(const char* sub, const char* leaf) {
    if (!sub || !leaf || !is_safe_basename(leaf)) return false;
    if (std::strcmp(sub, "tokenizer") == 0) {
        return std::strcmp(leaf, "vocab.json") == 0 ||
               std::strcmp(leaf, "merges.txt") == 0 ||
               std::strcmp(leaf, "tokenizer_config.json") == 0 ||
               std::strcmp(leaf, "special_tokens_map.json") == 0;
    }
    if (std::strcmp(sub, "tokenizer_2") == 0) {
        return std::strcmp(leaf, "tokenizer.json") == 0 ||
               std::strcmp(leaf, "spiece.model") == 0 ||
               std::strcmp(leaf, "tokenizer_config.json") == 0 ||
               std::strcmp(leaf, "special_tokens_map.json") == 0;
    }
    return false;
}

static inline int32_t open_root_dir(const char* model_dir, ScopedFd* out_fd, char* err, int64_t cap) {
    if (!model_dir || model_dir[0] == '\0') {
        set_err(err, cap, "model_dir is empty");
        return AD_ERR_INVALID_ARG;
    }
    int fd = ::open(model_dir, O_RDONLY | O_DIRECTORY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
        set_err(err, cap, "open root dir '%s' failed: errno=%d", model_dir, errno);
        return AD_ERR_IO;
    }
    struct stat st {};
    if (::fstat(fd, &st) != 0 || !S_ISDIR(st.st_mode)) {
        ::close(fd);
        set_err(err, cap, "root path '%s' is not a directory", model_dir);
        return AD_ERR_IO;
    }
    *out_fd = ScopedFd(fd);
    return AD_OK;
}

static inline int32_t open_subdir_nofollow(int parent_fd, const char* comp, ScopedFd* out_fd, char* err, int64_t cap) {
    if (!is_safe_basename(comp)) {
        set_err(err, cap, "unsafe subdirectory name '%s'", comp ? comp : "(null)");
        return AD_ERR_INVALID_ARG;
    }
    int fd = ::openat(parent_fd, comp, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
        set_err(err, cap, "openat subdir '%s' failed: errno=%d", comp, errno);
        return AD_ERR_IO;
    }
    struct stat st {};
    if (::fstat(fd, &st) != 0 || !S_ISDIR(st.st_mode)) {
        ::close(fd);
        set_err(err, cap, "subdir '%s' is not a directory", comp);
        return AD_ERR_IO;
    }
    *out_fd = ScopedFd(fd);
    return AD_OK;
}

static inline int32_t open_regfile_nofollow(int dir_fd, const char* leaf, ScopedFd* out_fd, uint64_t* out_size, char* err, int64_t cap) {
    if (!is_safe_basename(leaf)) {
        set_err(err, cap, "unsafe filename '%s'", leaf ? leaf : "(null)");
        return AD_ERR_INVALID_ARG;
    }
    int fd = ::openat(dir_fd, leaf, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
        set_err(err, cap, "openat file '%s' failed: errno=%d", leaf, errno);
        return AD_ERR_IO;
    }
    struct stat st {};
    if (::fstat(fd, &st) != 0) {
        int e = errno;
        ::close(fd);
        set_err(err, cap, "fstat '%s' failed: errno=%d", leaf, e);
        return AD_ERR_IO;
    }
    if (!S_ISREG(st.st_mode) || st.st_size < 0) {
        ::close(fd);
        set_err(err, cap, "file '%s' is not a regular file", leaf);
        return AD_ERR_IO;
    }
    *out_fd = ScopedFd(fd);
    if (out_size) *out_size = static_cast<uint64_t>(st.st_size);
    return AD_OK;
}

/* Open a standalone regular file path safely (no FIFO hang, regular file verified) */
static inline int32_t open_standalone_regfile(const char* path, ScopedFd* out_fd, uint64_t* out_size, char* err, int64_t cap) {
    if (!path || path[0] == '\0') {
        set_err(err, cap, "path is empty");
        return AD_ERR_INVALID_ARG;
    }
    int fd = ::open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
        set_err(err, cap, "open '%s' failed: errno=%d", path, errno);
        return AD_ERR_IO;
    }
    struct stat st {};
    if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        ::close(fd);
        set_err(err, cap, "path '%s' is not a regular file", path);
        return AD_ERR_IO;
    }
    *out_fd = ScopedFd(fd);
    if (out_size) *out_size = static_cast<uint64_t>(st.st_size);
    return AD_OK;
}

/* Checked exact pread() loop:
 * - OS pread() error (errno != 0, after EINTR retry) -> AD_ERR_IO
 * - Premature EOF / file truncated shorter than expected -> AD_ERR_SAFETENSORS
 */
using PreadFn = ssize_t (*)(int, void*, size_t, off_t);

static inline PreadFn& pread_hook() {
    static PreadFn fn = ::pread;
    return fn;
}

static inline int32_t pread_exact(int fd, uint8_t* dst, uint64_t len, uint64_t off, char* err, int64_t cap) {
    uint64_t done = 0;
    while (done < len) {
        size_t chunk = static_cast<size_t>(std::min<uint64_t>(len - done, 1ULL << 30));
        errno = 0;
        ssize_t n = pread_hook()(fd, dst + done, chunk, static_cast<off_t>(off + done));
        if (n < 0) {
            if (errno == EINTR) continue;
            set_err(err, cap, "pread failed at offset %llu: errno=%d",
                    static_cast<unsigned long long>(off + done), errno);
            return AD_ERR_IO;
        }
        if (n == 0) {
            set_err(err, cap, "premature EOF at offset %llu (expected %llu more bytes)",
                    static_cast<unsigned long long>(off + done),
                    static_cast<unsigned long long>(len - done));
            return AD_ERR_SAFETENSORS;
        }
        done += static_cast<uint64_t>(n);
    }
    return AD_OK;
}

/* ==========================================================================
 * Strict Bounded JSON Parser (max depth 8, valid UTF-8, no duplicate keys)
 * ========================================================================== */

struct JsonVal {
    enum Kind { J_NULL, J_BOOL, J_INT, J_FLOAT, J_STRING, J_ARRAY, J_OBJECT } kind = J_NULL;
    bool bval = false;
    int64_t ival = 0;
    double dval = 0.0;
    std::string sval;
    std::vector<JsonVal> arr;
    std::map<std::string, JsonVal> obj;

    const JsonVal* get(const std::string& k) const {
        if (kind != J_OBJECT) return nullptr;
        auto it = obj.find(k);
        return it == obj.end() ? nullptr : &it->second;
    }
};

struct JsonParser {
    const char* s = nullptr;
    size_t len = 0;
    size_t pos = 0;
    static constexpr int kMaxDepth = 8;

    static bool is_valid_utf8(const uint8_t* data, size_t n) {
        size_t i = 0;
        while (i < n) {
            uint8_t c = data[i];
            if (c < 0x80) {
                ++i;
            } else if ((c & 0xE0) == 0xC0) {
                if (i + 1 >= n) return false;
                uint8_t c1 = data[i + 1];
                if ((c1 & 0xC0) != 0x80) return false;
                uint32_t cp = ((c & 0x1F) << 6) | (c1 & 0x3F);
                if (cp < 0x80) return false;
                i += 2;
            } else if ((c & 0xF0) == 0xE0) {
                if (i + 2 >= n) return false;
                uint8_t c1 = data[i + 1], c2 = data[i + 2];
                if ((c1 & 0xC0) != 0x80 || (c2 & 0xC0) != 0x80) return false;
                uint32_t cp = ((c & 0x0F) << 12) | ((c1 & 0x3F) << 6) | (c2 & 0x3F);
                if (cp < 0x800 || (cp >= 0xD800 && cp <= 0xDFFF)) return false;
                i += 3;
            } else if ((c & 0xF8) == 0xF0) {
                if (i + 3 >= n) return false;
                uint8_t c1 = data[i + 1], c2 = data[i + 2], c3 = data[i + 3];
                if ((c1 & 0xC0) != 0x80 || (c2 & 0xC0) != 0x80 || (c3 & 0xC0) != 0x80) return false;
                uint32_t cp = ((c & 0x07) << 18) | ((c1 & 0x3F) << 12) | ((c2 & 0x3F) << 6) | (c3 & 0x3F);
                if (cp < 0x10000 || cp > 0x10FFFF) return false;
                i += 4;
            } else {
                return false;
            }
        }
        return true;
    }

    void skip_ws() {
        while (pos < len && (s[pos] == ' ' || s[pos] == '\t' || s[pos] == '\r' || s[pos] == '\n')) {
            ++pos;
        }
    }

    static bool append_utf8(std::string& out, uint32_t cp) {
        if (cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) return false;
        if (cp < 0x80) {
            out.push_back(static_cast<char>(cp));
        } else if (cp < 0x800) {
            out.push_back(static_cast<char>(0xC0 | (cp >> 6)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        } else if (cp < 0x10000) {
            out.push_back(static_cast<char>(0xE0 | (cp >> 12)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        } else {
            out.push_back(static_cast<char>(0xF0 | (cp >> 18)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 12) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
        }
        return true;
    }

    bool parse_hex4(uint32_t* out) {
        if (pos + 4 > len) return false;
        uint32_t v = 0;
        for (int i = 0; i < 4; ++i) {
            char c = s[pos++];
            v <<= 4;
            if (c >= '0' && c <= '9') v |= static_cast<uint32_t>(c - '0');
            else if (c >= 'a' && c <= 'f') v |= static_cast<uint32_t>(c - 'a' + 10);
            else if (c >= 'A' && c <= 'F') v |= static_cast<uint32_t>(c - 'A' + 10);
            else return false;
        }
        *out = v;
        return true;
    }

    bool parse_string(std::string* out) {
        if (pos >= len || s[pos] != '"') return false;
        ++pos;
        out->clear();
        while (pos < len) {
            unsigned char c = static_cast<unsigned char>(s[pos++]);
            if (c == '"') {
                return is_valid_utf8(reinterpret_cast<const uint8_t*>(out->data()), out->size());
            }
            if (c < 0x20) return false;
            if (c == '\\') {
                if (pos >= len) return false;
                char e = s[pos++];
                switch (e) {
                    case '"': out->push_back('"'); break;
                    case '\\': out->push_back('\\'); break;
                    case '/': out->push_back('/'); break;
                    case 'b': out->push_back('\b'); break;
                    case 'f': out->push_back('\f'); break;
                    case 'n': out->push_back('\n'); break;
                    case 'r': out->push_back('\r'); break;
                    case 't': out->push_back('\t'); break;
                    case 'u': {
                        uint32_t cp = 0;
                        if (!parse_hex4(&cp)) return false;
                        if (cp >= 0xD800 && cp <= 0xDBFF) {
                            if (pos + 2 > len || s[pos] != '\\' || s[pos + 1] != 'u') return false;
                            pos += 2;
                            uint32_t lo = 0;
                            if (!parse_hex4(&lo) || lo < 0xDC00 || lo > 0xDFFF) return false;
                            cp = 0x10000 + (((cp - 0xD800) << 10) | (lo - 0xDC00));
                        } else if (cp >= 0xDC00 && cp <= 0xDFFF) {
                            return false;
                        }
                        if (!append_utf8(*out, cp)) return false;
                        break;
                    }
                    default: return false;
                }
            } else {
                out->push_back(static_cast<char>(c));
            }
        }
        return false;
    }

    bool parse_number(JsonVal* out) {
        size_t start = pos;
        if (pos < len && s[pos] == '-') ++pos;
        if (pos >= len) return false;
        if (s[pos] == '0') {
            ++pos;
            if (pos < len && s[pos] >= '0' && s[pos] <= '9') return false; /* no leading zeros */
        } else if (s[pos] >= '1' && s[pos] <= '9') {
            while (pos < len && s[pos] >= '0' && s[pos] <= '9') ++pos;
        } else {
            return false;
        }
        bool is_float = false;
        if (pos < len && s[pos] == '.') {
            is_float = true;
            ++pos;
            if (pos >= len || s[pos] < '0' || s[pos] > '9') return false;
            while (pos < len && s[pos] >= '0' && s[pos] <= '9') ++pos;
        }
        if (pos < len && (s[pos] == 'e' || s[pos] == 'E')) {
            is_float = true;
            ++pos;
            if (pos < len && (s[pos] == '+' || s[pos] == '-')) ++pos;
            if (pos >= len || s[pos] < '0' || s[pos] > '9') return false;
            while (pos < len && s[pos] >= '0' && s[pos] <= '9') ++pos;
        }
        std::string tok(s + start, pos - start);
        if (!is_float) {
            errno = 0;
            char* endp = nullptr;
            long long v = std::strtoll(tok.c_str(), &endp, 10);
            if (errno == 0 && endp && *endp == '\0') {
                out->kind = JsonVal::J_INT;
                out->ival = static_cast<int64_t>(v);
                out->dval = static_cast<double>(v);
                return true;
            }
        }
        errno = 0;
        char* endp = nullptr;
        double dv = std::strtod(tok.c_str(), &endp);
        if (errno == ERANGE || !endp || *endp != '\0' || !std::isfinite(dv)) return false;
        out->kind = JsonVal::J_FLOAT;
        out->dval = dv;
        return true;
    }

    bool parse_value(JsonVal* out, int depth) {
        if (depth > kMaxDepth) return false;
        skip_ws();
        if (pos >= len) return false;
        char c = s[pos];
        if (c == '{') {
            ++pos;
            out->kind = JsonVal::J_OBJECT;
            out->obj.clear();
            skip_ws();
            if (pos < len && s[pos] == '}') { ++pos; return true; }
            while (true) {
                skip_ws();
                std::string k;
                if (!parse_string(&k)) return false;
                if (out->obj.find(k) != out->obj.end()) return false; /* duplicate key rejected */
                skip_ws();
                if (pos >= len || s[pos] != ':') return false;
                ++pos;
                JsonVal v;
                if (!parse_value(&v, depth + 1)) return false;
                out->obj.emplace(std::move(k), std::move(v));
                skip_ws();
                if (pos >= len) return false;
                if (s[pos] == '}') { ++pos; return true; }
                if (s[pos] != ',') return false;
                ++pos;
            }
        } else if (c == '[') {
            ++pos;
            out->kind = JsonVal::J_ARRAY;
            out->arr.clear();
            skip_ws();
            if (pos < len && s[pos] == ']') { ++pos; return true; }
            while (true) {
                JsonVal v;
                if (!parse_value(&v, depth + 1)) return false;
                out->arr.push_back(std::move(v));
                skip_ws();
                if (pos >= len) return false;
                if (s[pos] == ']') { ++pos; return true; }
                if (s[pos] != ',') return false;
                ++pos;
            }
        } else if (c == '"') {
            out->kind = JsonVal::J_STRING;
            return parse_string(&out->sval);
        } else if (c == 't') {
            if (pos + 4 <= len && std::memcmp(s + pos, "true", 4) == 0) {
                pos += 4; out->kind = JsonVal::J_BOOL; out->bval = true; return true;
            }
            return false;
        } else if (c == 'f') {
            if (pos + 5 <= len && std::memcmp(s + pos, "false", 5) == 0) {
                pos += 5; out->kind = JsonVal::J_BOOL; out->bval = false; return true;
            }
            return false;
        } else if (c == 'n') {
            if (pos + 4 <= len && std::memcmp(s + pos, "null", 4) == 0) {
                pos += 4; out->kind = JsonVal::J_NULL; return true;
            }
            return false;
        } else if (c == '-' || (c >= '0' && c <= '9')) {
            return parse_number(out);
        }
        return false;
    }

    static bool parse(const char* data, size_t n, JsonVal* out) {
        if (!is_valid_utf8(reinterpret_cast<const uint8_t*>(data), n)) return false;
        JsonParser p{data, n, 0};
        if (!p.parse_value(out, 0)) return false;
        p.skip_ws();
        return p.pos == p.len;
    }
};

/* ==========================================================================
 * Safetensors File Parser & Strict Contiguous Tiling Validator
 * ========================================================================== */

enum class StDtype : int32_t {
    BF16 = 0,
    F32  = 1,
    F16  = 2,
    I32  = 3,
    I64  = 4,
    U8   = 5
};

static inline bool parse_st_dtype(const std::string& s, StDtype* out, uint64_t* itemsize) {
    if (s == "BF16") { *out = StDtype::BF16; *itemsize = 2; return true; }
    if (s == "F32")  { *out = StDtype::F32;  *itemsize = 4; return true; }
    if (s == "F16")  { *out = StDtype::F16;  *itemsize = 2; return true; }
    if (s == "I32")  { *out = StDtype::I32;  *itemsize = 4; return true; }
    if (s == "I64")  { *out = StDtype::I64;  *itemsize = 8; return true; }
    if (s == "U8")   { *out = StDtype::U8;   *itemsize = 1; return true; }
    return false;
}

struct StTensorEntry {
    std::string name;
    StDtype dtype = StDtype::BF16;
    uint64_t itemsize = 2;
    std::vector<uint64_t> shape;
    uint64_t data_begin = 0; /* relative to payload_offset */
    uint64_t data_end = 0;
};

struct SafetensorsFile {
    ScopedFd fd;
    uint64_t file_size = 0;
    uint64_t payload_offset = 0;
    uint64_t payload_size = 0;
    std::map<std::string, StTensorEntry> tensors;
};

static constexpr uint64_t kMaxStHeaderBytes = 64ULL * 1024ULL * 1024ULL;
static constexpr size_t kMaxTensorRank = 6;

static inline int32_t parse_safetensors_fd(ScopedFd&& fd, uint64_t file_size, SafetensorsFile* out, char* err, int64_t cap) {
    if (file_size < 10) {
        set_err(err, cap, "safetensors file too small (%llu bytes)", static_cast<unsigned long long>(file_size));
        return AD_ERR_SAFETENSORS;
    }
    uint8_t len_buf[8];
    int32_t rc = pread_exact(fd.fd, len_buf, 8, 0, err, cap);
    if (rc != AD_OK) return rc;
    uint64_t header_len = 0;
    for (int i = 0; i < 8; ++i) {
        header_len |= (static_cast<uint64_t>(len_buf[i]) << (8 * i));
    }
    if (header_len < 2 || header_len > kMaxStHeaderBytes || header_len > file_size - 8) {
        set_err(err, cap, "invalid safetensors header_len=%llu (file_size=%llu)",
                static_cast<unsigned long long>(header_len), static_cast<unsigned long long>(file_size));
        return AD_ERR_SAFETENSORS;
    }
    std::vector<uint8_t> hbuf(static_cast<size_t>(header_len));
    rc = pread_exact(fd.fd, hbuf.data(), header_len, 8, err, cap);
    if (rc != AD_OK) return rc;

    JsonVal root;
    if (!JsonParser::parse(reinterpret_cast<const char*>(hbuf.data()), hbuf.size(), &root) ||
        root.kind != JsonVal::J_OBJECT) {
        set_err(err, cap, "invalid safetensors JSON header");
        return AD_ERR_SAFETENSORS;
    }

    uint64_t payload_offset = 8 + header_len;
    uint64_t payload_size = file_size - payload_offset;

    std::map<std::string, StTensorEntry> parsed;
    struct Interval { uint64_t b, e; };
    std::vector<Interval> intervals;
    intervals.reserve(root.obj.size());

    for (const auto& kv : root.obj) {
        const std::string& key = kv.first;
        const JsonVal& val = kv.second;
        if (key == "__metadata__") {
            if (val.kind != JsonVal::J_OBJECT) {
                set_err(err, cap, "safetensors __metadata__ must be an object");
                return AD_ERR_SAFETENSORS;
            }
            for (const auto& mkv : val.obj) {
                if (mkv.second.kind != JsonVal::J_STRING) {
                    set_err(err, cap, "safetensors __metadata__ value for '%s' must be a string", mkv.first.c_str());
                    return AD_ERR_SAFETENSORS;
                }
            }
            continue;
        }
        if (val.kind != JsonVal::J_OBJECT) {
            set_err(err, cap, "tensor entry '%s' must be an object", key.c_str());
            return AD_ERR_SAFETENSORS;
        }
        const JsonVal* jdt = val.get("dtype");
        const JsonVal* jsh = val.get("shape");
        const JsonVal* jof = val.get("data_offsets");
        if (!jdt || jdt->kind != JsonVal::J_STRING ||
            !jsh || jsh->kind != JsonVal::J_ARRAY ||
            !jof || jof->kind != JsonVal::J_ARRAY || jof->arr.size() != 2) {
            set_err(err, cap, "tensor '%s' missing valid dtype/shape/data_offsets", key.c_str());
            return AD_ERR_SAFETENSORS;
        }
        if (jsh->arr.size() > kMaxTensorRank) {
            set_err(err, cap, "tensor '%s' rank %zu exceeds max %zu", key.c_str(), jsh->arr.size(), kMaxTensorRank);
            return AD_ERR_SAFETENSORS;
        }
        StTensorEntry e;
        e.name = key;
        if (!parse_st_dtype(jdt->sval, &e.dtype, &e.itemsize)) {
            set_err(err, cap, "tensor '%s' unsupported dtype '%s'", key.c_str(), jdt->sval.c_str());
            return AD_ERR_SAFETENSORS;
        }
        uint64_t nelems = 1;
        e.shape.reserve(jsh->arr.size());
        for (const JsonVal& d : jsh->arr) {
            if (d.kind != JsonVal::J_INT || d.ival < 0) {
                set_err(err, cap, "tensor '%s' has invalid negative/non-integer shape dim", key.c_str());
                return AD_ERR_SAFETENSORS;
            }
            uint64_t du = static_cast<uint64_t>(d.ival);
            e.shape.push_back(du);
            if (!checked_mul_u64(nelems, du, &nelems)) {
                set_err(err, cap, "tensor '%s' shape product overflow", key.c_str());
                return AD_ERR_SAFETENSORS;
            }
        }
        uint64_t nbytes = 0;
        if (!checked_mul_u64(nelems, e.itemsize, &nbytes)) {
            set_err(err, cap, "tensor '%s' byte size overflow", key.c_str());
            return AD_ERR_SAFETENSORS;
        }
        if (jof->arr[0].kind != JsonVal::J_INT || jof->arr[0].ival < 0 ||
            jof->arr[1].kind != JsonVal::J_INT || jof->arr[1].ival < 0) {
            set_err(err, cap, "tensor '%s' invalid data_offsets", key.c_str());
            return AD_ERR_SAFETENSORS;
        }
        uint64_t b = static_cast<uint64_t>(jof->arr[0].ival);
        uint64_t en = static_cast<uint64_t>(jof->arr[1].ival);
        if (b > en || en > payload_size || (en - b) != nbytes) {
            set_err(err, cap, "tensor '%s' data_offsets [%llu,%llu) mismatch expected %llu bytes (payload=%llu)",
                    key.c_str(), static_cast<unsigned long long>(b), static_cast<unsigned long long>(en),
                    static_cast<unsigned long long>(nbytes), static_cast<unsigned long long>(payload_size));
            return AD_ERR_SAFETENSORS;
        }
        e.data_begin = b;
        e.data_end = en;
        intervals.push_back({b, en});
        parsed.emplace(key, std::move(e));
    }

    /* Exact contiguous payload tiling across ALL tensors including empty (b == e) intervals
     * (matches ext/ml/rt_safetensors.h identically) */
    std::sort(intervals.begin(), intervals.end(), [](const Interval& a, const Interval& b) {
        return a.b != b.b ? a.b < b.b : a.e < b.e;
    });
    uint64_t cursor = 0;
    for (const auto& iv : intervals) {
        if (iv.b != cursor) {
            set_err(err, cap, "safetensors payload not contiguously tiled: expected offset %llu, got [%llu,%llu)",
                    static_cast<unsigned long long>(cursor),
                    static_cast<unsigned long long>(iv.b),
                    static_cast<unsigned long long>(iv.e));
            return AD_ERR_SAFETENSORS;
        }
        cursor = iv.e;
    }
    if (cursor != payload_size) {
        set_err(err, cap, "safetensors payload trailing bytes: tiled %llu != payload_size %llu",
                static_cast<unsigned long long>(cursor), static_cast<unsigned long long>(payload_size));
        return AD_ERR_SAFETENSORS;
    }

    out->fd = std::move(fd);
    out->file_size = file_size;
    out->payload_offset = payload_offset;
    out->payload_size = payload_size;
    out->tensors = std::move(parsed);
    return AD_OK;
}

static inline int32_t open_safetensors_in_dir(int dir_fd, const char* leaf, SafetensorsFile* out, char* err, int64_t cap) {
    ScopedFd fd;
    uint64_t fsz = 0;
    int32_t rc = open_regfile_nofollow(dir_fd, leaf, &fd, &fsz, err, cap);
    if (rc != AD_OK) return rc;
    return parse_safetensors_fd(std::move(fd), fsz, out, err, cap);
}

static inline int32_t open_safetensors_standalone(const char* path, SafetensorsFile* out, char* err, int64_t cap) {
    ScopedFd fd;
    uint64_t fsz = 0;
    int32_t rc = open_standalone_regfile(path, &fd, &fsz, err, cap);
    if (rc != AD_OK) return rc;
    return parse_safetensors_fd(std::move(fd), fsz, out, err, cap);
}

static inline int32_t read_tensor_bytes(const SafetensorsFile& sf, const StTensorEntry& e, uint8_t* dst, char* err, int64_t cap) {
    uint64_t nbytes = e.data_end - e.data_begin;
    if (nbytes == 0) return AD_OK;
    return pread_exact(sf.fd.fd, dst, nbytes, sf.payload_offset + e.data_begin, err, cap);
}

/* Parse multi-shard *.safetensors.index.json with strict basename & no-duplicate hygiene */
static inline int32_t parse_shard_index_json(int dir_fd, const char* index_leaf,
                                             std::map<std::string, std::string>* out_weight_map,
                                             std::set<std::string>* out_shards,
                                             char* err, int64_t cap) {
    ScopedFd fd;
    uint64_t fsz = 0;
    int32_t rc = open_regfile_nofollow(dir_fd, index_leaf, &fd, &fsz, err, cap);
    if (rc != AD_OK) return rc;
    if (fsz == 0 || fsz > kMaxStHeaderBytes) {
        set_err(err, cap, "shard index '%s' invalid size %llu", index_leaf, static_cast<unsigned long long>(fsz));
        return AD_ERR_SAFETENSORS;
    }
    std::vector<uint8_t> buf(static_cast<size_t>(fsz));
    rc = pread_exact(fd.fd, buf.data(), fsz, 0, err, cap);
    if (rc != AD_OK) return rc;

    JsonVal root;
    if (!JsonParser::parse(reinterpret_cast<const char*>(buf.data()), buf.size(), &root) ||
        root.kind != JsonVal::J_OBJECT) {
        set_err(err, cap, "shard index '%s' invalid JSON", index_leaf);
        return AD_ERR_SAFETENSORS;
    }
    const JsonVal* wm = root.get("weight_map");
    if (!wm || wm->kind != JsonVal::J_OBJECT || wm->obj.empty()) {
        set_err(err, cap, "shard index '%s' missing non-empty weight_map", index_leaf);
        return AD_ERR_SAFETENSORS;
    }
    out_weight_map->clear();
    out_shards->clear();
    for (const auto& kv : wm->obj) {
        if (kv.second.kind != JsonVal::J_STRING || !is_safe_basename_str(kv.second.sval)) {
            set_err(err, cap, "shard index '%s' unsafe shard filename '%s'",
                    index_leaf, kv.second.kind == JsonVal::J_STRING ? kv.second.sval.c_str() : "(non-string)");
            return AD_ERR_SAFETENSORS;
        }
        if (out_weight_map->find(kv.first) != out_weight_map->end()) {
            set_err(err, cap, "shard index '%s' duplicate tensor key '%s'", index_leaf, kv.first.c_str());
            return AD_ERR_SAFETENSORS;
        }
        out_weight_map->emplace(kv.first, kv.second.sval);
        out_shards->insert(kv.second.sval);
    }
    return AD_OK;
}

static inline int32_t read_json_in_dir(int dir_fd, const char* leaf, JsonVal* out, char* err, int64_t cap) {
    ScopedFd fd;
    uint64_t fsz = 0;
    int32_t rc = open_regfile_nofollow(dir_fd, leaf, &fd, &fsz, err, cap);
    if (rc != AD_OK) return rc;
    if (fsz == 0 || fsz > 16ULL * 1024ULL * 1024ULL) {
        set_err(err, cap, "JSON file '%s' invalid size %llu", leaf, static_cast<unsigned long long>(fsz));
        return AD_ERR_IO;
    }
    std::vector<uint8_t> buf(static_cast<size_t>(fsz));
    rc = pread_exact(fd.fd, buf.data(), fsz, 0, err, cap);
    if (rc != AD_OK) return rc;
    if (!JsonParser::parse(reinterpret_cast<const char*>(buf.data()), buf.size(), out) ||
        out->kind != JsonVal::J_OBJECT) {
        set_err(err, cap, "JSON file '%s' failed strict JSON parse", leaf);
        return AD_ERR_SAFETENSORS;
    }
    return AD_OK;
}

/* ==========================================================================
 * Trusted Versioned Architecture Descriptors & Config Validation
 * ========================================================================== */

static inline bool json_get_i32(const JsonVal& obj, const char* k, int32_t* out, bool required = true, int32_t def_val = 0) {
    const JsonVal* v = obj.get(k);
    if (!v || v->kind == JsonVal::J_NULL) {
        if (required) return false;
        *out = def_val;
        return true;
    }
    if (v->kind != JsonVal::J_INT) return false;
    if (v->ival < std::numeric_limits<int32_t>::min() || v->ival > std::numeric_limits<int32_t>::max()) return false;
    *out = static_cast<int32_t>(v->ival);
    return true;
}

static inline bool json_get_f64(const JsonVal& obj, const char* k, double* out, bool required = true, double def_val = 0.0) {
    const JsonVal* v = obj.get(k);
    if (!v || v->kind == JsonVal::J_NULL) {
        if (required) return false;
        *out = def_val;
        return true;
    }
    if (v->kind != JsonVal::J_INT && v->kind != JsonVal::J_FLOAT) return false;
    if (!std::isfinite(v->dval)) return false;
    *out = v->dval;
    return true;
}

static inline bool json_get_bool(const JsonVal& obj, const char* k, int32_t* out, bool required = true, int32_t def_val = 0) {
    const JsonVal* v = obj.get(k);
    if (!v || v->kind == JsonVal::J_NULL) {
        if (required) return false;
        *out = def_val;
        return true;
    }
    if (v->kind != JsonVal::J_BOOL) return false;
    *out = v->bval ? 1 : 0;
    return true;
}

static inline int32_t load_and_validate_model_config(
    const char* model_dir,
    int32_t arch,
    int32_t quant_mode,
    int32_t load_text_encoders,
    AdModelConfig* out_cfg,
    char* err,
    int64_t cap) {
    if (!out_cfg) {
        set_err(err, cap, "out_cfg is null");
        return AD_ERR_INVALID_ARG;
    }
    if (arch != AD_ARCH_FLUX && arch != AD_ARCH_DIT) {
        set_err(err, cap, "unsupported arch=%d", arch);
        return AD_ERR_INVALID_ARG;
    }
    if (quant_mode == AD_QUANT_W4A16) {
        set_err(err, cap, "AD_QUANT_W4A16 is deferred post-v1");
        return AD_ERR_UNSUPPORTED;
    }
    if (quant_mode != AD_QUANT_BF16) {
        set_err(err, cap, "unsupported quant_mode=%d", quant_mode);
        return AD_ERR_INVALID_ARG;
    }
    if (load_text_encoders != 0 && load_text_encoders != 1) {
        set_err(err, cap, "load_text_encoders must be 0 or 1");
        return AD_ERR_INVALID_ARG;
    }

    ScopedFd root_fd;
    int32_t rc = open_root_dir(model_dir, &root_fd, err, cap);
    if (rc != AD_OK) return rc;

    ScopedFd xf_fd, vae_fd, sch_fd;
    rc = open_subdir_nofollow(root_fd.fd, "transformer", &xf_fd, err, cap);
    if (rc != AD_OK) return rc;
    rc = open_subdir_nofollow(root_fd.fd, "vae", &vae_fd, err, cap);
    if (rc != AD_OK) return rc;
    rc = open_subdir_nofollow(root_fd.fd, "scheduler", &sch_fd, err, cap);
    if (rc != AD_OK) return rc;

    JsonVal j_xf, j_vae, j_sch;
    rc = read_json_in_dir(xf_fd.fd, "config.json", &j_xf, err, cap);
    if (rc != AD_OK) return rc;
    rc = read_json_in_dir(vae_fd.fd, "config.json", &j_vae, err, cap);
    if (rc != AD_OK) return rc;
    rc = read_json_in_dir(sch_fd.fd, "scheduler_config.json", &j_sch, err, cap);
    if (rc != AD_OK) return rc;

    AdModelConfig cfg {};
    cfg.abi_version = AD_ABI_VERSION;
    cfg.arch = arch;
    cfg.quant_mode = quant_mode;
    cfg.has_text_encoders = (arch == AD_ARCH_FLUX) ? load_text_encoders : 0;

    if (arch == AD_ARCH_FLUX) {
        /* Trusted descriptor: FLUX_1_V1 */
        int32_t num_layers = 0, num_single_layers = 0, num_heads = 0, head_dim = 0;
        int32_t in_ch = 0, joint_dim = 0, pooled_dim = 0, patch_sz = 1, guid_emb = 0;
        if (!json_get_i32(j_xf, "num_layers", &num_layers) ||
            !json_get_i32(j_xf, "num_single_layers", &num_single_layers) ||
            !json_get_i32(j_xf, "num_attention_heads", &num_heads) ||
            !json_get_i32(j_xf, "attention_head_dim", &head_dim) ||
            !json_get_i32(j_xf, "in_channels", &in_ch) ||
            !json_get_i32(j_xf, "joint_attention_dim", &joint_dim) ||
            !json_get_i32(j_xf, "pooled_projection_dim", &pooled_dim) ||
            !json_get_i32(j_xf, "patch_size", &patch_sz, false, 1) ||
            !json_get_bool(j_xf, "guidance_embeds", &guid_emb, false, 0)) {
            set_err(err, cap, "FLUX transformer/config.json missing required fields");
            return AD_ERR_INVALID_ARG;
        }
        /* Strict topology verification against FLUX_1_V1 */
        const JsonVal* j_rope = j_xf.get("axes_dims_rope");
        if (!j_rope || j_rope->kind != JsonVal::J_ARRAY || j_rope->arr.size() != 3 ||
            j_rope->arr[0].kind != JsonVal::J_INT || j_rope->arr[1].kind != JsonVal::J_INT || j_rope->arr[2].kind != JsonVal::J_INT) {
            set_err(err, cap, "FLUX transformer/config.json invalid axes_dims_rope");
            return AD_ERR_INVALID_ARG;
        }
        int32_t r0 = 0, r1 = 0, r2 = 0;
        if (!checked_i64_to_i32(j_rope->arr[0].ival, &r0) ||
            !checked_i64_to_i32(j_rope->arr[1].ival, &r1) ||
            !checked_i64_to_i32(j_rope->arr[2].ival, &r2)) {
            set_err(err, cap, "FLUX transformer/config.json axes_dims_rope int32 overflow");
            return AD_ERR_INVALID_ARG;
        }
        if (num_layers < 1 || num_layers > 64 || num_single_layers < 0 || num_single_layers > 64 ||
            num_heads != 24 || head_dim != 128 || in_ch != 64 || joint_dim != 4096 ||
            pooled_dim != 768 || patch_sz != 1 || r0 != 16 || r1 != 56 || r2 != 56) {
            set_err(err, cap, "FLUX transformer/config.json does not match trusted descriptor FLUX_1_V1");
            return AD_ERR_INVALID_ARG;
        }
        cfg.num_layers = num_layers;
        cfg.num_single_layers = num_single_layers;
        cfg.num_heads = num_heads;
        cfg.head_dim = head_dim;
        cfg.hidden_dim = num_heads * head_dim; /* 3072 */
        cfg.in_channels = in_ch;
        cfg.out_channels = in_ch;
        cfg.patch_size = patch_sz;
        cfg.sample_size = 128;
        cfg.joint_attn_dim = joint_dim;
        cfg.pooled_dim = pooled_dim;
        cfg.axes_dims_rope[0] = r0;
        cfg.axes_dims_rope[1] = r1;
        cfg.axes_dims_rope[2] = r2;
        cfg.guidance_embeds = guid_emb;
        cfg.num_classes = 0;

        /* VAE config */
        int32_t vae_lat_ch = 0, vae_lpb = 0, vae_groups = 0, vae_pqc = 0;
        double vae_scale = 0.0, vae_shift = 0.0;
        if (!json_get_i32(j_vae, "latent_channels", &vae_lat_ch) ||
            !json_get_i32(j_vae, "layers_per_block", &vae_lpb) ||
            !json_get_i32(j_vae, "norm_num_groups", &vae_groups) ||
            !json_get_bool(j_vae, "use_post_quant_conv", &vae_pqc, false, 1) ||
            !json_get_f64(j_vae, "scaling_factor", &vae_scale, false, 0.3611) ||
            !json_get_f64(j_vae, "shift_factor", &vae_shift, false, 0.0)) {
            set_err(err, cap, "FLUX vae/config.json missing required fields");
            return AD_ERR_INVALID_ARG;
        }
        const JsonVal* j_boc = j_vae.get("block_out_channels");
        if (!j_boc || j_boc->kind != JsonVal::J_ARRAY || j_boc->arr.size() != 4) {
            set_err(err, cap, "FLUX vae/config.json invalid block_out_channels");
            return AD_ERR_INVALID_ARG;
        }
        int32_t boc[4];
        for (int i = 0; i < 4; ++i) {
            if (j_boc->arr[i].kind != JsonVal::J_INT || !checked_i64_to_i32(j_boc->arr[i].ival, &boc[i])) {
                set_err(err, cap, "FLUX vae/config.json invalid block_out_channels element");
                return AD_ERR_INVALID_ARG;
            }
        }
        if (vae_lat_ch != 16 || vae_lpb != 2 || vae_groups != 32 ||
            boc[0] != 128 || boc[1] != 256 || boc[2] != 512 || boc[3] != 512) {
            set_err(err, cap, "FLUX vae/config.json does not match trusted descriptor FLUX_1_V1");
            return AD_ERR_INVALID_ARG;
        }
        cfg.vae_latent_channels = vae_lat_ch;
        for (int i = 0; i < 4; ++i) cfg.vae_block_out_channels[i] = boc[i];
        cfg.vae_layers_per_block = vae_lpb;
        cfg.vae_norm_num_groups = vae_groups;
        cfg.vae_use_post_quant_conv = vae_pqc;
        cfg.norm_eps = 1e-6f;
        if (!checked_f64_to_f32(vae_scale, &cfg.vae_scaling_factor) ||
            !checked_f64_to_f32(vae_shift, &cfg.vae_shift_factor) ||
            !std::isfinite(cfg.norm_eps) || cfg.norm_eps <= 0.0f ||
            cfg.vae_scaling_factor <= 0.0f) {
            set_err(err, cap, "FLUX invalid runtime norm_eps/vae_scaling_factor/vae_shift_factor");
            return AD_ERR_INVALID_ARG;
        }

        /* Scheduler config (FP64 precision preserved) */
        int32_t dyn = 0, base_seq = 256, max_seq = 4096, ntrain = 1000;
        double sh = 1.0, bsh = 0.5, msh = 1.15;
        if (!json_get_bool(j_sch, "use_dynamic_shifting", &dyn, false, 0) ||
            !json_get_i32(j_sch, "base_image_seq_len", &base_seq, false, 256) ||
            !json_get_i32(j_sch, "max_image_seq_len", &max_seq, false, 4096) ||
            !json_get_i32(j_sch, "num_train_timesteps", &ntrain, false, 1000) ||
            !json_get_f64(j_sch, "shift", &sh, false, 1.0) ||
            !json_get_f64(j_sch, "base_shift", &bsh, false, 0.5) ||
            !json_get_f64(j_sch, "max_shift", &msh, false, 1.15)) {
            set_err(err, cap, "FLUX scheduler_config.json invalid fields");
            return AD_ERR_INVALID_ARG;
        }
        if (dyn) {
            if (!std::isfinite(bsh) || !std::isfinite(msh) || base_seq <= 0 || max_seq <= base_seq) {
                set_err(err, cap, "FLUX dynamic shifting config out of domain");
                return AD_ERR_INVALID_ARG;
            }
        } else {
            if (!std::isfinite(sh) || sh < 1.0 || sh > 64.0) {
                set_err(err, cap, "FLUX fixed shift %.8g out of supported domain [1.0, 64.0]", sh);
                return AD_ERR_INVALID_ARG;
            }
        }
        cfg.use_dynamic_shifting = dyn;
        cfg.base_image_seq_len = base_seq;
        cfg.max_image_seq_len = max_seq;
        cfg.num_train_timesteps = ntrain;
        cfg.sched_shift = sh;
        cfg.sched_base_shift = bsh;
        cfg.sched_max_shift = msh;

        /* Text encoder configs (validated when present or load_text_encoders == 1) */
        cfg.clip_vocab_size = 49408;
        cfg.clip_hidden_dim = 768;
        cfg.clip_num_layers = 12;
        cfg.clip_num_heads = 12;
        cfg.clip_max_len = 77;
        cfg.clip_eos_token_id = 2;
        cfg.t5_vocab_size = 32128;
        cfg.t5_hidden_dim = 4096;
        cfg.t5_ff_dim = 10240;
        cfg.t5_num_layers = 24;
        cfg.t5_num_heads = 64;
        cfg.t5_rel_bias_buckets = 32;

        if (load_text_encoders) {
            ScopedFd te1_fd, te2_fd;
            rc = open_subdir_nofollow(root_fd.fd, "text_encoder", &te1_fd, err, cap);
            if (rc != AD_OK) return rc;
            rc = open_subdir_nofollow(root_fd.fd, "text_encoder_2", &te2_fd, err, cap);
            if (rc != AD_OK) return rc;
            JsonVal j_te1, j_te2;
            rc = read_json_in_dir(te1_fd.fd, "config.json", &j_te1, err, cap);
            if (rc != AD_OK) return rc;
            rc = read_json_in_dir(te2_fd.fd, "config.json", &j_te2, err, cap);
            if (rc != AD_OK) return rc;

            int32_t cv = 0, ch = 0, cl = 0, cnh = 0, cm = 0, ceos = 2;
            if (!json_get_i32(j_te1, "vocab_size", &cv) ||
                !json_get_i32(j_te1, "hidden_size", &ch) ||
                !json_get_i32(j_te1, "num_hidden_layers", &cl) ||
                !json_get_i32(j_te1, "num_attention_heads", &cnh) ||
                !json_get_i32(j_te1, "max_position_embeddings", &cm) ||
                !json_get_i32(j_te1, "eos_token_id", &ceos, false, 2)) {
                set_err(err, cap, "CLIP text_encoder/config.json missing fields");
                return AD_ERR_INVALID_ARG;
            }
            if (cv != 49408 || ch != 768 || cl != 12 || cnh != 12 || cm != 77) {
                set_err(err, cap, "CLIP text_encoder/config.json does not match FLUX_1_V1");
                return AD_ERR_INVALID_ARG;
            }
            cfg.clip_eos_token_id = ceos;

            int32_t tv = 0, td = 0, tff = 0, tl = 0, tnh = 0, tb = 32;
            if (!json_get_i32(j_te2, "vocab_size", &tv) ||
                !json_get_i32(j_te2, "d_model", &td) ||
                !json_get_i32(j_te2, "d_ff", &tff) ||
                !json_get_i32(j_te2, "num_layers", &tl) ||
                !json_get_i32(j_te2, "num_heads", &tnh) ||
                !json_get_i32(j_te2, "relative_attention_num_buckets", &tb, false, 32)) {
                set_err(err, cap, "T5 text_encoder_2/config.json missing fields");
                return AD_ERR_INVALID_ARG;
            }
            if (tv != 32128 || td != 4096 || tff != 10240 || tl != 24 || tnh != 64 || tb != 32) {
                set_err(err, cap, "T5 text_encoder_2/config.json does not match FLUX_1_V1");
                return AD_ERR_INVALID_ARG;
            }
        }
    } else {
        /* Trusted descriptor: DIT_XL_2_256_V1 */
        int32_t num_layers = 0, num_heads = 0, head_dim = 0, in_ch = 0, out_ch = 0;
        int32_t patch_sz = 0, sample_sz = 0, num_classes = 0;
        if (!json_get_i32(j_xf, "num_layers", &num_layers) ||
            !json_get_i32(j_xf, "num_attention_heads", &num_heads) ||
            !json_get_i32(j_xf, "attention_head_dim", &head_dim) ||
            !json_get_i32(j_xf, "in_channels", &in_ch) ||
            !json_get_i32(j_xf, "out_channels", &out_ch) ||
            !json_get_i32(j_xf, "patch_size", &patch_sz) ||
            !json_get_i32(j_xf, "sample_size", &sample_sz) ||
            !json_get_i32(j_xf, "num_embeds_ada_norm", &num_classes)) {
            set_err(err, cap, "DiT transformer/config.json missing required fields");
            return AD_ERR_INVALID_ARG;
        }
        if (num_layers < 1 || num_layers > 64 || num_heads != 16 || head_dim != 72 ||
            in_ch != 4 || out_ch != 8 || patch_sz != 2 || sample_sz != 32 || num_classes != 1000) {
            set_err(err, cap, "DiT transformer/config.json does not match trusted descriptor DIT_XL_2_256_V1");
            return AD_ERR_INVALID_ARG;
        }
        cfg.num_layers = num_layers;
        cfg.num_single_layers = 0;
        cfg.num_heads = num_heads;
        cfg.head_dim = head_dim;
        cfg.hidden_dim = num_heads * head_dim; /* 1152 */
        cfg.in_channels = in_ch;
        cfg.out_channels = out_ch;
        cfg.patch_size = patch_sz;
        cfg.sample_size = sample_sz;
        cfg.num_classes = num_classes;

        int32_t vae_lat_ch = 0, vae_lpb = 0, vae_groups = 0, vae_pqc = 1;
        double vae_scale = 0.18215, vae_shift = 0.0;
        if (!json_get_i32(j_vae, "latent_channels", &vae_lat_ch) ||
            !json_get_i32(j_vae, "layers_per_block", &vae_lpb) ||
            !json_get_i32(j_vae, "norm_num_groups", &vae_groups) ||
            !json_get_bool(j_vae, "use_post_quant_conv", &vae_pqc, false, 1) ||
            !json_get_f64(j_vae, "scaling_factor", &vae_scale, false, 0.18215) ||
            !json_get_f64(j_vae, "shift_factor", &vae_shift, false, 0.0)) {
            set_err(err, cap, "DiT vae/config.json missing required fields");
            return AD_ERR_INVALID_ARG;
        }
        const JsonVal* j_boc = j_vae.get("block_out_channels");
        if (!j_boc || j_boc->kind != JsonVal::J_ARRAY || j_boc->arr.size() != 4) {
            set_err(err, cap, "DiT vae/config.json invalid block_out_channels");
            return AD_ERR_INVALID_ARG;
        }
        int32_t boc[4];
        for (int i = 0; i < 4; ++i) {
            if (j_boc->arr[i].kind != JsonVal::J_INT || !checked_i64_to_i32(j_boc->arr[i].ival, &boc[i])) {
                set_err(err, cap, "DiT vae/config.json invalid block_out_channels element");
                return AD_ERR_INVALID_ARG;
            }
        }
        if (vae_lat_ch != 4 || vae_lpb != 2 || vae_groups != 32 ||
            boc[0] != 128 || boc[1] != 256 || boc[2] != 512 || boc[3] != 512) {
            set_err(err, cap, "DiT vae/config.json does not match trusted descriptor DIT_XL_2_256_V1");
            return AD_ERR_INVALID_ARG;
        }
        double dit_norm_eps = 1e-5;
        if (!json_get_f64(j_xf, "norm_eps", &dit_norm_eps, false, 1e-5)) {
            set_err(err, cap, "DiT transformer/config.json invalid norm_eps");
            return AD_ERR_INVALID_ARG;
        }
        cfg.vae_latent_channels = vae_lat_ch;
        for (int i = 0; i < 4; ++i) cfg.vae_block_out_channels[i] = boc[i];
        cfg.vae_layers_per_block = vae_lpb;
        cfg.vae_norm_num_groups = vae_groups;
        cfg.vae_use_post_quant_conv = vae_pqc;
        if (!checked_f64_to_f32(dit_norm_eps, &cfg.norm_eps) ||
            !checked_f64_to_f32(vae_scale, &cfg.vae_scaling_factor) ||
            !checked_f64_to_f32(vae_shift, &cfg.vae_shift_factor) ||
            cfg.norm_eps <= 0.0f || cfg.vae_scaling_factor <= 0.0f) {
            set_err(err, cap, "DiT invalid runtime norm_eps/vae_scaling_factor/vae_shift_factor");
            return AD_ERR_INVALID_ARG;
        }

        int32_t ntrain = 1000;
        if (!json_get_i32(j_sch, "num_train_timesteps", &ntrain, false, 1000) || ntrain != 1000) {
            set_err(err, cap, "DiT scheduler_config.json requires num_train_timesteps=1000");
            return AD_ERR_INVALID_ARG;
        }
        cfg.num_train_timesteps = ntrain;
        cfg.sched_shift = 1.0;
        cfg.sched_base_shift = 0.0;
        cfg.sched_max_shift = 0.0;
    }

    *out_cfg = cfg;
    return AD_OK;
}

/* ==========================================================================
 * Authoritative C Slab Plan Validator & Schedule Validator
 * ========================================================================== */

static inline uint32_t canonical_region_phase(int32_t region_id) {
    if (region_id >= AD_REG_Z0 && region_id <= AD_REG_DPM_PREV_X0) return AD_PHASE_ALL;
    if (region_id >= AD_REG_TXT_TOK_IDS && region_id <= AD_REG_T5_BUCKET_LUT) return AD_PHASE_TEXT;
    if (region_id >= AD_REG_TXT_STREAM && region_id <= AD_REG_TEMB) return AD_PHASE_XFORM;
    if (region_id >= AD_REG_VAE_PING && region_id <= AD_REG_VAE_OUT) return AD_PHASE_VAE;
    return 0u;
}

static inline int32_t validate_run_config(const AdModelConfig* mc, const AdRunConfig* rc, char* err, int64_t cap) {
    if (!mc || !rc) {
        set_err(err, cap, "null model_cfg or run_cfg");
        return AD_ERR_INVALID_ARG;
    }
    if (mc->abi_version != AD_ABI_VERSION || rc->abi_version != AD_ABI_VERSION) {
        set_err(err, cap, "ABI version mismatch");
        return AD_ERR_INVALID_ARG;
    }
    if (rc->vae_fp32 != 0) {
        set_err(err, cap, "vae_fp32 != 0 is deferred post-v1");
        return AD_ERR_UNSUPPORTED;
    }
    if (rc->state_dtype != AD_STATE_BF16 && rc->state_dtype != AD_STATE_FP32) {
        set_err(err, cap, "invalid state_dtype=%d", rc->state_dtype);
        return AD_ERR_INVALID_ARG;
    }
    if (rc->use_cuda_graph != 0 && rc->use_cuda_graph != 1) {
        set_err(err, cap, "use_cuda_graph must be 0 or 1");
        return AD_ERR_INVALID_ARG;
    }
    if (rc->deterministic_plan != 0 && rc->deterministic_plan != 1) {
        set_err(err, cap, "deterministic_plan must be 0 or 1");
        return AD_ERR_INVALID_ARG;
    }
    if (rc->batch_size < 1 || rc->batch_size > AD_MAX_BATCH) {
        set_err(err, cap, "batch_size=%d out of [1, %d]", rc->batch_size, AD_MAX_BATCH);
        return AD_ERR_INVALID_ARG;
    }
    if (rc->num_steps < 1 || rc->num_steps > AD_MAX_STEPS) {
        set_err(err, cap, "num_steps=%d out of [1, %d]", rc->num_steps, AD_MAX_STEPS);
        return AD_ERR_INVALID_ARG;
    }
    if (mc->hidden_dim <= 0 || mc->num_heads <= 0 || mc->head_dim <= 0 ||
        static_cast<int64_t>(mc->num_heads) * static_cast<int64_t>(mc->head_dim) != static_cast<int64_t>(mc->hidden_dim)) {
        set_err(err, cap, "invalid model_cfg hidden_dim/num_heads/head_dim");
        return AD_ERR_INVALID_ARG;
    }
    if (mc->has_text_encoders != 0 && mc->has_text_encoders != 1) {
        set_err(err, cap, "invalid model_cfg has_text_encoders=%d", mc->has_text_encoders);
        return AD_ERR_INVALID_ARG;
    }
    if (mc->arch == AD_ARCH_FLUX) {
        if (rc->sched_kind != AD_SCHED_FLOW_EULER) {
            set_err(err, cap, "AD_ARCH_FLUX requires AD_SCHED_FLOW_EULER (got %d)", rc->sched_kind);
            return AD_ERR_INVALID_ARG;
        }
        if (rc->height < 64 || rc->height > AD_MAX_RESOLUTION || (rc->height % 16) != 0 ||
            rc->width < 64 || rc->width > AD_MAX_RESOLUTION || (rc->width % 16) != 0) {
            set_err(err, cap, "FLUX resolution %dx%d must be in [64, %d] and divisible by 16",
                    rc->height, rc->width, AD_MAX_RESOLUTION);
            return AD_ERR_INVALID_ARG;
        }
        if (rc->txt_len < 1 || rc->txt_len > AD_MAX_TXT_LEN) {
            set_err(err, cap, "FLUX txt_len=%d out of [1, %d]", rc->txt_len, AD_MAX_TXT_LEN);
            return AD_ERR_INVALID_ARG;
        }
        if (!std::isfinite(rc->guidance_scale)) {
            set_err(err, cap, "FLUX guidance_scale must be finite");
            return AD_ERR_INVALID_ARG;
        }
        if (mc->use_dynamic_shifting) {
            if (mc->base_image_seq_len <= 0 || mc->max_image_seq_len <= mc->base_image_seq_len ||
                !std::isfinite(mc->sched_base_shift) || !std::isfinite(mc->sched_max_shift)) {
                set_err(err, cap, "FLUX dynamic shifting model_cfg out of domain");
                return AD_ERR_INVALID_ARG;
            }
            uint64_t s_img = static_cast<uint64_t>(rc->height / 16) * static_cast<uint64_t>(rc->width / 16);
            double seq_span = static_cast<double>(mc->max_image_seq_len) - static_cast<double>(mc->base_image_seq_len);
            double m = (mc->sched_max_shift - mc->sched_base_shift) / seq_span;
            double b = mc->sched_base_shift - m * static_cast<double>(mc->base_image_seq_len);
            double mu = static_cast<double>(s_img) * m + b;
            if (!std::isfinite(mu) || mu < -4.0 || mu > 4.0) {
                set_err(err, cap, "FLUX dynamic shift mu=%.6g out of supported domain [-4.0, 4.0]", mu);
                return AD_ERR_INVALID_ARG;
            }
        }
    } else if (mc->arch == AD_ARCH_DIT) {
        if (rc->sched_kind != AD_SCHED_DDIM && rc->sched_kind != AD_SCHED_DPM2M) {
            set_err(err, cap, "AD_ARCH_DIT requires AD_SCHED_DDIM or AD_SCHED_DPM2M (got %d)", rc->sched_kind);
            return AD_ERR_INVALID_ARG;
        }
        if (rc->height != 256 || rc->width != 256) {
            set_err(err, cap, "DiT-XL/2 requires 256x256 (got %dx%d)", rc->height, rc->width);
            return AD_ERR_INVALID_ARG;
        }
        if (!std::isfinite(rc->cfg_scale) || rc->cfg_scale <= 1.0f) {
            set_err(err, cap, "DiT cfg_scale must be finite and > 1.0f");
            return AD_ERR_INVALID_ARG;
        }
    } else {
        set_err(err, cap, "invalid arch=%d", mc->arch);
        return AD_ERR_INVALID_ARG;
    }
    return AD_OK;
}

/* Compute exact minimum required bytes for each of the 43 canonical regions.
 * Mirrors diff_slab.aln and DiffusionProofs.lean byte-for-byte. */
static inline bool compute_required_region_sizes(
    const AdModelConfig* mc,
    const AdRunConfig* rc,
    uint64_t out_sizes[AD_REG_COUNT]) {
    for (int i = 0; i < AD_REG_COUNT; ++i) out_sizes[i] = 0;
    if (!mc || !rc || mc->hidden_dim <= 0 || mc->num_heads <= 0 || mc->head_dim <= 0 ||
        rc->batch_size <= 0 || rc->height <= 0 || rc->width <= 0 || rc->txt_len < 0) {
        return false;
    }
    auto cmul3 = [](uint64_t a, uint64_t b, uint64_t c, uint64_t* out) -> bool {
        uint64_t t = 0;
        return checked_mul_u64(a, b, &t) && checked_mul_u64(t, c, out);
    };
    auto cmul4 = [&](uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t* out) -> bool {
        uint64_t t = 0;
        return cmul3(a, b, c, &t) && checked_mul_u64(t, d, out);
    };

    const uint64_t B = static_cast<uint64_t>(rc->batch_size);
    const uint64_t H = static_cast<uint64_t>(rc->height);
    const uint64_t W = static_cast<uint64_t>(rc->width);
    const uint64_t H_lat = H / 8ULL;
    const uint64_t W_lat = W / 8ULL;
    const uint64_t S_vae = H_lat * W_lat;
    const uint64_t Br_eff = std::min<uint64_t>(256ULL, S_vae);

    const bool is_flux = (mc->arch == AD_ARCH_FLUX);
    const uint64_t C_lat = is_flux ? 16ULL : 4ULL;
    const uint64_t B_eff = is_flux ? B : (2ULL * B);
    const uint64_t S_img = (H_lat / 2ULL) * (W_lat / 2ULL);
    const uint64_t S_txt = is_flux ? static_cast<uint64_t>(rc->txt_len) : 0ULL;
    uint64_t S_tot = 0;
    if (!checked_add_u64(S_img, S_txt, &S_tot)) return false;
    const uint64_t D     = static_cast<uint64_t>(mc->hidden_dim);   /* 3072 FLUX, 1152 DiT */
    const uint64_t NH    = static_cast<uint64_t>(mc->num_heads);    /* 24 FLUX, 16 DiT */
    const uint64_t HD    = static_cast<uint64_t>(mc->head_dim);     /* 128 FLUX, 72 DiT */
    uint64_t FF_D = 0, nh_hd = 0, d3 = 0;
    if (!checked_mul_u64(4ULL, D, &FF_D) || !checked_mul_u64(NH, HD, &nh_hd) || !checked_mul_u64(3ULL, D, &d3)) {
        return false;
    }

    /* Persistent regions (AD_PHASE_ALL = 7) */
    uint64_t lat_elems = 0, lat4 = 0, lat2 = 0;
    if (!checked_mul_u64(B * C_lat, H_lat * W_lat, &lat_elems) ||
        !checked_mul_u64(lat_elems, 4ULL, &lat4) ||
        !checked_mul_u64(lat_elems, 2ULL, &lat2)) return false;

    out_sizes[AD_REG_Z0]            = lat4;
    out_sizes[AD_REG_LAT_F32]       = lat4;
    out_sizes[AD_REG_LAT_BF16]      = lat2;
    if (is_flux) {
        if (!cmul3(B, S_txt, 4096ULL * 2ULL, &out_sizes[AD_REG_PROMPT_EMBEDS])) return false;
        if (!checked_mul_u64(B, 768ULL * 2ULL, &out_sizes[AD_REG_POOLED_EMBEDS])) return false;
        if (!checked_mul_u64(S_tot, 64ULL * 4ULL, &out_sizes[AD_REG_ROPE_COS])) return false;
        out_sizes[AD_REG_ROPE_SIN] = out_sizes[AD_REG_ROPE_COS];
        out_sizes[AD_REG_RAW_MODEL_OUT] = lat4;
    } else {
        if (!checked_mul_u64(B_eff, 4ULL, &out_sizes[AD_REG_CLASS_IDS])) return false;
        if (!cmul3(S_img, D, 2ULL, &out_sizes[AD_REG_POS_EMB])) return false;
        if (!cmul3(B_eff, 8ULL * 4ULL, H_lat * W_lat, &out_sizes[AD_REG_RAW_MODEL_OUT])) return false;
        out_sizes[AD_REG_CFG_EPS] = lat4;
        if (rc->sched_kind == AD_SCHED_DPM2M) out_sizes[AD_REG_DPM_PREV_X0] = lat4;
    }
    out_sizes[AD_REG_SCHED_TABLES]  = sizeof(AdScheduleTables);
    out_sizes[AD_REG_STEP_IDX]      = 256ULL;
    out_sizes[AD_REG_CUBLAS_WS]     = 32ULL * 1024ULL * 1024ULL;
    out_sizes[AD_REG_GEMM_F32_STRIP]= 16ULL * 1024ULL * 1024ULL;
    if (!cmul4(B, H, W, 3ULL, &out_sizes[AD_REG_RGB8_OUT])) return false;

    /* Text-encoder overlay (AD_PHASE_TEXT = 1) */
    if (is_flux && mc->has_text_encoders) {
        const uint64_t S_te = std::max<uint64_t>(77ULL, S_txt);
        uint64_t tok_sum = 0;
        if (!checked_add_u64(77ULL, S_txt, &tok_sum)) return false;
        if (!cmul3(B, tok_sum, 4ULL, &out_sizes[AD_REG_TXT_TOK_IDS])) return false;
        if (!cmul3(B, S_te, 4096ULL * 2ULL, &out_sizes[AD_REG_TXT_HIDDEN])) return false;
        if (!cmul3(B, S_te, 3ULL * 4096ULL * 2ULL, &out_sizes[AD_REG_TXT_QKV])) return false;
        out_sizes[AD_REG_TXT_ATTN_OUT] = out_sizes[AD_REG_TXT_HIDDEN];
        if (!cmul3(B, S_te, 10240ULL * 2ULL, &out_sizes[AD_REG_TXT_FFN_A])) return false;
        out_sizes[AD_REG_TXT_FFN_B] = out_sizes[AD_REG_TXT_FFN_A];
        if (!checked_mul_u64(2ULL, S_txt, &out_sizes[AD_REG_T5_BUCKET_LUT])) return false;
    }

    /* Transformer overlay (AD_PHASE_XFORM = 2) */
    if (is_flux && !cmul4(B, S_txt, D, 2ULL, &out_sizes[AD_REG_TXT_STREAM])) return false;
    if (!cmul4(B_eff, S_img, D, 2ULL, &out_sizes[AD_REG_IMG_STREAM])) return false;
    if (!cmul4(B_eff, S_tot, D, 2ULL, &out_sizes[AD_REG_JOINT_HIDDEN])) return false;
    out_sizes[AD_REG_NORM_TMP] = out_sizes[AD_REG_JOINT_HIDDEN];
    if (!cmul4(B_eff, is_flux ? S_tot : S_img, d3, 2ULL, &out_sizes[AD_REG_QKV_BUF])) return false;
    if (!cmul4(B_eff, S_tot, nh_hd, 2ULL, &out_sizes[AD_REG_Q_PACK])) return false;
    out_sizes[AD_REG_K_PACK] = out_sizes[AD_REG_Q_PACK];
    out_sizes[AD_REG_V_PACK] = out_sizes[AD_REG_Q_PACK];
    if (is_flux) {
        out_sizes[AD_REG_ATTN_MLP_CAT] = out_sizes[AD_REG_QKV_BUF];
    } else {
        out_sizes[AD_REG_ATTN_MLP_CAT] = out_sizes[AD_REG_IMG_STREAM];
    }
    if (!cmul4(B_eff, S_tot, FF_D, 2ULL, &out_sizes[AD_REG_FF_HIDDEN])) return false;
    if (!cmul3(B_eff, is_flux ? 24ULL : 12ULL, D, &out_sizes[AD_REG_MOD_PARAMS])) return false;
    if (!cmul3(B_eff, D, 2ULL, &out_sizes[AD_REG_TEMB])) return false;

    /* VAE overlay (AD_PHASE_VAE = 4) */
    uint64_t ping_bytes = 0, pong_a = 0, pong_b = 0;
    if (!cmul4(B, H, W, 256ULL * 2ULL, &ping_bytes)) return false;
    if (!cmul4(B, H / 2ULL, W / 2ULL, 512ULL * 2ULL, &pong_a)) return false;
    if (!cmul4(B, H, W, 128ULL * 2ULL, &pong_b)) return false;
    uint64_t pong_bytes = std::max(pong_a, pong_b);

    out_sizes[AD_REG_VAE_PING]         = ping_bytes;
    out_sizes[AD_REG_VAE_PONG]         = pong_bytes;
    out_sizes[AD_REG_VAE_RES]          = pong_bytes;
    uint64_t vae_qkv_bytes = 0;
    if (!checked_mul_u64(S_vae, 1536ULL * 2ULL, &vae_qkv_bytes)) return false;
    out_sizes[AD_REG_VAE_IM2COL]       = std::max<uint64_t>(48ULL * 1024ULL * 1024ULL, vae_qkv_bytes);
    if (!cmul3(Br_eff, S_vae, 6ULL, &out_sizes[AD_REG_VAE_ATTN_SCRATCH])) return false;
    out_sizes[AD_REG_VAE_GN_STATS]     = 4ULL * 1024ULL * 1024ULL;
    if (!cmul4(B, H, W, 3ULL * 2ULL, &out_sizes[AD_REG_VAE_OUT])) return false;

    return true;
}

/* Build canonical slab plan in C (identical algorithm to diff_slab.aln and DiffusionProofs.lean) */
static inline bool build_canonical_slab_plan(const AdModelConfig* mc, const AdRunConfig* rc, AdSlabPlan* out) {
    uint64_t req[AD_REG_COUNT];
    if (!compute_required_region_sizes(mc, rc, req)) return false;
    std::memset(out, 0, sizeof(*out));
    out->abi_version = AD_ABI_VERSION;
    out->num_regions = AD_REG_COUNT;

    uint64_t cur = 0;
    /* Persistent prefix: 0..16 */
    for (int id = AD_REG_Z0; id <= AD_REG_DPM_PREV_X0; ++id) {
        uint64_t off = 0, sz_aligned = 0;
        if (!checked_align_up_256(cur, &off) || !checked_align_up_256(req[id], &sz_aligned)) return false;
        out->regions[id] = {id, AD_PHASE_ALL, off, req[id]};
        if (!checked_add_u64(off, sz_aligned, &cur)) return false;
    }
    uint64_t base = 0;
    if (!checked_align_up_256(cur, &base)) return false;

    auto layout_overlay = [&](int first_id, int last_id, uint32_t mask, uint64_t* end_out) -> bool {
        uint64_t c = base;
        for (int id = first_id; id <= last_id; ++id) {
            uint64_t off = 0, sz_aligned = 0;
            if (!checked_align_up_256(c, &off) || !checked_align_up_256(req[id], &sz_aligned)) return false;
            out->regions[id] = {id, mask, off, req[id]};
            if (!checked_add_u64(off, sz_aligned, &c)) return false;
        }
        *end_out = c;
        return true;
    };

    uint64_t t_end = base, x_end = base, v_end = base;
    if (!layout_overlay(AD_REG_TXT_TOK_IDS, AD_REG_T5_BUCKET_LUT, AD_PHASE_TEXT, &t_end)) return false;
    if (!layout_overlay(AD_REG_TXT_STREAM, AD_REG_TEMB, AD_PHASE_XFORM, &x_end)) return false;
    if (!layout_overlay(AD_REG_VAE_PING, AD_REG_VAE_OUT, AD_PHASE_VAE, &v_end)) return false;

    uint64_t max_end = std::max(base, std::max(t_end, std::max(x_end, v_end)));
    if (!checked_align_up_256(max_end, &out->total_work_bytes)) return false;
    return true;
}

} /* namespace ad */

/* ==========================================================================
 * Exported Host-Testable Validators & Regular-File Helper
 * ========================================================================== */

#ifdef AD_EXPORT_C_SYMBOLS
#define AD_C_EXPORT_LINKAGE extern "C"
#else
#define AD_C_EXPORT_LINKAGE extern "C" inline
#endif

AD_C_EXPORT_LINKAGE int32_t ad_validate_slab_plan(
    const AdModelConfig* model_cfg,
    const AdRunConfig* run_cfg,
    const AdSlabPlan* plan,
    int64_t vram_budget_bytes,
    char* err_buf,
    int64_t err_cap) {
    int32_t rc = ad::validate_run_config(model_cfg, run_cfg, err_buf, err_cap);
    if (rc != AD_OK) return rc;
    if (!plan) {
        ad::set_err(err_buf, err_cap, "plan is null");
        return AD_ERR_INVALID_ARG;
    }
    if (plan->abi_version != AD_ABI_VERSION) {
        ad::set_err(err_buf, err_cap, "plan abi_version=%u != %u", plan->abi_version, AD_ABI_VERSION);
        return AD_ERR_INVALID_ARG;
    }
    if (plan->num_regions > AD_MAX_SLAB_REGIONS) {
        ad::set_err(err_buf, err_cap, "plan num_regions=%u exceeds max %u", plan->num_regions, AD_MAX_SLAB_REGIONS);
        return AD_ERR_INVALID_ARG;
    }
    if (vram_budget_bytes <= 0 || model_cfg->weight_bytes < 0) {
        ad::set_err(err_buf, err_cap, "invalid vram_budget_bytes or weight_bytes");
        return AD_ERR_INVALID_ARG;
    }

    uint64_t req[AD_REG_COUNT];
    if (!ad::compute_required_region_sizes(model_cfg, run_cfg, req)) {
        ad::set_err(err_buf, err_cap, "required region size arithmetic overflow");
        return AD_ERR_INVALID_ARG;
    }

    bool seen[AD_REG_COUNT] {};
    struct PlacedIv { uint64_t off, end; uint32_t mask; int32_t id; };
    std::vector<PlacedIv> active;
    active.reserve(plan->num_regions);

    uint64_t max_end = 0;
    for (uint32_t i = 0; i < plan->num_regions; ++i) {
        const AdSlabRegion& r = plan->regions[i];
        if (r.region_id < 0 || r.region_id >= AD_REG_COUNT) {
            ad::set_err(err_buf, err_cap, "unknown region_id=%d", r.region_id);
            return AD_ERR_INVALID_ARG;
        }
        if (seen[r.region_id]) {
            ad::set_err(err_buf, err_cap, "duplicate region_id=%d", r.region_id);
            return AD_ERR_INVALID_ARG;
        }
        seen[r.region_id] = true;

        uint32_t expected_mask = ad::canonical_region_phase(r.region_id);
        if (r.phase_mask != expected_mask) {
            ad::set_err(err_buf, err_cap, "region %d phase_mask=0x%x != canonical 0x%x",
                        r.region_id, r.phase_mask, expected_mask);
            return AD_ERR_INVALID_ARG;
        }
        if ((r.offset % AD_SLAB_ALIGN) != 0) {
            ad::set_err(err_buf, err_cap, "region %d offset=%llu not 256-byte aligned",
                        r.region_id, static_cast<unsigned long long>(r.offset));
            return AD_ERR_INVALID_ARG;
        }
        if (req[r.region_id] == 0 && r.size != 0) {
            ad::set_err(err_buf, err_cap, "optional region %d must have size=0 when unused (got %llu)",
                        r.region_id, static_cast<unsigned long long>(r.size));
            return AD_ERR_INVALID_ARG;
        }
        if (r.size < req[r.region_id]) {
            ad::set_err(err_buf, err_cap, "region %d size=%llu < required=%llu",
                        r.region_id, static_cast<unsigned long long>(r.size),
                        static_cast<unsigned long long>(req[r.region_id]));
            return AD_ERR_INVALID_ARG;
        }
        uint64_t end = 0;
        if (!ad::checked_add_u64(r.offset, r.size, &end)) {
            ad::set_err(err_buf, err_cap, "region %d offset+size uint64 overflow", r.region_id);
            return AD_ERR_INVALID_ARG;
        }
        if (end > max_end) max_end = end;
        if (r.size > 0) {
            active.push_back({r.offset, end, expected_mask, r.region_id});
        }
    }

    for (int id = 0; id < AD_REG_COUNT; ++id) {
        if (!seen[id]) {
            ad::set_err(err_buf, err_cap, "missing required region_id=%d", id);
            return AD_ERR_INVALID_ARG;
        }
    }

    /* Check strict interval disjointness per phase (O(R log R) per phase bit) */
    const uint32_t phase_bits[3] = {AD_PHASE_TEXT, AD_PHASE_XFORM, AD_PHASE_VAE};
    for (uint32_t bit : phase_bits) {
        std::vector<PlacedIv> phase_ivs;
        phase_ivs.reserve(active.size());
        for (const auto& iv : active) {
            if ((iv.mask & bit) != 0) phase_ivs.push_back(iv);
        }
        std::sort(phase_ivs.begin(), phase_ivs.end(), [](const PlacedIv& a, const PlacedIv& b) {
            return a.off != b.off ? a.off < b.off : a.end < b.end;
        });
        for (size_t i = 1; i < phase_ivs.size(); ++i) {
            if (phase_ivs[i - 1].end > phase_ivs[i].off) {
                ad::set_err(err_buf, err_cap, "overlapping regions %d and %d in phase 0x%x",
                            phase_ivs[i - 1].id, phase_ivs[i].id, bit);
                return AD_ERR_INVALID_ARG;
            }
        }
    }

    uint64_t expected_total = 0;
    if (!ad::checked_align_up_256(max_end, &expected_total)) {
        ad::set_err(err_buf, err_cap, "total_work_bytes align overflow");
        return AD_ERR_INVALID_ARG;
    }
    if (plan->total_work_bytes != expected_total) {
        ad::set_err(err_buf, err_cap, "total_work_bytes=%llu != expected alignUp256(max_end)=%llu",
                    static_cast<unsigned long long>(plan->total_work_bytes),
                    static_cast<unsigned long long>(expected_total));
        return AD_ERR_INVALID_ARG;
    }

    uint64_t total_vram = 0;
    if (!ad::checked_add_u64(static_cast<uint64_t>(model_cfg->weight_bytes), plan->total_work_bytes, &total_vram) ||
        total_vram > static_cast<uint64_t>(vram_budget_bytes)) {
        ad::set_err(err_buf, err_cap, "weight_bytes + total_work_bytes exceeds vram_budget_bytes");
        return AD_ERR_OOM;
    }

    return AD_OK;
}

AD_C_EXPORT_LINKAGE int32_t ad_validate_schedule(
    const AdModelConfig* model_cfg,
    const AdRunConfig* run_cfg,
    const AdScheduleTables* sched,
    char* err_buf,
    int64_t err_cap) {
    int32_t rc = ad::validate_run_config(model_cfg, run_cfg, err_buf, err_cap);
    if (rc != AD_OK) return rc;
    if (!sched) {
        ad::set_err(err_buf, err_cap, "sched is null");
        return AD_ERR_INVALID_ARG;
    }
    if (sched->abi_version != AD_ABI_VERSION) {
        ad::set_err(err_buf, err_cap, "sched abi_version mismatch");
        return AD_ERR_INVALID_ARG;
    }
    if (sched->num_steps != run_cfg->num_steps || sched->sched_kind != run_cfg->sched_kind) {
        ad::set_err(err_buf, err_cap, "sched num_steps/sched_kind mismatch with run_cfg");
        return AD_ERR_INVALID_ARG;
    }
    const int N = sched->num_steps;
    if (!std::isfinite(sched->guidance_scalar)) {
        ad::set_err(err_buf, err_cap, "non-finite guidance_scalar");
        return AD_ERR_INVALID_ARG;
    }
    for (int i = 0; i < N; ++i) {
        if (!std::isfinite(sched->timesteps[i]) || !std::isfinite(sched->alpha_t[i]) ||
            !std::isfinite(sched->sigma_t[i]) || !std::isfinite(sched->inv_alpha[i]) ||
            !std::isfinite(sched->sigma_over_alpha[i]) || !std::isfinite(sched->ddim_a_prev[i]) ||
            !std::isfinite(sched->ddim_b_prev[i]) || !std::isfinite(sched->dpm_sigma_ratio[i]) ||
            !std::isfinite(sched->dpm_alpha_expm1[i]) || !std::isfinite(sched->dpm_inv_r[i]) ||
            !std::isfinite(sched->dpm_c0[i]) || !std::isfinite(sched->dpm_c1[i]) ||
            !std::isfinite(sched->dpm_c2[i])) {
            ad::set_err(err_buf, err_cap, "non-finite entry in AdScheduleTables at step %d", i);
            return AD_ERR_INVALID_ARG;
        }
    }

    if (sched->sched_kind == AD_SCHED_FLOW_EULER) {
        for (int i = 0; i <= N; ++i) {
            if (!std::isfinite(sched->sigmas[i]) || sched->sigmas[i] < 0.0f || sched->sigmas[i] > 1.0f) {
                ad::set_err(err_buf, err_cap, "FLOW_EULER sigmas[%d]=%.8g out of [0, 1]", i, sched->sigmas[i]);
                return AD_ERR_INVALID_ARG;
            }
        }
        for (int i = 0; i < N; ++i) {
            if (!(sched->sigmas[i + 1] < sched->sigmas[i])) {
                ad::set_err(err_buf, err_cap, "FLOW_EULER sigmas not strictly decreasing at %d", i);
                return AD_ERR_INVALID_ARG;
            }
        }
        if (sched->sigmas[N] != 0.0f) {
            ad::set_err(err_buf, err_cap, "FLOW_EULER terminal sigmas[N] != 0.0");
            return AD_ERR_INVALID_ARG;
        }
    } else if (sched->sched_kind == AD_SCHED_DDIM || sched->sched_kind == AD_SCHED_DPM2M) {
        const float T = static_cast<float>(model_cfg->num_train_timesteps);
        for (int i = 0; i < N; ++i) {
            if (sched->timesteps[i] < 0.0f || sched->timesteps[i] >= T) {
                ad::set_err(err_buf, err_cap, "timestep[%d]=%.6g out of [0, %.0f)", i, sched->timesteps[i], T);
                return AD_ERR_INVALID_ARG;
            }
            if (i + 1 < N && !(sched->timesteps[i + 1] < sched->timesteps[i])) {
                ad::set_err(err_buf, err_cap, "timesteps not strictly decreasing at %d", i);
                return AD_ERR_INVALID_ARG;
            }
            if (!(sched->alpha_t[i] > 0.0f)) {
                ad::set_err(err_buf, err_cap, "alpha_t[%d] must be > 0", i);
                return AD_ERR_INVALID_ARG;
            }
        }
        if (sched->sched_kind == AD_SCHED_DDIM) {
            for (int i = 0; i < N; ++i) {
                if (sched->step_order[i] != 1) {
                    ad::set_err(err_buf, err_cap, "DDIM step_order[%d]=%d != 1", i, sched->step_order[i]);
                    return AD_ERR_INVALID_ARG;
                }
            }
        } else {
            /* Exact canonical terminal-first order vector: [1, 2, ..., 2, 1] */
            for (int i = 0; i < N; ++i) {
                int expected_ord = (i == 0 || i == N - 1) ? 1 : 2;
                if (sched->step_order[i] != expected_ord) {
                    ad::set_err(err_buf, err_cap, "DPM2M step_order[%d]=%d != canonical %d",
                                i, sched->step_order[i], expected_ord);
                    return AD_ERR_INVALID_ARG;
                }
            }
            if (sched->dpm_c0[N - 1] != 0.0f || sched->dpm_c1[N - 1] != 1.0f || sched->dpm_c2[N - 1] != 0.0f) {
                ad::set_err(err_buf, err_cap, "DPM2M terminal c0/c1/c2 must be 0/1/0");
                return AD_ERR_INVALID_ARG;
            }
        }
    } else {
        ad::set_err(err_buf, err_cap, "unknown sched_kind=%d", sched->sched_kind);
        return AD_ERR_INVALID_ARG;
    }

    return AD_OK;
}

namespace ad {
inline int32_t select_archive_unambiguous(
    int comp_fd, const char* subdir, const char* single_leaf, const char* index_leaf,
    bool* out_use_single, char* err, int64_t cap) {
    struct stat st_single {}, st_index {};
    bool has_single = false;
    if (::fstatat(comp_fd, single_leaf, &st_single, AT_SYMLINK_NOFOLLOW) == 0) {
        has_single = true;
    } else if (errno != ENOENT) {
        set_err(err, cap, "fstatat failed for '%s/%s': %s", subdir, single_leaf, std::strerror(errno));
        return AD_ERR_IO;
    }
    bool has_index = false;
    if (index_leaf != nullptr) {
        if (::fstatat(comp_fd, index_leaf, &st_index, AT_SYMLINK_NOFOLLOW) == 0) {
            has_index = true;
        } else if (errno != ENOENT) {
            set_err(err, cap, "fstatat failed for '%s/%s': %s", subdir, index_leaf, std::strerror(errno));
            return AD_ERR_IO;
        }
    }
    if (has_single && has_index) {
        set_err(err, cap, "ambiguous checkpoint '%s': both '%s' and '%s' exist", subdir, single_leaf, index_leaf);
        return AD_ERR_SAFETENSORS;
    }
    if (!has_single && !has_index) {
        set_err(err, cap, "missing required safetensors '%s/%s'", subdir, index_leaf ? index_leaf : single_leaf);
        return AD_ERR_IO;
    }
    *out_use_single = has_single;
    return AD_OK;
}
} /* namespace ad */

AD_C_EXPORT_LINKAGE int32_t ad_ffi_read_model_file(
    const char* model_dir,
    const char* subdir,
    const char* leaf,
    int64_t max_bytes,
    uint8_t* dst,
    int64_t dst_cap,
    int64_t* out_len) {
    char err[256] {};
    if (!model_dir || !subdir || !leaf || !dst || !out_len ||
        max_bytes <= 0 || max_bytes > AD_MAX_MODEL_FILE_BYTES || dst_cap < 0) {
        return AD_ERR_INVALID_ARG;
    }
    if (!ad::is_allowed_tokenizer_file(subdir, leaf)) {
        return AD_ERR_INVALID_ARG;
    }
    ad::ScopedFd root_fd, sub_fd, file_fd;
    int32_t rc = ad::open_root_dir(model_dir, &root_fd, err, sizeof(err));
    if (rc != AD_OK) return rc;
    rc = ad::open_subdir_nofollow(root_fd.fd, subdir, &sub_fd, err, sizeof(err));
    if (rc != AD_OK) return rc;
    uint64_t fsz = 0;
    rc = ad::open_regfile_nofollow(sub_fd.fd, leaf, &file_fd, &fsz, err, sizeof(err));
    if (rc != AD_OK) return rc;
    if (fsz > static_cast<uint64_t>(max_bytes)) {
        return AD_ERR_IO;
    }
    if (fsz > static_cast<uint64_t>(dst_cap)) {
        return AD_ERR_INVALID_ARG;
    }
    rc = ad::pread_exact(file_fd.fd, dst, fsz, 0, err, sizeof(err));
    if (rc != AD_OK) return rc;
    *out_len = static_cast<int64_t>(fsz);
    return AD_OK;
}

#endif /* AD_SAFETENSORS_CUH */
