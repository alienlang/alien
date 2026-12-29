;;; Libraries that the preload hooks forward to in preload_hooks_test.aln: CUDA functions that log their arguments, a
;;; CUPTI that reports made-up records, a malloc that calls calloc, and a dlsym that allocates and changes errno during a
;;; lookup, as the C library's may. Each library exports only its part.

(extern-leaf si_call ((fn i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
;; Address of si_words as a number, and name i of the lookups.
(extern-leaf si_words_at () -> i64)
(extern-leaf si_name ((i i64)) -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b i64)) -> i32)
(extern-leaf c_getenv "getenv" ((name i64)) -> i64)
(extern-leaf c_dlvsym "dlvsym" ((handle i64) (name i64) (version i64)) -> i64)
(extern-leaf si_errno_at () -> i64)
(extern-leaf si_malloc "malloc" ((n i64)) -> i64)
(extern-leaf si_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf si_realloc "realloc" ((p i64) (n i64)) -> i64)
(extern-leaf si_free "free" ((p i64)) -> void)
(extern-leaf si_memalign "posix_memalign" ((out i64) (align i64) (n i64)) -> i32)
(extern-leaf si_aligned "aligned_alloc" ((align i64) (n i64)) -> i64)
(extern-leaf si_mmap "mmap" ((a i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf si_sbrk "sbrk" ((n i64)) -> i64)
;; Real allocation functions under names that no hook replaces.
(extern-leaf si_real_malloc () -> i64)
(extern-leaf si_real_calloc () -> i64)
(extern-leaf si_real_realloc () -> i64)
(extern-leaf si_real_free () -> i64)
(extern-leaf si_real_memalign () -> i64)
(extern-leaf si_real_mmap () -> i64)
(extern-leaf si_real_sbrk () -> i64)
(extern-leaf si_get_at () -> i64)

;; 64 words that the driver reads and writes: results to give, and what was seen.
(static-buf si_words 512 :align 64 :export)

(def- as_words ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- poke ((addr i64) (v i64)) -> void
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_words addr) (ptr-put-u64! p z v)))
(def- peek ((addr i64)) -> i64
  (let ((word (slice u8) (slice-from-addr addr 8))) (return (load-u64 word 0))))
(def- as_ints ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- set_errno ((v i64)) -> void
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_ints (call-leaf si_errno_at)) (ptr-put-u32! p z (bit-and v 0xffffffff))))
(def- errno () -> i64
  (let ((word (slice u8) (slice-from-addr (call-leaf si_errno_at) 4))) (return (load-u32 word 0))))
(def- get ((i i64)) -> i64 (return (load-u64 si_words (* (bit-and i 63) 8))))
(def- set ((i i64) (v i64)) -> void (put-u64! si_words (* (bit-and i 63) 8) v))
(def- count ((i i64)) -> void (call-leaf set i (+ (call-leaf get i) 1)))
(def si_get ((i i32)) -> i64 (return (call-leaf get i)))
(def si_set ((i i32) (v i64)) -> void (call-leaf set i v))

;; ---- CUDA ----

;; Function i logs its number in word 1 and its arguments in 2 to 7, and returns 100 + i. Word 0 counts calls.
(def si_cuda ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (ra i64) (i i64)) -> i64
  (call-leaf count 0)
  (call-leaf set 1 i)
  (call-leaf set 2 a0) (call-leaf set 3 a1) (call-leaf set 4 a2)
  (call-leaf set 5 a3) (call-leaf set 6 a4) (call-leaf set 7 a5)
  (return (+ i 100)))

;; ---- CUPTI ----

;; Words: 0 the step that fails, 1 the flush result, 2 the drop result, 3 dropped records, 4 records per flush, 5 the
;; status after the last record, 8 to 12 calls of subscribe, enable, register, activity and flush, 13 wrong arguments,
;; 16 the driver callback, 17 and 18 the buffer callbacks, 19 the next record.
(def- step ((i i64) (ok i64)) -> i32
  (call-leaf count (+ i 7))
  (if (= ok 0) (call-leaf count 13))
  (return (if (= (call-leaf get 0) i) 1 0)))
