/* tests/multi_target/fixtures/mobile_ml_sampler_harness.c
 * Razor-thin C99/C11 #include "sampler.h" interop + R61-4 pthread re-entrancy caller.
 * All R61-3 edge-case vectors (temperatures, NaN, ties, NULL, wide-128) live in Pure .aln (mobile_ml_sampler_checks.aln). */
#define _POSIX_C_SOURCE 200809L
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>

#include "sampler.h"

int32_t mobile_ml_run_parity(void);
int32_t mobile_ml_sampler_edge_checks(void);

static void *parity_thread(void *arg) {
  *(int32_t *)arg = mobile_ml_run_parity();
  return NULL;
}

int main(void) {
  if (alien_lib_init() != 0) {
    fprintf(stderr, "FAIL alien_lib_init: %s\n", alien_last_error() ? alien_last_error() : "(null)");
    return 1;
  }
  const double smoke[2] = {0.25, 0.75};
  int fail = 0;
  if (ml_sample_argmax((void *)smoke, 2, 0.0) != 1 || alien_last_error() != NULL) {
    fprintf(stderr, "FAIL direct sampler.h smoke\n");
    fail++;
  }
  fail += mobile_ml_sampler_edge_checks();
  int32_t first = mobile_ml_run_parity();
  int32_t second = mobile_ml_run_parity();
  int32_t third = -1;
  pthread_t th;
  if (pthread_create(&th, NULL, parity_thread, &third) == 0) pthread_join(th, NULL);
  if (first != 0 || second != 0 || third != 0) {
    fprintf(stderr, "FAIL mobile_ml_run_parity reruns: first=%d second=%d thread=%d\n", first, second, third);
    fail++;
  }
  int det = alien_lib_thread_detach();
  int shut = alien_lib_shutdown();
  if (det != 0 || shut != 0) { fprintf(stderr, "FAIL detach=%d shutdown=%d\n", det, shut); fail++; }
  if (fail != 0) { fprintf(stderr, "mobile ML sampler harness: %d failure(s)\n", fail); return 1; }
  printf("MOBILE_ML_SAMPLER_HARNESS_OK\n");
  return 0;
}
