/* tests/ml/alien_serve_host_test.cpp -- Thin C++ ABI bridge for Pure-Alien AlienServe host tests.
 * Built with -DAS_HOST_ABI_BRIDGE by tests/ml/alien_serve_host_test.aln to compile alien_serve_cuda.cu
 * verbatim; standalone Makefile build delegates directly to tests/ml/alien_serve_host_test.aln. */
#ifndef AS_HOST_ABI_BRIDGE
#include <cstdio>
#include <cstdlib>
#include <unistd.h>
#if defined(__has_feature)
#if __has_feature(address_sanitizer)
#define AS_LAUNCHER_SAN 1
#endif
#endif
#if defined(__SANITIZE_ADDRESS__)
#define AS_LAUNCHER_SAN 1
#endif
int main(int argc, char** argv) {
    (void)argc; (void)argv;
    if (!getenv("HOST_SAN")) {
#ifdef AS_LAUNCHER_SAN
        setenv("ALIEN_HOST_COMPILED_SAN", "1", 1);
#else
        setenv("ALIEN_HOST_COMPILED_SAN", "0", 1);
#endif
    }
    if (access("tests/ml/alien_serve_host_test.aln", R_OK) != 0 &&
        access("../../../tests/ml/alien_serve_host_test.aln", R_OK) == 0) {
        if (chdir("../../..") != 0) { perror("chdir"); return 127; }
    }
    execlp("./build/alien-run", "alien-run", "--lib-dir", "lib",
           "tests/ml/alien_serve_host_test.aln", (char*)nullptr);
    perror("execlp alien-run");
    return 127;
}
#else
#include "alien_serve_cuda.cu"
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <sys/mman.h>
#include <unistd.h>
#include <vector>

