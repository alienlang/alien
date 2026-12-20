#ifndef ALIENFS_H
#define ALIENFS_H

#include <stddef.h>
#include <stdint.h>

#define ALIENFS_KEY_MAX 32u
#define ALIENFS_VALUE_MAX 256u
#define ALIENFS_RECORDS 127u
#define ALIENFS_DEFER_CMDLINE "alienfs.defer"

struct kv_request;

/* Single mounted volume; callers serialize access. Mount only reads the disk.
 * Fewer than 256 sectors returns -ENODEV without I/O. A zeroed region mounts
 * empty and is formatted on the first put. The same applies to a torn initial
 * format consistent with a partial sector write from zero, if the log is empty.
 * Unrecognized media fails closed; an unsuccessful mount clears the view.
 *
 * Keys match [A-Za-z0-9._-]{1,32}. Values are 0..256 raw bytes. Mutations
 * (SYS_FS_PUT, SYS_FS_DEL via alienfs_exec_req) return 0 after the sector write
 * is durable, or negative errno. A failed write requires remount before another
 * mutation. A full log returns -ENOSPC, even for replacement or deletion; no
 * space is reclaimed.
 *
 * Reads (SYS_FS_GET, SYS_FS_LIST) inspect the last acknowledged in-memory view,
 * returning byte count or negative errno (including -ENOENT for a missing key).
 * SYS_FS_LIST pages complete key lines starting at cursor 0; next cursor 0 marks
 * EOF. The cursor indexes the live view, not a snapshot; serialize mutations. */
int alienfs_crc_selftest(void);
int alienfs_mount(uint64_t sectors);
int alienfs_exec_req(unsigned op, struct kv_request *req);
/* Low byte: write_failed (0/1); bits 8..15: recovery status (0=none, 1=tail, 2=format). */
uint64_t alienfs_status_word(void);

#endif
