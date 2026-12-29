;;; tests/ml/ffi/dw_stream_drivers/whitebox_mocks.als -- CUDA driver functions that whitebox_driver.aln plants in a CPU stream.
;;;
;;; Recording an event always fails, so a release faults the stream. The other calls succeed and are counted. Once the
;;; context is dead, asking for it fails.

(extern-leaf c_free "free" ((p i64)) -> i64)

(static-i64 dead 0)
;; Frees of the slab ring, of the staging buffer and of pinned host memory, and destroyed streams, modules and events.
(static-buf counts 48 :align 8)
(static-data hooks (array u64 8)
  ((leaf-addr get_context) (leaf-addr record_event) (leaf-addr sync_stream) (leaf-addr free_device) (leaf-addr free_host)
   (leaf-addr destroy_stream) (leaf-addr unload_module) (leaf-addr destroy_event)) :ro)

(def- hit ((k i64)) -> i64
  (put-u64! counts (shl k 3) (+ (load-u64 counts (shl k 3)) 1))
  (return 0))
(def- word_at ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))

(def- get_context ((out i64)) -> i64
  (if (!= (static-get dead) 0) (return 1))
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf word_at out) (ptr-put-u64! p z 0x1234) (return 0)))
(def- record_event ((e i64) (s i64)) -> i64 (return 1))
(def- sync_stream ((s i64)) -> i64 (return 0))
(def- free_device ((p i64)) -> i64
  (cond ((= p 0x100000) (call-leaf hit 0)) ((= p 0x200000) (call-leaf hit 1)))
  (return 0))
(def- free_host ((p i64)) -> i64 (call-leaf hit 2) (call-leaf c_free p) (return 0))
(def- destroy_stream ((s i64)) -> i64 (return (call-leaf hit 3)))
(def- unload_module ((m i64)) -> i64 (return (call-leaf hit 4)))
(def- destroy_event ((e i64)) -> i64 (return (call-leaf hit 5)))

;; Address of hook i.
(def wb_hook ((i i64)) -> i64 (return (table-ref hooks i)))
;; Count k.
(def wb_count ((k i64)) -> i64 (return (load-u64 counts (shl k 3))))
;; Clears the counts and makes the context dead or not.
(def wb_reset ((d i64)) -> i64
  (slice-memset! counts 0 0 48)
  (static-set! dead d)
  (return 0))