extern "C" {
void as_awq_emul_exec_repack(dim3 grid, dim3 block, void* const* args, int nargs);
void as_awq_emul_exec_build_marlin(dim3 grid, dim3 block, void* const* args, int nargs);
void as_awq_emul_exec_dequant_to_bf16(dim3 grid, dim3 block, void* const* args, int nargs);
void as_awq_emul_exec_dequant_to_fp32(dim3 grid, dim3 block, void* const* args, int nargs);
uint64_t mock_cuda_default_stream_sync_count(void);
void mock_cuda_fail_next_memcpy_async(int countdown);
void mock_cuda_fail_next_default_sync(int countdown);

void* ht_mj_parse(const char* s, size_t n, int guard_page) {
    auto* out = new mini_json::Value();
    bool ok = false;
    if (guard_page) {
        long pg = sysconf(_SC_PAGESIZE);
        if (pg > 0 && n <= (size_t)pg) {
            void* m = mmap(nullptr, (size_t)pg * 2, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
            if (m != MAP_FAILED && mprotect((char*)m + pg, (size_t)pg, PROT_NONE) == 0) {
                char* st = (char*)m + pg - n; if (n) std::memcpy(st, s, n);
                ok = mini_json::parse(st, n, *out); munmap(m, (size_t)pg * 2);
                if (!ok) { delete out; return nullptr; }
                return out;
            }
            if (m != MAP_FAILED) munmap(m, (size_t)pg * 2);
        }
    }
    char* b = new char[n ? n : 1]; if (n) std::memcpy(b, s, n);
    ok = mini_json::parse(b, n, *out); delete[] b;
    if (!ok) { delete out; return nullptr; }
    return out;
}
void ht_mj_free(void* vp) { delete static_cast<mini_json::Value*>(vp); }
const void* ht_mj_key(const void* vp, const char* k) { return &((*static_cast<const mini_json::Value*>(vp))[k]); }
const void* ht_mj_idx(const void* vp, size_t i) { const auto* v = static_cast<const mini_json::Value*>(vp); return i < v->arr.size() ? &v->arr[i] : nullptr; }
size_t ht_mj_arr_len(const void* vp) { return static_cast<const mini_json::Value*>(vp)->arr.size(); }
int ht_mj_is_int(const void* vp) { return static_cast<const mini_json::Value*>(vp)->is_int ? 1 : 0; }
int64_t ht_mj_as_i64(const void* vp, int64_t def) { return static_cast<const mini_json::Value*>(vp)->as_i64(def); }
double ht_mj_as_f64(const void* vp, double def) { return static_cast<const mini_json::Value*>(vp)->as_f64(def); }
const char* ht_mj_as_str(const void* vp, size_t* len_out) {
    const auto& s = static_cast<const mini_json::Value*>(vp)->str;
    *len_out = s.size(); return s.data();
}
int ht_mj_check_nan_inf(void) {
    mini_json::Value nf; nf.type = mini_json::Value::J_NUM; nf.is_int = false; nf.num = NAN;
    if (nf.as_i64(-55) != -55 || nf.as_f64(-55.0) != -55.0) return 0;
    nf.num = INFINITY; return (nf.as_i64(-55) == -55 && nf.as_f64(-55.0) == -55.0) ? 1 : 0;
}

int ht_st_open_dir(const char* dir) { SafetensorsRepo r; return r.open_dir(dir) ? 1 : 0; }
int ht_st_open_dir_fence_oob(const char* dir, int* mapped_ok_out) {
    long pg = sysconf(_SC_PAGESIZE); if (pg < 4096) return -1;
    void* fence = mmap(nullptr, (size_t)pg * 3, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (fence == MAP_FAILED) return -1;
    std::memset((char*)fence + (size_t)pg * 2, ' ', (size_t)pg);
    if (munmap((char*)fence + (size_t)pg, (size_t)pg) != 0) { munmap(fence, (size_t)pg * 3); return -1; }
    bool ok = false; void* mb = nullptr; std::vector<void*> plugs;
    for (int a = 0; a < 32; ++a) {
        mb = nullptr;
        { SafetensorsRepo r; ok = r.open_dir(dir); if (!r.shards.empty()) mb = r.shards[0]->base; }
        if (mb == (char*)fence + (size_t)pg || mb == nullptr) break;
        void* pl = mmap(mb, (size_t)pg, PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
        if (pl == MAP_FAILED) break; plugs.push_back(pl);
    }
    munmap(fence, (size_t)pg); munmap((char*)fence + (size_t)pg * 2, (size_t)pg);
    for (void* p : plugs) munmap(p, (size_t)pg);
    *mapped_ok_out = (mb == (char*)fence + (size_t)pg) ? 1 : 0;
    return ok ? 1 : 0;
}

void ht_eng_ptrs(void* ve, void** out6, int* graphs_en) {
    auto* e = static_cast<AsEngine*>(ve);
    out6[0] = e->d_kv_cache; out6[1] = e->d_embed; out6[2] = e->d_norm;
    out6[3] = e->d_lm_head; out6[4] = e->d_gate_up; out6[5] = e->d_logits_hidden;
    *graphs_en = e->graphs_enabled ? 1 : 0;
}
void ht_eng_info(void* ve, int64_t* o12) {
    const auto& inf = static_cast<AsEngine*>(ve)->info;
    o12[0] = inf.arch; o12[1] = inf.head_dim; o12[2] = inf.num_kv_heads; o12[3] = inf.num_hidden_layers;
    o12[4] = (int64_t)inf.rope_theta; o12[5] = inf.num_eos_ids; o12[6] = inf.num_kv_blocks;
    o12[7] = inf.kv_cache_bytes; o12[8] = inf.weight_bytes; o12[9] = inf.has_qk_norm;
    o12[10] = inf.max_position_emb; o12[11] = inf.vocab_size;
}
int ht_eng_eos_id(void* ve, int idx) { return static_cast<AsEngine*>(ve)->info.eos_ids[idx]; }
void ht_eng_set_arch(void* ve, int arch) { static_cast<AsEngine*>(ve)->cuda_arch = arch; }
void ht_eng_set_sampled(void* ve, int slot, int idx, int32_t v) { static_cast<AsEngine*>(ve)->h_res[slot]->sampled_tokens[idx] = v; }
void ht_eng_ddesc_check(void* ve, int set_zero, int* out2) {
    auto* d = static_cast<AsEngine*>(ve)->d_desc[0];
    if (set_zero) { d->slot = 0; d->is_pure_decode = 0; }
    out2[0] = d->slot; out2[1] = d->is_pure_decode;
}
int ht_eng_desc_pure_decode(void* ve, int slot) { return as_engine_get_desc_buf(static_cast<AsEngine*>(ve), slot)->is_pure_decode; }
void ht_eng_desc_set_i32(void* ve, int slot, int field, int idx, int32_t val) {
    auto* d = as_engine_get_desc_buf(static_cast<AsEngine*>(ve), slot);
    switch (field) {
        case 0: d->token_pos[idx] = val; break; case 1: d->decode_kv_len[idx] = val; break;
        case 2: d->decode_seq_slot[idx] = val; break; case 3: d->token_seq_slot[idx] = val; break;
        case 4: d->prefill_kv_len[idx] = val; break; case 5: d->prefill_seq_slot[idx] = val; break;
        case 6: d->prefill_tok_len[idx] = val; break; case 7: d->prefill_tok_off[idx] = val; break;
        case 8: d->logits_tok_idx[idx] = val; break; case 9: d->spec_k = val; break;
        case 10: d->num_tokens = val; break; case 11: d->num_logits_rows = val; break;
        case 12: d->num_decode_rows = val; break; case 13: d->num_prefill_seqs = val; break;
        case 14: d->token_prev_out[idx] = val; break; case 15: d->token_ids[idx] = val; break;
        case 16: d->spec_draft_tokens[idx] = val; break; case 17: d->sample_top_k[idx] = val; break;
        default: break;
    }
}
void ht_eng_desc_set_f32(void* ve, int slot, int field, int idx, float val) {
    auto* d = as_engine_get_desc_buf(static_cast<AsEngine*>(ve), slot);
    if (field == 0) d->sample_top_p[idx] = val; else if (field == 1) d->sample_temp[idx] = val;
    else if (field == 2) d->spec_draft_probs[idx] = val;
}
int ht_eng_desc_tok_id(void* ve, int slot, int idx) { return as_engine_get_desc_buf(static_cast<AsEngine*>(ve), slot)->token_ids[idx]; }

const void* ht_kfn(int which) {
    switch (which) {
        case 0: return (const void*)&k_awq_repack; case 1: return (const void*)&k_awq_build_marlin;
        case 2: return (const void*)&k_awq_dequant_to_bf16; case 3: return (const void*)&k_awq_dequant_to_fp32;
        case 4: return (const void*)&as_awq_emul_exec_repack; case 5: return (const void*)&as_awq_emul_exec_build_marlin;
        case 6: return (const void*)&as_awq_emul_exec_dequant_to_bf16; case 7: return (const void*)&as_awq_emul_exec_dequant_to_fp32;
        default: return nullptr;
    }
}
int ht_cuda_launch_dims(unsigned gx, unsigned gy, unsigned gz, unsigned bx) {
    return (int)cudaLaunchKernel((const void*)&k_awq_repack, dim3(gx, gy, gz), dim3(bx, 1, 1), nullptr, 0, nullptr);
}
int ht_awq_uses_marlin(int a, int m, int n, int k) { return awq_uses_marlin(a, m, n, k) ? 1 : 0; }
int ht_should_fused4w(int a, int kv, int b, int kl) { return should_use_fused4w(a, kv, b, kl) ? 1 : 0; }
int ht_build_bad_colview(void* ve) { AwqMatrix bad{}; bad.N = 0; bad.K = 128; return build_awq_col_view(bad, static_cast<AsEngine*>(ve)->stream) ? 1 : 0; }
int ht_awq_views_populated(void* ve) {
    const auto& lw = static_cast<AsEngine*>(ve)->layers[0];
    const AwqMatrix* ms[4] = {&lw.awq_qkv, &lw.awq_o, &lw.awq_gate_up, &lw.awq_down};
    for (const AwqMatrix* m : ms) {
        if (!m->qw_marlin || !m->sz_col || !m->sz_row) return 0;
        size_t nu4 = (size_t)(m->K / 32) * (size_t)m->N, nsz = (size_t)(m->K / 128) * (size_t)m->N;
        bool nz = false;
        for (size_t i = 0; i < nu4; ++i) { uint4 v = m->qw_marlin[i]; if (v.x || v.y || v.z || v.w) { nz = true; break; } }
        if (!nz) return 0;
        for (size_t i = 0; i < nsz; ++i) if (m->sz_col[i] == 0u || m->sz_row[i] == 0u) return 0;
    }
    return 1;
}
int ht_lt_cache_step(void** eng_io, int M, int N, int K, int* sz_out, int* hit36_out) {
    auto* e = static_cast<AsEngine*>(*eng_io);
    if (!e) {
        e = new AsEngine();
        if (cublasLtCreate(&e->lt_handle) != CUBLAS_STATUS_SUCCESS ||
            cudaStreamCreateWithFlags(&e->stream, cudaStreamNonBlocking) != cudaSuccess) { delete e; return -1; }
        e->lt_workspace_bytes = 64 * 1024 * 1024;
        if (cudaMalloc(&e->lt_workspace, e->lt_workspace_bytes) != cudaSuccess) { delete e; return -1; }
        *eng_io = e;
    }
    if (M < 0) {
        for (auto& kv : e->lt_cache) {
            cublasLtMatmulDescDestroy(kv.second.op_desc); cublasLtMatrixLayoutDestroy(kv.second.a_desc);
            cublasLtMatrixLayoutDestroy(kv.second.b_desc); cublasLtMatrixLayoutDestroy(kv.second.c_desc);
        }
        cudaFree(e->lt_workspace); cublasLtDestroy(e->lt_handle); cudaStreamDestroy(e->stream); delete e; *eng_io = nullptr;
        return ((LtPlanKey{2,3,4} == LtPlanKey{2,3,4}) && !(LtPlanKey{2,3,4} == LtPlanKey{1,3,4}) &&
                !(LtPlanKey{2,3,4} == LtPlanKey{2,1,4}) && !(LtPlanKey{2,3,4} == LtPlanKey{2,3,1})) ? 1 : 0;
    }
    __nv_bfloat16 d[4]{}; run_cublaslt_bf16(e, d, d, d, M, N, K);
    *sz_out = (int)e->lt_cache.size();
    *hit36_out = (e->lt_cache.find(LtPlanKey{36,128,128}) != e->lt_cache.end() &&
                  e->lt_cache.find(LtPlanKey{33,128,128}) == e->lt_cache.end()) ? 1 : 0;
    return e->last_err == 0 ? 1 : 0;
}
int ht_awq_emul_shape(int32_t N, int32_t K, const void* h_qw, const void* h_qz, const void* h_sc,
                      void* d_qw, void* d_sc, void* d_zp, void* d_marlin, void* d_szc, void* d_szr,
                      void* d_deq, const float* ref_fp32, int run_verify, float* perr_out) {
    AsEngine e{};
    if (cublasLtCreate(&e.lt_handle) != CUBLAS_STATUS_SUCCESS ||
        cudaStreamCreateWithFlags(&e.stream, cudaStreamNonBlocking) != cudaSuccess) return -1;
    e.lt_workspace_bytes = 64 * 1024 * 1024;
    if (cudaMalloc(&e.lt_workspace, e.lt_workspace_bytes) != cudaSuccess) return -1;
    e.cuda_arch = 800; e.info.quant_mode = AS_QUANT_AWQ_INT4; e.info.num_hidden_layers = 1; e.layers.resize(1);
    size_t N8 = (size_t)(N / 8), G = (size_t)(K / 128);
    SafetensorsRepo repo;
    repo.tensors["w.qweight"] = TensorView{static_cast<const uint8_t*>(h_qw), (size_t)K * N8 * 4, "I32", {K, (int64_t)N8}};
    repo.tensors["w.qzeros"] = TensorView{static_cast<const uint8_t*>(h_qz), G * N8 * 4, "I32", {(int64_t)G, (int64_t)N8}};
    repo.tensors["w.scales"] = TensorView{static_cast<const uint8_t*>(h_sc), G * (size_t)N * 2, "F16", {(int64_t)G, N}};
    int rc = 0;
    if (!load_and_repack_awq_part(repo, "w", static_cast<uint32_t*>(d_qw), static_cast<float*>(d_sc), static_cast<uint8_t*>(d_zp), N, K, e.stream)) rc = -2;
    AwqMatrix m{}; m.qw = static_cast<uint32_t*>(d_qw); m.scales = static_cast<float*>(d_sc); m.zeros = static_cast<uint8_t*>(d_zp);
    m.qw_marlin = static_cast<uint4*>(d_marlin); m.sz_col = static_cast<uint32_t*>(d_szc); m.sz_row = static_cast<uint32_t*>(d_szr); m.N = N; m.K = K;
    if (rc == 0 && !build_awq_col_view(m, e.stream)) rc = -3;
    if (rc == 0) {
        e.d_awq_dequant = static_cast<__nv_bfloat16*>(d_deq); __nv_bfloat16 dio[4]{};
        run_linear(&e, dio, dio, nullptr, &m, nullptr, 513, 513, N, K);
        if (e.last_err != 0 || cudaGetLastError() != cudaSuccess) rc = -4;
        e.d_awq_dequant = nullptr;
    }
    if (rc == 0 && run_verify) {
        e.layers[0].awq_qkv = m; *perr_out = as_engine_verify_awq_dequant(&e, 0, ref_fp32, N, K);
        e.layers[0].awq_qkv = AwqMatrix{};
    }
    for (auto& kv : e.lt_cache) {
        cublasLtMatmulDescDestroy(kv.second.op_desc); cublasLtMatrixLayoutDestroy(kv.second.a_desc);
        cublasLtMatrixLayoutDestroy(kv.second.b_desc); cublasLtMatrixLayoutDestroy(kv.second.c_desc);
    }
    cudaFree(e.lt_workspace); cublasLtDestroy(e.lt_handle); cudaStreamDestroy(e.stream);
    return rc;
}
uint32_t ht_f32_to_f16(float f) { return (uint32_t)__float2half(f).raw; }
float ht_f16_to_f32(uint32_t h) { __half x; x.raw = (uint16_t)h; return __half2float(x); }
uint32_t ht_pack_sz_h2(float a, float b) { __half2 z = __halves2half2(__float2half(a), __float2half(b)); uint32_t u = 0; std::memcpy(&u, &z, 4); return u; }

int ht_fsm_parse_json_bounds(void) {
    as_fsm::JVal jv;
    if (!as_fsm::parse_json(R"({"a":1e30,"b":-1e30,"c":9223372036854775808.0,"d":-9223372036854775808.0,"e":42.5})", jv, true)) return 0;
    return (jv.find("a")->i == 0 && jv.find("b")->i == 0 && jv.find("c")->i == 0 &&
            jv.find("d")->i == INT64_MIN && jv.find("e")->i == 42) ? 1 : 0;
}
void ht_fsm_b2u_table(int* b2u256) {
    int16_t u2b[512]; as_fsm::VocabTrie::build_unicode_to_byte(u2b);
    for (int i = 0; i < 256; ++i) b2u256[i] = -1;
    for (int cp = 0; cp < 512; ++cp) if (u2b[cp] >= 0) b2u256[u2b[cp]] = cp;
}
void ht_fsm_eng_info(void* ve, int sid, int64_t* o3) {
    auto* e = static_cast<AsEngine*>(ve);
    o3[0] = (sid >= 0 && sid < AS_FSM_MAX_SCHEMAS) ? e->fsm.slots[sid].num_states : -1;
    o3[1] = e->h_fsm_bound[0]; o3[2] = e->fsm_bound_count;
}
int ht_fsm_vocab_load(const char* dir) { int32_t e1[1] = {120}; as_fsm::VocabTrie vt; return vt.load_from_tokenizer_json(dir, 136, e1, 1) ? 1 : 0; }
int ht_fsm_partial_vocab_gate(const char* d_part) {
    as_fsm::FsmManager fm; int32_t eos1[1] = {120};
    mock_cuda_fail_next_default_sync(1);
    if (fm.init(d_part, 136, eos1, 1) || fm.d_tables != nullptr) return 1;
    (void)cudaGetLastError();
    if (!fm.init(d_part, 136, eos1, 1)) return 2;
    int32_t psid = fm.get_or_compile(R"({"anyOf":[{"const":"a"},{"const":"xb"}]})", true);
    if (psid < 0) { fm.destroy(); return 3; }
    const auto& cs = fm.slots[psid];
    if (cs.num_states != 5) { fm.destroy(); return 4; }
    AsFsmGpuTable hgt{};
    if (cudaMemcpy(&hgt, fm.d_tables + psid, sizeof(hgt), cudaMemcpyDeviceToHost) != cudaSuccess) { fm.destroy(); return 5; }
    if (hgt.num_states != 5 || hgt.start_state != cs.start_state || hgt.mask_words != cs.mask_words ||
        hgt.bitmask != cs.d_bitmask || hgt.next_state != cs.d_next_state) { fm.destroy(); return 6; }
    size_t want = (size_t)cs.num_states * ((size_t)cs.mask_words * 4 + 136 * 2);
    size_t sum = 0; for (int i = 0; i < AS_FSM_MAX_SCHEMAS; ++i) if (fm.slots[i].valid) sum += fm.slots[i].gpu_bytes;
    if (cs.gpu_bytes != want || fm.total_gpu_bytes != sum || fm.total_gpu_bytes != want) { fm.destroy(); return 7; }
    std::vector<uint32_t> hbm((size_t)cs.num_states * cs.mask_words);
    if (cudaMemcpy(hbm.data(), cs.d_bitmask, hbm.size() * 4, cudaMemcpyDeviceToHost) != cudaSuccess) { fm.destroy(); return 8; }
    for (int32_t s = 0; s < cs.num_states; ++s) {
        int val = 0;
        for (int32_t t = 0; t < 136; ++t) {
            bool b = ((hbm[(size_t)s * cs.mask_words + (t >> 5)] >> (t & 31)) & 1u) != 0;
            if (b != (cs.h_next_state[(size_t)s * 136 + t] != AS_FSM_STATE_DEAD)) { fm.destroy(); return 9; }
            if (b) val++;
        }
        for (int32_t t = 136; t < cs.mask_words * 32; ++t)
            if (((hbm[(size_t)s * cs.mask_words + (t >> 5)] >> (t & 31)) & 1u) != 0) { fm.destroy(); return 10; }
        if (val <= 0) { fm.destroy(); return 11; }
    }
    fm.release_ref(psid);
    if (fm.evict_one_lru_locked() != psid || fm.total_gpu_bytes != 0) { fm.destroy(); return 12; }
    int32_t sp = fm.get_or_compile(R"({"const":"a"})", true); if (sp < 0) { fm.destroy(); return 13; }
    size_t rpb = fm.total_gpu_bytes; fm.total_gpu_bytes = AS_FSM_MAX_CACHE_BYTES - want;
    int32_t p2 = fm.get_or_compile(R"({"anyOf":[{"const":"a"},{"const":"xb"}]})", true);
    if (p2 < 0 || fm.total_gpu_bytes != AS_FSM_MAX_CACHE_BYTES || !fm.slots[sp].valid) { fm.destroy(); return 14; }
    fm.total_gpu_bytes = rpb + fm.slots[p2].gpu_bytes; fm.release_ref(p2); fm.release_ref(sp); fm.destroy();
    return 0;
}
}
#endif
