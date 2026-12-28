;;; Destroys an embedding engine in a second thread, which has a CUDA context of its own.

(extern-leaf t_create "pthread_create" ((th i64) (attr i64) (body i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((th i64) (out i64)) -> i64)
(extern-leaf g_handle "standin_handle" ((kind i64) (row i64)) -> i64)
(extern-leaf g_bind "standin_bind" ((c i64)) -> i64)
(extern-leaf g_current "standin_current" () -> i64)
(extern-leaf g_depth "standin_depth" () -> i64)
(extern-leaf ae_destroy "ae_engine_destroy" ((e i64)) -> i64)

(static-buf thread 8 :align 8)
(static-buf result 8 :align 8)

;; Returns 1 if the context of this thread is still current afterwards, and else 2.
(def- destroy ((e i64)) -> i64
  (let ((c i64 (call-leaf g_handle 1 48878)))
    (call-leaf g_bind c)
    (call-leaf ae_destroy e)
    (return (if (and (= (call-leaf g_current) c) (= (call-leaf g_depth) 0)) 1 2))))
(const-ptr-table cells ((static-addr thread) (static-addr result) (leaf-addr destroy)))

;; What destroy returned, or 0 if the thread did not start or end.
(def destroy_elsewhere ((e i64)) -> i64
  (if (!= (bit-and (call-leaf t_create (table-ref cells 0) 0 (table-ref cells 2) e) 0xffffffff) 0) (return 0))
  (if (!= (bit-and (call-leaf t_join (load-u64 thread 0) (table-ref cells 1)) 0xffffffff) 0) (return 0))
  (return (load-u64 result 0)))
