;;; Threads that call libalien_diffusion_cuda.so for diffusion_abi_driver.aln, and a pread that can be held. The threads
;;; are Typed Alien-S because three of them are canceled, which must not unwind the Alien runtime of the driver.
;;; Bodies: 0 uses the engine of another thread, 1 runs until the engine is destroyed, 2 runs once, 3 destroys, 4 reads a
;;; model file, and 5 makes calls while its own cancellation is pending.

(extern-leaf t_create "pthread_create" ((th i64) (attr i64) (body i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((th i64) (out i64)) -> i64)
(extern-leaf t_cancel "pthread_cancel" ((th i64)) -> i64)
(extern-leaf t_testcancel "pthread_testcancel" () -> i64)
(extern-leaf t_self "pthread_self" () -> i64)
(extern-leaf c_usleep "usleep" ((us i64)) -> i64)
(extern-leaf c_pread64 "pread64" ((fd i64) (p i64) (n i64) (off i64)) -> i64)
(extern-leaf g_handle "standin_handle" ((kind i64) (row i64)) -> i64)
(extern-leaf g_bind "standin_bind" ((c i64)) -> i64)
(extern-leaf g_current "standin_current" () -> i64)
(extern-leaf g_depth "standin_depth" () -> i64)
(extern-leaf ad_config "ad_ffi_get_model_config" ((h i64) (out i64)) -> i64)
(extern-leaf ad_e2e "ad_ffi_run_e2e" ((h i64)) -> i64)
(extern-leaf ad_step "ad_ffi_run_step" ((h i64) (step i64) (update i64)) -> i64)
(extern-leaf ad_vae "ad_ffi_run_vae" ((h i64)) -> i64)
(extern-leaf ad_copy "ad_ffi_copy_tensor_out" ((h i64) (slot i64) (out i64) (n i64)) -> i64)
(extern-leaf ad_error "ad_ffi_last_error" ((h i64) (out i64) (n i64)) -> i64)
(extern-leaf ad_read "ad_ffi_read_model_file" ((dir i64) (sub i64) (leaf i64) (most i64) (out i64) (n i64) (got i64)) -> i64)
(extern-leaf ad_destroy "ad_ffi_destroy" ((h i64)) -> i64)

;; Three words for each body: the thread, what it returned, and the engine it uses.
(static-buf threads 144 :align 8)
;; Per body, whether it has started and the number of the first step that failed. A body that does not end keeps -1.
(static-buf started 48 :align 8)
(static-buf failed 48 :align 8)
;; Host addresses and sizes from the driver: 0 model directory, 1 its subdirectory, 2 the file, 3 room for the file, 4 its
;; size, 5 cell for the bytes read, 6 a model configuration, 7 an image, 8 its size, 9 room for an error, 10 its size.
(static-buf args 88 :align 8)
(def dt_arg ((i i64) (v i64)) -> i64 (put-u64! args (shl i 3) v) (return 0))
(def- arg ((i i64)) -> i64 (return (load-u64 args (shl i 3))))

;; A C int result as 0 or 1: whether it is an error.
(def- bad ((rc i64)) -> i64 (return (if (= (bit-and rc 0xffffffff) 0) 0 1)))
(def- engine ((k i64)) -> i64 (return (load-u64 threads (+ (* k 24) 16))))
(def- mark_started ((k i64)) -> i64 (atomic-store-u64! started (shl k 3) 1) (return 0))
(def- finish ((k i64) (step i64)) -> i64 (atomic-store-u64! failed (shl k 3) step) (return 0))

(def- read_file () -> i64
  (return (call-leaf bad (call-leaf ad_read (call-leaf arg 0) (call-leaf arg 1) (call-leaf arg 2) 4096 (call-leaf arg 3) (call-leaf arg 4)
                                    (call-leaf arg 5)))))

;; The first of these calls that fails, or 0. The thread has a context of its own, which each call must restore.
(def- handoff ((k i64)) -> i64
  (let ((h i64 (call-leaf engine k)) (own i64 (call-leaf g_handle 1 48878)) (step i64 0))
    (call-leaf g_bind own)
    (cond ((= (call-leaf bad (call-leaf ad_config h (call-leaf arg 6))) 1) (set! step 1))
          ((= (call-leaf bad (call-leaf ad_e2e h)) 1) (set! step 2))
          ((= (call-leaf bad (call-leaf ad_step h 0 1)) 1) (set! step 3))
          ((= (call-leaf bad (call-leaf ad_vae h)) 1) (set! step 4))
          ((= (call-leaf bad (call-leaf ad_copy h 7 (call-leaf arg 7) (call-leaf arg 8))) 1) (set! step 5))
          ((= (call-leaf bad (call-leaf ad_error 0 (call-leaf arg 9) (call-leaf arg 10))) 1) (set! step 6))
          ((or (!= (call-leaf g_current) own) (!= (call-leaf g_depth) 0)) (set! step 7)))
    (return (call-leaf finish k step))))

;; Up to 2000 runs. The only error allowed is -1, for an engine that is gone. The thread has no context.
(def- race ((k i64)) -> i64
  (let ((h i64 (call-leaf engine k)) (i i64 0) (rc i64 0))
    (call-leaf g_bind 0)
    (while (and (< i 2000) (= rc 0))
      (set! rc (bit-and (call-leaf ad_e2e h) 0xffffffff))
      (call-leaf mark_started k)
      (set! i (+ i 1)))
    (if (and (!= rc 0) (!= rc 0xffffffff)) (return (call-leaf finish k 1)))
    (return (call-leaf finish k (if (and (= (call-leaf g_current) 0) (= (call-leaf g_depth) 0)) 0 2)))))

(def- hold ((k i64)) -> i64 (return (call-leaf finish k (call-leaf bad (call-leaf ad_e2e (call-leaf engine k))))))
(def- destroy ((k i64)) -> i64
  (call-leaf mark_started k)
  (return (call-leaf finish k (call-leaf bad (call-leaf ad_destroy (call-leaf engine k))))))
(def- read ((k i64)) -> i64 (return (call-leaf finish k (call-leaf read_file))))

;; The library must hold the cancellation back until it has given up every lock, reference and file. It then takes effect
;; at the test, so this thread never returns.
(def- pending ((k i64)) -> i64
  (let ((step i64 0))
    (call-leaf t_cancel (call-leaf t_self))
    (cond ((= (call-leaf bad (call-leaf ad_error 0 (call-leaf arg 9) (call-leaf arg 10))) 1) (set! step 1))
          ((= (call-leaf bad (call-leaf ad_config (call-leaf engine k) (call-leaf arg 6))) 1) (set! step 2))
          ((= (call-leaf read_file) 1) (set! step 3)))
    (call-leaf finish k step)
    (call-leaf t_testcancel)
    (return 0)))

(const-ptr-table bodies ((leaf-addr handoff) (leaf-addr race) (leaf-addr hold) (leaf-addr destroy) (leaf-addr read) (leaf-addr pending)))
(const-ptr-table cells ((static-addr threads)))

;; Starts body k on engine h. Returns the status of pthread_create.
(def dt_start ((k i64) (h i64)) -> i64
  (if (u> k 5) (return -1))
  (put-u64! threads (+ (* k 24) 16) h)
  (atomic-store-u64! started (shl k 3) 0)
  (atomic-store-u64! failed (shl k 3) -1)
  (return (bit-and (call-leaf t_create (+ (table-ref cells 0) (* k 24)) 0 (table-ref bodies k) k) 0xffffffff)))
(def dt_started ((k i64)) -> i64 (return (atomic-load-u64 started (shl k 3))))
(def dt_cancel ((k i64)) -> i64 (return (bit-and (call-leaf t_cancel (load-u64 threads (* k 24))) 0xffffffff)))
;; Waits for body k. Returns the step that failed, or 0, or -1 if the thread did not get that far.
(def dt_join ((k i64)) -> i64
  (if (!= (bit-and (call-leaf t_join (load-u64 threads (* k 24)) (+ (+ (table-ref cells 0) (* k 24)) 8)) 0xffffffff) 0) (return -2))
  (return (atomic-load-u64 failed (shl k 3))))
;; What the thread of body k returned: 0, or -1 when it was canceled.
(def dt_result ((k i64)) -> i64 (return (load-u64 threads (+ (* k 24) 8))))

;; The pread of the whole process. It waits while the gate is closed.
(static-i64 gate 0 :atomic)
(static-i64 at-gate 0 :atomic)
(def pread ((fd i64) (p i64) (n i64) (off i64)) -> i64
  (while (= (static-atomic-load gate) 1)
    (static-atomic-store! at-gate 1)
    (call-leaf c_usleep 500))
  (static-atomic-store! at-gate 0)
  (return (call-leaf c_pread64 fd p n off)))
(def dt_gate ((on i64)) -> i64 (static-atomic-store! gate on) (return 0))
(def dt_held () -> i64 (return (static-atomic-load at-gate)))
