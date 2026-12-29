;;; What the CUDA stand-ins of the DW and training engines hand out: handles, device memory and pinned memory.
;;;
;;; Every handle and device address has the top byte 0xb4, as tagged pointers on ARM64 do, or is an ordinary number from
;;; 0x400000000000 on after cu_ordinary. Neither kind is host memory. Host code that follows one crashes, and one that is
;;; read as signed, or loses or gains a bit, is refused. A handle is never handed out twice, so one that is used or
;;; destroyed after its end is refused too. Pinned memory is host memory and keeps its address. A device address
;;; must lie in a live block with all the bytes that a call names. The stand-ins count refusals, and the drivers check
;;; that there was none. The digest covers every call with the numbers of its handles, so two runs that made the same
;;; calls have the same one.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)

;; A live handle and three words that its owner keeps with it. Kind 0 marks a free row. The stand-ins use 1 for a context,
;; 2 a stream, 3 an event, 4 a module, 5 a function, 6 a graph, 7 an executable graph, 8 a cuBLASLt library, 9 a product, 10
;; a matrix layout and 11 a preference.
(struct-layout Row (handle i64) (kind i64) (a i64) (b i64) (c i64))
(static-buf rows 655360 :align 8)
;; A live memory block: its address, kind, size, host memory (0 for a block without any) and number.
(struct-layout Block (addr i64) (kind i64) (size i64) (host i64) (number i64))
(static-buf blocks 40960 :align 8)

(static-i64 busy 0 :atomic)
(static-i64 handles 0)
(static-i64 allocations 0)
(static-i64 refused 0)
(static-i64 digest 0)
;; What every handle starts from, and the next ordinary device address, or 0 for tagged ones.
(static-i64 base 0xb400000000000000)
(static-i64 next_address 0)

;; Gives out ordinary handles and device addresses. The driver calls it before anything else.
(def cu_ordinary () -> i64
  (static-set! base 0x400000000000)
  (static-set! next_address 0x410000000000)
  (return 0))

(def- lock () -> i64
  (while (!= (static-atomic-cas! busy 0 1 :seq-cst) 0) (progn))
  (return 0))
(def- unlock ((v i64)) -> i64
  (static-atomic-store! busy 0 :seq-cst)
  (return v))

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- store ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a)
    (ptr-put-u64! p z v)
    (return 0)))

;; Counts a refusal and returns CUDA_ERROR_INVALID_HANDLE.
(def- refuse () -> i64
  (static-set! refused (+ (static-get refused) 1))
  (return 400))
(def cu_refused () -> i64 (return (static-get refused)))
(def cu_forgive () -> i64 (static-set! refused 0) (return 0))

;; Mixes a word into the digest.
(def- mix ((v i64)) -> i64
  (static-set! digest (* (bit-xor (static-get digest) v) 0x100000001b3))
  (return 0))

;; ---- Handles ----

;; Offset of the row that holds handle h of this kind, or -1.
(def- row_of ((kind i64) (h i64)) -> i64
  (let ((off i64 (* (bit-and (shr h 16) 16383) (sizeof Row))))
    (return (if (and (= (field-get Row handle rows off) h) (= (field-get Row kind rows off) kind)) off -1))))

;; Stores a new handle of this kind at out, or returns CUDA_ERROR_OUT_OF_MEMORY. The first is 0xb400000000010000
;; or 0x400000010000.
(def cu_open ((out i64) (kind i64) (a i64) (b i64) (c i64)) -> i64
  (call-leaf lock)
  (let ((n i64 (+ (static-get handles) 1)) (off i64 0))
    (set! off (* (bit-and n 16383) (sizeof Row)))
    (while (!= (field-get Row kind rows off) 0)
      (if (> (- n (static-get handles)) 16384) (return (call-leaf unlock 2)))
      (set! n (+ n 1))
      (set! off (* (bit-and n 16383) (sizeof Row))))
    (static-set! handles n)
    (field-put! Row handle rows off (+ (static-get base) (shl n 16)))
    (field-put! Row kind rows off kind)
    (field-put! Row a rows off a)
    (field-put! Row b rows off b)
    (field-put! Row c rows off c)
    (call-leaf store out (field-get Row handle rows off))
    (return (call-leaf unlock 0))))

;; Status of a call that needs handle h to be alive.
(def cu_check ((kind i64) (h i64)) -> i64
  (call-leaf lock)
  (call-leaf mix h)
  (return (call-leaf unlock (if (< (call-leaf row_of kind h) 0) (call-leaf refuse) 0))))

;; Ends handle h.
(def cu_close ((kind i64) (h i64)) -> i64
  (call-leaf lock)
  (call-leaf mix (bit-not h))
  (let ((off i64 (call-leaf row_of kind h)))
    (if (< off 0) (return (call-leaf unlock (call-leaf refuse))))
    (field-put! Row kind rows off 0)
    (return (call-leaf unlock 0))))

;; Ends every handle of this kind whose first word is owner: the functions of a module, or what a context owns.
(def cu_close_owned ((kind i64) (owner i64)) -> i64
  (call-leaf lock)
  (let ((off i64 0))
    (while (<= off (- (len rows) (sizeof Row)))
      (if (and (= (field-get Row kind rows off) kind) (= (field-get Row a rows off) owner))
        (field-put! Row kind rows off 0))
      (set! off (+ off (sizeof Row))))
    (return (call-leaf unlock 0))))

