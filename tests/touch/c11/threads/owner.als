;;; tests/touch/c11/threads/owner.als -- What a dev build of the iOS reconciler host answers a thread that does not own it. The owner
;;; check comes before every other one, so an empty input still reads AM_ERR_THREAD, only a missing host is AM_ERR_INVALID, and no
;;; out-parameter is written.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_create "pthread_create" ((th i64) (attr i64) (body i64) (arg i64)) -> i64)
(extern-leaf c_join "pthread_join" ((th i64) (ret i64)) -> i64)
(extern-leaf load_code "am_ios_host_load_bytecode" ((h i64) (b i64) (n i64)) -> i64)
(extern-leaf apply_chunk "am_ios_host_apply_ambs_chunk" ((h i64) (b i64) (n i64) (reset i64)) -> i64)
(extern-leaf gesture "am_ios_host_send_gesture" ((h i64) (ev i64) (id i64) (handler i64) (epoch i64) (args i64) (ts i64)) -> i64)
(extern-leaf window "am_ios_host_varlist_window" ((h i64) (y i64) (height i64) (overscan i64) (out i64)) -> i64)
(extern-leaf replay "am_ios_host_tape_replay_reload" ((h i64) (b i64) (n i64) (flags i64) (report i64)) -> i64)
(extern-leaf reload "am_ios_host_hot_reload_authenticated" ((h i64) (auth i64) (b i64) (n i64) (vp i64) (vn i64) (mac i64)) -> i64)
(extern-leaf read_effects "am_ios_host_read_effects" ((h i64) (b i64) (n i64)) -> i64)
(extern-leaf ack "am_ios_host_ack_effects" ((h i64)) -> i64)
(extern-leaf view_epoch "am_ios_host_view_epoch" ((h i64)) -> i64)

(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- ld ((a i64) (i i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (return (ptr-load-u64 p i))))
(def- sto ((a i64) (i i64) (v i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (ptr-put-u64! p i v) (return 0)))
;; 1 when the C int in v is the status want.
(def- is ((v i64) (want i64)) -> i64 (return (if (= (sar (shl v 32) 32) want) 1 0)))
;; 1 when none of the 8 words at p has changed from 77.
(def- untouched ((p i64)) -> i64
  (let ((i i64 0)) (while (< i 8) (if (!= (call-leaf ld p i) 77) (return 0)) (set! i (+ i 1))))
  (return 1))

;; The number of the first call with another answer than AM_ERR_THREAD (-20) for host h, or AM_ERR_INVALID (-1) for none, or 0. b has 64
;; zero bytes and w eight words of 77.
(def- first_wrong ((h i64) (b i64) (w i64)) -> i64
  (if (= (call-leaf is (call-leaf load_code h 0 0) -20) 0) (return 1))
  (if (= (call-leaf is (call-leaf load_code h b 0) -20) 0) (return 2))
  (if (= (call-leaf is (call-leaf load_code h b 4) -20) 0) (return 3))
  (if (= (call-leaf is (call-leaf load_code 0 0 0) -1) 0) (return 4))
  (if (= (call-leaf is (call-leaf apply_chunk h 0 0 w) -20) 0) (return 5))
  (if (= (call-leaf is (call-leaf apply_chunk h b 0 w) -20) 0) (return 6))
  (if (= (call-leaf is (call-leaf apply_chunk 0 0 0 w) -1) 0) (return 7))
  (if (= (call-leaf is (call-leaf gesture h 2 1 1 0 b 0) -20) 0) (return 8))
  (if (= (call-leaf is (call-leaf gesture h 2 1 1 0 0 0) -20) 0) (return 9))
  (if (= (call-leaf is (call-leaf gesture h 6 1 1 0 b 0) -20) 0) (return 10))
  (if (= (call-leaf is (call-leaf gesture 0 6 1 1 0 0 0) -1) 0) (return 11))
  (if (= (call-leaf is (call-leaf window h 0 16 0 w) -20) 0) (return 12))
  (if (= (call-leaf is (call-leaf window h 0 16 0 0) -20) 0) (return 13))
  (if (= (call-leaf is (call-leaf replay h b 4 0 w) -20) 0) (return 14))
  (if (= (call-leaf is (call-leaf reload h 0 b 4 0 0 w) -20) 0) (return 15))
  (if (= (call-leaf is (call-leaf read_effects h w (+ w 8)) -20) 0) (return 16))
  (if (= (call-leaf is (call-leaf ack h) -20) 0) (return 17))
  (if (= (call-leaf is (call-leaf view_epoch h) 0) 0) (return 18))
  (return (if (= (call-leaf untouched w) 1) 0 19)))

;; Thread body over {thread, result, host, _.., zero bytes from 64, words of 77 from 128}.
(def- body ((g i64)) -> i64 (call-leaf sto g 1 (call-leaf first_wrong (call-leaf ld g 2) (+ g 64) (+ g 128))) (return 0))
(const-ptr-table bodies ((leaf-addr body)))

;; Ask host h all of that from another thread. Returns 0, the number of the first wrong answer, or -999 without a thread.
(def am_t_off_owner ((h i64)) -> i64
  (let ((g i64 (call-leaf c_calloc 1 192)) (i i64 0) (rc i64 -999))
    (if (= g 0) (return -999))
    (call-leaf sto g 2 h)
    (while (< i 8) (call-leaf sto g (+ 16 i) 77) (set! i (+ i 1)))
    (if (!= (bit-and (call-leaf c_create g 0 (table-ref bodies 0) g) 4294967295) 0) (return -999))
    ;; A thread that was not joined may still use g.
    (if (!= (bit-and (call-leaf c_join (call-leaf ld g 0) 0) 4294967295) 0) (return -999))
    (set! rc (call-leaf ld g 1))
    (call-leaf c_free g)
    (return rc)))
