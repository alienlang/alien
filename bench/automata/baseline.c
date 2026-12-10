/* Independent C reference arm for the fixed-width automata benchmark fixtures. */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <inttypes.h>

#define HALF 1048576
#define TEXT (2 * HALF)
#define WIDTH 8
#define ALPHABET 16
#define PATTERNS 2000
#define EXACT 50000
#define WORDS 50000
#define FUZZY 5000

static void die(const char *message) {
    fprintf(stderr, "%s\n", message);
    exit(EXIT_FAILURE);
}

static void *zalloc(size_t n, size_t sz) {
    void *p = calloc(n ? n : 1, sz);
    if (!p) die("allocation failed");
    return p;
}

static unsigned char *load(const char *dir, const char *name, size_t bytes) {
    size_t length = strlen(dir) + strlen(name) + 2;
    char *path = zalloc(length, 1);
    snprintf(path, length, "%s/%s", dir, name);
    FILE *f = fopen(path, "rb");
    if (!f) die("could not open fixture");
    unsigned char *s = zalloc(bytes, 1);
    if (fread(s, 1, bytes, f) != bytes || fgetc(f) != EOF || ferror(f) || fclose(f)) die("invalid fixture length");
    free(path);
    return s;
}

static uint64_t now(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) die("clock_gettime failed");
    return (uint64_t)t.tv_sec * 1000000000u + (uint64_t)t.tv_nsec;
}

static uint32_t mix(uint32_t h, uint32_t v) { return h * 65599u + v; }

static void print_sample(uint32_t hash, uint64_t ns) { printf("%" PRIu32 " %" PRIu64 "\n", hash, ns); }

static int symbol(unsigned char b) {
    if (b < 'a' || b >= 'a' + ALPHABET) die("invalid 16-symbol fixture byte");
    return b - 'a';
}

static void cursors(const int *freq, int *cur, int alphabet, int step) {
    int sum = 0;
    for (int c = 0; c < alphabet; ++c) {
        cur[c] = sum + (step < 0 ? freq[c] : 0);
        sum += freq[c];
    }
}

static void induce(const int *s, const uint8_t *type, int n, int alphabet,
                   const int *freq, int *cur, const int *lms, int m, int *sa) {
    for (int i = 0; i < n; ++i) sa[i] = -1;
    cursors(freq, cur, alphabet, -1);
    for (int i = m; i-- > 0;) sa[--cur[s[lms[i]]]] = lms[i];
    cursors(freq, cur, alphabet, 1);
    for (int i = 0; i < n; ++i) {
        int p = sa[i] - 1;
        if (p >= 0 && !type[p]) sa[cur[s[p]]++] = p;
    }
    cursors(freq, cur, alphabet, -1);
    for (int i = n; i-- > 0;) {
        int p = sa[i] - 1;
        if (p >= 0 && type[p]) sa[--cur[s[p]]] = p;
    }
}

static int same_lms(const int *s, const uint8_t *type, int a, int b) {
    for (int j = 0;; ++j) {
        if (s[a + j] != s[b + j] || type[a + j] != type[b + j]) return 0;
        if (j && type[a + j] == 2) return 1;
    }
}

static int *sais(const int *s, int n, int alphabet) {
    int *sa = zalloc(n, sizeof(*sa));
    if (n == 1) return sa;
    uint8_t *type = zalloc(n, 1);
    int *lms = zalloc(n / 2, sizeof(*lms));
    int *freq = zalloc(alphabet, sizeof(*freq));
    int *cur = zalloc(alphabet, sizeof(*cur));
    type[n - 1] = 1;
    for (int i = n - 2; i >= 0; --i) {
        type[i] = s[i] < s[i + 1] || (s[i] == s[i + 1] && type[i + 1]);
        if (!type[i] && type[i + 1]) type[i + 1] = 2;
    }
    int m = 0;
    for (int i = 0; i < n; ++i) {
        ++freq[s[i]];
        if (type[i] == 2) lms[m++] = i;
    }
    induce(s, type, n, alphabet, freq, cur, lms, m, sa);
    int *name = zalloc((n + 1) / 2, sizeof(*name));
    int classes = 0, prev = -1;
    for (int i = 0; i < n; ++i) {
        int p = sa[i];
        if (type[p] != 2) continue;
        if (prev < 0 || !same_lms(s, type, prev, p)) ++classes;
        name[p / 2] = classes - 1;
        prev = p;
    }
    int *reduced = zalloc(m, sizeof(*reduced));
    for (int i = 0; i < m; ++i) reduced[i] = name[lms[i] / 2];
    free(name);
    int *order;
    if (classes == m) {
        order = zalloc(m, sizeof(*order));
        for (int i = 0; i < m; ++i) order[reduced[i]] = i;
    } else {
        order = sais(reduced, m, classes);
    }
    for (int i = 0; i < m; ++i) reduced[i] = lms[order[i]];
    induce(s, type, n, alphabet, freq, cur, reduced, m, sa);
    free(order);
    free(reduced);
    free(cur);
    free(freq);
    free(lms);
    free(type);
    return sa;
}

