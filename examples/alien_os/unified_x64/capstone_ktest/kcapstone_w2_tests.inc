/* AlienOS Capstone Wave-2 live 4-vCPU KVM test driver (included by kcapstone.c only under
 * CAPSTONE_W1_TESTS, so release kernels have zero test symbols). The assertions live in
 * capstone_kt_w2.aln, MIR-verified Typed Alien-S runs and plans them, and the shared effect loop in
 * kcapstone_w1_tests.inc performs what the planner decided. Only the Wave-2 context, its RPC page,
 * and the buffers its machine sees are specific to this file. */

_Noreturn void capstone_run_w2_test(u64 mode) {
  static struct kt_w2_ctx c;
  static u8 pg[4096];
  u64 d[12];
  (void)kt_w1w2_ctx_init(&c, sizeof c, (i64)mode);
  for (;;) {
    i64 act = kt_w2_step((u8 *)&c, (i64)sizeof c, pg, (i64)sizeof pg, doms,
                         (i64)sizeof doms, g_cap32_tbl, (i64)sizeof g_cap32_tbl, caps_all,
                         (i64)sizeof caps_all, (u8 *)&kcs, (i64)sizeof kcs);
    kt_w1w2_effect((u8 *)&c, sizeof c, pg, kt_w1w2_plan(2, act, &c, sizeof c, d, sizeof d), d);
  }
}
