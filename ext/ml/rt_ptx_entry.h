#ifndef ALIEN_ML_RT_PTX_ENTRY_H
#define ALIEN_ML_RT_PTX_ENTRY_H

#include <ctype.h>
#include <stdbool.h>
#include <string.h>

/* Returns true when c may continue a PTX identifier. */
static inline bool rt_ptx_ident_char(char c) {
    return isalnum((unsigned char)c) || c == '_' || c == '$';
}

/* Returns the first byte after a comment, p if none, or NULL if unterminated. */
static inline const char *rt_ptx_skip_comment(const char *p) {
    if (p[0] == '/' && p[1] == '/') {
        while (*p && *p != '\n') p++;
        return p;
    }
    if (p[0] == '/' && p[1] == '*') {
        const char *end = strstr(p + 2, "*/");
        return end ? end + 2 : NULL;
    }
    return p;
}

/* Skips whitespace and comments; NULL on an unterminated block comment. */
static inline const char *rt_ptx_skip_ws(const char *p) {
    for (;;) {
        while (isspace((unsigned char)*p)) p++;
        const char *q = rt_ptx_skip_comment(p);
        if (!q || q == p) return q;
        p = q;
    }
}

/* Locates the requested .entry for both the daemon and mock CUDA loader. Returns
 * the next significant byte after its name, or NULL when the entry is missing. */
static inline const char *rt_ptx_find_entry(const char *ptx, const char *name) {
    size_t nlen = strlen(name);
    if (nlen == 0) return NULL;
    const char *p = ptx;
    while (*p) {
        const char *q = rt_ptx_skip_comment(p);
        if (!q) return NULL;
        if (q != p) {
            p = q;
            continue;
        }
        if (*p == '"') {
            /* An escaped quote in .file/.pragma does not expose a fake .entry. */
            for (p++; *p && *p != '"' && *p != '\n'; p++) {
                if (*p == '\\' && p[1] && p[1] != '\n') p++;
            }
            if (*p == '"') p++;
            continue;
        }
        if (strncmp(p, ".entry", 6) == 0 && (p == ptx || !rt_ptx_ident_char(p[-1])) &&
            (isspace((unsigned char)p[6]) ||
             (p[6] == '/' && (p[7] == '/' || p[7] == '*')))) {
            const char *n = rt_ptx_skip_ws(p + 6);
            if (!n) return NULL;
            if (strncmp(n, name, nlen) == 0 && !rt_ptx_ident_char(n[nlen]))
                return rt_ptx_skip_ws(n + nlen);
            p = n;
        } else {
            p++;
        }
    }
    return NULL;
}

#endif
