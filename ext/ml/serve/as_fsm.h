#pragma once
/* ============================================================================
 * AlienFSM: Sub-Millisecond JSON Schema -> Byte-Level DFA -> Vocab Byte-Trie
 *           GPU-Resident Constrained Decoding Compiler (Zero Host Syncs/Token)
 *
 * Pure C++17, zero external dependencies.
 *   1. Parses tokenizer.json once at engine startup into a compressed byte-trie
 *      over the exact model vocabulary (GPT-2 ByteLevel BPE exact inversion).
 *   2. Compiles OpenAI `response_format` (`json_object` or `json_schema`) via
 *      Thompson NFA -> Subset-Construction DFA -> Backward Live-State Pruning
 *      (guaranteed dead-end-free: every live state reaches an accept state!).
 *   3. Walks the byte-trie in parallel per DFA state to build:
 *        - d_bitmask    [num_states, ceil(V/32)] uint32_t (1 bit/token)
 *        - d_next_state [num_states, V]          int16_t  (O(1) GPU advance)
 *      Uploaded to GPU HBM once and cached by schema string hash.
 * ============================================================================ */

#include <algorithm>
#include <atomic>
#include <cerrno>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <fstream>
#include <functional>
#include <mutex>
#include <queue>
#include <sstream>
#include <string>
#include <thread>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

#include <cuda_runtime.h>

#define AS_FSM_MAX_SCHEMAS     64
#define AS_FSM_MAX_STATES      512
#define AS_FSM_MAX_NFA_STATES  16384
#define AS_FSM_MAX_NFA_EDGES   65536
#define AS_FSM_MAX_DFA_WORK    131072
#define AS_FSM_MAX_DEPTH       12
#define AS_FSM_MAX_PROPS       128
#define AS_FSM_MAX_CACHE_BYTES (384ULL * 1024ULL * 1024ULL)
#define AS_FSM_NEG_CACHE_CAP   256
#define AS_FSM_STATE_DEAD      ((int16_t)-1)
#define AS_FSM_STATE_DONE      ((int16_t)-2)
#define AS_FSM_INIT_START      ((int32_t)-3)

struct AsFsmGpuTable {
    const uint32_t* bitmask;      /* [num_states, mask_words] */
    const int16_t*  next_state;   /* [num_states, vocab_size] */
    int32_t         num_states;
    int32_t         mask_words;
    int32_t         start_state;
    int32_t         _pad;
};

namespace as_fsm {

/* Minimal JSON value parser for schema + tokenizer.json (independent, zero deps) */
struct JVal {
    enum Type { J_NULL, J_BOOL, J_NUM, J_STR, J_ARR, J_OBJ } type = J_NULL;
    bool b = false;
    double d = 0.0;
    int64_t i = 0;
    bool is_int_lit = false;
    std::string raw_num;
    std::string s;
    std::vector<JVal> arr;
    std::vector<std::pair<std::string, JVal>> obj_ordered; /* preserves JSON key order! */

