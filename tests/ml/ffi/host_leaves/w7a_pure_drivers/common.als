;;; tests/ml/ffi/host_leaves/w7a_pure_drivers/common.als -- Shared part of the Typed Alien-S drivers for
;;; m18_w7a_parquet_dynemb_fs_test.aln: C library imports, tracked heap buffers, plain memory access and text building.
;;; The suite joins this part with one driver part into a single module, because Typed Alien-S compiles one file.
;;;
;;; Every test buffer is its own malloc or calloc block of exactly the size the check names, so Valgrind Memcheck
;;; still reports a one-byte read or write past any of them. Buffers from buf and dup are registered and freed by
;;; free_all before the driver exits, which keeps the leak check exact; checks that test a buffer's own lifetime
;;; use c_malloc and c_free directly.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (sz i64)) -> i64)
(extern-leaf c_realloc "realloc" ((p i64) (n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memcmp "memcmp" ((a i64) (b i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b i64)) -> i64)
(extern-leaf c_strncmp "strncmp" ((a i64) (b i64) (n i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pat i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_read "read" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> i64)
(extern-leaf c_socket "socket" ((d i64) (ty i64) (p i64)) -> i64)
(extern-leaf c_connect "connect" ((fd i64) (a i64) (n i64)) -> i64)
(extern-leaf c_usleep "usleep" ((n i64)) -> i64)
(extern-leaf c_abort "abort" () -> i64)
(extern-leaf c_exit "exit" ((n i64)) -> i64)

;; Views of an address as typed pointers. Address 0 traps on use, which is what a driver bug deserves.
(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u16p ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_f32p ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- as_f64p ((a i64)) -> (values (ptr f64 mut) i64) (return (values a 0)))

;; Plain loads and stores by address, at each width a driver needs.
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- sto ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- ldu ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- ldi ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (sar (shl (ptr-load-u32 p z) 32) 32))))
(def- stoi ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- ldh ((a i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p a) (return (ptr-load-u16 p z))))
(def- stoh ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p a) (ptr-put-u16! p z (bit-and v 65535)) (return 0)))
(def- ldb ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
(def- stob ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (ptr-put-u8! p z (bit-and v 255)) (return 0)))
(def- ldf ((a i64)) -> f32
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (return (ptr-load-f32 p z))))
(def- stof ((a i64) (v f32)) -> i64
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (ptr-put-f32! p z v) (return 0)))
(def- ldd ((a i64)) -> f64
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p a) (return (ptr-load-f64 p z))))
(def- stod ((a i64) (v f64)) -> i64
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p a) (ptr-put-f64! p z v) (return 0)))

;; Word, int and byte at an index, and their stores. Addresses stay plain i64, so a caller can also pass a
;; deliberately hostile address such as 0 or -8 to a leaf.
(def- w ((p i64) (i i64)) -> i64 (return (call-leaf ld (+ p (shl i 3)))))
(def- ws ((p i64) (i i64) (v i64)) -> i64 (return (call-leaf sto (+ p (shl i 3)) v)))
(def- q ((p i64) (i i64)) -> i64 (return (call-leaf ldi (+ p (shl i 2)))))
(def- qu ((p i64) (i i64)) -> i64 (return (call-leaf ldu (+ p (shl i 2)))))
(def- qs ((p i64) (i i64) (v i64)) -> i64 (return (call-leaf stoi (+ p (shl i 2)) v)))

;; The registry of buffers free_all releases, plus the check number a failure reports.
(static-i64 reg-p 0)
(static-i64 reg-n 0)
(static-i64 reg-c 0)
(static-i64 rng-s 0x9e3779b97f4a7c15)

;; Write n bytes at p to standard error, ignoring a short write on a dying process.
(def- ewrite ((p i64) (n i64)) -> i64 (return (call-leaf c_write 2 p n)))

