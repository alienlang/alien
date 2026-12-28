;;; Stands between the AlienServe server and libalien_serve_cuda.a in alien_serve_e2e_test.aln. The linker option --wrap sends five
;;; as_ffi_* calls of the server here, and interposer_build.aln gives these leaves the names __wrap_as_ffi_* and __real_as_ffi_*.
;;;
;;; Settings, which are read when an engine is created:
;;;   MOCK_LOG_FILE           append one line per event
;;;   MOCK_FAIL_LAUNCH_AT     fail launch number N
;;;   MOCK_FAIL_BDELTA_AT     fail block delta number N with -1 before the engine sees it
;;;   MOCK_FAIL_SPEC          1: fail the first launch of a speculative step instead. 2: fail the first wait for one, after the real
;;;                           wait has drained it
;;;   MOCK_FAIL_LAUNCH_RC     the injected status, by default -20, which refuses a step without poisoning the engine
;;;   MOCK_FAIL_LAUNCH_AFTER  1: fail only after the real launch has worked, so that the step stays in flight
;;;   MOCK_LAUNCH_DELAY_US    sleep after every accepted launch
;;; A step that is not speculative must continue the position of each sequence, else its launch gives -91 (BADPOS), and each logits
;;; row must belong to its token, else -92 (BADLOGIT). Every sampled token becomes 32, the letter A of the test's tokenizer.
;;;
;;; interposer_build.aln appends the leaves AsStepDesc.<member> and AsStepResult.<member>, from the C header's debug information.

(extern-leaf real_create "real_as_ffi_create" ((dir i64) (util_milli i64) (max_kv i64) (graphs i64)) -> i64)
(extern-leaf real_destroy "real_as_ffi_destroy" ((h i64)) -> i64)
(extern-leaf real_add_block_delta "real_as_ffi_add_block_delta" ((h i64) (slot i64) (seq i64) (logical i64) (physical i64)) -> i64)
(extern-leaf real_launch "real_as_ffi_launch" ((h i64) (slot i64)) -> i64)
(extern-leaf real_wait "real_as_ffi_wait" ((h i64) (slot i64)) -> i64)
(extern-leaf desc_buf "as_engine_get_desc_buf" ((h i64) (slot i64)) -> i64)
(extern-leaf result_buf "as_engine_get_result_buf" ((h i64) (slot i64)) -> i64)
;; From interposer_state.als.
(extern-leaf lock "e2e_lock" () -> i64)
(extern-leaf unlock "e2e_unlock" () -> i64)
(extern-leaf table "e2e_table" ((size i64)) -> i64)
;; From the C library.
(extern-leaf c_getenv "getenv" ((name i64)) -> i64)
(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_strtoll "strtoll" ((s i64) (end i64) (base i64)) -> i64)
(extern-leaf c_fopen "fopen" ((path i64) (mode i64)) -> i64)
(extern-leaf c_fputs "fputs" ((s i64) (file i64)) -> i64)
(extern-leaf c_fclose "fclose" ((file i64)) -> i64)
(extern-leaf c_usleep "usleep" ((us i64)) -> i64)
(extern-leaf c_llround "llround" ((x f64)) -> i64)

;; One engine. handle 0 marks a free entry. logits has the logits rows of the step in each slot, and has_pos and next_pos the
;; position that each sequence must continue.
(struct-layout Engine
  (handle i64) (launches i64) (deltas i64) (fail_launch_at i64) (fail_delta_at i64) (delay_us i64) (fail_rc i64) (fail_after i64)
  (fail_spec i64) (logits (array i32 2)) (has_pos (array u8 256)) (next_pos (array i32 256)))
;; Entries of the engine table.
(def- max_engines () -> i64 (return 64))

;; Views of an address as typed pointers. Address 0 traps on use.
(def- as_bytes ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_ints ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_floats ((a i64)) -> (values (ptr f32) i64) (return (values a 0)))
(def- as_words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
;; Byte i of the block at a, and a store there.
(def- byte_at ((a i64) (i i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_bytes a) (return (ptr-load-u8 p (+ i z)))))
(def- put_byte ((a i64) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_bytes a) (ptr-put-u8! p (+ i z) v) (return 0)))
;; The int32_t, the float and the word at a, and stores of the first and the last.
(def- load_i32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_ints a) (return (sar (shl (ptr-load-u32 p z) 32) 32))))
(def- load_f32 ((a i64)) -> f32
  (let-mv ((p (ptr f32)) (z i64)) (call-leaf as_floats a) (return (ptr-load-f32 p z))))
