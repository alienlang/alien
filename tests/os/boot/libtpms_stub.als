;;; tests/os/boot/libtpms_stub.als -- Minimal libtpms for the bridge self-test of run_os_keystore_tpm_sim_test.aln.
;;; It refuses a call whose enum value (TPMLIB_TPM_VERSION_2 = 1, STATE_PERMANENT = 1, STATE_SAVE_STATE = 4), order or
;;; out-parameter is wrong, and each response reports which states were restored and which Startup/Shutdown codes arrived.
;;; The build links each leaf below under its libtpms name, which a leaf cannot spell because the reader folds case.

;;; The allocator is libc, not an Alien-S leaf, so declare it with extern-c. An extern-leaf declaration would
;;; refer to xa_leafsig_* signature marks that libc can't define, and a stub archive would only link position-dependent.
(extern-c c-malloc ((n i64)) -> i64 "malloc")
(extern-c c-calloc ((count i64) (n i64)) -> i64 "calloc")
(extern-c c-free ((p i64)) -> void "free")

(static-i64 version 0)
(static-i64 running 0)
;; Restores of the permanent and of the saved state since the program began.
(static-i64 permanent-sets 0)
(static-i64 saved-sets 0)
;; Last Startup and Shutdown codes; 99 is none yet.
(static-i64 startup-code 99)
(static-i64 shutdown-code 99)

;; The writable bytes at address p.
(def- bytes-at ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))

;; uint32_t TPMLIB_ChooseTPMVersion(int)
(def tpmlib_choosetpmversion ((v i32)) -> u32
  (if (!= v 1) (return 1))
  (static-set! version v)
  (return 0))

;; uint32_t TPMLIB_MainInit(void)
(def tpmlib_maininit () -> u32
  (if (!= (static-get version) 1) (return 1))
  (static-set! running 1)
  (return 0))

;; void TPMLIB_Terminate(void)
(def tpmlib_terminate () -> void
  (static-set! running 0)
  (static-set! version 0))

;; uint32_t TPMLIB_GetState(int, unsigned char **, uint32_t *). The caller frees the four bytes, which name the state.
(def tpmlib_getstate ((st i32) (out (ptr u64 mut)) (n (ptr u32 mut))) -> u32
  (if (or (= (static-get running) 0) (and (!= st 1) (!= st 4))) (return 1))
  (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf bytes-at (c-malloc 4))
    (ptr-put-u8! b z st)
    (ptr-put-u8! b 1 0xaa)
    (ptr-put-u8! b 2 0xbb)
    (ptr-put-u8! b 3 0xcc)
    (ptr-put-u32! n 0 4)
    (ptr-put-u64! out 0 (ptr-addr b)))
  (return 0))

;; uint32_t TPMLIB_SetState(int, const unsigned char *, uint32_t). Takes back only what GetState gave for the same state.
(def tpmlib_setstate ((st i32) (b (ptr u8)) (n u32)) -> u32
  (if (or (= (ptr-addr b) 0) (!= n 4)) (return 1))
  (if (!= (ptr-load-u8 b 0) (bit-and st 255)) (return 1))
  (if (= st 1) (static-set! permanent-sets (+ (static-get permanent-sets) 1)))
  (if (= st 4) (static-set! saved-sets (+ (static-get saved-sets) 1)))
  (return 0))

;; void TPM_Free(unsigned char *)
(def tpm_free ((p i64)) -> void
  (c-free p))

;; The big-endian halfword at byte i of p.
(def- be16 ((p (ptr u8)) (i i64)) -> i64
  (return (bit-or (shl (ptr-load-u8 p i) 8) (ptr-load-u8 p (+ i 1)))))

;; uint32_t TPMLIB_Process(unsigned char **, uint32_t *, uint32_t *, unsigned char *, uint32_t). The out-parameters must
;; arrive empty. The 14-byte response ends in the restore counts and the last Startup and Shutdown codes.
(def tpmlib_process ((out (ptr u64 mut)) (len-out (ptr u32 mut)) (cap-out (ptr u32 mut)) (cmd (ptr u8)) (n u32)) -> u32
  (if (or (= (static-get running) 0) (< n 10)) (return 1))
  (if (or (!= (ptr-load-u64 out 0) 0) (!= (ptr-load-u32 len-out 0) 0) (!= (ptr-load-u32 cap-out 0) 0)) (return 1))
  (let ((code i64 (bit-or (shl (call-leaf be16 cmd 6) 16) (call-leaf be16 cmd 8))))
    (if (and (= code 0x144) (= n 12)) (static-set! startup-code (call-leaf be16 cmd 10)))
    (if (and (= code 0x145) (= n 12)) (static-set! shutdown-code (call-leaf be16 cmd 10))))
  (let-mv ((r (ptr u8 mut)) (z i64)) (call-leaf bytes-at (c-calloc 1 14))
    (ptr-put-u8! r z 0x80)
    (ptr-put-u8! r 1 1)
    (ptr-put-u8! r 5 14)
    (ptr-put-u8! r 10 (bit-and (static-get permanent-sets) 255))
    (ptr-put-u8! r 11 (bit-and (static-get saved-sets) 255))
    (ptr-put-u8! r 12 (bit-and (static-get startup-code) 255))
    (ptr-put-u8! r 13 (bit-and (static-get shutdown-code) 255))
    (ptr-put-u32! len-out 0 14)
    (ptr-put-u32! cap-out 0 14)
    (ptr-put-u64! out 0 (ptr-addr r)))
  (return 0))