;; Word i of handle h, or 0 for a handle that is not alive.
(def cu_word ((kind i64) (h i64) (i i64)) -> i64
  (call-leaf lock)
  (let ((off i64 (call-leaf row_of kind h)))
    (return (call-leaf unlock (cond ((< off 0) 0) ((= i 0) (field-get Row a rows off)) ((= i 1) (field-get Row b rows off))
                                    (else (field-get Row c rows off)))))))

;; ---- Memory: kind 1 is device memory, kind 2 pinned host memory ----

;; Offset of the live block of this kind that has all n bytes from p on, or -1.
(def- block_of ((kind i64) (p i64) (n i64)) -> i64
  (let ((off i64 0))
    (while (<= off (- (len blocks) (sizeof Block)))
      (let ((at i64 (- p (field-get Block addr blocks off))) (size i64 (field-get Block size blocks off)))
        (if (and (= (field-get Block kind blocks off) kind) (u<= at size) (u<= n (- size at))) (return off)))
      (set! off (+ off (sizeof Block))))
    (return -1)))

;; Offset of a free block row, or -1.
(def- free_block () -> i64
  (let ((off i64 0))
    (while (<= off (- (len blocks) (sizeof Block)))
      (if (= (field-get Block kind blocks off) 0) (return off))
      (set! off (+ off (sizeof Block))))
    (return -1)))

;; Address of n new device bytes with the host memory host, or 0 for none. Ordinary blocks are at least 64 KiB apart.
(def- device_address ((n i64) (host i64)) -> i64
  (let ((p i64 (static-get next_address)))
    (if (= p 0)
      (return (if (= host 0) (+ 0xb480000000000000 (shl (static-get allocations) 40)) (+ 0xb400000000000000 host))))
    (static-set! next_address (+ p (shl (+ (shr n 16) 2) 16)))
    (return p)))

;; Stores the address of n new zeroed bytes at out. Without backing, nothing may read or write them.
(def cu_alloc ((out i64) (kind i64) (n i64) (backed i64)) -> i64
  (call-leaf lock)
  (let ((off i64 (call-leaf free_block)) (host i64 (if (= backed 0) 0 (call-leaf c_calloc 1 n))))
    (if (or (< off 0) (and (!= backed 0) (= host 0))) (return (call-leaf unlock 2)))
    (static-set! allocations (+ (static-get allocations) 1))
    (field-put! Block addr blocks off
      (if (= kind 2) host (call-leaf device_address n host)))
    (field-put! Block kind blocks off kind)
    (field-put! Block size blocks off n)
    (field-put! Block host blocks off host)
    (field-put! Block number blocks off (static-get allocations))
    (call-leaf mix n)
    (call-leaf store out (field-get Block addr blocks off))
    (return (call-leaf unlock 0))))

;; Frees the block that starts at p.
(def cu_free ((kind i64) (p i64)) -> i64
  (call-leaf lock)
  (let ((off i64 (call-leaf block_of kind p 0)))
    (while (and (>= off 0) (!= (field-get Block addr blocks off) p)) (set! off -1))
    (if (< off 0) (return (call-leaf unlock (call-leaf refuse))))
    (call-leaf mix (bit-not (field-get Block number blocks off)))
    (field-put! Block kind blocks off 0)
    (call-leaf c_free (field-get Block host blocks off))
    (return (call-leaf unlock 0))))

;; Host memory behind n device bytes at p: 0 for a block without any, and -1 when the span is refused.
(def cu_span ((p i64) (n i64)) -> i64
  (call-leaf lock)
  (let ((off i64 (call-leaf block_of 1 p n)) (at i64 0))
    (if (< off 0) (progn (call-leaf refuse) (return (call-leaf unlock -1))))
    (set! at (- p (field-get Block addr blocks off)))
    (call-leaf mix (+ (shl (field-get Block number blocks off) 40) at))
    (call-leaf mix n)
    (return (call-leaf unlock (if (= (field-get Block host blocks off) 0) 0 (+ (field-get Block host blocks off) at))))))

;; ---- What the drivers look at ----

;; Adds the arguments of a call to the digest.
(def cu_note ((a i64) (b i64) (c i64)) -> i64
  (call-leaf lock)
  (call-leaf mix a)
  (call-leaf mix b)
  (call-leaf mix c)
  (return (call-leaf unlock 0)))

;; The digest of the calls since the last time it was asked for.
(def cu_digest () -> i64
  (let ((v i64 (static-get digest)))
    (static-set! digest 0)
    (return v)))

;; Live blocks of a kind.
(def cu_live_blocks ((kind i64)) -> i64
  (let ((off i64 0) (n i64 0))
    (while (<= off (- (len blocks) (sizeof Block)))
      (if (= (field-get Block kind blocks off) kind) (set! n (+ n 1)))
      (set! off (+ off (sizeof Block))))
    (return n)))

;; Frees the memory and ends the handles that engines left behind on purpose.
(def cu_reclaim () -> i64
  (let ((off i64 0) (host i64 0))
    (while (<= off (- (len blocks) (sizeof Block)))
      (set! host (field-get Block host blocks off))
      (if (!= (field-get Block kind blocks off) 0) (call-leaf c_free host))
      (field-put! Block kind blocks off 0)
      (set! off (+ off (sizeof Block))))
    (set! off 0)
    (while (<= off (- (len rows) (sizeof Row)))
      (field-put! Row kind rows off 0)
      (set! off (+ off (sizeof Row))))
    (return 0)))
