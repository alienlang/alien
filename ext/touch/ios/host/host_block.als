;;; ext/touch/ios/host/host_block.als -- Work that outlives a call.
;;;
;;; - A context is an NSObject with a weak reference to the controller, seven words and three owned objects. It is the only thing
;;;   that later work carries. It never holds a node address: keep the id and the serial and ask find-serial on the main thread.
;;; - The controller comes back at +1 from context-hold and is released last. 0 means that it is gone: do nothing.
;;; - Any thread may free a context. Off the main thread, use only its own words and objects, and `table`.

;; ---- Contexts ----

(def- context-data ((c i64)) -> (ptr Context mut)
  (if (= c 0) (return (null-ptr (ptr Context mut))))
  (return (call-leaf to-context (c_indexed c))))
;; A context at +1 for the controller of s. 0 without memory.
(def- context-new ((s (ptr Host))) -> i64
  (let ((owner i64 (field-get Host controller s)))
    (if (= owner 0) (return 0))
    (let* ((c i64 (c_instance (field-get Host context_class s) (sizeof Context))) (d (ptr Context mut) (call-leaf context-data c)))
      (if (ptr-null? d) (progn (c_release c) (return 0)))
      (c_init_weak (ptr-field Context weak_controller d) owner)
      (return c))))
(def- context-hold ((c i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 0))
    (return (c_load_weak (ptr-field Context weak_controller d)))))
;; field-at takes a parameter, not a local, so each array has its own leaves. They trap outside the array.
(def- word-at ((d (ptr Context)) (i i64)) -> i64 (return (field-at Context words d i)))
(def- word-put ((d (ptr Context mut)) (i i64) (v i64)) -> i64 (field-at-put! Context words d i v) (return v))
(def- owned-at ((d (ptr Context)) (i i64)) -> i64 (return (field-at Context owned d i)))
(def- owned-put ((d (ptr Context mut)) (i i64) (o i64)) -> i64
  (let ((old i64 (field-at Context owned d i)))
    (field-at-put! Context owned d i (c_retain o))
    (c_release old)
    (return o)))
;; Words 0 to 6 for ids, serials and numbers. A context of 0 has zeros and takes nothing.
(def- context-word ((c i64) (i i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf word-at d i))))
(def- context-put ((c i64) (i i64) (v i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf word-put d i v))))
;; Objects 0 to 2, which the context retains until it goes.
(def- context-object ((c i64) (i i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf owned-at d i))))
(def- context-keep ((c i64) (i i64) (o i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 0))
    (return (call-leaf owned-put d i o))))
(def- flag-set ((flag (ptr u64 mut))) -> i64 (atomic-store-rel-u64! flag 0 1) (return 0))
(def- flag-get ((flag (ptr u64))) -> i64 (return (atomic-load-acq-u64 flag 0)))
;; Ends what the context owes, if anything: 1 for the first caller. flag is 2 from share-note until then.
(def- owed-end ((flag (ptr u64 mut))) -> i64 (return (if (= (atomic-cas-u64! flag 0 2 1) 2) 1 0)))
;; A cancel flag that any thread may read: an image request's ticket.
(def- context-cancel ((c i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 0))
    (call-leaf flag-set (ptr-field Context cancelled d))
    (return 0)))
(def- context-cancelled ((c i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 1))
    (return (call-leaf flag-get (ptr-field Context cancelled d)))))

;; What the context of a share has in its first words: the last answer, for a sheet that goes without its completion, and the main queue.
(struct-layout ShareWords (weak_controller i64) (late (c-fn ((done i64)) -> i64)) (queue i64))
(def- to-share-words ((p c-ptr)) -> (ptr ShareWords) (return (ptr-cast p (ptr ShareWords))))
(def- share-late ((c i64) (done i64)) -> i64
  (let ((w (ptr ShareWords) (call-leaf to-share-words (c_indexed c))))
    (c_async_f (field-get ShareWords queue w) (c_block_retain done) (field-get ShareWords late w))
    (return 0)))

