;;; Parse Linux memory and cgroup files and drive the host headroom probe.

;; Parses an unsigned base-10 integer starting at src[pos..n) into out[0..8).
;; Skips leading ASCII space/tab and stops at the first non-digit (including NUL).
;; mode=0 writes v; mode!=0 checks v <= UINT64_MAX/1024 BEFORE storing v<<10 so *out is never clobbered.
;; Returns 1 on success, 0 on syntax error or overflow.
(def ampk_open_parse_u64 ((src (slice u8)) (pos i64) (mode i64) (out (slice u8 mut))) -> i64
  (let ((n i64 (len src)))
    (if (or (< pos 0) (< (len out) 8)) (return 0))
    (let ((i i64 pos) (v i64 0) (any i64 0))
      (while (< i n)
        (let ((c i64 (at src i)))
          (if (and (!= c 32) (!= c 9)) (break))
          (set! i (+ i 1))))
      (while (< i n)
        (let ((d i64 (- (at src i) 48)))
          (if (u> d 9) (break))
          (if (or (u> v 1844674407370955161)
                  (and (= v 1844674407370955161) (> d 5)))
            (return 0))
          (set! v (+ (* v 10) d))
          (set! any 1)
          (set! i (+ i 1))))
      (if (= any 0) (return 0))
      (if (!= mode 0)
        (let ()
          (if (u> v 18014398509481983) (return 0))
          (set! v (shl v 10))))
      (put-u64! out 0 v)
      (return 1))))

;; Scans /proc/meminfo buffer src[0..n) for "MemAvailable:" and writes kb*1024 to out[0..8). Short-circuits on first byte mismatch/NUL so no read ever crosses NUL even if n overstates length. Returns 1 on success, 0 otherwise.
(def ampk_open_parse_meminfo ((src (slice u8)) (out (slice u8 mut))) -> i64
  (let ((n i64 (len src)) (p i64 0))
    (if (> n 1073741824) (return 0))
    (while (< p n)
      (let ((c0 i64 (at src p)))
        (if (= c0 0) (return 0))
        (if (and (= c0 77) (<= (+ p 13) n))
          ;; Little-endian packed ASCII for "MemAvail" (8 B) then "able:" (5 B).
          (let ((q i64 p) (e i64 (+ p 13)) (pat i64 7811882189182559565))
            (while (and (< q e) (< q n))
              (if (= (- q p) 8) (set! pat 250809705057))
              (if (!= (at src q) (bit-and pat 255)) (break))
              (set! pat (shr pat 8))
              (set! q (+ q 1)))
            (if (= q e) (return (call-leaf ampk_open_parse_u64 src e 1 out)))))
        (while (< p n)
          (let ((c i64 (at src p)))
            (if (= c 0) (return 0))
            (set! p (+ p 1))
            (if (= c 10) (break))))))
    (return 0)))

;; Scans /proc/self/cgroup buffer cg[0..n) for a line starting with "0::". Returns byte offset immediately after "0::" on match, or -1 if absent.
(def ampk_open_find_cg0 ((cg (slice u8))) -> i64
  (let ((n i64 (len cg)) (p i64 0))
    (if (> n 1073741824) (return -1))
    (while (< p n)
      (let ((c0 i64 (at cg p)))
        (if (= c0 0) (return -1))
        (if (and (= c0 48) (<= (+ p 3) n)
                 (= (at cg (+ p 1)) 58) (= (at cg (+ p 2)) 58))
          (return (+ p 3)))
        (while (< p n)
          (let ((c i64 (at cg p)))
            (if (= c 0) (return -1))
            (set! p (+ p 1))
            (if (= c 10) (break))))))
    (return -1)))

