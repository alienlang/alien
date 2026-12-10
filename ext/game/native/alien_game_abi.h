/* ext/game/native/alien_game_abi.h -- Portable C11 ABI for AlienGames native hosts (iOS, Android, macOS, Linux). */
#ifndef ALIEN_GAME_ABI_H
#define ALIEN_GAME_ABI_H

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

#define AG_ABI_VERSION 1
#define AG_MAGIC_AGIN  0x4E494741u /* "AGIN" LE */
#define AG_MAGIC_AGOV  0x564F4741u /* "AGOV" LE */
#define AG_MAGIC_AGDL  0x4C444741u /* "AGDL" LE */
#define AG_MAGIC_AGST  0x54534741u /* "AGST" LE */

#define AG_ERR_INTERNAL      (-1)
#define AG_ERR_BAD_INPUT     (-2)
#define AG_ERR_UNINIT        (-3)
#define AG_ERR_LIMIT         (-4)
#define AG_ERR_SCHEMA        (-5)
#define AG_ERR_BUF_TOO_SMALL (-6)
#define AG_ERR_CORRUPT       (-7)

/* Linked directly from an Alien `--target aarch64-apple-ios --lib` or `--target aarch64-linux-android --lib` .o */
int32_t alien_lib_init(void);
int32_t ag_abi_version(void);
int32_t ag_game_id(uint8_t *out_ptr, int32_t out_cap);
int32_t ag_schema_hash(uint8_t *out_ptr, int32_t out_cap);
int32_t ag_param_contract(uint8_t *out_ptr, int32_t out_cap);
int32_t ag_fixed_dt_us(void);
int32_t ag_last_needed(void);
int32_t ag_init(int32_t seed, int32_t vw, int32_t vh);
int32_t ag_telemetry(uint8_t *out_ptr, int32_t out_cap);
int32_t ag_step(const uint8_t *in_ptr, int32_t in_len, const uint8_t *ovr_ptr, int32_t ovr_len, int32_t dt_us);
int32_t ag_render(uint8_t *out_ptr, int32_t out_cap);
int32_t ag_snapshot(uint8_t *out_ptr, int32_t out_cap);
int32_t ag_restore(const uint8_t *in_ptr, int32_t in_len);

#ifdef __cplusplus
}
#endif
#endif /* ALIEN_GAME_ABI_H */
