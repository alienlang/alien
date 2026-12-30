;;; The single-producer, single-consumer audio FIFO: the six C functions of adsp_fifo.h.
;;; They call nothing, so every target links this one object, Windows COFF included. Build with
;;; --allow-fp-simd --verify-ir, plus --hidden except on Windows and --tsan-atomics under ThreadSanitizer.

;; struct adsp_spsc_fifo of adsp_fifo.h (384 B). Each index has a 128-byte block of its own.
(struct-layout SpscFifo
  (buf u64) (cap_frames u32) (chans u32) (mask u32) (wr_idx u32 :align 128) (rd_idx u32 :align 128))

;; Windows has no struct pointers yet, so a FIFO arrives as a pointer to its 32-bit words. View it, or an
;; address that it stores, as the types that the loads and stores below need.
(def- as-u64 ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- copy-ends ((dst i64) (src i64)) -> (values (ptr f32 mut) (ptr f32)) (return (values dst src)))

;; Copy n samples bit for bit between separate buffers, sixteen at a time, then four, then one.
(def- copy-samples ((dst i64) (src i64) (n i64)) -> void
  (let-mv ((to (ptr f32 mut)) (from (ptr f32))) (call-leaf copy-ends dst src)
    (let ((i i64 0))
      (while (<= (+ i 16) n)
        (ptr-put-v128-u8! to i (ptr-load-v128-u8 from i))
        (ptr-put-v128-u8! to (+ i 4) (ptr-load-v128-u8 from (+ i 4)))
        (ptr-put-v128-u8! to (+ i 8) (ptr-load-v128-u8 from (+ i 8)))
        (ptr-put-v128-u8! to (+ i 12) (ptr-load-v128-u8 from (+ i 12)))
        (set! i (+ i 16)))
      (while (<= (+ i 4) n)
        (ptr-put-v128-u8! to i (ptr-load-v128-u8 from i))
        (set! i (+ i 4)))
      (while (< i n)
        (ptr-put-f32! to i (ptr-load-f32 from i))
        (set! i (+ i 1))))))

;; Set up an empty FIFO over cap_frames * chans floats. Returns -1, and changes nothing, for a null
;; pointer, a capacity that isn't a power of two from 2 to 2^31, or a channel count outside 1..32.
(def adsp_fifo_init ((f (ptr u32 mut)) (backing (ptr f32 mut)) (cap_frames u32) (chans u32)) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? f) (ptr-null? backing) (< cap_frames 2) (!= (bit-and cap_frames (- cap_frames 1)) 0)
          (< chans 1) (> chans 32)) (return -1))
  (let-mv ((words (ptr u64 mut)) (_n i64)) (call-leaf as-u64 (ptr-addr f))
    (ptr-put-u64! words (shr (offsetof SpscFifo buf) 3) (ptr-addr backing)))
  (ptr-put-u32! f (shr (offsetof SpscFifo cap_frames) 2) cap_frames)
  (ptr-put-u32! f (shr (offsetof SpscFifo chans) 2) chans)
  (ptr-put-u32! f (shr (offsetof SpscFifo mask) 2) (- cap_frames 1))
  (atomic-store-u32! f (shr (offsetof SpscFifo wr_idx) 2) 0 :relaxed)
  (atomic-store-u32! f (shr (offsetof SpscFifo rd_idx) 2) 0 :relaxed)
  (return 0))

