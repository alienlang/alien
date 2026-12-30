;;; Two threads whose ampk_tokenize calls fail together. Every failure must report the whole message, and Helgrind must see
;;; no race. A pthread has no Alien context, so the program is Alien-S. The suite links it with main = mlm_tok_race.
;;; With an argument the threads also store to one shared word, a planted race that Helgrind must report.

(extern-c tokenize ((m c-ptr) (text c-ptr) (n u64) (flags u32) (out c-ptr) (cap i32) (out_n c-ptr) (e c-ptr)) -> i32 "ampk_tokenize")
(extern-c c-calloc ((n u64) (size u64)) -> c-ptr "calloc")
(extern-c c-free ((p c-ptr)) -> void "free")
(extern-c c-strcmp ((a c-ptr) (b (ptr u8))) -> i32 "strcmp")
(extern-c barrier-init ((b c-ptr) (attr c-ptr) (n u32)) -> i32 "pthread_barrier_init")
(extern-c barrier-wait ((b c-ptr)) -> i32 "pthread_barrier_wait")
(extern-c thread-create ((handle c-ptr) (attr c-ptr) (start (c-fn ((side c-ptr)) -> c-ptr)) (side c-ptr)) -> i32 "pthread_create")
(extern-c thread-join ((handle u64) (result c-ptr)) -> i32 "pthread_join")

(const-cstr message "null model or out_n")

;; One thread: the shared barrier, the word of the planted race or 0, its ampk_err, its handle and its good rounds.
(struct-layout Side (gate u64) (shared u64) (code u32) (text u64) (handle u64) (good u64))

(def- word_at ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- same_text ((p c-ptr)) -> i64 (return (c-strcmp p message)))
(def- meet ((gate c-ptr)) -> i64 (return (barrier-wait gate)))
(def- refuse ((e c-ptr)) -> i64 (return (tokenize 0 0 0 0 0 0 0 e)))

;; Fail 500 times, each time together with the other thread.
(def- worker ((arg c-ptr)) -> c-ptr
  (let ((s (ptr Side mut) (ptr-cast arg (ptr Side mut))))
    (let ((i i64 0) (gate i64 (field-get Side gate s)) (shared i64 (field-get Side shared s)))
      (while (< i 500)
        (call-leaf meet gate)
        (let ((rc i64 (call-leaf refuse (+ arg (offsetof Side code)))))
          (if (and (= rc 1) (= (field-get Side code s) 1) (= (call-leaf same_text (field-get Side text s)) 0))
            (field-put! Side good s (+ (field-get Side good s) 1))))
        (field-put! Side code s 0)
        (field-put! Side text s 0)
        (if (!= shared 0)
          (let-mv ((w (ptr u64 mut)) (_w i64)) (call-leaf word_at shared) (ptr-put-u64! w 0 i)))
        (set! i (+ i 1)))))
  (return 0))

;; Start one thread on its side of the block.
(def- start ((side c-ptr) (gate i64) (shared i64)) -> i64
  (let ((s (ptr Side mut) (ptr-cast side (ptr Side mut))))
    (field-put! Side gate s gate)
    (field-put! Side shared s shared))
  (return (call-leaf spawn (+ side (offsetof Side handle)) side)))
(def- spawn ((handle c-ptr) (side c-ptr)) -> i64 (return (thread-create handle 0 (leaf-addr worker) side)))

;; Join a thread and return its good rounds.
(def- finish ((side c-ptr)) -> i64
  (let ((s (ptr Side mut) (ptr-cast side (ptr Side mut))))
    (if (!= (thread-join (field-get Side handle s) 0) 0) (return 0))
    (return (field-get Side good s))))

;; Release the block and return the exit status.
(def- done ((block c-ptr) (status i64)) -> i64 (c-free block) (return status))
(def- open_gate ((block c-ptr)) -> i64 (return (barrier-init block 0 2)))

;; The program: 0 when all 1,000 failures reported the message. The block is a barrier, the planted word and both sides.
(def mlm_tok_race ((argc i32) (argv c-ptr)) -> i32
  (attrs (visibility default))
  (let ((block i64 (c-calloc 1 256)))
    (if (= block 0) (return 2))
    (if (!= (call-leaf open_gate block) 0) (return 2))
    (let ((shared i64 (if (> argc 1) (+ block 64) 0)) (a i64 (+ block 72)) (b i64 (+ block 128)))
      (if (or (!= (call-leaf start a block shared) 0) (!= (call-leaf start b block shared) 0)) (return 2))
      (let ((good i64 (+ (call-leaf finish a) (call-leaf finish b))))
        (return (call-leaf done block (if (= good 1000) 0 1)))))))