(def si_subscribe ((out i64) (callback i64) (user i64)) -> i32
  (call-leaf poke out 0x5ab)
  (call-leaf set 16 callback)
  (return (call-leaf step 1 (if (and (!= callback 0) (= user 0)) 1 0))))
(def si_enable ((on i64) (subscriber i64) (domain i64)) -> i32
  (return (call-leaf step 2 (if (and (= on 1) (= subscriber 0x5ab) (= domain 1)) 1 0))))
(def si_register ((request i64) (complete i64)) -> i32
  (call-leaf set 17 request)
  (call-leaf set 18 complete)
  (return (call-leaf step 3 1)))
(def si_activity ((kind i64)) -> i32 (return (call-leaf step 4 (if (= kind 49) 1 0))))

;; Records have 16 bytes, of which the first two u32 words matter. Of 6 records, 2 are MEMORY2 allocations.
(def- fill ((buffer i64) (n i64)) -> void
  (let ((i i64 0))
    (while (< i n)
      (call-leaf poke (+ buffer (* i 16)) (bit-or (if (= (urem i 3) 2) 50 49) (shl (+ 1 (bit-and i 1)) 32)))
      (set! i (+ i 1)))))
(def si_next ((buffer i64) (size i64) (record i64)) -> i32
  (let ((i i64 (call-leaf get 19)))
    (if (>= (* i 16) size) (progn (call-leaf set 19 0) (return (call-leaf get 5))))
    (call-leaf set 19 (+ i 1))
    (call-leaf poke record (+ buffer (* i 16)))
    (return 0)))
;; Asks for a buffer. Its address, size and record limit go to words 24 to 26.
(def si_request () -> i64
  (let ((at i64 (+ (call-leaf si_words_at) 192)))
    (call-leaf set 24 -1) (call-leaf set 25 -1) (call-leaf set 26 -1)
    (call-leaf si_call (call-leaf get 17) at (+ at 8) (+ at 16) 0 0 0)
    (return (call-leaf get 24))))
(def si_complete ((buffer i64) (size i64)) -> void
  (call-leaf si_call (call-leaf get 18) 0 0 buffer 262144 size 0))
(def si_flush ((flag i64)) -> i32
  (let ((n i64 (call-leaf get 4)) (b i64 0))
    (call-leaf step 5 (if (= flag 1) 1 0))
    (if (> n 0)
      (progn
        (set! b (call-leaf si_request))
        (call-leaf fill b n)
        (call-leaf si_complete b (* n 16))))
    (return (call-leaf get 1))))
(def si_dropped ((ctx i64) (stream i64) (out i64)) -> i32
  (if (or (!= ctx 0) (!= stream 0)) (call-leaf count 13))
  (call-leaf poke out (call-leaf get 3))
  (return (call-leaf get 2)))
;; Reports driver call id at its start (site 0) or end (site 1). A site below 0 passes no data.
(def si_fire ((domain i64) (id i64) (site i64)) -> void
  (call-leaf set 27 site)
  (call-leaf si_call (call-leaf get 16) 0 domain id (if (< site 0) 0 (+ (call-leaf si_words_at) 216)) 0 0))

;; ---- dlsym ----

