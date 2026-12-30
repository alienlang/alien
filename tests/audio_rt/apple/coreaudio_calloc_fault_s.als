;;; A calloc that fails once when the adapter driver arms it, for the restart allocation test.
;;; The suite links this object with -Wl,--wrap=calloc, so every allocation the core makes goes
;;; through here first. Word 28 of the driver's state block says how many calls to refuse, and
;;; the block itself comes through the same context slot the kernel callbacks use.

(extern-c slot-get () -> u64 "ab_ctx_get")
(extern-c real-calloc ((count u64) (size u64)) -> c-ptr "__real_calloc")

;; Turn an address back into a word pointer.
(def- as-u32 ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))

;; Refuse an armed allocation, and forward every other one.
(def ca_calloc_fault ((count u64) (size u64)) -> c-ptr
  (attrs (visibility default))
  (let ((g i64 (slot-get)))
    (if (!= g 0)
      (let-mv ((armed (ptr u32 mut)) (_x i64)) (call-leaf as-u32 (+ g 28))
        (if (!= (ptr-load-u32 armed 0) 0)
          (progn (ptr-put-u32! armed 0 (- (ptr-load-u32 armed 0) 1)) (return (null-ptr))))))
    (return (real-calloc count size))))
