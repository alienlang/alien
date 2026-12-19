/* Host regression test for AlienServe C++/CUDA host validation, FFI bounds,
 * mini_json/Safetensors hardening, slot_bad fail-closed behavior, geometry/EOS
 * guards, and verbatim k_sample_rows CPU coroutine emulation (no GPU required). */
#include "alien_serve_cuda.cu"

#include <cassert>
#include <climits>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <fcntl.h>
#include <fstream>
#include <string>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include <vector>

extern "C" int as_test_verbatim_k_sample_rows(void);
extern "C" int as_test_verbatim_k_spec_verify(void);
extern "C" void as_awq_emul_exec_repack(dim3 grid, dim3 block, void* const* args, int nargs);
extern "C" void as_awq_emul_exec_build_marlin(dim3 grid, dim3 block, void* const* args, int nargs);
extern "C" void as_awq_emul_exec_dequant_to_bf16(dim3 grid, dim3 block, void* const* args, int nargs);
extern "C" void as_awq_emul_exec_dequant_to_fp32(dim3 grid, dim3 block, void* const* args, int nargs);
extern "C" uint64_t mock_cuda_default_stream_sync_count(void);
extern "C" void mock_cuda_fail_next_memcpy_async(int countdown);
extern "C" void mock_cuda_fail_next_default_sync(int countdown);

#define CHECK(cond, msg) do { \
    if (!(cond)) { \
        fprintf(stderr, "[FAIL] %s:%d: %s\n", __FILE__, __LINE__, (msg)); \
        return 1; \
    } \
} while (0)

static void rm_rf(const std::string& path) {
    struct stat st{};
    if (lstat(path.c_str(), &st) != 0) return;
    if (S_ISDIR(st.st_mode)) {
        DIR* d = opendir(path.c_str());
        if (d) {
            struct dirent* ent;
            while ((ent = readdir(d)) != nullptr) {
                if (strcmp(ent->d_name, ".") == 0 || strcmp(ent->d_name, "..") == 0) continue;
                rm_rf(path + "/" + ent->d_name);
            }
            closedir(d);
        }
        rmdir(path.c_str());
    } else {
        unlink(path.c_str());
    }
}

/* Parse a JSON string placed in an exact-size heap buffer (no trailing NUL) for ASan bounds checks. */
static bool parse_exact_heap(const std::string& s, mini_json::Value& out) {
    out = mini_json::Value{};
    char* buf = new char[s.size() ? s.size() : 1];
    if (!s.empty()) std::memcpy(buf, s.data(), s.size());
    bool ok = mini_json::parse(buf, s.size(), out);
    delete[] buf;
    return ok;
}

/* Parse a JSON string placed flush against a PROT_NONE guard page so any 1-byte
 * out-of-bounds read triggers SIGSEGV even on non-ASan -O2 builds. */
static bool parse_guard_page(const std::string& s, mini_json::Value& out) {
    out = mini_json::Value{};
    long pg = sysconf(_SC_PAGESIZE);
    if (pg <= 0 || s.size() > (size_t)pg) return parse_exact_heap(s, out);
    void* mem = mmap(nullptr, (size_t)pg * 2, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (mem == MAP_FAILED) return parse_exact_heap(s, out);
    if (mprotect((char*)mem + pg, (size_t)pg, PROT_NONE) != 0) {
        munmap(mem, (size_t)pg * 2);
        return parse_exact_heap(s, out);
    }
    char* start = (char*)mem + pg - s.size();
    if (!s.empty()) std::memcpy(start, s.data(), s.size());
    bool ok = mini_json::parse(start, s.size(), out);
    munmap(mem, (size_t)pg * 2);
    return ok;
}

static void write_model_ex(const std::string& dir, const std::string& cfg_json,
                           int n_layers = 1, int n_q_heads = 1, int n_kv_heads = 1,
                           bool qk_norm = false, int vocab_size = 16,
                           const std::string* extra_st_entry = nullptr,
                           const std::string& hdr_pad = "") {
    mkdir(dir.c_str(), 0755);
    {
        std::ofstream f(dir + "/config.json");
        f << cfg_json;
    }
    struct T { std::string name; size_t d0, d1; };
    size_t H = (size_t)n_q_heads * 128;
    size_t Q = (size_t)n_q_heads * 128;
    size_t KV = (size_t)n_kv_heads * 128;
    std::vector<T> ts = {
        {"model.embed_tokens.weight", (size_t)vocab_size, H},
        {"model.norm.weight", H, 0},
        {"lm_head.weight", (size_t)vocab_size, H},
    };
    for (int L = 0; L < n_layers; ++L) {
        std::string p = "model.layers." + std::to_string(L);
        ts.push_back({p + ".input_layernorm.weight", H, 0});
        ts.push_back({p + ".post_attention_layernorm.weight", H, 0});
        if (qk_norm) {
            ts.push_back({p + ".self_attn.q_norm.weight", 128, 0});
            ts.push_back({p + ".self_attn.k_norm.weight", 128, 0});
        }
        ts.push_back({p + ".self_attn.q_proj.weight", Q, H});
        ts.push_back({p + ".self_attn.k_proj.weight", KV, H});
        ts.push_back({p + ".self_attn.v_proj.weight", KV, H});
        ts.push_back({p + ".self_attn.o_proj.weight", H, Q});
        ts.push_back({p + ".mlp.gate_proj.weight", H, H});
        ts.push_back({p + ".mlp.up_proj.weight", H, H});
        ts.push_back({p + ".mlp.down_proj.weight", H, H});
    }
    std::string hdr = "{";
    size_t off = 0;
    for (size_t i = 0; i < ts.size(); ++i) {
        size_t nb = (ts[i].d1 ? ts[i].d0 * ts[i].d1 : ts[i].d0) * 2;
        if (i) hdr += ",";
        hdr += "\"" + ts[i].name + "\":{\"dtype\":\"BF16\",\"shape\":[" + std::to_string(ts[i].d0);
        if (ts[i].d1) hdr += "," + std::to_string(ts[i].d1);
        hdr += "],\"data_offsets\":[" + std::to_string(off) + "," + std::to_string(off + nb) + "]}";
        off += nb;
    }
    if (extra_st_entry) hdr += "," + *extra_st_entry;
    hdr += "}";
    hdr += hdr_pad;
    uint64_t hlen = hdr.size();
    std::ofstream sf(dir + "/model.safetensors", std::ios::binary);
    sf.write((const char*)&hlen, 8);
    sf.write(hdr.data(), hdr.size());
    std::string zeros(off, '\0');
    sf.write(zeros.data(), zeros.size());
}

static void write_model(const std::string& dir, const std::string& cfg_json, const std::string* extra_st_entry = nullptr) {
    write_model_ex(dir, cfg_json, 1, 1, 1, false, 16, extra_st_entry, "");
}

static void write_awq_model(const std::string& dir) {
    mkdir(dir.c_str(), 0755);
    {
        std::ofstream f(dir + "/config.json");
        f << R"({
            "model_type":"llama","hidden_size":128,"intermediate_size":128,
            "num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,
            "head_dim":128,"vocab_size":16,"max_position_embeddings":2048,
            "quantization_config":{"quant_method":"awq","bits":4,"group_size":128,"version":"gemm","zero_point":true}
        })";
    }
    struct T { std::string name; const char* dtype; size_t d0, d1, elem_bytes; };
    std::vector<T> ts = {
        {"model.embed_tokens.weight", "BF16", 16, 128, 2},
        {"model.norm.weight", "BF16", 128, 0, 2},
        {"lm_head.weight", "BF16", 16, 128, 2},
        {"model.layers.0.input_layernorm.weight", "BF16", 128, 0, 2},
        {"model.layers.0.post_attention_layernorm.weight", "BF16", 128, 0, 2},
    };
    const char* projs[] = {
        "model.layers.0.self_attn.q_proj", "model.layers.0.self_attn.k_proj",
        "model.layers.0.self_attn.v_proj", "model.layers.0.self_attn.o_proj",
        "model.layers.0.mlp.gate_proj", "model.layers.0.mlp.up_proj", "model.layers.0.mlp.down_proj"
    };
    for (const char* p : projs) {
        ts.push_back({std::string(p) + ".qweight", "I32", 128, 16, 4});
        ts.push_back({std::string(p) + ".qzeros", "I32", 1, 16, 4});
        ts.push_back({std::string(p) + ".scales", "F32", 1, 128, 4});
    }
    std::string hdr = "{";
    size_t off = 0;
    for (size_t i = 0; i < ts.size(); ++i) {
        size_t nb = (ts[i].d1 ? ts[i].d0 * ts[i].d1 : ts[i].d0) * ts[i].elem_bytes;
        if (i) hdr += ",";
        hdr += "\"" + ts[i].name + "\":{\"dtype\":\"" + ts[i].dtype + "\",\"shape\":[" + std::to_string(ts[i].d0);
        if (ts[i].d1) hdr += "," + std::to_string(ts[i].d1);
        hdr += "],\"data_offsets\":[" + std::to_string(off) + "," + std::to_string(off + nb) + "]}";
        off += nb;
    }
    hdr += "}";
    uint64_t hlen = hdr.size();
    std::ofstream sf(dir + "/model.safetensors", std::ios::binary);
    sf.write((const char*)&hlen, 8);
    sf.write(hdr.data(), hdr.size());
    std::string zeros(off, '\0');
    sf.write(zeros.data(), zeros.size());
}

static int run_mini_json_tests() {
    mini_json::Value v;
    /* Guard-page truncation at EVERY length (0..5 hex digits) in both \u positions so any 1-byte over-read SIGSEGVs */
    const char* trunc_cases[] = {
        "\"", "\"\\", "\"\\u", "\"\\u1", "\"\\u12", "\"\\u123", "\"\\u1234", "\"\\u12345",
        "\"\\uD83D", "\"\\uD83D\\", "\"\\uD83D\\u", "\"\\uD83D\\uD", "\"\\uD83D\\uDE",
        "\"\\uD83D\\uDE0", "\"\\uD83D\\uDE00", "\"\\uD83D\\uDE001", "[1,\"ab",
        "{\"a\":\"ab", "{\"a\":1,\"b\":\"ab"
    };
    for (const char* tc : trunc_cases) {
        CHECK(!parse_guard_page(tc, v), "truncated escape/string must reject without OOB read");
    }
    CHECK(!parse_exact_heap("{\"a\":\"\\u0}}   ", v), "invalid \\u escape in object with trailing spaces must reject");
    CHECK(!parse_exact_heap("{\"a\":\"\\q}", v), "unknown escape in unterminated object string must reject");
    CHECK(!parse_exact_heap("\"\\q0041\"", v), "unknown escape \\q0041 must NOT decode as \\u0041");

    /* Hex validator exact boundary rejections ('/', ':', '@', 'G', '`', 'g') and acceptances ('0','9','a','f','A','F') */
    const char* bad_hex[] = {
        "\"\\u00/0\"", "\"\\u00:0\"", "\"\\u00@0\"", "\"\\u00G0\"", "\"\\u00`0\"", "\"\\u00g0\"",
        "\"\\u123g\"", "\"\\q\""
    };
    for (const char* bh : bad_hex) {
        CHECK(!parse_exact_heap(bh, v), "non-hex or unknown escape must reject");
    }
    CHECK(parse_exact_heap("\"\\u0030\\u0039\"", v) && v.as_str() == "09", "digit hex boundaries '0'..'9' must parse");
    CHECK(parse_exact_heap("\"\\u00ff\\u00aa\"", v), "lowercase hex boundary 'a'..'f' must parse");
    CHECK(v.as_str() == std::string("\xC3\xBF\xC2\xAA"), "lowercase \\u00ff\\u00aa must decode accurately");
    CHECK(parse_exact_heap("\"\\u00FF\\u00AA\"", v), "uppercase hex boundary 'A'..'F' must parse");
    CHECK(v.as_str() == std::string("\xC3\xBF\xC2\xAA"), "uppercase \\u00FF\\u00AA must decode accurately");

    CHECK(parse_exact_heap("\"\\b\\f\\\"\\\\\\/\\n\\r\\t\"", v), "standard JSON escapes must parse");
    CHECK(v.as_str() == std::string("\b\f\"\\/\n\r\t"), "standard JSON escapes must decode accurately");

    /* Exhaustive UTF-8 encoder boundaries, masks, shifts, and surrogate boundaries */
    struct Utf8Case { const char* json; const char* bytes; size_t nbytes; const char* desc; };
    const Utf8Case utf8_cases[] = {
        {"\"\\u0000\"", "\x00", 1, "U+0000 1-byte"},
        {"\"\\u007F\"", "\x7F", 1, "U+007F 1-byte max"},
        {"\"\\u0080\"", "\xC2\x80", 2, "U+0080 2-byte min"},
        {"\"\\u00C0\"", "\xC3\x80", 2, "U+00C0 2-byte shift"},
        {"\"\\u07FF\"", "\xDF\xBF", 2, "U+07FF 2-byte max"},
        {"\"\\u0800\"", "\xE0\xA0\x80", 3, "U+0800 3-byte min"},
        {"\"\\u0801\"", "\xE0\xA0\x81", 3, "U+0801 3-byte low bits"},
        {"\"\\u0840\"", "\xE0\xA1\x80", 3, "U+0840 3-byte mid bits"},
        {"\"\\u1234\"", "\xE1\x88\xB4", 3, "U+1234 3-byte all shifts"},
        {"\"\\uD7FF\"", "\xED\x9F\xBF", 3, "U+D7FF below surrogate range"},
        {"\"\\uD7FF\\uDC00\"", "\xED\x9F\xBF\xEF\xBF\xBD", 6, "U+D7FF followed by low surrogate must NOT pair"},
        {"\"\\uE000\"", "\xEE\x80\x80", 3, "U+E000 above surrogate range"},
        {"\"\\uE000\\uDC00\"", "\xEE\x80\x80\xEF\xBF\xBD", 6, "U+E000 followed by low surrogate must NOT pair"},
        {"\"\\uFFFF\"", "\xEF\xBF\xBF", 3, "U+FFFF 3-byte max"},
        {"\"\\uD800\\uDC00\"", "\xF0\x90\x80\x80", 4, "U+10000 4-byte min surrogate"},
        {"\"\\uD800\\uDC01\"", "\xF0\x90\x80\x81", 4, "U+10001 4-byte bit 0"},
        {"\"\\uD800\\uDC40\"", "\xF0\x90\x81\x80", 4, "U+10040 4-byte bit 6"},
        {"\"\\uD801\\uDC00\"", "\xF0\x90\x90\x80", 4, "U+10400 4-byte bit 10"},
        {"\"\\uD900\\uDC00\"", "\xF1\x90\x80\x80", 4, "U+50000 4-byte bit 18"},
        {"\"\\uD83D\\uDE00\"", "\xF0\x9F\x98\x80", 4, "U+1F600 surrogate pair"},
        {"\"\\uDBFF\\uDC00\"", "\xF4\x8F\xB0\x80", 4, "U+10FC00 max high + min low"},
        {"\"\\uD800\\uDFFF\"", "\xF0\x90\x8F\xBF", 4, "U+103FF min high + max low"},
        {"\"\\uDBFF\\uDFFF\"", "\xF4\x8F\xBF\xBF", 4, "U+10FFFF 4-byte max surrogate"},
        {"\"\\uD83D\"", "\xEF\xBF\xBD", 3, "lone high surrogate -> U+FFFD"},
        {"\"\\uD800\"", "\xEF\xBF\xBD", 3, "lone min high surrogate -> U+FFFD"},
        {"\"\\uDBFF\"", "\xEF\xBF\xBD", 3, "lone max high surrogate -> U+FFFD"},
        {"\"\\uDC00\"", "\xEF\xBF\xBD", 3, "lone min low surrogate -> U+FFFD"},
        {"\"\\uDFFF\"", "\xEF\xBF\xBD", 3, "lone max low surrogate -> U+FFFD"},
        {"\"\\uDC00\\uDC00\"", "\xEF\xBF\xBD\xEF\xBF\xBD", 6, "two low surrogates -> two U+FFFD"},
        {"\"\\uD800\\uDBFF\"", "\xEF\xBF\xBD\xEF\xBF\xBD", 6, "two high surrogates -> two U+FFFD"},
        {"\"\\uD83D\\uE000\"", "\xEF\xBF\xBD\xEE\x80\x80", 6, "high surrogate + U+E000"},
        {"\"\\uD83D\\u0041\"", "\xEF\xBF\xBD" "A", 4, "high surrogate + 'A'"},
        {"\"\\uD83DXuDE00\"", "\xEF\xBF\xBD" "XuDE00", 9, "high surrogate + non-backslash XuDE00"},
        {"\"\\uD83D\\nDE00\"", "\xEF\xBF\xBD" "\nDE00", 8, "high surrogate + \\n then DE00"},
    };
    for (const auto& uc : utf8_cases) {
        CHECK(parse_exact_heap(uc.json, v), uc.desc);
        CHECK(v.as_str() == std::string(uc.bytes, uc.nbytes), uc.desc);
    }
    CHECK(!parse_exact_heap("\"\\uD83D\\u123g\"", v), "high surrogate followed by invalid hex must reject");
    CHECK(!parse_exact_heap("\"\\uD83D\\uDE0\"", v), "high surrogate followed by 3-hex \\u must reject");

    /* Trailing whitespace (real config.json ends in \n; safetensors headers are space-padded) */
    CHECK(parse_exact_heap("123 ", v) && v.is_int && v.as_i64(-1) == 123 && v.as_f64(-1.0) == 123.0,
          "trailing space + integer as_f64 must work");
    CHECK(parse_exact_heap("{\"a\":1}\n", v) && v["a"].as_i64(-1) == 1 && v["a"].as_f64(-1.0) == 1.0,
          "trailing newline in JSON object must parse");
    CHECK(parse_exact_heap("[1, 2]\t\r\n  ", v) && v.arr.size() == 2, "trailing mixed whitespace must parse");
    CHECK(parse_exact_heap("-42", v) && v.is_int && v.as_i64(0) == -42 && v.as_f64(0.0) == -42.0,
          "negative integer must populate both i64 and num");
    CHECK(parse_exact_heap("1000000", v) && v.is_int && v.as_i64(0) == 1000000 && v.as_f64(0.0) == 1000000.0,
          "integer rope_theta 1000000 must read via as_f64");

    /* errno = 0 reset before strtoll (1e-400 underflow or ERANGE overflow before >2^53 integer) */
    CHECK(parse_exact_heap("[1e-400, 9007199254740993]", v) && v.arr.size() == 2,
          "underflow float followed by exact >2^53 int must parse");
    CHECK(v.arr[1].is_int && v.arr[1].as_i64(-1) == 9007199254740993LL,
          "errno must be cleared before strtoll so 9007199254740993 keeps exact precision");
    CHECK(parse_exact_heap("[99999999999999999999, 9007199254740993]", v) && v.arr.size() == 2,
          "overflow int followed by exact >2^53 int must parse");
    CHECK(!v.arr[0].is_int && v.arr[1].is_int && v.arr[1].as_i64(-1) == 9007199254740993LL,
          "ERANGE from prior strtoll must not poison subsequent strtoll");

    CHECK(!parse_exact_heap("16-2", v), "malformed number '16-2' must be rejected");
    CHECK(!parse_exact_heap("--5", v), "malformed number '--5' must be rejected");
    CHECK(!parse_exact_heap("1.2.3", v), "malformed number '1.2.3' must be rejected");
    CHECK(!parse_exact_heap("", v), "empty input must reject");
    CHECK(!parse_exact_heap("   ", v), "whitespace-only input must reject");

    CHECK(parse_exact_heap("9007199254740993", v) && v.is_int && v.as_i64(-1) == 9007199254740993LL,
          "exact int64 > 2^53 must preserve precision via is_int");
    CHECK(parse_exact_heap("9223372036854775807", v) && v.is_int && v.as_i64(0) == INT64_MAX,
          "INT64_MAX exact integer");
    CHECK(parse_exact_heap("-9223372036854775808", v) && v.is_int && v.as_i64(0) == INT64_MIN,
          "INT64_MIN exact integer");
    CHECK(parse_exact_heap("-9223372036854775809", v) && !v.is_int && v.as_i64(-999) == -999,
          "INT64_MIN-1 ERANGE falls back to double");
    CHECK(parse_exact_heap("1e2", v) && !v.is_int && v.as_i64(-1) == 100 && v.as_f64(-1.0) == 100.0,
          "lowercase 'e' exponent sets is_float");
    CHECK(parse_exact_heap("1E2", v) && !v.is_int && v.as_i64(-1) == 100 && v.as_f64(-1.0) == 100.0,
          "uppercase 'E' exponent sets is_float");

    CHECK(parse_exact_heap("1.5", v), "1.5 parses as J_NUM");
    CHECK(v.as_i64(-999) == -999, "1.5 must NOT convert via as_i64");
    CHECK(parse_exact_heap("-1.5", v) && v.as_i64(-999) == -999, "-1.5 must NOT convert via as_i64");

    CHECK(parse_exact_heap("99999999999999999999", v), "ERANGE int parses as double");
    CHECK(!v.is_int, "ERANGE int must NOT set is_int=true");
    CHECK(v.as_i64(-999) == -999, "ERANGE int > 2^53 must return def from as_i64 without UBSan");

    CHECK(parse_exact_heap("9007199254740994.0", v), "float > 2^53 parses as double");
    CHECK(v.as_i64(-999) == -999, "float > 2^53 must return def from as_i64");

    CHECK(parse_exact_heap("-9007199254740994.0", v), "float < -2^53 parses as double");
    CHECK(v.as_i64(-999) == -999, "float < -2^53 must return def from as_i64");

    CHECK(parse_exact_heap("9007199254740992.0", v), "exact 2^53 float parses");
    CHECK(v.as_i64(-999) == 9007199254740992LL, "exact 2^53 float converts via as_i64");

    CHECK(parse_exact_heap("-9007199254740992.0", v), "exact -2^53 float parses");
    CHECK(v.as_i64(-999) == -9007199254740992LL, "exact -2^53 float converts via as_i64");

    CHECK(parse_exact_heap("\"123\"", v) && v.as_i64(-777) == -777 && v.as_f64(-777.0) == -777.0,
          "non-number Value returns def from as_i64 and as_f64");
    {
        mini_json::Value nf;
        nf.type = mini_json::Value::J_NUM;
        nf.is_int = false;
        nf.num = NAN;
        CHECK(nf.as_i64(-55) == -55 && nf.as_f64(-55.0) == -55.0, "NaN Value returns def");
        nf.num = INFINITY;
        CHECK(nf.as_i64(-55) == -55 && nf.as_f64(-55.0) == -55.0, "+Inf Value returns def");
    }

    CHECK(!parse_exact_heap("1e400", v), "1e400 (+Inf overflow) must be rejected");
    CHECK(!parse_exact_heap("-1e400", v), "-1e400 (-Inf overflow) must be rejected");

    std::string d129(129, '['); d129.append(129, ']');
    std::string d130(130, '['); d130.append(130, ']');
    CHECK(parse_exact_heap(d129, v), "depth 129 nested arrays accepted");
    CHECK(!parse_exact_heap(d130, v), "depth 130 nested arrays rejected");
    auto make_nested_obj = [](int depth) {
        std::string s;
        for (int i = 0; i < depth; ++i) s += "{\"a\":";
        s += "0";
        for (int i = 0; i < depth; ++i) s += "}";
        return s;
    };
    CHECK(parse_exact_heap(make_nested_obj(128), v), "depth 128 nested objects accepted");
    CHECK(!parse_exact_heap(make_nested_obj(129), v), "depth 129 nested objects rejected");
    CHECK(!parse_exact_heap("123 trailing", v), "trailing garbage rejected");
    return 0;
}

