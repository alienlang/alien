;;; Thread body that loads the Batch 1 library, calls it and closes it, in a program that does not link
;;; with it. The library must stay mapped, because its thread-specific destructor runs when the thread exits.

(extern-leaf c_dlopen "dlopen" ((path i64) (flags i64)) -> i64)
(extern-leaf c_dlsym "dlsym" ((handle i64) (name i64)) -> i64)
(extern-leaf c_dlclose "dlclose" ((handle i64)) -> i64)
(extern-leaf c_call_sizer "b1_call_sizer" ((sizer i64) (m i64) (h i64)) -> i64)

;; "alien_h100_swiglu_bwd_workspace_floats"
(static-data sizer-name (array u8 39)
  (97 108 105 101 110 95 104 49 48 48 95 115 119 105 103 108 117 95 98 119 100 95 119 111 114 107 115 112 97 99
   101 95 102 108 111 97 116 115 0) :ro)

;; Returns 0, 1 if the library did not load, or 2 if the function is missing, its full 64-bit result is not
;; positive, or the close failed. Leaves cannot call through a pointer, so b1_call_sizer does.
(def- load_body ((path i64)) -> i64
  (let* ((h i64 (call-leaf c_dlopen path 2)) (f i64 0) (floats i64 0))
    (if (= h 0) (return 1))
    (set! f (call-leaf c_dlsym h (table-ref bodies 1)))
    (if (= f 0) (return 2))
    (set! floats (call-leaf c_call_sizer f 128 512))
    (if (!= (bit-and (call-leaf c_dlclose h) 0xffffffff) 0) (return 2))
    (return (if (> floats 0) 0 2))))

(const-ptr-table bodies ((leaf-addr load_body) (static-addr sizer-name)))

;; Address of the thread body, for pthread_create.
(def dlclose_b1_entry () -> i64 (return (table-ref bodies 0)))
