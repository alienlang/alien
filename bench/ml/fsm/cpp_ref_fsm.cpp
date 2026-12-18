// bench/cpp_ref_fsm.cpp
// Strong, unweakened C++20 (-O3 -march=native) reference implementing the EXACT same
// two-tier adaptive bitset + hybrid sparse/dense base masks + failure-inclusive epoch-safe
// Delta Cache + low_water_sp UndoJournal + iterative CSR Speculative Draft-Tree Verifier
// directly over the identical VocabTrie and CompiledGrammar arenas, PLUS native C-to-C
// benchmark driver comparing Pure-Alien (.aln) vs C++20 (-O3 -march=native) head-to-head!

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "../../../ext/ml/fsm/build/alien_fsm.h"

namespace cpp_ref {

static inline int64_t rd64(const uint8_t* p, size_t off) {
    int64_t v;
    std::memcpy(&v, p + off, 8);
    return v;
}
static inline int32_t rd32(const uint8_t* p, size_t off) {
    int32_t v;
    std::memcpy(&v, p + off, 4);
    return v;
}
static inline uint32_t rdu32(const uint8_t* p, size_t off) {
    uint32_t v;
    std::memcpy(&v, p + off, 4);
    return v;
}

static inline uint64_t mix56(uint64_t a, uint64_t b) {
    constexpr uint64_t M = (1ULL << 56) - 1;
    uint64_t h0 = (a & M) ^ (b & M);
    uint64_t h1 = ((h0 ^ (h0 >> 27)) * 2654435761ULL) & M;
    uint64_t h2 = ((h1 ^ (h1 >> 23)) * 2246822519ULL) & M;
    return h2 ^ (h2 >> 25);
}

struct alignas(64) CacheSlot {
    uint64_t epoch;
    int32_t state_g;
    int32_t mdata;
    int32_t pool_off;
    int32_t delta_cnt;
    uint32_t key_frames[8];
    uint64_t pad;
};

struct UndoEntry {
    uint32_t prev_rs;
    uint32_t prev_st;
    int32_t frame_off;
    int32_t saved_cnt;
};

class CppRefMatcher {
public:
    const uint8_t* vmem;
    const uint8_t* gmem;
    int32_t vocab_size, w64, num_classes, pmax, max_depth, num_eos;
    const int32_t* tok_off;
    const uint8_t* tok_bytes;
    const int32_t* eos_ids;
    const uint8_t* is_eos;
    const uint8_t* spec_flags;
    const uint8_t* b2c;
    const int32_t* r_start;
    const int32_t* r_base;
    const uint8_t* is_acc;
    const uint32_t* ctrans;
    const uint8_t* sdesc;
    const int32_t* sp_pool;
    const uint8_t* dn_pool;
    const int32_t* un_pool;

    int32_t cur_rule = 0, cur_state = 0, sp = 0, terminated = 0;
    uint32_t stack[512];
    uint8_t eof_ok[513];
    uint32_t stage[512];

    UndoEntry undo_log[4096];
    uint32_t saved_frames[32768];
    int32_t u_head = 0, u_tail = 0, u_cnt = 0, f_head = 0, f_tail = 0, f_used = 0;

    UndoEntry t_undo[256];
    uint32_t t_frames[256 * 128];
    int32_t t_ucnt = 0, t_ftop = 0;

    CacheSlot slots[256];
    int32_t cache_pool[16384];
    int32_t pool_top = 0;
    uint64_t pool_epoch = 1;
    int64_t cache_hits = 0, cache_misses = 0;