static int run_safetensors_cap_tests(const std::string& base) {
    /* Zero-length header rejected */
    {
        std::string d = base + "/st_zero";
        mkdir(d.c_str(), 0755);
        std::ofstream sf(d + "/model.safetensors", std::ios::binary);
        uint64_t hlen = 0;
        sf.write((const char*)&hlen, 8);
        sf.close();
        SafetensorsRepo repo;
        CHECK(!repo.open_dir(d), "hlen==0 safetensors must fail");
    }
    /* Exact 256 MiB header cap accepted; 256 MiB + 16 rejected (space-padded "{}" so ONLY the cap rejects). */
    {
        std::string d = base + "/st_cap_256m";
        mkdir(d.c_str(), 0755);
        std::string path = d + "/model.safetensors";
        int fd = open(path.c_str(), O_RDWR | O_CREAT | O_TRUNC, 0644);
        CHECK(fd >= 0, "open 256 MiB safetensors");
        uint64_t hlen_exact = (256ULL << 20);
        CHECK(write(fd, &hlen_exact, 8) == 8, "write exact 256 MiB hlen");
        std::vector<char> chunk(1 << 20, ' ');
        chunk[0] = '{';
        chunk[1] = '}';
        CHECK(write(fd, chunk.data(), chunk.size()) == (ssize_t)chunk.size(), "write chunk 0");
        chunk[0] = ' ';
        chunk[1] = ' ';
        for (int mb = 1; mb < 256; ++mb) {
            CHECK(write(fd, chunk.data(), chunk.size()) == (ssize_t)chunk.size(), "write space chunk");
        }
        close(fd);
        {
            SafetensorsRepo repo_ok;
            CHECK(repo_ok.open_dir(d), "hlen == 256 MiB exact cap with space-padded {} must succeed");
        }
        fd = open(path.c_str(), O_RDWR);
        CHECK(fd >= 0, "reopen 256 MiB safetensors");
        uint64_t hlen_over = (256ULL << 20) + 16ULL;
        CHECK(pwrite(fd, &hlen_over, 8, 0) == 8, "rewrite hlen to 256 MiB + 16");
        const char tail[16] = {' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' '};
        CHECK(pwrite(fd, tail, 16, (off_t)(8ULL + hlen_exact)) == 16, "append 16 trailing spaces");
        close(fd);
        {
            SafetensorsRepo repo_bad;
            CHECK(!repo_bad.open_dir(d), "hlen > 256 MiB safetensors must fail cap check");
        }
        rm_rf(d);
    }
    /* Exact EOF boundary: hlen == st_size - 8 accepted; hlen == st_size - 7 rejected by the bounds check itself. */
    {
        std::string d = base + "/st_eof_ok";
        mkdir(d.c_str(), 0755);
        std::string hdr = "{\"__metadata__\":{}}   ";
        uint64_t hlen = hdr.size();
        {
            std::ofstream sf(d + "/model.safetensors", std::ios::binary);
            sf.write((const char*)&hlen, 8);
            sf.write(hdr.data(), hdr.size());
        }
        SafetensorsRepo repo;
        CHECK(repo.open_dir(d), "hlen == st_size - 8 with space-padded header must succeed");
        rm_rf(d);
    }
    {
        long pg = sysconf(_SC_PAGESIZE);
        CHECK(pg >= 4096, "valid page size");
        std::string d = base + "/st_eof_oob";
        mkdir(d.c_str(), 0755);
        std::string hdr((size_t)pg - 8, ' ');
        hdr[0] = '{';
        hdr[1] = '}';
        uint64_t hlen = (uint64_t)pg - 7ULL; /* 1 byte past EOF of page-aligned shard */
        {
            std::ofstream sf(d + "/model.safetensors", std::ios::binary);
            sf.write((const char*)&hlen, 8);
            sf.write(hdr.data(), hdr.size());
        }
        /* Reserve [p0, p1, p2], fill p2 with spaces ' ', and unmap p1 to leave an exact 1-page hole
         * directly below p2 so open_dir()'s 1-page mmap lands at p1. If hlen > st_size - 8 is relaxed
         * (e.g. st_size - 7 or st_size + 8), mini_json::parse reads ' ' past EOF from p2 and succeeds. */
        void* fence = mmap(nullptr, (size_t)pg * 3, PROT_READ | PROT_WRITE,
                           MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        CHECK(fence != MAP_FAILED, "mmap 3-page fence for st_eof_oob");
        std::memset((char*)fence + (size_t)pg * 2, ' ', (size_t)pg);
        CHECK(munmap((char*)fence + (size_t)pg, (size_t)pg) == 0, "unmap middle page hole");
        bool ok = false;
        void* mapped_base = nullptr;
        std::vector<void*> hole_plugs;
        for (int attempt = 0; attempt < 32; ++attempt) {
            mapped_base = nullptr;
            {
                SafetensorsRepo repo;
                ok = repo.open_dir(d);
                if (!repo.shards.empty()) mapped_base = repo.shards[0]->base;
            }
            if (mapped_base == (char*)fence + (size_t)pg || mapped_base == nullptr) break;
            /* Plug any pre-existing rival 1-page VA hole (e.g. under ASan/ASLR) so the next mmap lands at p1. */
            void* plug = mmap(mapped_base, (size_t)pg, PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
            if (plug == MAP_FAILED) break;
            hole_plugs.push_back(plug);
        }
        munmap(fence, (size_t)pg);
        munmap((char*)fence + (size_t)pg * 2, (size_t)pg);
        for (void* p : hole_plugs) munmap(p, (size_t)pg);
        CHECK(mapped_base == (char*)fence + (size_t)pg,
              "page-aligned safetensors shard must map directly before space-filled guard page");
        CHECK(!ok, "hlen == st_size - 7 (1 byte past EOF) must fail bounds check");
        rm_rf(d);
    }
    return 0;
}

static int run_real_model_and_kv_tests(const std::string& base) {
    /* Positive Llama-3.1-shaped config: trailing newline, space-padded safetensors header,
     * omitted head_dim, valid llama3 rope_scaling with integer orig_max_pos,
     * multi-layer & multi-KV geometry (L=3, Q=4, KV=2) to pin exact KV pool & weight buffer sizing. */
    {
        std::string d = base + "/m_llama31_pos";
        std::string cfg = R"({
            "model_type":"llama","hidden_size":512,"intermediate_size":512,
            "num_hidden_layers":3,"num_attention_heads":4,"num_key_value_heads":2,
            "vocab_size":16,"max_position_embeddings":4096,
            "rope_theta":500000,
            "rope_scaling":{
                "rope_type":"llama3","factor":8.0,"low_freq_factor":1.0,
                "high_freq_factor":4.0,"original_max_position_embeddings":8192
            },
            "eos_token_id":[2,5,2,9,12]
        })";
        cfg.push_back('\n');
        write_model_ex(d, cfg, 3, 4, 2, false, 16, nullptr, "    ");
        AsModelInfo info{};
        AsEngine* eng = as_engine_create(d.c_str(), 1.0f, 64, 1, &info);
        CHECK(eng != nullptr, "real Llama-3.1 shaped config with util=1.0, trailing \\n, omitted head_dim, valid rope_scaling must load");
        CHECK(info.head_dim == 128, "derived head_dim == 128");
        CHECK(info.num_kv_heads == 2 && info.num_hidden_layers == 3, "geometry matches");
        CHECK(info.rope_theta == 500000.0f, "integer rope_theta 500000 preserved");
        /* Multi-ID EOS + dedupe: [2, 5, 2, 9, 12] -> 4 unique IDs {2, 5, 9, 12} */
        CHECK(info.num_eos_ids == 4, "multi-ID EOS dedupe keeps 4 distinct IDs");
        CHECK(info.eos_ids[0] == 2 && info.eos_ids[1] == 5 && info.eos_ids[2] == 9 && info.eos_ids[3] == 12,
              "multi-ID EOS order and dedupe exact");
        /* Exact KV pool sizing: L=3, KV=2, AS_BLOCK_SIZE=16, AS_HEAD_DIM=128 => bpb = 3*2*2*16*128*2 = 49152 */
        const size_t expected_bpb = 3ULL * 2ULL * 2ULL * AS_BLOCK_SIZE * AS_HEAD_DIM * 2ULL;
        CHECK(info.num_kv_blocks == 64, "num_kv_blocks == 64");
        CHECK(info.kv_cache_bytes == (int64_t)(64ULL * expected_bpb), "kv_cache_bytes exact for L=3, KV=2");
        CHECK(mock_cuda_alloc_size(eng->d_kv_cache) == 64ULL * expected_bpb, "d_kv_cache cudaMalloc exact size");
        CHECK(mock_cuda_alloc_size(eng->d_embed) == 16ULL * 512ULL * 2ULL, "d_embed exact V*H*2 allocation");
        CHECK(mock_cuda_alloc_size(eng->d_norm) == 512ULL * 2ULL, "d_norm exact H*2 allocation");
        CHECK(mock_cuda_alloc_size(eng->d_lm_head) == 16ULL * 512ULL * 2ULL, "d_lm_head exact V*H*2 allocation");
        /* Exact weight_bytes: embed + norm + lm_head + 3 layers * (2*H + (Q+2*KV)*H + H*Q + 2*FFN*H + H*FFN) * 2 */
        const int64_t expected_wbytes =
            (16LL * 512LL * 2LL) + (512LL * 2LL) + (16LL * 512LL * 2LL) +
            3LL * ((2LL * 512LL + (512LL + 512LL) * 512LL + 512LL * 512LL + 2LL * 512LL * 512LL + 512LL * 512LL) * 2LL);
        CHECK(info.weight_bytes == expected_wbytes, "info.weight_bytes exact");
        CHECK(mock_cuda_alloc_size(eng->d_gate_up) == (size_t)AS_MAX_TOKENS * 2ULL * 512ULL * 2ULL, "d_gate_up exact 2*FFN allocation");
        CHECK(mock_cuda_alloc_size(eng->d_logits_hidden) == (size_t)AS_MAX_BATCH * 512ULL * 2ULL, "d_logits_hidden exact H*2 allocation");
        CHECK(eng->graphs_enabled, "enable_graphs=1 enables graphs");
        /* Exact slot=2 OOB guard on reset_step & set_pure_decode (slot_bad[2] aliases graphs_enabled; h_desc[2] aliases d_desc[0]) */
        eng->d_desc[0]->slot = 0;
        eng->d_desc[0]->is_pure_decode = 0;
        as_ffi_reset_step((int64_t)(uintptr_t)eng, 2, 1);
        CHECK(eng->graphs_enabled, "reset_step(slot=2) must NOT clobber graphs_enabled");
        CHECK(eng->d_desc[0]->slot == 0 && eng->d_desc[0]->is_pure_decode == 0,
              "reset_step(slot=2) must NOT write through d_desc[0]");
        as_ffi_set_pure_decode((int64_t)(uintptr_t)eng, 2, 1);
        CHECK(eng->d_desc[0]->is_pure_decode == 0, "set_pure_decode(slot=2) must NOT write through d_desc[0]");
        as_engine_destroy(eng);
    }

    /* Positive Qwen3-shaped config: integer rope_theta=1000000, omitted num_key_value_heads, 5-ID EOS cap */
    {
        std::string d = base + "/m_qwen3_pos";
        std::string cfg = R"({
            "model_type":"qwen3","hidden_size":128,"intermediate_size":128,
            "num_hidden_layers":1,"num_attention_heads":1,
            "vocab_size":16,"max_position_embeddings":2048,
            "rope_theta":1000000,
            "eos_token_id":[0,1,2,3,15]
        })";
        cfg.push_back('\n');
        write_model_ex(d, cfg, 1, 1, 1, true, 16, nullptr, "  ");
        AsModelInfo info{};
        AsEngine* eng = as_engine_create(d.c_str(), 0.8f, 64, 0, &info);
        CHECK(eng != nullptr, "Qwen3 config with integer rope_theta=1000000 and 5-ID eos list must load");
        CHECK(info.arch == AS_ARCH_QWEN3 && info.has_qk_norm == 1, "Qwen3 arch and qk_norm set");
        CHECK(info.rope_theta == 1000000.0f, "Qwen3 integer rope_theta == 1000000.0f");
        CHECK(info.num_eos_ids == 4, "5-ID EOS list capped strictly at 4 (no eos_ids[4] overwrite of num_eos_ids)");
        CHECK(info.eos_ids[0] == 0 && info.eos_ids[1] == 1 && info.eos_ids[2] == 2 && info.eos_ids[3] == 3,
              "5-ID EOS keeps first 4 including boundary id 0");
        as_engine_destroy(eng);
    }

    /* CLI default --max-kv-blocks 0 auto-size + exact util_milli=1 & 1000 + INT32_MAX max_kv_blocks + enable_graphs normalization */
    {
        std::string d = base + "/m_auto_kv";
        std::string cfg = R"({
            "model_type":"llama","hidden_size":128,"intermediate_size":128,
            "num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,
            "head_dim":128,"vocab_size":16,"max_position_embeddings":2048
        })";
        write_model_ex(d, cfg, 1, 1, 1, false, 16, nullptr, "");

        /* 1 GiB mock GPU with max_kv_blocks=0 (CLI auto-size default) */
        mock_cuda_set_total_bytes(1ULL << 30);
        int64_t h0 = as_ffi_create(d.c_str(), 800, 0, 3);
        CHECK(h0 != 0, "as_ffi_create with max_kv_blocks=0 (auto-size) must succeed");
        AsEngine* e0 = (AsEngine*)(uintptr_t)h0;
        CHECK(e0->graphs_enabled, "enable_graphs=3 normalizes to true");
        CHECK(e0->info.num_kv_blocks > 64 && e0->info.num_kv_blocks < 60000, "auto-sized KV blocks reasonable for 1 GiB");
        CHECK(e0->info.kv_cache_bytes == (int64_t)e0->info.num_kv_blocks * 8192LL, "auto-sized kv_cache_bytes exact");
        CHECK(mock_cuda_alloc_size(e0->d_kv_cache) == (size_t)e0->info.num_kv_blocks * 8192ULL, "auto-sized d_kv_cache alloc exact");
        as_ffi_destroy(h0);

        /* Exact upper max_kv_blocks=INT32_MAX and enable_graphs=(1LL<<32)+2 / -1 / 0 */
        int64_t hmax = as_ffi_create(d.c_str(), 1000, INT32_MAX, (1LL << 32) + 2);
        CHECK(hmax != 0, "util_milli=1000 and max_kv_blocks=INT32_MAX must succeed");
        CHECK(((AsEngine*)(uintptr_t)hmax)->graphs_enabled, "enable_graphs=(1<<32)+2 normalizes to true");
        as_ffi_destroy(hmax);

        int64_t hneg = as_ffi_create(d.c_str(), 800, 64, -1);
        CHECK(hneg != 0 && ((AsEngine*)(uintptr_t)hneg)->graphs_enabled, "enable_graphs=-1 normalizes to true");
        as_ffi_destroy(hneg);

        CHECK(as_ffi_create(d.c_str(), 800, (int64_t)INT32_MAX + 1LL, 0) == 0, "max_kv_blocks=INT32_MAX+1 must fail");

        /* Exact lower util_milli=1 with 1 TiB mock GPU so 0.1% > 512 MiB reserve succeeds */
        mock_cuda_set_total_bytes(1024ULL << 30);
        int64_t h1 = as_ffi_create(d.c_str(), 1, 64, 0);
        CHECK(h1 != 0 && !((AsEngine*)(uintptr_t)h1)->graphs_enabled, "util_milli=1 with enable_graphs=0 must succeed");
        as_ffi_destroy(h1);

        /* Exact max_position_embeddings boundaries: 1 (min valid), INT32_MAX (max valid), and scalar non-int eos 3.5 */
        std::string d_mp1 = base + "/m_mp_min1";
        write_model_ex(d_mp1, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":1,"eos_token_id":3.5})");
        AsModelInfo imp1{};
        AsEngine* emp1 = as_engine_create(d_mp1.c_str(), 0.8f, 64, 0, &imp1);
        CHECK(emp1 != nullptr && imp1.max_position_emb == 1, "max_position_embeddings=1 must load");
        CHECK(imp1.num_eos_ids == 0, "scalar non-integer eos_token_id=3.5 must be dropped (not converted to 0)");
        as_engine_destroy(emp1);

        std::string d_mpmax = base + "/m_mp_max32";
        write_model_ex(d_mpmax, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2147483647})");
        AsModelInfo impmax{};
        AsEngine* empmax = as_engine_create(d_mpmax.c_str(), 0.8f, 64, 0, &impmax);
        CHECK(empmax != nullptr && impmax.max_position_emb == INT32_MAX, "max_position_embeddings=INT32_MAX must load");
        as_engine_destroy(empmax);

        /* Restore default 16 GiB */
        mock_cuda_set_total_bytes(0);
    }

    return 0;
}

