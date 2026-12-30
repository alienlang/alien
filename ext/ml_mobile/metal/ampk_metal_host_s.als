;;; The Metal backend of an Apple app: its entry points, and every call of Metal, Foundation and the runtime that the
;;; bridge in ampk_metal_s.als names. The bridge picks each operation, judges its result and owns the handles. This module
;;; only turns an operation into calls, so it holds no policy.
;;;
;;; The loop in run makes the calls: until ampk_metal_step returns 0, it calls the function in fn with the words w and passes
;;; the result back. A message is a call of objc_msgSend with the receiver and selector first. Every argument here is an
;;; integer or a pointer. An MTLSize has 24 bytes, so the arm64 ABI passes it as the address of a copy.
;;;
;;; build-host in lib/devtools/ml_mobile_metal.aln puts the table apple-platform in front: the platform number of macOS or
;;; iOS, and its first version that can turn off MSL contraction.

(extern-data msg-send "objc_msgSend")
(extern-data sel-register "sel_registerName")
(extern-data get-class "objc_getClass")
(extern-data release "objc_release")
(extern-data pool-push "objc_autoreleasePoolPush")
(extern-data pool-pop "objc_autoreleasePoolPop")
(extern-data default-device "MTLCreateSystemDefaultDevice")
(extern-data os-at-least "__isPlatformVersionAtLeast")
(extern-data c-calloc "calloc")
(extern-data c-free "free")
(extern-data footprint "ampk_apple_phys_footprint")
(extern-data fenv-enter "ampk_fenv_enter")
(extern-data fenv-leave "ampk_fenv_leave")
(extern-data hash-init "ampk_xxh64_init")
(extern-data hash-update "ampk_xxh64_update")
(extern-data hash-final "ampk_xxh64_final")
(extern-data open-lock "ampk_metal_open_lock")
(extern-data open-unlock "ampk_metal_open_unlock")
(extern-data plan-eligible "ampk_metal_plan_eligible")
(extern-data entry-valid "ampk_metal_qual_entry_valid")
(extern-data fill-stats "ampk_metal_fill_stats")
(extern-data hook-skip-hash "ampk_metal_test_skip_msl_hash")
(extern-data hook-device "ampk_metal_test_get_live_device_mock")
(extern-data hook-max-buf "ampk_metal_test_get_max_buf_hook")
(extern-data hook-has-footprint "ampk_metal_test_has_footprint_hook")
(extern-data hook-footprint "ampk_metal_test_measure_footprint")
(extern-data hook-create "ampk_metal_test_notify_create")
(extern-data hook-cmd-err "ampk_metal_test_consume_cmd_err")
(extern-data msl-copy "ampk_metal_msl_copy")
(extern-data bridge-next "ampk_mtl_bridge_next")
(extern-data pipe-name "ampk_mtl_pipe_name")
(extern-data match "ampk_mtl_match")
(extern-data check-bufs "ampk_mtl_init_check_bufs")
(extern-data qual-next "ampk_mtl_qual_next")
(extern-data over-limit "ampk_mtl_e3_fp_over_limit")
(extern-data meta-close "ampk_mtl_close")

