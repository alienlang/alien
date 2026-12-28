;;; Recording CUDA driver shim for p3_freestanding_sdk_gaps_test.aln, in Typed Alien-S.
;;; It defines the two h100_cu_* functions that ext/ml/fsm/fsm_cuda.aln imports. A launch copies out its name, grid
;;; and parameters, touches no tensor and returns -37. The adapter frees the parameter block after the launch.
;;;
;;; Trace slots: 0 pins, 1 pins that carry PTX, 2 launches, 3 module id, 4 pin stream, 5 module token, 6 to 11 grid
;;; and block sizes, 12 shared memory, 13 launch stream, 14 and up the parameters: five for a mask kernel (logits,
;;; masks, batch, vocabulary, mask words), three for argmax (logits, vocabulary, out).

(static-data trace (array u64 19) (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0) :mut)
(static-i64 token 0)
(static-buf kernel 64)

;; Views of a caller's address as typed pointers. Address 0 traps on use.
(def- as_u64p ((a i64)) -> (values (ptr u64) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32) i64) (return (values a 0)))

;; Reads the u64 parameter i of a launch, through its pointer.
(def- param64 ((pp (ptr u64)) (i i64)) -> i64
  (let-mv ((p (ptr u64)) (z i64)) (call-leaf as_u64p (ptr-load-u64 pp i)) (return (ptr-load-u64 p z))))

;; Reads the u32 parameter i of a launch, through its pointer.
(def- param32 ((pp (ptr u64)) (i i64)) -> i64
  (let-mv ((p (ptr u32)) (z i64)) (call-leaf as_u32p (ptr-load-u64 pp i)) (return (ptr-load-u32 p z))))

;; Low 32 bits of a C int argument, whose upper half is undefined.
(def- low ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; Clears the trace and sets the token that a pin returns.
(def fsm_reset ((tok i64)) -> i64
  (let ((i i64 0))
    (while (< i 19) (table-set! trace i 0) (set! i (+ i 1))))
  (slice-memset! kernel 0 0 64)
  (static-set! token tok)
  (return 0))

;; Reads one trace slot.
(def fsm_seen ((i i64)) -> u64 (return (table-ref trace i)))

;; Copies the 64-byte, NUL-padded name of the last kernel launched.
(def fsm_kernel ((out (ptr u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 64) (ptr-put-u8! out i (at kernel i)) (set! i (+ i 1)))
    (return 0)))

;; Counts a pin, and whether it carried PTX text or only asked for a loaded module.
(def h100_cu_pin_mod ((mod_id i64) (ptx (ptr u8)) (stream i64)) -> i64
  (table-set! trace 0 (+ (table-ref trace 0) 1))
  (if (!= (ptr-load-u8 ptx 0) 0) (table-set! trace 1 (+ (table-ref trace 1) 1)))
  (table-set! trace 3 (call-leaf low mod_id))
  (table-set! trace 4 stream)
  (return (static-get token)))

;; Records one launch. The name tells the two parameter blocks apart: its twelfth character is the "r" of argmax or
;; the "p" of apply_mask.
(def h100_cu_launch ((tok i64) (name (ptr u8)) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64)
                     (stream i64) (pp (ptr u64))) -> i64
  (let ((i i64 0))
    (while (and (< i 63) (!= (ptr-load-u8 name i) 0))
      (put! kernel i (ptr-load-u8 name i))
      (set! i (+ i 1))))
  (table-set! trace 2 (+ (table-ref trace 2) 1))
  (table-set! trace 5 tok)
  (table-set! trace 6 (call-leaf low gx))
  (table-set! trace 7 (call-leaf low gy))
  (table-set! trace 8 (call-leaf low gz))
  (table-set! trace 9 (call-leaf low bx))
  (table-set! trace 10 (call-leaf low by))
  (table-set! trace 11 (call-leaf low bz))
  (table-set! trace 12 (call-leaf low smem))
  (table-set! trace 13 stream)
  (table-set! trace 14 (call-leaf param64 pp 0))
  (if (= (at kernel 11) 114)
    (progn (table-set! trace 15 (call-leaf param32 pp 1)) (table-set! trace 16 (call-leaf param64 pp 2)))
    (progn (table-set! trace 15 (call-leaf param64 pp 1)) (table-set! trace 16 (call-leaf param32 pp 2))
           (table-set! trace 17 (call-leaf param32 pp 3)) (table-set! trace 18 (call-leaf param32 pp 4))))
  (return -37))