;; True (1) if name is name i of the lookups.
(def- named ((name i64) (i i64)) -> i64 (return (if (= (call-leaf c_strcmp name (call-leaf si_name i)) 0) 1 0)))
;; Calls every allocation function while the first lookup runs, and logs what they return in words 32 to 44, errno after the
;; refused posix_memalign and mmap in 46 and 47, and whether malloc(0) gave a block in 48.
(def- allocate_inside () -> void
  (let* ((p i64 (call-leaf si_malloc 24)) (q i64 (call-leaf si_calloc 3 15)))
    (call-leaf poke p 0x1122334455667788)
    (call-leaf set 32 (- q p))
    (call-leaf set 33 (call-leaf peek q))
    (let ((r i64 (call-leaf si_realloc p 40)))
      (call-leaf set 34 (- r q))
      (call-leaf set 35 (call-leaf peek r))
      (call-leaf set 36 (call-leaf si_realloc r 0))
      (call-leaf si_free r)
      (call-leaf set 45 r))
    (call-leaf set 37 (call-leaf si_malloc 70000))
    (call-leaf set 38 (call-leaf si_calloc 0x100000000 0x100000000))
    (call-leaf set_errno 555)
    (call-leaf set 39 (call-leaf si_memalign (call-leaf si_words_at) 64 64))
    (call-leaf set 46 (call-leaf errno))
    (call-leaf set 40 (call-leaf si_aligned 64 64))
    (call-leaf set 41 (call-leaf si_mmap 0 4096 3 34 -1 0))
    (call-leaf set 47 (call-leaf errno))
    (call-leaf set 42 (call-leaf si_sbrk 0))
    (call-leaf set 43 (call-leaf si_realloc (call-leaf si_words_at) 8))
    (call-leaf set 48 (if (= (call-leaf si_malloc 0) 0) 0 1))
    (call-leaf set 44 (- (call-leaf si_malloc 1) q))))
;; The next malloc of a library that calls another hooked function on the way.
(def si_nested ((n i64)) -> i64
  (call-leaf si_free (call-leaf si_calloc 1 8))
  (return (call-leaf si_call (call-leaf si_real_malloc) n 0 0 0 0 0)))
;; Calls calloc while calloc is looked up. The gate has 4096 bytes for that. Words: 32 one byte more, 33 errno after it, 34
;; whether all of them make a zeroed block, 35 one byte then, 36 lookups so far.
(def- calloc_inside () -> void
  (call-leaf set 32 (call-leaf si_calloc 1 4097))
  (call-leaf set 33 (call-leaf errno))
  (let ((p i64 (call-leaf si_calloc 64 64)))
    (call-leaf set 34 (if (and (!= p 0) (= (call-leaf peek p) 0) (= (call-leaf peek (+ p 4088)) 0)) 1 0))
    (if (!= p 0) (progn (call-leaf poke p -1) (call-leaf poke (+ p 4088) -1))))
  (call-leaf set 35 (call-leaf si_calloc 1 1))
  (call-leaf set 36 (call-leaf get 31)))
;; While malloc is looked up, calls aligned_alloc, which needs a lookup of its own, and then functions that must still know
;; that they are inside the outer one. Words: 32 whether aligned_alloc worked, 33 errno after it, 34 the first block of calloc
;; is zeroed, 35 to 37 distances of the next blocks from it, 38 and 39 sizes that don't fit, 40 lookups so far, 41 whether
;; aligned_alloc still works.
(def- nested_inside () -> void
  (call-leaf set_errno 555)
  (let ((a i64 (call-leaf si_aligned 64 64)))
    (call-leaf set 32 (if (and (!= a 0) (= (bit-and a 63) 0)) 1 0))
    (call-leaf set 33 (call-leaf errno))
    (call-leaf si_call (call-leaf si_real_free) a 0 0 0 0 0))
  (let ((p i64 (call-leaf si_calloc 9 9)))
    (call-leaf set 34 (if (and (!= p 0) (= (call-leaf peek p) 0) (= (call-leaf peek (+ p 73)) 0)) 1 0))
    (call-leaf set 35 (- (call-leaf si_calloc 3 5) p))
    (call-leaf set 36 (- (call-leaf si_malloc 100) p))
    (call-leaf set 37 (- (call-leaf si_calloc 0 8) p)))
  (call-leaf set 38 (call-leaf si_calloc 8 500))
  (call-leaf set 39 (call-leaf si_calloc 0x100000000 0x100000000))
  (call-leaf set 40 (call-leaf get 31))
  (let ((a i64 (call-leaf si_aligned 64 64)))
    (call-leaf set 41 (if (!= a 0) 1 0))
    (call-leaf si_call (call-leaf si_real_free) a 0 0 0 0 0)))
