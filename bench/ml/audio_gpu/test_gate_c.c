/*
 * test_gate_c.c -- Pure-C11 Strict Gate C Verification Suite
 * Compiled with: gcc -std=c11 -Wall -Wextra -Werror -pedantic -DAG_ENABLE_BENCH_HOOKS
 * Verifies: C11 ABI layouts, checked views/narrowing, address-wrap/aliasing,
 * exhaustive (max_batch, max_beams, fp8) arena planning, burst_k bounds,
 * and live public-ABI entry-point error/sentinel checks against libalien_audio_gpu_cuda.so.
 */
#include "ag_arena_manifest.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void test_checked_views_and_narrowing(void) {
  AgView root = {(uintptr_t)0x10000ULL, 64ULL};
  AgView sub;
  /* Last legal aligned slice */
  assert(ag_view_slice(root, 0, 64, 16, &sub));
  assert(ag_view_slice(root, 32, 32, 32, &sub));
  /* First illegal past-end slice */
  assert(!ag_view_slice(root, 32, 33, 16, &sub));
  assert(!ag_view_slice(root, 65, 0, 16, &sub));
  /* Misaligned offset=24 inside 32B-aligned view */
  assert(!ag_view_slice(root, 24, 16, 16, &sub));
  void* p16 = NULL;
  assert(ag_view_vec16_ptr(root, 48, &p16));  /* last legal 16B */
  assert(!ag_view_vec16_ptr(root, 49, &p16)); /* past end & unaligned */
  assert(!ag_view_vec16_ptr(root, 24, &p16)); /* misaligned 16B */
  assert(!ag_view_vec16_ptr(root, 56, &p16)); /* past end */

  /* Checked narrowing boundaries */
  uint32_t u32 = 0;
  assert(ag_narrow_u32(UINT32_MAX, &u32) && u32 == UINT32_MAX);
  assert(!ag_narrow_u32((uint64_t)UINT32_MAX + 1ULL, &u32));
  int32_t i32 = 0;
  assert(ag_narrow_i32(INT32_MAX, &i32) && i32 == INT32_MAX);
  assert(ag_narrow_i32(INT32_MIN, &i32) && i32 == INT32_MIN);
  assert(!ag_narrow_i32((int64_t)INT32_MAX + 1LL, &i32));
  assert(!ag_narrow_i32((int64_t)INT32_MIN - 1LL, &i32));
  int64_t i64 = 0;
  assert(ag_narrow_i64((uint64_t)INT64_MAX, &i64));
  assert(!ag_narrow_i64((uint64_t)INT64_MAX + 1ULL, &i64));
  off_t ot = 0;
  assert(ag_narrow_off_t((uint64_t)INT64_MAX, &ot));
  assert(!ag_narrow_off_t((uint64_t)INT64_MAX + 1ULL, &ot));
  size_t sz = 0;
  assert(ag_narrow_size((uint64_t)SIZE_MAX, &sz));

  /* Overflow-safe range creation & disjointness */
  AgByteRange r0, r1;
  assert(ag_range_make(NULL, 0, &r0));
  assert(!ag_range_make((void*)0x1000, 0, &r0)); /* non-null ptr with 0 bytes */
  assert(!ag_range_make(NULL, 16, &r0));         /* null ptr with nonzero bytes */
  assert(!ag_range_make((void*)(UINTPTR_MAX - 8), 16, &r0)); /* address wrap */
  assert(ag_range_make((void*)0x1000, 16, &r0));
  assert(ag_range_make((void*)0x1010, 16, &r1));
  assert(ag_ranges_disjoint(r0, r1));
  assert(ag_range_make((void*)0x100f, 16, &r1));
  assert(!ag_ranges_disjoint(r0, r1));
}