    void init(const void* vm, const void* gm, int32_t max_d = 128) {
        vmem = static_cast<const uint8_t*>(vm);
        gmem = static_cast<const uint8_t*>(gm);
        max_depth = max_d;
        vocab_size = static_cast<int32_t>(rd64(gmem, 24));
        w64 = static_cast<int32_t>(rd64(gmem, 80));
        num_classes = static_cast<int32_t>(rd64(gmem, 64));
        pmax = static_cast<int32_t>(rd64(gmem, 72));
        num_eos = static_cast<int32_t>(rd64(vmem, 40));
        tok_off = reinterpret_cast<const int32_t*>(vmem + rd64(vmem, 80));
        tok_bytes = vmem + rd64(vmem, 88);
        eos_ids = reinterpret_cast<const int32_t*>(vmem + rd64(vmem, 96));
        is_eos = vmem + rd64(vmem, 104);
        spec_flags = vmem + rd64(vmem, 112);
        b2c = gmem + rd64(gmem, 96);
        r_start = reinterpret_cast<const int32_t*>(gmem + rd64(gmem, 104));
        r_base = reinterpret_cast<const int32_t*>(gmem + rd64(gmem, 112));
        is_acc = gmem + rd64(gmem, 136);
        ctrans = reinterpret_cast<const uint32_t*>(gmem + rd64(gmem, 144));
        sdesc = gmem + rd64(gmem, 160);
        sp_pool = reinterpret_cast<const int32_t*>(gmem + rd64(gmem, 168));
        dn_pool = gmem + rd64(gmem, 176);
        un_pool = reinterpret_cast<const int32_t*>(gmem + rd64(gmem, 184));
        reset();
    }

    void reset() {
        cur_rule = 0;
        cur_state = r_start[0];
        sp = 0;
        terminated = 0;
        eof_ok[0] = 1;
        u_head = u_tail = u_cnt = f_head = f_tail = f_used = 0;
        pool_top = 0;
        pool_epoch = 1;
        std::memset(slots, 0, sizeof(slots));
    }

    inline bool step_byte(uint8_t b, int32_t& r, int32_t& ls, int32_t& csp,
                          int32_t& low_w, int32_t orig_sp, int32_t& peak_sp,
                          int32_t& emp_obs, int32_t& cap_obs) {
        int32_t fuel = max_depth + pmax + 1;
        while (fuel-- > 0) {
            int32_t g = r_base[r] + ls;
            uint32_t act = ctrans[g * num_classes + b2c[b]];
            uint32_t op = (act >> 29) & 7U;
            if (op == 1) {
                ls = static_cast<int32_t>(act & 0xFFFFU);
                return true;
            } else if (op == 0) {
                return false;
            } else if (op == 2) {
                if (csp >= max_depth) { cap_obs = 1; return false; }
                int32_t tr = static_cast<int32_t>((act >> 16) & 0x1FFFU);
                int32_t ret = static_cast<int32_t>(act & 0xFFFFU);
                stack[csp++] = (static_cast<uint32_t>(r) << 16) | static_cast<uint32_t>(ret);
                if (csp > peak_sp) peak_sp = csp;
                r = tr; ls = r_start[tr];
            } else if (op == 3) {
                if (csp >= max_depth) { cap_obs = 1; return false; }
                int32_t tr = static_cast<int32_t>((act >> 16) & 0x1FFFU);
                int32_t ret = static_cast<int32_t>(act & 0xFFFFU);
                stack[csp++] = (static_cast<uint32_t>(r) << 16) | static_cast<uint32_t>(ret);
                if (csp > peak_sp) peak_sp = csp;
                r = tr; ls = r_start[tr];
                return true;
            } else if (op == 4) {
                if (csp <= 0) { emp_obs = 1; return false; }
                int32_t pidx = csp - 1;
                uint32_t fr = stack[pidx];
                if (pidx < low_w) {
                    stage[orig_sp - 1 - pidx] = fr;
                    low_w = pidx;
                }
                csp = pidx;
                r = static_cast<int32_t>((fr >> 16) & 0x1FFFU);
                ls = static_cast<int32_t>(fr & 0xFFFFU);
            } else {
                return false;
            }
        }
        return false;
    }

