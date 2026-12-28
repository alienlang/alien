;;; GPU-free DW driver. The strict C11 caller and Gate-Z interposer are separate.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_malloc "malloc" ((size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((d i64) (v i64) (n i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pattern (slice u8) :borrowed)) -> i64)

;; glibc's default pthread primitives are zero-initialized on the Linux hosts.
(static-buf registry_mu 64 :align 8)
(static-buf registry_cv 48 :align 8)
(static-buf registry 8200 :align 8)
(const-ptr-table registry_addrs ((static-addr registry_mu) (static-addr registry_cv) (static-addr registry)))
(static-i64 registry_ready 0 :atomic)

;; NUL-terminated .target sm_90a and .target sm_80 strings for libc strstr.
(static-data sm90 (array u8 15) (46 116 97 114 103 101 116 32 115 109 95 57 48 97 0) :ro)
(static-data sm80 (array u8 14) (46 116 97 114 103 101 116 32 115 109 95 56 48 0) :ro)

(static-i64 sm_major 8)
(static-i64 sm_optin 166912)
(static-i64 fail_event 0)
(static-i64 fail_sync 0)
(static-i64 fail_push 0)
(static-i64 fail_ctxsync 0)
(static-i64 fail_launch 0)
(static-i64 sync_calls 0)
(static-i64 freed_host 0)
(static-i64 launches 0)
(static-i64 mod_sm80 0)
(static-i64 mod_sm90 0)
(static-i64 mod_unloads 0)
(static-i64 dev_allocs 0)
(static-i64 dev_frees 0)

;; C int arguments have only 32 significant bits at this boundary.
(def- signed32 ((n i64)) -> i64 (return (sar (shl n 32) 32)))

;; The output addresses denote a single native pointer or scalar, not a shared slab.
(def- addr64 ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- addr32 ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- put64 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf addr64 p)
    (ptr-put-u64! a z v)
    (return 0)))
(def- put32 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf addr32 p)
    (ptr-put-u32! a z (bit-and v 0xffffffff))
    (return 0)))

;; Reset the observation window without replacing the registry or pthread primitives.
(def dw_mock_reset () -> i64
  (static-set! sm_major 8) (static-set! sm_optin 166912)
  (static-set! fail_event 0) (static-set! fail_sync 0) (static-set! fail_push 0)
  (static-set! fail_ctxsync 0) (static-set! fail_launch 0)
  (static-set! sync_calls 0) (static-set! freed_host 0) (static-set! launches 0)
  (static-set! mod_sm80 0) (static-set! mod_sm90 0) (static-set! mod_unloads 0)
  (static-set! dev_allocs 0) (static-set! dev_frees 0)
  (return 0))
(def dw_mock_set_sm ((major i64) (optin i64)) -> i64
  (static-set! sm_major (call-leaf signed32 major))
  (static-set! sm_optin (call-leaf signed32 optin))
  (return 0))
(def dw_mock_fail_ev_rec ((v i64)) -> i64 (static-set! fail_event (call-leaf signed32 v)) (return 0))
(def dw_mock_fail_sync ((v i64)) -> i64 (static-set! fail_sync (call-leaf signed32 v)) (return 0))
(def dw_mock_fail_push ((v i64)) -> i64 (static-set! fail_push (call-leaf signed32 v)) (return 0))
(def dw_mock_fail_ctxsync ((v i64)) -> i64 (static-set! fail_ctxsync (call-leaf signed32 v)) (return 0))
(def dw_mock_fail_launch ((v i64)) -> i64 (static-set! fail_launch (call-leaf signed32 v)) (return 0))
(def dw_mock_sync_calls () -> i64 (return (static-get sync_calls)))
(def dw_mock_freed_host () -> i64 (return (static-get freed_host)))
(def dw_mock_launches () -> i64 (return (static-get launches)))
(def dw_mock_mod_sm80 () -> i64 (return (static-get mod_sm80)))
(def dw_mock_mod_sm90 () -> i64 (return (static-get mod_sm90)))
(def dw_mock_mod_unloads () -> i64 (return (static-get mod_unloads)))
(def dw_mock_dev_allocs () -> i64 (return (static-get dev_allocs)))
(def dw_mock_dev_frees () -> i64 (return (static-get dev_frees)))

;; Initialize the guard on first access without ever overwriting a damaged guard.
(def- init_registry () -> i64
  (if (= (static-atomic-cas! registry_ready 0 1 :seq-cst) 0)
    (progn
      (put-u64! registry 8192 0xcafebabe12345678)
      (static-atomic-store! registry_ready 2 :seq-cst))
    (while (!= (static-atomic-load registry_ready :seq-cst) 2) (progn)))
  (return 0))

;; The trailer detects registry writes past the full 64-slot capacity.
(def h100_cu_reg_mu () -> i64 (return (table-ref registry_addrs 0)))
(def h100_cu_reg_cv () -> i64 (return (table-ref registry_addrs 1)))
(def h100_cu_reg_buf () -> i64
  (call-leaf init_registry)
  (return (table-ref registry_addrs 2)))
(def dw_mock_canary () -> i64
  (call-leaf init_registry)
  (return (load-u64 registry 8192)))