;; Decimal text of v as an unsigned 64-bit value at p, with at least pad digits. Returns the length.
(def- fmt_u64 ((p i64) (v i64) (pad i64)) -> i64
  (let ((n i64 0) (tt i64 v) (i i64 0) (z i64 0))
    (local-buf d 32)
    (if (= tt 0) (progn (put! d 0 48) (set! n 1)))
    (while (!= tt 0)
      (put! d n (+ 48 (urem tt 10)))
      (set! n (+ n 1))
      (set! tt (udiv tt 10)))
    (while (< (+ z n) pad)
      (call-leaf stob (+ p z) 48)
      (set! z (+ z 1)))
    (while (< i n)
      (call-leaf stob (+ p (+ z i)) (at d (- (- n 1) i)))
      (set! i (+ i 1)))
    (return (+ z n))))

;; Copy a literal to a fresh heap block, for the rare message that needs one before any buffer exists.
(def- litbuf ((s (slice u8))) -> i64
  (let ((p i64 (call-leaf c_malloc (+ (len s) 1))) (i i64 0))
    (while (< i (len s))
      (call-leaf stob (+ p i) (at s i))
      (set! i (+ i 1)))
    (call-leaf stob (+ p (len s)) 0)
    (return p)))

;; Report check id and abort, the way the assert() checks this driver replaces ended the process.
(def- fail ((id i64)) -> i64
  (let ((p i64 (call-leaf litbuf (bytes "FAIL check "))) (b i64 (call-leaf c_malloc 32)) (n i64 0))
    (call-leaf ewrite p 11)
    (set! n (call-leaf fmt_u64 b id 1))
    (call-leaf ewrite b n)
    (call-leaf stob b 10)
    (call-leaf ewrite b 1)
    (return (call-leaf c_abort))))

;; Report check id with a NUL-terminated detail string, then abort.
(def- fail_s ((id i64) (s i64)) -> i64
  (call-leaf ewrite s (call-leaf c_strlen s))
  (return (call-leaf fail id)))

;; Register p for free_all and return it. A null allocation is a driver failure, never a check that passes.
(def- reg ((p i64)) -> i64
  (let ((n i64 (static-get reg-n)) (c i64 (static-get reg-c)) (tt i64 (static-get reg-p)))
    (if (= p 0) (call-leaf fail 900001))
    (if (>= n c)
      (progn
        (set! c (if (= c 0) 256 (* c 2)))
        (set! tt (call-leaf c_realloc tt (shl c 3)))
        (if (= tt 0) (call-leaf fail 900002))
        (static-set! reg-p tt)
        (static-set! reg-c c)))
    (call-leaf ws tt n p)
    (static-set! reg-n (+ n 1))
    (return p)))

;; A zeroed heap buffer of exactly n bytes, freed by free_all.
(def- buf ((n i64)) -> i64 (return (call-leaf zbuf n)))
(def- zbuf ((n i64)) -> i64 (return (call-leaf reg (call-leaf c_calloc 1 (if (> n 0) n 1)))))

;; A heap copy of a literal with a trailing NUL, freed by free_all. The block ends right after the NUL, so a
;; leaf that reads past the text it was given is an error rather than a lucky byte.
(def- dup ((s (slice u8))) -> i64 (return (call-leaf reg (call-leaf litbuf s))))

;; Free every registered buffer and the registry itself.
(def- free_all () -> i64
  (let ((i i64 0) (tt i64 (static-get reg-p)) (n i64 (static-get reg-n)))
    (while (< i n)
      (call-leaf c_free (call-leaf w tt i))
      (set! i (+ i 1)))
    (call-leaf c_free tt)
    (static-set! reg-p 0)
    (static-set! reg-n 0)
    (static-set! reg-c 0)
    (return 0)))

;; Copy a literal to p without a NUL and return its length.
(def- putlit ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (call-leaf stob (+ p i) (at s i))
      (set! i (+ i 1)))
    (return (len s))))

;; True as 1 when the NUL-terminated text at p equals a literal, and when it starts with one.
(def- eq_lit ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (if (!= (call-leaf ldb (+ p i)) (at s i)) (return 0))
      (set! i (+ i 1)))
    (return (if (= (call-leaf ldb (+ p i)) 0) 1 0))))
