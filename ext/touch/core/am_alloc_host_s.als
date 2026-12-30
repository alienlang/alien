;;; The hosted allocator of the runtime. A freestanding build joins am_alloc_free_s.als
;;; instead and takes caller memory, so nothing here reaches it.

(extern-c c-calloc ((count u64) (size u64)) -> c-ptr "calloc")
(extern-c c-free ((p i64)) -> void "free")

;; The free the slab records, which destroy calls through the app.
(def- host-free ((p i64)) -> void (c-free p) (return))

;; Allocate a slab and start an app in it. A configuration this build does not admit, a
;; profile that does not exist, or no memory all answer null.
(def- rt-create ((profile i64) (mask i64) (cfg (ptr u8) :borrowed) (addr i64)) -> (ptr u8 mut)
  (let* ((need i64 (call-leaf bytes-for cfg addr))
         (mem i64 (if (and (!= need 0) (u<= profile 2)) (ptr-addr (ptr-cast (c-calloc 1 need) (ptr u8 mut))) 0)))
    (if (= mem 0) (return (null-ptr (ptr u8 mut))))
    (let ((app (ptr u8 mut) (call-leaf init-in profile cfg addr mem need mask 1 (ptr-addr (leaf-addr host-free)))))
      (if (ptr-null? app) (c-free mem))
      (return app))))

;; A function that frees one slab, as the app recorded it.
(struct-layout RtFree (f (c-fn ((p i64)) -> void)))

;; Free a slab the app owns, through the allocator that made it.
(def- rt-slab-free ((app i64)) -> void
  (let ((at (ptr RtFree) (ptr-cast (ptr-cast (call-leaf ptr-of (+ app (offsetof AmApp slab_free))) c-ptr) (ptr RtFree))))
    (if (and (!= (call-leaf get8 app (offsetof AmApp owns_slab)) 0) (not (ptr-null? (field-get RtFree f at))))
      (call-fn-ptr (field-get RtFree f at) (call-leaf getw app (offsetof AmApp slab))))
    (return)))
