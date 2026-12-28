;;; Fake CUDA driver for the Batch 1 host ABI test. It keeps a context stack per thread, refuses malformed
;;; tensor maps, library images and launches, and fails calls on request. Controls start with fake_b1_.
;;; The build gives the driver functions their exact C names.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((d i64) (v i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pat i64)) -> i64)
(extern-leaf c_strncpy "strncpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_strdup "strdup" ((s i64)) -> i64)
(extern-leaf c_lock "pthread_mutex_lock" ((m i64)) -> i64)
(extern-leaf c_unlock "pthread_mutex_unlock" ((m i64)) -> i64)
(extern-leaf c_key_create "pthread_key_create" ((k i64) (dtor i64)) -> i64)
(extern-leaf c_tls_get "pthread_getspecific" ((k i64)) -> i64)
(extern-leaf c_tls_set "pthread_setspecific" ((k i64) (v i64)) -> i64)

;; All-zero bytes are an unlocked mutex on glibc and musl, and both need at most 48 of these bytes.
(static-buf mutex 64 :align 8)
(static-buf key-word 8 :align 8)
(static-buf seen-names 4096 :align 8)
(static-buf last-name 64 :align 8)
(static-data text-target (array u8 15) (46 116 97 114 103 101 116 32 115 109 95 57 48 97 0) :ro)
(static-data text-entry (array u8 17) (46 118 105 115 105 98 108 101 32 46 101 110 116 114 121 32 0) :ro)
(static-data text-wgmma (array u8 22) (107 95 104 49 48 48 95 102 112 56 95 119 103 109 109 97 95 103 101 109 109 0) :ro)

;; Free the context stack of a thread that exits.
(def- stack_exit ((p i64)) -> i64 (return (call-leaf c_free p)))
(const-ptr-table addrs
  ((static-addr mutex) (static-addr key-word) (static-addr seen-names) (static-addr last-name)
   (static-addr text-target) (static-addr text-entry) (static-addr text-wgmma) (leaf-addr stack_exit)))
(static-i64 key-state 0 :atomic)

;; Driver identity and the failures to inject.
(static-i64 sm-major 9)
(static-i64 sm-minor 0)
(static-i64 driver-version 12080)
(static-i64 tma-fail 0)
(static-i64 attr-fail 0)
(static-i64 memset-fail 0)
(static-i64 pop-fail-at 0)
(static-i64 pop-calls 0)
(static-i64 launch-rc 0)
(static-i64 device 0)
(static-i64 load-rc 0)
(static-i64 device-attr-rc 0)
(static-i64 stream-ctx-rc 0)
(static-i64 ctx-id-rc 0)
(static-i64 init-rc 0)
(static-i64 ctx-get-rc 0)

;; What the driver has seen.
(static-i64 loads 0)
(static-i64 launches 0)
(static-i64 memsets 0)
(static-i64 tmas 0)
(static-i64 attrs 0)
(static-i64 last-smem 0)
(static-i64 seen-count 0)
(static-i64 last-memset-bytes 0)
(static-i64 last-gx 0)
(static-i64 last-gy 0)
(static-i64 last-gz 0)
(static-i64 last-bx 0)
(static-i64 last-by 0)

;; ---- Memory access by address ----

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- st64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- st32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- ld8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))