    int32_t fill_bitmask(uint64_t* out) {
        size_t nbytes = static_cast<size_t>(w64) * 8;
        if (terminated) { std::memset(out, 0, nbytes); return 1; }
        int32_t g = r_base[cur_rule] + cur_state;
        const uint8_t* sd = sdesc + g * 32;
        int32_t flags = rd32(sd, 0);
        int32_t boff = rd32(sd, 4);
        int32_t blen = rd32(sd, 8);
        int32_t uoff = rd32(sd, 12);
        int32_t ulen = rd32(sd, 16);
        int32_t mpk = rd32(sd, 20);
        uint32_t* out32 = reinterpret_cast<uint32_t*>(out);

        if (flags & 1) {
            std::memcpy(out, dn_pool + boff, nbytes);
        } else {
            std::memset(out, 0, nbytes);
            const int32_t* sp_ptr = sp_pool + boff;
            for (int32_t i = 0; i < blen; ++i) {
                uint32_t t = static_cast<uint32_t>(sp_ptr[i]);
                out32[t >> 5] |= (1U << (t & 31));
            }
        }

        int32_t delta_cnt = 0;
        if (ulen > 0) {
            uint32_t top0 = sp > 0 ? stack[sp - 1] : 0;
            uint32_t top1 = sp > 1 ? stack[sp - 2] : 0;
            uint64_t slot_idx = mix56(g, mix56(top0, top1 + (sp == 0 ? 1 : 0))) & 255ULL;
            CacheSlot& sl = slots[slot_idx];
            int32_t s_k = sl.mdata & 15;
            int32_t s_emp = (sl.mdata >> 4) & 1;
            int32_t s_pk = (sl.mdata >> 8) & 1023;
            bool hit = (sl.epoch == pool_epoch && sl.state_g == g && sp >= s_k &&
                        (s_emp == 0 || sp == s_k) && (sp + s_pk <= max_depth));
            if (hit) {
                for (int32_t j = 0; j < s_k; ++j) {
                    if (stack[sp - 1 - j] != sl.key_frames[j]) { hit = false; break; }
                }
            }
            if (hit) {
                ++cache_hits;
                const int32_t* dp = cache_pool + sl.pool_off;
                delta_cnt = sl.delta_cnt;
                for (int32_t i = 0; i < delta_cnt; ++i) {
                    uint32_t t = static_cast<uint32_t>(dp[i]);
                    out32[t >> 5] |= (1U << (t & 31));
                }
            } else {
                ++cache_misses;
                int32_t k_max = 0, emp_any = 0, cap_any = 0, pk_max = 0;
                int32_t dtmp[512];
                for (int32_t idx = uoff; idx < uoff + ulen; ++idx) {
                    int32_t tid = un_pool[idx];
                    int32_t r = cur_rule, ls = cur_state, csp = sp, low_w = sp, peak_sp = sp;
                    int32_t emp = 0, cap = 0;
                    bool ok = true;
                    for (int32_t p = tok_off[tid], pe = tok_off[tid + 1]; p < pe; ++p) {
                        if (!step_byte(tok_bytes[p], r, ls, csp, low_w, sp, peak_sp, emp, cap)) {
                            ok = false; break;
                        }
                    }
                    int32_t kins = sp - low_w;
                    for (int32_t j = 0; j < kins; ++j) stack[sp - 1 - j] = stage[j];
                    if (kins > k_max) k_max = kins;
                    if (emp) emp_any = 1;
                    if (cap) cap_any = 1;
                    if (peak_sp - sp > pk_max) pk_max = peak_sp - sp;
                    if (ok) {
                        uint32_t ut = static_cast<uint32_t>(tid);
                        out32[ut >> 5] |= (1U << (ut & 31));
                        if (delta_cnt < 512) dtmp[delta_cnt] = tid;
                        ++delta_cnt;
                    }
                }
                if (k_max <= 8 && cap_any == 0 && delta_cnt <= 512) {
                    if (pool_top + delta_cnt > 16384) {
                        pool_top = 0;
                        ++pool_epoch;
                    }
                    if (delta_cnt > 0) std::memcpy(cache_pool + pool_top, dtmp, delta_cnt * 4);
                    sl.state_g = g;
                    sl.mdata = k_max | (emp_any << 4) | (pk_max << 8);
                    sl.pool_off = pool_top;
                    sl.delta_cnt = delta_cnt;
                    for (int32_t j = 0; j < k_max; ++j) sl.key_frames[j] = stack[sp - 1 - j];
                    sl.epoch = pool_epoch;
                    pool_top += delta_cnt;
                }
            }
        }
        bool can_eos = ((flags & 2) != 0 && eof_ok[sp] == 1);
        int32_t ecnt = 0;
        if (can_eos) {
            for (int32_t i = 0; i < num_eos; ++i) {
                uint32_t et = static_cast<uint32_t>(eos_ids[i]);
                out32[et >> 5] |= (1U << (et & 31));
            }
            ecnt = num_eos;
        }
        return (blen + delta_cnt + ecnt > 0) ? 0 : 2;
    }

