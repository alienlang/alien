/* Real-engine CPU E2E harness for AlienServe.
 * Compiles verbatim ext/ml/serve/alien_serve_cuda.cu against the CPU CUDA runtime mock
 * (tests/ml/alien_serve_cudart_mock.cpp) so the E2E server executes the real host ABI,
 * slot_bad (-16), and O(num_tokens) decode/prefill/orphan/position launch validation.
 * Also enforces per-sequence position continuity (BADPOS) and logits-row attribution
 * (BADLOGIT) invariants, optional fault/delay injection, and structured step logging. */

#define as_ffi_create real_as_ffi_create
#define as_ffi_destroy real_as_ffi_destroy
#define as_ffi_add_block_delta real_as_ffi_add_block_delta
#define as_ffi_launch real_as_ffi_launch
#include "alien_serve_cuda.cu"
#undef as_ffi_create
#undef as_ffi_destroy
#undef as_ffi_add_block_delta
#undef as_ffi_launch

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <unistd.h>
#include <unordered_map>

namespace {

struct E2eEngState {
    int64_t launch_count = 0;
    int64_t bdelta_count = 0;
    int64_t fail_launch_at = 0;
    int64_t fail_bdelta_at = 0;
    int64_t delay_us = 0;
    int64_t total_steps = 0;
    int64_t total_logits = 0;
    int64_t total_dec_rows = 0;
    bool seq_has_pos[AS_MAX_BATCH]{};
    int32_t seq_next_pos[AS_MAX_BATCH]{};
};

std::mutex g_e2e_mu;
std::unordered_map<int64_t, E2eEngState> g_e2e_eng;

static int64_t env_i64(const char* name, int64_t fb) {
    const char* s = std::getenv(name);
    if (!s || !s[0]) return fb;
    char* end = nullptr;
    long long v = std::strtoll(s, &end, 10);
    return (end && *end == '\0') ? (int64_t)v : fb;
}

static void e2e_log(const char* line) {
    const char* p = std::getenv("MOCK_LOG_FILE");
    if (!p || !p[0]) return;
    FILE* f = std::fopen(p, "a");
    if (!f) return;
    std::fprintf(f, "%s\n", line);
    std::fclose(f);
}

} /* namespace */

