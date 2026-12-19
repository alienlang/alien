/* AlienVLM Strict RFC-8259 JSON & UTF-8 Primitives (<= 350 lines).
 * Validates raw UTF-8, decodes \uXXXX & UTF-16 surrogate pairs before key comparisons,
 * rejects leading zeros, trailing commas, missing values, & duplicate object keys.
 */
#ifndef ALIEN_VLM_JSON_STRICT_CUH
#define ALIEN_VLM_JSON_STRICT_CUH

#include <cstdint>
#include <string>
#include <unordered_set>

static inline void vlm_skip_ws(const std::string &s, size_t &i) {
    while (i < s.size() && (s[i] == ' ' || s[i] == '\t' || s[i] == '\r' || s[i] == '\n')) ++i;
}

static inline int vlm_valid_utf8(const std::string &s) {
    for (size_t i = 0; i < s.size(); ) {
        unsigned char c = (unsigned char)s[i];
        if (c < 0x80u) { ++i; continue; }
        uint32_t cp = 0; size_t extra = 0;
        if ((c & 0xE0u) == 0xC0u) { cp = c & 0x1Fu; extra = 1; }
        else if ((c & 0xF0u) == 0xE0u) { cp = c & 0x0Fu; extra = 2; }
        else if ((c & 0xF8u) == 0xF0u) { cp = c & 0x07u; extra = 3; }
        else return 0;
        if (i + extra >= s.size()) return 0;
        for (size_t k = 1; k <= extra; ++k) {
            unsigned char b = (unsigned char)s[i + k];
            if ((b & 0xC0u) != 0x80u) return 0;
            cp = (cp << 6) | (b & 0x3Fu);
        }
        if ((extra == 1 && cp < 0x80u) || (extra == 2 && cp < 0x800u) || (extra == 3 && cp < 0x10000u)) return 0;
        if (cp > 0x10FFFFu || (cp >= 0xD800u && cp <= 0xDFFFu)) return 0;
        i += extra + 1;
    }
    return 1;
}

static inline int vlm_hex4(const std::string &s, size_t i, uint32_t &out) {
    if (i + 4 > s.size()) return 0;
    uint32_t v = 0;
    for (int k = 0; k < 4; ++k) {
        char c = s[i + k];
        uint32_t d = (c >= '0' && c <= '9') ? (uint32_t)(c - '0') :
                     (c >= 'a' && c <= 'f') ? (uint32_t)(c - 'a' + 10) :
                     (c >= 'A' && c <= 'F') ? (uint32_t)(c - 'A' + 10) : 99u;
        if (d > 15u) return 0;
        v = (v << 4) | d;
    }
    out = v; return 1;
}

