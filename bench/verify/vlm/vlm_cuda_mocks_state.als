;;; vlm_cuda_mocks_state.als -- Typed Alien-S mutable control state and
;;; 64-bit virtual-memory logic for the GPU-free AlienVLM mock CUDA driver
;;; in vlm_cuda_mocks.aln.
;;;
;;; Hosted Alien has no mutable globals and its i64 is 61 bits wide, so
;;; every control word and every comparison over one lives here as a true
;;; unboxed u64. Values keep their full range up to 2^64-1, and range
;;; arithmetic wraps exactly as it did in C. Exact CUDA symbol names need
;;; hosted export-c, because Typed Alien-S leaf names are lowercase, so
;;; the hosted module only marshals full-width int values in and out and
;;; writes outputs through libc for sanitizer checking.
;;;
;;; Slots: 0 current context, 1 H2D failure, 2 device-props failure,
;;; 3 VMM active, 4 VMM base, 5 VMM size, 6 VMM granularity,
;;; 7 VMM first access flags, 8 VMM later access flags, 9 VMM access calls,
;;; 10 sync failure, 11 pop-context failure, 12 pointer-attr failure,
;;; 13 launch count. Signed 32-bit controls keep their low 32 bits. Slot 0
;;; starts at the mock context handle (1048576), matching
;;; vlm_cuda_mocks.aln, because run_vlm_host_gates.aln never calls
;;; vlm_mock_reset before its engine runs.

(static-data state (array u64 14)
  (1048576 0 0 0 0 0 2097152 3 3 0 0 0 0 0) :mut)

;; Returns mock control slot idx at full width, or 0 when idx is out of range.
(def vlm_mock_state_get ((idx i64)) -> u64
  (if (or (< idx 0) (>= idx 14))
    (return 0))
  (return (table-ref state idx)))

;; Writes full-width v into mock control slot idx and returns 0, or -1 out of range.
(def vlm_mock_state_set ((idx i64) (v u64)) -> i64
  (if (or (< idx 0) (>= idx 14))
    (return -1))
  (table-set! state idx v)
  (return 0))

;; Returns a signed 32-bit control slot from its low 32 bits.
(def vlm_mock_state_get32 ((idx i64)) -> i64
  (if (or (< idx 0) (>= idx 14))
    (return 0))
  (let ((v u64 (bit-and (table-ref state idx) 4294967295)))
    (if (u>= v 2147483648)
      (return (- v 4294967296)))
    (return v)))

;; Restores every control slot to its load-time value.
(def vlm_mock_state_reset () -> i64
  (table-set! state 0 1048576)
  (table-set! state 1 0)
  (table-set! state 2 0)
  (table-set! state 3 0)
  (table-set! state 4 0)
  (table-set! state 5 0)
  (table-set! state 6 2097152)
  (table-set! state 7 3)
  (table-set! state 8 3)
  (table-set! state 9 0)
  (table-set! state 10 0)
  (table-set! state 11 0)
  (table-set! state 12 0)
  (table-set! state 13 0)
  (return 0))

;; Returns 1 when ptr falls inside the active synthetic virtual-memory
;; range. The end address wraps modulo 2^64, matching the C mock.
(def vlm_mock_vmm_contains ((ptr u64)) -> i64
  (if (= (table-ref state 3) 0)
    (return 0))
  (if (u< ptr (table-ref state 4))
    (return 0))
  (if (u< ptr (+ (table-ref state 4) (table-ref state 5)))
    (return 1))
  (return 0))

;; Returns the result code for a pointer-attribute query inside the range.
(def vlm_mock_vmm_attr_rc ((attr i64)) -> i64
  (cond
    ((= attr 2) (return 0))
    ((= attr 9) (return 0))
    ((= attr 8) (return 0))
    ((= attr 11) (return 0))
    ((= attr 12) (return 0))
    (else (return 1))))

;; Returns the output width in bytes for an in-range attribute, or 0 when
;; the query writes nothing. Context (1) and pool (17) still write a null
;; pointer before failing, as the C mock did.
(def vlm_mock_vmm_attr_width ((attr i64)) -> i64
  (cond
    ((= attr 2) (return 4))
    ((= attr 9) (return 4))
    ((= attr 8) (return 4))
    ((= attr 1) (return 8))
    ((= attr 17) (return 8))
    ((= attr 11) (return 8))
    ((= attr 12) (return 8))
    (else (return 0))))

;; Returns the full-width output value for an in-range attribute.
;; Memory type (2) is device, device id (9) and managed (8) are zero,
;; and range start (11) plus range size (12) come straight from state.
(def vlm_mock_vmm_attr_value ((attr i64)) -> u64
  (cond
    ((= attr 2) (return 2))
    ((= attr 11) (return (table-ref state 4)))
    ((= attr 12) (return (table-ref state 5)))
    (else (return 0))))

;; Returns the access flags for this query and advances the call count.
;; The first query reports slot 7, and later queries report slot 8.
(def vlm_mock_vmm_access () -> u64
  (let ((calls i64 (table-ref state 9)))
    (table-set! state 9 (+ (table-ref state 9) 1))
    (if (= calls 0)
      (return (table-ref state 7)))
    (return (table-ref state 8))))

;; Counts one kernel launch and returns the new count's low 32 bits.
(def vlm_mock_count_launch () -> u64
  (table-set! state 13 (bit-and (+ (table-ref state 13) 1) 4294967295))
  (return (table-ref state 13)))