;; A C int argument. Callers leave the upper half of its register undefined.
(def- sx ((v i64)) -> i64 (return (sar (shl v 32) 32)))
;; A C unsigned argument.
(def- zx ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

(def- lock () -> i64 (return (call-leaf c_lock (table-ref addrs 0))))
(def- unlock () -> i64 (return (call-leaf c_unlock (table-ref addrs 0))))

;; ---- Context stack ----

;; Key of the per-thread stack. The first caller creates it while the others wait.
(def- stack_key () -> i64
  (if (= (static-atomic-cas! key-state 0 1 :seq-cst) 0)
    (progn
      (call-leaf c_key_create (table-ref addrs 1) (table-ref addrs 7))
      (static-atomic-store! key-state 2 :seq-cst))
    (while (!= (static-atomic-load key-state :seq-cst) 2) (progn)))
  (return (call-leaf ld32 (table-ref addrs 1))))

;; This thread's stack: a depth and eight contexts. It starts with the caller's own context.
(def- stack () -> i64
  (let* ((key i64 (call-leaf stack_key)) (p i64 (call-leaf c_tls_get key)))
    (if (= p 0)
      (progn
        (set! p (call-leaf c_calloc 9 8))
        (call-leaf st64 p 1)
        (call-leaf st64 (+ p 8) 0x20000)
        (call-leaf c_tls_set key p)))
    (return p)))

;; ---- Controls ----

(def fake_b1_cfg ((maj i64) (min i64) (dver i64) (tmaf i64) (attrf i64) (msf i64) (pop_at i64)) -> i64
  (call-leaf lock)
  (static-set! sm-major (call-leaf sx maj)) (static-set! sm-minor (call-leaf sx min))
  (static-set! driver-version (call-leaf sx dver)) (static-set! tma-fail (call-leaf sx tmaf))
  (static-set! attr-fail (call-leaf sx attrf)) (static-set! memset-fail (call-leaf sx msf))
  (static-set! pop-fail-at (call-leaf sx pop_at)) (static-set! pop-calls 0)
  (return (call-leaf unlock)))
(def fake_b1_extra ((lrc i64) (dev i64) (loadrc i64) (dattr i64)) -> i64
  (call-leaf lock)
  (static-set! launch-rc (call-leaf sx lrc)) (static-set! device (call-leaf sx dev))
  (static-set! load-rc (call-leaf sx loadrc)) (static-set! device-attr-rc (call-leaf sx dattr))
  (return (call-leaf unlock)))
(def fake_b1_ctxerr ((sctx i64) (cid i64) (initrc i64) (cgetrc i64)) -> i64
  (call-leaf lock)
  (static-set! stream-ctx-rc (call-leaf sx sctx)) (static-set! ctx-id-rc (call-leaf sx cid))
  (static-set! init-rc (call-leaf sx initrc)) (static-set! ctx-get-rc (call-leaf sx cgetrc))
  (return (call-leaf unlock)))
;; Start a new observation window. The load count and the kernel names stay.
(def fake_b1_reset () -> i64
  (call-leaf lock)
  (static-set! launches 0) (static-set! memsets 0) (static-set! tmas 0) (static-set! attrs 0)
  (static-set! last-smem 0) (static-set! last-memset-bytes 0)
  (put! last-name 0 0)
  (return (call-leaf unlock)))
;; Counter k: 0 loads, 1 launches, 2 memsets, 3 tensor maps, 4 kernel attributes, 5 last shared memory,
;; 6 distinct kernels, 7 last memset bytes.
(def fake_b1_stat ((k i64)) -> i64
  (call-leaf lock)
  (let* ((i i64 (call-leaf sx k))
         (v i64 (cond ((= i 0) (static-get loads)) ((= i 1) (static-get launches)) ((= i 2) (static-get memsets))
                      ((= i 3) (static-get tmas)) ((= i 4) (static-get attrs)) ((= i 5) (static-get last-smem))
                      ((= i 6) (static-get seen-count)) (else (static-get last-memset-bytes)))))
    (call-leaf unlock)
    (return v)))
(def fake_b1_depth () -> i64 (return (call-leaf ld64 (call-leaf stack))))
(def fake_b1_last_fn () -> i64 (return (table-ref addrs 3)))
(def fake_b1_last_grid ((gx i64) (gy i64) (gz i64) (bx i64) (by i64)) -> i64
  (call-leaf st32 gx (static-get last-gx)) (call-leaf st32 gy (static-get last-gy))
  (call-leaf st32 gz (static-get last-gz)) (call-leaf st32 bx (static-get last-bx))
  (return (call-leaf st32 by (static-get last-by))))

;; ---- Driver functions ----

(def cuinit ((flags i64)) -> i64 (return (static-get init-rc)))
(def cudrivergetversion ((v i64)) -> i64 (return (call-leaf st32 v (static-get driver-version))))
(def cuctxgetdevice ((d i64)) -> i64 (return (call-leaf st32 d (static-get device))))
(def cudevicegetattribute ((v i64) (attr i64) (d i64)) -> i64
  (let ((a i64 (call-leaf sx attr)))
    (if (!= (static-get device-attr-rc) 0) (return (static-get device-attr-rc)))
    (return (call-leaf st32 v (cond ((= a 75) (static-get sm-major)) ((= a 76) (static-get sm-minor)) (else 132))))))
(def cudeviceprimaryctxretain ((c i64) (d i64)) -> i64 (return (call-leaf st64 c 0x30000)))
(def cuctxgetcurrent ((c i64)) -> i64
  (if (!= (static-get ctx-get-rc) 0) (return (static-get ctx-get-rc)))
  (let ((s i64 (call-leaf stack)))
    (return (call-leaf st64 c (call-leaf ld64 (+ s (shl (call-leaf ld64 s) 3)))))))
(def cuctxsynchronize () -> i64 (return 0))
(def cumemalloc_v2 ((p i64) (n i64)) -> i64 (return (call-leaf st64 p 0x100000)))
(def cumemfree_v2 ((p i64)) -> i64 (return 0))
(def cumemcpyhtod_v2 ((d i64) (s i64) (n i64)) -> i64 (return 0))
(def cumemcpydtoh_v2 ((d i64) (s i64) (n i64)) -> i64 (call-leaf c_memset d 0 n) (return 0))
(def cumemsetd8_v2 ((d i64) (v i64) (n i64)) -> i64 (return 0))
(def cuctxpushcurrent_v2 ((c i64)) -> i64
  (let* ((s i64 (call-leaf stack)) (top i64 (call-leaf ld64 s)))
    (if (>= top 8) (return 1))
    (call-leaf st64 (+ s (shl (+ top 1) 3)) c)
    (return (call-leaf st64 s (+ top 1)))))
;; Pop the top context, then report a failure if this is the pop that must fail.
(def cuctxpopcurrent_v2 ((c i64)) -> i64
  (let* ((s i64 (call-leaf stack)) (top i64 (call-leaf ld64 s)) (n i64 0) (at_pop i64 0))
    (if (> top 1)
      (progn (call-leaf st64 c (call-leaf ld64 (+ s (shl top 3)))) (call-leaf st64 s (- top 1)))
      (call-leaf st64 c 0))
    (call-leaf lock)
    (static-set! pop-calls (+ (static-get pop-calls) 1))
    (set! n (static-get pop-calls))
    (set! at_pop (static-get pop-fail-at))
    (call-leaf unlock)
    (return (if (and (> at_pop 0) (= n at_pop)) 201 0))))
;; Context identity changes with the device version, so the host reloads its modules for each one.
(def cuctxgetid ((c i64) (id i64)) -> i64
  (if (!= (static-get ctx-id-rc) 0) (return (static-get ctx-id-rc)))
  (return (call-leaf st64 id (+ (+ (shr c 4) (* (static-get sm-major) 10000)) (* (static-get sm-minor) 100)))))
(def custreamgetctx ((s i64) (c i64)) -> i64
  (if (!= (static-get stream-ctx-rc) 0) (return (static-get stream-ctx-rc)))
  (return (call-leaf st64 c (+ 0x40000 (* (bit-and s 255) 16)))))

;; Keep a copy of a Hopper image as the library handle.
(def culibraryloaddata ((lib i64) (code i64) (o i64) (v i64) (n i64) (lo i64) (lv i64) (ln i64)) -> i64
  (if (!= (static-get load-rc) 0) (return (static-get load-rc)))
  (if (= code 0) (return 209))
  (if (= (call-leaf c_strstr code (table-ref addrs 4)) 0) (return 209))
  (call-leaf lock)
  (static-set! loads (+ (static-get loads) 1))
  (call-leaf st64 lib (call-leaf c_strdup code))
  (call-leaf unlock)
  (return 0))

;; Find the entry by name in the image. The kernel handle is a copy of the name.
(def culibrarygetkernel ((k i64) (lib i64) (name i64)) -> i64
  (if (= lib 0) (return 500))
  (let* ((n i64 (call-leaf c_strlen name)) (pat i64 (call-leaf c_calloc 1 (+ n 17))) (hit i64 0))
    (call-leaf c_strncpy pat (table-ref addrs 5) 16)
    (call-leaf c_strncpy (+ pat 16) name n)
    (set! hit (call-leaf c_strstr lib pat))
    (call-leaf c_free pat)
    (if (= hit 0) (return 500))
    (return (call-leaf st64 k (call-leaf c_strdup name)))))

;; Accept only the shared-memory opt-in that the WGMMA kernel needs.
(def cukernelsetattribute ((attr i64) (val i64) (k i64) (d i64)) -> i64
  (if (or (!= (call-leaf sx attr) 8) (!= (call-leaf sx val) 196736)) (return 1))
  (call-leaf lock)
  (static-set! attrs (+ (static-get attrs) 1))
  (let ((f i64 (static-get attr-fail)))
    (call-leaf unlock)
    (return f)))

(def cumemsetd8async ((p i64) (uc i64) (n i64) (s i64)) -> i64
  (call-leaf lock)
  (static-set! memsets (+ (static-get memsets) 1))
  (static-set! last-memset-bytes n)
  (let ((f i64 (static-get memset-fail)))
    (call-leaf unlock)
    (return (if (= f 0) 0 1))))

;; Check every field of the tensor map request, then fill the descriptor with a mark that the launch checks.
(def cutensormapencodetiled ((tm i64) (dt i64) (rk i64) (addr i64) (gd i64) (gs i64) (bd i64) (es i64)
                             (il i64) (swz i64) (l2 i64) (oob i64)) -> i64
  (if (or (!= (bit-and tm 63) 0) (!= (call-leaf sx dt) 0) (!= (call-leaf zx rk) 2) (= addr 0)
          (!= (call-leaf sx il) 0) (!= (call-leaf sx swz) 3) (!= (call-leaf sx l2) 2) (!= (call-leaf sx oob) 0))
    (return 1))
  (if (or (!= (call-leaf ld32 bd) 128) (!= (call-leaf ld32 (+ bd 4)) 128) (!= (call-leaf ld32 es) 1)
          (!= (call-leaf ld32 (+ es 4)) 1) (!= (call-leaf ld64 gs) (call-leaf ld64 gd)))
    (return 1))
  (call-leaf c_memset tm 0xA5 128)
  (call-leaf lock)
  (static-set! tmas (+ (static-get tmas) 1))
  (let ((f i64 (static-get tma-fail)))
    (call-leaf unlock)
    (return f)))

;; Copy at most 63 bytes of a kernel name into a 64-byte field that already ends in zero.
(def- copy_name ((dst i64) (nm i64)) -> i64 (return (call-leaf c_strncpy dst nm 63)))

;; Remember a kernel name unless it is known or the table is full. The caller holds the mutex.
(def- note_kernel ((nm i64)) -> i64
  (let ((i i64 0) (base i64 (table-ref addrs 2)))
    (while (< i (static-get seen-count))
      (if (= (call-leaf sx (call-leaf c_strcmp (+ base (shl i 6)) nm)) 0) (return 0))
      (set! i (+ i 1)))
    (if (< i 64)
      (progn (call-leaf copy_name (+ base (shl i 6)) nm) (static-set! seen-count (+ i 1))))
    (return 0)))

;; The WGMMA kernel needs its shared memory and two aligned descriptors with the mark of the encoder.
(def- wgmma_ready ((smem i64) (params i64)) -> i64
  (let ((a i64 (call-leaf ld64 params)) (b i64 (call-leaf ld64 (+ params 8))))
    (if (or (!= smem 196736) (!= (bit-and a 63) 0) (!= (bit-and b 63) 0)) (return 0))
    (return (if (and (= (call-leaf ld8 a) 0xA5) (= (call-leaf ld8 b) 0xA5)) 1 0))))

(def culaunchkernel ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (st i64)
                     (params i64) (extra i64)) -> i64
  (let ((x i64 (call-leaf zx gx)) (y i64 (call-leaf zx gy)) (w i64 (call-leaf zx gz)) (u i64 (call-leaf zx bx))
        (v i64 (call-leaf zx by)) (sm i64 (call-leaf zx smem)))
    (if (or (= f 0) (= params 0) (= x 0) (= y 0) (= w 0) (= u 0) (= v 0)) (return 1))
    (if (= (call-leaf sx (call-leaf c_strcmp f (table-ref addrs 6))) 0)
      (if (= (call-leaf wgmma_ready sm params) 0) (return 1)))
    (call-leaf lock)
    (static-set! launches (+ (static-get launches) 1))
    (static-set! last-smem sm)
    (static-set! last-gx x) (static-set! last-gy y) (static-set! last-gz w)
    (static-set! last-bx u) (static-set! last-by v)
    (call-leaf copy_name (table-ref addrs 3) f)
    (call-leaf note_kernel f)
    (let ((rc i64 (static-get launch-rc)))
      (call-leaf unlock)
      (return rc))))
