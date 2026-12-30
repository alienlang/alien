;;; tests/multi_target/lib_objects/hosts/cf_handler.als -- Typed Alien-S signal
;;; handler leaf for lib_cpu_features_test.aln.
;;;
;;; The suite compiles this file with
;;; `build/alien --alien-s --target x86-64-linux -O2 --verify-ir
;;; --allow-static-mut --allow-extern-c --out-obj` and links the resulting object
;;; beside `hosts/cf_host.aln` (compiled `--lib --lib-prefix h_ --verify-ir` and
;;; linked `-Wl,--defsym=main=h_main`). The host passes the dlopen-resolved
;;; `alien_lib_init` address to `cf_set_init`, installs the address returned by
;;; `cf_handler_addr` as the `SA_ONSTACK` handler for signal 10 on a 256 KiB
;;; `sigaltstack`, and raises the signal. `cf_on_usr1` calls the stored function
;;; pointer, keeps its exact return code, and records that it ran. `cf_first_rc`
;;; and `cf_ran` expose those words to the host.
;;;
;;; The init pointer lives in a `CFState` struct field of type `(c-fn () -> i32)`,
;;; so the handler calls it with `call-fn-ptr` without forging a `c-fn` from raw
;;; bytes. No assembly, C, or hosted Alien callback is involved, so the leaf stays
;;; usable from a foreign signal stack and passes `--verify-ir` on x86-64.

(struct-layout CFState (init (c-fn () -> i32)) (rc i64) (ran i64))
(static-buf cf-state 24 :align 8)
(static-data bases (array u64 1) ((static-addr cf-state)) :ro)

;; Address of the shared state, as a C pointer.
(def- state-addr () -> c-ptr (return (table-ref bases 0)))

;; The shared state, as a mutable struct pointer.
(def- state () -> (ptr CFState mut) (return (ptr-cast (call-leaf state-addr) (ptr CFState mut))))

;; Store the init pointer and reset the captured return code and ran flag.
(def cf_set_init ((f (c-fn () -> i32))) -> i64
  (let ((s (ptr CFState mut) (call-leaf state)))
    (field-put! CFState init s f)
    (field-put! CFState rc s 777)
    (field-put! CFState ran s 0))
  (return 0))

;; Signal handler: call the stored init, keep its exact return code, and record ran.
(def cf_on_usr1 ((sig i64)) -> void
  (let ((s (ptr CFState mut) (call-leaf state)))
    (let ((r i32 (call-fn-ptr (field-get CFState init s))))
      (field-put! CFState rc s r)
      (field-put! CFState ran s 1)))
  (return))

;; Address of the signal handler, for `sigaction`.
(def cf_handler_addr () -> (c-fn ((sig i64)) -> void) (return (leaf-addr cf_on_usr1)))

;; The exact return code captured by the handler (777 until it runs).
(def cf_first_rc () -> i64 (return (field-get CFState rc (call-leaf state))))

;; Whether the handler ran (0 or 1).
(def cf_ran () -> i64 (return (field-get CFState ran (call-leaf state))))