static int run_exact_ffi_boundary_tests(int64_t h) {
    AsEngine* eng = (AsEngine*)(uintptr_t)h;

    /* Normalization of is_pure_decode on BOTH reset_step and set_pure_decode */
    const struct { int64_t in; int32_t want; } pd_cases[] = {
        {0, 0}, {1, 1}, {2, 2}, {3, 1}, {-1, 1}, {(1LL << 32), 1}, {(1LL << 32) + 2, 1}
    };
    for (const auto& pc : pd_cases) {
        as_ffi_reset_step(h, 1, pc.in);
        CHECK(as_engine_get_desc_buf(eng, 1)->is_pure_decode == pc.want, "reset_step is_pure_decode normalization");
        as_ffi_reset_step(h, 1, 0);
        as_ffi_set_pure_decode(h, 1, pc.in);
        CHECK(as_engine_get_desc_buf(eng, 1)->is_pure_decode == pc.want, "set_pure_decode normalization");
    }
    as_ffi_reset_step(0, 0, 1);
    as_ffi_set_pure_decode(0, 0, 1);

    /* Exact get_sampled boundaries: valid slot 0/1 & out_idx 0/255; OOB slot 2/-1 & out_idx 256/-1 & handle 0 */
    eng->h_res[0]->sampled_tokens[0] = 42;
    eng->h_res[1]->sampled_tokens[AS_MAX_BATCH - 1] = 77;
    CHECK(as_ffi_get_sampled(h, 0, 0) == 42, "get_sampled(slot=0, out=0) valid");
    CHECK(as_ffi_get_sampled(h, 1, AS_MAX_BATCH - 1) == 77, "get_sampled(slot=1, out=255) valid");
    CHECK(as_ffi_get_sampled(h, 2, 0) == -1, "get_sampled(slot=2) OOB");
    CHECK(as_ffi_get_sampled(h, -1, 0) == -1, "get_sampled(slot=-1) OOB");
    CHECK(as_ffi_get_sampled(h, 0, AS_MAX_BATCH) == -1, "get_sampled(out=256) OOB");
    CHECK(as_ffi_get_sampled(h, 0, -1) == -1, "get_sampled(out=-1) OOB");
    CHECK(as_ffi_get_sampled(0, 0, 0) == -1, "get_sampled(handle=0) OOB");

    /* Exact add_block_delta boundaries (valid max & exact +-1 OOB) */
    as_ffi_reset_step(h, 1, 0);
    CHECK(as_ffi_add_block_delta(h, 1, 0, 0, 0) == 0, "bdelta exact lower valid");
    CHECK(as_ffi_add_block_delta(h, 1, AS_MAX_BATCH - 1, AS_MAX_BLOCKS_PER_SEQ - 1, eng->info.num_kv_blocks - 1) == 0,
          "bdelta exact upper valid");
    CHECK(as_ffi_add_block_delta(0, 1, 0, 0, 0) == -1, "bdelta null handle");
    CHECK(as_ffi_add_block_delta(h, 2, 0, 0, 0) == -1, "bdelta slot=2");
    CHECK(as_ffi_add_block_delta(h, -1, 0, 0, 0) == -1, "bdelta slot=-1");
    CHECK(as_ffi_add_block_delta(h, 1, AS_MAX_BATCH, 0, 0) == -2, "bdelta seq=256");
    CHECK(as_ffi_add_block_delta(h, 1, -1, 0, 0) == -2, "bdelta seq=-1");
    CHECK(as_ffi_add_block_delta(h, 1, 0, AS_MAX_BLOCKS_PER_SEQ, 0) == -2, "bdelta lblk=MAX");
    CHECK(as_ffi_add_block_delta(h, 1, 0, -1, 0) == -2, "bdelta lblk=-1");
    CHECK(as_ffi_add_block_delta(h, 1, 0, 0, eng->info.num_kv_blocks) == -2, "bdelta pblk=num_kv_blocks");
    CHECK(as_ffi_add_block_delta(h, 1, 0, 0, -1) == -2, "bdelta pblk=-1");

    /* Exact add_token boundaries including prev_out_idx=0 with tok_id>=vocab_size (must accept and zero token_ids) */
    as_ffi_reset_step(h, 1, 0);
    CHECK(as_ffi_add_token(h, 1, 0, 0, 0, -1) == 0, "tok exact lower valid");
    CHECK(as_ffi_add_token(h, 1, eng->info.vocab_size - 1, INT32_MAX, AS_MAX_BATCH - 1, -1) == 1, "tok exact upper valid");
    CHECK(as_engine_get_desc_buf(eng, 1)->token_ids[1] == eng->info.vocab_size - 1,
          "tok with prev_out_idx==-1 stores exact tok_id");
    CHECK(as_ffi_add_token(h, 1, eng->info.vocab_size + 5, 1, 0, 0) == 2,
          "tok with prev_out_idx=0 and tok_id>=vocab must succeed");
    CHECK(as_engine_get_desc_buf(eng, 1)->token_ids[2] == 0, "tok with prev_out_idx==0 stores token_id 0");
    CHECK(as_ffi_add_token(h, 1, 999, 2, 0, AS_MAX_BATCH - 1) == 3, "tok with prev_out_idx=255 must succeed");
    CHECK(as_engine_get_desc_buf(eng, 1)->token_ids[3] == 0, "tok with prev_out_idx>0 stores token_id 0");
    CHECK(as_ffi_add_token(0, 1, 0, 0, 0, -1) == -1, "tok null handle");
    CHECK(as_ffi_add_token(h, 2, 0, 0, 0, -1) == -1, "tok slot=2");
    CHECK(as_ffi_add_token(h, 1, -1, 0, 0, -1) == -2, "tok id=-1");
    CHECK(as_ffi_add_token(h, 1, eng->info.vocab_size, 0, 0, -1) == -2, "tok id=vocab_size");
    CHECK(as_ffi_add_token(h, 1, 0, -1, 0, -1) == -2, "tok pos=-1");
    CHECK(as_ffi_add_token(h, 1, 0, (int64_t)INT32_MAX + 1LL, 0, -1) == -2, "tok pos=INT32_MAX+1");
    CHECK(as_ffi_add_token(h, 1, 0, 0, AS_MAX_BATCH, -1) == -2, "tok seq=256");
    CHECK(as_ffi_add_token(h, 1, 0, 0, -1, -1) == -2, "tok seq=-1");
    CHECK(as_ffi_add_token(h, 1, 0, 0, 0, -2) == -2, "tok prev_out=-2");
    CHECK(as_ffi_add_token(h, 1, 0, 0, 0, AS_MAX_BATCH) == -2, "tok prev_out=256");

    /* Exact add_decode_row boundaries */
    as_ffi_reset_step(h, 1, 1);
    CHECK(as_ffi_add_decode_row(h, 1, 0, 1) == 0, "dec exact lower valid");
    CHECK(as_ffi_add_decode_row(h, 1, AS_MAX_BATCH - 1, INT32_MAX) == 0, "dec exact upper valid");
    CHECK(as_ffi_add_decode_row(0, 1, 0, 1) == -1, "dec null handle");
    CHECK(as_ffi_add_decode_row(h, 2, 0, 1) == -1, "dec slot=2");
    CHECK(as_ffi_add_decode_row(h, 1, AS_MAX_BATCH, 1) == -2, "dec seq=256");
    CHECK(as_ffi_add_decode_row(h, 1, -1, 1) == -2, "dec seq=-1");
    CHECK(as_ffi_add_decode_row(h, 1, 0, 0) == -2, "dec kv_len=0");
    CHECK(as_ffi_add_decode_row(h, 1, 0, (int64_t)INT32_MAX + 1LL) == -2, "dec kv_len=INT32_MAX+1");

    /* Exact add_prefill_seq boundaries */
    as_ffi_reset_step(h, 1, 0);
    CHECK(as_ffi_add_prefill_seq(h, 1, 0, 0, 1, 1) == 0, "pref exact lower valid");
    CHECK(as_ffi_add_prefill_seq(h, 1, AS_MAX_BATCH - 1, AS_MAX_TOKENS, AS_MAX_TOKENS, INT32_MAX) == 0,
          "pref exact upper valid");
    CHECK(as_ffi_add_prefill_seq(0, 1, 0, 0, 1, 1) == -1, "pref null handle");
    CHECK(as_ffi_add_prefill_seq(h, 2, 0, 0, 1, 1) == -1, "pref slot=2");
    CHECK(as_ffi_add_prefill_seq(h, 1, AS_MAX_BATCH, 0, 1, 1) == -2, "pref seq=256");
    CHECK(as_ffi_add_prefill_seq(h, 1, -1, 0, 1, 1) == -2, "pref seq=-1");
    CHECK(as_ffi_add_prefill_seq(h, 1, 0, -1, 1, 1) == -2, "pref tok_off=-1");
    CHECK(as_ffi_add_prefill_seq(h, 1, 0, AS_MAX_TOKENS + 1, 1, 1) == -2, "pref tok_off=MAX+1");
    CHECK(as_ffi_add_prefill_seq(h, 1, 0, 0, 0, 1) == -2, "pref tok_len=0");
    CHECK(as_ffi_add_prefill_seq(h, 1, 0, 0, AS_MAX_TOKENS + 1, 1) == -2, "pref tok_len=MAX+1");
    CHECK(as_ffi_add_prefill_seq(h, 1, 0, 0, 1, 0) == -2, "pref kv_len=0");
    CHECK(as_ffi_add_prefill_seq(h, 1, 0, 0, 1, (int64_t)INT32_MAX + 1LL) == -2, "pref kv_len=INT32_MAX+1");

    /* Exact add_logits_row boundaries */
    as_ffi_reset_step(h, 1, 0);
    CHECK(as_ffi_add_logits_row(h, 1, 0, 0, 1, 0, 0, 0) == 0, "logits exact lower valid");
    CHECK(as_ffi_add_logits_row(h, 1, AS_MAX_TOKENS - 1, 1000000, 1000, INT32_MAX, 99, INT32_MAX) == 0,
          "logits exact upper valid");
    CHECK(as_ffi_add_logits_row(0, 1, 0, 0, 1000, 0, 1, 0) == -1, "logits null handle");
    CHECK(as_ffi_add_logits_row(h, 2, 0, 0, 1000, 0, 1, 0) == -1, "logits slot=2");
    CHECK(as_ffi_add_logits_row(h, 1, -1, 0, 1000, 0, 1, 0) == -2, "logits tok_idx=-1");
    CHECK(as_ffi_add_logits_row(h, 1, AS_MAX_TOKENS, 0, 1000, 0, 1, 0) == -2, "logits tok_idx=MAX");
    CHECK(as_ffi_add_logits_row(h, 1, 0, -1, 1000, 0, 1, 0) == -2, "logits temp=-1");
    CHECK(as_ffi_add_logits_row(h, 1, 0, 1000001, 1000, 0, 1, 0) == -2, "logits temp=1000001");
    CHECK(as_ffi_add_logits_row(h, 1, 0, 0, 0, 0, 1, 0) == -2, "logits top_p=0");
    CHECK(as_ffi_add_logits_row(h, 1, 0, 0, 1001, 0, 1, 0) == -2, "logits top_p=1001");
    CHECK(as_ffi_add_logits_row(h, 1, 0, 0, 1000, -1, 1, 0) == -2, "logits top_k=-1");
    CHECK(as_ffi_add_logits_row(h, 1, 0, 0, 1000, (int64_t)INT32_MAX + 1LL, 1, 0) == -2, "logits top_k=INT32_MAX+1");
    CHECK(as_ffi_add_logits_row(h, 1, 0, 0, 1000, 0, 1, -1) == -2, "logits abs_pos=-1");
    CHECK(as_ffi_add_logits_row(h, 1, 0, 0, 1000, 0, 1, (int64_t)INT32_MAX + 1LL) == -2, "logits abs_pos=INT32_MAX+1");

    /* Exact launch/wait slot=1 valid & slot=2/-1/handle=0 OOB */
    as_ffi_reset_step(h, 1, 1);
    CHECK(as_ffi_add_token(h, 1, 1, 0, 0, -1) == 0, "slot 1 valid tok");
    CHECK(as_ffi_add_decode_row(h, 1, 0, 1) == 0, "slot 1 valid dec");
    CHECK(as_ffi_launch(h, 1) == 0 && as_ffi_wait(h, 1) == 0, "slot 1 valid launch+wait");
    CHECK(as_ffi_launch(h, 2) == -1 && as_ffi_launch(h, -1) == -1 && as_ffi_launch(0, 0) == -1, "launch OOB");
    CHECK(as_ffi_wait(h, 2) == -1 && as_ffi_wait(h, -1) == -1 && as_ffi_wait(0, 0) == -1, "wait OOB");

    return 0;
}