(def- load_word ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_words a) (return (ptr-load-u64 p z))))
(def- store_i32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_ints a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- store_word ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_words a) (ptr-put-u64! p z v) (return 0)))
;; Index i of an array of n elements. Any other index traps, because udiv does so on 0.
(def- in_range ((i i64) (n i64)) -> i64
  (return (+ i (udiv 0 (if (and (>= i 0) (< i n)) 1 0)))))

;; ---- Environment and log ----

;; A C string with the bytes of the literal s, which the caller frees. The verifier lets no address of a literal reach C.
(def- cstring ((s (slice u8))) -> i64
  (let ((p i64 (call-leaf c_malloc (+ (len s) 1))) (i i64 0))
    (while (< i (len s)) (call-leaf put_byte p i (at s i)) (set! i (+ i 1)))
    (call-leaf put_byte p i 0)
    (return p)))
;; Value of environment variable name, or 0.
(def- env ((name (slice u8))) -> i64
  (let* ((z i64 (call-leaf cstring name)) (v i64 (call-leaf c_getenv z)))
    (call-leaf c_free z)
    (return v)))
;; Its value as a number, or fallback when it is unset, empty or not a whole number.
(def- env_number ((name (slice u8)) (fallback i64)) -> i64
  (let ((s i64 (call-leaf env name)) (cell i64 0) (v i64 0))
    (if (= s 0) (return fallback))
    (if (= (call-leaf byte_at s 0) 0) (return fallback))
    (set! cell (call-leaf c_malloc 8))
    (set! v (call-leaf c_strtoll s cell 10))
    (if (!= (call-leaf byte_at (call-leaf load_word cell) 0) 0) (set! v fallback))
    (call-leaf c_free cell)
    (return v)))

;; Writes v in decimal at byte n of the block at out, and returns where it ends.
(def- put_number ((out i64) (n i64) (v i64)) -> i64
  (let ((m i64 v) (width i64 1) (rest i64 0) (i i64 0))
    (if (< v 0) (progn (call-leaf put_byte out n 45) (set! n (+ n 1)) (set! m (- 0 v))))
    (set! rest (udiv m 10))
    (while (!= rest 0) (set! width (+ width 1)) (set! rest (udiv rest 10)))
    (set! i width)
    (while (> i 0)
      (set! i (- i 1))
      (call-leaf put_byte out (+ n i) (+ 48 (urem m 10)))
      (set! m (udiv m 10)))
    (return (+ n width))))

