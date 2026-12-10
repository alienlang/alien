// bench/media/c/fault_asan.c -- sanitized allocator-abort fault test of the oracle harness (design Section 9.1).
//
// Built with the sanitizer compiler and run with ASAN_OPTIONS=allocator_may_return_null=0 and
// max_allocation_size_mb=1400: the request above that limit must abort the process (nonzero status and an
// AddressSanitizer report), which the parent classifies as a harness failure, never as a codec rejection.

#include <stdio.h>
#include <stdlib.h>

int main(void) {
  // A volatile function pointer keeps the optimizer from eliding the unused malloc/free pair.
  void *(*volatile alloc)(size_t) = malloc;
  volatile size_t n = (size_t)1500 << 20;
  void *p = alloc(n);
  printf("allocator returned %s\n", p ? "memory" : "NULL");
  free(p);
  return 0;
}