;; The driver's own lookups go to the C library's dlsym, except the one of dl_get. Those of a next function, which word 31
;; counts, change errno. FAKE_DLSYM picks what else they do: "none" finds nothing, "pool" allocates during the first lookup
;; and doesn't find posix_memalign, "calloc" calls calloc during the lookup of calloc, and "nested" calls functions that need
;; another lookup during the one of malloc.
(def si_dlsym ((handle i64) (name i64)) -> i64
  (if (= (call-leaf named name 7) 1) (return (call-leaf si_get_at)))
  (if (!= handle -1)
    (return (call-leaf si_call (call-leaf c_dlvsym -1 (call-leaf si_name 8) (call-leaf si_name 14)) handle name 0 0 0 0)))
  (call-leaf count 31)
  (let ((fn i64 (call-leaf next_function name)))
    (call-leaf set_errno 777)
    (return fn)))
(def- next_function ((name i64)) -> i64
  (let ((mode i64 (call-leaf c_getenv (call-leaf si_name 9))))
    (if (= mode 0) (return 0))
    (if (and (= (call-leaf named mode 11) 1) (= (call-leaf get 31) 1)) (call-leaf allocate_inside))
    (if (= (call-leaf named mode 10) 1) (return 0))
    (cond
      ((= (call-leaf named name 0) 1)
       (if (= (call-leaf named mode 13) 1) (call-leaf nested_inside))
       (return (call-leaf si_real_malloc)))
      ((= (call-leaf named name 1) 1)
       (if (= (call-leaf named mode 12) 1) (call-leaf calloc_inside))
       (return (call-leaf si_real_calloc)))
      ((= (call-leaf named name 2) 1) (return (call-leaf si_real_realloc)))
      ((= (call-leaf named name 3) 1) (return (call-leaf si_real_free)))
      ((= (call-leaf named name 4) 1) (return (call-leaf si_real_memalign)))
      ((= (call-leaf named name 5) 1) (return (call-leaf si_real_mmap)))
      ((= (call-leaf named name 6) 1) (return (call-leaf si_real_sbrk))))
    (return 0)))

;; ---- threads ----

;; Address of si_work, and pthread_create and pthread_join.
(extern-leaf si_work_at () -> i64)
(extern-leaf c_create "pthread_create" ((thread i64) (attr i64) (fn i64) (arg i64)) -> i32)
(extern-leaf c_join "pthread_join" ((thread i64) (out i64)) -> i32)
;; Thread body: allocates and frees 1000 times with malloc, calloc and realloc, or if arg isn't 0 calls that function 20000
;; times. Returns the number of failures.
(def si_work ((arg i64)) -> i64
  (let ((i i64 0) (bad i64 0) (p i64 0))
    (if (!= arg 0)
      (progn
        (while (< i 20000) (call-leaf si_call arg 1 2 3 4 5 6) (set! i (+ i 1)))
        (return 0)))
    (while (< i 1000)
      (set! p (call-leaf si_malloc (+ i 1)))
      (if (= p 0) (set! bad (+ bad 1)))
      (set! p (call-leaf si_realloc p (+ i 9)))
      (if (= p 0) (set! bad (+ bad 1)))
      (call-leaf si_free p)
      (set! p (call-leaf si_calloc 1 (+ i 8)))
      (if (or (= p 0) (!= (call-leaf peek p) 0)) (set! bad (+ bad 1)))
      (call-leaf si_free p)
      (set! i (+ i 1)))
    (return bad)))
;; Runs n such threads at once with arg, at most 16. Returns the failures of all.
(def si_threads ((n i32) (arg i64)) -> i64
  (let ((i i64 0) (bad i64 0) (base i64 (call-leaf si_words_at)))
    (while (< i n)
      (if (!= (call-leaf c_create (+ base (+ 256 (* i 8))) 0 (call-leaf si_work_at) arg) 0) (set! bad (+ bad 1)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i n)
      (if (!= (call-leaf c_join (call-leaf get (+ 32 i)) (+ base 384)) 0) (set! bad (+ bad 1)))
      (set! bad (+ bad (call-leaf get 48)))
      (set! i (+ i 1)))
    (return bad)))
