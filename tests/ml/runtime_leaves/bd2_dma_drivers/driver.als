;;; The CUDA functions that the SHM DMA paths call. Each call goes into one FNV-1a hash: its stream, addresses, sizes and kernel arguments.
;;; Host addresses count from the start of the shared mapping. A handle or device address must have exactly the top byte of this run,
;;; which the hash leaves out. A call that breaks a rule is counted and still answered, because the runtime may be on another thread.

(static-i64 hash 1469598103934665603)
(static-i64 calls 0)
(static-i64 refused 0)
(static-i64 top 0)
(static-i64 map 0)
(static-i64 map-size 0)
(static-i64 fail-in -1)
(static-i64 cells 0)

;; Keeps the address of the block of cells that callbacks share.
(def dma_cells_set ((p i64)) -> i64 (static-set! cells p) (return 0))
(def dma_cells () -> i64 (return (static-get cells)))

;; Hashes the 8 bytes of v, low byte first.
(def dma_note ((v i64)) -> i64
  (let ((h i64 (static-get hash)) (i i64 0))
    (while (< i 8)
      (set! h (* (bit-xor h (bit-and (shr v (* i 8)) 255)) 1099511628211))
      (set! i (+ i 1)))
    (static-set! hash h)
    (return 0)))
(def dma_hash () -> i64 (return (static-get hash)))
(def dma_calls () -> i64 (return (static-get calls)))
(def dma_refused () -> i64 (return (static-get refused)))

;; Sets the top byte of handles and device addresses, and the mapping whose host addresses may appear.
(def dma_expect ((top-byte i64) (p i64) (n i64)) -> i64
  (static-set! top top-byte) (static-set! map p) (static-set! map-size n) (return 0))
;; Makes a call fail that the hash picks from the next 37, or none.
(def dma_arm ((on i64)) -> i64
  (static-set! fail-in (if (= on 1) (urem (static-get hash) 37) -1))
  (return 0))

;; Counts a broken rule.
(def- rule ((ok i64)) -> i64
  (if (= ok 0) (static-set! refused (+ (static-get refused) 1)))
  (return 0))
(def- plain ((v i64)) -> i64
  (call-leaf rule (if (= (shr v 56) (static-get top)) 1 0))
  (return (bit-and v 0xffffffffffffff)))
(def- low32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))
;; Place of host address p in the mapping.
(def- place ((p i64)) -> i64
  (let ((at i64 (- p (static-get map))))
    (call-leaf rule (if (u<= at (static-get map-size)) 1 0))
    (return at)))

;; Hashes call number op and returns its status.
(def- call ((op i64) (stream i64) (a i64) (b i64) (n i64)) -> i64
  (call-leaf dma_note op) (call-leaf dma_note (call-leaf plain stream)) (call-leaf dma_note a) (call-leaf dma_note b) (call-leaf dma_note n)
  (static-set! calls (+ (static-get calls) 1))
  (let ((left i64 (static-get fail-in)))
    (if (< left 0) (return 0))
    (static-set! fail-in (- left 1))
    (return (if (= left 0) 700 0))))

(def dma_wait ((s i64) (d i64) (v i64) (flags i64)) -> i64 (return (call-leaf call 0 s (call-leaf plain d) (call-leaf low32 flags) v)))
(def dma_store ((s i64) (d i64) (v i64) (flags i64)) -> i64 (return (call-leaf call 1 s (call-leaf plain d) (call-leaf low32 flags) v)))
(def dma_to_host ((h i64) (d i64) (n i64) (s i64)) -> i64 (return (call-leaf call 2 s (call-leaf plain d) (call-leaf place h) n)))
(def dma_to_device ((d i64) (h i64) (n i64) (s i64)) -> i64 (return (call-leaf call 3 s (call-leaf plain d) (call-leaf place h) n)))
(def dma_copy ((to i64) (from i64) (n i64) (s i64)) -> i64 (return (call-leaf call 4 s (call-leaf plain to) (call-leaf plain from) n)))
(def dma_record ((e i64) (s i64)) -> i64 (return (call-leaf call 6 s (call-leaf plain e) 0 0)))
(def dma_wait_event ((s i64) (e i64) (flags i64)) -> i64 (return (call-leaf call 7 s (call-leaf plain e) (call-leaf low32 flags) 0)))