;; Minimal device discovery and fault-controlled context switching.
(def cuinit ((flags i64)) -> i64 (return 0))
(def cudevicegetcount ((out i64)) -> i64 (return (call-leaf put32 out 2)))
(def cudeviceget ((out i64) (ordinal i64)) -> i64 (return (call-leaf put32 out ordinal)))
(def cudevicegetattribute ((out i64) (attr i64) (dev i64)) -> i64
  (let ((a i64 (call-leaf signed32 attr)))
    (return (call-leaf put32 out (cond ((= a 75) (static-get sm_major))
                                      ((= a 16) 108) ((= a 38) 41943040)
                                      ((= a 97) (static-get sm_optin)) (else 0))))))
(def cudeviceprimaryctxretain ((out i64) (dev i64)) -> i64
  (return (call-leaf put64 out (+ 0x1000 (* 256 (call-leaf signed32 dev))))))
(def cudeviceprimaryctxrelease_v2 ((dev i64)) -> i64 (return 0))
(def cuctxpushcurrent_v2 ((ctx i64)) -> i64 (return (if (= (static-get fail_push) 0) 0 101)))
(def cuctxpopcurrent_v2 ((out i64)) -> i64 (return (call-leaf put64 out 0x1000)))
(def cuctxsynchronize () -> i64 (return (if (= (static-get fail_ctxsync) 0) 0 700)))
(def cumemgetinfo_v2 ((avail i64) (total i64)) -> i64
  (call-leaf put64 avail 68719476736)
  (return (call-leaf put64 total 68719476736)))

;; Each simulated device/host allocation has its own allocation and requested extent.
(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (static-set! dev_allocs (+ (static-get dev_allocs) 1))
  (let ((p i64 (call-leaf c_calloc 1 (if (u< n 4096) 4096 n))))
    (if (= p 0) (return 2))
    (return (call-leaf put64 out p))))
(def cumemfree_v2 ((p i64)) -> i64
  (static-set! dev_frees (+ (static-get dev_frees) 1))
  (call-leaf c_free p)
  (return 0))
(def cumemallochost_v2 ((out i64) (n i64)) -> i64
  (let ((p i64 (call-leaf c_calloc 1 (if (u< n 64) 64 n))))
    (call-leaf put64 out p)
    (return (if (= p 0) 2 0))))
(def cumemfreehost ((p i64)) -> i64
  (static-set! freed_host (+ (static-get freed_host) 1))
  (call-leaf c_free p)
  (return 0))
(def cumemsetd8async ((d i64) (v i64) (n i64) (st i64)) -> i64
  (if (and (!= d 0) (!= n 0)) (call-leaf c_memset d (bit-and v 255) n))
  (return 0))
(def- copy_nonempty ((d i64) (s i64) (n i64)) -> i64
  (if (and (!= d 0) (!= s 0) (!= n 0)) (call-leaf c_memcpy d s n))
  (return 0))
(def cumemcpyhtodasync_v2 ((d i64) (s i64) (n i64) (st i64)) -> i64 (return (call-leaf copy_nonempty d s n)))
(def cumemcpydtohasync_v2 ((d i64) (s i64) (n i64) (st i64)) -> i64 (return (call-leaf copy_nonempty d s n)))
(def cumemcpy2dasync_v2 ((params i64) (st i64)) -> i64 (return 0))

;; Give each event or stream its own opaque token.
(def- new_token ((out i64)) -> i64
  (let ((p i64 (call-leaf c_malloc 8)))
    (call-leaf put64 out p)
    (return (if (= p 0) 2 0))))
(def- free_token ((p i64)) -> i64 (call-leaf c_free p) (return 0))
(def custreamcreate ((out i64) (flags i64)) -> i64 (return (call-leaf new_token out)))
(def custreamdestroy_v2 ((s i64)) -> i64 (return (call-leaf free_token s)))
(def custreamsynchronize ((s i64)) -> i64
  (static-set! sync_calls (+ (static-get sync_calls) 1))
  (return (if (= (static-get fail_sync) 0) 0 700)))
(def custreamwaitevent ((s i64) (ev i64) (flags i64)) -> i64 (return 0))
(def cueventcreate ((out i64) (flags i64)) -> i64 (return (call-leaf new_token out)))
(def cueventdestroy_v2 ((e i64)) -> i64 (return (call-leaf free_token e)))
(def cueventrecord ((e i64) (s i64)) -> i64 (return (if (= (static-get fail_event) 0) 0 700)))
(def cueventelapsedtime ((out i64) (a i64) (b i64)) -> i64 (return (call-leaf put32 out 0x3e800000)))

;; Keep independent counts of the two module architectures for the mixed-arch assertions.
(def cumoduleloaddata ((out i64) (img i64)) -> i64
  (if (= img 0) (return 1))
  (cond
    ((!= (call-leaf c_strstr img sm90) 0) (static-set! mod_sm90 (+ (static-get mod_sm90) 1)))
    ((!= (call-leaf c_strstr img sm80) 0) (static-set! mod_sm80 (+ (static-get mod_sm80) 1)))
    (else (return 209)))
  (return (call-leaf put64 out 0x2000)))
(def cumoduleunload ((m i64)) -> i64
  (static-set! mod_unloads (+ (static-get mod_unloads) 1))
  (return 0))
(def cumodulegetfunction ((out i64) (m i64) (name i64)) -> i64 (return (call-leaf put64 out 0x3000)))
(def culaunchkernel ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shmem i64)
                    (stream i64) (params i64) (extra i64)) -> i64
  (static-set! launches (+ (static-get launches) 1))
  (return (static-get fail_launch)))
(def cuoccupancymaxactiveblockspermultiprocessor ((out i64) (fn i64) (bs i64) (shmem i64)) -> i64
  (return (call-leaf put32 out 2)))