    bool has(const char* k) const {
        if (type != J_OBJ) return false;
        for (const auto& kv : obj_ordered) if (kv.first == k) return true;
        return false;
    }
    const JVal* find(const char* k) const {
        if (type != J_OBJ) return nullptr;
        for (const auto& kv : obj_ordered) if (kv.first == k) return &kv.second;
        return nullptr;
    }
    std::string as_str(const char* def = "") const { return type == J_STR ? s : std::string(def); }
    int64_t as_i64(int64_t def = 0) const { return type == J_NUM ? i : def; }
    bool as_bool(bool def = false) const { return type == J_BOOL ? b : def; }
};

struct JParser {
    const char* p;
    const char* end;
    int depth = 0;
    bool strict_json = false;
    static bool is_valid_utf8(const std::string& s) {
        const uint8_t* b = reinterpret_cast<const uint8_t*>(s.data());
        size_t n = s.size(), i = 0;
        while (i < n) {
            uint8_t c0 = b[i];
            if (c0 < 0x80) { ++i; }
            else if (c0 >= 0xC2 && c0 <= 0xDF) {
                if (i + 1 >= n || (b[i + 1] & 0xC0) != 0x80) return false;
                i += 2;
            } else if (c0 == 0xE0) {
                if (i + 2 >= n || b[i + 1] < 0xA0 || b[i + 1] > 0xBF || (b[i + 2] & 0xC0) != 0x80) return false;
                i += 3;
            } else if ((c0 >= 0xE1 && c0 <= 0xEC) || (c0 >= 0xEE && c0 <= 0xEF)) {
                if (i + 2 >= n || (b[i + 1] & 0xC0) != 0x80 || (b[i + 2] & 0xC0) != 0x80) return false;
                i += 3;
            } else if (c0 == 0xED) {
                if (i + 2 >= n || b[i + 1] < 0x80 || b[i + 1] > 0x9F || (b[i + 2] & 0xC0) != 0x80) return false;
                i += 3;
            } else if (c0 == 0xF0) {
                if (i + 3 >= n || b[i + 1] < 0x90 || b[i + 1] > 0xBF || (b[i + 2] & 0xC0) != 0x80 || (b[i + 3] & 0xC0) != 0x80) return false;
                i += 4;
            } else if (c0 >= 0xF1 && c0 <= 0xF3) {
                if (i + 3 >= n || (b[i + 1] & 0xC0) != 0x80 || (b[i + 2] & 0xC0) != 0x80 || (b[i + 3] & 0xC0) != 0x80) return false;
                i += 4;
            } else if (c0 == 0xF4) {
                if (i + 3 >= n || b[i + 1] < 0x80 || b[i + 1] > 0x8F || (b[i + 2] & 0xC0) != 0x80 || (b[i + 3] & 0xC0) != 0x80) return false;
                i += 4;
            } else {
                return false;
            }
        }
        return true;
    }
    void skip_ws() {
        while (p < end && (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r')) ++p;
    }
    static void append_utf8(std::string& out, uint32_t cp) {
        if (cp <= 0x7F) { out.push_back((char)cp); }
        else if (cp <= 0x7FF) {
            out.push_back((char)(0xC0 | (cp >> 6)));
            out.push_back((char)(0x80 | (cp & 0x3F)));
        } else if (cp <= 0xFFFF) {
            out.push_back((char)(0xE0 | (cp >> 12)));
            out.push_back((char)(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back((char)(0x80 | (cp & 0x3F)));
        } else if (cp <= 0x10FFFF) {
            out.push_back((char)(0xF0 | (cp >> 18)));
            out.push_back((char)(0x80 | ((cp >> 12) & 0x3F)));
            out.push_back((char)(0x80 | ((cp >> 6) & 0x3F)));
            out.push_back((char)(0x80 | (cp & 0x3F)));
        }
    }
    static int hex_val(char c) {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return c - 'a' + 10;
        if (c >= 'A' && c <= 'F') return c - 'A' + 10;
        return -1;
    }
    bool parse_str(std::string& out) {
        if (p >= end || *p != '"') return false;
        ++p;
        out.clear();
        while (p < end && *p != '"') {
            unsigned char uc = (unsigned char)*p++;
            if (strict_json && uc < 0x20) return false;
            if (uc == '\\') {
                if (p >= end) return false;
                char e = *p++;
                switch (e) {
                    case '"': out.push_back('"'); break;
                    case '\\': out.push_back('\\'); break;
                    case '/': out.push_back('/'); break;
                    case 'b': out.push_back('\b'); break;
                    case 'f': out.push_back('\f'); break;
                    case 'n': out.push_back('\n'); break;
                    case 'r': out.push_back('\r'); break;
                    case 't': out.push_back('\t'); break;
                    case 'u': {
                        if (end - p < 4) return false;
                        uint32_t cp = 0;
                        for (int j = 0; j < 4; ++j) {
                            int h = hex_val(p[j]);
                            if (h < 0) return false;
                            cp = (cp << 4) | (uint32_t)h;
                        }
                        p += 4;
                        if (cp >= 0xDC00 && cp <= 0xDFFF) {
                            if (strict_json) return false;
                        } else if (cp >= 0xD800 && cp <= 0xDBFF) {
                            if (end - p >= 6 && p[0] == '\\' && p[1] == 'u') {
                                uint32_t lo = 0;
                                bool ok = true;
                                for (int j = 0; j < 4; ++j) {
                                    int h = hex_val(p[2 + j]);
                                    if (h < 0) { ok = false; break; }
                                    lo = (lo << 4) | (uint32_t)h;
                                }
                                if (ok && lo >= 0xDC00 && lo <= 0xDFFF) {
                                    p += 6;
                                    cp = 0x10000 + (((cp - 0xD800) << 10) | (lo - 0xDC00));
                                } else if (strict_json) {
                                    return false;
                                }
                            } else if (strict_json) {
                                return false;
                            }
                        }
                        append_utf8(out, cp);
                        break;
                    }
                    default:
                        if (strict_json) return false;
                        out.push_back(e);
                        break;
                }
            } else {
                out.push_back((char)uc);
            }
        }
        if (p >= end || *p != '"') return false;
        ++p;
        if (strict_json && !is_valid_utf8(out)) return false;
        return true;
    }
    bool parse_val(JVal& v) {
        if (++depth > 64) return false;
        skip_ws();
        if (p >= end) { --depth; return false; }
        bool ok = false;
        char c = *p;
        if (c == '"') {
            v.type = JVal::J_STR;
            ok = parse_str(v.s);
        } else if (c == '{') {
            v.type = JVal::J_OBJ;
            ++p; skip_ws();
            if (p < end && *p == '}') { ++p; ok = true; }
            else {
                ok = false;
                std::unordered_set<std::string> seen_keys;
                while (p < end) {
                    skip_ws();
                    std::string k;
                    if (!parse_str(k)) break;
                    if (strict_json && !seen_keys.insert(k).second) break;
                    skip_ws();
                    if (p >= end || *p != ':') break;
                    ++p;
                    JVal child;
                    if (!parse_val(child)) break;
                    v.obj_ordered.emplace_back(std::move(k), std::move(child));
                    skip_ws();
                    if (p < end && *p == ',') { ++p; continue; }
                    if (p < end && *p == '}') { ++p; ok = true; break; }
                    break;
                }
            }
        } else if (c == '[') {
            v.type = JVal::J_ARR;
            ++p; skip_ws();
            if (p < end && *p == ']') { ++p; ok = true; }
            else {
                ok = false;
                while (p < end) {
                    JVal child;
                    if (!parse_val(child)) break;
                    v.arr.push_back(std::move(child));
                    skip_ws();
                    if (p < end && *p == ',') { ++p; continue; }
                    if (p < end && *p == ']') { ++p; ok = true; break; }
                    break;
                }
            }
        } else if (c == 't' && end - p >= 4 && memcmp(p, "true", 4) == 0) {
            v.type = JVal::J_BOOL; v.b = true; p += 4; ok = true;
        } else if (c == 'f' && end - p >= 5 && memcmp(p, "false", 5) == 0) {
            v.type = JVal::J_BOOL; v.b = false; p += 5; ok = true;
        } else if (c == 'n' && end - p >= 4 && memcmp(p, "null", 4) == 0) {
            v.type = JVal::J_NULL; p += 4; ok = true;
        } else if (c == '-' || (c >= '0' && c <= '9')) {
            const char* st = p;
            if (*p == '-') ++p;
            if (p >= end || *p < '0' || *p > '9') { ok = false; }
            else {
                bool has_frac = false, has_exp = false;
                if (*p == '0') {
                    ++p;
                    if (strict_json && p < end && *p >= '0' && *p <= '9') { ok = false; goto num_done; }
                } else {
                    while (p < end && *p >= '0' && *p <= '9') ++p;
                }
                if (p < end && *p == '.') {
                    has_frac = true; ++p;
                    if (p >= end || *p < '0' || *p > '9') { ok = false; goto num_done; }
                    while (p < end && *p >= '0' && *p <= '9') ++p;
                }
                if (p < end && (*p == 'e' || *p == 'E')) {
                    has_exp = true; ++p;
                    if (p < end && (*p == '+' || *p == '-')) ++p;
                    if (p >= end || *p < '0' || *p > '9') { ok = false; goto num_done; }
                    while (p < end && *p >= '0' && *p <= '9') ++p;
                }
                {
                    std::string ns(st, p - st);
                    if (strict_json && ns.size() > 64) { ok = false; goto num_done; }
                    char* ep = nullptr;
                    double dv = strtod(ns.c_str(), &ep);
                    if (strict_json && (!std::isfinite(dv) || ep != ns.c_str() + ns.size())) {
                        ok = false; goto num_done;
                    }
                    v.type = JVal::J_NUM;
                    v.raw_num = ns;
                    v.d = dv;
                    if (!has_frac && !has_exp) {
                        char* iep = nullptr;
                        errno = 0;
                        long long iv = strtoll(ns.c_str(), &iep, 10);
                        v.i = (int64_t)iv;
                        v.is_int_lit = (errno == 0 && iep == ns.c_str() + ns.size());
                    } else {
                        v.i = (dv >= -9223372036854775808.0 && dv < 9223372036854775808.0) ? (int64_t)dv : 0;
                        v.is_int_lit = false;
                    }
                    ok = true;
                }
            }
            num_done:;
        }
        --depth;
        return ok;
    }
};

static inline bool parse_json(const std::string& src, JVal& out, bool strict = false) {
    JParser jp{src.data(), src.data() + src.size(), 0, strict};
    if (!jp.parse_val(out)) return false;
    jp.skip_ws();
    return jp.p == jp.end;
}

/* ============================================================================
 * GPT-2 ByteLevel BPE Inverse Mapping & Compressed Vocabulary Byte-Trie
 * ============================================================================ */
struct VocabTrie {
    struct Node {
        int32_t tok_id = -1;
        /* Compact sorted edge list (avg branching factor ~2 -> tiny & cache-friendly!) */
        std::vector<std::pair<uint8_t, int32_t>> edges;
    };
    std::vector<Node> nodes;
    std::vector<std::string> tok_bytes; /* raw decoded bytes for every tok_id in [0..V-1] */
    int32_t vocab_size = 0;
    int32_t eos_ids[4] = {-1, -1, -1, -1};
    int32_t num_eos = 0;

    static void build_unicode_to_byte(int16_t u2b[512]) {
        for (int i = 0; i < 512; ++i) u2b[i] = -1;
        bool direct[256] = {};
        for (int b = 33; b <= 126; ++b) direct[b] = true;
        for (int b = 161; b <= 172; ++b) direct[b] = true;
        for (int b = 174; b <= 255; ++b) direct[b] = true;
        for (int b = 0; b < 256; ++b) {
            if (direct[b]) u2b[b] = (int16_t)b;
        }
        int n = 0;
        for (int b = 0; b < 256; ++b) {
            if (!direct[b]) {
                u2b[256 + n] = (int16_t)b;
                ++n;
            }
        }
    }

    static bool decode_byte_level_token(const std::string& utf8_tok, const int16_t u2b[512], std::string& out) {
        out.clear();
        const uint8_t* s = reinterpret_cast<const uint8_t*>(utf8_tok.data());
        size_t n = utf8_tok.size(), i = 0;
        while (i < n) {
            uint32_t cp = 0;
            if ((s[i] & 0x80) == 0) {
                cp = s[i++];
            } else if ((s[i] & 0xE0) == 0xC0 && i + 1 < n) {
                cp = ((uint32_t)(s[i] & 0x1F) << 6) | (uint32_t)(s[i + 1] & 0x3F);
                i += 2;
            } else if ((s[i] & 0xF0) == 0xE0 && i + 2 < n) {
                cp = ((uint32_t)(s[i] & 0x0F) << 12) | ((uint32_t)(s[i + 1] & 0x3F) << 6) | (uint32_t)(s[i + 2] & 0x3F);
                i += 3;
            } else if ((s[i] & 0xF8) == 0xF0 && i + 3 < n) {
                cp = ((uint32_t)(s[i] & 0x07) << 18) | ((uint32_t)(s[i + 1] & 0x3F) << 12) |
                     ((uint32_t)(s[i + 2] & 0x3F) << 6) | (uint32_t)(s[i + 3] & 0x3F);
                i += 4;
            } else {
                return false;
            }
            if (cp < 512 && u2b[cp] >= 0) {
                out.push_back((char)u2b[cp]);
            } else {
                /* Fallback: emit raw UTF-8 bytes */
                JParser::append_utf8(out, cp);
            }
        }
        return !out.empty();
    }

    bool load_from_tokenizer_json(const std::string& model_dir, int32_t V, const int32_t* eos, int32_t n_eos) {
        vocab_size = V;
        num_eos = std::min(n_eos, 4);
        for (int i = 0; i < num_eos; ++i) eos_ids[i] = eos[i];
        tok_bytes.assign(V, std::string());
        nodes.clear();
        nodes.emplace_back(); /* root = 0 */

        std::ifstream f(model_dir + "/tokenizer.json");
        if (!f.is_open()) return false;
        std::stringstream ss; ss << f.rdbuf();
        std::string raw = ss.str();

        int16_t u2b[512];
        build_unicode_to_byte(u2b);

        /* Fast targeted scan of `"vocab":{...}` as a JSON key inside `"model"` (avoids matching string values!). */
        auto find_obj_key_brace = [&](size_t start, const char* key) -> size_t {
            size_t klen = strlen(key);
            size_t pos = start;
            while ((pos = raw.find(key, pos)) != std::string::npos) {
                size_t p = pos + klen;
                while (p < raw.size() && (raw[p] == ' ' || raw[p] == '\t' || raw[p] == '\n' || raw[p] == '\r')) ++p;
                if (p < raw.size() && raw[p] == ':') {
                    ++p;
                    while (p < raw.size() && (raw[p] == ' ' || raw[p] == '\t' || raw[p] == '\n' || raw[p] == '\r')) ++p;
                    if (p < raw.size() && raw[p] == '{') return p;
                }
                pos += klen;
            }
            return std::string::npos;
        };
        size_t mbrace = find_obj_key_brace(0, "\"model\"");
        size_t brace = find_obj_key_brace(mbrace == std::string::npos ? 0 : mbrace, "\"vocab\"");
        if (brace == std::string::npos) return false;

        auto is_eos_tid = [&](int32_t t) -> bool {
            for (int ei = 0; ei < num_eos; ++ei) {
                if (eos_ids[ei] == t) return true;
            }
            return false;
        };

        JParser jp{raw.data() + brace + 1, raw.data() + raw.size(), 0};
        std::string key, decoded;
        while (jp.p < jp.end) {
            jp.skip_ws();
            if (jp.p >= jp.end || *jp.p == '}') break;
            if (!jp.parse_str(key)) return false;
            jp.skip_ws();
            if (jp.p >= jp.end || *jp.p != ':') return false;
            ++jp.p;
            jp.skip_ws();
            char* next_p = nullptr;
            long tid = strtol(jp.p, &next_p, 10);
            if (next_p == jp.p) return false;
            jp.p = next_p;
            /* Never insert EOS tokens into the text byte-trie: EOS is allowed ONLY at accepting states -> DONE! */
            if (tid >= 0 && tid < V && !is_eos_tid((int32_t)tid)) {
                if (decode_byte_level_token(key, u2b, decoded)) {
                    tok_bytes[tid] = decoded;
                    int32_t cur = 0;
                    for (uint8_t b : decoded) {
                        int32_t nxt = -1;
                        for (const auto& e : nodes[cur].edges) {
                            if (e.first == b) { nxt = e.second; break; }
                        }
                        if (nxt < 0) {
                            nxt = (int32_t)nodes.size();
                            nodes[cur].edges.emplace_back(b, nxt);
                            nodes.emplace_back();
                        }
                        cur = nxt;
                    }
                    nodes[cur].tok_id = (int32_t)tid;
                }
            }
            jp.skip_ws();
            if (jp.p < jp.end && *jp.p == ',') { ++jp.p; continue; }
            if (jp.p < jp.end && *jp.p == '}') { ++jp.p; break; }
        }
        return nodes.size() > 100;
    }
};

/* ============================================================================
 * Byte-Level NFA -> Subset-Construction Minimal Live-Pruned DFA
 * ============================================================================ */
struct ByteDfa {
    int32_t num_states = 0;
    int32_t start_state = 0;
    std::vector<int16_t> trans;   /* [num_states * 256], -1 = dead */
    std::vector<uint8_t> accept;  /* [num_states], 1 = accepting */
};

struct NfaBuilder {
    struct Edge {
        int16_t sym; /* -1 = epsilon, 0..255 = byte */
        int32_t to;
    };
    std::vector<std::vector<Edge>> adj;
    size_t edge_count = 0;
    bool aborted = false;

    int32_t new_state() {
        if (aborted || (int32_t)adj.size() >= AS_FSM_MAX_NFA_STATES) {
            aborted = true;
            return adj.empty() ? (adj.emplace_back(), 0) : 0;
        }
        int32_t id = (int32_t)adj.size();
        adj.emplace_back();
        return id;
    }
    void add_edge_raw(int32_t u, int16_t sym, int32_t v) {
        if (aborted || edge_count >= AS_FSM_MAX_NFA_EDGES) { aborted = true; return; }
        adj[u].push_back({sym, v});
        ++edge_count;
    }
    void add_eps(int32_t u, int32_t v) { add_edge_raw(u, -1, v); }
    void add_byte(int32_t u, uint8_t b, int32_t v) { add_edge_raw(u, (int16_t)b, v); }
    void add_range(int32_t u, uint8_t lo, uint8_t hi, int32_t v) {
        for (int b = lo; b <= hi && !aborted; ++b) add_edge_raw(u, (int16_t)b, v);
    }
    void add_hex_digit(int32_t u, int32_t v) {
        add_range(u, '0', '9', v);
        add_range(u, 'a', 'f', v);
        add_range(u, 'A', 'F', v);
    }
    void add_literal(int32_t u, const std::string& lit, int32_t v) {
        if (aborted) return;
        if (lit.empty()) { add_eps(u, v); return; }
        int32_t cur = u;
        for (size_t i = 0; i < lit.size() && !aborted; ++i) {
            int32_t nxt = (i + 1 == lit.size()) ? v : new_state();
            add_byte(cur, (uint8_t)lit[i], nxt);
            cur = nxt;
        }
    }
    /* Bounded optional JSON whitespace (at most 1 space or newline: prevents infinite whitespace self-loops!) */
    void add_ws(int32_t u, int32_t v) {
        add_eps(u, v);
        add_byte(u, ' ', v);
        add_byte(u, '\n', v);
    }
    /* Exact RFC 8259 + strict RFC 3629 UTF-8 JSON string character (zero overlongs, zero surrogates, <= U+10FFFF) */
    void add_json_str_char(int32_t u, int32_t v) {
        if (aborted) return;
        /* Printable ASCII 0x20..0x7E except '"' (0x22) and '\\' (0x5C) */
        for (int b = 0x20; b <= 0x7E && !aborted; ++b) {
            if (b != '"' && b != '\\') add_byte(u, (uint8_t)b, v);
        }
        /* Strict 2-byte UTF-8: C2..DF 80..BF */
        int32_t u2 = new_state();
        add_range(u, 0xC2, 0xDF, u2);
        add_range(u2, 0x80, 0xBF, v);

        /* Strict 3-byte UTF-8:
         *   E0      A0..BF 80..BF  (no overlong)
         *   E1..EC  80..BF 80..BF
         *   ED      80..9F 80..BF  (no UTF-16 surrogates U+D800..U+DFFF)
         *   EE..EF  80..BF 80..BF */
        int32_t u3_e0 = new_state(), u3_mid = new_state(), u3_ed = new_state(), u3_tail = new_state();
        add_byte(u, 0xE0, u3_e0);
        add_range(u3_e0, 0xA0, 0xBF, u3_tail);
        add_range(u, 0xE1, 0xEC, u3_mid);
        add_range(u, 0xEE, 0xEF, u3_mid);
        add_range(u3_mid, 0x80, 0xBF, u3_tail);
        add_byte(u, 0xED, u3_ed);
        add_range(u3_ed, 0x80, 0x9F, u3_tail);
        add_range(u3_tail, 0x80, 0xBF, v);

        /* Strict 4-byte UTF-8:
         *   F0      90..BF 80..BF 80..BF  (no overlong)
         *   F1..F3  80..BF 80..BF 80..BF
         *   F4      80..8F 80..BF 80..BF  (<= U+10FFFF) */
        int32_t u4_f0 = new_state(), u4_mid = new_state(), u4_f4 = new_state();
        int32_t u4_t1 = new_state(), u4_t2 = new_state();
        add_byte(u, 0xF0, u4_f0);
        add_range(u4_f0, 0x90, 0xBF, u4_t1);
        add_range(u, 0xF1, 0xF3, u4_mid);
        add_range(u4_mid, 0x80, 0xBF, u4_t1);
        add_byte(u, 0xF4, u4_f4);
        add_range(u4_f4, 0x80, 0x8F, u4_t1);
        add_range(u4_t1, 0x80, 0xBF, u4_t2);
        add_range(u4_t2, 0x80, 0xBF, v);

        /* Standard JSON escape sequences + \uXXXX */
        int32_t esc = new_state();
        add_byte(u, '\\', esc);
        const char* esc_chars = "\"\\/bfnrt";
        for (const char* ec = esc_chars; *ec && !aborted; ++ec) add_byte(esc, (uint8_t)*ec, v);
        int32_t hx0 = new_state(), hx1 = new_state(), hx2 = new_state(), hx3 = new_state();
        add_byte(esc, 'u', hx0);
        add_hex_digit(hx0, hx1);
        add_hex_digit(hx1, hx2);
        add_hex_digit(hx2, hx3);
        add_hex_digit(hx3, v);
    }
    void add_json_string(int32_t u, int32_t v, int min_len = 0, int max_len = -1) {
        if (aborted) return;
        int32_t body = new_state();
        add_byte(u, '"', body);
        int32_t cur = body;
        for (int i = 0; i < min_len && !aborted; ++i) {
            int32_t nxt = new_state();
            add_json_str_char(cur, nxt);
            cur = nxt;
        }
        if (max_len >= min_len) {
            int32_t end_q = new_state();
            add_eps(cur, end_q);
            for (int i = min_len; i < max_len && !aborted; ++i) {
                int32_t nxt = new_state();
                add_json_str_char(cur, nxt);
                add_eps(nxt, end_q);
                cur = nxt;
            }
            add_byte(end_q, '"', v);
        } else {
            add_json_str_char(cur, cur);
            add_byte(cur, '"', v);
        }
    }
    void add_json_integer(int32_t u, int32_t v) {
        int32_t sign = new_state();
        add_eps(u, sign);
        add_byte(u, '-', sign);
        add_byte(sign, '0', v);
        int32_t nz = new_state();
        add_range(sign, '1', '9', nz);
        add_range(nz, '0', '9', nz);
        add_eps(nz, v);
    }
    void add_json_number(int32_t u, int32_t v) {
        int32_t after_int = new_state();
        add_json_integer(u, after_int);
        int32_t after_frac = new_state();
        add_eps(after_int, after_frac);
        int32_t dot = new_state(), frac = new_state();
        add_byte(after_int, '.', dot);
        add_range(dot, '0', '9', frac);
        add_range(frac, '0', '9', frac);
        add_eps(frac, after_frac);
        add_eps(after_frac, v);
        int32_t e0 = new_state(), e1 = new_state(), e2 = new_state();
        add_byte(after_frac, 'e', e0);
        add_byte(after_frac, 'E', e0);
        add_eps(e0, e1);
        add_byte(e0, '+', e1);
        add_byte(e0, '-', e1);
        add_range(e1, '0', '9', e2);
        add_range(e2, '0', '9', e2);
        add_eps(e2, v);
    }
    void add_json_boolean(int32_t u, int32_t v) {
        add_literal(u, "true", v);
        add_literal(u, "false", v);
    }
    void add_json_null(int32_t u, int32_t v) {
        add_literal(u, "null", v);
    }
    static std::string json_escape_str(const std::string& raw) {
        std::string out = "\"";
        for (unsigned char c : raw) {
            if (c == '"') out += "\\\"";
            else if (c == '\\') out += "\\\\";
            else if (c == '\b') out += "\\b";
            else if (c == '\f') out += "\\f";
            else if (c == '\n') out += "\\n";
            else if (c == '\r') out += "\\r";
            else if (c == '\t') out += "\\t";
            else if (c < 0x20) {
                char buf[8];
                snprintf(buf, sizeof(buf), "\\u%04x", (unsigned)c);
                out += buf;
            } else {
                out.push_back((char)c);
            }
        }
        out.push_back('"');
        return out;
    }
    bool add_const_jval(int32_t u, const JVal& val, int32_t v) {
        if (aborted) return false;
        if (val.type == JVal::J_STR) { add_literal(u, json_escape_str(val.s), v); return !aborted; }
        if (val.type == JVal::J_NUM) {
            if (val.raw_num.empty() || !std::isfinite(val.d)) return false;
            add_literal(u, val.raw_num, v);
            return !aborted;
        }
        if (val.type == JVal::J_BOOL) { add_literal(u, val.b ? "true" : "false", v); return !aborted; }
        if (val.type == JVal::J_NULL) { add_literal(u, "null", v); return !aborted; }
        return false;
    }
    /* General valid JSON value (bounded recursion depth for `json_object` mode) */
    void add_generic_json_val(int32_t u, int32_t v, int depth) {
        if (aborted) return;
        add_json_string(u, v);
        add_json_number(u, v);
        add_json_boolean(u, v);
        add_json_null(u, v);
        if (depth > 0) {
            add_generic_json_object(u, v, depth - 1);
            add_generic_json_array(u, v, depth - 1);
        }
    }
    /* RFC 8259 JSON array: strictly forbids trailing commas! */
    void add_generic_json_array(int32_t u, int32_t v, int depth) {
        if (aborted) return;
        int32_t s1 = new_state(), s_empty = new_state(), s_v0 = new_state();
        int32_t s_after = new_state(), s_comma = new_state(), s_next = new_state();
        add_byte(u, '[', s1);
        add_ws(s1, s_empty);
        add_byte(s_empty, ']', v); /* empty array [] */
        add_eps(s_empty, s_v0);
        add_generic_json_val(s_v0, s_after, depth);
        add_ws(s_after, s_comma);
        add_byte(s_comma, ']', v);
        add_byte(s_comma, ',', s_next);
        add_ws(s_next, s_v0); /* after ',', MUST emit another item, never ']'! */
    }
    /* RFC 8259 JSON object: strictly forbids trailing commas! */
    void add_generic_json_object(int32_t u, int32_t v, int depth) {
        if (aborted) return;
        int32_t s1 = new_state(), s_empty = new_state(), s_k0 = new_state(), s_k1 = new_state();
        int32_t s_col = new_state(), s_v0 = new_state(), s_v1 = new_state();
        int32_t s_after = new_state(), s_end = new_state(), s_next = new_state();
        add_byte(u, '{', s1);
        add_ws(s1, s_empty);
        add_byte(s_empty, '}', v); /* empty object {} */
        add_eps(s_empty, s_k0);
        add_json_string(s_k0, s_k1);
        add_ws(s_k1, s_col);
        add_byte(s_col, ':', s_v0);
        add_ws(s_v0, s_v1);
        add_generic_json_val(s_v1, s_after, depth);
        add_ws(s_after, s_end);
        add_byte(s_end, '}', v);
        add_byte(s_end, ',', s_next);
        add_ws(s_next, s_k0); /* after ',', MUST emit another key:val pair, never '}'! */
    }

    /* Exact decimal-lexeme integer check: NEVER relies on rounded IEEE-754 double!
     * Rejects fractional literals like 1.0000000000000001 that round to 1.0 in double. */
    static bool is_exact_int(const JVal& jv, int64_t& out) {
        if (jv.type != JVal::J_NUM || jv.raw_num.empty()) return false;
        if (jv.is_int_lit) { out = jv.i; return true; }
        const std::string& s = jv.raw_num;
        size_t i = 0, n = s.size();
        bool neg = false;
        if (i < n && s[i] == '-') { neg = true; ++i; }
        std::string digits;
        while (i < n && s[i] >= '0' && s[i] <= '9') digits.push_back(s[i++]);
        int64_t frac_len = 0;
        if (i < n && s[i] == '.') {
            ++i;
            while (i < n && s[i] >= '0' && s[i] <= '9') { digits.push_back(s[i++]); ++frac_len; }
        }
        int64_t exp10 = 0;
        if (i < n && (s[i] == 'e' || s[i] == 'E')) {
            ++i;
            bool eneg = false;
            if (i < n && (s[i] == '+' || s[i] == '-')) { eneg = (s[i] == '-'); ++i; }
            while (i < n && s[i] >= '0' && s[i] <= '9') {
                if (exp10 < 1000000) exp10 = exp10 * 10 + (s[i] - '0');
                ++i;
            }
            if (eneg) exp10 = -exp10;
        }
        if (i != n || digits.empty()) return false;
        /* Strip leading zeros and trailing zeros to get canonical significant integer scale. */
        size_t first_nz = 0;
        while (first_nz < digits.size() && digits[first_nz] == '0') ++first_nz;
        if (first_nz == digits.size()) { out = 0; return true; }
        size_t last_nz = digits.size();
        while (last_nz > first_nz && digits[last_nz - 1] == '0') --last_nz;
        int64_t trailing_z = (int64_t)(digits.size() - last_nz);
        int64_t scale = exp10 - frac_len + trailing_z;
        if (scale < 0) return false; /* non-zero fractional digit remains! */
        if ((int64_t)(last_nz - first_nz) + scale > 18) return false;
        uint64_t mag = 0;
        for (size_t k = first_nz; k < last_nz; ++k) mag = mag * 10ULL + (uint64_t)(digits[k] - '0');
        for (int64_t z = 0; z < scale; ++z) mag *= 10ULL;
        if (mag > 9007199254740992ULL) return false;
        out = neg ? -(int64_t)mag : (int64_t)mag;
        return true;
    }

    static bool is_valid_json_type_name(const std::string& tp) {
        return tp == "string" || tp == "number" || tp == "integer" ||
               tp == "boolean" || tp == "null" || tp == "array" || tp == "object";
    }

    static bool is_annotation_keyword(const std::string& k) {
        return k == "title" || k == "description" || k == "default" ||
               k == "$schema" || k == "examples" || k == "$comment" || k == "$id";
    }

    static bool is_supported_keyword(const std::string& k) {
        return k == "type" || k == "properties" || k == "required" ||
               k == "additionalProperties" || k == "items" ||
               k == "minItems" || k == "maxItems" || k == "enum" ||
               k == "const" || k == "anyOf" || k == "minLength" ||
               k == "maxLength" || is_annotation_keyword(k);
    }

    static bool value_matches_type(const JVal& val, const std::string& tp) {
        if (tp == "string")  return val.type == JVal::J_STR;
        if (tp == "boolean") return val.type == JVal::J_BOOL;
        if (tp == "null")    return val.type == JVal::J_NULL;
        if (tp == "number")  return val.type == JVal::J_NUM;
        if (tp == "integer") { int64_t tmp = 0; return is_exact_int(val, tmp); }
        return false;
    }

    /* Validate EVERY entry of a `type` declaration before matching so invalid trailing entries never pass! */
    static bool value_matches_type_decl(const JVal& val, const JVal* tpv) {
        if (!tpv) return true;
        if (tpv->type == JVal::J_STR) {
            return is_valid_json_type_name(tpv->s) && value_matches_type(val, tpv->s);
        }
        if (tpv->type == JVal::J_ARR && !tpv->arr.empty()) {
            for (const auto& el : tpv->arr) {
                if (el.type != JVal::J_STR || !is_valid_json_type_name(el.s)) return false;
            }
            for (const auto& el : tpv->arr) {
                if (value_matches_type(val, el.s)) return true;
            }
            return false;
        }
        return false;
    }

    bool compile_typed_branch(const JVal& sch, const std::string& tp, int32_t u, int32_t v, int depth) {
        if (aborted) return false;
        if (tp == "string") {
            int64_t minl = 0, maxl = -1;
            if (const JVal* ml = sch.find("minLength")) {
                if (!is_exact_int(*ml, minl) || minl < 0 || minl > 32) return false;
            }
            if (const JVal* xl = sch.find("maxLength")) {
                if (!is_exact_int(*xl, maxl) || maxl < 0 || maxl > 32) return false;
            }
            if (maxl >= 0 && minl > maxl) return false;
            add_json_string(u, v, (int)minl, (int)maxl);
            return !aborted;
        }
        if (tp == "integer") { add_json_integer(u, v); return !aborted; }
        if (tp == "number")  { add_json_number(u, v);  return !aborted; }
        if (tp == "boolean") { add_json_boolean(u, v); return !aborted; }
        if (tp == "null")    { add_json_null(u, v);    return !aborted; }
        if (tp == "array") {
            const JVal* items = sch.find("items");
            if (items && items->type != JVal::J_OBJ) return false;
            int64_t min_it = 0, max_it = -1;
            if (const JVal* mi = sch.find("minItems")) {
                if (!is_exact_int(*mi, min_it) || min_it < 0 || min_it > 16) return false;
            }
            if (const JVal* xi = sch.find("maxItems")) {
                if (!is_exact_int(*xi, max_it) || max_it < 0 || max_it > 16) return false;
            }
            if (max_it >= 0 && min_it > max_it) return false;
            int32_t s_open = new_state(), s_ws0 = new_state();
            add_byte(u, '[', s_open);
            add_ws(s_open, s_ws0);
            auto emit_item = [&](int32_t a, int32_t b) -> bool {
                if (aborted) return false;
                if (items) return compile_schema_node(*items, a, b, depth + 1);
                add_generic_json_val(a, b, 1);
                return !aborted;
            };
            if (min_it == 0 && max_it < 0) {
                /* Zero or more items: separate s_ws0 (allows ']') from s_item_req (post-comma, NO ']')! */
                add_byte(s_ws0, ']', v);
                int32_t s_item_req = new_state(), s_after = new_state(), s_w1 = new_state(), s_com = new_state();
                add_eps(s_ws0, s_item_req);
                if (!emit_item(s_item_req, s_after)) return false;
                add_ws(s_after, s_w1);
                add_byte(s_w1, ']', v);
                add_byte(s_w1, ',', s_com);
                add_ws(s_com, s_item_req);
            } else {
                int32_t cur = s_ws0;
                if (min_it == 0) add_byte(cur, ']', v);
                for (int k = 0; k < (int)min_it && !aborted; ++k) {
                    if (k > 0) {
                        int32_t s_w = new_state(), s_c = new_state(), s_n = new_state();
                        add_ws(cur, s_w); add_byte(s_w, ',', s_c); add_ws(s_c, s_n); cur = s_n;
                    }
                    int32_t nxt = new_state();
                    if (!emit_item(cur, nxt)) return false;
                    cur = nxt;
                }
                if (max_it < 0) {
                    int32_t s_w = new_state(), s_c = new_state(), s_n = new_state();
                    add_ws(cur, s_w);
                    add_byte(s_w, ']', v);
                    add_byte(s_w, ',', s_c);
                    add_ws(s_c, s_n);
                    if (!emit_item(s_n, cur)) return false;
                } else if (max_it == 0) {
                    /* min_it == 0 && max_it == 0 -> empty array [] only (already handled above) */
                } else {
                    int32_t s_close = new_state();
                    if (min_it > 0) add_ws(cur, s_close);
                    for (int k = (int)min_it; k < (int)max_it && !aborted; ++k) {
                        int32_t s_w = new_state(), s_c = new_state(), s_n = new_state(), nxt = new_state();
                        if (k > 0) {
                            add_ws(cur, s_w); add_byte(s_w, ',', s_c); add_ws(s_c, s_n);
                        } else {
                            add_eps(cur, s_n);
                        }
                        if (!emit_item(s_n, nxt)) return false;
                        add_ws(nxt, s_close);
                        cur = nxt;
                    }
                    add_byte(s_close, ']', v);
                }
            }
            return !aborted;
        }
        if (tp == "object") {
            const JVal* ap = sch.find("additionalProperties");
            const JVal* props = sch.find("properties");
            if (props) {
                if (props->type != JVal::J_OBJ) return false;
                if (ap && !(ap->type == JVal::J_BOOL && !ap->b)) return false;
            }
            if (!props || props->obj_ordered.empty()) {
                if (const JVal* rq = sch.find("required")) {
                    if (rq->type != JVal::J_ARR || !rq->arr.empty()) return false;
                }
                if (ap && ap->type == JVal::J_BOOL && !ap->b) {
                    int32_t s1 = new_state(), s2 = new_state();
                    add_byte(u, '{', s1); add_ws(s1, s2); add_byte(s2, '}', v);
                    return !aborted;
                }
                if (ap && !(ap->type == JVal::J_BOOL && ap->b)) return false;
                add_generic_json_object(u, v, 2);
                return !aborted;
            }
            if (props->obj_ordered.size() > AS_FSM_MAX_PROPS) return false;
            /* Collect required set in O(P + R); reject any required key missing from properties! */
            std::unordered_map<std::string, size_t> prop_idx;
            prop_idx.reserve(props->obj_ordered.size() * 2 + 1);
            for (size_t i = 0; i < props->obj_ordered.size(); ++i) {
                prop_idx[props->obj_ordered[i].first] = i;
            }
            std::vector<bool> is_req(props->obj_ordered.size(), false);
            if (const JVal* rq = sch.find("required")) {
                if (rq->type != JVal::J_ARR || rq->arr.size() > AS_FSM_MAX_PROPS) return false;
                for (const auto& rname : rq->arr) {
                    if (rname.type != JVal::J_STR) return false;
                    auto it = prop_idx.find(rname.s);
                    if (it == prop_idx.end()) return false;
                    is_req[it->second] = true;
                }
            }
            int32_t cur_empty = new_state();
            int32_t cur_nonempty = -1;
            add_byte(u, '{', cur_empty);
            for (size_t i = 0; i < props->obj_ordered.size() && !aborted; ++i) {
                const std::string& pname = props->obj_ordered[i].first;
                const JVal& psch = props->obj_ordered[i].second;
                int32_t s_k0 = new_state();
                if (cur_empty >= 0) add_ws(cur_empty, s_k0);
                if (cur_nonempty >= 0) {
                    int32_t s_w = new_state(), s_c = new_state();
                    add_ws(cur_nonempty, s_w);
                    add_byte(s_w, ',', s_c);
                    add_ws(s_c, s_k0);
                }
                int32_t s_k1 = new_state(), s_w1 = new_state(), s_col = new_state(), s_v0 = new_state(), s_after = new_state();
                add_literal(s_k0, json_escape_str(pname), s_k1);
                add_ws(s_k1, s_w1);
                add_byte(s_w1, ':', s_col);
                add_ws(s_col, s_v0);
                if (!compile_schema_node(psch, s_v0, s_after, depth + 1)) return false;
                if (is_req[i]) {
                    cur_empty = -1;
                    cur_nonempty = s_after;
                } else {
                    int32_t merged_ne = new_state();
                    add_eps(s_after, merged_ne);
                    if (cur_nonempty >= 0) add_eps(cur_nonempty, merged_ne);
                    cur_nonempty = merged_ne;
                }
            }
            int32_t s_end = new_state();
            if (cur_empty >= 0) add_ws(cur_empty, s_end);
            if (cur_nonempty >= 0) add_ws(cur_nonempty, s_end);
            add_byte(s_end, '}', v);
            return !aborted;
        }
        return false;
    }

    bool compile_schema_node(const JVal& sch, int32_t u, int32_t v, int depth) {
        if (aborted || depth > AS_FSM_MAX_DEPTH || sch.type != JVal::J_OBJ) return false;
        /* Strict fail-closed keyword validation: reject ANY unsupported constraint keyword! */
        for (const auto& kv : sch.obj_ordered) {
            if (!is_supported_keyword(kv.first)) return false;
        }
        const JVal* cv  = sch.find("const");
        const JVal* en  = sch.find("enum");
        const JVal* ao  = sch.find("anyOf");
        const JVal* tpv = sch.find("type");
        int combo_cnt = (cv ? 1 : 0) + (en ? 1 : 0) + (ao ? 1 : 0);
        if (combo_cnt > 1) return false;
        if (ao) {
            for (const auto& kv : sch.obj_ordered) {
                if (kv.first != "anyOf" && !is_annotation_keyword(kv.first)) return false;
            }
            if (ao->type != JVal::J_ARR || ao->arr.empty()) return false;
            for (const auto& sub : ao->arr) {
                if (!compile_schema_node(sub, u, v, depth + 1)) return false;
            }
            return !aborted;
        }
        if (cv) {
            for (const auto& kv : sch.obj_ordered) {
                if (kv.first != "const" && kv.first != "type" && !is_annotation_keyword(kv.first)) return false;
            }
            if (!value_matches_type_decl(*cv, tpv)) return false;
            return add_const_jval(u, *cv, v);
        }
        if (en) {
            for (const auto& kv : sch.obj_ordered) {
                if (kv.first != "enum" && kv.first != "type" && !is_annotation_keyword(kv.first)) return false;
            }
            if (en->type != JVal::J_ARR || en->arr.empty()) return false;
            for (const auto& ev : en->arr) {
                if (!value_matches_type_decl(ev, tpv)) return false;
                if (!add_const_jval(u, ev, v)) return false;
            }
            return !aborted;
        }
        if (tpv) {
            std::vector<std::string> types;
            if (tpv->type == JVal::J_STR) {
                types.push_back(tpv->s);
            } else if (tpv->type == JVal::J_ARR && !tpv->arr.empty()) {
                for (const auto& el : tpv->arr) {
                    if (el.type != JVal::J_STR) return false;
                    types.push_back(el.s);
                }
            } else {
                return false;
            }
            auto has_t = [&](const char* t) {
                for (const auto& s : types) if (s == t) return true;
                return false;
            };
            if ((sch.has("minLength") || sch.has("maxLength")) && !has_t("string")) return false;
            if ((sch.has("items") || sch.has("minItems") || sch.has("maxItems")) && !has_t("array")) return false;
            if ((sch.has("properties") || sch.has("required") || sch.has("additionalProperties")) && !has_t("object")) return false;
            for (const auto& t : types) {
                if (!compile_typed_branch(sch, t, u, v, depth)) return false;
            }
            return !aborted;
        }
        if (sch.has("properties")) {
            if (sch.has("minLength") || sch.has("maxLength") || sch.has("items") || sch.has("minItems") || sch.has("maxItems")) {
                return false;
            }
            return compile_typed_branch(sch, "object", u, v, depth);
        }
        return false;
    }

    /* Subset Construction (NFA -> DFA) + Backward Live-State Pruning (fail-closed on work/state cap) */
    bool build_dfa(int32_t nfa_start, int32_t nfa_accept, ByteDfa& out) {
        if (aborted) return false;
        int32_t N = (int32_t)adj.size();
        if (N <= 0 || N > AS_FSM_MAX_NFA_STATES) return false;
        int32_t words = (N + 63) >> 6;
        using BitSet = std::vector<uint64_t>;
        size_t work = 0;

        auto eps_closure = [&](BitSet bs, bool& ok) -> BitSet {
            std::vector<int32_t> stk;
            for (int32_t w = 0; w < words; ++w) {
                uint64_t m = bs[w];
                while (m) {
                    int b = __builtin_ctzll(m);
                    stk.push_back((w << 6) + b);
                    m &= m - 1;
                }
            }
            while (!stk.empty()) {
                if (++work > AS_FSM_MAX_DFA_WORK) { ok = false; return bs; }
                int32_t u = stk.back(); stk.pop_back();
                for (const auto& e : adj[u]) {
                    if (e.sym == -1) {
                        int32_t w = e.to >> 6, bit = e.to & 63;
                        if (!(bs[w] & (1ULL << bit))) {
                            bs[w] |= (1ULL << bit);
                            stk.push_back(e.to);
                        }
                    }
                }
            }
            return bs;
        };

        struct BsHash {
            size_t operator()(const BitSet& b) const {
                uint64_t h = 1469598103934665603ULL;
                for (uint64_t x : b) { h ^= x; h *= 1099511628211ULL; }
                return (size_t)h;
            }
        };

        bool ok = true;
        BitSet init(words, 0);
        init[nfa_start >> 6] |= (1ULL << (nfa_start & 63));
        init = eps_closure(std::move(init), ok);
        if (!ok) return false;

        std::unordered_map<BitSet, int32_t, BsHash> state_id;
        std::vector<BitSet> states;
        std::vector<int16_t> raw_trans;
        std::vector<uint8_t> raw_acc;

        state_id[init] = 0;
        states.push_back(init);
        raw_trans.assign(256, (int16_t)-1);
        raw_acc.push_back((init[nfa_accept >> 6] & (1ULL << (nfa_accept & 63))) ? 1 : 0);

        std::vector<BitSet> next_by_byte(256);
        std::vector<uint8_t> byte_active(256);
        std::vector<uint8_t> active_bytes;

        for (size_t si = 0; si < states.size(); ++si) {
            if (states.size() > AS_FSM_MAX_STATES || work > AS_FSM_MAX_DFA_WORK) return false;
            active_bytes.clear();
            const BitSet& cur = states[si];
            for (int32_t w = 0; w < words; ++w) {
                uint64_t m = cur[w];
                while (m) {
                    int b = __builtin_ctzll(m);
                    int32_t u = (w << 6) + b;
                    m &= m - 1;
                    for (const auto& e : adj[u]) {
                        if (++work > AS_FSM_MAX_DFA_WORK) return false;
                        if (e.sym >= 0) {
                            uint8_t c = (uint8_t)e.sym;
                            if (!byte_active[c]) {
                                byte_active[c] = 1;
                                active_bytes.push_back(c);
                                next_by_byte[c].assign(words, 0);
                            }
                            next_by_byte[c][e.to >> 6] |= (1ULL << (e.to & 63));
                        }
                    }
                }
            }
            for (uint8_t c : active_bytes) {
                byte_active[c] = 0;
                BitSet nxt = eps_closure(std::move(next_by_byte[c]), ok);
                if (!ok) return false;
                auto it = state_id.find(nxt);
                int32_t nid;
                if (it == state_id.end()) {
                    nid = (int32_t)states.size();
                    if (nid >= AS_FSM_MAX_STATES) return false;
                    state_id[nxt] = nid;
                    raw_acc.push_back((nxt[nfa_accept >> 6] & (1ULL << (nfa_accept & 63))) ? 1 : 0);
                    raw_trans.resize((size_t)(nid + 1) * 256, (int16_t)-1);
                    states.push_back(std::move(nxt));
                } else {
                    nid = it->second;
                }
                raw_trans[si * 256 + c] = (int16_t)nid;
            }
        }

        /* Backward reachability pruning: keep ONLY states that can reach an accepting state! */
        int32_t S = (int32_t)states.size();
        std::vector<std::vector<int32_t>> rev_adj(S);
        for (int32_t s = 0; s < S; ++s) {
            for (int c = 0; c < 256; ++c) {
                int16_t t = raw_trans[(size_t)s * 256 + c];
                if (t >= 0) rev_adj[t].push_back(s);
            }
        }
        std::vector<uint8_t> live(S, 0);
        std::queue<int32_t> q;
        for (int32_t s = 0; s < S; ++s) {
            if (raw_acc[s]) { live[s] = 1; q.push(s); }
        }
        while (!q.empty()) {
            int32_t u = q.front(); q.pop();
            for (int32_t p : rev_adj[u]) {
                if (!live[p]) { live[p] = 1; q.push(p); }
            }
        }
        if (!live[0]) return false;

        std::vector<int16_t> remap(S, (int16_t)-1);
        int32_t live_cnt = 0;
        for (int32_t s = 0; s < S; ++s) {
            if (live[s]) remap[s] = (int16_t)(live_cnt++);
        }
        out.num_states = live_cnt;
        out.start_state = remap[0];
        out.trans.assign((size_t)live_cnt * 256, (int16_t)-1);
        out.accept.assign(live_cnt, 0);
        for (int32_t s = 0; s < S; ++s) {
            if (remap[s] < 0) continue;
            int32_t ns = remap[s];
            out.accept[ns] = raw_acc[s];
            for (int c = 0; c < 256; ++c) {
                int16_t t = raw_trans[(size_t)s * 256 + c];
                if (t >= 0 && remap[t] >= 0) out.trans[(size_t)ns * 256 + c] = remap[t];
            }
        }
        return live_cnt > 0;
    }
};

/* ============================================================================
 * GPU-Resident Compiled Schema Manager (Thread-Safe LRU + Refcount + Budget)
 * ============================================================================ */
struct CompiledSchema {
    bool valid = false;
    std::string key;
    uint32_t* d_bitmask = nullptr;
    int16_t*  d_next_state = nullptr;
    int32_t   num_states = 0;
    int32_t   mask_words = 0;
    int32_t   start_state = 0;
    int32_t   refcount = 0;
    uint64_t  last_used = 0;
    size_t    gpu_bytes = 0;
    std::vector<int16_t> h_next_state;
};

struct FsmManager {
    VocabTrie trie;
    bool trie_ready = false;
    std::mutex mu;
    CompiledSchema slots[AS_FSM_MAX_SCHEMAS];
    std::unordered_map<std::string, int32_t> cache;
    std::unordered_set<std::string> neg_cache;
    std::deque<std::string> neg_order;
    uint64_t clock_tick = 0;
    size_t total_gpu_bytes = 0;
    AsFsmGpuTable* d_tables = nullptr; /* [AS_FSM_MAX_SCHEMAS] on GPU */

    bool init(const std::string& model_dir, int32_t vocab_size, const int32_t* eos_ids, int32_t num_eos) {
        if (cudaMalloc(&d_tables, AS_FSM_MAX_SCHEMAS * sizeof(AsFsmGpuTable)) != cudaSuccess) return false;
        if (cudaMemset(d_tables, 0, AS_FSM_MAX_SCHEMAS * sizeof(AsFsmGpuTable)) != cudaSuccess ||
            cudaStreamSynchronize(nullptr) != cudaSuccess) {
            cudaFree(d_tables);
            d_tables = nullptr;
            return false;
        }
        trie_ready = trie.load_from_tokenizer_json(model_dir, vocab_size, eos_ids, num_eos);
        return trie_ready;
    }

    void destroy() {
        std::lock_guard<std::mutex> lk(mu);
        for (int i = 0; i < AS_FSM_MAX_SCHEMAS; ++i) {
            if (slots[i].d_bitmask) { cudaFree(slots[i].d_bitmask); slots[i].d_bitmask = nullptr; }
            if (slots[i].d_next_state) { cudaFree(slots[i].d_next_state); slots[i].d_next_state = nullptr; }
            slots[i].h_next_state.clear();
            slots[i].valid = false;
            slots[i].refcount = 0;
            slots[i].gpu_bytes = 0;
        }
        cache.clear();
        neg_cache.clear();
        neg_order.clear();
        total_gpu_bytes = 0;
        if (d_tables) { cudaFree(d_tables); d_tables = nullptr; }
    }

    void record_neg_locked(const std::string& key) {
        if (neg_cache.count(key)) return;
        if (neg_order.size() >= AS_FSM_NEG_CACHE_CAP) {
            neg_cache.erase(neg_order.front());
            neg_order.pop_front();
        }
        neg_cache.insert(key);
        neg_order.push_back(key);
    }

    int32_t evict_one_lru_locked() {
        int32_t victim = -1;
        uint64_t oldest = UINT64_MAX;
        for (int32_t i = 0; i < AS_FSM_MAX_SCHEMAS; ++i) {
            if (slots[i].valid && slots[i].refcount == 0 && slots[i].last_used < oldest) {
                oldest = slots[i].last_used;
                victim = i;
            }
        }
        if (victim < 0) return -1;
        cache.erase(slots[victim].key);
        if (slots[victim].d_bitmask) { cudaFree(slots[victim].d_bitmask); slots[victim].d_bitmask = nullptr; }
        if (slots[victim].d_next_state) { cudaFree(slots[victim].d_next_state); slots[victim].d_next_state = nullptr; }
        total_gpu_bytes -= slots[victim].gpu_bytes;
        slots[victim].h_next_state.clear();
        slots[victim].h_next_state.shrink_to_fit();
        slots[victim].key.clear();
        slots[victim].gpu_bytes = 0;
        slots[victim].valid = false;
        AsFsmGpuTable zero_gt{nullptr, nullptr, 0, 0, 0, 0};
        cudaMemcpy(d_tables + victim, &zero_gt, sizeof(AsFsmGpuTable), cudaMemcpyHostToDevice);
        cudaStreamSynchronize(nullptr);
        return victim;
    }

    void acquire_ref(int32_t sid) {
        std::lock_guard<std::mutex> lk(mu);
        if (sid >= 0 && sid < AS_FSM_MAX_SCHEMAS && slots[sid].valid) {
            slots[sid].refcount++;
            slots[sid].last_used = ++clock_tick;
        }
    }

    void release_ref(int32_t sid) {
        std::lock_guard<std::mutex> lk(mu);
        if (sid >= 0 && sid < AS_FSM_MAX_SCHEMAS && slots[sid].valid && slots[sid].refcount > 0) {
            slots[sid].refcount--;
        }
    }

    /* Role-aware canonical schema serializer:
     *   mode 0 = schema object (strip annotation keywords; recurse into "properties" as mode 1, "const"/"enum" as mode 2)
     *   mode 1 = property-name map (preserve ALL user property names verbatim; each value is a child schema -> mode 0!)
     *   mode 2 = literal value (preserve all keys/values verbatim, e.g. const/enum payloads). */
    static void canonicalize_schema_val(const JVal& v, std::string& out, int mode = 0) {
        switch (v.type) {
            case JVal::J_NULL: out += "null"; break;
            case JVal::J_BOOL: out += (v.b ? "true" : "false"); break;
            case JVal::J_NUM:  out += v.raw_num; break;
            case JVal::J_STR:  out += NfaBuilder::json_escape_str(v.s); break;
            case JVal::J_ARR:
                out.push_back('[');
                for (size_t i = 0; i < v.arr.size(); ++i) {
                    if (i) out.push_back(',');
                    canonicalize_schema_val(v.arr[i], out, mode == 2 ? 2 : 0);
                }
                out.push_back(']');
                break;
            case JVal::J_OBJ:
                out.push_back('{');
                bool first = true;
                for (const auto& kv : v.obj_ordered) {
                    if (mode == 0 && NfaBuilder::is_annotation_keyword(kv.first)) continue;
                    if (!first) out.push_back(',');
                    first = false;
                    out += NfaBuilder::json_escape_str(kv.first);
                    out.push_back(':');
                    int child_mode = 0;
                    if (mode == 2) {
                        child_mode = 2;
                    } else if (mode == 1) {
                        /* Inside a property map, every value is a child schema (even if key == "properties"!) */
                        child_mode = 0;
                    } else {
                        if (kv.first == "properties") child_mode = 1;
                        else if (kv.first == "const" || kv.first == "enum") child_mode = 2;
                        else child_mode = 0;
                    }
                    canonicalize_schema_val(kv.second, out, child_mode);
                }
                out.push_back('}');
                break;
        }
    }

    /* Thread-safe compile + canonical annotation-free cache lookup + token-level liveness pruning + LRU eviction.
     * On success, increments refcount for caller and returns sid in [0..AS_FSM_MAX_SCHEMAS-1]. */
    int32_t get_or_compile(const std::string& schema_json, bool add_ref = false) {
        if (!trie_ready) return -1;
        try {
            JVal parsed_jv;
            std::string cache_key;
            if (schema_json == "__json_object__") {
                cache_key = schema_json;
            } else {
                {
                    std::lock_guard<std::mutex> lk(mu);
                    auto it = cache.find(schema_json);
                    if (it != cache.end()) {
                        int32_t sid = it->second;
                        slots[sid].last_used = ++clock_tick;
                        if (add_ref) slots[sid].refcount++;
                        return sid;
                    }
                    if (neg_cache.count(schema_json)) return -4;
                }
                if (!parse_json(schema_json, parsed_jv, true) || parsed_jv.type != JVal::J_OBJ) {
                    std::lock_guard<std::mutex> lk(mu);
                    record_neg_locked(schema_json);
                    return -3;
                }
                canonicalize_schema_val(parsed_jv, cache_key, 0);
            }
            {
                std::lock_guard<std::mutex> lk(mu);
                auto it = cache.find(cache_key);
                if (it != cache.end()) {
                    int32_t sid = it->second;
                    slots[sid].last_used = ++clock_tick;
                    if (add_ref) slots[sid].refcount++;
                    return sid;
                }
                if (neg_cache.count(cache_key)) return -4;
            }

            /* Pure CPU compilation outside mutex so tokenizer workers never block engine/peers! */
            NfaBuilder nb;
            int32_t st0 = nb.new_state();
            int32_t st_end = nb.new_state();
            if (cache_key == "__json_object__") {
                nb.add_generic_json_object(st0, st_end, 2);
                if (nb.aborted) {
                    std::lock_guard<std::mutex> lk(mu);
                    record_neg_locked(cache_key);
                    return -4;
                }
            } else {
                if (!nb.compile_schema_node(parsed_jv, st0, st_end, 0)) {
                    std::lock_guard<std::mutex> lk(mu);
                    record_neg_locked(cache_key);
                    return -4;
                }
            }

            ByteDfa dfa;
            if (!nb.build_dfa(st0, st_end, dfa)) {
                std::lock_guard<std::mutex> lk(mu);
                record_neg_locked(cache_key);
                return -5;
            }

            int32_t S = dfa.num_states;
            int32_t V = trie.vocab_size;
            int32_t mw = (V + 31) >> 5;
            size_t need_bytes = (size_t)S * mw * sizeof(uint32_t) + (size_t)S * V * sizeof(int16_t);
            if (need_bytes > AS_FSM_MAX_CACHE_BYTES) {
                std::lock_guard<std::mutex> lk(mu);
                record_neg_locked(cache_key);
                return -5;
            }

            std::vector<uint32_t> h_mask((size_t)S * mw, 0u);
            std::vector<int16_t>  h_next((size_t)S * V, AS_FSM_STATE_DEAD);

            /* Exception-safe parallel byte-trie DFS across DFA states */
            int n_threads = std::min((int)std::thread::hardware_concurrency(), std::max(1, S));
            if (n_threads > 8) n_threads = 8;
            if (n_threads < 1) n_threads = 1;

            std::atomic<bool> worker_err{false};
            auto worker_range = [&](int start_s, int step) {
                try {
                    std::vector<std::pair<int32_t, int32_t>> stk;
                    stk.reserve(256);
                    for (int32_t s = start_s; s < S; s += step) {
                        uint32_t* mrow = h_mask.data() + (size_t)s * mw;
                        int16_t*  nrow = h_next.data() + (size_t)s * V;
                        stk.clear();
                        stk.emplace_back(0, s);
                        while (!stk.empty()) {
                            auto [tn, ds] = stk.back();
                            stk.pop_back();
                            const auto& node = trie.nodes[tn];
                            if (node.tok_id >= 0) {
                                mrow[node.tok_id >> 5] |= (1u << (node.tok_id & 31));
                                nrow[node.tok_id] = (int16_t)ds;
                            }
                            const int16_t* drow = dfa.trans.data() + (size_t)ds * 256;
                            for (const auto& e : node.edges) {
                                int16_t nds = drow[e.first];
                                if (nds >= 0) stk.emplace_back(e.second, (int32_t)nds);
                            }
                        }
                        if (dfa.accept[s]) {
                            for (int ei = 0; ei < trie.num_eos; ++ei) {
                                int32_t eid = trie.eos_ids[ei];
                                if (eid >= 0 && eid < V) {
                                    mrow[eid >> 5] |= (1u << (eid & 31));
                                    nrow[eid] = AS_FSM_STATE_DONE;
                                }
                            }
                        }
                    }
                } catch (...) {
                    worker_err.store(true, std::memory_order_relaxed);
                }
            };

            std::vector<std::thread> pool;
            int launched = 0;
            try {
                pool.reserve((size_t)(n_threads - 1));
                for (int t = 1; t < n_threads; ++t) {
                    pool.emplace_back(worker_range, t, n_threads);
                    launched = t;
                }
            } catch (...) {
                for (int t = launched + 1; t < n_threads; ++t) {
                    worker_range(t, n_threads);
                }
            }
            worker_range(0, n_threads);
            for (auto& th : pool) {
                if (th.joinable()) th.join();
            }
            if (worker_err.load(std::memory_order_relaxed)) return -8;

            /* Token-level backward liveness pruning with deduplicated tok_rev (O(S^2) RAM, <= 1 MiB) */
            std::vector<uint8_t> tok_live(S, 0);
            std::vector<std::vector<int32_t>> tok_rev(S);
            std::queue<int32_t> q;
            for (int32_t s = 0; s < S; ++s) {
                const int16_t* nrow = h_next.data() + (size_t)s * V;
                bool can_done = false;
                for (int32_t t = 0; t < V; ++t) {
                    int16_t ns = nrow[t];
                    if (ns == AS_FSM_STATE_DONE) can_done = true;
                    else if (ns >= 0 && ns < S) {
                        if (tok_rev[ns].empty() || tok_rev[ns].back() != s) {
                            tok_rev[ns].push_back(s);
                        }
                    }
                }
                if (can_done) { tok_live[s] = 1; q.push(s); }
            }
            while (!q.empty()) {
                int32_t u = q.front(); q.pop();
                for (int32_t p : tok_rev[u]) {
                    if (!tok_live[p]) { tok_live[p] = 1; q.push(p); }
                }
            }
            if (!tok_live[dfa.start_state]) {
                std::lock_guard<std::mutex> lk(mu);
                record_neg_locked(cache_key);
                return -5;
            }
            /* Compact table to ONLY token-live states so zero all-dead bitmask rows ever exist on GPU! */
            std::vector<int16_t> tok_remap(S, AS_FSM_STATE_DEAD);
            int32_t live_S = 0;
            for (int32_t s = 0; s < S; ++s) {
                if (tok_live[s]) tok_remap[s] = (int16_t)(live_S++);
            }
            int32_t live_start = tok_remap[dfa.start_state];
            std::vector<uint32_t> c_mask((size_t)live_S * mw, 0u);
            std::vector<int16_t>  c_next((size_t)live_S * V, AS_FSM_STATE_DEAD);
            for (int32_t s = 0; s < S; ++s) {
                int16_t ns_id = tok_remap[s];
                if (ns_id < 0) continue;
                uint32_t* dst_m = c_mask.data() + (size_t)ns_id * mw;
                int16_t*  dst_n = c_next.data() + (size_t)ns_id * V;
                const int16_t* src_n = h_next.data() + (size_t)s * V;
                for (int32_t t = 0; t < V; ++t) {
                    int16_t dst_st = src_n[t];
                    if (dst_st == AS_FSM_STATE_DONE) {
                        dst_n[t] = AS_FSM_STATE_DONE;
                        dst_m[t >> 5] |= (1u << (t & 31));
                    } else if (dst_st >= 0 && dst_st < S && tok_remap[dst_st] >= 0) {
                        dst_n[t] = tok_remap[dst_st];
                        dst_m[t >> 5] |= (1u << (t & 31));
                    }
                }
            }
            size_t live_bytes = (size_t)live_S * mw * sizeof(uint32_t) + (size_t)live_S * V * sizeof(int16_t);

            /* Lock to install into cache with LRU slot & GPU byte budget enforcement */
            std::lock_guard<std::mutex> lk(mu);
            auto it2 = cache.find(cache_key);
            if (it2 != cache.end()) {
                int32_t sid = it2->second;
                slots[sid].last_used = ++clock_tick;
                if (add_ref) slots[sid].refcount++;
                return sid;
            }

            while (total_gpu_bytes + live_bytes > AS_FSM_MAX_CACHE_BYTES) {
                if (evict_one_lru_locked() < 0) return -2;
            }
            int32_t sid = -1;
            for (int32_t i = 0; i < AS_FSM_MAX_SCHEMAS; ++i) {
                if (!slots[i].valid) { sid = i; break; }
            }
            if (sid < 0) sid = evict_one_lru_locked();
            if (sid < 0) return -2;

            uint32_t* d_bm = nullptr;
            int16_t*  d_nx = nullptr;
            if (cudaMalloc(&d_bm, (size_t)live_S * mw * sizeof(uint32_t)) != cudaSuccess) return -6;
            if (cudaMalloc(&d_nx, (size_t)live_S * V * sizeof(int16_t)) != cudaSuccess) {
                cudaFree(d_bm); return -6;
            }
            if (cudaMemcpy(d_bm, c_mask.data(), (size_t)live_S * mw * sizeof(uint32_t), cudaMemcpyHostToDevice) != cudaSuccess ||
                cudaMemcpy(d_nx, c_next.data(), (size_t)live_S * V * sizeof(int16_t), cudaMemcpyHostToDevice) != cudaSuccess) {
                cudaFree(d_bm); cudaFree(d_nx); return -7;
            }
            AsFsmGpuTable gt{d_bm, d_nx, live_S, mw, live_start, 0};
            if (cudaMemcpy(d_tables + sid, &gt, sizeof(AsFsmGpuTable), cudaMemcpyHostToDevice) != cudaSuccess ||
                cudaStreamSynchronize(nullptr) != cudaSuccess) {
                cudaFree(d_bm); cudaFree(d_nx); return -7;
            }

            CompiledSchema& cs = slots[sid];
            cs.valid = true;
            cs.key = cache_key;
            cs.d_bitmask = d_bm;
            cs.d_next_state = d_nx;
            cs.num_states = live_S;
            cs.mask_words = mw;
            cs.start_state = live_start;
            cs.refcount = add_ref ? 1 : 0;
            cs.last_used = ++clock_tick;
            cs.gpu_bytes = live_bytes;
            cs.h_next_state = std::move(c_next);
            total_gpu_bytes += live_bytes;
            cache[cache_key] = sid;
            return sid;
        } catch (...) {
            return -8;
        }
    }

    int32_t replay_state(int32_t sid, const int32_t* toks, int32_t n_toks) {
        std::lock_guard<std::mutex> lk(mu);
        if (sid < 0 || sid >= AS_FSM_MAX_SCHEMAS || !slots[sid].valid) return AS_FSM_STATE_DEAD;
        const auto& cs = slots[sid];
        int32_t st = cs.start_state;
        int32_t V = trie.vocab_size;
        for (int32_t i = 0; i < n_toks; ++i) {
            if (st < 0 || st >= cs.num_states) return st;
            int32_t tk = toks[i];
            if (tk < 0 || tk >= V) return AS_FSM_STATE_DEAD;
            st = cs.h_next_state[(size_t)st * V + tk];
        }
        return st;
    }
};

} /* namespace as_fsm */