static inline void vlm_append_utf8(std::string &out, uint32_t cp) {
    if (cp < 0x80u) out.push_back((char)cp);
    else if (cp < 0x800u) {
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

static inline int vlm_parse_json_str(const std::string &s, size_t &i, std::string &out) {
    vlm_skip_ws(s, i);
    if (i >= s.size() || s[i] != '"') return 0;
    ++i; out.clear();
    while (i < s.size() && s[i] != '"') {
        unsigned char c = (unsigned char)s[i];
        if (c < 0x20u) return 0;
        if (c == '\\') {
            if (++i >= s.size()) return 0;
            char e = s[i++];
            if (e == 'u') {
                uint32_t u1 = 0; if (!vlm_hex4(s, i, u1)) return 0;
                i += 4;
                if (u1 >= 0xDC00u && u1 <= 0xDFFFu) return 0;
                if (u1 >= 0xD800u && u1 <= 0xDBFFu) {
                    if (i + 2 > s.size() || s[i] != '\\' || s[i + 1] != 'u') return 0;
                    uint32_t u2 = 0; if (!vlm_hex4(s, i + 2, u2) || u2 < 0xDC00u || u2 > 0xDFFFu) return 0;
                    i += 6; u1 = 0x10000u + (((u1 - 0xD800u) << 10) | (u2 - 0xDC00u));
                }
                vlm_append_utf8(out, u1);
            } else if (e == '"') out.push_back('"'); else if (e == '\\') out.push_back('\\');
            else if (e == '/') out.push_back('/');   else if (e == 'b') out.push_back('\b');
            else if (e == 'f') out.push_back('\f');  else if (e == 'n') out.push_back('\n');
            else if (e == 'r') out.push_back('\r');  else if (e == 't') out.push_back('\t');
            else return 0;
        } else out.push_back(s[i++]);
    }
    if (i >= s.size() || s[i] != '"') return 0;
    ++i; return 1;
}

static inline int vlm_parse_json_u64(const std::string &s, size_t &i, uint64_t &out) {
    vlm_skip_ws(s, i);
    if (i >= s.size() || s[i] < '0' || s[i] > '9') return 0;
    if (s[i] == '0' && i + 1 < s.size() && s[i + 1] >= '0' && s[i + 1] <= '9') return 0;
    uint64_t v = 0;
    while (i < s.size() && s[i] >= '0' && s[i] <= '9') {
        uint64_t d = (uint64_t)(s[i++] - '0');
        if (v > (UINT64_MAX - d) / 10ULL) return 0;
        v = v * 10ULL + d;
    }
    out = v; return 1;
}

static inline int vlm_skip_json_val(const std::string &s, size_t &i, int depth = 0) {
    if (depth > 32) return 0;
    vlm_skip_ws(s, i);
    if (i >= s.size()) return 0;
    char c = s[i];
    if (c == '"') { std::string tmp; return vlm_parse_json_str(s, i, tmp); }
    if (c == '{') {
        ++i; vlm_skip_ws(s, i);
        if (i < s.size() && s[i] == '}') { ++i; return 1; }
        std::unordered_set<std::string> seen;
        for (;;) {
            std::string k; if (!vlm_parse_json_str(s, i, k) || !seen.insert(k).second) return 0;
            vlm_skip_ws(s, i); if (i >= s.size() || s[i++] != ':') return 0;
            if (!vlm_skip_json_val(s, i, depth + 1)) return 0;
            vlm_skip_ws(s, i); if (i >= s.size()) return 0;
            if (s[i] == '}') { ++i; return 1; }
            if (s[i++] != ',') return 0;
        }
    }
    if (c == '[') {
        ++i; vlm_skip_ws(s, i);
        if (i < s.size() && s[i] == ']') { ++i; return 1; }
        for (;;) {
            if (!vlm_skip_json_val(s, i, depth + 1)) return 0;
            vlm_skip_ws(s, i); if (i >= s.size()) return 0;
            if (s[i] == ']') { ++i; return 1; }
            if (s[i++] != ',') return 0;
        }
    }
    if (s.compare(i, 4, "true") == 0) { i += 4; return 1; }
    if (s.compare(i, 5, "false") == 0) { i += 5; return 1; }
    if (s.compare(i, 4, "null") == 0) { i += 4; return 1; }
    if (c == '-' || (c >= '0' && c <= '9')) {
        if (s[i] == '-') ++i;
        if (i >= s.size() || s[i] < '0' || s[i] > '9') return 0;
        if (s[i] == '0') { ++i; if (i < s.size() && s[i] >= '0' && s[i] <= '9') return 0; }
        else while (i < s.size() && s[i] >= '0' && s[i] <= '9') ++i;
        if (i < s.size() && s[i] == '.') {
            ++i; if (i >= s.size() || s[i] < '0' || s[i] > '9') return 0;
            while (i < s.size() && s[i] >= '0' && s[i] <= '9') ++i;
        }
        if (i < s.size() && (s[i] == 'e' || s[i] == 'E')) {
            ++i; if (i < s.size() && (s[i] == '+' || s[i] == '-')) ++i;
            if (i >= s.size() || s[i] < '0' || s[i] > '9') return 0;
            while (i < s.size() && s[i] >= '0' && s[i] <= '9') ++i;
        }
        return 1;
    }
    return 0;
}

#endif /* ALIEN_VLM_JSON_STRICT_CUH */
