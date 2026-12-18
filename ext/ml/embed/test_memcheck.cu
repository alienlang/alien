#include <stdio.h>
#include <assert.h>
#include "alien_embed_cuda.h"
int main() {
    AeModelConfig cfg; ae_config_init_qwen3_embed_0_6b(&cfg);
    cfg.num_layers = 2; cfg.vocab_size = 1024; cfg.max_ctx = 512;
    AeRuntimeOpts opts; ae_runtime_opts_default(&opts);
    opts.max_tokens = 512; opts.max_seqs = 16; opts.max_images = 0; opts.flags = AE_OPT_SKIP_WARMUP_GRAPHS;
    AeEngine *eng = nullptr; AeError err{};
    assert(ae_engine_create(&cfg, &opts, &eng, &err) == AE_OK);
    assert(ae_engine_load_synthetic_test_only(eng, 42, &err) == AE_OK);
    assert(ae_engine_warmup_graphs(eng, &err) == AE_OK);
    AeSlotLease lease{}; AeSlotView view{};
    assert(ae_engine_acquire_slot(eng, &lease, &view, &err) == AE_OK);
    int lens[5] = {1, 63, 64, 65, 129};
    int off = 0; view.cu_seqlens[0] = 0;
    for (int b = 0; b < 5; ++b) {
        for (int i = 0; i < lens[b]; ++i) { view.token_ids[off+i] = (i+1)%1000; view.pos_ids[off+i] = i; }
        off += lens[b]; view.cu_seqlens[b+1] = off; view.out_dims[b] = 1024;
    }
    AeBatchDesc desc{sizeof(AeBatchDesc), AE_ABI_VERSION, 5, (uint32_t)off, 0, AE_BATCH_FORCE_EAGER, 0};
    assert(ae_engine_submit_slot(eng, lease, &desc, &err) == AE_OK);
    AeBatchStats st{};
    assert(ae_engine_wait_slot(eng, lease, &st, &err) == AE_OK);
    assert(st.num_nonfinite == 0);
    assert(ae_engine_release_slot(eng, lease, &err) == AE_OK);
    ae_engine_destroy(eng);
    printf("MEMCHECK_PASS\n");
    return 0;
}
