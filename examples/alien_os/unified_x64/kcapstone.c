/* AlienOS Capstone kernel ABI glue for signed policy tables and AlienFS authority. */
#include "capstone_policy_tables.h"
#include "kernel_abi.h"
#include "kernel_leaves.h"
#include "policy_abi.h"
#if defined(CAPSTONE_PQ_STAGE1) && (CAPSTONE_PQ_STAGE1 != 0)
#include "cap_mldsa65_verify.h"
#define CAP_PQ_CFG                                                                                 \
  (const void *)1ull, (const void *)cap_mldsa65_verify, (const void *)CAP_AOST1_ML_PK
_Static_assert(CAP_MLDSA65_PK_BYTES == 1952u, "ML-DSA-65 PK size mismatch with x64_kcap2_emit.aln");
#else
#define CAP_PQ_CFG (const void *)0, (const void *)0, (const void *)0
#endif
#if defined(CAPSTONE_V21_REQUIRE_TPM) && CAPSTONE_V21_REQUIRE_TPM
#define CAP_REQ_TPM 1ull
#else
#define CAP_REQ_TPM 0ull
#endif

static u64 g_space_mut_owner_gen[4];
#ifdef CAPSTONE_W1_TESTS
static int g_test_afs_bump_writer, g_test_afs_expire_after_end;
static u64 g_test_recv_seq_gate, g_test_recv_seq_fold;
_Static_assert(CAPS_DOM == 1024 && sizeof caps_all == 16 * CAPS_DOM, "capability table layout");
static inline u8 *caps_of(unsigned d) {
  i64 off = capstone_test_caps_offset(caps_all, sizeof caps_all, d);
  if (off < 0) __builtin_trap();
  return caps_all + off;
}
#define CAP_S1_TEST_CB ((const void *)kcap_s1_test_cb)
#define CAP_FSM_TEST_CB ((const void *)kcap_fsm_test_cb)
#else
#define CAP_S1_TEST_CB ((const void *)0)
#define CAP_FSM_TEST_CB ((const void *)0)
#endif
static inline u8 *pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }

#include "kcapstone_afs.inc"

const void *const g_fspol_cfg[11] = CAP_FSPOL_CFG_INIT;
const void *const g_kcap_fsm_cfg[4] = {CAP_FSM_TEST_CB, CAP_SVC_TABLE,
                                       CAP_TBL(CAP_POLICY_C5_SUMMARY)};
const void *const g_nb_net_grants = CAP_NET_GRANTS;
const void *const g_nb_peer_mac = CAP_PEER_MAC;
const void *const g_nb_cfg[2] = {CAP_NET_GRANTS, (const void *)(uintptr_t)CAP_NET_GRANTS_LEN};

#ifdef CAPSTONE_W1_TESTS
/* clang-format off */
#include "kcapstone_w1_tests.inc"
#include "kcapstone_w2_tests.inc"
#include "kcapstone_w3_tests.inc"
#include "kcapstone_fs_tests.inc"
/* clang-format on */
#endif

const void *const g_kcap_s1_cfg[20] = {CAP_AOST1_ED_PK,
                                       CAP_AOST1_KEY_ID,
                                       CAP_AOST1_PLAT_KEY_ID,
                                       CAP_DIGEST_AOSP1,
                                       CAP_DIGEST_AOSBS1,
                                       CAP_DIGEST_AOSD1,
                                       CAP_DIGEST_AOSH1,
                                       CAP_DIGEST_AOSN1,
                                       CAP_DIGEST_AOSN1_NEG,
                                       CAP_DIGEST_AOSI1,
                                       CAP_DIGEST_AOSI1_NEG,
                                       CAP_DIGEST_AOSI1_W1,
                                       CAP_DIGEST_AOSI1_MC,
                                       CAP_DIGEST_AOSI1_W2,
                                       (const void *)(uintptr_t)CAP_REQ_TPM,
                                       CAP_PQ_CFG,
                                       (const void *)afs_boot_verify_policy,
                                       CAP_S1_TEST_CB};
