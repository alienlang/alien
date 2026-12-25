/* AlienOS Capstone Ring-3 AlienFS Service (dom_id = 3), unified across V1 and V2.1 storage modes:
 * the compact C effect loops around the MIR-verified Typed Alien-S
 * mount/replay/quota/index/policy/visibility/ reply/dispatch FSMs. Syscall and byte helpers, policy
 * view, files_fsm and service wrappers are Pure-Alien (x64_uapp_rt.o, x64_fspol.o, x64_ufiles.o).
 * Layouts, prototypes and their compile-time locks are rendered from kabi_*.aln into files_abi.h.
 */
#include "files_abi.h"
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-const-variable"
#include "capstone_policy_tables.h"
#pragma GCC diagnostic pop
#include "capstone_fs_leaves.h"
#include "files_leaves.h"
#include "policy_abi.h"

const void *const g_fspol_cfg[11] = CAP_FSPOL_CFG_INIT;
int g_v1_saw_aosk, g_v21_mode;
static int v21_blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap);

/* clang-format off */
#include "user_cap_files_store.inc"
#include "user_cap_files_mount.inc"
#include "user_cap_files_pub.inc"
/* clang-format on */

static u8 g_req[4096], g_rep[4096];
u8 *g_commit_pl;

/* clang-format off */
#include "user_cap_files_v21.inc"
#include "user_cap_files_rpc.inc"
/* clang-format on */

const void *const g_ufiles_pol[4] = {CAP_DIGEST_AOSP1, CAP_DIGEST_AOSBS1,
                                     (const void *)(uintptr_t)CAP_FS_GRANTS_LEN,
                                     (const void *)(uintptr_t)CAP_FS_SPACES_LEN};
