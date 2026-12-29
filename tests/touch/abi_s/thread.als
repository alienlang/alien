;;; The compile helper prepends the engine's single canonical layout inventory.
;;; pthread_t is one machine word on the supported Linux and Apple ABIs.
(struct-layout AmTThr (app (ptr AmApp mut)) (ev (ptr u8)) (len u64) (rc0 i32) (rc1 i32) (rc2 i32))
(extern-c t-create ((thread (ptr u64 mut)) (attr i64)
  (entry (c-fn ((arg (ptr AmTThr mut) :borrowed)) -> c-ptr)) (arg (ptr AmTThr mut))) -> i32 "pthread_create")
(extern-c t-join ((thread u64) (out i64)) -> i32 "pthread_join")
(extern-c t-abort () -> void "abort")
(extern-c t-step ((app (ptr AmApp mut)) (ev (ptr u8)) (n u64)
  (pe (ptr AmPatchEnvelope mut)) (me (ptr AmMeasureEnvelope mut))) -> i32 "am_app_step")
(extern-c t-commit ((app (ptr AmApp mut)) (token u64)) -> i32 "am_app_commit")
(extern-c t-ack ((app (ptr AmApp mut))) -> i32 "am_app_ack_effects")
(extern-c t-destroy ((app (ptr AmApp mut))) -> void "am_app_destroy")

;; Never return while the worker may still own the borrowed record.
(def am_t_thread ((arg (ptr AmTThr mut) :borrowed)) -> i32
  (let ((thread u64 0))
    (if (!= (t-create (slot-addr thread) 0 (leaf-addr am_t_thr_entry) arg) 0) (return 0))
    (if (!= (t-join thread 0) 0) (t-abort))
    (return 1)))

;; The worker touches only its lent record, and never its own frame after returning.
(def am_t_thr_entry ((arg (ptr AmTThr mut) :borrowed)) -> c-ptr
  (let ((app (ptr AmApp mut) (field-get AmTThr app arg))
        (ev (ptr u8) (field-get AmTThr ev arg)) (n u64 (field-get AmTThr len arg)))
    (alloca-fixed pe AmPatchEnvelope
      (alloca-fixed me AmMeasureEnvelope
        (field-put! AmTThr rc0 arg (t-step app ev n pe me))))
    (field-put! AmTThr rc1 arg (t-commit app 1))
    (field-put! AmTThr rc2 arg (t-ack app))
    (t-destroy app)
    (return 0)))

;; Copy results only after join, before the caller-owned stack record leaves scope.
(def am_t_offthread_probe ((app (ptr AmApp mut)) (ev (ptr u8)) (n u64) (out (ptr i32 mut))) -> i32
  (alloca-fixed rec AmTThr
    (field-put! AmTThr app rec app)
    (field-put! AmTThr ev rec ev)
    (field-put! AmTThr len rec n)
    (if (= (call-leaf am_t_thread rec) 0) (return -1))
    (ptr-put-i32! out 0 (field-get AmTThr rc0 rec))
    (ptr-put-i32! out 1 (field-get AmTThr rc1 rec))
    (ptr-put-i32! out 2 (field-get AmTThr rc2 rec))
    (return 0)))
