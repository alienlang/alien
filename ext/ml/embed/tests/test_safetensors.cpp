// Host-side standalone regression test for ext/ml/embed/ae_safetensors.cuh.
// Uses committed host CUDA stubs (tests/cuda_stubs/) and always-on AE_CHECK macros
// that never compile away under -DNDEBUG.
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include <string>
#include <vector>

#include "ae_safetensors.cuh"

static void rm_rf(const std::string &path) {
    struct stat st;
    if (lstat(path.c_str(), &st) != 0) return;
    if (S_ISDIR(st.st_mode)) {
        DIR *d = opendir(path.c_str());
        if (d) {
            struct dirent *ent;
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

static std::string g_owned_tmp_dir;

static void cleanup_owned_tmp_dir() {
    if (!g_owned_tmp_dir.empty()) {
        std::string p = g_owned_tmp_dir;
        g_owned_tmp_dir.clear();
        rm_rf(p);
    }
}

struct TempDirGuard {
    std::string path;
    bool owned = false;
    ~TempDirGuard() {
        if (owned && !path.empty()) {
            g_owned_tmp_dir.clear();
            rm_rf(path);
        }
    }
};

#define AE_CHECK(cond)                                                               \
    do {                                                                             \
        if (!(cond)) {                                                               \
            fprintf(stderr, "AE_CHECK FAILED at %s:%d: %s\n", __FILE__, __LINE__,    \
                    #cond);                                                          \
            exit(1);                                                                 \
        }                                                                            \
    } while (0)

static void write_file(const std::string &path, const void *buf, size_t n) {
    FILE *f = fopen(path.c_str(), "wb");
    AE_CHECK(f != nullptr);
    if (n > 0) AE_CHECK(fwrite(buf, 1, n, f) == n);
    fclose(f);
}

static void write_st(const std::string &path, const std::string &hdr,
                     const std::vector<uint8_t> &data) {
    FILE *f = fopen(path.c_str(), "wb");
    AE_CHECK(f != nullptr);
    uint64_t hlen = hdr.size();
    AE_CHECK(fwrite(&hlen, 8, 1, f) == 1);
    AE_CHECK(fwrite(hdr.data(), 1, hdr.size(), f) == hdr.size());
    if (!data.empty()) AE_CHECK(fwrite(data.data(), 1, data.size(), f) == data.size());
    fclose(f);
}

int main(int argc, char **argv) {
    TempDirGuard dir_guard;
    std::string dir;
    if (argc > 1) {
        dir = argv[1];
        mkdir(dir.c_str(), 0755);
    } else {
        const char *tmp = getenv("TMPDIR");
        std::string tmpl = std::string(tmp && tmp[0] ? tmp : "/tmp") + "/ae_st_test_XXXXXX";
        std::vector<char> buf(tmpl.begin(), tmpl.end());
        buf.push_back('\0');
        char *made = mkdtemp(buf.data());
        AE_CHECK(made != nullptr);
        dir = made;
        g_owned_tmp_dir = dir;
        atexit(cleanup_owned_tmp_dir);
        dir_guard.path = dir;
        dir_guard.owned = true;
    }

    // 1. Valid single-file safetensors (BF16) loads cleanly
    {
        std::string d_ok = dir + "/ok";
        mkdir(d_ok.c_str(), 0755);
        std::vector<uint8_t> data = {0x00, 0x3f, 0x80, 0x3f};
        write_st(d_ok + "/model.safetensors",
                 "{\"__metadata__\":{\"a\":[1,2]},\"w\":{\"dtype\":\"BF16\",\"shape\":[2],\"data_offsets\":[0,4]}}",
                 data);
        AeStArchive ar;
        std::string emsg;
        AE_CHECK(ae_st_open_dir(ar, d_ok.c_str(), emsg) == AE_OK);
        uint16_t dst[2] = {0, 0};
        AE_CHECK(ae_st_upload_bf16(ar, "w", dst, 2, emsg) == AE_OK);
        AE_CHECK(dst[0] == 0x3f00u && dst[1] == 0x3f80u);
    }

    // 2. Unaligned F32 and F16 tensor offsets (odd header length -> 1-byte misaligned!)
    // Must pass with ZERO UBSan misaligned-load diagnostics!
    {
        std::string d_ua = dir + "/unaligned";
        mkdir(d_ua.c_str(), 0755);
        float fvals[2] = {1.0f, -2.5f};
        uint16_t hvals[2] = {0x3c00u /* 1.0 */, 0xc000u /* -2.0 */};
        std::vector<uint8_t> data(14, 0);
        memcpy(data.data() + 0, fvals, 8);
        memcpy(data.data() + 8, hvals, 4);
        memcpy(data.data() + 12, hvals, 2);
        // Header length is odd (padded with spaces if needed) so data_start = 8 + hdr_len is odd!
        std::string hdr =
            "{\"f\":{\"dtype\":\"F32\",\"shape\":[2],\"data_offsets\":[0,8]},"
            "\"h\":{\"dtype\":\"F16\",\"shape\":[2],\"data_offsets\":[8,12]},"
            "\"h1\":{\"dtype\":\"F16\",\"shape\":[1],\"data_offsets\":[12,14]}}";
        if ((hdr.size() % 2u) == 0u) hdr.push_back(' ');
        AE_CHECK((hdr.size() % 2u) == 1u);
        write_st(d_ua + "/model.safetensors", hdr, data);
        AeStArchive ar;
        std::string emsg;
        AE_CHECK(ae_st_open_dir(ar, d_ua.c_str(), emsg) == AE_OK);
        uint16_t df[2] = {0, 0}, dh[2] = {0, 0}, dh1 = 0;
        AE_CHECK(ae_st_upload_bf16(ar, "f", df, 2, emsg) == AE_OK);
        AE_CHECK(df[0] == 0x3f80u && df[1] == 0xc020u);
        AE_CHECK(ae_st_upload_bf16(ar, "h", dh, 2, emsg) == AE_OK);
        AE_CHECK(dh[0] == 0x3f80u && dh[1] == 0xc000u);
        AE_CHECK(ae_st_upload_bf16(ar, "h1", &dh1, 1, emsg) == AE_OK);
        AE_CHECK(dh1 == 0x3f80u);
        // Byte-length mismatch MUST populate err_msg (not leave it empty/stale)
        emsg.clear();
        AE_CHECK(ae_st_upload_bf16(ar, "f", df, 1, emsg) == AE_ERR_SCHEMA_MISMATCH);
        AE_CHECK(!emsg.empty());
    }

    // 3. Valid multi-shard index.json + metadata before weight_map + decoy "weight_map" inside metadata
    {
        std::string d_sh = dir + "/shards";
        mkdir(d_sh.c_str(), 0755);
        write_st(d_sh + "/s1.safetensors",
                 "{\"w1\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
                 {0x80, 0x3f});
        write_st(d_sh + "/s2.safetensors",
                 "{\"w2\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
                 {0x00, 0x40});
        const char *idx =
            "{\"metadata\":{\"note\":\"decoy \\\"weight_map\\\" {\\\"x\\\":\\\"bad.st\\\"}\"},"
            "\"weight_map\":{\"w1\":\"s1.safetensors\",\"w2\":\"s2.safetensors\"},"
            "\"extra\":1}";
        write_file(d_sh + "/model.safetensors.index.json", idx, strlen(idx));
        AeStArchive ar;
        std::string emsg;
        AE_CHECK(ae_st_open_dir(ar, d_sh.c_str(), emsg) == AE_OK);
        uint16_t d1 = 0, d2 = 0;
        AE_CHECK(ae_st_upload_bf16(ar, "w1", &d1, 1, emsg) == AE_OK);
        AE_CHECK(ae_st_upload_bf16(ar, "w2", &d2, 1, emsg) == AE_OK);
        AE_CHECK(d1 == 0x3f80u && d2 == 0x4000u);
    }

    // 4. Shape overflow (2-dim and 3-dim), zero-dim (must NOT SIGFPE!), and expected_numel > UINT64_MAX/4 cap
    {
        std::string p = dir + "/overflow.safetensors";
        write_st(p,
                 "{\"ov2\":{\"dtype\":\"BF16\",\"shape\":[2,9223372036854775809],\"data_offsets\":[0,4]},"
                 "\"ov3\":{\"dtype\":\"BF16\",\"shape\":[4294967296,4294967296,2],\"data_offsets\":[0,4]},"
                 "\"z0\":{\"dtype\":\"BF16\",\"shape\":[0,5],\"data_offsets\":[0,0]},"
                 "\"z0_f32\":{\"dtype\":\"F32\",\"shape\":[0,5],\"data_offsets\":[0,0]},"
                 "\"huge\":{\"dtype\":\"F32\",\"shape\":[4611686018427387905],\"data_offsets\":[0,4]},"
                 "\"badlen_bf16\":{\"dtype\":\"BF16\",\"shape\":[2],\"data_offsets\":[0,2]},"
                 "\"badlen_f32\":{\"dtype\":\"F32\",\"shape\":[1],\"data_offsets\":[0,2]},"
                 "\"badlen_f16\":{\"dtype\":\"F16\",\"shape\":[2],\"data_offsets\":[0,2]}}",
                 {0, 0, 0, 0});
        AeStArchive ar;
        std::string emsg;
        AE_CHECK(ae_st_add_shard(ar, p, emsg) == AE_OK);
        uint16_t dst[2] = {0, 0};
        AE_CHECK(ae_st_upload_bf16(ar, "ov2", dst, 2, emsg) == AE_ERR_SCHEMA_MISMATCH);
        AE_CHECK(ae_st_upload_bf16(ar, "ov3", dst, 0, emsg) == AE_ERR_SCHEMA_MISMATCH);
        // Zero-dim shape [0, 5] with nullptr dst: pins `d != 0u` and `expected_numel > 0u`
        AE_CHECK(ae_st_upload_bf16(ar, "z0", nullptr, 0, emsg) == AE_OK);
        AE_CHECK(ae_st_upload_bf16(ar, "z0_f32", nullptr, 0, emsg) == AE_OK);
        // expected_numel == numel == UINT64_MAX/4 + 1 with F32 (4 * expected_numel wraps to 4 == byte_len!):
        // pins `expected_numel > UINT64_MAX / 4u` and `||` directly!
        AE_CHECK(ae_st_upload_bf16(ar, "huge", dst, 4611686018427387905ULL, emsg) == AE_ERR_SCHEMA_MISMATCH);
        // Byte-len mismatch sets non-empty err_msg for all 3 dtypes
        for (const char *tn : {"badlen_bf16", "badlen_f32", "badlen_f16"}) {
            emsg.clear();
            uint64_t exp_n = (strcmp(tn, "badlen_f32") == 0) ? 1u : 2u;
            AE_CHECK(ae_st_upload_bf16(ar, tn, dst, exp_n, emsg) == AE_ERR_SCHEMA_MISMATCH);
            AE_CHECK(!emsg.empty());
        }
    }

    // 5. Path traversal, slash, backslash, and raw NUL checks with real existing target files
    {
        std::string d_tr = dir + "/trav";
        std::string d_sub = d_tr + "/sub";
        mkdir(d_tr.c_str(), 0755);
        mkdir(d_sub.c_str(), 0755);
        // Create EVERY target file on disk so open() would SUCCEED if any check were mutated away!
        write_st(dir + "/outside.safetensors",
                 "{\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}", {0, 0});
        write_st(d_sub + "/a.safetensors",
                 "{\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}", {0, 0});
        write_st(d_tr + "/real.safetensors",
                 "{\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}", {0, 0});
        write_st(d_tr + "/a\\b.safetensors",
                 "{\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}", {0, 0});
        write_st(d_tr + "/a..b.safetensors",
                 "{\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}", {0, 0});

        // Direct unit pins on ae_st_safe_shard_name
        AE_CHECK(!ae_st_safe_shard_name(""));
        AE_CHECK(!ae_st_safe_shard_name("."));
        AE_CHECK(!ae_st_safe_shard_name(".."));
        AE_CHECK(!ae_st_safe_shard_name("a/b"));
        AE_CHECK(!ae_st_safe_shard_name("a\\b"));
        AE_CHECK(!ae_st_safe_shard_name(std::string("a\0b", 3)));
        AE_CHECK(!ae_st_safe_shard_name("a..b"));
        AE_CHECK(ae_st_safe_shard_name("model-00001-of-00002.safetensors"));

        const char *bad_names[] = {
            "../outside.safetensors",
            "sub/a.safetensors",
            "sub\\/a.safetensors",
            "a\\\\b.safetensors",
            "a..b.safetensors",
            ".",
            "..",
            "",
            "/etc/passwd",
        };
        for (const char *bn : bad_names) {
            std::string idx = std::string("{\"weight_map\":{\"w\":\"") + bn + "\"}}";
            write_file(d_tr + "/model.safetensors.index.json", idx.data(), idx.size());
            AeStArchive ar;
            std::string emsg;
            AE_CHECK(ae_st_open_dir(ar, d_tr.c_str(), emsg) == AE_ERR_CHECKPOINT_IO);
        }
        // Raw NUL byte inside shard filename where prefix "real.safetensors" EXISTS on disk!
        std::string nul_idx = "{\"weight_map\":{\"w\":\"real.safetensors";
        nul_idx.push_back('\0');
        nul_idx += "extra\"}}";
        write_file(d_tr + "/model.safetensors.index.json", nul_idx.data(), nul_idx.size());
        AeStArchive ar;
        std::string emsg;
        AE_CHECK(ae_st_open_dir(ar, d_tr.c_str(), emsg) == AE_ERR_CHECKPOINT_IO);
    }

    // 6. Malformed index.json cases (separator, object, and trailing-garbage checks)
    {
        std::string d_mal = dir + "/mal";
        mkdir(d_mal.c_str(), 0755);
        write_st(d_mal + "/a.safetensors",
                 "{\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}", {0, 0});
        const char *mal_cases[] = {
            "{\"weight_map\":{\"w\":\"a.safetensors\", GARBAGE}}",
            "{\"weight_map\":{\"w\" \"a.safetensors\"}}",
            "{\"weight_map\":{\"w\":123}}",
            "{\"weight_map\":{}}",
            "{\"weight_map\":{\"w\":\"a.safetensors\" ",
            "{\"weight_map\":{\"w\":\"a.safetensors\",",
            "{\"weight_map\":{\"w\":\"a.safetensors\"},",
            "{\"weight_map\":{\"w\":\"a.safetensors\" X}}",
            "{\"weight_map\":{\"w\":\"a.safetensors\"X}",
            "{\"weight_map\":{\"w\":\"a.safetensors\"}X",
            "{\"weight_map\":{\"w1\":\"a.safetensors\" \"w2\":\"a.safetensors\"}}",
            "{\"weight_map\":5,\"other\":{\"w\":\"a.safetensors\"}}",
            "{\"weight_map\":{\"w\":\"a.safetensors\"},\"weight_map\":{\"w2\":\"a.safetensors\"}}",
            "{\"weight_map\":{\"w\":\"a.safetensors\"}} TRAILING",
            "{\"metadata\":{\"weight_map\":{\"w\":\"a.safetensors\"}}}",
            "[]",
            "   ",
            "{}",
            "{123}",
            "{\"a\"}",
            "{\"weight_map\":",
            "{\"weight_map\":{\"w\":\"a.safetensors\"}",
            "{\"weight_map\":{\"w\":\"a.safetensors\"} \"extra\":1}",
            "{\"metadata\":[1,",
        };
        for (const char *mc : mal_cases) {
            write_file(d_mal + "/model.safetensors.index.json", mc, strlen(mc));
            AeStArchive ar;
            std::string emsg;
            AE_CHECK(ae_st_open_dir(ar, d_mal.c_str(), emsg) == AE_ERR_CHECKPOINT_IO);
        }
    }

    // 7. JSON nesting cap: depth 65 accepted, depth 66 rejected, 100k rejected without stack overflow
    {
        std::string p_ok = dir + "/nest_ok.safetensors";
        std::string hdr_ok = "{\"__metadata__\":" + std::string(65, '[') + std::string(65, ']') +
                             ",\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}";
        write_st(p_ok, hdr_ok, {0, 0});
        AeStArchive ar_ok;
        std::string emsg;
        AE_CHECK(ae_st_add_shard(ar_ok, p_ok, emsg) == AE_OK);

        std::string p_hi = dir + "/nest_66.safetensors";
        std::string hdr_hi = "{\"__metadata__\":" + std::string(66, '[') + std::string(66, ']') + "}";
        write_st(p_hi, hdr_hi, {});
        AeStArchive ar_hi;
        AE_CHECK(ae_st_add_shard(ar_hi, p_hi, emsg) == AE_ERR_CHECKPOINT_IO);

        // Nested object depth 64 (+ scalar leaf = depth 65) accepted, depth 66 rejected + malformed inner values
        std::string p_obj_ok = dir + "/nest_obj_64.safetensors";
        std::string o64_open, o64_close;
        for (int k = 0; k < 64; ++k) { o64_open += "{\"a\":"; o64_close += "}"; }
        write_st(p_obj_ok, "{\"__metadata__\":" + o64_open + "1" + o64_close +
                 ",\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}", {0, 0});
        AeStArchive ar_obj_ok;
        AE_CHECK(ae_st_add_shard(ar_obj_ok, p_obj_ok, emsg) == AE_OK);

        std::string p_obj = dir + "/nest_obj_66.safetensors";
        std::string o_open, o_close;
        for (int k = 0; k < 66; ++k) { o_open += "{\"a\":"; o_close += "}"; }
        write_st(p_obj, "{\"__metadata__\":" + o_open + "1" + o_close + "}", {});
        AeStArchive ar_obj;
        AE_CHECK(ae_st_add_shard(ar_obj, p_obj, emsg) == AE_ERR_CHECKPOINT_IO);

        std::string p_deep = dir + "/nest_100k.safetensors";
        std::string hdr_deep = "{\"__metadata__\":" + std::string(100000, '[') + std::string(100000, ']') + "}";
        write_st(p_deep, hdr_deep, {});
        AeStArchive ar_deep;
        AE_CHECK(ae_st_add_shard(ar_deep, p_deep, emsg) == AE_ERR_CHECKPOINT_IO);

        // Nested empty object and empty array in __metadata__ must be accepted
        std::string p_empty_obj = dir + "/empty_meta_obj.safetensors";
        write_st(p_empty_obj,
                 "{\"__metadata__\":{\"a\":{},\"b\":[]},\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
                 {0, 0});
        AeStArchive ar_empty_obj;
        AE_CHECK(ae_st_add_shard(ar_empty_obj, p_empty_obj, emsg) == AE_OK);

        // Missing colon, comma, closing delimiter, or truncated __metadata__ must be rejected
        const char *bad_meta_hdrs[] = {
            "{\"__metadata__\":{\"a\" 1},\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":{\"a\":1 \"b\":2},\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":{\"a\":1 X,\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":{,\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":{\"a\",\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":[1 X,\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":[1 2],\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":{\"a\":[1,2},\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":[[1,2},\"w\":{\"dtype\":\"BF16\",\"shape\":[1],\"data_offsets\":[0,2]}}",
            "{\"__metadata__\":",
            "{\"__metadata__\":{",
            "{\"__metadata__\":[",
        };
        int bm_idx = 0;
        for (const char *bh : bad_meta_hdrs) {
            std::string p_bm = dir + "/bad_meta_" + std::to_string(bm_idx++) + ".safetensors";
            write_st(p_bm, bh, {0, 0});
            AeStArchive ar_bm;
            AE_CHECK(ae_st_add_shard(ar_bm, p_bm, emsg) == AE_ERR_CHECKPOINT_IO);
        }
    }

    printf("ALL AE_SAFETENSORS REGRESSION TESTS PASSED!\n");
    return 0;
}
