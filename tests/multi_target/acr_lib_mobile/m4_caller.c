/* tests/multi_target/acr_lib_mobile/m4_caller.c -- plain C99 caller of the generated m4.h: links the --acr --lib object,
 * hands its typed entry points to m4_linked.aln for one workload cycle, then checks that a second init fails closed (-1:
 * a library stays shut down until it is unloaded) with an error text. */
#include <stdio.h>
#include "m4.h"

struct m4_api {
  int32_t (*life[3])(void);
  int64_t (*n[3])(int64_t), (*timers)(void), (*dir[2])(const char *, int64_t, int64_t);
};
bool h_m4_linked(const struct m4_api *api, const char *dir);

int main(int argc, char **argv) {
  const struct m4_api api = {{m4_alien_lib_init, m4_alien_lib_thread_detach, m4_alien_lib_shutdown},
                             {m4_fan, m4_ping, m4_tcp}, m4_timers, {m4_ux, m4_file}};
  int ok = m4_alien_abi_version() != 0 && h_m4_linked(&api, argc > 1 ? argv[1] : "/tmp"), again = m4_alien_lib_init();
  const char *err = m4_alien_last_error();
  printf("M4:reinit=%d %s\n", again, err ? err : "(null)");
  ok = ok && again == -1 && err && err[0];
  puts(ok ? "M4:PASS" : "M4:FAIL");
  return !ok;
}
