;;; ext/db_mobile/android/adm_jni_state_s.als -- The one process-wide word of the Android JNI bridge.
;;; adm_jni.aln is a hosted library module, which has no mutable globals. It allocates its slot table, mutex and thread
;;; key as one C block and publishes the address here. Every Java thread then finds the same block.

(static-i64 adm_jni_block 0 :atomic)

;; The published block, or 0 before the first shell create.
(def adm_jni_s_state () -> i64
  (return (static-atomic-load-acq adm_jni_block)))

;; Publish block p unless another thread was first. Returns the block that every thread must use.
(def adm_jni_s_state_publish ((p i64)) -> i64
  (let ((old i64 (static-atomic-cas! adm_jni_block 0 p)))
    (return (if (= old 0) p old))))