extern "C" {

/* Helper to emit a tiny valid real Qwen3 config.json + model.safetensors for E2E tests. */
int64_t as_ffi_create(const char* model_dir, int64_t mem_util_milli, int64_t max_kv_blocks, int64_t enable_graphs) {
    int64_t h = real_as_ffi_create(model_dir, mem_util_milli, max_kv_blocks, enable_graphs);
    if (h != 0) {
        char buf[128];
        std::snprintf(buf, sizeof(buf), "CREATE util_milli=%lld max_kv=%lld graphs=%lld",
                      (long long)mem_util_milli, (long long)max_kv_blocks, (long long)enable_graphs);
        e2e_log(buf);
        std::lock_guard<std::mutex> lk(g_e2e_mu);
        E2eEngState st{};
        st.fail_launch_at = env_i64("MOCK_FAIL_LAUNCH_AT", 0);
        st.fail_bdelta_at = env_i64("MOCK_FAIL_BDELTA_AT", 0);
        st.delay_us = env_i64("MOCK_LAUNCH_DELAY_US", 0);
        g_e2e_eng[h] = st;
    }
    return h;
}

void as_ffi_destroy(int64_t handle) {
    {
        std::lock_guard<std::mutex> lk(g_e2e_mu);
        g_e2e_eng.erase(handle);
    }
    real_as_ffi_destroy(handle);
}

int64_t as_ffi_add_block_delta(int64_t handle, int64_t slot, int64_t seq_slot, int64_t logical_blk, int64_t phys_blk) {
    {
        std::lock_guard<std::mutex> lk(g_e2e_mu);
        auto it = g_e2e_eng.find(handle);
        if (it != g_e2e_eng.end()) {
            it->second.bdelta_count++;
            if (it->second.fail_bdelta_at > 0 && it->second.bdelta_count == it->second.fail_bdelta_at) {
                return -1;
            }
        }
    }
    return real_as_ffi_add_block_delta(handle, slot, seq_slot, logical_blk, phys_blk);
}

int64_t as_ffi_launch(int64_t handle, int64_t slot) {
    int64_t delay_us = 0;
    {
        std::lock_guard<std::mutex> lk(g_e2e_mu);
        auto it = g_e2e_eng.find(handle);
        if (it != g_e2e_eng.end()) {
            it->second.launch_count++;
            if (it->second.fail_launch_at > 0 && it->second.launch_count == it->second.fail_launch_at) {
                e2e_log("LAUNCH_INJECT_FAIL");
                return -12;
            }
            delay_us = it->second.delay_us;
        }
    }

    int64_t rc = real_as_ffi_launch(handle, slot);
    if (rc == -16) {
        e2e_log("SLOT_BAD_LAUNCH");
        return rc;
    }
    if (rc != 0) {
        char buf[128];
        std::snprintf(buf, sizeof(buf), "LAUNCH_REJECT rc=%lld", (long long)rc);
        e2e_log(buf);
        return rc;
    }

    AsEngine* eng = (AsEngine*)(uintptr_t)handle;
    AsStepDesc* h = eng->h_desc[slot];
    char buf[256];

    {
        std::lock_guard<std::mutex> lk(g_e2e_mu);
        auto it = g_e2e_eng.find(handle);
        if (it != g_e2e_eng.end()) {
            E2eEngState& st = it->second;
            /* Verify BADPOS: every decode row must continue its sequence's exact next position */
            for (int i = 0; i < h->num_decode_rows; ++i) {
                int32_t ss = h->decode_seq_slot[i];
                int32_t pos = h->token_pos[i];
                if (!st.seq_has_pos[ss] || pos != st.seq_next_pos[ss]) {
                    std::snprintf(buf, sizeof(buf), "BADPOS seq=%d got=%d want=%d has=%d",
                                  ss, pos, st.seq_next_pos[ss], (int)st.seq_has_pos[ss]);
                    e2e_log(buf);
                    return -91;
                }
            }
            /* Verify BADLOGIT: unique token index; decode rows match token_pos, prefill rows target chunk tail */
            uint8_t seen_tok[AS_MAX_TOKENS];
            std::memset(seen_tok, 0, (size_t)h->num_tokens);
            for (int lr = 0; lr < h->num_logits_rows; ++lr) {
                int32_t tidx = h->logits_tok_idx[lr];
                int32_t apos = h->sample_abs_pos[lr];
                if (seen_tok[tidx]) {
                    std::snprintf(buf, sizeof(buf), "BADLOGIT dup_tok=%d", tidx);
                    e2e_log(buf);
                    return -92;
                }
                seen_tok[tidx] = 1;
                if (tidx < h->num_decode_rows) {
                    if (apos != h->token_pos[tidx]) {
                        std::snprintf(buf, sizeof(buf), "BADLOGIT dec_pos tidx=%d apos=%d tok_pos=%d",
                                      tidx, apos, h->token_pos[tidx]);
                        e2e_log(buf);
                        return -92;
                    }
                } else {
                    bool matched = false;
                    for (int p = 0; p < h->num_prefill_seqs; ++p) {
                        int32_t last_t = h->prefill_tok_off[p] + h->prefill_tok_len[p] - 1;
                        int32_t last_pos = h->prefill_kv_len[p] - 1;
                        if (tidx == last_t && apos == last_pos) {
                            matched = true;
                            break;
                        }
                    }
                    if (!matched) {
                        std::snprintf(buf, sizeof(buf), "BADLOGIT pref_tok=%d apos=%d", tidx, apos);
                        e2e_log(buf);
                        return -92;
                    }
                }
            }

            /* Commit position state after invariants pass */
            for (int i = 0; i < h->num_decode_rows; ++i) {
                int32_t ss = h->decode_seq_slot[i];
                st.seq_has_pos[ss] = true;
                st.seq_next_pos[ss] = h->decode_kv_len[i];
            }
            bool any_chunked = false;
            for (int p = 0; p < h->num_prefill_seqs; ++p) {
                int32_t ss = h->prefill_seq_slot[p];
                if (h->prefill_kv_len[p] > h->prefill_tok_len[p]) any_chunked = true;
                st.seq_has_pos[ss] = true;
                st.seq_next_pos[ss] = h->prefill_kv_len[p];
            }
            st.total_steps++;
            st.total_logits += h->num_logits_rows;
            st.total_dec_rows += h->num_decode_rows;

            std::snprintf(buf, sizeof(buf), "STEP tokens=%d dec=%d pref=%d logits=%d pure=%d",
                          h->num_tokens, h->num_decode_rows, h->num_prefill_seqs,
                          h->num_logits_rows, h->is_pure_decode);
            e2e_log(buf);
            if (h->num_decode_rows >= 2) {
                std::snprintf(buf, sizeof(buf), "MULTI_DECODE rows=%d", h->num_decode_rows);
                e2e_log(buf);
            }
            if (h->is_pure_decode == 2 && h->num_decode_rows >= 16) {
                std::snprintf(buf, sizeof(buf), "CASCADE_MODE2 rows=%d", h->num_decode_rows);
                e2e_log(buf);
            }
            if (h->num_decode_rows > 0 && h->num_prefill_seqs > 0) {
                e2e_log("MIXED_STEP");
            }
            if (any_chunked) {
                e2e_log("CHUNKED_PREFILL");
            }
            for (int i = 0; i < h->num_tokens; ++i) {
                if (h->token_prev_out[i] >= 0) {
                    e2e_log("PREV_OUT");
                    break;
                }
            }
            for (int lr = 0; lr < h->num_logits_rows; ++lr) {
                long long tm = (long long)std::llround((double)h->sample_temp[lr] * 1000.0);
                long long pm = (long long)std::llround((double)h->sample_top_p[lr] * 1000.0);
                std::snprintf(buf, sizeof(buf), "LOGITS temp_milli=%lld top_p_milli=%lld top_k=%d abs_pos=%d",
                              tm, pm, h->sample_top_k[lr], h->sample_abs_pos[lr]);
                e2e_log(buf);
                /* Deterministic valid sampled token id 32 ('A' in synthetic tokenizer) */
                eng->h_res[slot]->sampled_tokens[lr] = 32;
            }
        }
    }

    if (delay_us > 0) {
        usleep((useconds_t)delay_us);
    }
    return 0;
}

} /* extern "C" */
