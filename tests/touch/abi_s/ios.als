;;; Public iOS ABI helpers. The host stays opaque, and the private worker record lives until join.

(struct-layout IosThread (host c-ptr) (y i64) (height i64) (overscan u32) (win c-ptr) (mode u32) (rc i32))
(extern-c thread_create ((th (ptr u64 mut)) (attr c-ptr)
                        (entry (c-fn ((arg (ptr IosThread mut))) -> c-ptr)) (arg (ptr IosThread mut))) -> i32 "pthread_create")
(extern-c thread_join ((th u64) (result c-ptr)) -> i32 "pthread_join")
(extern-c stop () -> void "abort")
(extern-c send_tap ((host c-ptr) (node u32) (handler u32) (epoch u32) (stamp u32)) -> i32 "am_ios_host_send_tap")
;; Caller-owned opaque addresses are ABI words, not overlapping spans of the worker record.
(extern-c list_window ((host u64) (y i64) (height i64) (overscan u32) (win u64)) -> i32 "am_ios_host_varlist_window")
(extern-c mode_fn ((name (ptr u8))) -> i64 "am_t_ios_mode_fn")
(extern-c c_strlen ((s (ptr u8))) -> u64 "strlen")
(extern-c zero ((out (ptr AmNativeServiceArgs mut)) (v i32) (n u64)) -> c-ptr "memset")
(extern-c allocate ((n u64)) -> c-ptr "malloc")
(extern-c release ((p c-ptr)) -> void "free")
;; The three array spans are disjoint fields, checked by the shared record's offset test.
;; Address words preserve that disjointness across the parser's thirteen-word C ABI.
(extern-c nsv_parse ((id (ptr u8)) (idn u64) (json (ptr u8)) (n u64)
                    (title u64) (tn u64) (text u64) (xn u64) (url u64) (un u64)
                    (key u64) (kn u64) (result u64)) -> i64 "am_nsv_parse")

;; Core implementations can delegate to this table without knowing the build mode.
(def am_t_ios_fn ((name (ptr u8))) -> i64
  (return (mode_fn name)))

;; The callback's record is borrowed by pthread_create until the caller joins it.
(def- thread_entry ((p (ptr IosThread mut))) -> c-ptr
  (if (= (field-get IosThread mode p) 0)
    (field-put! IosThread rc p (send_tap (field-get IosThread host p) 1 1 1 0))
    (field-put! IosThread rc p
      (list_window (ptr-addr (field-get IosThread host p)) (field-get IosThread y p)
                   (field-get IosThread height p) (field-get IosThread overscan p) (ptr-addr (field-get IosThread win p)))))
  (return 0))

;; A failed join must abort rather than release storage that the worker might still use.
(def- run_thread ((record (ptr IosThread mut) :borrowed)) -> i32
  (alloca-fixed th (array u64 1)
    (if (!= (thread_create th 0 (leaf-addr thread_entry) record) 0) (return -999))
    (if (!= (thread_join (ptr-load-u64 th 0) 0) 0) (stop))
    (return (field-get IosThread rc record))))

;; Match the old helper's create-failure sentinel and worker status.
(def am_t_offthread_tap ((host c-ptr)) -> i32
  (alloca-fixed record IosThread
    (field-put! IosThread host record host)
    (return (call-leaf run_thread record))))

;; The public host validates owner and leaves the output untouched when it rejects the worker.
(def am_t_offthread_varlist_win ((host c-ptr) (y i64) (height i64) (overscan u32) (win c-ptr)) -> i32
  (alloca-fixed record IosThread
    (field-put! IosThread host record host)
    (field-put! IosThread y record y)
    (field-put! IosThread height record height)
    (field-put! IosThread overscan record overscan)
    (field-put! IosThread win record win)
    (field-put! IosThread mode record 1)
    (return (call-leaf run_thread record))))

;; Check one native-service request into a zeroed record, with partial output on failure. Heap scratch is needed
;; because Typed Alien-S does not yet pass stack pointers in the parser's final ABI words.
(def am_t_validate_native_svc_json ((svc (ptr u8)) (json (ptr u8)) (n u64) (out (ptr AmNativeServiceArgs mut))) -> i32
  (if (or (ptr-null? svc) (ptr-null? json) (ptr-null? out)) (return -26))
  (zero out 0 (sizeof AmNativeServiceArgs))
  (let ((scratch c-ptr (allocate 64)))
    (if (ptr-null? scratch) (return -26))
    (let* ((base u64 (ptr-addr out)) (work u64 (ptr-addr scratch))
           (result (ptr i64 mut) (ptr-cast (ptr-cast (ptr-add (ptr-cast scratch (ptr u8 mut)) 32) c-ptr) (ptr i64 mut)))
           (rc i64 (nsv_parse svc (c_strlen svc) json n (+ base (offsetof AmNativeServiceArgs title)) 124
                             (+ base (offsetof AmNativeServiceArgs text)) 7808 (+ base (offsetof AmNativeServiceArgs url)) 2056
                             work 32 (+ work 32))))
      (field-put! AmNativeServiceArgs title_len out (ptr-load-i64 result 0))
      (field-put! AmNativeServiceArgs text_len out (ptr-load-i64 result 1))
      (field-put! AmNativeServiceArgs url_len out (ptr-load-i64 result 2))
      (field-put! AmNativeServiceArgs has_title out (bit-and (ptr-load-i64 result 3) 1))
      (field-put! AmNativeServiceArgs has_text out (if (!= (bit-and (ptr-load-i64 result 3) 2) 0) 1 0))
      (field-put! AmNativeServiceArgs has_url out (if (!= (bit-and (ptr-load-i64 result 3) 4) 0) 1 0))
      (release scratch)
      (return rc))))
