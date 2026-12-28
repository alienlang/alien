;;; Fake AlienTouch runtime behind the JVM probes. The build prepends (static-i64 kind K): 1 HostProbe, 2 TurnProbe, 3
;;; CommitProbe, StaleProbe and TrackProbe, 4 SettleProbe. nativeTapeStart arms it and nativeTapeCount(k) reads counter k. The
;;; compiled bridge object is linked with its scalar and array entry points renamed to real_leaf_*, so stale leaves can be staged.
;;; Leaf names are lower case, so the link names fake_nativex as the JNI symbol of nativeX.
;;;   HostProbe: every turn returns AM_OK. nativeTapeCount is the UTF-16 count leaf calls and nativeTapeStop the turns.
;;;   TurnProbe: nativeTapeStart takes scenario | measure generation << 8 | code epoch << 16 | view epoch << 32. Scenarios: 1
;;;   stale round generation, 2 endless rounds, 3 bad AMMQ magic, 4 stale AMMQ generation, 5 to 7 one round, 8 failed reply, 9
;;;   stale patch generation, 10 stale recovery generation, 11 plain AM_OK, 12 an empty FULL_RESET patch, 13 an AMMQ leaf that
;;;   throws. Counters: 0 aborts, 1 replies, 2 and 3 the last aborted token and reason, 4 exact replies, 5 steps, 6 destroys, 7
;;;   any reply that was not exact.
;;;   CommitProbe: nativeTapeStart(k << 56 | v) sets knob k, and 15 clears the counters. Knobs: 0 and 1 the commit status of turn
;;;   token 500 and recovery token 600, 2 the apply guard, 3 the recovery reply (1 bad magic, 2 nothing pending), 4 and 6 their
;;;   code epochs, 5 the token whose commit throws commitBoom, 7 a one-record effect, 8 the ack status, 9 a stale op 26, and 10
;;;   to 13 stale replies plus 1 of ops 28 to 31. Counters: 0 aborts, 1 and 2 the last and 3 and 4 the first aborted token and
;;;   reason, 5 steps, 6 recovery resets, 7 and 8 guard on and off, 9 commits, 10 effect reads, 11 acks, 12 destroys, 13 creates.
;;;   SettleProbe: the same knobs and counters, but each step asks SettleProbe.onStep for its status and knob 10 is a stale op 27.
(extern-leaf jni_set_longs ((env i64) (a i64) (i i64) (n i64) (p i64)) -> i64)
(extern-leaf jni_set_bytes ((env i64) (a i64) (n i64) (p i64)) -> i64)
(extern-leaf jni_get_bytes ((env i64) (a i64) (n i64) (p i64)) -> i64)
(extern-leaf jni_set_ints ((env i64) (a i64) (n i64) (p i64)) -> i64)
(extern-leaf jni_length ((env i64) (a i64)) -> i64)
(extern-leaf jni_pending ((env i64)) -> i64)
(extern-leaf jni_new_bytes ((env i64) (n i64)) -> i64)
(extern-leaf jni_oom ((env i64)) -> i64)
(extern-leaf jni_on_step ((env i64)) -> i64)
(extern-leaf jni_commit_boom ((env i64)) -> i64)
(extern-leaf real_leaf_scalar
  ((env i64) (k i64) (op i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64)) -> i64)
(extern-leaf real_leaf_call
  ((env i64) (k i64) (op i64) (a i64) (ao i64) (al i64) (b i64) (c i64) (s0 i64) (s1 i64) (s2 i64) (s3 i64) (s4 i64) (s5 i64)) -> i64)

(static-data st (array i64 16) (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0))
(static-data cfg (array i64 16) (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0))
(static-i64 views 0)
(static-buf meta0 80)
(static-buf wire 64)
(const-ptr-table bufs ((static-addr meta0) (static-addr wire)))
(def- w32 ((x i64)) -> i64 (return (sar (shl x 32) 32)))
(def- bump ((k i64)) -> i64 (table-set! st k (+ (table-ref st k) 1)) (return (table-ref st k)))

;; JNI receives only the exact encoded prefix, not the larger local construction buffer.
(def- exact-copy ((p i64) (n i64)) -> i64
  (let ((q i64 (call-leaf alloc n))) (call-leaf heap_copy q p n) (return q)))
(def- publish-longs ((env i64) (a i64) (i i64) (n i64)) -> i64
  (let ((p i64 (call-leaf exact-copy (table-ref bufs 0) (* 8 n))))
    (call-leaf jni_set_longs env a i n p) (call-leaf heap_free p) (return 0)))