(def- pre_lit ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (if (!= (call-leaf ldb (+ p i)) (at s i)) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; True as 1 when the n bytes at p equal a literal of the same length.
(def- mem_lit ((p i64) (s (slice u8)) (n i64)) -> i64
  (let ((i i64 0))
    (if (!= n (len s)) (return 0))
    (while (< i n)
      (if (!= (call-leaf ldb (+ p i)) (at s i)) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; Append a literal, a NUL-terminated string, an unsigned decimal or a signed decimal at p + pos. Each returns
;; the new position and keeps a NUL after the text, so the buffer is a C string at every step.
(def- add_lit ((p i64) (pos i64) (s (slice u8))) -> i64
  (let ((n i64 (+ pos (call-leaf putlit (+ p pos) s))))
    (call-leaf stob (+ p n) 0)
    (return n)))
(def- add_str ((p i64) (pos i64) (s i64)) -> i64
  (let ((n i64 (call-leaf c_strlen s)))
    (call-leaf c_memcpy (+ p pos) s n)
    (call-leaf stob (+ p (+ pos n)) 0)
    (return (+ pos n))))
(def- add_u ((p i64) (pos i64) (v i64)) -> i64
  (let ((n i64 (+ pos (call-leaf fmt_u64 (+ p pos) v 1))))
    (call-leaf stob (+ p n) 0)
    (return n)))
(def- add_i ((p i64) (pos i64) (v i64)) -> i64
  (if (< v 0)
    (return (call-leaf add_u p (call-leaf add_lit p pos (bytes "-")) (neg v)))
    (return (call-leaf add_u p pos v))))

;; Parse an unsigned decimal at p + pos into the word at out. Returns the position after it, or -1 when no
;; digit stands there. This is the %llu of the sscanf calls the drivers used to make, without a format string.
(def- scan_u ((p i64) (pos i64) (out i64)) -> i64
  (let ((i i64 pos) (v i64 0) (c i64 0))
    (set! c (call-leaf ldb (+ p i)))
    (if (or (< c 48) (> c 57)) (return -1))
    (while (and (>= c 48) (<= c 57))
      (set! v (+ (* v 10) (- c 48)))
      (set! i (+ i 1))
      (set! c (call-leaf ldb (+ p i))))
    (call-leaf sto out v)
    (return i)))

;; Match a literal prefix at p and then one unsigned decimal into out, the "OK 3 %llu" shape. Returns 1 on a
;; match and 0 otherwise.
(def- scan_ok ((p i64) (s (slice u8)) (out i64)) -> i64
  (if (= (call-leaf pre_lit p s) 0)
    (return 0)
    (return (if (< (call-leaf scan_u p (len s) out) 0) 0 1))))

;; The seeded generator every fuzz leg shares, in the order the checks run. Changing a leg changes every later
;; input, so the legs keep their original order and draw counts.
(def- rng () -> i64
  (let ((z i64 (+ (static-get rng-s) 0x9e3779b97f4a7c15)))
    (static-set! rng-s z)
    (set! z (* (bit-xor z (shr z 30)) 0xbf58476d1ce4e5b9))
    (set! z (* (bit-xor z (shr z 27)) 0x94d049bb133111eb))
    (return (bit-xor z (shr z 31)))))

;; Copy field f of record r of a table to out with a NUL, and return its length. Tables below hold records
;; separated by a tilde and fields separated by a backtick, which no request or reply text contains.
(def- fld ((tab (slice u8)) (r i64) (f i64) (out i64)) -> i64
  (let ((i i64 0)
        (k i64 0)
        (n i64 0))
    (while (< k r)
      (while (and (< i (len tab)) (!= (at tab i) 126)) (set! i (+ i 1)))
      (set! i (+ i 1))
      (set! k (+ k 1)))
    (set! k 0)
    (while (< k f)
      (while (and (< i (len tab)) (!= (at tab i) 96)) (set! i (+ i 1)))
      (set! i (+ i 1))
      (set! k (+ k 1)))
    (while (and (< i (len tab)) (!= (at tab i) 96) (!= (at tab i) 126))
      (call-leaf stob (+ out n) (at tab i))
      (set! n (+ n 1))
      (set! i (+ i 1)))
    (call-leaf stob (+ out n) 0)
    (return n)))

;; Signed decimal in field f of record r, for the numeric columns of a table.
(def- fld_i ((tab (slice u8)) (r i64) (f i64)) -> i64
  (let ((b i64 (call-leaf c_malloc 64)) (v i64 0) (o i64 (call-leaf c_malloc 8)) (sg i64 1) (p i64 0))
    (call-leaf fld tab r f b)
    (if (= (call-leaf ldb b) 45) (progn (set! sg -1) (set! p 1)))
    (call-leaf scan_u b p o)
    (set! v (* sg (call-leaf ld o)))
    (call-leaf c_free b)
    (call-leaf c_free o)
    (return v)))

;; Print a literal and a newline to standard output.
(def- say ((s (slice u8))) -> i64
  (let ((p i64 (call-leaf litbuf s)))
    (call-leaf c_write 1 p (len s))
    (call-leaf stob p 10)
    (call-leaf c_write 1 p 1)
    (call-leaf c_free p)
    (return 0)))

;; One handle after a literal prefix, or a failure naming the check.
(def- handle1 ((r i64) (s (slice u8)) (id i64)) -> i64
  (let ((o i64 (call-leaf c_calloc 1 8)) (v i64 0))
    (if (= (call-leaf scan_ok r s o) 0) (call-leaf fail_s id r))
    (set! v (call-leaf ld o))
    (call-leaf c_free o)
    (return v)))

;; Two handles after a literal prefix, into words 0 and 1 of out.
(def- handle2 ((r i64) (s (slice u8)) (out i64) (id i64)) -> i64
  (let ((pos i64 0))
    (if (= (call-leaf pre_lit r s) 0) (call-leaf fail_s id r))
    (set! pos (call-leaf scan_u r (len s) out))
    (if (or (< pos 0) (!= (call-leaf ldb (+ r pos)) 32)) (call-leaf fail_s id r))
    (if (< (call-leaf scan_u r (+ pos 1) (+ out 8)) 0) (call-leaf fail_s id r))
    (return 0)))

;; True as 1 when a reply starts with a literal and contains another.
(def- has ((r i64) (s (slice u8))) -> i64
  (let ((p i64 (call-leaf c_malloc (+ (len s) 1))) (v i64 0))
    (call-leaf putlit p s)
    (call-leaf stob (+ p (len s)) 0)
    (set! v (if (!= (call-leaf c_strstr r p) 0) 1 0))
    (call-leaf c_free p)
    (return v)))

;; Fail with a check number when a condition doesn't hold.
(def- ck ((cond i64) (id i64)) -> i64
  (if (= cond 0) (call-leaf fail id))
  (return 0))

;; Equality as a word, because comparisons in this dialect are booleans.
(def- eqw ((a i64) (b i64)) -> i64 (return (if (= a b) 1 0)))

(extern-leaf c_dlsym "dlsym" ((a0 i64) (a1 i64)) -> i64)

;; Address of a symbol in this program. The toolchain here doesn't accept the external-data flag, and a
;; lookup needs no flag at all.
(def- sym_addr ((name (slice u8))) -> i64
  (let ((p i64 (call-leaf litbuf name)) (v i64 0))
    (set! v (call-leaf c_dlsym 0 p))
    (call-leaf c_free p)
    (return v)))

;; A C int return, sign-extended from its low half.
(def- cint ((v i64)) -> i64
  (let ((p i64 (call-leaf c_malloc 8)) (r i64 0))
    (call-leaf sto p v)
    (set! r (call-leaf ldi p))
    (call-leaf c_free p)
    (return r)))