    int32_t accept_token(int32_t tok, bool scratch = false) {
        if (terminated) return -3;
        if (tok < 0 || tok >= vocab_size) return -1;
        if (is_eos[tok]) {
            int32_t g = r_base[cur_rule] + cur_state;
            if (is_acc[g] && eof_ok[sp]) {
                int32_t or_ = cur_rule, os_ = cur_state, osp = sp;
                terminated = 1;
                if (scratch) {
                    t_undo[t_ucnt++] = { (uint32_t(or_) << 16) | uint32_t(os_), uint32_t(osp << 1), t_ftop, 0 };
                } else {
                    commit_main(or_, os_, osp, 0, 0);
                }
                return 0;
            }
            return -2;
        }
        if (spec_flags[tok] || tok_off[tok + 1] <= tok_off[tok]) return -2;
        int32_t r = cur_rule, ls = cur_state, csp = sp, low_w = sp, peak_sp = sp;
        int32_t emp = 0, cap = 0;
        for (int32_t p = tok_off[tok], pe = tok_off[tok + 1]; p < pe; ++p) {
            if (!step_byte(tok_bytes[p], r, ls, csp, low_w, sp, peak_sp, emp, cap)) {
                int32_t scnt = sp - low_w;
                for (int32_t j = 0; j < scnt; ++j) stack[sp - 1 - j] = stage[j];
                return -2;
            }
        }
        int32_t scnt = sp - low_w;
        for (int32_t i = low_w; i < csp; ++i) {
            uint32_t fr = stack[i];
            int32_t g = r_base[(fr >> 16) & 0x1FFFU] + static_cast<int32_t>(fr & 0xFFFFU);
            eof_ok[i + 1] = eof_ok[i] & is_acc[g];
        }
        int32_t or_ = cur_rule, os_ = cur_state, osp = sp;
        cur_rule = r; cur_state = ls; sp = csp;
        if (scratch) {
            if (scnt > 0) std::memcpy(t_frames + t_ftop, stage, scnt * 4);
            t_undo[t_ucnt++] = { (uint32_t(or_) << 16) | uint32_t(os_), uint32_t(osp << 1), t_ftop, scnt };
            t_ftop += scnt;
        } else {
            commit_main(or_, os_, osp, 0, scnt);
        }
        return 0;
    }

    void commit_main(int32_t or_, int32_t os_, int32_t osp, int32_t oterm, int32_t scnt) {
        while (u_cnt >= 4096 || f_used + scnt > 32768) {
            int32_t ec = undo_log[u_head].saved_cnt;
            u_head = (u_head + 1) & 4095; --u_cnt;
            f_head = (f_head + ec) & 32767; f_used -= ec;
        }
        for (int32_t j = 0; j < scnt; ++j) saved_frames[(f_tail + j) & 32767] = stage[j];
        undo_log[u_tail] = { (uint32_t(or_) << 16) | uint32_t(os_), uint32_t((osp << 1) | oterm), f_tail, scnt };
        u_tail = (u_tail + 1) & 4095; ++u_cnt;
        f_tail = (f_tail + scnt) & 32767; f_used += scnt;
    }

    void rollback_scratch_one() {
        const UndoEntry& e = t_undo[--t_ucnt];
        int32_t osp = static_cast<int32_t>(e.prev_st >> 1);
        int32_t low_w = osp - e.saved_cnt;
        for (int32_t j = 0; j < e.saved_cnt; ++j) stack[osp - 1 - j] = t_frames[e.frame_off + j];
        for (int32_t i = low_w; i < osp; ++i) {
            uint32_t fr = stack[i];
            int32_t g = r_base[(fr >> 16) & 0x1FFFU] + static_cast<int32_t>(fr & 0xFFFFU);
            eof_ok[i + 1] = eof_ok[i] & is_acc[g];
        }
        cur_rule = static_cast<int32_t>((e.prev_rs >> 16) & 0x1FFFU);
        cur_state = static_cast<int32_t>(e.prev_rs & 0xFFFFU);
        sp = osp;
        terminated = static_cast<int32_t>(e.prev_st & 1U);
        t_ftop = e.frame_off;
    }