static int *suffixes(const unsigned char *s, int n) {
    int *seq = zalloc(n + 1, sizeof(*seq));
    for (int i = 0; i < n; ++i) seq[i] = s[i] + 1;
    int *sa = sais(seq, n + 1, 257);
    free(seq);
    return sa;
}

static int *kasai(const unsigned char *s, int n, const int *sa) {
    int *inv = zalloc(n + 1, sizeof(*inv));
    int *lcp = zalloc(n + 1, sizeof(*lcp));
    for (int i = 0; i <= n; ++i) inv[sa[i]] = i;
    for (int i = 0, h = 0; i < n; ++i) {
        int j = sa[inv[i] - 1];
        while (h < n - i && h < n - j && s[i + h] == s[j + h]) ++h;
        lcp[inv[i]] = h;
        if (h) --h;
    }
    free(inv);
    return lcp;
}

static void run_sa(const unsigned char *s) {
    uint64_t t = now();
    int *a = suffixes(s, HALF);
    int *lcp = kasai(s, HALF, a);
    uint64_t dt = now() - t;
    uint32_t h = 0;
    for (int i = 0; i <= HALF; ++i) h = mix(mix(h, a[i]), lcp[i]);
    print_sample(h, dt);
    free(a);
    free(lcp);
}

/* Checkpoint count plus one 32-bit occurrence mask per active character in each block. */
typedef struct { uint32_t before, mask; } Rank;

static Rank *fm_build(const unsigned char *s, int *base) {
    int *sa = suffixes(s, HALF);
    int counts[ALPHABET] = {0};
    Rank *rank = zalloc((HALF / 32 + 1) * ALPHABET, sizeof(*rank));
    for (int p = 0; p <= HALF; ++p) {
        int off = p % 32, block = p / 32 * ALPHABET;
        if (off == 0) for (int b = 0; b < ALPHABET; ++b) rank[block + b].before = counts[b];
        if (sa[p]) {
            int b = symbol(s[sa[p] - 1]);
            rank[block + b].mask |= 1u << off;
            ++counts[b];
        }
    }
    for (int b = 0, total = 1; b < ALPHABET; ++b) { base[b] = total; total += counts[b]; }
    free(sa);
    return rank;
}

static int occ(const Rank *rank, int pos, int c) {
    Rank r = rank[pos / 32 * ALPHABET + c];
    return (int)r.before + __builtin_popcount(r.mask & ((1u << (pos % 32)) - 1u));
}

static void run_fm(const unsigned char *s, const unsigned char *q) {
    int base[ALPHABET];
    Rank *rank = fm_build(s, base);
    uint32_t h = 0;
    uint64_t t = now();
    for (int i = 0; i < EXACT; ++i) {
        int lo = 0, hi = HALF + 1;
        for (int j = WIDTH; j-- > 0 && lo < hi;) {
            int c = symbol(q[i * WIDTH + j]);
            lo = base[c] + occ(rank, lo, c);
            hi = base[c] + occ(rank, hi, c);
        }
        h = mix(h, hi - lo);
    }
    print_sample(h, now() - t);
    free(rank);
}

/* The benchmark has only equal-length patterns, so no output suffix can have a different length. */
typedef struct { int start, end, id; } Hit;

static void run_ac(const unsigned char *s, const unsigned char *patterns) {
    const int max = PATTERNS * WIDTH + 1;
    int *goto_ = zalloc(max * ALPHABET, sizeof(int));
    int *fail = zalloc(max, sizeof(int)), *head = zalloc(max, sizeof(int));
    int *next = zalloc(PATTERNS, sizeof(int)), *queue = zalloc(max, sizeof(int));
    int nodes = 1;
    for (int id = PATTERNS; id-- > 0;) {
        int u = 0;
        for (int j = 0; j < WIDTH; ++j) {
            int *p = &goto_[u * ALPHABET + symbol(patterns[id * WIDTH + j])];
            if (!*p) *p = nodes++;
            u = *p;
        }
        next[id] = head[u];
        head[u] = id + 1;
    }
    for (int r = 0, n = 0; r <= n; ++r) {
        int u = queue[r];
        for (int c = 0; c < ALPHABET; ++c) {
            int *edge = &goto_[u * ALPHABET + c], fallback = goto_[fail[u] * ALPHABET + c];
            if (*edge) {
                fail[*edge] = u ? fallback : 0;
                queue[++n] = *edge;
            } else {
                *edge = fallback;
            }
        }
    }
    size_t used = 0, cap = 4096;
    Hit *out = zalloc(cap, sizeof(*out));
    uint64_t t = now();
    for (int i = 0, u = 0; i < TEXT; ++i) {
        u = goto_[u * ALPHABET + symbol(s[i])];
        for (int p = head[u]; p; p = next[p - 1]) {
            if (used == cap) {
                cap *= 2;
                Hit *grow = realloc(out, cap * sizeof(*out));
                if (!grow) die("allocation failed");
                out = grow;
            }
            out[used++] = (Hit){i + 1 - WIDTH, i + 1, p - 1};
        }
    }
    uint64_t dt = now() - t;
    uint32_t h = 0;
    for (size_t i = 0; i < used; ++i) h = mix(mix(mix(h, out[i].start), out[i].end), out[i].id);
    print_sample(h, dt);
    free(out);
    free(queue);
    free(next);
    free(head);
    free(fail);
    free(goto_);
}