;; One name or message on each line: selectors 0 to 29, classes 30 and 31, the tag of the compile options that operation 9
;; sets, then the message of a missing argument and the messages of ampk_mtl_init_status from line 34 on.
(const-cstr lines "setComputePipelineState:
setBuffer:offset:atIndex:
setBytes:length:atIndex:
dispatchThreadgroups:threadsPerThreadgroup:
supportsFamily:
name
UTF8String
maxBufferLength
alloc
init
initWithBytes:length:encoding:
setMathMode:
setMathFloatingPointFunctions:
newLibraryWithSource:options:error:
newCommandQueue
stringWithUTF8String:
newFunctionWithName:
newComputePipelineStateWithFunction:error:
threadExecutionWidth
maxTotalThreadsPerThreadgroup
newBufferWithBytesNoCopy:length:options:deallocator:
newBufferWithLength:options:
contents
commandBuffer
computeCommandEncoder
endEncoding
commit
waitUntilCompleted
status
error
NSString
MTLCompileOptions
safe-precise-nocontract
invalid Metal init arguments
Metal initialization failed
Metal init footprint query failed
Metal init footprint exceeded allowance
Metal context allocation failed
invalid Metal qualification profile or binding
OS lacks MSL FP contraction control
Metal MSL runtime hash or compile options tag mismatch
plan outside Metal eligibility or envelope")

;; Callers and the Objective-C runtime keep the address of a string, which Alien-S has only for mutable statics. The first
;; open copies the lines to text, each with its own NUL, and looks up the selectors and classes, all under the open lock.
;; Only a model that is open has commands, so those read finished tables.
(static-buf text 1280)
(static-buf names 256)
(static-i64 ready 0)
(static-data addrs (array u64 1) ((static-addr text)) :ro)

;; The record of one entry. The run record of the bridge follows it, and an open adds its HostWork.
;;   fn is the function to call with the words w, then the case that reads its result, and in the end fn is the result.
;;   save is the result of an operation once its last call returned, and x and y hold values between its calls.
;;   word is a result that C writes through a pointer, and pool the autorelease pool.
;;   kind is 0 for an open, 1 for a command and 2 for a close, and err the ampk_err of an open.
;;   grid holds the two MTLSize of a dispatch, and kernel the name of a function.
(struct-layout HostCall
  (fn u64) (w (array u64 15)) (then u64) (save u64) (x u64) (y u64) (word u64) (pool u64) (kind u64) (err u64)
  (grid (array u64 6)) (kernel (array u8 32)))

;; MetalRun of ampk_metal_s.als, at 272 in the record, and MetalPacket. mlm_abi_check.aln compares every field.
(struct-layout HostRun
  (pc u64) (a u64) (b u64) (c u64) (d u64) (got u64) (got2 u64)
  (model u64) (host u64) (qe u64) (shader u64) (shader_len u64) (packet u64) (made u64)
  (valid u64) (plan u64) (contract u64) (hash_ok u64) (pos u64) (rows u64) (flags u64) (token u64)
  (reason u64) (created u64) (state (array u64 14)))
(struct-layout HostPacket (args (array u64 18)) (pipe u32) (gx u32) (gy u32) (tx u32) (weights u32) (aux u32))

;; What an open needs, at 576 in the record: the state of ampk_mtl_qual_next, which writes a packet first, its CPU rows,
;; the FP environment, the hash state and the shader.
(struct-layout HostWork
  (state (array u8 448)) (x (array u32 256)) (row (array u32 32)) (env (array u64 2)) (hash (array u64 10))
  (shader (array u8 19986)))

;; The fields of ampk_model and ampk_metal_qual_entry that this module reads.
(struct-layout HostModel
  (head (array u64 4)) (slab u64) (slab_len u64) (rest (array u64 451)) (ctx u64) (active u64) (stats (array u64 13))
  (calls (array u64 2)))
(struct-layout HostEntry (head (array u64 3)) (hash u64) (tag u64) (rest (array u64 4)) (env (array u64 6)))

;; Turn addresses from C into pointers, and read or write the word at one.
(def- as-words ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- as-ints ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- peek ((addr i64)) -> i64
  (let ((v (slice u8) (slice-from-addr addr 8))) (return (load-u64 v 0))))

;; The value of a C int, whose upper 32 bits are undefined in a register.
(def- as-int ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; The address of line i in text.
(def- line ((i i64)) -> i64
  (let ((at i64 0))
    (while (and (> i 0) (>= at 0) (< at (len lines)))
      (if (= (at lines at) 10) (set! i (- i 1)))
      (set! at (+ at 1)))
    (return (+ (table-ref addrs 0) at))))

;; Store a code and the message on line i through e, unless it is absent.
(def- say ((e i64) (code i64) (i i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf as-words e)
    (if (ptr-null? p) (return 0))
    (ptr-put-u64! p 0 code)
    (ptr-put-u64! p 1 (call-leaf line i)))
  (return 0))

;; Set the first four words of the next call, or the arguments of the next message, which has two words before them.
(def- words ((s (slice u8 mut)) (at i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (slice-sub w s at 32)
  (put-u64! w 0 a) (put-u64! w 8 b) (put-u64! w 16 c) (put-u64! w 24 d)
  (return 0))

;; Make fn the next call, whose result case then reads.
(def- call ((s (slice u8 mut)) (then i64) (fn i64)) -> i64
  (slice-sub h s 0 (sizeof HostCall))
  (field-put! HostCall then h 0 then)
  (field-put! HostCall fn h 0 fn)
  (return 0))

;; The same for a call with one word, and for a message with the selector on line sel.
(def- call1 ((s (slice u8 mut)) (then i64) (fn i64) (a i64)) -> i64
  (put-u64! s 8 a)
  (return (call-leaf call s then fn)))
(def- send ((s (slice u8 mut)) (then i64) (to i64) (sel i64)) -> i64
  (put-u64! s 16 (load-u64 names (shl (bit-and sel 31) 3)))
  (return (call-leaf call1 s then (extern-addr msg-send) to)))

;; Look up the selector or class on line i.
(def- look-up ((s (slice u8 mut)) (i i64)) -> i64
  (return (call-leaf call1 s 2 (if (< i 30) (extern-addr sel-register) (extern-addr get-class)) (call-leaf line i))))

;; Ask whether this is macOS or iOS version major or later. It never allocates.
(def- os-version ((s (slice u8 mut)) (then i64) (major i64)) -> i64
  (call-leaf words s 8 (table-ref apple-platform 0) major 0 0)
  (return (call-leaf call s then (extern-addr os-at-least))))

;; Cases 0 to 12 lock an open, fill the tables, unpack and hash the shader and collect what the bridge decides on. A
;; command starts at 13 and a close at 15, which opens an autorelease pool. Whether the OS can turn off MSL contraction
;; is asked before the first footprint.
(def- begin ((s (slice u8 mut)) (then i64) (rc i64)) -> i64
  (slice-sub r s (sizeof HostCall) (sizeof HostRun))
  (let ((qe i64 (field-get HostRun qe r 0)) (x i64 (field-get HostCall x s 0)) (word i64 (+ (slice-addr s) (offsetof HostCall word)))
        (work i64 (field-get HostRun packet r 0)) (set i64 (if (= (bit-and rc 4294967295) 0) 0 1)))
    (cond
      ((= then 0)
       (set! work (+ (slice-addr s) (+ (sizeof HostCall) (sizeof HostRun))))
       (field-put! HostRun packet r 0 work)
       (field-put! HostRun shader r 0 (+ work (offsetof HostWork shader)))
       (return (call-leaf call s 1 (extern-addr open-lock))))
      ((= then 1)
       (field-put! HostCall then s 0 3)
       (if (!= (static-get ready) 0) (return 0))
       (let ((i i64 0))
         (while (< i (len lines))
           (put! text i (if (= (at lines i) 10) 0 (at lines i)))
           (set! i (+ i 1))))
       (return (call-leaf look-up s 0)))
      ((= then 2)
       (put-u64! names (shl (bit-and x 31) 3) rc)
       (field-put! HostCall x s 0 (+ x 1))
       (if (< x 31) (return (call-leaf look-up s (+ x 1))))
       (static-set! ready 1)
       (field-put! HostCall then s 0 3))
      ((= then 3)
       (let-mv ((made (ptr u32 mut)) (_z i64)) (call-leaf as-ints (field-get HostRun made r 0))
         (if (not (ptr-null? made)) (ptr-put-u32! made 0 0)))
       (if (or (= qe 0) (= (field-get HostRun model r 0) 0))
         (progn
           (field-put! HostCall save s 0 1)
           (call-leaf say (field-get HostCall err s 0) 1 33)
           (return (call-leaf call s 64 (extern-addr open-unlock)))))
       (call-leaf words s 8 (field-get HostRun shader r 0) 19986 0 0)
       (return (call-leaf call s 4 (extern-addr msl-copy))))
      ((= then 4)
       (field-put! HostRun shader_len r 0 rc)
       (return (call-leaf call1 s 5 (extern-addr hash-init) (+ work (offsetof HostWork hash)))))
      ((= then 5)
       (call-leaf words s 8 (+ work (offsetof HostWork hash)) (field-get HostRun shader r 0) (field-get HostRun shader_len r 0) 0)
       (return (call-leaf call s 6 (extern-addr hash-update))))
      ((= then 6)
       (field-put! HostCall word s 0 0)
       (call-leaf words s 8 (field-get HostRun model r 0) (+ qe (offsetof HostEntry env)) 0 word)
       (return (call-leaf call s 7 (extern-addr plan-eligible))))
      ((= then 7)
       (field-put! HostRun plan r 0 (bit-and (field-get HostCall word s 0) 4294967295))
       (return (call-leaf call1 s 8 (extern-addr entry-valid) qe)))
      ((= then 8)
       (field-put! HostRun valid r 0 set)
       (return (call-leaf os-version s 9 (table-ref apple-platform 1))))
      ((= then 9)
       (field-put! HostRun contract r 0 set)
       (return (call-leaf call s 10 (extern-addr hook-skip-hash))))
      ((= then 10)
       (field-put! HostRun hash_ok r 0 set)
       (field-put! HostCall then s 0 15)
       (if (= set 0) (return (call-leaf call1 s 11 (extern-addr hash-final) (+ work (offsetof HostWork hash))))))
      ((= then 11)
       (field-put! HostCall then s 0 15)
       (let ((entry (slice u8) (slice-from-addr qe (sizeof HostEntry))))
         (if (!= rc (field-get HostEntry hash entry 0)) (return 0))
         (call-leaf words s 8 (field-get HostEntry tag entry 0) (call-leaf line 32) 0 0))
       (return (call-leaf call s 12 (extern-addr match))))
      ((= then 12)
       (field-put! HostRun hash_ok r 0 set)
       (field-put! HostCall then s 0 15))
      ;; x is the test error of the command, which AMPK_MTL_CMD_FAULT (8) reports.
      ((= then 13) (return (call-leaf call1 s 14 (extern-addr hook-cmd-err) x)))
      ((= then 14)
       (field-put! HostRun flags r 0 (bit-or (field-get HostRun flags r 0) (shl set 3)))
       (field-put! HostCall then s 0 15))
      (else (return (call-leaf call s 16 (extern-addr pool-push))))))
  (return 0))

;; Ask the bridge for its next operation, with the result of the last one.
(def- ask ((s (slice u8 mut))) -> i64
  (slice-sub r s (sizeof HostCall) (sizeof HostRun))
  (let ((m (slice u8) (slice-from-addr (field-get HostRun model r 0) (sizeof HostModel))))
    (let ((host i64 (field-get HostRun host r 0)))
      (call-leaf words s 8 (+ (slice-addr s) (sizeof HostCall)) (sizeof HostRun) host (if (= host 0) 0 1288)))
    (call-leaf words s 40 (field-get HostModel slab m 0) (field-get HostModel slab_len m 0) (field-get HostCall save s 0) 0))
  (return (call-leaf call s 18 (extern-addr bridge-next))))

;; Start operation op of ampk_metal_s.als, which lists its words a to d. Case 19 takes the result of a call as that of the
;; operation, 20 takes a C int, and 21 has none.
(def- act ((s (slice u8 mut)) (op i64)) -> i64
  (slice-sub r s (sizeof HostCall) (sizeof HostRun))
  (let ((a i64 (field-get HostRun a r 0)) (b i64 (field-get HostRun b r 0)) (c i64 (field-get HostRun c r 0))
        (d i64 (field-get HostRun d r 0)) (work i64 (field-get HostRun packet r 0)) (at i64 (slice-addr s)))
    (field-put! HostCall save s 0 0)
    (cond
      ((<= op 1) (return (call-leaf call1 s (if (= op 0) 62 15) (extern-addr pool-pop) (field-get HostCall pool s 0))))
      ((= op 2) (return (call-leaf call s 22 (extern-addr hook-has-footprint))))
      ((= op 3) (return (call-leaf call s 21 (extern-addr hook-create))))
      ((= op 4) (return (call-leaf call s 19 (extern-addr default-device))))
      ((= op 5)
       (field-put! HostCall word s 0 1008)
       (field-put! HostCall y s 0 0)
       (call-leaf words s 8 (+ at (offsetof HostCall word)) (+ at (offsetof HostCall y)) 0 0)
       (return (call-leaf call s 23 (extern-addr hook-device))))
      ((= op 6)
       (call-leaf words s 8 a b 0 0)
       (return (call-leaf call s 19 (extern-addr match))))
      ((= op 7) (return (call-leaf send s 28 a 7)))
      ((= op 8)
       (call-leaf words s 8 a b 0 0)
       (call-leaf words s 40 c d 0 0)
       (return (call-leaf call s 19 (extern-addr check-bufs))))
      ((= op 9) (return (call-leaf send s 30 (load-u64 names 240) 8)))
      ((= op 10)
       (call-leaf words s 8 1 a 0 0)
       (return (call-leaf call s 19 (extern-addr c-calloc))))
      ((= op 11) (return (call-leaf send s 19 a 14)))
      ((= op 12)
       (call-leaf words s 8 (+ at (offsetof HostCall kernel)) 32 c 0)
       (return (call-leaf call s 39 (extern-addr pipe-name))))
      ;; MTLResourceStorageModeShared is 0, and so is the absent deallocator.
      ((= op 13)
       (call-leaf words s 24 b c 0 0)
       (return (call-leaf send s 19 a 20)))
      ((= op 14)
       (call-leaf words s 24 b 0 0 0)
       (return (call-leaf send s 46 a 21)))
      ((= op 15)
       (return (call-leaf call1 s 21 (if (= a 0) (extern-addr fenv-leave) (extern-addr fenv-enter)) (+ work (offsetof HostWork env)))))
      ((= op 16)
       (call-leaf words s 8 (field-get HostRun qe r 0) (sizeof HostEntry) (field-at HostRun state r 0 0) 32768)
       (call-leaf words s 40 (field-at HostRun state r 0 1) 2048 (field-at HostRun state r 0 2) 256)
       (call-leaf words s 72 (+ work (offsetof HostWork x)) 256 (+ work (offsetof HostWork row)) 32)
       (call-leaf words s 96 32 work (offsetof HostWork x) a)
       (return (call-leaf call s 19 (extern-addr qual-next))))
      ((= op 17) (return (call-leaf send s 48 a 23)))
      ((= op 18)
       (let ((p (slice u8) (slice-from-addr d (sizeof HostPacket))))
         (call-leaf words s 24 (call-leaf peek (+ a (shl (field-get HostPacket pipe p 0) 3))) 0 0 0))
       (return (call-leaf send s 51 b 0)))
      ((= op 19) (return (call-leaf send s 55 a 25)))
      ((= op 20)
       (call-leaf words s 8 a b c d)
       (return (call-leaf call s 19 (extern-addr over-limit))))
      (else
       (field-put! HostCall x s 0 b)
       (field-put! HostCall then s 0 60))))
  (return 0))

;; The footprint (22), the family and name of a device or the test device (23 to 27), its longest buffer (28 and 29) and
;; the shader library (30 to 37). Case 17 goes on with the result in save.
(def- settle-open ((s (slice u8 mut)) (then i64) (rc i64)) -> i64
  (slice-sub r s (sizeof HostCall) (sizeof HostRun))
  (let ((dev i64 (field-get HostRun a r 0)) (x i64 (field-get HostCall x s 0)) (y i64 (field-get HostCall y s 0))
        (no i64 (if (= (bit-and rc 4294967295) 0) 1 0)))
    (field-put! HostCall then s 0 17)
    (cond
      ((= then 22)
       (call-leaf words s 8 dev 0 0 0)
       (return (call-leaf call s 20 (if (= no 0) (extern-addr hook-footprint) (extern-addr footprint)))))
      ((= then 23)
       (if (= no 0)
         (progn
           (field-put! HostRun got r 0 y)
           (field-put! HostCall save s 0 (bit-and (field-get HostCall word s 0) 4294967295))
           (return 0)))
       (return (call-leaf os-version s 24 26)))
      ;; Try MTLGPUFamilyApple10, which OS 26 added, or 9, and then each older family down to 1. The contraction check
      ;; admits no OS that lacks family 9. An Objective-C BOOL is one byte.
      ((<= then 25)
       (set! x (if (= then 24) (- 1010 no) (- x 1)))
       (if (or (= then 24) (and (= (bit-and rc 255) 0) (>= x 1001)))
         (progn
           (field-put! HostCall x s 0 x)
           (put-u64! s 24 x)
           (return (call-leaf send s 25 dev 4))))
       (if (= (bit-and rc 255) 0) (field-put! HostCall x s 0 x))
       (return (call-leaf send s 26 dev 5)))
      ((= then 26) (return (call-leaf send s 27 rc 6)))
      ((or (= then 27) (= then 29))
       (field-put! HostRun got r 0 rc)
       (field-put! HostCall save s 0 x))
      ((= then 28)
       (field-put! HostCall x s 0 rc)
       (return (call-leaf call s 29 (extern-addr hook-max-buf))))
      ;; x is the source as an NSString of NSUTF8StringEncoding (4), and y the options: MTLMathModeSafe (0) and
      ;; MTLMathFloatingPointFunctionsPrecise (1).
      ((= then 30)
       (call-leaf words s 24 (field-get HostRun b r 0) (field-get HostRun c r 0) 4 0)
       (return (call-leaf send s 31 rc 10)))
      ((= then 31)
       (field-put! HostCall x s 0 rc)
       (return (call-leaf send s 32 (load-u64 names 248) 8)))
      ((= then 32) (return (call-leaf send s 33 rc 9)))
      ((= then 33)
       (field-put! HostCall y s 0 rc)
       (put-u64! s 24 0)
       (return (call-leaf send s 34 rc 11)))
      ((= then 34)
       (put-u64! s 24 1)
       (return (call-leaf send s 35 y 12)))
      ((= then 35)
       (call-leaf words s 24 x y 0 0)
       (if (and (!= x 0) (!= y 0)) (return (call-leaf send s 36 dev 13)))
       (return (call-leaf call1 s 37 (extern-addr release) y)))
      ((= then 36)
       (field-put! HostCall save s 0 rc)
       (return (call-leaf call1 s 37 (extern-addr release) y)))
      (else (return (call-leaf call1 s 17 (extern-addr release) x)))))
  (return 0))

;; A pipeline (39 to 45), a buffer (46 and 47), an encoder with the slab bound three times (48 to 50), a dispatch (51 to
;; 54) and the end of a command (55 to 59).
(def- settle-gpu ((s (slice u8 mut)) (then i64) (rc i64)) -> i64
  (slice-sub r s (sizeof HostCall) (sizeof HostRun))
  (let ((a i64 (field-get HostRun a r 0)) (b i64 (field-get HostRun b r 0)) (c i64 (field-get HostRun c r 0))
        (d i64 (field-get HostRun d r 0)) (x i64 (field-get HostCall x s 0)) (save i64 (field-get HostCall save s 0)) (at i64 (slice-addr s)))
    (field-put! HostCall then s 0 17)
    (cond
      ((= then 39)
       (put-u64! s 24 (+ at (offsetof HostCall kernel)))
       (return (call-leaf send s 40 (load-u64 names 240) 15)))
      ((= then 40)
       (put-u64! s 24 rc)
       (return (call-leaf send s 41 b 16)))
      ((= then 41)
       (field-put! HostCall x s 0 rc)
       (if (= rc 0) (return 0))
       (call-leaf words s 24 rc 0 0 0)
       (return (call-leaf send s 42 a 17)))
      ((= then 42)
       (field-put! HostCall save s 0 rc)
       (return (call-leaf call1 s 43 (extern-addr release) x)))
      ((= then 43) (return (call-leaf send s 44 save 18)))
      ((= then 44)
       (field-put! HostRun got r 0 rc)
       (return (call-leaf send s 45 save 19)))
      ((= then 45) (field-put! HostRun got2 r 0 rc))
      ((= then 46)
       (field-put! HostCall save s 0 rc)
       (return (call-leaf send s 47 rc 22)))
      ((= then 47) (field-put! HostRun got r 0 rc))
      ((= then 48)
       (field-put! HostRun got r 0 rc)
       (return (call-leaf send s 49 rc 24)))
      ((<= then 50)
       (set! x (if (= then 49) 0 (+ x 1)))
       (field-put! HostCall x s 0 x)
       (if (= then 49)
         (progn
           (set! save rc)
           (field-put! HostCall save s 0 rc)))
       (call-leaf words s 24 b 0 x 0)
       (if (< x 3) (return (call-leaf send s 50 save 1))))
      ((<= then 54)
       (let ((p (slice u8) (slice-from-addr d (sizeof HostPacket))))
         (let ((span i64 (if (= then 51) (field-get HostPacket weights p 0) (field-get HostPacket aux p 0))))
           (cond
             ;; The weight span is buffer 1 and the auxiliary one buffer 2. 4294967295 stands for none.
             ((<= then 52)
              (field-put! HostCall then s 0 (+ then 1))
              (if (= span 4294967295) (return 0))
              (call-leaf words s 24 (call-leaf peek (+ c (shl span 3))) 0 (- then 50) 0)
              (return (call-leaf send s (+ then 1) b 1)))
             ((= then 53)
              (call-leaf words s 24 d 144 3 0)
              (return (call-leaf send s 54 b 2))))
           (call-leaf words s (offsetof HostCall grid) (field-get HostPacket gx p 0) (field-get HostPacket gy p 0) 1
             (field-get HostPacket tx p 0))
           (field-at-put! HostCall grid s 0 4 1)
           (field-at-put! HostCall grid s 0 5 1)))
       (call-leaf words s 24 (+ at (offsetof HostCall grid)) (+ at (+ (offsetof HostCall grid) 24)) 0 0)
       (return (call-leaf send s 21 b 3)))
      ;; Commit, wait and compare the status with MTLCommandBufferStatusCompleted (4).
      ((<= then 57) (return (call-leaf send s (+ then 1) b (- then 29))))
      ((= then 58) (if (= rc 4) (return (call-leaf send s 59 b 29))))
      (else (field-put! HostCall save s 0 (if (= rc 0) 1 0)))))
  (return 0))

;; Release x handles, last one first, and free the memory (60). Then finish the entry after its pool (62 to 64).
(def- finish ((s (slice u8 mut)) (then i64)) -> i64
  (slice-sub r s (sizeof HostCall) (sizeof HostRun))
  (let ((a i64 (field-get HostRun a r 0)) (m i64 (field-get HostRun model r 0)) (kind i64 (field-get HostCall kind s 0))
        (x i64 (- (field-get HostCall x s 0) 1)))
    (cond
      ((= then 60)
       (field-put! HostCall x s 0 x)
       (if (>= x 0) (return (call-leaf call1 s 60 (extern-addr release) (call-leaf peek (+ a (shl x 3))))))
       (return (call-leaf call1 s 21 (extern-addr c-free) (field-get HostRun c r 0))))
      ((= then 62)
       (field-put! HostCall save s 0 (bit-and a 255))
       (field-put! HostCall then s 0 64)
       (if (= kind 1) (return 0))
       (if (= kind 2) (return (call-leaf call1 s 64 (extern-addr meta-close) m)))
       (call-leaf words s 8 (+ m (offsetof HostModel stats)) (if (= a 0) 1 0) (field-get HostRun reason r 0) (field-get HostRun created r 0))
       (call-leaf words s 40 0 (field-get HostRun qe r 0) 0 0)
       (return (call-leaf call s 63 (extern-addr fill-stats))))
      ((= then 63)
       (if (!= a 0) (call-leaf say (field-get HostCall err s 0) (bit-and a 255) (+ 34 (shr a 8))))
       (return (call-leaf call s 64 (extern-addr open-unlock)))))
    (field-put! HostCall then s 0 255))
  (return 0))

;; Name the next call, given the result of the last one. Returns 0 when fn holds the result of the entry.
(def ampk_metal_step ((s (slice u8 mut)) (rc i64)) -> i64
  (if (< (len s) (+ (sizeof HostCall) (sizeof HostRun))) (return 0))
  (field-put! HostCall fn s 0 0)
  (while (= (field-get HostCall fn s 0) 0)
    (let ((then i64 (field-get HostCall then s 0)))
      (cond
        ((= then 255)
         (field-put! HostCall fn s 0 (field-get HostCall save s 0))
         (return 0))
        ((< then 16) (call-leaf begin s then rc))
        ((= then 16)
         (field-put! HostCall pool s 0 rc)
         (field-put! HostCall then s 0 17))
        ((= then 17) (call-leaf ask s))
        ((= then 18) (call-leaf act s rc))
        ((< then 22)
         (field-put! HostCall save s 0 (cond ((= then 19) rc) ((= then 20) (call-leaf as-int rc)) (t 0)))
         (field-put! HostCall then s 0 17))
        ((< then 38) (call-leaf settle-open s then rc))
        ((< then 60) (call-leaf settle-gpu s then rc))
        (else (call-leaf finish s then)))))
  (return 1))

;; A function pointer has to come from a typed field in memory. The step takes the record as a pointer, as from C, because its
;; calls keep addresses in there, and the record lives until run returns. ampk_mtl_qual_next takes all 15 words of a call.
(struct-layout Step (f (c-fn ((record (ptr u64 mut) :borrowed) (n i64) (rc i64)) -> i64)))
(struct-layout Call
  (f (c-fn ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64)
            (i i64) (j i64) (k i64) (l i64) (m i64) (n i64) (o i64)) -> i64)))

;; Make each call that the steps name, then return the result of the entry.
(def- run ((s (slice u8 mut))) -> i64
  (if (< (len s) (+ (sizeof HostCall) (sizeof HostRun))) (return 0))
  (let ((rc i64 0) (step i64 (ptr-addr (leaf-addr ampk_metal_step))))
    (while (!= (call-fn-ptr (field-get Step f (ptr-cast (ptr-cast (slot-addr step) (ptr void)) (ptr Step))) s (len s) rc) 0)
      (let ((fn i64 (field-get HostCall fn s 0)))
        (set! rc (call-fn-ptr (field-get Call f (ptr-cast (ptr-cast (slot-addr fn) (ptr void)) (ptr Call)))
                   (load-u64 s 8) (load-u64 s 16) (load-u64 s 24) (load-u64 s 32) (load-u64 s 40)
                   (load-u64 s 48) (load-u64 s 56) (load-u64 s 64) (load-u64 s 72) (load-u64 s 80)
                   (load-u64 s 88) (load-u64 s 96) (load-u64 s 104) (load-u64 s 112) (load-u64 s 120))))))
  (return (field-get HostCall fn s 0)))

;; The Metal entry points, whose emulated and missing versions are in ampk_run_metal_emu_s.als and ampk_run_no_metal_s.als. A command (40) and a close (27) name the step at which the bridge starts them.
(def ampk_metal_init ((m i64) (qe i64) (made i64) (err i64)) -> i64
  (local-buf s 22272)
  (field-put! HostCall err s 0 err)
  (field-put! HostRun model s 272 m)
  (field-put! HostRun qe s 272 qe)
  (field-put! HostRun made s 272 made)
  (return (call-leaf run s)))

;; Run a command with flags unless the model has no context. fault names its test error.
(def- command ((m i64) (pos i64) (rows i64) (flags i64) (fault i64) (token i64)) -> i64
  (local-buf s 576)
  (if (= m 0) (return 8))
  (let ((model (slice u8) (slice-from-addr m (sizeof HostModel))))
    (if (= (field-get HostModel ctx model 0) 0) (return 8))
    (field-put! HostRun host s 272 (field-get HostModel ctx model 0)))
  (field-put! HostCall kind s 0 1)
  (field-put! HostCall then s 0 13)
  (field-put! HostCall x s 0 fault)
  (field-put! HostRun pc s 272 40)
  (field-put! HostRun model s 272 m)
  (field-put! HostRun pos s 272 (bit-and pos 4294967295))
  (field-put! HostRun rows s 272 (bit-and rows 4294967295))
  (field-put! HostRun flags s 272 flags)
  (field-put! HostRun token s 272 token)
  (return (call-leaf run s)))

(def ampk_metal_exec_step ((m i64) (pos i64) (n i64) (terminal i64)) -> i64
  (return (call-leaf command m pos n (if (= (bit-and terminal 4294967295) 0) 0 1) 1 0)))
(def ampk_metal_sample_argmax ((m i64) (token i64)) -> i64
  (return (if (= token 0) 8 (call-leaf command m 0 0 4 2 token))))

(def ampk_metal_close ((m i64)) -> i64
  (local-buf s 576)
  (if (= m 0) (return 0))
  (let ((model (slice u8) (slice-from-addr m (sizeof HostModel))))
    (field-put! HostRun host s 272 (field-get HostModel ctx model 0)))
  (field-put! HostCall kind s 0 2)
  (field-put! HostCall then s 0 15)
  (field-put! HostRun pc s 272 27)
  (field-put! HostRun model s 272 m)
  (return (call-leaf run s)))