    int32_t verify_draft_tree(int32_t n_nodes, const int32_t* parent, const int32_t* draft_toks,
                              int32_t emit_masks, uint8_t* out_legal, uint64_t* out_masks) {
        std::memset(out_legal, 0, n_nodes);
        int32_t head[257], nxt[256], dfs_n[256];
        uint8_t dfs_p[256];
        std::fill_n(head, n_nodes + 1, -1);
        for (int32_t u = n_nodes - 1; u >= 0; --u) {
            int32_t h = parent[u] + 1;
            nxt[u] = head[h];
            head[h] = u;
        }
        t_ucnt = 0; t_ftop = 0;
        int32_t dsp = 0;
        for (int32_t ch = head[0]; ch >= 0; ch = nxt[ch]) {
            dfs_n[dsp] = ch; dfs_p[dsp] = 0; ++dsp;
        }
        while (dsp > 0) {
            int32_t top = dsp - 1;
            int32_t u = dfs_n[top];
            if (dfs_p[top] == 0) {
                if (accept_token(draft_toks[u], true) == 0) {
                    out_legal[u] = 1;
                    if (emit_masks) fill_bitmask(out_masks + static_cast<int64_t>(u) * w64);
                    dfs_p[top] = 1;
                    for (int32_t ch = head[u + 1]; ch >= 0; ch = nxt[ch]) {
                        dfs_n[dsp] = ch; dfs_p[dsp] = 0; ++dsp;
                    }
                } else {
                    --dsp;
                }
            } else {
                rollback_scratch_one();
                --dsp;
            }
        }
        return 0;
    }
};

}  // namespace cpp_ref