;; Parameters of the 12 kernels in rows of 18: p is a device address, z one that may be null, and 8 and 4 are the bytes of a number.
(const-bytes kinds "pp4448............pp44..............pp4448............pp44..............zzzzzzzzp8444pp44.zzzzzzzzp8444pp44.pp8p..............ppppp88448........ppppp88444448.....ppppp88444448.....pzppppp884448.....pppp884z4.........")
(def- words ((p i64)) -> (values (ptr u64) i64) (return (values p 0)))
(def- halves ((p i64)) -> (values (ptr u32) i64) (return (values p 0)))
(def- word-at ((p i64)) -> i64 (let-mv ((a (ptr u64)) (z i64)) (call-leaf words p) (return (ptr-load-u64 a z))))
(def- half-at ((p i64)) -> i64 (let-mv ((a (ptr u32)) (z i64)) (call-leaf halves p) (return (ptr-load-u32 a z))))
;; Value of the parameter of this kind at host address p, without its tag.
(def- parameter ((kind i64) (p i64)) -> i64
  (if (= kind 52) (return (call-leaf half-at p)))
  (let ((v i64 (call-leaf word-at p)))
    (if (= kind 56) (return v))
    (if (and (= kind 122) (= v 0)) (return 0))
    (call-leaf rule (if (= v 0) 0 1))
    (return (call-leaf plain v))))
;; params has the host address of each parameter. All kernels run on a line of blocks.
(def dma_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (params (ptr u64)) (extra i64)) -> i64
  (let ((id i64 (- (call-leaf plain f) 1)) (i i64 0) (kind i64 0))
    (call-leaf rule (if (and (= (call-leaf low32 gy) 1) (= (call-leaf low32 gz) 1) (= (call-leaf low32 by) 1) (= (call-leaf low32 bz) 1)
                             (= (call-leaf low32 shared) 0) (= extra 0)) 1 0))
    (if (or (< id 0) (>= id 12)) (progn (call-leaf rule 0) (return 400)))
    (while (< i 18)
      (set! kind (at kinds (+ (* id 18) i)))
      (if (= kind 46) (break))
      (call-leaf dma_note (call-leaf parameter kind (ptr-load-u64 params i)))
      (set! i (+ i 1)))
    (return (call-leaf call 5 s id (call-leaf low32 gx) (call-leaf low32 bx)))))

;; Hashes the answer to a request, and the error code of 64 bytes when it is no. The code must end, and is empty afterwards.
(def dma_answer ((yes i64) (code (slice u8 mut))) -> i64
  (let ((i i64 0))
    (call-leaf dma_note yes)
    (while (and (< i (len code)) (!= (at code i) 0))
      (if (= yes 0) (call-leaf dma_note (at code i)))
      (set! i (+ i 1)))
    (call-leaf rule (if (< i (len code)) 1 0))
    (put! code 0 0)
    (return 0)))

;; ---- Memory of the reducer threads ----

;; Fills n floats with multiples of 1/64 up to 1000/64 from a 64-bit xorshift generator.
(def dma_fill ((p (ptr f32 mut)) (n i64) (x i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (set! x (bit-xor x (shl x 13)))
      (set! x (bit-xor x (shr x 7)))
      (set! x (bit-xor x (shl x 17)))
      (ptr-put-f32! p i (f32/ (i64->f32 (- (urem x 2001) 1000)) 64.0))
      (set! i (+ i 1)))
    (return 0)))
;; Clears bit 14 of every second bfloat16 from number i on, so that each half of a float is a small number too.
(def dma_soften ((p (ptr u16 mut)) (i i64) (n i64)) -> i64
  (while (< i n)
    (if (= (bit-and i 1) 1) (ptr-put-u16! p i (bit-and (ptr-load-u16 p i) 0xbfff)))
    (set! i (+ i 1)))
  (return 0))
;; Hashes n words.
(def dma_note_words ((p (ptr u64)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (call-leaf dma_note (ptr-load-u64 p i))
      (set! i (+ i 1)))
    (return 0)))
;; A word that another thread stored with release order.
(def dma_acquire ((p (ptr u64))) -> i64 (return (atomic-load-acq-u64 p 0)))