;; Stream mountinfo line scanner over rbuf[0..rn) into line[0..cap) using st16 = {pos@0, llen@4, ovf@8, out_len@12}.
;; Pass empty rbuf (rn=0) at EOF to flush any trailing non-overflow non-empty line. Returns 1 when a complete line
;; is ready in line[0..out_len) (NUL-terminated), 0 when rbuf is exhausted or invalid.
(def ampk_open_e6_scan_line ((rbuf (slice u8)) (line (slice u8 mut)) (st16 (slice u8 mut))) -> i64
  (let ((rn i64 (len rbuf))
        (cap i64 (len line)))
    (if (or (< rn 0) (< cap 2) (< (len st16) 16) (> rn 1048576) (> cap 1048576)) (return 0))
    (let ((pos i64 (load-u32 st16 0))
          (llen i64 (load-u32 st16 4))
          (ovf i64 (load-u32 st16 8)))
      ;; The end of the file ends a line too.
      (while (or (< pos rn) (= rn 0))
        (let ((c i64 10))
          (if (< pos rn) (progn (set! c (at rbuf pos)) (set! pos (+ pos 1))))
          (cond
            ((= c 10)
             (progn
               (if (and (= ovf 0) (> llen 0) (< llen cap))
                 (progn
                   (put! line llen 0)
                   (put-u32! st16 0 (bit-and pos 4294967295)) (put-u32! st16 4 0) (put-u32! st16 8 0)
                   (put-u32! st16 12 (bit-and llen 4294967295))
                   (return 1)))
               (set! llen 0)
               (set! ovf 0)
               (if (= rn 0) (break))))
            ((and (< (+ llen 1) cap) (>= llen 0) (< llen cap))
             (progn (put! line llen c) (set! llen (+ llen 1))))
            (t (set! ovf 1)))))
      (put-u32! st16 0 (bit-and pos 4294967295))
      (put-u32! st16 4 (bit-and llen 4294967295))
      (put-u32! st16 8 (bit-and ovf 4294967295))
      (put-u32! st16 12 0)
      (return 0))))

;; Resolves relative cgroup v2 path rel[0..n) (starting right after "0::") against mount dir/mr
;; and appends into dir[0..dcap). Bounds dir scan strictly within [0..dcap).
;; Returns joined cur_len >= 0, -1 on mount-root mismatch, or -2 on truncation/unterminated dir.
(def ampk_open_build_cg_dir ((rel (slice u8)) (dir (slice u8 mut)) (mr (slice u8))) -> i64
  (let ((n i64 (len rel)) (dcap i64 (len dir)) (mrn i64 (len mr)))
    (if (or (<= dcap 0) (> n 1073741824) (> dcap 1073741824) (> mrn 1073741824)) (return -2))
    (let ((dlen i64 0))
      (while (< dlen dcap)
        (if (= (at dir dlen) 0) (break))
        (set! dlen (+ dlen 1)))
      (if (>= dlen dcap) (return -2))
      (let ((mrlen i64 0))
        (while (< mrlen mrn)
          (if (= (at mr mrlen) 0) (break))
          (set! mrlen (+ mrlen 1)))
        (if (and (> mrlen 1) (<= mrlen mrn))
          (if (= (at mr (- mrlen 1)) 47) (set! mrlen (- mrlen 1))))
        (let ((re i64 0))
          (while (< re n)
            (let ((c i64 (at rel re)))
              (if (or (= c 0) (= c 10) (= c 13)) (break))
              (set! re (+ re 1))))
          (let ((rp i64 0) (rl i64 re))
            (if (> mrlen 1)
              (let ((k i64 0))
                (if (or (< re mrlen) (> mrlen mrn) (> mrlen n)) (return -1))
                (while (and (< k mrlen) (< k n) (< k mrn))
                  (if (!= (at rel k) (at mr k)) (return -1))
                  (set! k (+ k 1)))
                (if (and (< mrlen re) (< mrlen n) (!= (at rel mrlen) 47)) (return -1))
                (set! rp mrlen)
                (set! rl (- re mrlen))))
            (if (or (< rp 0) (< rl 0) (> (+ rp rl) n) (>= (+ (+ dlen rl) 32) dcap)) (return -2))
            (let ((rend i64 (+ rp rl)))
              (if (and (> rl 0) (> rend 0) (<= rend n))
                (if (= (at rel (- rend 1)) 47) (set! rend (- rend 1))))
              (let ((s i64 rp) (d i64 dlen))
                (while (and (< s rend) (< s n) (< d dcap))
                  (put! dir d (at rel s))
                  (set! s (+ s 1))
                  (set! d (+ d 1)))
                (if (< d dcap) (put! dir d 0))
                (return d)))))))))