(def- publish-bytes ((env i64) (a i64) (n i64)) -> i64
  (let ((p i64 (call-leaf exact-copy (table-ref bufs 1) n)))
    (call-leaf jni_set_bytes env a n p) (call-leaf heap_free p) (return 0)))
(def- publish-length ((env i64) (a i64) (n i64)) -> i64
  (put-u32! wire 0 n)
  (let ((p i64 (call-leaf exact-copy (table-ref bufs 1) 4)))
    (call-leaf jni_set_ints env a 1 p) (call-leaf heap_free p) (return 0)))

;; META words: status, token, code epoch, measure generation, round, view epoch and the payload length at 9.
(def- meta ((env i64) (m i64) (s i64) (tok i64) (ce i64) (gen i64) (round i64) (ve i64) (len0 i64)) -> i64
  (slice-memset! meta0 0 0 80)
  (put-u64! meta0 0 s)
  (put-u64! meta0 8 tok)
  (put-u64! meta0 16 ce)
  (put-u64! meta0 24 gen)
  (put-u64! meta0 32 round)
  (put-u64! meta0 40 ve)
  (put-u64! meta0 72 len0)
  (call-leaf publish-longs env m 0 10)
  (return 0))

;; An empty FULL_RESET patch at view epoch ve, with a broken magic when bad.
(def- patch ((ve i64) (bad i64)) -> i64
  (slice-memset! wire 0 0 64)
  (put-u32! wire 0 (if (= bad 0) 0x50424d41 0x58424d41))
  (put-u32! wire 4 0x10001)
  (put-u32! wire 8 (bit-and ve 0xffffffff))
  (put-u32! wire 12 1)
  (return 20))

;; MEASURE_PENDING round r with one request (id 77, "hi"). bad: 1 magic, 2 generation.
(def- ask ((env i64) (m i64) (out i64) (r i64) (bad i64) (gen i64)) -> i64
  (slice-memset! wire 0 0 64)
  (put-u32! wire 0 (if (= bad 1) 0x584d4d41 0x514d4d41))
  (put-u16! wire 4 1)
  (put-u16! wire 6 r)
  (put-u64! wire 8 (+ r 200))
  (put-u32! wire 16 (+ (table-ref cfg 1) (if (= bad 2) 1 0)))
  (put-u32! wire 20 1)
  (put-u32! wire 24 77)
  (put-u32! wire 28 0x1900001)
  (put-u32! wire 32 224)
  (put-u32! wire 36 1000)
  (put-u32! wire 40 0x20003)
  (put-u16! wire 44 0x6968)
  (call-leaf publish-bytes env out 46)
  (if (= (call-leaf jni_pending env) 0) (call-leaf meta env m 1 (+ r 200) (table-ref cfg 2) gen r 1 46))
  (return 0))

(def fake_nativecreatewithtier ((env i64) (k i64) (p i64) (t0 i64)) -> i64
  (call-leaf bump 13)
  (return 1))
(def fake_nativedestroy ((env i64) (k i64) (h i64)) -> i64
  (call-leaf bump (if (= (static-get kind) 2) 6 12))
  (return 0))
(def fake_nativetapestart ((env i64) (k i64) (h i64)) -> i64
  (let ((i i64 0) (key i64 (shr h 56)))
    (if (or (= (static-get kind) 2) (= key 15))
      (while (< i 16)
        (if (or (!= i 6) (!= (static-get kind) 2)) (table-set! st i 0))
        (set! i (+ i 1))))
    (if (= (static-get kind) 2)
      (progn
        (table-set! cfg 0 (bit-and h 255))
        (table-set! cfg 1 (bit-and (shr h 8) 255))
        (table-set! cfg 2 (bit-and (shr h 16) 65535))
        (table-set! cfg 3 (sar h 32)))
      (if (< key 15) (table-set! cfg key (call-leaf w32 h))))
    (return 0)))
(def fake_nativetapecount ((env i64) (k i64) (h i64)) -> i64
  (return (call-leaf w32 (if (u< h 16) (table-ref st (if (= (static-get kind) 1) 14 h)) -1))))
