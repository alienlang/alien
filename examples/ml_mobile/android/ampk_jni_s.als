;;; examples/ml_mobile/android/ampk_jni_s.als -- Diagnostics that the Android JNI bridge (ampk_jni.c) raises itself.
;;; Freestanding and hidden. Link it with the bridge and ext/ml_mobile/ampk_jni_s.als, never into libampk.a.

;; Every distinct diagnostic, each closed by a newline. The leading newline is the empty text.
(const-bytes AMPK_JNI_TEXTS "
invalid tokenize args
tokenize requires aligned direct ByteBuffers with sufficient capacity
invalid prefill args
prefill requires 4-byte aligned direct ByteBuffer of >= 4*count bytes
null dst ByteBuffer
copyLogits requires 4-byte aligned direct ByteBuffer
logits unavailable
copyLogits dst ByteBuffer too small
dst must be a direct ByteBuffer
tokenBytes failed or dst too small
null rgb or dst ByteBuffer
imageEmbed requires direct ByteBuffers (4-byte aligned dst)
imageEmbed failed
imageEmbed dst ByteBuffer too small
null pcm or out_prob ByteBuffer
vadStep requires 4-byte aligned direct ByteBuffers (pcm >= 2048 B, out >= 4 B)
vadStep failed
invalid sampling arguments
invalid audioEncode args
audioEncode requires 4-byte aligned direct ByteBuffer of >= 4*n_samples bytes
audioEncode failed
vadReset failed
invalid openPath arguments
openPath requires direct UTF-8 ByteBuffer without embedded NUL
ampk_open_path failed
JNI handle table full
invalid handle
stale or busy handle
")

;; Offset of each line of AMPK_JNI_TEXTS, and its end. A failing call indexes this instead of searching the text.
(const-table AMPK_JNI_LINES (array u16 30)
  (0 1 23 93 114 184 204 257 276 312 344 379 406 466 484 520 552 631 646 673 698 776 795 811 838 901 923 945 960 981))

;; Line of each diagnostic, 0 where the bridge has none. Rows follow the operations of the enum in ampk_jni.c. Columns are
;; its causes: bad argument, unsuitable buffer, runtime failure without a message, no result, and destination or table full.
;; OPEN=11 and HANDLE=12, with five causes, are named and statically pinned in ampk_jni.c and mirrored by the native
;; leaf. Open uses ARGUMENT/BUFFER/FAILED/FULL; handle uses ARGUMENT (invalid) and BUFFER (stale or busy).
(const-table AMPK_JNI_ROWS (array u8 65)
  (1 2 0 0 0 ; tokenize
   3 4 0 0 0 ; prefill
   5 6 0 7 8 ; logits
   5 9 10 0 10 ; token bytes
   11 12 13 14 14 ; image
   15 16 17 0 0 ; VAD
   18 0 0 0 0 ; sample and decode
   19 20 21 0 0 ; audio
   0 0 22 0 0 ; VAD reset
   0 0 0 0 0 ; append
   0 0 0 0 0 ; reset
   23 24 25 0 26 ; open
   27 28 0 0 0 ; handle
   ))

;; Write the diagnostic at index text of AMPK_JNI_ROWS to err, always NUL-terminated and empty when there is none. Returns
;; its length.
(def ampk_jni_text ((err (slice u8 mut)) (text i64)) -> i64
  (if (or (slice-null? err) (<= (len err) 0)) (return 0))
  (put! err 0 0)
  (if (u>= text 65) (return 0))
  (let ((line i64 (table-ref AMPK_JNI_ROWS text)) (from i64 0) (size i64 0))
    (if (= line 0) (return 0))
    (set! from (table-ref AMPK_JNI_LINES line))
    (set! size (- (- (table-ref AMPK_JNI_LINES (+ line 1)) from) 1))
    (if (>= size (len err)) (set! size (- (len err) 1)))
    (slice-memcpy! err 0 AMPK_JNI_TEXTS from size)
    (put! err size 0)
    (return size)))

;; Bound the runtime's NUL-terminated message, which may be absent, and always terminate the copy. Returns its length.
(def ampk_jni_error ((dst (slice u8 mut)) (msg (ptr u8))) -> i64
  (if (or (slice-null? dst) (<= (len dst) 0)) (return 0))
  (let ((i i64 0))
    (if (not (ptr-null? msg))
      (while (and (>= i 0) (< i (- (len dst) 1)))
        (let ((c i64 (ptr-load-u8 msg i)))
          (if (= c 0) (break))
          (put! dst i c))
        (set! i (+ i 1))))
    (if (and (>= i 0) (< i (len dst))) (put! dst i 0))
    (return i)))

;; Replace the thread's diagnostic. A negative text clears it. Otherwise the runtime's message wins over the bridge's.
(def ampk_jni_report ((err (slice u8 mut)) (text i64) (msg (ptr u8))) -> i64
  (if (or (< text 0) (ptr-null? msg)) (return (call-leaf ampk_jni_text err text)))
  (return (call-leaf ampk_jni_error err msg)))