;; Parses one /proc/self/mountinfo line[0..n) for a cgroup2 entry, writing field 4 (mount root)
;; to root[0..rcap) and field 5 (mount point, trimming 1 trailing '/') to mnt[0..mcap).
;; Stops at the first " - " separator or NUL, short-circuiting byte-by-byte so no read crosses NUL
;; even when n overstates a NUL-terminated buffer. Returns 1 on match, 0 otherwise.
(def ampk_open_parse_cg2_mount ((line (slice u8)) (mnt (slice u8 mut)) (root (slice u8 mut))) -> i64
  (let ((n i64 (len line)) (mcap i64 (len mnt)) (rcap i64 (len root)))
    (if (or (<= mcap 0) (<= rcap 0) (< n 0) (> n 4294967295)) (return 0))
    (let ((sep i64 -1) (i i64 0))
      (while (<= (+ i 11) n)
        (let ((c i64 (at line i)))
          (if (= c 0) (break))
          (if (and (= c 32) (= (at line (+ i 1)) 45) (= (at line (+ i 2)) 32))
            (let () (set! sep i) (break)))
          (set! i (+ i 1))))
      (if (or (< sep 0) (> (+ sep 11) n)) (return 0))
      ;; Little-endian packed ASCII for "cgroup2 " (8 B).
      (let ((q i64 (+ sep 3)) (qe i64 (+ sep 11)) (pat i64 2320040407732479843))
        (while (and (< q qe) (< q n))
          (if (!= (at line q) (bit-and pat 255)) (return 0))
          (set! pat (shr pat 8))
          (set! q (+ q 1))))
      (let ((p i64 0) (f i64 0) (f3 i64 0) (e3 i64 0) (f4 i64 0) (e4 i64 0))
        (while (< f 5)
          (if (>= p sep) (return 0))
          (set! f3 f4)
          (set! e3 e4)
          (set! f4 p)
          (while (and (< p sep) (< p n) (!= (at line p) 32)) (set! p (+ p 1)))
          (set! e4 p)
          (while (and (< p sep) (< p n) (= (at line p) 32)) (set! p (+ p 1)))
          (set! f (+ f 1)))
        (let ((rl i64 (- e3 f3)) (ml i64 (- e4 f4)))
          (if (or (<= rl 0) (>= rl rcap) (< f3 0) (> e3 n)
                  (<= ml 0) (>= (+ ml 32) mcap) (< f4 0) (> e4 n))
            (return 0))
          (let ((s i64 f3) (d i64 0))
            (while (and (< s e3) (< s n) (< d rcap))
              (put! root d (at line s))
              (set! s (+ s 1))
              (set! d (+ d 1)))
            (if (< d rcap) (put! root d 0)))
          (if (and (> ml 1) (> e4 0) (<= e4 n))
            (if (= (at line (- e4 1)) 47) (set! e4 (- e4 1))))
          (let ((s i64 f4) (d i64 0))
            (while (and (< s e4) (< s n) (< d mcap))
              (put! mnt d (at line s))
              (set! s (+ s 1))
              (set! d (+ d 1)))
            (if (< d mcap) (put! mnt d 0)))
          (return 1))))))

;; Step cgroup v2 path dir[0..cur) up one parent component, stopping at mount root dlen; returns next cur or -1.
(def ampk_open_e7_cg_parent ((dir (slice u8)) (cur i64) (dlen i64)) -> i64
  (let ((dn i64 (len dir)))
    (if (or (< dlen 0) (<= cur dlen) (> cur dn) (> dn 65536)) (return -1))
    (while (and (> cur dlen) (> cur 0) (<= cur dn))
      (if (= (at dir (- cur 1)) 47) (break))
      (set! cur (- cur 1)))
    (return (if (> cur dlen) (- cur 1) cur))))

;; The headroom record of ampk_open_host_s.als: a request (operation words a to d and got) and private state, then 4 KiB buffers:
;; file chunks@192, mount root@4288, membership or meminfo text@8384, a mountinfo line@12480 and the path@16576, and 16
;; bytes of parser state@20672. The caller passes the text buffers again as text8k, and the path and parser state as tail.
(struct-layout Probe
  (pc u64) (a u64) (b u64) (c u64) (d u64) (got u64) (more u64) (more_len u64) (fd i64) (at u64) (len u64) (ok u64)
  (out u64) (cur u64) (next u64) (rel u64) (n u64) (dlen u64) (best u64) (max u64))

;; Open the path at cur of the path buffer, whose last component is three words of text. Finish without a result when
;; cur leaves no room for them.
(def- open_name ((p (slice u8 mut)) (w0 i64) (w1 i64) (w2 i64)) -> i64
  (if (< (len p) 20688) (return 0))
  (slice-sub path p 16576 4096)
  (let ((cur i64 (field-get Probe cur p 0)))
    (field-put! Probe a p 0 0)
    (if (or (< cur 0) (> cur 4072)) (return 0))
    (put-u64! path cur w0)
    (put-u64! path (+ cur 8) w1)
    (put-u64! path (+ cur 16) w2))
  (field-put! Probe a p 0 (+ (slice-addr p) 16576))
  (return 1))