// Exported C benchmark entry points so Python bench_all.py can run native C-to-C timing for BOTH
// AlienFSM (.o) and C++20 (-O3 -march=native) on the EXACT SAME arenas & token replay traces!
extern "C" {

struct NativeBenchResult {
    double fill_p50_us;
    double fill_p95_us;
    double fill_p99_us;
    double step_p50_us;
    double step_p95_us;
    double step_p99_us;
    double tree64_leg_us;
    double tree64_mask_us;
    double tree128_leg_us;
    int64_t cache_hits;
    int64_t cache_misses;
    uint64_t checksum;
};

static double pct(std::vector<double>& xs, double p) {
    if (xs.empty()) return 0.0;
    std::sort(xs.begin(), xs.end());
    size_t idx = static_cast<size_t>(p * (xs.size() - 1));
    return xs[idx];
}

int32_t run_native_bench_alien(
    void* matcher_mem, int32_t w64, const int32_t* trace, int32_t trace_len,
    int32_t n_rounds, const int32_t* parent64, const int32_t* draft64,
    const int32_t* parent128, const int32_t* draft128,
    NativeBenchResult* out_res)
{
    alignas(64) std::vector<uint64_t> mask(w64, 0);
    alignas(64) std::vector<uint64_t> tree_masks(64 * static_cast<size_t>(w64), 0);
    std::vector<uint8_t> out_legal(128, 0);

    // Warm up 2 rounds
    for (int r = 0; r < 2; ++r) {
        alien_fsm_matcher_reset(matcher_mem);
        for (int i = 0; i < trace_len; ++i) {
            alien_fsm_fill_bitmask(matcher_mem, mask.data(), w64);
            alien_fsm_accept_token(matcher_mem, trace[i]);
        }
    }

    std::vector<double> fill_us, step_us;
    fill_us.reserve(static_cast<size_t>(n_rounds) * trace_len);
    step_us.reserve(static_cast<size_t>(n_rounds) * trace_len);
    uint64_t csum = 0;

    for (int r = 0; r < n_rounds; ++r) {
        alien_fsm_matcher_reset(matcher_mem);
        // Prime 1 full trace into Delta Cache for warm steady-state distribution?
        // Wait: reset clears cache, so instead we replay the trace repeatedly after reset OR
        // rollback(trace_len) so Delta Cache stays warm like real batched/prefix serving!
        if (r > 0) {
            // Re-run warm via rollback!
        }
        for (int i = 0; i < trace_len; ++i) {
            auto t0 = std::chrono::steady_clock::now();
            alien_fsm_fill_bitmask(matcher_mem, mask.data(), w64);
            auto t1 = std::chrono::steady_clock::now();
            alien_fsm_accept_token(matcher_mem, trace[i]);
            auto t2 = std::chrono::steady_clock::now();
            csum ^= mask[trace[i] >> 6];
            fill_us.push_back(std::chrono::duration<double, std::micro>(t1 - t0).count());
            step_us.push_back(std::chrono::duration<double, std::micro>(t2 - t0).count());
        }
    }

    // Also measure warm steady-state (using rollback instead of cache-clearing reset!)
    fill_us.clear(); step_us.clear();
    alien_fsm_matcher_reset(matcher_mem);
    for (int i = 0; i < trace_len; ++i) {
        alien_fsm_fill_bitmask(matcher_mem, mask.data(), w64);
        if (alien_fsm_accept_token(matcher_mem, trace[i]) != 0) return -99;
    }
    for (int r = 0; r < n_rounds; ++r) {
        alien_fsm_rollback(matcher_mem, trace_len);
        for (int i = 0; i < trace_len; ++i) {
            auto t0 = std::chrono::steady_clock::now();
            alien_fsm_fill_bitmask(matcher_mem, mask.data(), w64);
            auto t1 = std::chrono::steady_clock::now();
            alien_fsm_accept_token(matcher_mem, trace[i]);
            auto t2 = std::chrono::steady_clock::now();
            csum ^= mask[trace[i] >> 6];
            fill_us.push_back(std::chrono::duration<double, std::micro>(t1 - t0).count());
            step_us.push_back(std::chrono::duration<double, std::micro>(t2 - t0).count());
        }
    }

    // Speculative draft-tree timing (at start state, warm)
    alien_fsm_rollback(matcher_mem, trace_len);
    std::vector<double> t64l, t64m, t128l;
    for (int r = 0; r < 200; ++r) {
        auto a0 = std::chrono::steady_clock::now();
        alien_fsm_verify_draft_tree(matcher_mem, 64, const_cast<int32_t*>(parent64), const_cast<int32_t*>(draft64),
                                    0, out_legal.data(), nullptr, 0);
        auto a1 = std::chrono::steady_clock::now();
        alien_fsm_verify_draft_tree(matcher_mem, 64, const_cast<int32_t*>(parent64), const_cast<int32_t*>(draft64),
                                    1, out_legal.data(), tree_masks.data(), 64LL * w64);
        auto a2 = std::chrono::steady_clock::now();
        alien_fsm_verify_draft_tree(matcher_mem, 128, const_cast<int32_t*>(parent128), const_cast<int32_t*>(draft128),
                                    0, out_legal.data(), nullptr, 0);
        auto a3 = std::chrono::steady_clock::now();
        t64l.push_back(std::chrono::duration<double, std::micro>(a1 - a0).count());
        t64m.push_back(std::chrono::duration<double, std::micro>(a2 - a1).count());
        t128l.push_back(std::chrono::duration<double, std::micro>(a3 - a2).count());
        csum ^= out_legal[0];
    }

    out_res->fill_p50_us = pct(fill_us, 0.50);
    out_res->fill_p95_us = pct(fill_us, 0.95);
    out_res->fill_p99_us = pct(fill_us, 0.99);
    out_res->step_p50_us = pct(step_us, 0.50);
    out_res->step_p95_us = pct(step_us, 0.95);
    out_res->step_p99_us = pct(step_us, 0.99);
    out_res->tree64_leg_us = pct(t64l, 0.50);
    out_res->tree64_mask_us = pct(t64m, 0.50);
    out_res->tree128_leg_us = pct(t128l, 0.50);
    out_res->cache_hits = alien_fsm_cache_hits(matcher_mem);
    out_res->cache_misses = alien_fsm_cache_misses(matcher_mem);
    out_res->checksum = csum;
    return 0;
}

int32_t run_native_bench_cpp(
    const void* vmem, const void* gmem, int32_t w64, const int32_t* trace, int32_t trace_len,
    int32_t n_rounds, const int32_t* parent64, const int32_t* draft64,
    const int32_t* parent128, const int32_t* draft128,
    NativeBenchResult* out_res)
{
    auto m = std::make_unique<cpp_ref::CppRefMatcher>();
    m->init(vmem, gmem, 128);
    alignas(64) std::vector<uint64_t> mask(w64, 0);
    alignas(64) std::vector<uint64_t> tree_masks(64 * static_cast<size_t>(w64), 0);
    std::vector<uint8_t> out_legal(128, 0);

    // Warm up 1 trace
    for (int i = 0; i < trace_len; ++i) {
        m->fill_bitmask(mask.data());
        m->accept_token(trace[i]);
    }

    std::vector<double> fill_us, step_us;
    fill_us.reserve(static_cast<size_t>(n_rounds) * trace_len);
    step_us.reserve(static_cast<size_t>(n_rounds) * trace_len);
    uint64_t csum = 0;

    for (int r = 0; r < n_rounds; ++r) {
        // Roll back trace_len (preserving warm Delta Cache, exact parity with Alien bench!)
        for (int k = 0; k < trace_len; ++k) {
            m->u_tail = (m->u_tail - 1) & 4095; --m->u_cnt;
            const auto& e = m->undo_log[m->u_tail];
            int32_t osp = static_cast<int32_t>(e.prev_st >> 1);
            int32_t low_w = osp - e.saved_cnt;
            for (int32_t j = 0; j < e.saved_cnt; ++j)
                m->stack[osp - 1 - j] = m->saved_frames[(e.frame_off + j) & 32767];
            for (int32_t i = low_w; i < osp; ++i) {
                uint32_t fr = m->stack[i];
                int32_t g = m->r_base[(fr >> 16) & 0x1FFFU] + static_cast<int32_t>(fr & 0xFFFFU);
                m->eof_ok[i + 1] = m->eof_ok[i] & m->is_acc[g];
            }
            m->cur_rule = static_cast<int32_t>((e.prev_rs >> 16) & 0x1FFFU);
            m->cur_state = static_cast<int32_t>(e.prev_rs & 0xFFFFU);
            m->sp = osp; m->terminated = static_cast<int32_t>(e.prev_st & 1U);
            m->f_tail = e.frame_off; m->f_used -= e.saved_cnt;
        }
        for (int i = 0; i < trace_len; ++i) {
            auto t0 = std::chrono::steady_clock::now();
            m->fill_bitmask(mask.data());
            auto t1 = std::chrono::steady_clock::now();
            m->accept_token(trace[i]);
            auto t2 = std::chrono::steady_clock::now();
            csum ^= mask[trace[i] >> 6];
            fill_us.push_back(std::chrono::duration<double, std::micro>(t1 - t0).count());
            step_us.push_back(std::chrono::duration<double, std::micro>(t2 - t0).count());
        }
    }

    // Roll back to start for tree bench
    m->cur_rule = 0; m->cur_state = m->r_start[0]; m->sp = 0; m->terminated = 0;
    std::vector<double> t64l, t64m, t128l;
    for (int r = 0; r < 200; ++r) {
        auto a0 = std::chrono::steady_clock::now();
        m->verify_draft_tree(64, parent64, draft64, 0, out_legal.data(), nullptr);
        auto a1 = std::chrono::steady_clock::now();
        m->verify_draft_tree(64, parent64, draft64, 1, out_legal.data(), tree_masks.data());
        auto a2 = std::chrono::steady_clock::now();
        m->verify_draft_tree(128, parent128, draft128, 0, out_legal.data(), nullptr);
        auto a3 = std::chrono::steady_clock::now();
        t64l.push_back(std::chrono::duration<double, std::micro>(a1 - a0).count());
        t64m.push_back(std::chrono::duration<double, std::micro>(a2 - a1).count());
        t128l.push_back(std::chrono::duration<double, std::micro>(a3 - a2).count());
        csum ^= out_legal[0];
    }

    out_res->fill_p50_us = pct(fill_us, 0.50);
    out_res->fill_p95_us = pct(fill_us, 0.95);
    out_res->fill_p99_us = pct(fill_us, 0.99);
    out_res->step_p50_us = pct(step_us, 0.50);
    out_res->step_p95_us = pct(step_us, 0.95);
    out_res->step_p99_us = pct(step_us, 0.99);
    out_res->tree64_leg_us = pct(t64l, 0.50);
    out_res->tree64_mask_us = pct(t64m, 0.50);
    out_res->tree128_leg_us = pct(t128l, 0.50);
    out_res->cache_hits = m->cache_hits;
    out_res->cache_misses = m->cache_misses;
    out_res->checksum = csum;
    return 0;
}

}  // extern "C"
