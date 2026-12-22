/* bench/ml/llamacpp_greedy.c -- llama.cpp greedy-decoding reference for bench/ml/llm/bench_qdecode_llamacpp.aln.
 *
 * Loads a GGUF with llama.cpp, tokenizes a prompt (BOS added per the model's metadata), greedily decodes
 * n tokens (argmax over the full vocabulary, lowest id among equal maxima), and prints machine-readable
 * lines: PROMPT_IDS, GEN_IDS (comma separated), GEN_GAPS (each step's top-1 minus top-2 logit, which
 * tells a genuine near-tie from a numerical disagreement), PREFILL_MS, DECODE_MS. Built by the benchmark against a
 * user-supplied llama.cpp build (never vendored):
 *   cc -O2 llamacpp_greedy.c -I<llama.cpp>/include -I<llama.cpp>/ggml/include -L<build>/bin -lllama -o greedy
 * Usage: greedy <model.gguf> <threads> <n_gen> <prompt text> [f32]
 * The optional f32 argument keeps llama.cpp's KV cache in f32 (its default is f16), matching Alien's cache. */
#define _POSIX_C_SOURCE 200809L
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "llama.h"

/* Monotonic wall clock in milliseconds. */
static double now_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (double)t.tv_sec * 1e3 + (double)t.tv_nsec * 1e-6;
}

/* Index of the largest logit, keeping the lowest index among equal maxima. */
static llama_token argmax(const float *logits, int n) {
    int best = 0;
    for (int i = 1; i < n; ++i)
        if (logits[i] > logits[best]) best = i;
    return (llama_token)best;
}

/* Largest logit minus the second largest (0 when they tie). */
static float top2_gap(const float *logits, int n) {
    float a = logits[0], b = -INFINITY;
    for (int i = 1; i < n; ++i) {
        if (logits[i] > a) {
            b = a;
            a = logits[i];
        } else if (logits[i] > b) {
            b = logits[i];
        }
    }
    return a - b;
}

/* Prints a comma separated token list after a label. */
static void print_ids(const char *label, const llama_token *ids, int n) {
    printf("%s ", label);
    for (int i = 0; i < n; ++i) printf(i ? ",%d" : "%d", ids[i]);
    printf("\n");
}

int main(int argc, char **argv) {
    if (argc != 5 && !(argc == 6 && strcmp(argv[5], "f32") == 0)) {
        fprintf(stderr, "usage: %s <model.gguf> <threads> <n_gen> <prompt> [f32]\n", argv[0]);
        return 2;
    }
    int threads = atoi(argv[2]), n_gen = atoi(argv[3]);
    llama_backend_init();
    struct llama_model_params mp = llama_model_default_params();
    struct llama_model *model = llama_model_load_from_file(argv[1], mp);
    if (!model) return 3;
    const struct llama_vocab *vocab = llama_model_get_vocab(model);
    int n_vocab = llama_vocab_n_tokens(vocab);
    llama_token prompt[4096];
    int np = llama_tokenize(vocab, argv[4], (int)strlen(argv[4]), prompt, 4096, true, true);
    if (np <= 0) return 4;
    struct llama_context_params cp = llama_context_default_params();
    cp.n_ctx = (uint32_t)(np + n_gen + 16);
    cp.n_batch = (uint32_t)(np > 512 ? np : 512);
    cp.n_ubatch = cp.n_batch;
    cp.n_threads = threads;
    cp.n_threads_batch = threads;
    if (argc == 6) {
        cp.type_k = GGML_TYPE_F32;
        cp.type_v = GGML_TYPE_F32;
    }
    struct llama_context *ctx = llama_init_from_model(model, cp);
    if (!ctx) return 5;
    llama_token *gen = malloc(sizeof(llama_token) * (size_t)(n_gen > 0 ? n_gen : 1));
    float *gaps = malloc(sizeof(float) * (size_t)(n_gen > 0 ? n_gen : 1));
    if (!gen || !gaps) return 8;
    double t0 = now_ms();
    if (llama_decode(ctx, llama_batch_get_one(prompt, np)) != 0) return 6;
    gen[0] = argmax(llama_get_logits_ith(ctx, -1), n_vocab);
    gaps[0] = top2_gap(llama_get_logits_ith(ctx, -1), n_vocab);
    double t1 = now_ms();
    for (int i = 1; i < n_gen; ++i) {
        if (llama_decode(ctx, llama_batch_get_one(&gen[i - 1], 1)) != 0) return 7;
        gen[i] = argmax(llama_get_logits_ith(ctx, -1), n_vocab);
        gaps[i] = top2_gap(llama_get_logits_ith(ctx, -1), n_vocab);
    }
    double t2 = now_ms();
    print_ids("PROMPT_IDS", prompt, np);
    print_ids("GEN_IDS", gen, n_gen);
    printf("GEN_GAPS ");
    for (int i = 0; i < n_gen; ++i) printf(i ? ",%.9g" : "%.9g", (double)gaps[i]);
    printf("\n");
    printf("PREFILL_MS %.3f\nDECODE_MS %.3f\n", t1 - t0, t2 - t1);
    free(gaps);
    free(gen);
    llama_free(ctx);
    llama_model_free(model);
    llama_backend_free();
    return 0;
}