;; Open meminfo (0), cgroup (1) or mountinfo (2) of /proc, or memory.max (3) or memory.current (4) of a cgroup. The words
;; start as "/proc/se".
(def- open_file ((p (slice u8 mut)) (name i64)) -> i64
  (let ((w0 i64 7310238724270485551) (w1 i64 0) (w2 i64 0))
    (cond
      ((= name 0) (set! w0 7308549874410221615) (set! w1 478459881837))
      ((= name 1) (set! w1 8462108013223700076) (set! w2 112))
      ((= name 2) (set! w1 8389772277271455340) (set! w2 1868983913))
      (else (set! w0 3348833620828974383) (set! w1 (if (= name 3) 7889261 32772479289292131))))
    (return (call-leaf open_name p w0 w1 w2))))

;; Read up to n bytes of the open file to offset at.
(def- read_file ((p (slice u8 mut)) (at i64) (n i64)) -> i64
  (if (< (len p) 192) (return 0))
  (field-put! Probe a p 0 (+ (slice-addr p) at))
  (field-put! Probe b p 0 n)
  (field-put! Probe c p 0 (field-get Probe fd p 0))
  (field-put! Probe d p 0 -1)
  (return 4))

;; Close the open file.
(def- close_file ((p (slice u8 mut))) -> i64
  (if (< (len p) 192) (return 0))
  (field-put! Probe a p 0 (field-get Probe fd p 0))
  (return 2))

;; Finish with ok in a and the bytes in b.
(def- finish ((p (slice u8 mut))) -> i64
  (if (< (len p) 192) (return 0))
  (field-put! Probe a p 0 (field-get Probe ok p 0))
  (field-put! Probe b p 0 (field-get Probe out p 0))
  (return 0))

;; Read up to len bytes of the named file to base, then resume at next. `at` ends after the data, or at 0 on error.
(def- probe_file ((p (slice u8 mut)) (name i64) (base i64) (len i64) (next i64)) -> i64
  (if (< (len p) 192) (return 0))
  (field-put! Probe at p 0 base)
  (field-put! Probe len p 0 len)
  (field-put! Probe next p 0 next)
  (field-put! Probe pc p 0 9)
  (return (call-leaf open_file p name)))