(def fake_nativetapestop ((env i64) (k i64) (h i64)) -> i64 (return (table-ref st 5)))
(def fake_nativeabort ((env i64) (k i64) (h i64) (tok i64) (reason i64)) -> i64
  (let ((n i64 (call-leaf bump 0)) (o i64 (if (= (static-get kind) 2) 2 1)))
    (table-set! st o tok)
    (table-set! st (+ o 1) (call-leaf w32 reason))
    (if (and (= n 1) (= (static-get kind) 3)) (progn (table-set! st 3 tok) (table-set! st 4 (call-leaf w32 reason))))
    (return 0)))

;; One turn of the probe's scenario.
(def fake_nativestepinto ((env i64) (k i64) (h i64) (ev i64) (n i64) (m i64) (rc i64) (out i64)) -> i64
  (let ((sc i64 (table-ref cfg 0))
        (gen i64 (table-ref cfg 1))
        (who i64 (static-get kind))
        (s i64 0))
    (if (= who 4) (set! s (call-leaf w32 (call-leaf jni_on_step env))))
    (call-leaf bump 5)
    (if (= who 1)
      (progn
        (slice-memset! meta0 0 0 8)
        (call-leaf publish-longs env m 0 1)
        (if (= (call-leaf jni_pending env) 0) (call-leaf publish-longs env m 9 1))
        (return 0)))
    (if (= who 4)
      (progn
        (if (= (call-leaf jni_pending env) 0) (call-leaf meta env m s 0 0 1 0 0 0))
        (return 0)))
    (if (or (= who 3) (= sc 12))
      (progn
        (if (= who 3) (static-set! views (+ (static-get views) 1)))
        (call-leaf patch (if (= who 3) (static-get views) (table-ref cfg 3)) 0)
        (call-leaf publish-bytes env out 20)
        (if (= (call-leaf jni_pending env) 0)
          (if (= who 3) (call-leaf meta env m 2 500 (table-ref cfg 4) 1 0 (static-get views) 20)
            (call-leaf meta env m 2 500 (table-ref cfg 2) gen 0 1 20)))
        (return 0)))
    (cond
      ((= sc 9)
       (call-leaf meta env m 2 500 (table-ref cfg 2) (+ gen 1) 0 1 0))
      ((= sc 11) (call-leaf meta env m 0 0 (table-ref cfg 2) gen 0 1 0))
      (t
       (call-leaf ask env m out 0 (cond ((= sc 3) 1) ((= sc 4) 2) (t 0)) (if (= sc 1) (+ gen 1) gen))))
    (return 0)))

;; Check that a reply is exactly the one-record AMMR of this round, measured 160 by 32.
(def fake_nativeprovidemeasuresinto
  ((env i64) (k i64) (h i64) (tok i64) (ammr i64) (n i64) (m i64) (rc i64) (out i64)) -> i64
  (let ((ok i64 0) (sc i64 (table-ref cfg 0)) (gen i64 (table-ref cfg 1)))
    (call-leaf bump 1)
    (if (= (call-leaf w32 n) 36)
      (progn
        (let ((p i64 (call-leaf poisoned 36)))
          (call-leaf jni_get_bytes env ammr 36 p)
          (call-leaf heap_copy (table-ref bufs 1) p 36)
          (call-leaf heap_free p))
        (if (and (= (call-leaf jni_pending env) 0) (= (load-u32 wire 0) 0x524d4d41) (= (load-u16 wire 4) 1)
                 (= (load-u16 wire 6) (- tok 200)) (= (load-u64 wire 8) tok) (= (load-u32 wire 16) gen) (= (load-u32 wire 20) 1)
                 (= (load-u32 wire 24) 77) (= (load-u32 wire 28) 160) (= (load-u32 wire 32) 32))
          (set! ok 1))))
    (table-set! st 4 (+ (table-ref st 4) ok))
    (if (= ok 0) (table-set! st 7 1))
    (if (!= (call-leaf jni_pending env) 0) (return 0))
    (if (= sc 2) (call-leaf ask env m out (- tok 199) 0 gen)
      (call-leaf meta env m (if (= sc 8) -7 0) tok (table-ref cfg 2) gen 0 1 0))
    (return 0)))