;; Empty the FIFO while neither side uses it.
(def adsp_fifo_reset ((f (ptr u32 mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? f) (return))
  (atomic-store-u32! f (shr (offsetof SpscFifo wr_idx) 2) 0 :release)
  (atomic-store-u32! f (shr (offsetof SpscFifo rd_idx) 2) 0 :release))

;; Frames ready to read. The index of the other side is the acquire load, here and below.
(def adsp_fifo_avail_read ((f (ptr u32))) -> u32
  (attrs (visibility default))
  (if (ptr-null? f) (return 0))
  (let* ((wr i64 (atomic-load-u32 f (shr (offsetof SpscFifo wr_idx) 2) :acquire))
         (rd i64 (atomic-load-u32 f (shr (offsetof SpscFifo rd_idx) 2) :relaxed)))
    (return (bit-and (- wr rd) 4294967295))))

;; Free frames, or 0 when the indices are further apart than the capacity.
(def adsp_fifo_avail_write ((f (ptr u32))) -> u32
  (attrs (visibility default))
  (if (ptr-null? f) (return 0))
  (let* ((wr i64 (atomic-load-u32 f (shr (offsetof SpscFifo wr_idx) 2) :relaxed))
         (rd i64 (atomic-load-u32 f (shr (offsetof SpscFifo rd_idx) 2) :acquire))
         (used i64 (bit-and (- wr rd) 4294967295))
         (cap i64 (ptr-load-u32 f (shr (offsetof SpscFifo cap_frames) 2))))
    (return (if (>= used cap) 0 (- cap used)))))

;; Move up to n frames from the samples at ext into the ring, or out of it to ext. A pop to address 0 drops
;; its frames. The copy splits where the ring wraps, and the release store of the own index follows it.
;; Returns the frames moved, which is 0 for a FIFO without a buffer or with inconsistent fields.
(def- move-frames ((f (ptr u32 mut)) (ext i64) (n i64) (is_pop i64)) -> i64
  (if (or (ptr-null? f) (= n 0)) (return 0))
  (let* ((wr_at i64 (shr (offsetof SpscFifo wr_idx) 2))
         (rd_at i64 (shr (offsetof SpscFifo rd_idx) 2))
         (own_at i64 (if (= is_pop 0) wr_at rd_at)) (peer_at i64 (if (= is_pop 0) rd_at wr_at))
         (own i64 (atomic-load-u32 f own_at :relaxed)) (peer i64 (atomic-load-u32 f peer_at :acquire))
         (cap i64 (ptr-load-u32 f (shr (offsetof SpscFifo cap_frames) 2)))
         (ch i64 (ptr-load-u32 f (shr (offsetof SpscFifo chans) 2)))
         (used i64 (bit-and (if (= is_pop 0) (- own peer) (- peer own)) 4294967295))
         (room i64 (if (= is_pop 0) (- cap used) used)) (take i64 (if (< n room) n room))
         (start i64 (bit-and own (ptr-load-u32 f (shr (offsetof SpscFifo mask) 2)))))
    (if (or (< cap 2) (< ch 1) (> ch 32) (> used cap) (= take 0) (>= start cap)) (return 0))
    (let-mv ((words (ptr u64 mut)) (_n i64)) (call-leaf as-u64 (ptr-addr f))
      (let* ((base i64 (ptr-load-u64 words (shr (offsetof SpscFifo buf) 3)))
             (ring i64 (+ base (shl (* start ch) 2)))
             (first i64 (* (if (< take (- cap start)) take (- cap start)) ch))
             (rest i64 (- (* take ch) first))
             (tail i64 (+ ext (shl first 2))))
        (if (= base 0) (return 0))
        (cond ((= is_pop 0) (call-leaf copy-samples ring ext first) (call-leaf copy-samples base tail rest))
              ((!= ext 0) (call-leaf copy-samples ext ring first) (call-leaf copy-samples tail base rest)))
        (atomic-store-u32! f own_at (bit-and (+ own take) 4294967295) :release)
        (return take)))))

;; Push up to n_frames interleaved frames. Returns the number pushed.
(def adsp_fifo_push ((f (ptr u32 mut)) (src (ptr f32)) (n_frames u32)) -> u32
  (attrs (visibility default))
  (if (ptr-null? src) (return 0))
  (return (call-leaf move-frames f (ptr-addr src) n_frames 0)))

;; Pop up to n_frames interleaved frames, or drop them when dst is null. Returns the number popped.
(def adsp_fifo_pop ((f (ptr u32 mut)) (dst (ptr f32 mut)) (n_frames u32)) -> u32
  (attrs (visibility default))
  (return (call-leaf move-frames f (ptr-addr dst) n_frames 1)))
