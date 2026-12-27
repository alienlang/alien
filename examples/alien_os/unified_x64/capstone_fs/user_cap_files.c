/* AlienOS Capstone Ring-3 AlienFS Service (dom_id = 3), unified across V1 and V2.1 storage modes. C
 * only owns the static buffers and performs effects: the ufs_*_step FSMs (capstone_ufiles_*_s.als)
 * decide what happens next, and the ucf_* leaves (user_cap_files_leaves.aln) move state in and out
 * of their contexts and turn each action into one bounds-checked struct ufs_fx. Syscall and byte
 * helpers, policy view, files_fsm and service wrappers are Pure-Alien (x64_uapp_rt.o, x64_fspol.o,
 * x64_ufiles.o). Layouts, prototypes, effect opcodes and their compile-time locks are rendered from
 * kabi_*.aln into files_abi.h.
 */
#include "files_abi.h"
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-const-variable"
#include "capstone_policy_tables.h"
#pragma GCC diagnostic pop
#include "capstone_fs_leaves.h"
#include "files_leaves.h"
#include "policy_abi.h"

/* An object as a leaf slice (base, length), as a region row, a region row from base and length, a
 * word as a pointer. */
#define SL(x) &(x), sizeof(x)
#define RO(x) RG(&(x), sizeof(x))
#define RG(p, n) {(u64)(uintptr_t)(p), (n)}
#define P(v) ((void *)(uintptr_t)(v))
/* The service heap. fs_files_init_heap always places it here, so region tables can be constant. */
#define HP ((struct afs_heap *)AFS_HEAP_BASE)

const void *const g_fspol_cfg[11] = CAP_FSPOL_CFG_INIT;
const void *const g_ufiles_pol[4] = {CAP_DIGEST_AOSP1, CAP_DIGEST_AOSBS1, P(CAP_FS_GRANTS_LEN),
                                     P(CAP_FS_SPACES_LEN)};
struct ufs_regs g_ufs = {.cache_blk = 0xffffffffu};
static struct rpc_ctx g_rpc; /* also owns the blob and CID that a client publication stores */

static void fx_run(struct ufs_fx *f, u64 *m);

/* clang-format off */
#include "user_cap_files_store.inc"
#include "user_cap_files_mount.inc"
#include "user_cap_files_pub.inc"
#include "user_cap_files_v21.inc"
#include "user_cap_files_rpc.inc"
/* clang-format on */
