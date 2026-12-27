/* tests/multi_target/fixtures/mobile_ml_sampler_harness.c -- the plain C caller of the generated sampler.h; the rest of
 * the harness is mobile_ml_sampler_host.aln. The host calls the library through assembly probes, so this file also
 * hands it the entry points as typed function pointers: that boundary exists on every platform, unlike address
 * thunks written for one object format. */
#include "sampler.h"

int32_t mobile_ml_run_parity(void);
int32_t mobile_ml_sampler_edge_checks(void);

/* 0 when a call through the header's prototypes picks the larger logit and leaves no error. */
int32_t sampler_c_smoke(void) {
  double logits[2] = {0.25, 0.75};
  return ml_sample_argmax(logits, 2, 0.0) != 1 || alien_last_error();
}

struct sampler_api {
  int32_t (*f[6])(void);
};

/* Entry points in the order mobile_ml_sampler_host.aln expects: init, C smoke, edge checks, parity, detach, shutdown. */
const struct sampler_api *sampler_api(void) {
  static const struct sampler_api api = {
      {alien_lib_init, sampler_c_smoke, mobile_ml_sampler_edge_checks, mobile_ml_run_parity, alien_lib_thread_detach,
       alien_lib_shutdown}};
  return &api;
}
