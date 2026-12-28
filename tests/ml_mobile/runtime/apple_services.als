;;; Scripted Apple services, so that a Linux test can run the native open with ext/ml_mobile/open/ampk_open_ios_s.als.
;;; They log the words that they receive, because Linux gives the Apple values of these words another meaning.

(static-i64 on-mac 0)
(static-i64 bytes 0)
(static-i64 status 0)
(static-i64 locks 0)
(static-i64 file 0)
(static-i64 size 0)
(static-i64 used 0)
(static-buf log 320 :align 16)

;; Store v at an address from C.
(def- as-words ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- store ((addr i64) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf as-words addr)
    (if (or (ptr-null? p) (u>= i 20)) (return 0))
    (ptr-put-u64! p i v))
  (return 0))

;; Log a call as five words: who (1 open, 2 fcntl, 3 fstat, 4 mmap, 5 host_statistics64) and four of its arguments.
(def- note ((who i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (let ((at i64 (static-get used)))
    (static-set! used (+ at 40))
    (if (or (< at 0) (> at (- (len log) 40))) (return 0))
    (put-u64! log at who)
    (put-u64! log (+ at 8) a)
    (put-u64! log (+ at 16) b)
    (put-u64! log (+ at 24) c)
    (put-u64! log (+ at 32) d))
  (return 0))

;; The number of logged words, and word i.
(def mlm_apple_logged () -> i64 (return (shr (static-get used) 3)))
(def mlm_apple_word ((i i64)) -> i64
  (if (u>= i 40) (return -1))
  (return (load-u64 log (shl i 3))))

;; The next opens run on a Mac or not, have n bytes, and get rc from the statistics call. The log restarts.
(def mlm_apple_set ((mac i64) (n i64) (rc i64)) -> i64
  (static-set! on-mac mac)
  (static-set! bytes n)
  (static-set! status rc)
  (static-set! used 0)
  (return 0))

;; The next open or duplicate returns descriptor fd, whose file has n bytes.
(def mlm_apple_file ((fd i64) (n i64)) -> i64
  (static-set! file fd)
  (static-set! size n)
  (return 0))

;; The result of a C function that returns the int v: the upper 32 bits are undefined, so set some.
(def- as-int ((v i64)) -> i64 (return (bit-or (bit-and v 4294967295) (shl 3735928559 32))))

;; The linker sends the C library calls of the open here. The argument of the variadic fcntl is both its third word and
;; its ninth. The Apple struct stat has st_mode at 4 and st_size at 96. The slab is never mapped.
(def mlm_wrap_open ((path i64) (flags i64) (mode i64)) -> i64
  (call-leaf note 1 path flags mode 0)
  (return (call-leaf as-int (static-get file))))
(def mlm_wrap_fcntl ((fd i64) (cmd i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64) (i i64)) -> i64
  (call-leaf note 2 fd cmd c i)
  (return (call-leaf as-int (if (= cmd 4) 0 (static-get file)))))
(def mlm_wrap_fstat ((fd i64) (st i64)) -> i64
  (call-leaf note 3 fd 0 0 0)
  (call-leaf store st 0 (shl 33188 32))
  (call-leaf store st 12 (static-get size))
  (return (call-leaf as-int 0)))
(def mlm_wrap_mmap ((addr i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64
  (call-leaf note 4 prot flags fd off)
  (return -1))

;; The completed lock pairs, or a negative number after a nested lock, a stray unlock or a changed address.
(static-i64 held 0)
(def mlm_apple_locks () -> i64 (return (static-get locks)))
(def os_unfair_lock_lock ((p i64)) -> i64
  (if (or (= p 0) (!= (static-get held) 0)) (static-set! locks -1000000))
  (static-set! held p)
  (return 0))
(def os_unfair_lock_unlock ((p i64)) -> i64
  (static-set! locks (if (= (static-get held) p) (+ (static-get locks) 1) -1000000))
  (static-set! held 0)
  (return 0))

(def ampk_apple_is_ios_on_mac () -> i64 (return (call-leaf as-int (static-get on-mac))))
;; A physical device alone has this allowance, so a Mac that asks for it gets nothing.
(def os_proc_available_memory () -> i64 (return (if (= (static-get on-mac) 0) (static-get bytes) 0)))

;; Port 4660, 16 KiB pages, and half of them each in free_count and inactive_count around an active_count. Like the
;; kernel, the statistics refuse a count below the words that they fill.
(def mach_host_self () -> i64 (return 4660))
(def host_page_size ((host i64) (out i64)) -> i64
  (if (!= (bit-and host 4294967295) 4660) (return 5))
  (call-leaf store out 0 16384)
  (return 0))
;; The 32-bit word at an address from C.
(def- word-at ((addr i64)) -> i64
  (let ((s (slice u8) (slice-from-addr addr 4))) (return (load-u32 s 0))))
(def host_statistics64 ((host i64) (flavor i64) (out i64) (count i64)) -> i64
  (let ((words i64 (call-leaf word-at count)) (half i64 (shr (static-get bytes) 15)))
    (call-leaf note 5 (bit-and host 4294967295) flavor words 0)
    (if (or (!= (bit-and host 4294967295) 4660) (!= flavor 4) (< words 38)) (return 5))
    (call-leaf store out 0 (bit-or half (shl 4000000000 32)))
    (call-leaf store out 1 (bit-or half (shl 4000000000 32))))
  (return (static-get status)))
