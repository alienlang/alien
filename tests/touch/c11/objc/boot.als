;;; tests/touch/c11/objc/boot.als -- What the Objective-C objects of the host probe need before main: a place for the
;;; module that their constructor registers, and the addresses that mark blocks. The link gives these names their C spelling.

(static-i64 registered 0)
(static-buf am_objc_isa 64 :export)

;; __objc_exec_class: keep the only module until model.aln reads its classes.
(def am_objc_register ((m i64)) -> i64 (static-set! registered m) (return 0))

;; The registered module.
(def am_objc_module () -> i64 (return (static-get registered)))

;; The address of am_objc_isa. A block's isa is that address on the stack, 8 more when global and 16 more once copied.
(const-ptr-table marks ((static-addr am_objc_isa)))
(def am_objc_marks () -> i64 (return (table-ref marks 0)))