;; Appends text and a newline to MOCK_LOG_FILE. Each % in it stands for the next argument.
(def- log ((text (slice u8)) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64
  (let ((form i64 (call-leaf cstring text)) (path i64 (call-leaf env (bytes "MOCK_LOG_FILE"))))
    (if (!= path 0) (if (!= (call-leaf byte_at path 0) 0) (call-leaf log_line path form a0 a1 a2 a3 a4)))
    (return (call-leaf c_free form))))
;; Appends the C string form to the file at path in the same way.
(def- log_line ((path i64) (form i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64
  (let ((line i64 (call-leaf c_malloc 256)) (mode i64 (call-leaf cstring (bytes "a"))) (file i64 0) (i i64 0) (n i64 0) (c i64 0))
    (set! c (call-leaf byte_at form 0))
    (while (!= c 0)
      (if (= c 37)
        (progn (set! n (call-leaf put_number line n a0)) (set! a0 a1) (set! a1 a2) (set! a2 a3) (set! a3 a4))
        (progn (call-leaf put_byte line n c) (set! n (+ n 1))))
      (set! i (+ i 1))
      (set! c (call-leaf byte_at form i)))
    (call-leaf put_byte line n 10)
    (call-leaf put_byte line (+ n 1) 0)
    (set! file (call-leaf c_fopen path mode))
    (if (!= file 0) (progn (call-leaf c_fputs line file) (call-leaf c_fclose file)))
    (call-leaf c_free mode)
    (return (call-leaf c_free line))))

;; ---- Engines. An engine is the address of its entry, and the caller holds the mutex. ----

;; Word f of engine e, where f is the offset of a member, and a store there.
(def- get ((e i64) (f i64)) -> i64 (return (call-leaf load_word (+ e f))))
(def- set ((e i64) (f i64) (v i64)) -> i64 (return (call-leaf store_word (+ e f) v)))
;; Address of element seq of next_pos.
(def- next_at ((e i64) (seq i64)) -> i64
  (return (+ (+ e (offsetof Engine next_pos)) (* 4 (call-leaf in_range seq (countof Engine next_pos))))))
;; Moves sequence seq to position pos.
(def- move_to ((e i64) (seq i64) (pos i64)) -> i64
  (call-leaf put_byte (+ e (offsetof Engine has_pos)) (call-leaf in_range seq (countof Engine has_pos)) 1)
  (return (call-leaf store_i32 (call-leaf next_at e seq) pos)))
;; Address of the number of logits rows of the step in slot.
(def- rows_at ((e i64) (slot i64)) -> i64 (return (+ (+ e (offsetof Engine logits)) (* 4 (call-leaf in_range slot 2)))))

;; The engine with handle h, or 0. Handle 0 finds a free entry.
(def- find ((h i64)) -> i64
  (let ((e i64 (call-leaf table (* (call-leaf max_engines) (sizeof Engine)))) (i i64 0))
    (while (< i (call-leaf max_engines))
      (if (= (call-leaf get e (offsetof Engine handle)) h) (return e))
      (set! e (+ e (sizeof Engine)))
      (set! i (+ i 1)))
    (return 0)))
;; The same for a handle that a caller gave, where 0 is no engine.
(def- find_given ((h i64)) -> i64
  (if (= h 0) (return 0))
  (return (call-leaf find h)))

;; Draft tokens of the step in slot, which are 0 for one that is not speculative or for no such slot.
(def- spec_k ((h i64) (slot i64)) -> i64
  (if (and (!= slot 0) (!= slot 1)) (return 0))
  (let ((d i64 (call-leaf desc_buf h slot)))
    (return (if (= d 0) 0 (call-leaf AsStepDesc.spec_k d)))))

;; ---- Checks of an accepted step ----

;; -91 unless every decode row continues its sequence.
(def- check_positions ((e i64) (d i64)) -> i64
  (let ((i i64 0))
    (while (< i (call-leaf AsStepDesc.num_decode_rows d))
      (let* ((seq i64 (call-leaf AsStepDesc.decode_seq_slot d i)) (pos i64 (call-leaf AsStepDesc.token_pos d i))
             (want i64 (call-leaf load_i32 (call-leaf next_at e seq))) (has i64 (call-leaf byte_at (+ e (offsetof Engine has_pos)) seq)))
        (if (or (= has 0) (!= pos want))
          (progn (call-leaf log (bytes "BADPOS seq=% got=% want=% has=%") seq pos want has 0) (return -91))))
      (set! i (+ i 1)))
    (return 0)))

;; 1 when token tok, at position pos, is the last one of a prefill chunk.
(def- ends_prefill ((d i64) (tok i64) (pos i64)) -> i64
  (let ((p i64 0))
    (while (< p (call-leaf AsStepDesc.num_prefill_seqs d))
      (if (and (= tok (- (+ (call-leaf AsStepDesc.prefill_tok_off d p) (call-leaf AsStepDesc.prefill_tok_len d p)) 1))
               (= pos (- (call-leaf AsStepDesc.prefill_kv_len d p) 1)))
        (return 1))
      (set! p (+ p 1)))
    (return 0)))

;; -92 unless every logits row has a token of its own, at the position of that decode row or at the end of a prefill chunk.
;; seen has a zero byte for each token that a step can have.
(def- check_rows ((d i64) (seen i64)) -> i64
  (let ((r i64 0) (dec i64 (call-leaf AsStepDesc.num_decode_rows d)))
    (while (< r (call-leaf AsStepDesc.num_logits_rows d))
      (let* ((tok i64 (call-leaf in_range (call-leaf AsStepDesc.logits_tok_idx d r) (call-leaf AsStepDesc.token_pos.count)))
             (pos i64 (call-leaf AsStepDesc.sample_abs_pos d r)))
        (if (!= (call-leaf byte_at seen tok) 0) (progn (call-leaf log (bytes "BADLOGIT dup_tok=%") tok 0 0 0 0) (return -92)))
        (call-leaf put_byte seen tok 1)
        (if (< tok dec)
          (if (!= pos (call-leaf AsStepDesc.token_pos d tok))
            (progn (call-leaf log (bytes "BADLOGIT dec_pos tidx=% apos=% tok_pos=%") tok pos (call-leaf AsStepDesc.token_pos d tok) 0 0)
                   (return -92)))
          (if (= (call-leaf ends_prefill d tok pos) 0)
            (progn (call-leaf log (bytes "BADLOGIT pref_tok=% apos=%") tok pos 0 0 0) (return -92)))))
      (set! r (+ r 1)))
    (return 0)))
(def- check_logits ((d i64)) -> i64
  (let* ((n i64 (call-leaf AsStepDesc.token_pos.count)) (seen i64 (call-leaf c_malloc n)) (bad i64 0))
    (call-leaf c_memset seen 0 n)
    (set! bad (call-leaf check_rows d seen))
    (call-leaf c_free seen)
    (return bad)))

;; Records where each sequence of the step stands now. Returns 1 when a prefill chunk continues an earlier one.
(def- advance ((e i64) (d i64)) -> i64
  (let ((i i64 0) (chunked i64 0))
    (while (< i (call-leaf AsStepDesc.num_decode_rows d))
      (call-leaf move_to e (call-leaf AsStepDesc.decode_seq_slot d i) (call-leaf AsStepDesc.decode_kv_len d i))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i (call-leaf AsStepDesc.num_prefill_seqs d))
      (if (> (call-leaf AsStepDesc.prefill_kv_len d i) (call-leaf AsStepDesc.prefill_tok_len d i)) (set! chunked 1))
      (call-leaf move_to e (call-leaf AsStepDesc.prefill_seq_slot d i) (call-leaf AsStepDesc.prefill_kv_len d i))
      (set! i (+ i 1)))
    (return chunked)))

;; 1 when a token of the step takes the output of the step before.
(def- uses_previous ((d i64)) -> i64
  (let ((i i64 0))
    (while (< i (call-leaf AsStepDesc.num_tokens d))
      (if (>= (call-leaf AsStepDesc.token_prev_out d i) 0) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; x in thousandths, rounded.
(def- milli ((x f32)) -> i64 (return (call-leaf c_llround (f64* (f32->f64 x) 1000.0))))

;; Logs what is special about the step, and the sampling settings of each logits row.
(def- log_step ((d i64) (chunked i64)) -> i64
  (let ((dec i64 (call-leaf AsStepDesc.num_decode_rows d)) (pref i64 (call-leaf AsStepDesc.num_prefill_seqs d))
        (rows i64 (call-leaf AsStepDesc.num_logits_rows d)) (pure i64 (call-leaf AsStepDesc.is_pure_decode d)) (r i64 0))
    (call-leaf log (bytes "STEP tokens=% dec=% pref=% logits=% pure=%") (call-leaf AsStepDesc.num_tokens d) dec pref rows pure)
    (if (>= dec 2) (call-leaf log (bytes "MULTI_DECODE rows=%") dec 0 0 0 0))
    (if (and (= pure 2) (>= dec 16)) (call-leaf log (bytes "CASCADE_MODE2 rows=%") dec 0 0 0 0))
    (if (and (> dec 0) (> pref 0)) (call-leaf log (bytes "MIXED_STEP") 0 0 0 0 0))
    (if (!= chunked 0) (call-leaf log (bytes "CHUNKED_PREFILL") 0 0 0 0 0))
    (if (= (call-leaf uses_previous d) 1) (call-leaf log (bytes "PREV_OUT") 0 0 0 0 0))
    (while (< r rows)
      (call-leaf log (bytes "LOGITS temp_milli=% top_p_milli=% top_k=% abs_pos=%") (call-leaf milli (call-leaf AsStepDesc.sample_temp d r))
                 (call-leaf milli (call-leaf AsStepDesc.sample_top_p d r)) (call-leaf AsStepDesc.sample_top_k d r)
                 (call-leaf AsStepDesc.sample_abs_pos d r) 0)
      (set! r (+ r 1)))
    (return 0)))

;; Checks and logs the step d, which engine e has accepted into slot. Returns 0, -91 or -92.
(def- check_step ((e i64) (d i64) (slot i64)) -> i64
  (let ((bad i64 (call-leaf check_positions e d)))
    (if (!= bad 0) (return bad))
    (set! bad (call-leaf check_logits d))
    (if (!= bad 0) (return bad))
    (call-leaf store_i32 (call-leaf rows_at e slot) (call-leaf AsStepDesc.num_logits_rows d))
    (return (call-leaf log_step d (call-leaf advance e d)))))

;; ---- The five calls ----

(def e2e_create ((dir i64) (util_milli i64) (max_kv i64) (graphs i64)) -> i64
  (let ((h i64 (call-leaf real_create dir util_milli max_kv graphs)) (e i64 0))
    (if (= h 0) (return 0))
    (call-leaf log (bytes "CREATE util_milli=% max_kv=% graphs=%") util_milli max_kv graphs 0 0)
    (call-leaf lock)
    (set! e (call-leaf find 0))
    (if (!= e 0)
      (progn
        (call-leaf c_memset e 0 (sizeof Engine))
        (call-leaf set e (offsetof Engine handle) h)
        (call-leaf set e (offsetof Engine fail_launch_at) (call-leaf env_number (bytes "MOCK_FAIL_LAUNCH_AT") 0))
        (call-leaf set e (offsetof Engine fail_delta_at) (call-leaf env_number (bytes "MOCK_FAIL_BDELTA_AT") 0))
        (call-leaf set e (offsetof Engine delay_us) (call-leaf env_number (bytes "MOCK_LAUNCH_DELAY_US") 0))
        (call-leaf set e (offsetof Engine fail_rc) (call-leaf env_number (bytes "MOCK_FAIL_LAUNCH_RC") -20))
        (call-leaf set e (offsetof Engine fail_after) (call-leaf env_number (bytes "MOCK_FAIL_LAUNCH_AFTER") 0))
        (call-leaf set e (offsetof Engine fail_spec) (call-leaf env_number (bytes "MOCK_FAIL_SPEC") 0))))
    (call-leaf unlock)
    (return h)))

(def e2e_destroy ((h i64)) -> i64
  (call-leaf lock)
  (let ((e i64 (call-leaf find_given h)))
    (if (!= e 0) (call-leaf c_memset e 0 (sizeof Engine)))
    (call-leaf unlock)
    (return (call-leaf real_destroy h))))

(def e2e_add_block_delta ((h i64) (slot i64) (seq i64) (logical i64) (physical i64)) -> i64
  (call-leaf lock)
  (let ((e i64 (call-leaf find_given h)) (n i64 0) (fail i64 0))
    (if (!= e 0)
      (progn
        (set! n (+ (call-leaf get e (offsetof Engine deltas)) 1))
        (call-leaf set e (offsetof Engine deltas) n)
        ;; n is never 0, which is the setting for no failure.
        (if (= n (call-leaf get e (offsetof Engine fail_delta_at))) (set! fail 1))))
    (call-leaf unlock)
    (if (= fail 1) (return -1))
    (return (call-leaf real_add_block_delta h slot seq logical physical))))

;; Counts a launch of engine e, whose step has k draft tokens, and returns 1 when it is the one to fail. Only one ever is.
(def- count_launch ((e i64) (k i64)) -> i64
  (let* ((n i64 (+ (call-leaf get e (offsetof Engine launches)) 1)) (at_n i64 (call-leaf get e (offsetof Engine fail_launch_at)))
         (spec i64 (call-leaf get e (offsetof Engine fail_spec))) (hit i64 0))
    (call-leaf set e (offsetof Engine launches) n)
    (cond ((= spec 2) (return 0))
          ((!= spec 0) (if (and (>= k 1) (>= at_n 0)) (set! hit 1)))
          ((and (> at_n 0) (= n at_n)) (set! hit 1)))
    (if (= hit 1) (call-leaf set e (offsetof Engine fail_launch_at) -1))
    (return hit)))

;; Launches the step that a setting makes fail with status rc: not at all, or after the real launch.
(def- launch_failing ((h i64) (slot i64) (rc i64) (after i64) (k i64)) -> i64
  (if (= after 0) (progn (call-leaf log (bytes "LAUNCH_INJECT_FAIL rc=% spec_k=%") rc k 0 0 0) (return rc)))
  (let ((real i64 (call-leaf real_launch h slot)))
    (call-leaf log (bytes "LAUNCH_INJECT_FAIL rc=% spec_k=% real=%") rc k real 0 0)
    (return (if (= real 0) rc real))))

(def e2e_launch ((h i64) (slot i64)) -> i64
  (call-leaf lock)
  (let ((e i64 (call-leaf find_given h))
        (k i64 0)
        (hit i64 0)
        (delay i64 0)
        (fail_rc i64 0)
        (after i64 0)
        (rc i64 0)
        (d i64 0))
    (if (!= e 0)
      (progn
        (set! k (call-leaf spec_k h slot))
        (set! hit (call-leaf count_launch e k))
        (set! fail_rc (call-leaf get e (offsetof Engine fail_rc)))
        (set! after (call-leaf get e (offsetof Engine fail_after)))
        (set! delay (call-leaf get e (offsetof Engine delay_us)))))
    (call-leaf unlock)
    (if (= hit 1) (return (call-leaf launch_failing h slot fail_rc after k)))
    (set! rc (call-leaf real_launch h slot))
    (if (= rc -16) (progn (call-leaf log (bytes "SLOT_BAD_LAUNCH") 0 0 0 0 0) (return rc)))
    (if (!= rc 0) (progn (call-leaf log (bytes "LAUNCH_REJECT rc=%") rc 0 0 0 0) (return rc)))
    (set! d (call-leaf desc_buf h slot))
    (call-leaf lock)
    (set! e (call-leaf find_given h))
    (if (and (!= e 0) (!= d 0) (= k 0))
      (set! rc (call-leaf check_step e d (bit-and slot 1))))
    (call-leaf unlock)
    ;; A step that fails its checks is in flight, so it is drained first.
    (if (!= rc 0) (progn (call-leaf real_wait h slot) (return rc)))
    (if (> delay 0) (call-leaf c_usleep delay))
    (return 0)))

;; Makes the first n sampled tokens of the result r the letter A. check_step takes no more rows than fit.
(def- pin_tokens ((r i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (call-leaf store_i32 (call-leaf AsStepResult.sampled_tokens.at r i) 32)
      (set! i (+ i 1)))
    (return 0)))

(def e2e_wait ((h i64) (slot i64)) -> i64
  (let ((rc i64 (call-leaf real_wait h slot))
        (r i64 0)
        (k i64 0)
        (e i64 0)
        (n i64 0)
        (fail_rc i64 0))
    (if (or (!= rc 0) (< slot 0) (> slot 1))
      (return rc))
    (set! r (call-leaf result_buf h slot))
    (set! k (call-leaf spec_k h slot))
    (call-leaf lock)
    (set! e (call-leaf find_given h))
    (if (!= e 0)
      (progn
        (set! n (call-leaf load_i32 (call-leaf rows_at e slot)))
        (if (and (= (call-leaf get e (offsetof Engine fail_spec)) 2)
              (>= k 1)
              (>= (call-leaf get e (offsetof Engine fail_launch_at)) 0))
          (progn (call-leaf set e (offsetof Engine fail_launch_at) -1) (set! fail_rc (call-leaf get e (offsetof Engine fail_rc)))))))
    (call-leaf unlock)
    (if (!= fail_rc 0) (progn (call-leaf log (bytes "WAIT_INJECT_FAIL rc=% spec_k=%") fail_rc k 0 0 0) (return fail_rc)))
    (if (!= r 0) (call-leaf pin_tokens r n))
    (return 0)))
