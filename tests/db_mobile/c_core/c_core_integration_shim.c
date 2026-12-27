/* Symbols of the linked engine that extern-c refuses to name, and what only the preprocessor knows, for c_core_integration_suite.aln. */
#include "adm_core.h"

extern int32_t alien_lib_init(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);
extern const char *alien_last_error(void);
extern int64_t adm_profile_level(void);
extern int64_t adm_serve_loop(void *ctx);
extern int64_t alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint64_t res_id);
extern int32_t alien_ext_bytes_unpin(int64_t slot_tok);
extern int32_t alien_ext_bytes_revoke(int64_t slot_tok);
extern int32_t alien_ext_bytes_set_va_cap(uint64_t cap_bytes);

int64_t int_ext_reg(const void *b, size_t n, uint64_t tag, uint32_t um, uint64_t rid) { return alien_ext_bytes_register(b, n, tag, um, rid); }
int32_t int_ext_unpin(int64_t tok) { return alien_ext_bytes_unpin(tok); }
int32_t int_ext_revoke(int64_t tok) { return alien_ext_bytes_revoke(tok); }
int32_t int_ext_set_va_cap(uint64_t cap) { return alien_ext_bytes_set_va_cap(cap); }

const AdmEngineOps *int_serve_loop_ops(void) {
    static const AdmEngineOps ops = { alien_lib_init, alien_lib_thread_detach, alien_lib_shutdown, alien_last_error, adm_profile_level, adm_serve_loop };
    return &ops;
}

bool int_has_seal(void) {
#ifdef ADM_HAS_SEAL
    return true;
#else
    return false;
#endif
}