(const-cstr context-end-name "dealloc")
(const-cstr context-base-name "NSObject")
;; The superclass is NSObject by name and the selector is dealloc: not the class of self, which may be one that observes it, and not cmd,
;; which after a swizzle is another method's.
(def- on-context-dealloc ((self i64) (cmd i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data self)))
    (if (not (ptr-null? d))
      (progn
        (if (= (call-leaf owed-end (ptr-field Context cancelled d)) 1) (call-leaf share-late self (call-leaf owned-at d 0)))
        (c_destroy_weak (ptr-field Context weak_controller d))
        (call-leaf owned-put d 0 0) (call-leaf owned-put d 1 0) (call-leaf owned-put d 2 0))))
  (alloca-fixed info Super
    (field-put! Super receiver info self)
    (field-put! Super class info (c_class context-base-name))
    (return (c_super info (c_sel context-end-name) 0))))

;; ---- Later on the main thread ----

;; Runs (work c) on the main queue in a later turn, or after ms milliseconds if ms is positive. It takes over the caller's reference
;; to c, and work releases c last. work is a typed function pointer from the part's table.
(def- later ((h (ptr Host)) (c i64) (ms i64) (work (c-fn ((c i64)) -> i64))) -> i64
  (if (= c 0) (return -1))
  (if (> ms 0) (c_after_f (c_time 0 (* ms 1000000)) (field-get Host main_queue h) c work)
    (c_async_f (field-get Host main_queue h) c work))
  (return 0))
(def- on-main ((h (ptr Host))) -> i64
  (return (bit-and (call-leaf send (field-get Host class_nsthread h) (field-get Host is_main_thread h)) 255)))
;; Now on the main thread, else in a later turn of it.
(def- main-or-later ((h (ptr Host)) (c i64) (work (c-fn ((c i64)) -> i64))) -> i64
  (if (= c 0) (return -1))
  (if (!= (call-leaf on-main h) 0) (return (call-fn-ptr work c)))
  (return (call-leaf later h c 0 work)))

;; ---- Blocks, for UIKit functions that take one ----

(struct-layout BlockHelpers (keep (c-fn ((to (ptr Block)) (from (ptr Block))) -> i64)) (drop (c-fn ((b (ptr Block))) -> i64)))
(def- on-block-keep ((to (ptr Block)) (from (ptr Block))) -> i64 (return (c_retain (field-get Block context from))))
(def- on-block-drop ((b (ptr Block))) -> i64 (c_release (field-get Block context b)) (return 0))
(def- to-block-helpers ((p c-ptr)) -> (ptr BlockHelpers mut) (return (ptr-cast p (ptr BlockHelpers mut))))
(def- to-block ((p c-ptr)) -> (ptr Block) (return (ptr-cast p (ptr Block))))
;; Fills the 32 bytes of the descriptor that all our blocks share.
(def- block-descriptor-fill ((d i64)) -> i64
  (let ((w (ptr i64 mut) (call-leaf to-words d))) (ptr-put-i64! w 0 0) (ptr-put-i64! w 1 (sizeof Block)))
  (let ((h (ptr BlockHelpers mut) (call-leaf to-block-helpers (+ d 16))))
    (field-put! BlockHelpers keep h (leaf-addr on-block-keep))
    (field-put! BlockHelpers drop h (leaf-addr on-block-drop)))
  (return 0))
;; A heap block at +1 that keeps context c, 0 without memory. invoke is a call-word: a leaf whose first argument is the block. It may
;; run on any thread that UIKit likes, and finds c with block-context. The caller keeps its own reference to c.
(def- block-new ((h (ptr Host)) (invoke i64) (c i64)) -> i64
  (if (or (= invoke 0) (= c 0)) (return 0))
  (alloca-fixed b Block
    (field-put! Block isa b (field-get Host stack_block h))
    (field-put! Block flags b 33554432)
    (field-put! Block invoke b invoke)
    (field-put! Block descriptor b (field-get Host descriptor h))
    (field-put! Block context b c)
    (return (c_block_copy b))))
(def- block-context ((b i64)) -> i64 (if (= b 0) (return 0)) (return (field-get Block context (call-leaf to-block b))))
