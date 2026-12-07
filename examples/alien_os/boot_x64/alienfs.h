#ifndef ALIENFS_H
#define ALIENFS_H

#include <stddef.h>
#include <stdint.h>

#define ALIENFS_KEY_MAX 32u
#define ALIENFS_VALUE_MAX 256u
#define ALIENFS_RECORDS 127u
#define ALIENFS_DEFER_CMDLINE "alienfs.defer"

/* Single mounted volume; callers serialize access. Mount only reads the disk.
 * Fewer than 256 sectors returns -ENODEV without I/O. A zeroed region mounts
 * empty and is formatted on the first put. The same applies to a torn initial
 * format consistent with a partial sector write from zero, if the log is empty.
 * Unrecognized media fails closed; an unsuccessful mount clears the view. */
int alienfs_mount(uint64_t sectors);

/* Keys match [A-Za-z0-9._-]{1,32}. Values are 0..256 raw bytes (NULL for empty).
 * Mutations return 0 after the sector write is durable, or negative errno.
 * A failed write requires remount before another mutation. A full log returns
 * -ENOSPC, even for replacement or deletion; no space is reclaimed. */
int alienfs_put(const char *key, size_t klen, const char *value, size_t vlen);
int alienfs_del(const char *key, size_t klen);

/* Read the last acknowledged in-memory view. Return byte count or negative
 * errno (including -ENOENT for a missing key). There is no NUL terminator.
 * List emits each live key verbatim followed by LF. If cap is too small,
 * return -ENOSPC without copying. out may be NULL only if cap is zero. */
int alienfs_get(const char *key, size_t klen, char *out, size_t cap);
int alienfs_list(char *out, size_t cap);

/* Page through complete key lines. Start at cursor 0; next 0 marks EOF.
 * The cursor indexes the live view, not a snapshot; serialize against mutations. */
int alienfs_list_from(uint64_t cursor, char *out, size_t cap, uint64_t *next);

enum alienfs_recovery { ALIENFS_NOT_RECOVERED, ALIENFS_RECOVERED_TAIL, ALIENFS_RECOVERED_FORMAT };
/* Reports what replay ignored. This persists after the next write repairs the sector. */
int alienfs_recovered(void);
int alienfs_write_failed(void);

#endif
