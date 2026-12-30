;;; tests/touch_kit/ios/parse_leaves.als -- Entries for parse_cases.aln, joined behind the Kit's own files.

(def kit_flat_size () -> i64 (return (sizeof TkFlat)))
;; Word 0 to 2 of the lengths and 3, the mask, and 4 to 6 for the values: offsets into the record.
(def kit_flat_offset ((i i64)) -> i64
  (return (cond ((= i 0) (offsetof TkFlat n0)) ((= i 1) (offsetof TkFlat n1)) ((= i 2) (offsetof TkFlat n2)) ((= i 3) (offsetof TkFlat mask)) (t (* (- i 4) 2057)))))
;; what is 0 for the flat parser, 1 for a vault request, 2 for a notification, 3 for a slider step of 6 from 0 to 8, 4 for UTF-8, and 5
;; is 1 if the flat parser leaves the text SECRETSE where it had a name, -1 if it had none.
(extern-c kit_name_at ((at0 i64)) -> i64 "kit_name_at")
(def- kit-key-left ((p i64) (n i64) (r (ptr TkFlat mut))) -> i64
  (kit_name_at 0)
  (call-leaf tk-flat-parse p n 0 r)
  (let ((at0 i64 (kit_name_at 0)))
    (if (= at0 0) (return -1))
    (return (if (= (call-leaf load-word at0) 4995429068393629011) 1 0))))
(def kit_parse ((what i64) (p i64) (n i64) (mem i64)) -> i64
  (cond ((= what 3) (return (call-leaf tk-slider-snap n 0 8 6))) ((= what 4) (return (call-leaf tk-utf8-ok p n))) ((= what 5) (return (call-leaf kit-key-left p n (call-leaf tk-flat-data mem)))))
  (let ((r (ptr TkFlat mut) (call-leaf tk-flat-data mem)))
    (return (cond ((= what 0) (call-leaf tk-flat-parse p n 0 r)) ((= what 1) (call-leaf tk-vault-args p n r)) (t (call-leaf tk-notify-args p n r))))))
;; The start of the Kit from two threads. This one has the lock when the other one comes, which has to wait until the class is ready. The class, or
;; -101 if it did not wait. What the other one then finds is not checked, since the double answers one thread only: a second start is a case of its own.
(extern-c kit_pthread_create ((out i64) (attr i64) (work (c-fn ((x c-ptr)) -> i64)) (ctx i64)) -> i32 "pthread_create")
(extern-c kit_pthread_join ((worker i64) (result i64)) -> i32 "pthread_join")
(extern-c kit_usleep ((us u32)) -> i32 "usleep")
(struct-layout KitRace (own i64) (done u64) (worker i64))
(struct-layout KitRaceCall (work (c-fn ((x c-ptr)) -> i64)))
(def- to-kit-race ((p c-ptr)) -> (ptr KitRace mut) (return (ptr-cast p (ptr KitRace mut))))
(def- kit-start-worker ((at0 c-ptr)) -> i64
  (let* ((r (ptr KitRace mut) (call-leaf to-kit-race at0)) (done (ptr u64 mut) (ptr-field KitRace done r)))
    (atomic-store-rel-u64! done 0 (+ 1000 (if (= (call-leaf am_touch_kit_controller_class (field-get KitRace own r)) 0) 1 0)))
    (return 0)))
(def kit_start_race ((own i64)) -> i64
  (let ((p i64 (c_calloc 1 (sizeof KitRace))) (lock i64 (call-leaf load-word (tk_symbol 5))) (rc i64 0))
    (field-put! KitRace own (call-leaf to-kit-race p) own)
    (alloca-fixed cb KitRaceCall
      (field-put! KitRaceCall work cb (leaf-addr kit-start-worker))
      (let* ((work (c-fn ((x c-ptr)) -> i64) (field-get KitRaceCall work cb)) (r (ptr KitRace mut) (call-leaf to-kit-race p)) (done (ptr u64 mut) (ptr-field KitRace done r)))
        (c_sync_enter lock)
        (kit_pthread_create (+ p (offsetof KitRace worker)) 0 work p)
        (kit_usleep 50000)
        (if (!= (atomic-load-acq-u64 done 0) 0) (set! rc -101))
        (let ((c i64 (call-leaf am_touch_kit_controller_class own))) (if (= rc 0) (set! rc c)))
        (c_sync_exit lock)
        (kit_pthread_join (field-get KitRace worker r) 0)))
    (c_free p)
    (return rc)))