/* Preorder trie: each prefix's children follow it, with a jump over its complete subtree. */
typedef struct { int after, id; uint8_t depth, byte; } Node;

static void add_node(Node *tr, int *n, const unsigned char *keys, int lo, int hi, int depth) {
    int u = (*n)++;
    tr[u].depth = (uint8_t)depth;
    if (depth) tr[u].byte = keys[lo * WIDTH + depth - 1];
    if (depth == WIDTH) {
        if (hi != lo + 1) die("duplicate dictionary key");
        tr[u].id = lo;
    } else {
        for (int i = lo; i < hi;) {
            int j = i + 1;
            while (j < hi && keys[j * WIDTH + depth] == keys[i * WIDTH + depth]) ++j;
            add_node(tr, n, keys, i, j, depth + 1);
            i = j;
        }
    }
    tr[u].after = *n;
}

/* Myers bit-parallel Levenshtein rows. A descendant can improve the score by at most its remaining bytes. */
static uint32_t fuzzy(const Node *tr, int n, const unsigned char *q, uint32_t h) {
    uint32_t eq[256] = {0}, pos[WIDTH + 1] = {255}, neg[WIDTH + 1] = {0};
    int score[WIDTH + 1] = {WIDTH};
    for (int i = 0; i < WIDTH; ++i) eq[q[i]] |= 1u << i;
    for (int u = 1; u < n;) {
        Node node = tr[u];
        int d = node.depth;
        uint32_t p = pos[d - 1], m = neg[d - 1], e = eq[node.byte], xv = e | m;
        uint32_t xh = (((e & p) + p) ^ p) | e;
        uint32_t ph = m | ~(xh | p), mh = p & xh;
        int dist = score[d - 1] + (int)((ph >> 7) & 1) - (int)((mh >> 7) & 1);
        if (dist > 2 + WIDTH - d) { u = node.after; continue; }
        if (d == WIDTH) {
            h = mix(mix(h, (uint32_t)node.id), (uint32_t)dist);
        } else {
            ph = (ph << 1) | 1;
            mh <<= 1;
            pos[d] = (mh | ~(xv | ph)) & 255u;
            neg[d] = ph & xv & 255u;
            score[d] = dist;
        }
        ++u;
    }
    return mix(h, UINT32_MAX);
}

static void run_fst(const unsigned char *keys, const unsigned char *q) {
    Node *tr = zalloc(WORDS * WIDTH + 1, sizeof(*tr));
    int n = 0;
    add_node(tr, &n, keys, 0, WORDS, 0);
    uint64_t t = now();
    uint32_t h = 0;
    for (int i = 0; i < FUZZY; ++i) h = fuzzy(tr, n, q + i * WIDTH, h);
    print_sample(h, now() - t);
    free(tr);
}

int main(int argc, char **argv) {
    if (argc != 3) die("usage: baseline sa|fm|ac|fst FIXTURE-DIRECTORY");
    const char *w = argv[1], *dir = argv[2];
    if (!strcmp(w, "fst")) {
        unsigned char *a = load(dir, "words.bin", WORDS * WIDTH), *b = load(dir, "fuzzy.bin", FUZZY * WIDTH);
        run_fst(a, b);
        free(a);
        free(b);
    } else {
        unsigned char *s = load(dir, "text.bin", TEXT);
        if (!strcmp(w, "sa")) run_sa(s);
        else if (!strcmp(w, "fm")) {
            unsigned char *q = load(dir, "exact.bin", EXACT * WIDTH);
            run_fm(s, q);
            free(q);
        } else if (!strcmp(w, "ac")) {
            unsigned char *p = load(dir, "patterns.bin", PATTERNS * WIDTH);
            run_ac(s, p);
            free(p);
        } else die("unknown workload");
        free(s);
    }
    return 0;
}
