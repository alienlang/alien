/* Thin 14-line C11 SysV-ABI forwarding shim for the 5 24-byte by-value AeSlotLease entrypoints
 * in alien_embed_cuda.h; all 27 other C-ABI entrypoints export directly from Pure-Alien ae_engine.aln. */
#include "alien_embed_cuda.h"
#define AE_EXP __attribute__((visibility("default")))
extern int32_t ae_engine_abort_slot_p(AeEngine *, uint32_t, uint64_t, AeError *);
extern int32_t ae_engine_submit_slot_p(AeEngine *, uint32_t, uint64_t, const AeBatchDesc *, AeError *);
extern int32_t ae_engine_query_slot_p(AeEngine *, uint32_t, uint64_t, AeBatchStats *, AeError *);
extern int32_t ae_engine_wait_slot_p(AeEngine *, uint32_t, uint64_t, AeBatchStats *, AeError *);
extern int32_t ae_engine_release_slot_p(AeEngine *, uint32_t, uint64_t, AeError *);
AE_EXP int32_t ae_engine_abort_slot(AeEngine *e, AeSlotLease l, AeError *r) { return ae_engine_abort_slot_p(e, l.slot_id, l.generation, r); }
AE_EXP int32_t ae_engine_submit_slot(AeEngine *e, AeSlotLease l, const AeBatchDesc *d, AeError *r) { return ae_engine_submit_slot_p(e, l.slot_id, l.generation, d, r); }
AE_EXP int32_t ae_engine_query_slot(AeEngine *e, AeSlotLease l, AeBatchStats *s, AeError *r) { return ae_engine_query_slot_p(e, l.slot_id, l.generation, s, r); }
AE_EXP int32_t ae_engine_wait_slot(AeEngine *e, AeSlotLease l, AeBatchStats *s, AeError *r) { return ae_engine_wait_slot_p(e, l.slot_id, l.generation, s, r); }
AE_EXP int32_t ae_engine_release_slot(AeEngine *e, AeSlotLease l, AeError *r) { return ae_engine_release_slot_p(e, l.slot_id, l.generation, r); }