(def fake_nativeemitrecoveryreset ((env i64) (k i64) (h i64) (m i64) (rc i64)) -> i64
  (let ((p i64 0) (stale i64 (if (= (table-ref cfg 0) 10) 1 0)))
    (if (= (static-get kind) 2)
      (progn
        (call-leaf meta env m (shl stale 1) 600 (table-ref cfg 2) (+ (table-ref cfg 1) stale) 0 1 0)
        (return 0)))
    (call-leaf bump 6)
    (if (= (table-ref cfg 3) 2) (progn (call-leaf meta env m 0 0 (table-ref cfg 6) 1 0 0 0) (return 0)))
    (static-set! views (+ (static-get views) 1))
    (call-leaf patch (static-get views) (if (= (table-ref cfg 3) 1) 1 0))
    (set! p (call-leaf jni_new_bytes env 20))
    (if (= p 0) (return 0))
    (call-leaf publish-bytes env p 20)
    (if (= (call-leaf jni_pending env) 0) (call-leaf meta env m 2 600 (table-ref cfg 6) 1 0 (static-get views) 20))
    (return p)))
(def fake_nativesetapplyinprogress ((env i64) (k i64) (h i64) (on i64)) -> i64
  (if (!= (static-get kind) 3) (return 0))
  (let ((b i64 (bit-and on 255)))
    (call-leaf bump (if (= b 0) 8 7))
    (return (if (= b 0) 0 (table-ref cfg 2)))))
(def fake_nativefinishapplyandcommit ((env i64) (k i64) (h i64) (tok i64)) -> i64
  (if (!= (static-get kind) 3) (return 0))
  (call-leaf bump 9)
  (if (and (!= (table-ref cfg 5) 0) (= tok (table-ref cfg 5))) (progn (call-leaf jni_commit_boom env) (return 0)))
  (return (table-ref cfg (if (= tok 600) 1 0))))

;; One AMEF record: code epoch 9, effect 41 of kind 3, payload "fx".
(def fake_nativereadeffectsinto ((env i64) (k i64) (h i64) (buf i64) (len0 i64)) -> i64
  (let ((n i64 (if (and (!= (table-ref cfg 7) 0) (>= (call-leaf jni_length env buf) 26)) 26 0)))
    (call-leaf bump 10)
    (slice-memset! wire 0 0 64)
    (put-u32! wire 0 0x46454d41)
    (put-u16! wire 4 1)
    (put-u32! wire 8 9)
    (put-u32! wire 12 1)
    (put-u32! wire 16 41)
    (put! wire 20 3)
    (put-u16! wire 22 2)
    (put-u16! wire 24 0x7866)
    (if (> n 0) (call-leaf publish-bytes env buf n))
    (if (= (call-leaf jni_pending env) 0) (call-leaf publish-length env len0 n))
    (return 0)))
(def fake_nativeackeffects ((env i64) (k i64) (h i64)) -> i64
  (call-leaf bump 11)
  (return (table-ref cfg 8)))

;; Leaf entry points in front of the real ones: what a prebuilt leaf without the op would answer, or an injected failure.
(def fake_nativeleafscalar
  ((env i64) (k i64) (op0 i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64)) -> i64
  (let ((op i64 (call-leaf w32 op0)) (who i64 (static-get kind)))
    (if (and (= who 4) (= op 27) (!= (table-ref cfg 10) 0)) (return 0))
    (if (and (= who 3) (= op 26) (!= (table-ref cfg 9) 0)) (return 0))
    (if (and (= who 3) (>= op 28) (<= op 31))
      (let ((v i64 (table-ref cfg (- op 18))))
        (if (!= v 0) (return (if (= op 30) (shl (- v 1) 32) (- v 1))))))
    (return (call-leaf real_leaf_scalar env k op0 a b c d e f g))))
(def fake_nativeleafcall
  ((env i64) (k i64) (op i64) (a i64) (ao i64) (al i64) (b i64) (c i64) (s0 i64) (s1 i64) (s2 i64) (s3 i64) (s4 i64) (s5 i64)) -> i64
  (if (and (= (static-get kind) 2) (= (table-ref cfg 0) 13) (= (call-leaf w32 op) 4)) (progn (call-leaf jni_oom env) (return -1)))
  (return (call-leaf real_leaf_call env k op a ao al b c s0 s1 s2 s3 s4 s5)))
(extern-leaf real_wide_call "am_and_s_wide_call"
  ((op i64) (a i64) (an i64) (b i64) (bn i64) (s0 i64) (s1 i64) (out i64)) -> i64)
(def probe_wide_call
  ((op i64) (a i64) (an i64) (b i64) (bn i64) (s0 i64) (s1 i64) (out i64)) -> i64
  (if (= op 15) (call-leaf bump 14))
  (return (call-leaf real_wide_call op a an b bn s0 s1 out)))