static void test_exhaustive_configs_and_burst_k(void) {
  int valid_count = 0;
  for (uint32_t b = 1; b <= 32; ++b) {
    for (uint32_t m = 1; m <= 8; ++m) {
      for (uint32_t fp8 = 0; fp8 <= 1; ++fp8) {
        AgConfig c = {1, 0, b, m, 224, 445, 3000, 1500, 448, 51866, fp8, 0, 0, 0};
        AudioArenaPlan p;
        int32_t rc = ag_plan_compute_raw(&c, &p);
        if (b * m <= 160u) {
          assert(rc == AG_OK);
          assert((p.total_slab_bytes & 255ULL) == 0ULL);
          assert(p.weights_bytes == AG_WEIGHTS_FP16_BYTES);
          assert(p.weights_fp8_bytes == (fp8 ? AG_WEIGHTS_FP8_BYTES : 0ULL));
          ++valid_count;
        } else {
          assert(rc == AG_ERR_INVALID_ARG);
        }
      }
    }
  }
  assert(valid_count > 300);

  /* burst_k validation: {0, 1, 2, 4, 8} valid, {3, 5, 16} rejected */
  const uint32_t ok_k[5] = {0, 1, 2, 4, 8};
  for (int i = 0; i < 5; ++i) {
    AgConfig c = {1, 0, 1, 1, 224, 445, 3000, 1500, 448, 51866, 0, ok_k[i], 0, 0};
    AudioArenaPlan p;
    assert(ag_plan_compute_raw(&c, &p) == AG_OK);
    uint32_t ek = ag_effective_burst_k(ok_k[i]);
    assert(ek >= 1u && ek <= 8u);
    if (ok_k[i] == 0) assert(ek == 4u);
  }
  const uint32_t bad_k[3] = {3, 5, 16};
  for (int i = 0; i < 3; ++i) {
    AgConfig c = {1, 0, 1, 1, 224, 445, 3000, 1500, 448, 51866, 0, bad_k[i], 0, 0};
    AudioArenaPlan p;
    assert(ag_plan_compute_raw(&c, &p) == AG_ERR_INVALID_ARG);
  }
}