;; Advance the probe; r is the last result. pc 0 starts host available memory and 1 starts cgroup v2 headroom. Returns
;; an operation of ampk_open_host_s.als: 0=done, 1=open the path at a, 2=close a, 4=read b bytes to a.
(def ampk_open_probe ((p (slice u8 mut)) (text8k (slice u8 mut)) (tail (slice u8 mut)) (r i64)) -> i64
  (if (or (< (len p) 20688) (< (len text8k) 8192) (< (len tail) 4112)) (return 0))
  (slice-sub text text8k 0 8192)
  (slice-sub file p 192 4096)
  (slice-sub dir tail 0 4096)
  (slice-sub scan tail 4096 16)
  (while (= 1 1)
    (let ((pc i64 (field-get Probe pc p 0)) (got i64 (- (field-get Probe at p 0) 8384)))
      (field-put! Probe pc p 0 (+ pc 1))
      (cond
        ((<= pc 1)
         (field-put! Probe ok p 0 0)
         (field-put! Probe out p 0 0)
         (field-put! Probe cur p 0 0)
         (return (call-leaf probe_file p pc 8384 4095 (+ pc 2))))
        ((= pc 2)
         (if (> got 0)
           (progn
             (slice-sub out p (offsetof Probe out) 8)
             (slice-sub info text 0 (bit-and got 4095))
             (let ((ok i64 (call-leaf ampk_open_parse_meminfo info out)))
               (field-put! Probe ok p 0 ok))))
         (return (call-leaf finish p)))
        ((= pc 3)
         (if (<= got 0) (return (call-leaf finish p)))
         ;; A truncated membership file cannot be resolved: report no headroom.
         (if (= got 4095) (progn (field-put! Probe ok p 0 1) (return (call-leaf finish p))))
         (slice-sub member text 0 (bit-and got 4095))
         (let ((rel i64 (call-leaf ampk_open_find_cg0 member)))
           (if (< rel 0) (return (call-leaf finish p)))
           (field-put! Probe rel p 0 rel)
           (field-put! Probe n p 0 (- got rel)))
         (return (call-leaf open_file p 2)))
        ;; Scan mountinfo in chunks, carrying a split line across reads.
        ((= pc 4)
         (field-put! Probe fd p 0 r)
         (if (< r 0) (return (call-leaf finish p)))
         (put-u64! scan 0 0)
         (put-u64! scan 8 0)
         (return (call-leaf read_file p 192 4096)))
        ((= pc 5)
         (if (< r 0) (return (call-leaf close_file p)))
         (slice-sub chunk file 0 (if (u< r 4096) (bit-and r 4095) 4096))
         (slice-sub line text 4096 4096)
         (put-u32! scan 0 0)
         (while (!= (call-leaf ampk_open_e6_scan_line chunk line scan) 0)
           (slice-sub entry text 4096 (bit-and (load-u32 scan 12) 4095))
           (slice-sub root p 4288 4096)
           (if (!= (call-leaf ampk_open_parse_cg2_mount entry dir root) 0)
             (progn (field-put! Probe ok p 0 1) (return (call-leaf close_file p)))))
         (if (= r 0) (return (call-leaf close_file p)))
         (field-put! Probe pc p 0 5)
         (return (call-leaf read_file p 192 4096)))
        ;; Resolve the membership path below the mount, then walk up to the mount root.
        ((= pc 6)
         (if (= (field-get Probe ok p 0) 0) (return (call-leaf finish p)))
         (let ((dlen i64 0))
           (while (and (< dlen 4096) (!= (at dir dlen) 0)) (set! dlen (+ dlen 1)))
           (field-put! Probe dlen p 0 dlen))
         (slice-sub member text (bit-and (field-get Probe rel p 0) 4095)
                                (bit-and (field-get Probe n p 0) 4095))
         (slice-sub root p 4288 4096)
         (let ((cur i64 (call-leaf ampk_open_build_cg_dir member dir root)))
           (if (= cur -2) (return (call-leaf finish p)))
           (field-put! Probe ok p 0 0)
           (if (< cur 0) (return (call-leaf finish p)))
           (field-put! Probe cur p 0 cur)
           (field-put! Probe best p 0 -1)))
        ;; memory.max, then memory.current: keep the tightest headroom of every level that has both.
        ((= pc 7) (return (call-leaf probe_file p 3 192 127 11)))
        ;; Opened, then read: request the rest of the file until its end or a full buffer, and close it.
        ((= pc 9)
         (field-put! Probe fd p 0 r)
         (if (>= r 0) (return (call-leaf read_file p (field-get Probe at p 0) (field-get Probe len p 0))))
         (field-put! Probe at p 0 0)
         (field-put! Probe pc p 0 (field-get Probe next p 0)))
        ((= pc 10)
         (if (< r 0) (field-put! Probe at p 0 0))
         (if (> r 0)
           (let ((left i64 (- (field-get Probe len p 0) r)) (end i64 (+ (field-get Probe at p 0) r)))
             (field-put! Probe at p 0 end)
             (field-put! Probe len p 0 left)
             (if (!= left 0) (progn (field-put! Probe pc p 0 10) (return (call-leaf read_file p end left))))))
         (field-put! Probe pc p 0 (field-get Probe next p 0))
         (return (call-leaf close_file p)))
        (else
         ;; An unreadable, empty or non-numeric file ("max") ends this level.
         (if (> got -8192)
           (progn
             (slice-sub digits file 0 (bit-and got 127))
             (if (!= (call-leaf ampk_open_parse_u64 digits 0 0 scan) 0)
               (let ((num i64 (load-u64 scan 0)) (max i64 (field-get Probe max p 0)))
                 (if (= pc 11)
                   (progn
                     (field-put! Probe max p 0 num)
                     (return (call-leaf probe_file p 4 192 127 12))))
                 (let ((room i64 (if (u> max num) (- max num) 0)))
                   (if (u< room (field-get Probe best p 0)) (field-put! Probe best p 0 room))
                   (field-put! Probe out p 0 (field-get Probe best p 0))
                   (field-put! Probe ok p 0 1))))))
         (let ((cur i64 (call-leaf ampk_open_e7_cg_parent dir (field-get Probe cur p 0)
                                   (field-get Probe dlen p 0))))
           (if (< cur 0) (return (call-leaf finish p)))
           (field-put! Probe cur p 0 cur)
           (field-put! Probe pc p 0 7))))))
  (return 0))
