;;; The start of the replay as a static AArch64 Linux program, without libc. checks.aln appends this to replay.als.

;; An address as a pointer.
(def- pointer ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))

;; Map a page for the record and exit with the result of the replay. The kernel and the CPU ignore the top byte of an
;; address, where Android's allocator puts a tag, so use one that makes it negative.
(def start () -> i64
  (let-mv ((words (ptr u32 mut)) (_z i64))
    (call-leaf pointer (bit-or (linux-syscall 222 0 4096 3 34 -1 0) 0xb400000000000000))
    (return (linux-syscall 93 (call-leaf replay words)))))