static void test_live_abi_aliasing_and_sentinels(void) {
  AgConfig cfg = {1, 0, 4, 2, 224, 444, 3000, 1500, 448, 51866, 0, 0, 0, 0};
  AudioArenaPlan plan;
  AgError err;
  memset(&err, 0xA5, sizeof(err));
  assert(ag_plan_compute(&cfg, &plan, &err) == AG_OK);

  /* 1. out_plan overlapping cfg must fail closed without corrupting cfg */
  AgConfig cfg_copy = cfg;
  assert(ag_plan_compute(&cfg, (AudioArenaPlan*)&cfg, &err) == AG_ERR_INVALID_ARG);
  assert(memcmp(&cfg, &cfg_copy, sizeof(cfg)) == 0);

  /* 2. R7-03: out_eng overlapping expected_plan MUST leave expected_plan bytes untouched! */
  AudioArenaPlan plan_sentinel = plan;
  assert(ag_engine_create(&cfg, &plan_sentinel, (AgEngine**)&plan_sentinel, &err) == AG_ERR_INVALID_ARG);
  assert(memcmp(&plan_sentinel, &plan, sizeof(plan)) == 0);

  /* 3. out_eng overlapping cfg MUST leave cfg bytes untouched */
  assert(ag_engine_create(&cfg, &plan, (AgEngine**)&cfg, &err) == AG_ERR_INVALID_ARG);
  assert(memcmp(&cfg, &cfg_copy, sizeof(cfg)) == 0);

  /* 4. out_err overlapping cfg MUST leave cfg/err bytes untouched */
  assert(ag_engine_create(&cfg, &plan, (AgEngine**)&plan_sentinel, (AgError*)&cfg) == AG_ERR_INVALID_ARG);
  assert(memcmp(&cfg, &cfg_copy, sizeof(cfg)) == 0);

  /* 0. AgView wrap-around check (GPT M2) */
  {
    AgView wrap_v = { UINTPTR_MAX - 15u, 32ULL };
    AgView ch = { 0, 0 };
    void* vp = NULL;
    assert(!ag_view_slice(wrap_v, 0, 32, 16, &ch));
    assert(!ag_view_vec16_ptr(wrap_v, 0, &vp));
  }

  /* 4b. out_err overlapping cfg while out_eng is disjoint MUST STILL null *out_eng (R1 H1) */
  {
    AgEngine* eng_slot2 = (AgEngine*)(uintptr_t)0xCAFEBABEULL;
    assert(ag_engine_create(&cfg, &plan, &eng_slot2, (AgError*)&cfg) == AG_ERR_INVALID_ARG);
    assert(eng_slot2 == NULL);
    assert(memcmp(&cfg, &cfg_copy, sizeof(cfg)) == 0);
  }

  /* 5. Valid disjoint sentinel *out_eng MUST be nulled on Class 1a plan mismatch */
  AudioArenaPlan bad_plan = plan;
  bad_plan.plan_sha256[0] ^= 1ULL;
  AgEngine* eng_slot = (AgEngine*)(uintptr_t)0xDEADBEEFULL;
  int32_t rc = ag_engine_create(&cfg, &bad_plan, &eng_slot, &err);
  assert(rc == AG_ERR_PLAN_MISMATCH);
  assert(eng_slot == NULL);
  assert(err.code == AG_ERR_PLAN_MISMATCH);

  /* 6. Pass 1 total_samples in {160, 200} rejected (R5-06); trailing 0-frame chunk at 201 returns unchanged */
  float pcm_buf[400];
  memset(pcm_buf, 0, sizeof(pcm_buf));
  float m_out = -999.0f;
  AgMelPassReq mreq;
  memset(&mreq, 0, sizeof(mreq));
  mreq.abi_version = 1;
  mreq.pcm_f32.ptr = pcm_buf;
  mreq.pcm_f32.bytes = 160 * 4;
  mreq.total_samples = 160;
  mreq.chunk_sample_origin = 0;
  mreq.chunk_samples = 160;
  mreq.running_m_max_in = -3.5f;
  AgEngine* fake_eng = (AgEngine*)(uintptr_t)0x12340ULL; /* rejected before deref! */
  assert(ag_engine_mel_global_max(fake_eng, &mreq, &m_out, &err) == AG_ERR_INVALID_ARG);
  assert(m_out == -999.0f); /* Class 1a never touches result payload */

  mreq.total_samples = 200;
  mreq.chunk_samples = 200;
  mreq.pcm_f32.bytes = 200 * 4;
  assert(ag_engine_mel_global_max(fake_eng, &mreq, &m_out, &err) == AG_ERR_INVALID_ARG);
  assert(m_out == -999.0f);

  /* Valid 0-frame chunk with NULL eng is rejected cleanly without touching *out_m_global */
  mreq.total_samples = 201;
  mreq.chunk_sample_origin = 160;
  mreq.chunk_samples = 41;
  mreq.left_halo_samples = 160;
  mreq.right_halo_samples = 0;
  mreq.pcm_f32.bytes = (160 + 41) * 4;
  assert(ag_engine_mel_global_max(NULL, &mreq, &m_out, &err) == AG_ERR_INVALID_ARG);
  assert(m_out == -999.0f);

  /* 7. Transcribe out overlapping req rejected cleanly */
  AgTranscribeReq treq;
  memset(&treq, 0, sizeof(treq));
  treq.abi_version = 1;
  assert(ag_engine_transcribe(fake_eng, &treq, (AgTranscribeOut*)&treq, &err) == AG_ERR_INVALID_ARG);

  /* 7b. out_err overlapping payload span MUST NOT clobber payload buffer (R1 H4 / H1) */
  {
    uint8_t payload[256];
    memset(payload, 0x5A, sizeof(payload));
    AgModelLoadReq lreq;
    memset(&lreq, 0, sizeof(lreq));
    lreq.abi_version = 1;
    lreq.safetensors_path_utf8.ptr = payload;
    lreq.safetensors_path_utf8.bytes = sizeof(payload);
    lreq.suppress_token_ids_i32.ptr = NULL;
    lreq.suppress_token_ids_i32.bytes = 0;
    assert(ag_engine_load_model(fake_eng, &lreq, (AgError*)payload) == AG_ERR_INVALID_ARG);
    for (size_t i = 0; i < sizeof(payload); ++i) assert(payload[i] == 0x5A);
  }

  /* 8. Emit full 256-byte canonical AudioArenaPlan hex for exact binary parity vs Pure-Alien */
  {
    const uint32_t cfgs[3][4] = {{1, 1, 0, 0}, {8, 5, 0, 4}, {32, 1, 1, 8}};
    const char* names[3] = {"PLAN_RAW256_B1M1", "PLAN_RAW256_B8M5", "PLAN_RAW256_B32M1_FP8"};
    for (int ci = 0; ci < 3; ++ci) {
      AgConfig c = {1, 0, cfgs[ci][0], cfgs[ci][1], 224, 445, 3000, 1500, 448, 51866,
                    cfgs[ci][2], cfgs[ci][3], 0, 0};
      AudioArenaPlan p;
      assert(ag_plan_compute_raw(&c, &p) == AG_OK);
      printf("%s=", names[ci]);
      const uint8_t* raw = (const uint8_t*)&p;
      for (size_t i = 0; i < sizeof(AudioArenaPlan); ++i) printf("%02x", raw[i]);
      printf("\n");
    }
  }
}

int main(void) {
  test_checked_views_and_narrowing();
  test_exhaustive_configs_and_burst_k();
  test_live_abi_aliasing_and_sentinels();
  printf("GATE_C_C11_SUITE_PASS\n");
  return 0;
}