static int run_awq_grid_and_ltcache_tests(const std::string& base) {
    /* 1. CUDA hardware maxGridSize enforcement in mock_cuda: x <= 2^31-1, y <= 65535, z <= 65535 */
    {
        auto dummy_fn = (const void*)&k_awq_repack;
        CHECK(cudaLaunchKernel(dummy_fn, dim3(2147483647u, 65535u, 65535u), dim3(256, 1, 1), nullptr, 0, nullptr) == cudaSuccess,
              "exact CUDA maxGridSize (2^31-1, 65535, 65535) must succeed");
        CHECK(cudaLaunchKernel(dummy_fn, dim3(2147483648u, 1u, 1u), dim3(256, 1, 1), nullptr, 0, nullptr) != cudaSuccess,
              "gridDim.x == 2^31 must fail");
        (void)cudaGetLastError();
        CHECK(cudaLaunchKernel(dummy_fn, dim3(1u, 65536u, 1u), dim3(256, 1, 1), nullptr, 0, nullptr) != cudaSuccess,
              "gridDim.y == 65536 must fail");
        (void)cudaGetLastError();
        CHECK(cudaLaunchKernel(dummy_fn, dim3(1u, 1u, 65536u), dim3(256, 1, 1), nullptr, 0, nullptr) != cudaSuccess,
              "gridDim.z == 65536 must fail");
        (void)cudaGetLastError();
    }

    /* 2. Exact LtPlanKey non-collision in run_cublaslt_bf16 for N >= 2^21 and K >= 2^21 */
    {
        AsEngine eng{};
        CHECK(cublasLtCreate(&eng.lt_handle) == CUBLAS_STATUS_SUCCESS, "lt_handle create");
        CHECK(cudaStreamCreateWithFlags(&eng.stream, cudaStreamNonBlocking) == cudaSuccess, "stream create");
        eng.lt_workspace_bytes = 64 * 1024 * 1024;
        CHECK(cudaMalloc(&eng.lt_workspace, eng.lt_workspace_bytes) == cudaSuccess, "lt_workspace alloc");
        __nv_bfloat16 dummy[4]{};
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 2, 2097152, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 1, "first N=2^21 shape cached");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 3, 2097152, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 2,
              "M=3 N=2^21 must NOT collide with M=2 N=2^21 in lt_cache");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1, 128, 2097280);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 3, "K>=2^21 shape cached");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1, 129, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 4,
              "(1,129,128) must NOT collide with (1,128,2097280) in lt_cache");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 2, 2097152, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 4, "exact repeat shape must hit lt_cache");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 2, 2097152, 256);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 5, "distinct K must insert distinct lt_cache entry");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 2, 2097280, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 6, "distinct N must insert distinct lt_cache entry");
        /* High-bit truncation non-collision pins (K/N 21-bit truncation and M 22-bit truncation) */
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1, 128, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 7, "(1,128,128) base shape cached");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1, 128, 128 + (1 << 21));
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 7, "(1,128,128+2^21) hits existing (1,128,2097280) without colliding with (1,128,128)");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1, 128, 256);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 8, "(1,128,256) cached");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1, 128, 256 + (1 << 21));
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 9,
              "(1,128,256+2^21) must NOT collide with (1,128,256) (kills 21-bit K truncation)");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1, 128 + (1 << 21), 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 10,
              "(1,128+2^21,128) must NOT collide with (1,128,128) (kills 21-bit N truncation)");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 1 + (1 << 22), 128, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 11,
              "(1+2^22,128,128) must NOT collide with (1,128,128) (kills 22-bit M truncation)");
        /* Bucketed M_eff keying vs raw M keying: M=33 must hit the M_eff=36 plan without growing lt_cache */
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 36, 128, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 12, "(36,128,128) bucket plan cached");
        run_cublaslt_bf16(&eng, dummy, dummy, dummy, 33, 128, 128);
        CHECK(eng.last_err == 0 && eng.lt_cache.size() == 12 &&
              eng.lt_cache.find(LtPlanKey{36, 128, 128}) != eng.lt_cache.end() &&
              eng.lt_cache.find(LtPlanKey{33, 128, 128}) == eng.lt_cache.end(),
              "M=33 must hit M_eff=36 plan without inserting raw M=33 entry");
        /* Pin LtPlanKey::operator== on every field independently */
        CHECK((LtPlanKey{2, 3, 4} == LtPlanKey{2, 3, 4}), "LtPlanKey equality reflexive");
        CHECK(!(LtPlanKey{2, 3, 4} == LtPlanKey{1, 3, 4}), "LtPlanKey distinguishes M");
        CHECK(!(LtPlanKey{2, 3, 4} == LtPlanKey{2, 1, 4}), "LtPlanKey distinguishes N");
        CHECK(!(LtPlanKey{2, 3, 4} == LtPlanKey{2, 3, 1}), "LtPlanKey distinguishes K");
        for (auto& kv : eng.lt_cache) {
            cublasLtMatmulDescDestroy(kv.second.op_desc);
            cublasLtMatrixLayoutDestroy(kv.second.a_desc);
            cublasLtMatrixLayoutDestroy(kv.second.b_desc);
            cublasLtMatrixLayoutDestroy(kv.second.c_desc);
        }
        cudaFree(eng.lt_workspace);
        cublasLtDestroy(eng.lt_handle);
        cudaStreamDestroy(eng.stream);
    }

    /* 3. FFN=65536 (gate_proj N=65536, gate_up N=131072) & Q=512 KV=64 (q_proj N=65536, QKV N=81920):
     * verifies launch geometry, col-view launch log, and stale CUDA error entry baseline at N > 65535. */
    {
        std::string d = base + "/m_awq_n65536";
        mkdir(d.c_str(), 0755);
        {
            std::ofstream f(d + "/config.json");
            f << R"({"model_type":"llama","hidden_size":128,"intermediate_size":65536,
                "num_hidden_layers":1,"num_attention_heads":512,"num_key_value_heads":64,
                "head_dim":128,"vocab_size":16,"max_position_embeddings":2048,
                "quantization_config":{"quant_method":"awq","bits":4,"group_size":128,"version":"gemm","zero_point":true}})";
        }
        struct T { std::string name; const char* dtype; size_t d0, d1, eb; };
        std::vector<T> ts = {
            {"model.embed_tokens.weight", "BF16", 16, 128, 2},
            {"model.norm.weight", "BF16", 128, 0, 2},
            {"lm_head.weight", "BF16", 16, 128, 2},
            {"model.layers.0.input_layernorm.weight", "BF16", 128, 0, 2},
            {"model.layers.0.post_attention_layernorm.weight", "BF16", 128, 0, 2},
        };
        auto add_awq = [&](const std::string& name, size_t N, size_t K) {
            ts.push_back({name + ".qweight", "I32", K, N / 8, 4});
            ts.push_back({name + ".qzeros", "I32", K / 128, N / 8, 4});
            ts.push_back({name + ".scales", "F16", K / 128, N, 2});
        };
        add_awq("model.layers.0.self_attn.q_proj", 65536, 128);
        add_awq("model.layers.0.self_attn.k_proj", 8192, 128);
        add_awq("model.layers.0.self_attn.v_proj", 8192, 128);
        add_awq("model.layers.0.self_attn.o_proj", 128, 65536);
        add_awq("model.layers.0.mlp.gate_proj", 65536, 128);
        add_awq("model.layers.0.mlp.up_proj", 65536, 128);
        add_awq("model.layers.0.mlp.down_proj", 128, 65536);
        std::string hdr = "{";
        size_t off = 0;
        for (size_t i = 0; i < ts.size(); ++i) {
            size_t nb = (ts[i].d1 ? ts[i].d0 * ts[i].d1 : ts[i].d0) * ts[i].eb;
            if (i) hdr += ",";
            hdr += "\"" + ts[i].name + "\":{\"dtype\":\"" + ts[i].dtype + "\",\"shape\":[" + std::to_string(ts[i].d0);
            if (ts[i].d1) hdr += "," + std::to_string(ts[i].d1);
            hdr += "],\"data_offsets\":[" + std::to_string(off) + "," + std::to_string(off + nb) + "]}";
            off += nb;
        }
        hdr += "}";
        uint64_t hlen = hdr.size();
        {
            std::ofstream sf(d + "/model.safetensors", std::ios::binary);
            sf.write((const char*)&hlen, 8);
            sf.write(hdr.data(), hdr.size());
            std::vector<char> zeros(off, 0);
            sf.write(zeros.data(), zeros.size());
        }
        mock_cuda_launch_log_reset();
        mock_cuda_launch_log_enable(1);
        AsModelInfo inf{};
        AsEngine* eng = as_engine_create(d.c_str(), 0.9f, 64, 0, &inf);
        mock_cuda_launch_log_enable(0);
        CHECK(eng != nullptr, "AWQ FFN=65536 Q=512 (N up to 131072) must create without exceeding CUDA gridDim.y");
        /* Verify exact 4 k_awq_build_marlin launches per layer with expected grid.x = {QKV_N, H, 2*FFN, H} */
        {
            std::vector<uint32_t> marlin_gx;
            std::vector<uint32_t> repack_gx;
            size_t nlog = mock_cuda_launch_log_count();
            for (size_t i = 0; i < nlog; ++i) {
                MockCudaLaunchRec rec{};
                if (!mock_cuda_launch_log_get(i, &rec)) continue;
                if (rec.func == (const void*)&k_awq_build_marlin) {
                    CHECK(rec.block.x == 256u, "k_awq_build_marlin must launch with 256 threads");
                    marlin_gx.push_back(rec.grid.x);
                } else if (rec.func == (const void*)&k_awq_repack) {
                    CHECK(rec.block.x == 256u, "k_awq_repack must launch with 256 threads");
                    repack_gx.push_back(rec.grid.x);
                }
            }
            const std::vector<uint32_t> exp_marlin = {81920u, 128u, 131072u, 128u};
            const std::vector<uint32_t> exp_repack = {65536u, 8192u, 8192u, 128u, 65536u, 65536u, 128u};
            CHECK(marlin_gx == exp_marlin,
                  "as_engine_create must launch k_awq_build_marlin 4 times per layer with grid.x={QKV_N,H,2*FFN,H}");
            CHECK(repack_gx == exp_repack,
                  "as_engine_create must launch k_awq_repack 7 times per layer with exact grid.x=N");
        }
        /* Exercises as_engine_verify_awq_dequant with m.N = QKV_N = 81920 > 65535 (k_awq_dequant_to_fp32 + bf16)! */
        std::vector<float> ref_row(128, 0.0f);
        CHECK(as_engine_verify_awq_dequant(eng, 0, ref_row.data(), 1, 128) >= 0.0f,
              "as_engine_verify_awq_dequant with QKV N=81920 > 65535 must succeed");
        /* build_awq_col_view fail-closed check on invalid N==0 */
        {
            AwqMatrix bad{};
            bad.N = 0; bad.K = 128;
            CHECK(!build_awq_col_view(bad, eng->stream), "build_awq_col_view must return false on invalid launch dims");
            CHECK(cudaGetLastError() == cudaSuccess, "build_awq_col_view must consume its launch error");
        }
        /* Launch prefill M=513 (Ampere) and M=257 (Hopper) hitting k_awq_dequant_to_bf16 with N=131072! */
        for (int arch : {800, 900}) {
            eng->cuda_arch = arch;
            int T = (arch >= 900) ? 257 : 513;
            as_ffi_reset_step((int64_t)(uintptr_t)eng, 0, 0);
            for (int t = 0; t < T; ++t) {
                CHECK(as_ffi_add_token((int64_t)(uintptr_t)eng, 0, 1, t, 0, -1) == t, "add tok n65536");
            }
            CHECK(as_ffi_add_prefill_seq((int64_t)(uintptr_t)eng, 0, 0, 0, T, T) == 0, "add prefill n65536");
            CHECK(as_ffi_add_logits_row((int64_t)(uintptr_t)eng, 0, T - 1, 0, 1000, 0, 1, T - 1) == 0, "add logits n65536");
            CHECK(as_engine_launch_step(eng, 0) == 0 && as_engine_wait_step(eng, 0) == 0,
                  "AWQ FFN=65536 dequant+cuBLASLt prefill must succeed with valid CUDA grid dims");
        }
        /* Pending CUDA error from failed as_engine_verify_awq_dequant (-3.0f) must NOT poison next AWQ create */
        {
            mock_cuda_set_total_bytes(1);
            CHECK(as_engine_verify_awq_dequant(eng, 0, ref_row.data(), 1, 128) == -3.0f,
                  "OOM as_engine_verify_awq_dequant must return -3.0f leaving pending CUDA error");
            mock_cuda_set_total_bytes(0);
            as_engine_destroy(eng);
            eng = nullptr;
            AsEngine* eng_clean = as_engine_create(d.c_str(), 0.9f, 64, 0, &inf);
            CHECK(eng_clean != nullptr,
                  "as_engine_create must establish a clean CUDA error baseline at entry after failed verify");
            CHECK(cudaGetLastError() == cudaSuccess, "post-create CUDA error state must be clean");
            as_engine_destroy(eng_clean);
        }
        rm_rf(d);
    }

    /* 3b. Col-view 4-way launch-failure injection + full non-zero view population pin */
    {
        std::string d = base + "/m_awq_colview_pin";
        mkdir(d.c_str(), 0755);
        {
            std::ofstream f(d + "/config.json");
            f << R"({"model_type":"llama","hidden_size":128,"intermediate_size":384,
                "num_hidden_layers":1,"num_attention_heads":2,"num_key_value_heads":1,
                "head_dim":128,"vocab_size":16,"max_position_embeddings":2048,
                "quantization_config":{"quant_method":"awq","bits":4,"group_size":128,"version":"gemm","zero_point":true}})";
        }
        struct T { std::string name; const char* dtype; size_t d0, d1, eb; std::vector<uint8_t> data; };
        std::vector<T> ts;
        auto add_bf16 = [&](const std::string& name, size_t d0, size_t d1) {
            size_t nb = (d1 ? d0 * d1 : d0) * 2;
            ts.push_back({name, "BF16", d0, d1, 2, std::vector<uint8_t>(nb, 0)});
        };
        add_bf16("model.embed_tokens.weight", 16, 128);
        add_bf16("model.norm.weight", 128, 0);
        add_bf16("lm_head.weight", 16, 128);
        add_bf16("model.layers.0.input_layernorm.weight", 128, 0);
        add_bf16("model.layers.0.post_attention_layernorm.weight", 128, 0);
        auto add_awq_nz = [&](const std::string& name, size_t N, size_t K, uint32_t seed) {
            std::vector<uint8_t> qw_b(K * (N / 8) * 4);
            std::vector<uint8_t> qz_b((K / 128) * (N / 8) * 4);
            std::vector<uint8_t> sc_b((K / 128) * N * 2);
            int32_t* qw = reinterpret_cast<int32_t*>(qw_b.data());
            int32_t* qz = reinterpret_cast<int32_t*>(qz_b.data());
            __half*  sc = reinterpret_cast<__half*>(sc_b.data());
            for (size_t i = 0; i < K * (N / 8); ++i) qw[i] = (int32_t)(0x12345678u ^ (seed * 2654435761u + (uint32_t)i * 747796405u));
            for (size_t i = 0; i < (K / 128) * (N / 8); ++i) qz[i] = (int32_t)(0x01020304u ^ (seed + (uint32_t)i));
            for (size_t i = 0; i < (K / 128) * N; ++i) sc[i] = __float2half(0.25f);
            ts.push_back({name + ".qweight", "I32", K, N / 8, 4, std::move(qw_b)});
            ts.push_back({name + ".qzeros", "I32", K / 128, N / 8, 4, std::move(qz_b)});
            ts.push_back({name + ".scales", "F16", K / 128, N, 2, std::move(sc_b)});
        };
        add_awq_nz("model.layers.0.self_attn.q_proj", 256, 128, 1);
        add_awq_nz("model.layers.0.self_attn.k_proj", 128, 128, 2);
        add_awq_nz("model.layers.0.self_attn.v_proj", 128, 128, 3);
        add_awq_nz("model.layers.0.self_attn.o_proj", 128, 256, 4);
        add_awq_nz("model.layers.0.mlp.gate_proj", 384, 128, 5);
        add_awq_nz("model.layers.0.mlp.up_proj", 384, 128, 6);
        add_awq_nz("model.layers.0.mlp.down_proj", 128, 384, 7);
        std::string hdr = "{";
        size_t off = 0;
        for (size_t i = 0; i < ts.size(); ++i) {
            if (i) hdr += ",";
            hdr += "\"" + ts[i].name + "\":{\"dtype\":\"" + ts[i].dtype + "\",\"shape\":[" + std::to_string(ts[i].d0);
            if (ts[i].d1) hdr += "," + std::to_string(ts[i].d1);
            hdr += "],\"data_offsets\":[" + std::to_string(off) + "," + std::to_string(off + ts[i].data.size()) + "]}";
            off += ts[i].data.size();
        }
        hdr += "}";
        uint64_t hlen = hdr.size();
        {
            std::ofstream sf(d + "/model.safetensors", std::ios::binary);
            sf.write((const char*)&hlen, 8);
            sf.write(hdr.data(), hdr.size());
            for (const auto& t : ts) sf.write(reinterpret_cast<const char*>(t.data.data()), (std::streamsize)t.data.size());
        }
        /* Inject a failure on each of the 4 build_awq_col_view launches independently */
        for (int fail_idx = 1; fail_idx <= 4; ++fail_idx) {
            mock_cuda_fail_next_launch_of((const void*)&k_awq_build_marlin, fail_idx);
            AsModelInfo inf{};
            AsEngine* bad = as_engine_create(d.c_str(), 0.9f, 64, 0, &inf);
            CHECK(bad == nullptr, "injected failure on any of the 4 build_awq_col_view calls must fail create");
            CHECK(cudaGetLastError() == cudaSuccess, "failed build_awq_col_view create must clear sticky CUDA error");
        }
        /* With verbatim CPU execution enabled, verify ALL 4 Marlin column views are actually populated */
        mock_cuda_register_executor((const void*)&k_awq_repack, as_awq_emul_exec_repack);
        mock_cuda_register_executor((const void*)&k_awq_build_marlin, as_awq_emul_exec_build_marlin);
        mock_cuda_set_exec_enabled(1);
        AsModelInfo inf{};
        AsEngine* eng = as_engine_create(d.c_str(), 0.9f, 64, 0, &inf);
        mock_cuda_set_exec_enabled(0);
        CHECK(eng != nullptr, "small non-zero AWQ model create with verbatim emulator must succeed");
        const auto& lw = eng->layers[0];
        auto view_populated = [](const AwqMatrix& m) -> bool {
            if (!m.qw_marlin || !m.sz_col || !m.sz_row) return false;
            size_t n_u4 = (size_t)(m.K / 32) * (size_t)m.N;
            size_t n_sz = (size_t)(m.K / 128) * (size_t)m.N;
            bool any_nz = false;
            for (size_t i = 0; i < n_u4; ++i) {
                uint4 v = m.qw_marlin[i];
                if (v.x || v.y || v.z || v.w) { any_nz = true; break; }
            }
            if (!any_nz) return false;
            for (size_t i = 0; i < n_sz; ++i) {
                if (m.sz_col[i] == 0u || m.sz_row[i] == 0u) return false;
            }
            return true;
        };
        CHECK(view_populated(lw.awq_qkv), "awq_qkv Marlin column view must be populated");
        CHECK(view_populated(lw.awq_o), "awq_o Marlin column view must be populated");
        CHECK(view_populated(lw.awq_gate_up), "awq_gate_up Marlin column view must be populated");
        CHECK(view_populated(lw.awq_down), "awq_down Marlin column view must be populated");
        as_engine_destroy(eng);
        rm_rf(d);
    }

    /* 3c. Verbatim CPU execution of all 4 AWQ weight-conversion kernels directly from as_kernels.cuh
     * through all 5 production launch sites across wide-N (>65535), tall-K, non-square, and partial-block shapes. */
    {
        mock_cuda_register_executor((const void*)&k_awq_repack, as_awq_emul_exec_repack);
        mock_cuda_register_executor((const void*)&k_awq_build_marlin, as_awq_emul_exec_build_marlin);
        mock_cuda_register_executor((const void*)&k_awq_dequant_to_bf16, as_awq_emul_exec_dequant_to_bf16);
        mock_cuda_register_executor((const void*)&k_awq_dequant_to_fp32, as_awq_emul_exec_dequant_to_fp32);
        struct ExecGuard {
            ExecGuard() { mock_cuda_set_exec_enabled(1); }
            ~ExecGuard() { mock_cuda_set_exec_enabled(0); }
        } exec_guard;

        AsEngine eng{};
        CHECK(cublasLtCreate(&eng.lt_handle) == CUBLAS_STATUS_SUCCESS, "awq emul lt_handle");
        CHECK(cudaStreamCreateWithFlags(&eng.stream, cudaStreamNonBlocking) == cudaSuccess, "awq emul stream");
        eng.lt_workspace_bytes = 64 * 1024 * 1024;
        CHECK(cudaMalloc(&eng.lt_workspace, eng.lt_workspace_bytes) == cudaSuccess, "awq emul lt_workspace");
        eng.cuda_arch = 800;
        eng.info.quant_mode = AS_QUANT_AWQ_INT4;
        eng.info.num_hidden_layers = 1;
        eng.layers.resize(1);

        static constexpr int kAwqShifts[8] = {0, 16, 4, 20, 8, 24, 12, 28};
        static constexpr float kDyadicScales[14] = {
            -0.875f, -0.75f, -0.625f, -0.5f, -0.375f, -0.25f, -0.125f,
             0.125f,  0.25f,  0.375f, 0.5f,   0.625f,  0.75f,  0.875f
        };
        static constexpr size_t kCanaryBytes = 64;
        static constexpr uint8_t kCanaryByte = 0x5Cu;
        static constexpr uint8_t kPoisonByte = 0xA5u;

        auto make_guarded = [&](size_t payload_bytes, std::vector<uint8_t>& backing) -> uint8_t* {
            backing.assign(payload_bytes + 2 * kCanaryBytes, kCanaryByte);
            std::memset(backing.data() + kCanaryBytes, kPoisonByte, payload_bytes);
            return backing.data() + kCanaryBytes;
        };
        auto check_canaries = [&](const std::vector<uint8_t>& backing) -> bool {
            size_t n = backing.size();
            for (size_t i = 0; i < kCanaryBytes; ++i) {
                if (backing[i] != kCanaryByte || backing[n - kCanaryBytes + i] != kCanaryByte) return false;
            }
            return true;
        };

        auto run_awq_shape = [&](int32_t N, int32_t K, bool run_verify, bool include_exact_zero) -> int {
            const size_t N8 = (size_t)(N / 8);
            const size_t K8 = (size_t)(K / 8);
            const size_t K32 = (size_t)(K / 32);
            const size_t G = (size_t)(K / 128);

            std::vector<int32_t> h_qweight((size_t)K * N8, 0);
            std::vector<int32_t> h_qzeros(G * N8, 0);
            std::vector<__half>  h_scales_f16(G * (size_t)N);
            std::vector<float>   h_scales_f32(G * (size_t)N);
            std::vector<uint8_t> z_mat((size_t)N * G, 0);

            auto mix32 = [](uint32_t x) -> uint32_t {
                x ^= x >> 16;
                x *= 0x7feb352du;
                x ^= x >> 15;
                x *= 0x846ca68bu;
                x ^= x >> 16;
                return x;
            };

            /* Populate independent AutoAWQ zero-points and FP16 scales */
            for (int32_t g = 0; g < (int32_t)G; ++g) {
                for (int32_t n = 0; n < N; ++n) {
                    uint32_t r = mix32((uint32_t)(g * 1315423911u) ^ (uint32_t)(n * 2654435761u) ^ 0x9e3779b9u);
                    uint8_t z = (uint8_t)(r & 0xFu);
                    z_mat[(size_t)n * G + (size_t)g] = z;
                    uint32_t& zw = reinterpret_cast<uint32_t&>(h_qzeros[(size_t)g * N8 + (size_t)(n >> 3)]);
                    zw |= ((uint32_t)z << kAwqShifts[n & 7]);
                    float sc = kDyadicScales[(r >> 4) % 14u];
                    __half sh = __float2half(sc);
                    h_scales_f16[(size_t)g * (size_t)N + (size_t)n] = sh;
                    h_scales_f32[(size_t)g * (size_t)N + (size_t)n] = __half2float(sh);
                }
            }

            /* Populate independent AutoAWQ qweight (guarantee q != z on all non-zero spots so skipped
             * elements cannot accidentally match zero-initialized buffers!) */
            auto nib_at = [&](int32_t n, int32_t k) -> uint8_t {
                uint8_t z = z_mat[(size_t)n * G + (size_t)(k >> 7)];
                if (include_exact_zero && ((n + k) % 97 == 0)) return z;
                uint32_t r = mix32((uint32_t)(n * 2246822519u) ^ (uint32_t)(k * 3266489917u) ^ 0x517cc1b7u);
                uint8_t q = (uint8_t)(r & 0xFu);
                if (q == z) q = (uint8_t)((q + 1u) & 0xFu);
                return q;
            };
            for (int32_t k = 0; k < K; ++k) {
                for (int32_t n = 0; n < N; ++n) {
                    uint8_t q = nib_at(n, k);
                    uint32_t& ww = reinterpret_cast<uint32_t&>(h_qweight[(size_t)k * N8 + (size_t)(n >> 3)]);
                    ww |= ((uint32_t)q << kAwqShifts[n & 7]);
                }
            }

            SafetensorsRepo repo;
            repo.tensors["w.qweight"] = TensorView{
                reinterpret_cast<const uint8_t*>(h_qweight.data()), h_qweight.size() * 4, "I32", {K, (int64_t)N8}
            };
            repo.tensors["w.qzeros"] = TensorView{
                reinterpret_cast<const uint8_t*>(h_qzeros.data()), h_qzeros.size() * 4, "I32", {(int64_t)G, (int64_t)N8}
            };
            repo.tensors["w.scales"] = TensorView{
                reinterpret_cast<const uint8_t*>(h_scales_f16.data()), h_scales_f16.size() * 2, "F16", {(int64_t)G, N}
            };

            std::vector<uint8_t> b_qw, b_sc, b_zp, b_marlin, b_szc, b_szr, b_deq;
            uint32_t* d_qw = reinterpret_cast<uint32_t*>(make_guarded((size_t)N * K8 * sizeof(uint32_t), b_qw));
            float*    d_sc = reinterpret_cast<float*>(make_guarded((size_t)N * G * sizeof(float), b_sc));
            uint8_t*  d_zp = make_guarded((size_t)N * G * sizeof(uint8_t), b_zp);
            uint4*    d_marlin = reinterpret_cast<uint4*>(make_guarded(K32 * (size_t)N * sizeof(uint4), b_marlin));
            uint32_t* d_szc = reinterpret_cast<uint32_t*>(make_guarded(G * (size_t)N * sizeof(uint32_t), b_szc));
            uint32_t* d_szr = reinterpret_cast<uint32_t*>(make_guarded((size_t)N * G * sizeof(uint32_t), b_szr));
            __nv_bfloat16* d_deq = reinterpret_cast<__nv_bfloat16*>(make_guarded((size_t)N * (size_t)K * sizeof(__nv_bfloat16), b_deq));

            /* Production launch site 1: load_and_repack_awq_part -> k_awq_repack */
            CHECK(load_and_repack_awq_part(repo, "w", d_qw, d_sc, d_zp, N, K, eng.stream),
                  "load_and_repack_awq_part failed during verbatim emulation");
            CHECK(check_canaries(b_qw) && check_canaries(b_sc) && check_canaries(b_zp),
                  "k_awq_repack canary corrupted (OOB write)");

            /* Verify every repacked word, scale, and zero-point against independent reference */
            for (int32_t n = 0; n < N; ++n) {
                for (size_t kw = 0; kw < K8; ++kw) {
                    uint32_t exp_pk = 0;
                    int32_t k0 = (int32_t)(kw << 3);
                    for (int i = 0; i < 8; ++i) exp_pk |= ((uint32_t)nib_at(n, k0 + i) << (i * 4));
                    CHECK(d_qw[(size_t)n * K8 + kw] == exp_pk, "k_awq_repack qw_packed mismatch");
                }
                for (size_t g = 0; g < G; ++g) {
                    CHECK(d_sc[(size_t)n * G + g] == h_scales_f32[g * (size_t)N + (size_t)n],
                          "k_awq_repack scales_t mismatch");
                    CHECK(d_zp[(size_t)n * G + g] == z_mat[(size_t)n * G + g],
                          "k_awq_repack zeros_t mismatch");
                }
            }

            /* Production launch site 2: build_awq_col_view -> k_awq_build_marlin */
            AwqMatrix m{};
            m.qw = d_qw; m.scales = d_sc; m.zeros = d_zp;
            m.qw_marlin = d_marlin; m.sz_col = d_szc; m.sz_row = d_szr;
            m.N = N; m.K = K;
            CHECK(build_awq_col_view(m, eng.stream), "build_awq_col_view failed during verbatim emulation");
            CHECK(check_canaries(b_marlin) && check_canaries(b_szc) && check_canaries(b_szr),
                  "k_awq_build_marlin canary corrupted (OOB write)");

            /* Verify every Marlin 128-bit word and sz_col/sz_row entry against independent reference */
            auto exp_interleave = [&](int32_t n, int32_t k0) -> uint32_t {
                uint32_t q0 = nib_at(n, k0 + 0), q1 = nib_at(n, k0 + 1);
                uint32_t q2 = nib_at(n, k0 + 2), q3 = nib_at(n, k0 + 3);
                uint32_t q4 = nib_at(n, k0 + 4), q5 = nib_at(n, k0 + 5);
                uint32_t q6 = nib_at(n, k0 + 6), q7 = nib_at(n, k0 + 7);
                return q0 | (q1 << 16) | (q2 << 4) | (q3 << 20) | (q4 << 8) | (q5 << 24) | (q6 << 12) | (q7 << 28);
            };
            for (size_t k32 = 0; k32 < K32; ++k32) {
                int32_t kb = (int32_t)(k32 << 5);
                for (int32_t n = 0; n < N; ++n) {
                    uint4 got = d_marlin[k32 * (size_t)N + (size_t)n];
                    CHECK(got.x == exp_interleave(n, kb + 0) &&
                          got.y == exp_interleave(n, kb + 8) &&
                          got.z == exp_interleave(n, kb + 16) &&
                          got.w == exp_interleave(n, kb + 24),
                          "k_awq_build_marlin qw_marlin mismatch");
                }
            }
            for (size_t g = 0; g < G; ++g) {
                for (int32_t n = 0; n < N; ++n) {
                    __half2 sz = __halves2half2(__float2half(-(1024.0f + (float)z_mat[(size_t)n * G + g])),
                                                __float2half(h_scales_f32[g * (size_t)N + (size_t)n]));
                    uint32_t exp_sz = 0;
                    std::memcpy(&exp_sz, &sz, sizeof(exp_sz));
                    CHECK(d_szc[g * (size_t)N + (size_t)n] == exp_sz, "k_awq_build_marlin sz_col mismatch");
                    CHECK(d_szr[(size_t)n * G + g] == exp_sz, "k_awq_build_marlin sz_row mismatch");
                }
            }

            /* Production launch site 3: run_linear (M_bucket=513 > Ampere cutoff) -> k_awq_dequant_to_bf16 */
            eng.d_awq_dequant = d_deq;
            __nv_bfloat16 dummy_io[4]{};
            run_linear(&eng, dummy_io, dummy_io, nullptr, &m, nullptr, 513, 513, N, K);
            CHECK(eng.last_err == 0 && cudaGetLastError() == cudaSuccess, "run_linear AWQ dequant launch failed");
            CHECK(check_canaries(b_deq), "k_awq_dequant_to_bf16 canary corrupted (OOB write)");
            for (int32_t n = 0; n < N; ++n) {
                for (int32_t k = 0; k < K; ++k) {
                    size_t g = (size_t)(k >> 7);
                    float ref = (float)((int32_t)nib_at(n, k) - (int32_t)z_mat[(size_t)n * G + g]) *
                                h_scales_f32[g * (size_t)N + (size_t)n];
                    __nv_bfloat16 exp_bf = __float2bfloat16(__half2float(__float2half(ref)));
                    CHECK(d_deq[(size_t)n * (size_t)K + (size_t)k].raw == exp_bf.raw,
                          "run_linear k_awq_dequant_to_bf16 element mismatch");
                }
            }
            eng.d_awq_dequant = nullptr;

            /* Production launch sites 4 & 5: as_engine_verify_awq_dequant -> k_awq_dequant_to_fp32 + bf16 */
            if (run_verify) {
                std::vector<float> ref_fp32((size_t)N * (size_t)K);
                for (int32_t n = 0; n < N; ++n) {
                    for (int32_t k = 0; k < K; ++k) {
                        size_t g = (size_t)(k >> 7);
                        ref_fp32[(size_t)n * (size_t)K + (size_t)k] =
                            (float)((int32_t)nib_at(n, k) - (int32_t)z_mat[(size_t)n * G + g]) *
                            h_scales_f32[g * (size_t)N + (size_t)n];
                    }
                }
                eng.layers[0].awq_qkv = m;
                float perr = as_engine_verify_awq_dequant(&eng, 0, ref_fp32.data(), N, K);
                eng.layers[0].awq_qkv = AwqMatrix{};
                CHECK(perr == 0.0f, "as_engine_verify_awq_dequant must be exact (0.0f) across all N*K elements");
            }
            return 0;
        };

        /* Cover minimal square + exact q==z zeros, non-square multi-y-block partial tails, tall-K, and wide-N > 65535 */
        CHECK(run_awq_shape(128, 128, true, true) == 0, "AWQ verbatim emul 128x128 failed");
        CHECK(run_awq_shape(256, 4224, true, false) == 0, "AWQ verbatim emul 256x4224 (3 partial y-blocks) failed");
        CHECK(run_awq_shape(128, 16512, true, false) == 0, "AWQ verbatim emul 128x16512 (9 repack / 3 marlin partial y-blocks) failed");
        CHECK(run_awq_shape(384, 2304, true, false) == 0, "AWQ verbatim emul 384x2304 failed");
        CHECK(run_awq_shape(65664, 128, true, false) == 0, "AWQ verbatim emul 65664x128 (N > 65535) failed");
        CHECK(run_awq_shape(131072, 128, false, false) == 0, "AWQ verbatim emul 131072x128 (2x65536 wide-N) failed");
        CHECK(run_awq_shape(128, 65536, true, false) == 0, "AWQ verbatim emul 128x65536 (tall-K 32 y-blocks) failed");

        for (auto& kv : eng.lt_cache) {
            cublasLtMatmulDescDestroy(kv.second.op_desc);
            cublasLtMatrixLayoutDestroy(kv.second.a_desc);
            cublasLtMatrixLayoutDestroy(kv.second.b_desc);
            cublasLtMatrixLayoutDestroy(kv.second.c_desc);
        }
        cudaFree(eng.lt_workspace);
        cublasLtDestroy(eng.lt_handle);
        cudaStreamDestroy(eng.stream);
    }

    /* 4. Exact geometry guards for CUDA gridDim.y (Q+KV <= 65535) and AWQ k-blocks (H/FFN <= 134215680) */
    {
        auto probe_early_geom = [&](const std::string& name, const char* cfg, bool expect_reached_gpu) -> bool {
            std::string d = base + "/" + name;
            write_model(d, cfg);
            uint64_t mc0 = mock_cuda_malloc_count();
            int64_t rc = as_ffi_create(d.c_str(), 800, 64, 0);
            rm_rf(d);
            bool reached_gpu = (mock_cuda_malloc_count() > mc0);
            return rc == 0 && reached_gpu == expect_reached_gpu;
        };
        CHECK(probe_early_geom("m_qkv_65535",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":52428,"num_key_value_heads":13107,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            true), "exact Q+KV == 65535 must pass early geometry guard");
        CHECK(probe_early_geom("m_qkv_65536",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":32768,"num_key_value_heads":32768,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            false), "Q+KV == 65536 must fail before GPU allocation");
        CHECK(probe_early_geom("m_h_kgrid_exact",
            R"({"model_type":"llama","hidden_size":134215680,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            true), "exact H == 134215680 must pass early geometry guard");
        CHECK(probe_early_geom("m_h_kgrid_ov",
            R"({"model_type":"llama","hidden_size":134215808,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            false), "H == 134215808 (> 134215680) must fail before GPU allocation");
        CHECK(probe_early_geom("m_ffn_kgrid_exact",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":134215680,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            true), "exact FFN == 134215680 must pass early geometry guard");
        CHECK(cudaGetLastError() == cudaSuccess, "CREATE_CUDA_CHECK must clear sticky cudaGetLastError after OOM");
        CHECK(probe_early_geom("m_ffn_kgrid_ov",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":134215808,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            false), "FFN == 134215808 (> 134215680) must fail before GPU allocation");
        /* Sticky CUDA OOM inside fail_create (alloc_s OOM after lt_workspace succeeds) must not poison next create! */
        {
            std::string d_oom = base + "/m_oom_sticky";
            write_model(d_oom, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})");
            mock_cuda_set_total_bytes(70ULL * 1024 * 1024); /* >64 MiB lt_workspace, <scratch buffers => hits fail_create */
            CHECK(as_ffi_create(d_oom.c_str(), 800, 64, 0) == 0, "tight VRAM must fail inside alloc_s/fail_create");
            CHECK(cudaGetLastError() == cudaSuccess, "fail_create must clear sticky cudaGetLastError after OOM");
            mock_cuda_set_total_bytes(0);
            rm_rf(d_oom);
        }
    }

    /* 5. Pin awq_uses_marlin and should_use_fused4w exact boundary transitions (Ampere sm_80 & Hopper sm_90a) */
    {
        CHECK(awq_uses_marlin(800, 1, 4096, 14336) && awq_uses_marlin(900, 1, 4096, 14336), "M=1 uses Marlin/GEMV");
        CHECK(awq_uses_marlin(900, 256, 6144, 4096) && !awq_uses_marlin(900, 257, 6144, 4096), "Hopper 256/257 cutoff");
        CHECK(awq_uses_marlin(800, 384, 4096, 14336) && !awq_uses_marlin(800, 385, 4096, 14336), "Ampere Down 384/385 cutoff");
        CHECK(awq_uses_marlin(800, 512, 28672, 4096) && !awq_uses_marlin(800, 513, 28672, 4096), "Ampere GateUp 512/513 cutoff");
        CHECK(!should_use_fused4w(800, 8, 11, 100) && should_use_fused4w(800, 8, 12, 4096), "Ampere fused4w SM floor 96");
        CHECK(!should_use_fused4w(800, 8, 12, 4097) && should_use_fused4w(800, 8, 24, 4097), "Ampere fused4w >4096 2xSM gate");
        CHECK(!should_use_fused4w(900, 8, 15, 100) && should_use_fused4w(900, 8, 16, 4096), "Hopper fused4w SM floor 128");
        CHECK(!should_use_fused4w(900, 8, 16, 4097) && should_use_fused4w(900, 8, 32, 4097), "Hopper fused4w >4096 2xSM gate");
    }

    /* 6. End-to-end AWQ graphs=1 + Q_dim != H + KV=8 decode (kv_len=4096/4097) & prefill (M=1..513) on sm_80 & sm_90a */
    {
        std::string d = base + "/m_awq_qwen3_g1";
        mkdir(d.c_str(), 0755);
        {
            std::ofstream f(d + "/config.json");
            f << R"({"model_type":"qwen3","hidden_size":256,"intermediate_size":512,
                "num_hidden_layers":2,"num_attention_heads":32,"num_key_value_heads":8,
                "head_dim":128,"vocab_size":32,"max_position_embeddings":8192,
                "quantization_config":{"quant_method":"awq","bits":4,"group_size":128,"version":"gemm","zero_point":true}})";
        }
        struct T { std::string name; const char* dtype; size_t d0, d1, eb; };
        std::vector<T> ts = {
            {"model.embed_tokens.weight", "BF16", 32, 256, 2},
            {"model.norm.weight", "BF16", 256, 0, 2},
            {"lm_head.weight", "BF16", 32, 256, 2},
        };
        for (int L = 0; L < 2; ++L) {
            std::string p = "model.layers." + std::to_string(L);
            ts.push_back({p + ".input_layernorm.weight", "BF16", 256, 0, 2});
            ts.push_back({p + ".post_attention_layernorm.weight", "BF16", 256, 0, 2});
            ts.push_back({p + ".self_attn.q_norm.weight", "BF16", 128, 0, 2});
            ts.push_back({p + ".self_attn.k_norm.weight", "BF16", 128, 0, 2});
            auto add_awq = [&](const std::string& name, size_t N, size_t K) {
                ts.push_back({name + ".qweight", "I32", K, N / 8, 4});
                ts.push_back({name + ".qzeros", "I32", K / 128, N / 8, 4});
                ts.push_back({name + ".scales", "F16", K / 128, N, 2});
            };
            add_awq(p + ".self_attn.q_proj", 4096, 256);
            add_awq(p + ".self_attn.k_proj", 1024, 256);
            add_awq(p + ".self_attn.v_proj", 1024, 256);
            add_awq(p + ".self_attn.o_proj", 256, 4096);
            add_awq(p + ".mlp.gate_proj", 512, 256);
            add_awq(p + ".mlp.up_proj", 512, 256);
            add_awq(p + ".mlp.down_proj", 256, 512);
        }
        std::string hdr = "{";
        size_t off = 0;
        for (size_t i = 0; i < ts.size(); ++i) {
            size_t nb = (ts[i].d1 ? ts[i].d0 * ts[i].d1 : ts[i].d0) * ts[i].eb;
            if (i) hdr += ",";
            hdr += "\"" + ts[i].name + "\":{\"dtype\":\"" + ts[i].dtype + "\",\"shape\":[" + std::to_string(ts[i].d0);
            if (ts[i].d1) hdr += "," + std::to_string(ts[i].d1);
            hdr += "],\"data_offsets\":[" + std::to_string(off) + "," + std::to_string(off + nb) + "]}";
            off += nb;
        }
        hdr += "}";
        uint64_t hlen = hdr.size();
        {
            std::ofstream sf(d + "/model.safetensors", std::ios::binary);
            sf.write((const char*)&hlen, 8);
            sf.write(hdr.data(), hdr.size());
            std::vector<char> zeros(off, 0);
            sf.write(zeros.data(), zeros.size());
        }
        AsModelInfo inf{};
        AsEngine* eng = as_engine_create(d.c_str(), 0.9f, 512, 1, &inf);
        CHECK(eng != nullptr, "Qwen3 AWQ Q_dim!=H KV=8 with enable_graphs=1 must create");
        for (int arch : {800, 900}) {
            eng->cuda_arch = arch;
            for (int B : {1, 13, 16, 20, 32, 48, 64, 128, 256}) {
                for (int kv_len : {16, 4096, 4097}) {
                    as_ffi_reset_step((int64_t)(uintptr_t)eng, 0, 1);
                    for (int r = 0; r < B; ++r) {
                        CHECK(as_ffi_add_token((int64_t)(uintptr_t)eng, 0, 1, kv_len - 1, r, -1) == r, "dec tok");
                        CHECK(as_ffi_add_decode_row((int64_t)(uintptr_t)eng, 0, r, kv_len) == 0, "dec row");
                        CHECK(as_ffi_add_logits_row((int64_t)(uintptr_t)eng, 0, r, 0, 1000, 0, 1, kv_len - 1) == 0, "dec logits");
                    }
                    CHECK(as_engine_launch_step(eng, 0) == 0 && as_engine_wait_step(eng, 0) == 0,
                          "AWQ Qwen3 graphs=1 decode across fused4w/split-K/buckets must succeed");
                }
            }
            for (int T : {16, 64, 128, 256, 257, 384, 385, 512, 513}) {
                as_ffi_reset_step((int64_t)(uintptr_t)eng, 1, 0);
                for (int t = 0; t < T; ++t) {
                    CHECK(as_ffi_add_token((int64_t)(uintptr_t)eng, 1, 1, t, 0, -1) == t, "pref tok");
                }
                CHECK(as_ffi_add_prefill_seq((int64_t)(uintptr_t)eng, 1, 0, 0, T, T) == 0, "pref seq");
                CHECK(as_ffi_add_logits_row((int64_t)(uintptr_t)eng, 1, T - 1, 0, 1000, 0, 1, T - 1) == 0, "pref logits");
                CHECK(as_engine_launch_step(eng, 1) == 0 && as_engine_wait_step(eng, 1) == 0,
                      "AWQ Qwen3 prefill across 256/257, 384/385, 512/513 must succeed");
            }
        }
        as_engine_destroy(eng);
        rm_rf(d);
    }

    return 0;
}

static int run_all_tests(const std::string& base) {
    CHECK(run_mini_json_tests() == 0, "mini_json tests failed");
    CHECK(run_safetensors_cap_tests(base) == 0, "safetensors cap tests failed");
    CHECK(run_real_model_and_kv_tests(base) == 0, "real model and KV pool tests failed");
    CHECK(run_awq_grid_and_ltcache_tests(base) == 0, "AWQ grid and LtPlanKey tests failed");

    std::string ok_cfg = R"({
        "model_type":"llama","hidden_size":128,"intermediate_size":128,
        "num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,
        "head_dim":128,"vocab_size":16,"max_position_embeddings":2048
    })";
    std::string m_ok = base + "/m_ok";
    write_model(m_ok, ok_cfg);

    /* 1. FFI create validation & gpu_mem_util bounds (no negative double->size_t UB) */
    CHECK(as_ffi_create(nullptr, 800, 64, 0) == 0, "null model_dir must fail");
    CHECK(as_ffi_create(m_ok.c_str(), 0, 64, 0) == 0, "util_milli=0 must fail");
    CHECK(as_ffi_create(m_ok.c_str(), -100, 64, 0) == 0, "util_milli<0 must fail");
    CHECK(as_ffi_create(m_ok.c_str(), 1001, 64, 0) == 0, "util_milli>1000 must fail");
    CHECK(as_ffi_create(m_ok.c_str(), 1500, 64, 0) == 0, "util_milli=1500 must fail");
    CHECK(as_ffi_create(m_ok.c_str(), 800, -1, 0) == 0, "negative max_kv_blocks must fail");
    CHECK(as_ffi_create(m_ok.c_str(), 800, (1LL << 32) + 64, 0) == 0, "overflow max_kv_blocks must fail");
    {
        AsModelInfo info{};
        const float bad_utils[] = {1.5f, 1.001f, 0.0f, -0.5f, -1e30f, NAN, INFINITY, -INFINITY};
        for (float u : bad_utils) {
            uint64_t mc0 = mock_cuda_malloc_count();
            CHECK(as_engine_create(m_ok.c_str(), u, 64, 0, &info) == nullptr, "invalid gpu_mem_util must fail");
            CHECK(mock_cuda_malloc_count() == mc0, "invalid gpu_mem_util must reject before any GPU allocation");
        }
        CHECK(as_engine_create(m_ok.c_str(), 0.8f, -5, 0, &info) == nullptr, "direct negative max_kv_blocks must fail");
    }

    int64_t h = as_ffi_create(m_ok.c_str(), 800, 64, 0);
    CHECK(h != 0, "valid model must create");
    CHECK(as_ffi_unix_time_sec() >= 1700000000LL, "as_ffi_unix_time_sec returns valid Unix epoch timestamp");
    as_ffi_reset_step(h, 0, 2);
    CHECK(as_engine_get_desc_buf((AsEngine*)(uintptr_t)h, 0)->is_pure_decode == 2, "reset_step preserves cascade mode 2");
    as_ffi_set_pure_decode(h, 0, 1);
    CHECK(as_engine_get_desc_buf((AsEngine*)(uintptr_t)h, 0)->is_pure_decode == 1, "set_pure_decode sets mode 1");
    as_ffi_set_pure_decode(h, 0, 2);
    CHECK(as_engine_get_desc_buf((AsEngine*)(uintptr_t)h, 0)->is_pure_decode == 2, "set_pure_decode sets cascade mode 2");
    as_ffi_set_pure_decode(h, (1LL << 32), 0);
    CHECK(as_engine_get_desc_buf((AsEngine*)(uintptr_t)h, 0)->is_pure_decode == 2, "set_pure_decode(slot=1<<32) must not clobber slot 0");

    /* 2. 64-to-32-bit truncation OOB regression across ALL as_ffi_* functions */
    const int64_t hi_slot = (1LL << 32);
    as_ffi_reset_step(h, hi_slot, 0);
    as_ffi_reset_step(h, -1, 0);
    CHECK(as_ffi_get_sampled(h, hi_slot, 0) == -1, "get_sampled(slot=1<<32) must reject");
    CHECK(as_ffi_get_sampled(h, 0, hi_slot) == -1, "get_sampled(out_idx=1<<32) must reject");
    CHECK(as_ffi_add_block_delta(h, hi_slot, 0, 0, 0) < 0, "add_block_delta(slot=1<<32) must reject");
    CHECK(as_ffi_add_block_delta(h, 0, hi_slot, 0, 0) < 0, "add_block_delta(seq_slot=1<<32) must reject");
    CHECK(as_ffi_add_block_delta(h, 0, 0, hi_slot, 0) < 0, "add_block_delta(lblk=1<<32) must reject");
    CHECK(as_ffi_add_block_delta(h, 0, 0, 0, hi_slot) < 0, "add_block_delta(pblk=1<<32) must reject");
    CHECK(as_ffi_add_token(h, hi_slot, 1, 0, 0, -1) < 0, "add_token(slot=1<<32) must reject");
    CHECK(as_ffi_add_token(h, 0, hi_slot + 1, 0, 0, -1) < 0, "add_token(tok_id=1<<32+1) must reject");
    CHECK(as_ffi_add_token(h, 0, 1, hi_slot, 0, -1) < 0, "add_token(pos=1<<32) must reject");
    CHECK(as_ffi_add_token(h, 0, 1, -1, 0, -1) < 0, "add_token(pos=-1) must reject");
    CHECK(as_ffi_add_token(h, 0, 1, 0, hi_slot, -1) < 0, "add_token(seq_slot=1<<32) must reject");
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, hi_slot + 5) < 0, "add_token(prev_out_idx=1<<32+5) must reject");
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -2) < 0, "add_token(prev_out_idx=-2) must reject");
    CHECK(as_ffi_add_decode_row(h, hi_slot, 0, 1) < 0, "add_decode_row(slot=1<<32) must reject");
    CHECK(as_ffi_add_decode_row(h, 0, hi_slot, 1) < 0, "add_decode_row(seq_slot=1<<32) must reject");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 0) < 0, "add_decode_row(kv_len=0) must reject");
    CHECK(as_ffi_add_decode_row(h, 0, 0, hi_slot + 1) < 0, "add_decode_row(kv_len=1<<32+1) must reject");
    CHECK(as_ffi_add_prefill_seq(h, hi_slot, 0, 0, 1, 1) < 0, "add_prefill_seq(slot=1<<32) must reject");
    CHECK(as_ffi_add_prefill_seq(h, 0, hi_slot, 0, 1, 1) < 0, "add_prefill_seq(seq_slot=1<<32) must reject");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, hi_slot, 1, 1) < 0, "add_prefill_seq(tok_off=1<<32) must reject");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, -1, 1, 1) < 0, "add_prefill_seq(tok_off=-1) must reject");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, hi_slot + 1, 1) < 0, "add_prefill_seq(tok_len=1<<32+1) must reject");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 0, 1) < 0, "add_prefill_seq(tok_len=0) must reject");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 1, 0) < 0, "add_prefill_seq(kv_len=0) must reject");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 1, hi_slot + 1) < 0, "add_prefill_seq(kv_len=1<<32+1) must reject");
    CHECK(as_ffi_add_logits_row(h, hi_slot, 0, 0, 1000, 0, 1, 0) < 0, "add_logits_row(slot=1<<32) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, hi_slot, 0, 1000, 0, 1, 0) < 0, "add_logits_row(tok_idx=1<<32) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 0, 0, 1, 0) < 0, "add_logits_row(top_p_milli=0) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 1001, 0, 1, 0) < 0, "add_logits_row(top_p_milli=1001) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 1000001, 1000, 0, 1, 0) < 0, "add_logits_row(temp_milli>1e6) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, -1, 1000, 0, 1, 0) < 0, "add_logits_row(temp_milli<0) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 1000, 1000, -1, 1, 0) < 0, "add_logits_row(top_k=-1) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 1000, 1000, hi_slot + 1, 1, 0) < 0, "add_logits_row(top_k=1<<32+1) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 1000, 1000, 0, 1, -1) < 0, "add_logits_row(abs_pos=-1) must reject");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 1000, 1000, 0, 1, hi_slot) < 0, "add_logits_row(abs_pos=1<<32) must reject");

    /* Populate valid slot 0 FIRST so truncated launch(1<<32) would otherwise succeed! */
    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "add tok 0 for launch64");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "add dec 0 for launch64");
    CHECK(as_ffi_launch(h, hi_slot) < 0, "launch(slot=1<<32) must reject even with valid slot 0");
    CHECK(as_ffi_wait(h, hi_slot) < 0, "wait(slot=1<<32) must reject");

    /* 2b. Cross-request step-descriptor desync witness + slot_bad fail-closed (-16) on ALL 5 add_* helpers */
    {
        /* Cross-request witness: decode row (seq 0) + 3-tok prefill A (seq 1, mid tok >= vocab_size) + 4-tok prefill B (seq 2) */
        as_ffi_reset_step(h, 0, 0);
        CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "witness dec tok");
        CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "witness dec row");
        CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 1, 0) == 0, "witness dec logits");
        CHECK(as_ffi_add_token(h, 0, 2, 0, 1, -1) == 1, "witness A tok 0");
        CHECK(as_ffi_add_token(h, 0, 999, 1, 1, -1) == -2, "witness A mid tok >= vocab_size rejected -2");
        CHECK(as_ffi_add_token(h, 0, 3, 2, 1, -1) == 2, "witness A tok 2");
        CHECK(as_ffi_add_prefill_seq(h, 0, 1, 1, 3, 3) == 0, "witness A prefill");
        CHECK(as_ffi_add_logits_row(h, 0, 3, 0, 1000, 0, 1, 2) == 0, "witness A logits");
        CHECK(as_ffi_add_token(h, 0, 4, 0, 2, -1) == 3, "witness B tok 0");
        CHECK(as_ffi_add_token(h, 0, 5, 1, 2, -1) == 4, "witness B tok 1");
        CHECK(as_ffi_add_token(h, 0, 6, 2, 2, -1) == 5, "witness B tok 2");
        CHECK(as_ffi_add_token(h, 0, 7, 3, 2, -1) == 6, "witness B tok 3");
        CHECK(as_ffi_add_prefill_seq(h, 0, 2, 3, 4, 4) == 0, "witness B prefill");
        CHECK(as_ffi_add_logits_row(h, 0, 6, 0, 1000, 0, 1, 3) == 0, "witness B logits");
        CHECK(as_ffi_launch(h, 0) == -16, "cross-request desync witness must fail closed with -16");

        /* Helper to build a minimal valid step on slot 0, then trigger ONE specific rejection and verify -16 */
        auto seed_valid = [&]() {
            as_ffi_reset_step(h, 0, 1);
            as_ffi_add_token(h, 0, 1, 0, 0, -1);
            as_ffi_add_decode_row(h, 0, 0, 1);
            as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 1, 0);
        };
        /* -2 bounds rejections on each of the 5 add_* helpers */
        seed_valid();
        CHECK(as_ffi_add_block_delta(h, 0, 0, 0, 999999) == -2, "bdelta -2");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after bdelta -2 must return -16");

        seed_valid();
        CHECK(as_ffi_add_token(h, 0, 999, 1, 0, -1) == -2, "tok -2");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after tok -2 must return -16");

        seed_valid();
        CHECK(as_ffi_add_decode_row(h, 0, 0, 0) == -2, "dec -2");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after dec -2 must return -16");

        seed_valid();
        CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 0, 1) == -2, "prefill -2");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after prefill -2 must return -16");

        seed_valid();
        CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 0, 0, 1, 0) == -2, "logits -2");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after logits -2 must return -16");

        /* -1 capacity rejections on each of the 5 add_* helpers */
        seed_valid();
        for (int i = 0; i < AS_MAX_BLOCK_DELTAS; ++i) CHECK(as_ffi_add_block_delta(h, 0, 0, 0, 0) == 0, "fill bdeltas");
        CHECK(as_ffi_add_block_delta(h, 0, 0, 0, 0) == -1, "bdelta cap -1");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after bdelta cap -1 must return -16");

        as_ffi_reset_step(h, 0, 1);
        for (int i = 0; i < AS_MAX_TOKENS; ++i) CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == i, "fill tokens");
        CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == -1, "tok cap -1");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after tok cap -1 must return -16");

        as_ffi_reset_step(h, 0, 1);
        for (int i = 0; i < AS_MAX_BATCH; ++i) {
            CHECK(as_ffi_add_token(h, 0, 1, 0, i, -1) == i, "fill dec toks");
            CHECK(as_ffi_add_decode_row(h, 0, i, 1) == 0, "fill dec rows");
        }
        CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == -1, "dec cap -1");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after dec cap -1 must return -16");

        as_ffi_reset_step(h, 0, 0);
        for (int i = 0; i < AS_MAX_BATCH; ++i) {
            CHECK(as_ffi_add_token(h, 0, 1, 0, i, -1) == i, "fill prefill toks");
            CHECK(as_ffi_add_prefill_seq(h, 0, i, i, 1, 1) == 0, "fill prefill seqs");
        }
        CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 1, 1) == -1, "prefill cap -1");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after prefill cap -1 must return -16");

        as_ffi_reset_step(h, 0, 1);
        CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "tok for logits cap");
        CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "dec for logits cap");
        for (int i = 0; i < AS_MAX_BATCH; ++i) CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 1, 0) == 0, "fill logits");
        CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 1, 0) == -1, "logits cap -1");
        CHECK(as_ffi_launch(h, 0) == -16, "slot_bad after logits cap -1 must return -16");

        /* reset_step clears slot_bad so the next valid launch succeeds */
        seed_valid();
        CHECK(as_ffi_launch(h, 0) == 0, "reset_step must clear slot_bad");
        CHECK(as_ffi_wait(h, 0) == 0, "wait after cleared slot_bad");
    }

    /* 3. Diagnostic C-ABI exact boundary checks (copy_logits_fp32 and verify_awq_dequant) */
    CHECK(run_exact_ffi_boundary_tests(h) == 0, "exact FFI boundary tests failed");
    float lbuf[16];
    AsEngine* eng_h = (AsEngine*)(uintptr_t)h;
    CHECK(as_engine_copy_logits_fp32(nullptr, 0, lbuf, 16) == -1, "copy_logits(null eng) -> -1");
    CHECK(as_engine_copy_logits_fp32(eng_h, 0, nullptr, 16) == -1, "copy_logits(null dst) -> -1");
    CHECK(as_engine_copy_logits_fp32(eng_h, -1, lbuf, 16) == -1, "copy_logits(row=-1) -> -1");
    CHECK(as_engine_copy_logits_fp32(eng_h, AS_MAX_BATCH, lbuf, 16) == -1, "copy_logits(row=MAX_BATCH) -> -1");
    CHECK(as_engine_copy_logits_fp32(eng_h, 0, lbuf, -1) == -1, "copy_logits(vocab=-1) -> -1");
    CHECK(as_engine_copy_logits_fp32(eng_h, 0, lbuf, 0) == -1, "copy_logits(vocab=0) -> -1");
    CHECK(as_engine_copy_logits_fp32(eng_h, 0, lbuf, 17) == -1, "copy_logits(vocab=V+1) -> -1");
    CHECK(as_engine_copy_logits_fp32(eng_h, 0, lbuf, 1) == 0, "copy_logits(row=0, vocab=1) -> 0");
    CHECK(as_engine_copy_logits_fp32(eng_h, AS_MAX_BATCH - 1, lbuf, 16) == 0, "copy_logits(row=MAX-1, vocab=V) -> 0");
    CHECK(as_engine_verify_awq_dequant(nullptr, 0, lbuf, 1, 128) == -1.0f, "verify_awq(null eng) -> -1");
    CHECK(as_engine_verify_awq_dequant(eng_h, 0, lbuf, 1, 128) == -1.0f, "verify_awq(non-AWQ eng) -> -1");
    {
        std::string m_awq = base + "/m_awq";
        write_awq_model(m_awq);
        int64_t ha = as_ffi_create(m_awq.c_str(), 800, 64, 0);
        CHECK(ha != 0, "valid AWQ model must create");
        AsEngine* ea = (AsEngine*)(uintptr_t)ha;
        std::vector<float> ref_w(384 * 128, 0.0f);
        CHECK(as_engine_verify_awq_dequant(ea, 0, nullptr, 128, 128) == -1.0f, "verify_awq(nullptr) -> -1");
        CHECK(as_engine_verify_awq_dequant(ea, -1, ref_w.data(), 128, 128) == -1.0f, "verify_awq(layer=-1) -> -1");
        CHECK(as_engine_verify_awq_dequant(ea, 1, ref_w.data(), 128, 128) == -1.0f, "verify_awq(layer=L) -> -1");
        CHECK(as_engine_verify_awq_dequant(ea, 0, ref_w.data(), -1, 128) == -2.0f, "verify_awq(rows=-1) -> -2");
        CHECK(as_engine_verify_awq_dequant(ea, 0, ref_w.data(), 0, 128) == -2.0f, "verify_awq(rows=0) -> -2");
        CHECK(as_engine_verify_awq_dequant(ea, 0, ref_w.data(), 385, 128) == -2.0f, "verify_awq(rows=N+1) -> -2");
        CHECK(as_engine_verify_awq_dequant(ea, 0, ref_w.data(), 128, 127) == -2.0f, "verify_awq(cols=K-1) -> -2");
        CHECK(as_engine_verify_awq_dequant(ea, 0, ref_w.data(), 128, 129) == -2.0f, "verify_awq(cols=K+1) -> -2");
        CHECK(as_engine_verify_awq_dequant(ea, 0, ref_w.data(), 1, 128) >= 0.0f, "verify_awq(rows=1, cols=K) valid");
        CHECK(as_engine_verify_awq_dequant(ea, 0, ref_w.data(), 384, 128) >= 0.0f, "verify_awq(rows=N, cols=K) valid");
        as_ffi_destroy(ha);
    }

    /* 4. as_engine_launch_step valid launches (pure prefill, mixed decode+prefill, 2-row batched decode,
     * chunked prefill) AND invalid descriptor rejection (overlap, disjointness, ownership, orphans, pos/kv_len) */

    /* 4a. Accepted pure-prefill launch at offset 0 with first chunk (kv_len == tok_len) */
    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 2, -1) == 0, "valid prefill tok 0");
    CHECK(as_ffi_add_token(h, 0, 2, 1, 2, -1) == 1, "valid prefill tok 1");
    CHECK(as_ffi_add_token(h, 0, 3, 2, 2, -1) == 2, "valid prefill tok 2");
    CHECK(as_ffi_add_prefill_seq(h, 0, 2, 0, 3, 3) == 0, "valid pure prefill seq");
    CHECK(as_ffi_add_logits_row(h, 0, 2, 0, 1000, 0, 1, 2) == 0, "valid pure prefill logits");
    CHECK(as_ffi_launch(h, 0) == 0, "valid pure-prefill launch at offset 0 must succeed");
    CHECK(as_ffi_wait(h, 0) == 0, "valid pure-prefill wait must succeed");

    /* 4b. Accepted mixed decode + prefill launch (prefill starts at tok_off == num_decode_rows, first chunk) */
    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 4, 0, -1) == 0, "mixed dec tok");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 5) == 0, "mixed dec row");
    CHECK(as_ffi_add_token(h, 0, 2, 0, 1, -1) == 1, "mixed pref tok 0");
    CHECK(as_ffi_add_token(h, 0, 3, 1, 1, -1) == 2, "mixed pref tok 1");
    CHECK(as_ffi_add_prefill_seq(h, 0, 1, 1, 2, 2) == 0, "mixed pref seq");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 1, 4) == 0, "mixed dec logits");
    CHECK(as_ffi_add_logits_row(h, 0, 2, 0, 1000, 0, 1, 1) == 0, "mixed pref logits");
    CHECK(as_ffi_launch(h, 0) == 0, "valid mixed decode+prefill launch must succeed");
    CHECK(as_ffi_wait(h, 0) == 0, "valid mixed decode+prefill wait must succeed");

    /* 4c. Accepted chunked prefill continuation (kv_len > tok_len, base_pos = kv_len - tok_len) */
    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 4, 3, 1, -1) == 0, "chunked pref tok 0 at pos 3");
    CHECK(as_ffi_add_token(h, 0, 5, 4, 1, -1) == 1, "chunked pref tok 1 at pos 4");
    CHECK(as_ffi_add_prefill_seq(h, 0, 1, 0, 2, 5) == 0, "chunked pref seq kv_len=5 tok_len=2");
    CHECK(as_ffi_add_logits_row(h, 0, 1, 0, 1000, 0, 1, 4) == 0, "chunked pref logits");
    CHECK(as_ffi_launch(h, 0) == 0, "valid chunked prefill continuation must succeed");
    CHECK(as_ffi_wait(h, 0) == 0, "valid chunked prefill wait must succeed");

    /* 4d. Accepted 2-row batched decode launch with distinct seq slots, plus row-1 ownership mismatch rejection */
    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "batch dec tok 0 seq 0");
    CHECK(as_ffi_add_token(h, 0, 2, 3, 1, -1) == 1, "batch dec tok 1 seq 1");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "batch dec row 0 seq 0");
    CHECK(as_ffi_add_decode_row(h, 0, 1, 4) == 0, "batch dec row 1 seq 1");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 1, 0) == 0, "batch dec logits 0");
    CHECK(as_ffi_add_logits_row(h, 0, 1, 0, 1000, 0, 1, 3) == 0, "batch dec logits 1");
    CHECK(as_ffi_launch(h, 0) == 0, "valid 2-row batched decode launch must succeed");
    CHECK(as_ffi_wait(h, 0) == 0, "valid 2-row batched decode wait must succeed");

    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "bad batch dec tok 0 seq 0");
    CHECK(as_ffi_add_token(h, 0, 2, 3, 0, -1) == 1, "bad batch dec tok 1 seq 0 (mismatches row 1 seq 1)");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "bad batch dec row 0 seq 0");
    CHECK(as_ffi_add_decode_row(h, 0, 1, 4) == 0, "bad batch dec row 1 seq 1");
    CHECK(as_ffi_launch(h, 0) == -9, "row-1 decode ownership mismatch must fail -9");

    /* 4e. Orphan tokens rejected fail-closed (both with and without prefill seqs) */
    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "orphan-test dec tok");
    CHECK(as_ffi_add_token(h, 0, 2, 0, 1, -1) == 1, "orphan-test pref tok");
    CHECK(as_ffi_add_token(h, 0, 3, 7, 3, -1) == 2, "orphan uncovered tok (seq 3, pos 7)");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "orphan-test dec row");
    CHECK(as_ffi_add_prefill_seq(h, 0, 1, 1, 1, 1) == 0, "orphan-test pref seq");
    CHECK(as_ffi_launch(h, 0) == -10, "orphan token alongside prefill must fail -10");

    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "orphan-no-pref dec tok");
    CHECK(as_ffi_add_token(h, 0, 2, 1, 1, -1) == 1, "orphan-no-pref uncovered tok");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "orphan-no-pref dec row");
    CHECK(as_ffi_launch(h, 0) == -10, "orphan token with zero prefills must fail -10");

    /* 4f. Position-to-KV-length invariants for decode and prefill */
    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "dec pos mismatch tok");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 2) == 0, "dec kv_len=2 != pos+1");
    CHECK(as_ffi_launch(h, 0) == -9, "decode_kv_len != token_pos + 1 must fail -9");

    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 1, -1) == 0, "pref pos mismatch tok 0");
    CHECK(as_ffi_add_token(h, 0, 2, 5, 1, -1) == 1, "pref pos mismatch tok 1 (expected 1)");
    CHECK(as_ffi_add_prefill_seq(h, 0, 1, 0, 2, 2) == 0, "pref seq kv_len=2 tok_len=2");
    CHECK(as_ffi_launch(h, 0) == -10, "prefill non-contiguous token_pos must fail -10");

    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "add tok 0");
    CHECK(as_ffi_add_token(h, 0, 2, 1, 0, -1) == 1, "add tok 1");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "add dec 0");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 1, 1) == 0, "add overlapping prefill matching prefill_tok_sum");
    CHECK(as_ffi_launch(h, 0) == -10, "prefill_tok_off < num_decode_rows must fail -10");

    /* Decode token ownership mismatch */
    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 2, -1) == 0, "add tok seq 2");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "add dec seq 0");
    CHECK(as_ffi_launch(h, 0) == -9, "decode token_seq_slot != decode_seq_slot must fail -9");

    /* Overlapping prefill ranges whose lengths still sum to num_tokens */
    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "ov tok 0");
    CHECK(as_ffi_add_token(h, 0, 2, 1, 0, -1) == 1, "ov tok 1");
    CHECK(as_ffi_add_token(h, 0, 3, 2, 0, -1) == 2, "ov tok 2");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 2, 2) == 0, "ov prefill 0 [0..2)");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 1, 1, 2) == 0, "ov prefill 1 [1..2) overlaps tok 1, sum=3");
    CHECK(as_ffi_launch(h, 0) == -10, "overlapping prefill ranges must fail -10");

    /* Prefill token ownership mismatch */
    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 1, -1) == 0, "own tok 0");
    CHECK(as_ffi_add_token(h, 0, 2, 1, 2, -1) == 1, "own tok 1 (seq 2)");
    CHECK(as_ffi_add_prefill_seq(h, 0, 1, 0, 2, 2) == 0, "own prefill seq 1");
    CHECK(as_ffi_launch(h, 0) == -10, "prefill token_seq_slot mismatch must fail -10");

    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "add tok 0");
    CHECK(as_ffi_add_token(h, 0, 2, 1, 0, -1) == 1, "add tok 1");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 2, 1) == 0, "add kv_len < tok_len prefill");
    CHECK(as_ffi_launch(h, 0) == -10, "prefill_kv_len < prefill_tok_len must fail -10");

    /* Exact launch validation upper/lower boundary pins (max_pos, num_tokens, sample_temp/top_p) */
    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 2047, 0, -1) == 0, "dec max_pos-1 tok");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 2048) == 0, "dec kv_len==max_pos");
    CHECK(as_ffi_launch(h, 0) == 0 && as_ffi_wait(h, 0) == 0, "dec kv_len==max_pos must succeed");
    AsStepDesc* dm = as_engine_get_desc_buf((AsEngine*)(uintptr_t)h, 0);
    dm->token_pos[0] = 2047; dm->decode_kv_len[0] = 2049;
    CHECK(as_ffi_launch(h, 0) == -9, "dec kv_len==max_pos+1 must fail -9");
    dm->decode_kv_len[0] = 0; dm->token_pos[0] = -1;
    CHECK(as_ffi_launch(h, 0) == -8, "dec token_pos=-1 must fail -8");
    dm->token_pos[0] = 0; dm->decode_kv_len[0] = 0;
    CHECK(as_ffi_launch(h, 0) == -9, "dec kv_len=0 must fail -9");
    dm->decode_kv_len[0] = 1; dm->decode_seq_slot[0] = AS_MAX_BATCH; dm->token_seq_slot[0] = 0;
    CHECK(as_ffi_launch(h, 0) == -9, "dec seq_slot==AS_MAX_BATCH must fail -9");

    as_ffi_reset_step(h, 0, 0);
    CHECK(as_ffi_add_token(h, 0, 1, 2047, 0, -1) == 0, "pref max_pos-1 tok");
    CHECK(as_ffi_add_prefill_seq(h, 0, 0, 0, 1, 2048) == 0, "pref kv_len==max_pos");
    CHECK(as_ffi_launch(h, 0) == 0 && as_ffi_wait(h, 0) == 0, "pref kv_len==max_pos must succeed");
    dm = as_engine_get_desc_buf((AsEngine*)(uintptr_t)h, 0);
    dm->prefill_kv_len[0] = 2049;
    CHECK(as_ffi_launch(h, 0) == -10, "pref kv_len==max_pos+1 must fail -10");
    dm->prefill_kv_len[0] = 1; dm->prefill_seq_slot[0] = AS_MAX_BATCH;
    CHECK(as_ffi_launch(h, 0) == -10, "pref seq_slot==AS_MAX_BATCH must fail -10");
    dm->prefill_seq_slot[0] = 0; dm->prefill_tok_len[0] = 0;
    CHECK(as_ffi_launch(h, 0) == -10, "pref tok_len==0 must fail -10");
    dm->prefill_tok_len[0] = 1; dm->prefill_tok_off[0] = 1;
    CHECK(as_ffi_launch(h, 0) == -10, "pref tok_off==num_tokens must fail -10");
    dm->prefill_tok_off[0] = 0; dm->prefill_tok_len[0] = 2;
    CHECK(as_ffi_launch(h, 0) == -10, "pref tok_len > num_tokens-off must fail -10");

    as_ffi_reset_step(h, 0, 1);
    CHECK(as_ffi_add_token(h, 0, 1, 0, 0, -1) == 0, "add tok 0");
    CHECK(as_ffi_add_decode_row(h, 0, 0, 1) == 0, "add dec 0");
    CHECK(as_ffi_add_logits_row(h, 0, 0, 1000, 1000, 0, 1, 0) == 0, "add logits 0");
    AsStepDesc* d0 = as_engine_get_desc_buf((AsEngine*)(uintptr_t)h, 0);
    d0->logits_tok_idx[0] = 1;
    CHECK(as_ffi_launch(h, 0) == -11, "logits_tok_idx==num_tokens must fail -11");
    d0->logits_tok_idx[0] = 0;
    d0->sample_top_p[0] = 0.0f;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_top_p=0.0 must fail -11");
    d0->sample_top_p[0] = -0.1f;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_top_p<0 must fail -11");
    d0->sample_top_p[0] = 1.5f;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_top_p>1.0 must fail -11");
    d0->sample_top_p[0] = INFINITY;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_top_p=+Inf must fail -11");
    d0->sample_top_p[0] = NAN;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_top_p=NaN must fail -11");
    d0->sample_top_p[0] = 1.0f;
    d0->sample_temp[0] = -0.5f;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_temp<0 must fail -11");
    d0->sample_temp[0] = INFINITY;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_temp=+Inf must fail -11");
    d0->sample_temp[0] = NAN;
    CHECK(as_ffi_launch(h, 0) == -11, "sample_temp=NaN must fail -11");
    d0->sample_temp[0] = 0.0f;
    CHECK(as_ffi_launch(h, 0) == 0, "valid step must launch 0");
    CHECK(as_ffi_wait(h, 0) == 0, "valid step must wait 0");

    as_ffi_destroy(h);

    /* 5. Malformed config.json, geometry int32 overflow, 64-bit eos_token_id, rope_scaling, & safetensors regressions */
    {
        std::string m_mp0 = base + "/m_mp0";
        write_model(m_mp0, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":0})");
        CHECK(as_ffi_create(m_mp0.c_str(), 800, 64, 0) == 0, "max_position_embeddings=0 must fail");

        std::string m_eps0 = base + "/m_eps0";
        write_model(m_eps0, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rms_norm_eps":0.0})");
        CHECK(as_ffi_create(m_eps0.c_str(), 800, 64, 0) == 0, "rms_norm_eps=0 must fail");

        std::string m_eps_inf = base + "/m_eps_inf";
        write_model(m_eps_inf, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rms_norm_eps":1e300})");
        {
            uint64_t mc0 = mock_cuda_malloc_count();
            CHECK(as_ffi_create(m_eps_inf.c_str(), 800, 64, 0) == 0, "rms_norm_eps=1e300 (float inf) must fail");
            CHECK(mock_cuda_malloc_count() == mc0, "rms_norm_eps=1e300 must fail before GPU allocation");
        }

        std::string m_th0 = base + "/m_th0";
        write_model(m_th0, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rope_theta":0.0})");
        CHECK(as_ffi_create(m_th0.c_str(), 800, 64, 0) == 0, "rope_theta=0 must fail");

        std::string m_th_inf = base + "/m_th_inf";
        write_model(m_th_inf, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rope_theta":1e300})");
        {
            uint64_t mc0 = mock_cuda_malloc_count();
            CHECK(as_ffi_create(m_th_inf.c_str(), 800, 64, 0) == 0, "rope_theta=1e300 (float inf) must fail");
            CHECK(mock_cuda_malloc_count() == mc0, "rope_theta=1e300 must fail before GPU allocation");
        }

        std::string m_trunc = base + "/m_trunc";
        write_model(m_trunc, R"({"model_type":"llama","hidden_size":4294967424,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})");
        CHECK(as_ffi_create(m_trunc.c_str(), 800, 64, 0) == 0, "int32-truncated hidden_size must fail");

        /* Geometry int32 product overflow checks (Q*128+2*KV*128, gqa-8 boundary, 2*FFN, 2*H) must reject before GPU alloc */
        auto check_geom_overflow = [&](const std::string& name, const char* json_cfg, const char* msg) -> bool {
            std::string d = base + "/" + name;
            write_model(d, json_cfg);
            uint64_t mc0 = mock_cuda_malloc_count();
            if (as_ffi_create(d.c_str(), 800, 64, 0) != 0) {
                fprintf(stderr, "[FAIL] %s: expected create failure\n", msg);
                return false;
            }
            if (mock_cuda_malloc_count() != mc0) {
                fprintf(stderr, "[FAIL] %s: reached GPU allocation instead of early geometry guard\n", msg);
                return false;
            }
            return true;
        };
        CHECK(check_geom_overflow("m_qov1",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":16777217,"num_key_value_heads":16777217,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            "Q*128+2*KV*128 overflow (16777217)"), "Q*128+2*KV*128 overflow (16777217) must fail early");
        CHECK(check_geom_overflow("m_qov_gqa8",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":13600000,"num_key_value_heads":1700000,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            "Q*128+2*KV*128 gqa-8 boundary overflow"), "Q*128+2*KV*128 gqa-8 boundary must fail early");
        CHECK(check_geom_overflow("m_qov2",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":33554433,"num_key_value_heads":33554433,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            "Q*128 overflow (33554433)"), "Q*128 overflow (33554433) must fail early");
        CHECK(check_geom_overflow("m_ffnov",
            R"({"model_type":"llama","hidden_size":128,"intermediate_size":1073741952,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            "2*FFN overflow"), "2*FFN overflow must fail early");
        CHECK(check_geom_overflow("m_hov",
            R"({"model_type":"llama","hidden_size":1073741952,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})",
            "2*H overflow"), "2*H overflow must fail early");

        /* 64-bit eos_token_id validation (4294967297 and vocab_size boundary must be dropped) */
        std::string m_eos1 = base + "/m_eos1";
        write_model(m_eos1, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"eos_token_id":4294967297})");
        int64_t he1 = as_ffi_create(m_eos1.c_str(), 800, 64, 0);
        CHECK(he1 != 0, "eos=4294967297 model creates");
        CHECK(as_ffi_get_info(he1, 6) == 0, "scalar eos_token_id=4294967297 must be dropped (0 EOS ids, not 1)");
        as_ffi_destroy(he1);

        std::string m_eos_eq = base + "/m_eos_eq";
        write_model(m_eos_eq, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"eos_token_id":16})");
        int64_t he_eq = as_ffi_create(m_eos_eq.c_str(), 800, 64, 0);
        CHECK(he_eq != 0, "eos==vocab_size model creates");
        CHECK(as_ffi_get_info(he_eq, 6) == 0, "eos_token_id == vocab_size must be dropped");
        as_ffi_destroy(he_eq);

        std::string m_eos2 = base + "/m_eos2";
        write_model(m_eos2, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"eos_token_id":[-4294967295,2147483648,1000000000,3.5,16,15]})");
        int64_t he2 = as_ffi_create(m_eos2.c_str(), 800, 64, 0);
        CHECK(he2 != 0, "eos array model creates");
        CHECK(as_ffi_get_info(he2, 6) == 1 && as_ffi_get_info(he2, 7) == 15, "array eos keeps only valid in-range id 15");
        as_ffi_destroy(he2);

        std::string m_deep = base + "/m_deep";
        std::string deep(40000, '[');
        deep.append(40000, ']');
        write_model(m_deep, deep);
        CHECK(as_ffi_create(m_deep.c_str(), 800, 64, 0) == 0, "deep nested JSON must fail safely without stack overflow");

        std::string m_trail = base + "/m_trail";
        write_model(m_trail, ok_cfg + " trailing_garbage");
        CHECK(as_ffi_create(m_trail.c_str(), 800, 64, 0) == 0, "trailing JSON garbage must fail");

        /* Individual llama3 rope_scaling guards: one violated guard per model */
        std::string m_r1 = base + "/m_rope_f";
        write_model(m_r1, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rope_scaling":{"rope_type":"llama3","factor":0.0,"low_freq_factor":1.0,"high_freq_factor":4.0,"original_max_position_embeddings":8192}})");
        CHECK(as_ffi_create(m_r1.c_str(), 800, 64, 0) == 0, "rope_scaling factor<=0 must fail");

        std::string m_r2 = base + "/m_rope_lo";
        write_model(m_r2, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rope_scaling":{"rope_type":"llama3","factor":8.0,"low_freq_factor":0.0,"high_freq_factor":4.0,"original_max_position_embeddings":8192}})");
        CHECK(as_ffi_create(m_r2.c_str(), 800, 64, 0) == 0, "rope_scaling low_freq_factor<=0 must fail");

        std::string m_r3 = base + "/m_rope_hl";
        write_model(m_r3, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rope_scaling":{"rope_type":"llama3","factor":8.0,"low_freq_factor":4.0,"high_freq_factor":4.0,"original_max_position_embeddings":8192}})");
        CHECK(as_ffi_create(m_r3.c_str(), 800, 64, 0) == 0, "rope_scaling high<=low must fail");

        std::string m_r4 = base + "/m_rope_orig";
        write_model(m_r4, R"({"model_type":"llama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048,"rope_scaling":{"rope_type":"llama3","factor":8.0,"low_freq_factor":1.0,"high_freq_factor":4.0,"original_max_position_embeddings":0.0}})");
        CHECK(as_ffi_create(m_r4.c_str(), 800, 64, 0) == 0, "rope_scaling original_max_position_embeddings<=0 must fail");

        /* Individual safetensors metadata type checks */
        std::string m_st0 = base + "/m_st_nonobj";
        std::string e_nonobj = R"("unused_extra":123)";
        write_model(m_st0, ok_cfg, &e_nonobj);
        CHECK(as_ffi_create(m_st0.c_str(), 800, 64, 0) == 0, "non-object safetensors entry must fail");

        std::string m_st1 = base + "/m_st_dtype";
        std::string e_dtype = R"("unused_extra":{"dtype":123,"shape":[1],"data_offsets":[0,0]})";
        write_model(m_st1, ok_cfg, &e_dtype);
        CHECK(as_ffi_create(m_st1.c_str(), 800, 64, 0) == 0, "non-string safetensors dtype must fail");

        std::string m_st2 = base + "/m_st_shape";
        std::string e_shape = R"("unused_extra":{"dtype":"BF16","shape":"bad","data_offsets":[0,0]})";
        write_model(m_st2, ok_cfg, &e_shape);
        CHECK(as_ffi_create(m_st2.c_str(), 800, 64, 0) == 0, "non-array safetensors shape must fail");

        std::string m_st3 = base + "/m_st_off";
        std::string e_off = R"("unused_extra":{"dtype":"BF16","shape":[1],"data_offsets":42})";
        write_model(m_st3, ok_cfg, &e_off);
        CHECK(as_ffi_create(m_st3.c_str(), 800, 64, 0) == 0, "non-array safetensors data_offsets must fail");

        std::string m_u = base + "/m_u";
        write_model(m_u, R"({"model_type":"\u006c\u006cama","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":16,"max_position_embeddings":2048})");
        int64_t hu = as_ffi_create(m_u.c_str(), 800, 64, 0);
        CHECK(hu != 0, "valid \\uXXXX escape in config.json must decode");
        as_ffi_destroy(hu);
    }

    /* 6. Verbatim as_kernels.cuh::k_sample_rows & k_spec_verify_accept CPU coroutine verification */
    CHECK(as_test_verbatim_k_sample_rows() == 0, "verbatim k_sample_rows emulator tests failed");
    CHECK(as_test_verbatim_k_spec_verify() == 0, "verbatim k_spec_verify_accept emulator tests failed");

    /* 7. Wave 3 AlienFSM & Speculative Decode host/FFI hardening regressions */
    {
        /* 7a. as_fsm::parse_json float-cast-overflow bounds (1e30, -1e30, exact +/-2^63, 42.5) */
        {
            as_fsm::JVal jv;
            CHECK(as_fsm::parse_json(R"({"a":1e30,"b":-1e30,"c":9223372036854775808.0,"d":-9223372036854775808.0,"e":42.5})", jv, true),
                  "parse_json valid large/boundary floats must succeed without UB");
            CHECK(jv.find("a")->i == 0 && jv.find("b")->i == 0, "out-of-range floats must set v.i=0 without UB");
            CHECK(jv.find("c")->i == 0, "+2^63 double (>= INT64_MAX+1) must set v.i=0 without UB");
            CHECK(jv.find("d")->i == INT64_MIN, "-2^63 double (exact INT64_MIN) must convert exactly");
            CHECK(jv.find("e")->i == 42, "in-range float 42.5 must set v.i=42");
        }

        /* Build reusable byte-level tokenizer helper for AlienFSM tests (V=136: %8==0, %32!=0) */
        auto write_tok_json = [&](const std::string& path, bool include_eos, bool prepend_noise_keys) {
            int16_t u2b[512];
            as_fsm::VocabTrie::build_unicode_to_byte(u2b);
            int b2u[256];
            for (int i = 0; i < 256; ++i) b2u[i] = -1;
            for (int cp = 0; cp < 512; ++cp) if (u2b[cp] >= 0) b2u[u2b[cp]] = cp;
            std::string j = "{";
            if (prepend_noise_keys) {
                j += R"("added_tokens":[{"id":128,"content":"model"},{"id":129,"content":"vocab"}],"noise":["vocab",{"bad":0}],"meta":{"vocab":["not_obj"]},)";
            }
            j += R"("model":{"type":"BPE","note":["vocab",{"bad":1}],"alt":{"vocab":["not_obj"]},"vocab":{)";
            for (int b = 0; b < 128; ++b) {
                if (b) j += ",";
                std::string u8;
                as_fsm::JParser::append_utf8(u8, (uint32_t)b2u[b]);
                j += as_fsm::NfaBuilder::json_escape_str(u8) + ":" + std::to_string(b);
            }
            if (include_eos) {
                j += R"(,"<|endoftext|>":128,"</s>":129)";
            }
            j += "}}}";
            std::ofstream tf(path, std::ios::binary);
            tf.write(j.data(), (std::streamsize)j.size());
        };

        /* 7b. EOS tokens in model.vocab MUST NOT be allowed mid-JSON-string + added_tokens "model"/"vocab" noise */
        std::string m_fsm = base + "/m_fsm_eos";
        write_model_ex(m_fsm,
            R"({"model_type":"qwen3","hidden_size":128,"intermediate_size":128,"num_hidden_layers":1,"num_attention_heads":1,"num_key_value_heads":1,"head_dim":128,"vocab_size":136,"max_position_embeddings":2048,"eos_token_id":[128,129]})",
            1, 1, 1, true, 136);
        write_tok_json(m_fsm + "/tokenizer.json", true, true);
        uint64_t sync0 = mock_cuda_default_stream_sync_count();
        int64_t hf = as_ffi_create(m_fsm.c_str(), 800, 64, 0);
        CHECK(hf != 0, "FSM model create must succeed");
        CHECK(mock_cuda_default_stream_sync_count() > sync0, "FsmManager::init must synchronize stream 0");

        /* Schema with 1e30 const and 1e50 minLength must not trigger float-cast-overflow UB */
        int64_t sid_f1 = as_ffi_compile_fsm(hf, R"({"const":1e30})");
        CHECK(sid_f1 >= 0, "const 1e30 schema must compile cleanly without UB");
        as_ffi_fsm_release(hf, sid_f1);
        CHECK(as_ffi_compile_fsm(hf, R"({"type":"string","minLength":1e50})") < 0,
              "minLength 1e50 schema must fail closed without UB");

        uint64_t sync1 = mock_cuda_default_stream_sync_count();
        int64_t sid = as_ffi_compile_fsm(hf, R"({"type":"object","properties":{"name":{"type":"string"}},"required":["name"],"additionalProperties":false})");
        CHECK(sid >= 0, "object schema with added_tokens model/vocab noise must compile");
        CHECK(mock_cuda_default_stream_sync_count() > sync1, "FsmManager::get_or_compile must synchronize stream 0");

        int64_t st = as_ffi_fsm_start_state(hf, sid);
        CHECK(st >= 0, "start_state must be non-negative");
        const char* mid = "{\"name\":\"";
        for (const char* p = mid; *p; ++p) {
            st = as_ffi_fsm_advance_host(hf, sid, st, (unsigned char)*p);
            CHECK(st >= 0, "valid JSON prefix must advance cleanly");
        }
        CHECK(as_ffi_fsm_advance_host(hf, sid, st, 128) == AS_FSM_STATE_DEAD,
              "EOS token 128 in model.vocab must be DEAD inside JSON string");
        CHECK(as_ffi_fsm_advance_host(hf, sid, st, 129) == AS_FSM_STATE_DEAD,
              "EOS token 129 in model.vocab must be DEAD inside JSON string");
        /* Finish JSON object -> both EOS tokens must now transition to DONE (-2) */
        st = as_ffi_fsm_advance_host(hf, sid, st, (unsigned char)'"');
        st = as_ffi_fsm_advance_host(hf, sid, st, (unsigned char)'}');
        CHECK(st >= 0, "closing brace must reach valid accept state");
        CHECK(as_ffi_fsm_advance_host(hf, sid, st, 128) == AS_FSM_STATE_DONE, "EOS 128 at accept must reach DONE");
        CHECK(as_ffi_fsm_advance_host(hf, sid, st, 129) == AS_FSM_STATE_DONE, "EOS 129 at accept must reach DONE");
        /* Out-of-range states in as_ffi_fsm_advance_host: DONE stays DONE, invalid/OOB -> DEAD */
        CHECK(as_ffi_fsm_advance_host(hf, sid, AS_FSM_STATE_DONE, 65) == AS_FSM_STATE_DONE, "DONE must remain DONE");
        CHECK(as_ffi_fsm_advance_host(hf, sid, AS_FSM_STATE_DEAD, 65) == AS_FSM_STATE_DEAD, "DEAD must remain DEAD");
        CHECK(as_ffi_fsm_advance_host(hf, sid, -99, 65) == AS_FSM_STATE_DEAD, "negative OOB state must return DEAD");
        CHECK(as_ffi_fsm_advance_host(hf, sid, 999999, 65) == AS_FSM_STATE_DEAD, "high OOB state must return DEAD");
        /* Exact cur_state == num_states boundary must return DEAD without OOB read */
        {
            const int64_t nstates = ((AsEngine*)(uintptr_t)hf)->fsm.slots[sid].num_states;
            CHECK(nstates > 0, "compiled schema num_states must be positive");
            for (int tok = 0; tok < 16; ++tok) {
                CHECK(as_ffi_fsm_advance_host(hf, sid, nstates, tok) == AS_FSM_STATE_DEAD,
                      "cur_state == num_states boundary must return DEAD without OOB access");
            }
        }

        /* 7c. Stream-0 sync on LRU eviction (>64 schemas) + fail-closed when stream-0 sync fails */
        as_ffi_fsm_release(hf, sid);
        for (int k = 0; k < 64; ++k) {
            std::string sc = R"({"const":"v)" + std::to_string(k) + R"("})";
            int64_t ks = as_ffi_compile_fsm(hf, sc.c_str());
            CHECK(ks >= 0, "compile schema for LRU fill");
            as_ffi_fsm_release(hf, ks);
        }
        uint64_t sync_ev0 = mock_cuda_default_stream_sync_count();
        int64_t sid_ev = as_ffi_compile_fsm(hf, R"({"const":"trigger_evict"})");
        CHECK(sid_ev >= 0, "65th schema must evict LRU cleanly");
        /* Must sync BOTH evict_one_lru_locked and get_or_compile install (>= +2 syncs) */
        CHECK(mock_cuda_default_stream_sync_count() >= sync_ev0 + 2,
              "LRU eviction + install must both synchronize stream 0");

        /* Fail-closed when stream-0 sync fails during get_or_compile (countdown=2: 1=LRU evict, 2=install) */
        mock_cuda_fail_next_default_sync(2);
        CHECK(as_ffi_compile_fsm(hf, R"({"const":"fail_sync_schema"})") == -7,
              "get_or_compile must fail -7 cleanly when stream-0 sync fails");
        (void)cudaGetLastError();

        /* 7d. H2D -12 launch failure MUST NOT mutate eng->h_fsm_bound */
        AsEngine* engf = (AsEngine*)(uintptr_t)hf;
        as_ffi_reset_step(hf, 0, 1);
        CHECK(as_ffi_add_token(hf, 0, 1, 0, 0, -1) == 0, "fsm h2d tok");
        CHECK(as_ffi_add_decode_row(hf, 0, 0, 1) == 0, "fsm h2d dec");
        CHECK(as_ffi_add_logits_row(hf, 0, 0, 0, 1000, 0, 1, 0) == 0, "fsm h2d logits");
        CHECK(as_ffi_bind_fsm(hf, 0, 0, sid_ev, AS_FSM_INIT_START) == 0, "fsm h2d bind");
        CHECK(engf->h_fsm_bound[0] == 0, "h_fsm_bound[0] starts 0");
        mock_cuda_fail_next_memcpy_async(1);
        CHECK(as_ffi_launch(hf, 0) == -12, "injected H2D failure must return -12");
        CHECK(engf->h_fsm_bound[0] == 0 && engf->fsm_bound_count == 0,
              "H2D -12 failure must leave eng->h_fsm_bound untouched");
        (void)cudaGetLastError();
        /* Normal launch commits h_fsm_bound[0] == 1 */
        CHECK(as_ffi_launch(hf, 0) == 0 && as_ffi_wait(hf, 0) == 0, "subsequent valid FSM launch must succeed");
        CHECK(engf->h_fsm_bound[0] == 1 && engf->fsm_bound_count == 1, "valid FSM launch must commit h_fsm_bound");

        /* 7e. Speculative launch validation: INT32_MAX token_pos overflow + 1e-5f temp threshold parity */
        as_ffi_reset_step(hf, 0, 0);
        CHECK(as_ffi_bind_fsm(hf, 0, 0, -1, -1) == 0, "unbind fsm slot 0");
        AsStepDesc* sd = as_engine_get_desc_buf(engf, 0);
        sd->spec_k = 1; sd->num_tokens = 2; sd->num_logits_rows = 2;
        sd->num_decode_rows = 0; sd->num_prefill_seqs = 1;
        sd->prefill_seq_slot[0] = 0; sd->prefill_tok_off[0] = 0;
        sd->prefill_tok_len[0] = 2; sd->prefill_kv_len[0] = 2;
        sd->token_seq_slot[0] = 0; sd->token_seq_slot[1] = 0;
        sd->logits_tok_idx[0] = 0; sd->logits_tok_idx[1] = 1;
        sd->token_prev_out[0] = -1; sd->token_prev_out[1] = -1;
        sd->token_ids[0] = 1; sd->token_ids[1] = 2;
        sd->spec_draft_tokens[0] = 2; sd->spec_draft_probs[0] = 1.0f;
        sd->sample_temp[0] = 0.0f; sd->sample_temp[1] = 0.0f;
        sd->sample_top_p[0] = 1.0f; sd->sample_top_p[1] = 1.0f;
        /* INT32_MAX + 1 signed overflow guard */
        sd->token_pos[0] = INT32_MAX; sd->token_pos[1] = INT32_MIN;
        CHECK(as_engine_launch_step(engf, 0) == -6, "spec_k token_pos[0]=INT32_MAX must fail -6 without signed overflow UB");
        /* Greedy temp threshold parity: 5e-6f and exact 1e-5f (<=1e-5f) allow top_k/top_p; 2e-5f (>1e-5f) rejects -6 */
        sd->token_pos[0] = 0; sd->token_pos[1] = 1;
        sd->sample_temp[0] = 5e-6f; sd->sample_temp[1] = 5e-6f;
        sd->sample_top_k[0] = 4; sd->sample_top_p[0] = 0.5f;
        CHECK(as_engine_launch_step(engf, 0) == 0, "spec_k temp=5e-6f (greedy <=1e-5f) with top_k/top_p must be accepted");
        sd->sample_temp[0] = 1e-5f; sd->sample_temp[1] = 1e-5f;
        CHECK(as_engine_launch_step(engf, 0) == 0, "spec_k exact temp=1e-5f (greedy <=1e-5f) with top_k/top_p must be accepted");
        sd->sample_temp[0] = 2e-5f;
        CHECK(as_engine_launch_step(engf, 0) == -6, "spec_k temp=2e-5f (>1e-5f) with top_k/top_p must fail -6");
        as_ffi_fsm_release(hf, sid_ev);
        as_ffi_destroy(hf);

        /* 7f. Partial-vocab dead-state compaction + non-key "vocab" rejection + init default-sync fail-closed */
        {
            std::string d_part = base + "/m_fsm_part";
            mkdir(d_part.c_str(), 0755);
            /* Vocab missing 'b': schema {"anyOf":[{"const":"a"},{"const":"xb"}]} has a non-token-live state! */
            std::string j = R"({"model":{"type":"BPE","vocab":{"\"":0,"a":1,"x":2)";
            for (int k = 0; k < 105; ++k) j += ",\"z" + std::to_string(k) + "\":" + std::to_string(3 + k);
            j += "}}}";
            {
                std::ofstream pf(d_part + "/tokenizer.json", std::ios::binary);
                pf.write(j.data(), (std::streamsize)j.size());
            }
            as_fsm::FsmManager fm;
            int32_t eos1[1] = {120};
            /* Verify init fails closed cleanly when stream-0 sync fails */
            mock_cuda_fail_next_default_sync(1);
            CHECK(!fm.init(d_part, 136, eos1, 1) && fm.d_tables == nullptr,
                  "FsmManager::init must fail closed and free d_tables on stream-0 sync error");
            (void)cudaGetLastError();

            CHECK(fm.init(d_part, 136, eos1, 1), "partial-vocab FsmManager::init must succeed");
            int32_t psid = fm.get_or_compile(R"({"anyOf":[{"const":"a"},{"const":"xb"}]})", true);
            CHECK(psid >= 0, "partial-vocab schema must compile");
            const auto& cs = fm.slots[psid];
            CHECK(cs.num_states == 5, "dead non-token-live state must be compacted out (5 live states, not 6)");
            /* GPU table descriptor must carry compacted num_states (5, not uncompacted 6) */
            AsFsmGpuTable hgt{};
            CHECK(cudaMemcpy(&hgt, fm.d_tables + psid, sizeof(AsFsmGpuTable), cudaMemcpyDeviceToHost) == cudaSuccess,
                  "copy GPU table descriptor");
            CHECK(hgt.num_states == cs.num_states && hgt.num_states == 5,
                  "GPU table num_states must equal compacted live_S (5), not uncompacted S (6)");
            CHECK(hgt.start_state == cs.start_state && hgt.mask_words == cs.mask_words &&
                  hgt.bitmask == cs.d_bitmask && hgt.next_state == cs.d_next_state,
                  "GPU table metadata and pointers must match compacted slot");
            /* Compacted GPU byte accounting: slot gpu_bytes, total_gpu_bytes, and post-eviction zeroing */
            const size_t want_live_bytes =
                (size_t)cs.num_states * ((size_t)cs.mask_words * sizeof(uint32_t) + (size_t)136 * sizeof(int16_t));
            CHECK(cs.gpu_bytes == want_live_bytes,
                  "cs.gpu_bytes must equal compacted live_bytes (not uncompacted need_bytes)");
            size_t sum_valid_bytes = 0;
            for (int i = 0; i < AS_FSM_MAX_SCHEMAS; ++i) {
                if (fm.slots[i].valid) sum_valid_bytes += fm.slots[i].gpu_bytes;
            }
            CHECK(fm.total_gpu_bytes == sum_valid_bytes && fm.total_gpu_bytes == want_live_bytes,
                  "total_gpu_bytes must equal sum of valid slots' compacted live_bytes");
            std::vector<uint32_t> hbm((size_t)cs.num_states * cs.mask_words);
            CHECK(cudaMemcpy(hbm.data(), cs.d_bitmask, hbm.size() * sizeof(uint32_t), cudaMemcpyDeviceToHost) == cudaSuccess,
                  "copy compacted bitmask");
            for (int32_t s = 0; s < cs.num_states; ++s) {
                int valid = 0;
                for (int32_t t = 0; t < 136; ++t) {
                    bool bit = ((hbm[(size_t)s * cs.mask_words + (t >> 5)] >> (t & 31)) & 1u) != 0;
                    int16_t ns = cs.h_next_state[(size_t)s * 136 + t];
                    CHECK(bit == (ns != AS_FSM_STATE_DEAD), "compacted bitmask/next_state exact bijection");
                    if (bit) valid++;
                }
                for (int32_t t = 136; t < cs.mask_words * 32; ++t) {
                    CHECK((((hbm[(size_t)s * cs.mask_words + (t >> 5)] >> (t & 31)) & 1u) == 0),
                          "non-multiple-of-32 tail padding bits must be zero");
                }
                CHECK(valid > 0, "every compacted state in [0..num_states) must have >= 1 allowed token");
            }
            fm.release_ref(psid);
            CHECK(fm.evict_one_lru_locked() == psid, "evicting sole compacted schema must reclaim its slot");
            CHECK(fm.total_gpu_bytes == 0,
                  "total_gpu_bytes must return to exact 0 after evicting compacted schema (no underflow/drift)");

            /* Eviction budget check must use compacted live_bytes (not uncompacted need_bytes) */
            {
                int32_t sid_pin = fm.get_or_compile(R"({"const":"a"})", true);
                CHECK(sid_pin >= 0, "compile pinned schema for budget boundary check");
                size_t real_pin_bytes = fm.total_gpu_bytes;
                fm.total_gpu_bytes = AS_FSM_MAX_CACHE_BYTES - want_live_bytes;
                int32_t psid2 = fm.get_or_compile(R"({"anyOf":[{"const":"a"},{"const":"xb"}]})", true);
                CHECK(psid2 >= 0,
                      "schema whose compacted live_bytes fits AS_FSM_MAX_CACHE_BYTES must compile without false eviction");
                CHECK(fm.total_gpu_bytes == AS_FSM_MAX_CACHE_BYTES && fm.slots[sid_pin].valid,
                      "budget boundary install must advance total_gpu_bytes by live_bytes and preserve pinned schema");
                fm.total_gpu_bytes = real_pin_bytes + fm.slots[psid2].gpu_bytes;
                fm.release_ref(psid2);
                fm.release_ref(sid_pin);
            }
            fm.destroy();

            /* Tokenizer with only string value "vocab" (not key `"vocab": {`) must be rejected */
            std::string d_nov = base + "/m_fsm_novocab";
            mkdir(d_nov.c_str(), 0755);
            {
                std::ofstream nf(d_nov + "/tokenizer.json", std::ios::binary);
                std::string s = R"({"added_tokens":[{"content":"vocab"},{"id":1}]})";
                nf.write(s.data(), (std::streamsize)s.size());
            }
            as_fsm::VocabTrie vt;
            CHECK(!vt.load_from_tokenizer_json(d_nov, 136, eos1, 1),
                  "tokenizer.json with string value \"vocab\" (no key : {) must fail cleanly");

            /* Pretty-printed Hugging Face tokenizer.json (whitespace & newlines after ':') must load */
            std::string d_pp = base + "/m_fsm_pretty";
            mkdir(d_pp.c_str(), 0755);
            {
                std::string jp = "{\n  \"version\": \"1.0\",\n  \"added_tokens\": [\n"
                                 "    {\"id\": 128, \"content\": \"model\"},\n"
                                 "    {\"id\": 129, \"content\": \"vocab\"}\n  ],\n"
                                 "  \"model\": {\n    \"type\": \"BPE\",\n    \"vocab\": {\n"
                                 "      \"\\\"\": 0,\n      \"a\": 1";
                for (int k = 0; k < 105; ++k) {
                    jp += ",\n      \"t" + std::to_string(k) + "\": " + std::to_string(2 + k);
                }
                jp += "\n    }\n  }\n}\n";
                std::ofstream pf(d_pp + "/tokenizer.json", std::ios::binary);
                pf.write(jp.data(), (std::streamsize)jp.size());
            }
            as_fsm::VocabTrie vt_pp;
            CHECK(vt_pp.load_from_tokenizer_json(d_pp, 136, eos1, 1),
                  "pretty-printed HF tokenizer.json with whitespace after ':' must load");

            /* Tokenizer with whitespace BEFORE ':' around "model" and "vocab" keys must also load */
            std::string d_pre = base + "/m_fsm_ws_pre";
            mkdir(d_pre.c_str(), 0755);
            {
                std::string jpre = "{\"model\" \t\n:{\"type\":\"BPE\",\"vocab\" \r\n:{\"\\\"\":0,\"a\":1";
                for (int k = 0; k < 105; ++k) {
                    jpre += ",\"p" + std::to_string(k) + "\":" + std::to_string(2 + k);
                }
                jpre += "}}}";
                std::ofstream pf(d_pre + "/tokenizer.json", std::ios::binary);
                pf.write(jpre.data(), (std::streamsize)jpre.size());
            }
            as_fsm::VocabTrie vt_pre;
            CHECK(vt_pre.load_from_tokenizer_json(d_pre, 136, eos1, 1),
                  "tokenizer.json with whitespace before ':' must load");
        }
    }

    return 0;
}

int main(int argc, char** argv) {
    bool own_dir = false;
    std::string base;
    if (argc > 1 && argv[1][0] != '\0') {
        base = argv[1];
        mkdir(base.c_str(), 0755);
    } else {
        const char* tbase = std::getenv("TMPDIR");
        if (!tbase || !tbase[0]) tbase = "/tmp";
        std::string tmpl = std::string(tbase) + "/as_host_test_XXXXXX";
        std::vector<char> buf(tmpl.begin(), tmpl.end());
        buf.push_back('\0');
        char* made = mkdtemp(buf.data());
        if (!made) {
            perror("mkdtemp");
            return 1;
        }
        base = made;
        own_dir = true;
    }

    int rc = run_all_tests(base);
    if (own_dir) rm_rf(base);
    if (rc == 0) {
        printf("[PASS] alien_serve_host_test: all host validation, FFI 64-bit bounds, slot_bad (-16), JSON/safetensors, geometry/EOS, and verbatim k_sample_rows checks passed!\n");
    }
    return rc;
}
