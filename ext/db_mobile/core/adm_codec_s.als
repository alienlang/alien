;;; AlienDB Mobile native host codec (`ext/db_mobile/core/adm_codec_s.als`), Typed Alien-S, zero GC and zero runtime.
;;; Defines the validators, record codecs, mount parser, CRC32C and key wipe that adm_types.h declares, under those public
;;; names, so default builds carry one Alien runtime, the engine's (--with-seal adds the seal object's).
;;; lib/db_mobile/host_codec_native.aln has the same exports on a runtime of its own, and
;;; tests/db_mobile/codec_s_test.aln uses it as the reference for this file.
;;; The validators and marker helpers that adm_types.h does not declare have no C caller; the suites use them as a reference.
;;; No call attaches a thread, allocates, or depends on the engine being initialized, trapped, or shut down.
;;; An output may overlap an input, because the input strings are staged on the stack first (their index masks prove to
;;; the IR verifier that the stage stays in bounds). Every reject leaves the output untouched, and an output size of 2^63
;;; or more is rejected. Narrow C arguments (bool, uint8_t, uint32_t) are masked, because AAPCS64 leaves their upper
;;; register bits undefined.

;; ---------------------------------------------------------------------------
;; Section 1: CRC32C (Castagnoli, reflected 0x82F63B78)
;; ---------------------------------------------------------------------------

;; 1 once the platform code reports CRC32C instructions, else 0.
(static-i64 adm_c_crc_cpu 0 :atomic)

;; Record what the platform code found: nonzero hw means the CPU has CRC32C instructions. The software path is the
;; default, so a host that never calls this still gets correct checksums.
(def adm_codec_s_cpu ((hw i64)) -> i64
  (static-atomic-store! adm_c_crc_cpu (if (= hw 0) 0 1))
  (return 0))

;; Slice-by-4 tables for the software path: entry 256 k + i is the CRC of byte i followed by k zero bytes.
(const-table adm_c_crc_tab (array u32 1024)
  (0 4067132163 3778769143 324072436 3348797215 904991772 648144872 3570033899 2329499855 2024987596 1809983544
   2575936315 1296289744 3207089363 2893594407 1578318884 274646895 3795141740 4049975192 51262619 3619967088
   632279923 922689671 3298075524 2592579488 1760304291 2075979607 2312596564 1562183871 2943781820 3156637768
   1313733451 549293790 3537243613 3246849577 871202090 3878099393 357341890 102525238 4101499445 2858735121
   1477399826 1264559846 3107202533 1845379342 2677391885 2361733625 2125378298 820201905 3263744690 3520608582
   598981189 4151959214 85089709 373468761 3827903834 3124367742 1213305469 1526817161 2842354314 2107672161
   2412447074 2627466902 1861252501 1098587580 3004210879 2688576843 1378610760 2262928035 1955203488 1742404180
   2511436119 3416409459 969524848 714683780 3639785095 205050476 4266873199 3976438427 526918040 1361435347
   2739821008 2954799652 1114974503 2529119692 1691668175 2005155131 2247081528 3690758684 697762079 986182379
   3366744552 476452099 3993867776 4250756596 255256311 1640403810 2477592673 2164122517 1922457750 2791048317
   1412925310 1197962378 3037525897 3944729517 427051182 170179418 4165941337 746937522 3740196785 3451792453
   1070968646 1905808397 2213795598 2426610938 1657317369 3053634322 1147748369 1463399397 2773627110 4215344322
   153784257 444234805 3893493558 1021025245 3467647198 3722505002 797665321 2197175160 1889384571 1674398607
   2443626636 1164749927 3070701412 2757221520 1446797203 137323447 4198817972 3910406976 461344835 3484808360
   1037989803 781091935 3705997148 2460548119 1623424788 1939049696 2180517859 1429367560 2807687179 3020495871
   1180866812 410100952 3927582683 4182430767 186734380 3756733383 763408580 1053836080 3434856499 2722870694
   1344288421 1131464017 2971354706 1708204729 2545590714 2229949006 1988219213 680717673 3673779818 3383336350
   1002577565 4010310262 493091189 238226049 4233660802 2987750089 1082061258 1395524158 2705686845 1972364758
   2279892693 2494862625 1725896226 952904198 3399985413 3656866545 731699698 4283874585 222117402 510512622
   3959836397 3280807620 837199303 582374963 3504198960 68661723 4135334616 3844915500 390545967 1230274059
   3141532936 2825850620 1510247935 2395924756 2091215383 1878366691 2644384480 3553878443 565732008 854102364
   3229815391 340358836 3861050807 4117890627 119113024 1493875044 2875275879 3090270611 1247431312 2660249211
   1828433272 2141937292 2378227087 3811616794 291187481 34330861 4032846830 615137029 3603020806 3314634738
   939183345 1776939221 2609017814 2295496738 2058945313 2926798794 1545135305 1330124605 3173225534 4084100981
   17165430 307568514 3762199681 888469610 3332340585 3587147933 665062302 2042050490 2346497209 2559330125
   1793573966 3190661285 1279665062 1595330642 2910671697 0 329422967 658845934 887597209 1317691868 1562966443
   1775194418 2054015301 2635383736 2394315727 3125932886 2851302177 3550388836 3225172499 4108030602 3883469565
   1069937025 744974838 411091311 186800408 1901039709 1659701290 1443537075 1168652484 2731618873 2977147470
   2241069783 2520160928 3965408229 4294560658 3407766283 3636263804 2139874050 1814657909 1489949676 1265388443
   822182622 581114537 373600816 98970183 3802079418 4047354061 3319402580 3598223395 2887074150 3216496913
   2337304968 2566056447 1078858371 1408010996 1728782957 1957280282 247755615 493284136 696337329 975428550
   3713716539 3472378188 4196393429 3921508770 2479927527 2154965136 3029696521 2805405822 4279748100 3971309171
   3629315818 3421531805 2979899352 2722054063 2530776886 2239369025 1644365244 1906417099 1162229074 1457827109
   747201632 1059847191 197940366 409914617 3235002245 3547377650 3885434731 4097154844 2388153945 2650459694
   2837276343 3133144768 1573319741 1315204170 2055455955 1763794084 323786209 15601046 873047311 665533816
   2157716742 2470362481 2816021992 3027996063 3457565914 3719617709 3914560564 4210158659 495511230 237665993
   986568272 695160359 1392674658 1084235541 1950857100 1743073275 3210335367 2902150384 2552030313 2344516638
   4057183579 3799067948 3600188853 3308527042 575477567 837783368 84420561 380288934 1825011427 2137386644
   1266828813 1478549114 4223924985 3898696334 3699821079 3475264096 3041499941 2800419666 2450303947 2175677372
   1725380929 1970643254 1100089775 1378914776 677206173 1006616810 253257843 482013188 3288730488 3617886991
   3812834198 4041319393 2324458148 2569990867 2915654218 3194733117 1494403264 1253068983 2119694382 1844797529
   395880732 70922603 819829234 595526021 2219317755 2548728204 2735548693 2964304226 3401742375 3647004752
   3985066185 4263891134 425515587 184435252 1041885869 767259354 1473690527 1148462056 1888717681 1664160518
   3146639482 2821681165 2630408340 2406105315 4110911910 3869577681 3527588168 3252691263 647572418 893105077
   31202092 310281051 1746094622 2075251305 1331067632 1559552647 81018109 393651338 596708371 808686692 1247698209
   1509737814 1830514127 2126116280 2579562309 2321704754 3196440491 2905036764 3611991705 3303540462 4027559543
   3819779584 991022460 682841355 475331986 267806181 1973136544 1715025111 1390320718 1098646585 2785349316
   3047659187 2168471082 2464327261 3901714200 4214093679 3486146550 3697854337 2069880831 1761429384 1545269009
   1337489254 903200291 645342804 311463629 20059834 3863682119 4125721648 3238931625 3534533854 2831252891
   3143886316 2407812469 2619790594 1150955134 1463334409 1675566736 1887274727 168841122 431151061 760577868
   1056433979 3650022854 3391911345 4274773288 3983099231 2533657626 2225476717 2957098228 2749572227 0 2772537982
   1332695565 3928932467 2665391130 1000289892 3518101015 1961911401 944848581 2635115707 2000579784 3531603638
   2794429151 63834273 3923822802 1285642924 1889697162 3588485108 1070411655 2592914937 4001159568 1262308334
   2702412701 72489443 1223902031 3987919153 127668546 2732426044 3593332565 1936487723 2571285848 1006839590
   3779394324 1141205354 2922096921 191511399 2140823310 3671838064 821366019 2511642493 3642082769 2085902255
   2524616668 859506082 1204511179 3800757173 144978886 2917507512 2447804062 883365088 3733574803 2076722925
   255337092 2860101882 1079472265 3843482359 2847389787 217459237 3872975446 1134131240 929635393 2452131391
   2013679180 3712474162 3345318105 1646531239 2282410708 759906474 1505436867 4244289213 383022798 3012945072
   4281646620 1517628514 2958814225 354057839 1642732038 3299575928 780486667 2344934005 3083337043 310800173
   4171804510 1575566624 689527113 2354629431 1719012164 3275200826 2409022358 718754280 3237581211 1706558437
   289957772 3020551666 1579627905 4217808895 639728589 2204166579 1766730176 3423583166 3103776727 499010985
   4153445850 1389436836 510674184 3140605814 1360992005 4099835259 2158944530 636449644 3485578015 1786782049
   1451427399 4089615417 434918474 3165505076 3361579613 1830563875 2268262480 577987118 1859270786 3415452412
   566061711 2231171313 4027358360 1431113446 3210989205 438459627 2334619459 778495293 3293062478 1628026672
   368694105 2964865319 1519812948 4292285226 3010873734 372759544 4229503883 1498974709 766045596 2297004002
   1657257873 3347459567 4219800265 1589942455 3035257028 296471226 1700507347 3222944941 708115678 2406837920
   3285464076 1721083506 2361091585 704312447 1560973334 4165665384 308658715 3072610405 1784908887 3475119657
   621600346 2152549412 4106037325 1375517235 3151133248 513009726 1379054226 4151517420 492691615 3088872161
   3438024328 1772979446 2206418053 650303227 448917981 3212862371 1437508560 4042207662 2216646087 559859641
   3413116874 1848743348 579915544 2278645094 1845468437 3367898987 3159255810 420477308 4079040783 1449175921
   1279457178 3909314020 53323159 2792110057 3533460352 2011021822 2649948557 951227379 1947453791 3511835425
   998021970 2654800172 3939331397 1334640443 2778873672 14921014 1021348368 2577471598 1938806813 3603843683
   2721984010 125811828 3981540359 1209069177 78755029 2716870315 1272899288 4003427494 2590970063 1060012721
   3573564098 1883361468 2902854798 138911472 3798556291 1193856253 869836948 2526624490 2092432025 3656804583
   2505519691 806789173 3661127750 2138698296 193566289 2932343855 1155974236 3785840162 3718541572 2028331898
   2462786313 931836279 1132123422 3862644576 202737427 2840860013 3858059201 1085595071 2862226892 266047410
   2066475995 3731519909 876919254 2433035176 0 3712330424 3211207553 1646430521 2065838579 2791807819 3292861042
   419477706 4131677158 721537374 1227047015 2489772767 2372293141 1344534701 838955412 4014267180 3915690301
   874584965 1443074748 2336634884 2454094030 1325607542 757179215 4033087991 522244827 3261429859 2689069402
   2097306594 1677910824 3108456848 3680878761 102787601 3609531531 174112307 1749169930 3037175218 2886149496
   1900187584 325060345 3458575425 560035693 4230274517 2651215084 1128529492 1514358430 2265377830 3844367647
   945934247 1044489654 3808694030 2166785591 1550003343 1164153925 2552643325 4194613188 658578812 3355821648
   356543720 2002970065 2854702953 3005740963 1851940123 205575202 3506798234 2879807463 1994650975 348224614
   3380926174 3498339860 230802604 1877167509 2997282605 1575107585 2158466745 3800375168 1069593912 650120690
   4219840330 2577870451 1155695819 1120071386 2676442210 4255501659 551577571 971038505 3836048785 2257058984
   1539462672 3028716860 1774397316 199339709 3601073157 3483679951 316741239 1891868494 2911254006 2088979308
   2714165716 3286526189 513917525 128023199 3672428583 3100006686 1703146406 2328307850 1468170802 899681035
   3907363251 4058323321 748729281 1317157624 2479329344 2515008081 1218597097 713087440 4156912488 4005940130
   864051482 1369630755 2363966107 1671666103 3202757391 3703880246 25235598 411150404 3317957372 2816904133
   2057511293 1386268991 2414175111 3989301950 813842438 696449228 4106703476 2531646285 1268806133 2766449369
   2040594529 461605208 3334874080 3754335018 42152338 1621211307 3185840659 3150215170 1719784122 77814659
   3655790907 3236317681 497279817 2139187824 2730803400 1300241380 2428875100 4075239525 799183581 916597271
   3957817519 2311391638 1417716526 2240142772 1489008396 987954741 3886503053 4272417863 602031871 1103155142
   2625987966 1942077010 2927891690 3433471443 300103531 149131169 3584435481 3078925344 1791035032 1826712713
   2980365873 3548794632 247719344 398679418 3397842882 2829352699 1977734211 2594508655 1205904855 633482478
   4169631318 3783736988 1019384868 1591745821 2208675749 4177958616 608386144 1180808537 2602835937 2183440171
   1600195987 1027835050 3758501394 256046398 3523698566 2955269823 1835039751 1952498893 2837802613 3406292812
   373444084 274868197 3441921373 2936341604 1916841692 1799362070 3053829294 3559339415 157458223 3861267459
   996404923 1497458562 2214907194 2634315248 1078058824 576935537 4280745161 774079059 4083558635 2437194194
   1275136874 1426174880 2286164248 3932590113 925055641 3630686645 86133517 1728102964 3125110924 2739261510
   2113960702 472052679 3244775807 3343332206 436378070 2015367407 2774907479 3160736413 1629530149 50471196
   3729230756 822300808 3964074544 2388947721 1394727345 1243701627 2539965379 4115022586 671344706))

;; Software CRC32C of p from the inverted running value x, four bytes per step; returns the finished checksum.
(def- adm_c_crc_sw ((x i64) (p (slice u8))) -> i64
  (let ((n i64 (len p)) (i i64 0) (c i64 x))
    (while (<= i (- n 4))
      (set! c (bit-xor c (load-u32 p i)))
      (set! c (bit-xor (bit-xor (table-ref adm_c_crc_tab (+ 768 (bit-and c 255)))
                                (table-ref adm_c_crc_tab (+ 512 (bit-and (shr c 8) 255))))
                       (bit-xor (table-ref adm_c_crc_tab (+ 256 (bit-and (shr c 16) 255)))
                                (table-ref adm_c_crc_tab (bit-and (shr c 24) 255)))))
      (set! i (+ i 4)))
    (while (< i n)
      (set! c (bit-xor (shr c 8) (table-ref adm_c_crc_tab (bit-and (bit-xor c (at p i)) 255))))
      (set! i (+ i 1)))
    (return (bit-xor c 4294967295))))

;; Hardware CRC32C of p from the inverted running value x, 64 bytes per step and then the 0..63 byte tail; returns the
;; finished checksum.
(def- adm_c_crc_hw ((x i64) (p (slice u8))) -> i64
  (let ((n i64 (len p)) (i i64 0) (c i64 x))
    (if (>= n 64)
      (while (<= i (- n 64))
        (set! c (crc32c-u64 (crc32c-u64 c (load-u64 p i)) (load-u64 p (+ i 8))))
        (set! c (crc32c-u64 (crc32c-u64 c (load-u64 p (+ i 16))) (load-u64 p (+ i 24))))
        (set! c (crc32c-u64 (crc32c-u64 c (load-u64 p (+ i 32))) (load-u64 p (+ i 40))))
        (set! c (crc32c-u64 (crc32c-u64 c (load-u64 p (+ i 48))) (load-u64 p (+ i 56))))
        (set! i (+ i 64))))
    (while (<= i (- n 8))
      (set! c (crc32c-u64 c (load-u64 p i)))
      (set! i (+ i 8)))
    (if (<= i (- n 4)) (progn (set! c (crc32c-u32 c (load-u32 p i))) (set! i (+ i 4))))
    (if (<= i (- n 2)) (progn (set! c (crc32c-u16 c (load-u16 p i))) (set! i (+ i 2))))
    (if (< i n) (set! c (crc32c-u8 c (at p i))))
    (return (bit-xor c 4294967295))))

;; Continue a checksum over 0..256 MiB; 0 for NULL or a length outside that range.
(def adm_hc_crc32c_update_hw ((crc i64) (p (slice u8))) -> i64
  (if (or (slice-null? p) (u> (len p) 268435456)) (return 0))
  (let ((x i64 (bit-xor (bit-and crc 4294967295) 4294967295)))
    (if (= (static-atomic-load adm_c_crc_cpu) 0) (return (call-leaf adm_c_crc_sw x p)))
    (return (call-leaf adm_c_crc_hw x p))))

;; Checksum of 0..256 MiB; 0 for NULL or a length outside that range.
(def adm_hc_crc32c_hw ((p (slice u8))) -> i64
  (if (or (slice-null? p) (u> (len p) 268435456)) (return 0))
  (if (= (static-atomic-load adm_c_crc_cpu) 0) (return (call-leaf adm_c_crc_sw 4294967295 p)))
  (return (call-leaf adm_c_crc_hw 4294967295 p)))

;; NULL-safe continuation without the 256 MiB limit; NULL or an empty span returns the seed.
(def adm_crc32c_update ((crc i64) (p (slice u8))) -> i64
  (let ((n i64 (len p)) (i i64 0) (c i64 (bit-and crc 4294967295)))
    (if (slice-null? p) (return c))
    (while (< i n)
      (let ((k i64 (if (> (- n i) 268435456) 268435456 (- n i))))
        (slice-sub part p i k)
        (set! c (call-leaf adm_hc_crc32c_update_hw c part))
        (set! i (+ i k))))
    (return c)))

;; NULL-safe checksum without the 256 MiB limit; NULL or an empty span returns 0.
(def adm_crc32c ((p (slice u8))) -> i64
  (return (call-leaf adm_crc32c_update 0 p)))

;; Overwrite key material with volatile zero stores, which the optimizer must keep. NULL is a no-op at any length.
(def adm_seal_wipe_bytes ((p (slice u8 mut))) -> void
  (if (slice-null? p) (return))
  (secure-wipe! p))

;; ---------------------------------------------------------------------------
;; Section 2: C string and field helpers
;; ---------------------------------------------------------------------------

;; Length of the C string at p[off..] when it has at most max bytes, all ASCII and set in the class bitmap lo (codes
;; 0..63) or hi (64..127); else -1. The read stops at the first byte that decides.
(def- adm_c_cls ((p (ptr u8)) (off i64) (max i64) (lo i64) (hi i64)) -> i64
  (let ((i i64 0))
    (while (<= i max)
      (let ((c i64 (at p (+ off i))))
        (if (= c 0) (return i))
        (if (or (> c 127) (= (bit-and (shr (if (< c 64) lo hi) (bit-and c 63)) 1) 0)) (return -1)))
      (set! i (+ i 1)))
    (return -1)))

;; Little-endian load of w (0..8) bytes.
(def- adm_c_rd ((p (ptr u8)) (off i64) (w i64)) -> i64
  (let ((v i64 0) (i i64 w))
    (while (> i 0)
      (set! i (- i 1))
      (set! v (bit-or (shl v 8) (at p (+ off i)))))
    (return v)))

;; Little-endian store of w (0..8) bytes.
(def- adm_c_wr ((p (ptr u8 mut)) (off i64) (w i64) (v i64)) -> i64
  (let ((i i64 0) (remaining i64 v))
    (while (< i w)
      (put! p (+ off i) (bit-and remaining 255))
      (set! remaining (shr remaining 8))
      (set! i (+ i 1)))
    (return 0)))

;; Compare b[o..o+n) against p after its C string length was checked to be n.
(def- adm_c_same ((b (slice u8)) (o i64) (n i64) (p (ptr u8))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (!= (at p i) (at b (+ o i))) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; 16 iff the C string at p[off..] is an edition id: exactly 16 lowercase hex digits.
(def- adm_c_hex ((p (ptr u8)) (off i64)) -> i64
  (return (call-leaf adm_c_cls p off 16 287948901175001088 541165879296)))

;; Length (1..240) of the encoded name at p[off..], or -1: [a-z0-9_-] or `+` before [a-z], 1..120 decoded.
(def- adm_c_enc ((p (ptr u8)) (off i64)) -> i64
  (let* ((n i64 (call-leaf adm_c_cls p off 240 287992881640112128 576460745860972544)) (i i64 0) (d i64 0))
    (while (< i n)
      (if (= (at p (+ off i)) 43)
        (progn
          (set! i (+ i 1))
          (if (u> (- (at p (+ off i)) 97) 25) (return -1))))
      (set! i (+ i 1))
      (set! d (+ d 1)))
    (return (if (or (< n 1) (> d 120)) -1 n))))

;; 1 iff an n-byte string of [A-Za-z0-9._:-] whose first 8 bytes are w is a boot id: 1..128 bytes and not ".", ".." or
;; "unknown" in any ASCII case.
(def- adm_c_boot_ok ((n i64) (w i64)) -> i64
  (if (or (< n 1) (and (= n 1) (= w 46)) (and (= n 2) (= w 11822))) (return 0))
  (return (if (and (= n 7) (= (bit-or w 0x20202020202020) 0x6e776f6e6b6e75)) 0 1)))

;; Length (1..128) of the boot id at p[off..], or -1.
(def- adm_c_boot ((p (ptr u8)) (off i64)) -> i64
  (let ((n i64 (call-leaf adm_c_cls p off 128 576284830442979328 576460745995190270)))
    (if (> n 7) (return n))
    (if (< n 1) (return -1))
    (return (if (= (call-leaf adm_c_boot_ok n (call-leaf adm_c_rd p off n)) 1) n -1))))

;; 1 iff (mode, cls) is a durability pair: none with none, or normal/full with term/power.
(def- adm_c_dur ((mode i64) (cls i64)) -> i64
  (if (= mode 0) (return (if (= cls 0) 1 0)))
  (return (if (and (<= mode 2) (>= cls 1) (<= cls 2)) 1 0)))

;; Value of the canonical decimal p[i..e), or -1 when it is empty, has another byte or a leading zero (other than a
;; single "0"), or exceeds 2^60 - 1.
(def- adm_c_dec ((p (ptr u8)) (i i64) (e i64)) -> i64
  (if (>= i e) (return -1))
  (let ((v i64 (- (at p i) 48)) (q i64 (+ i 1)))
    (if (or (u> v 9) (and (= v 0) (< q e))) (return -1))
    (while (< q e)
      (let ((d i64 (- (at p q) 48)))
        ;; A valid update from v < 2^60 fits in u64.
        (set! v (+ (* v 10) d))
        (if (or (u> d 9) (!= (shr v 60) 0)) (return -1)))
      (set! q (+ q 1)))
    (return v)))

;; ---------------------------------------------------------------------------
;; Section 3: Validators and names (adm_types.h)
;; ---------------------------------------------------------------------------

;; Durability (mode, cls) pair; both arrive as uint8_t.
(def adm_durability_valid ((mode i64) (cls i64)) -> i64
  (return (call-leaf adm_c_dur (bit-and mode 255) (bit-and cls 255))))

;; Edition id C string.
(def adm_edition_id_valid ((ed (ptr u8))) -> i64
  (if (ptr-null? ed) (return 0))
  (return (if (= (call-leaf adm_c_hex ed 0) 16) 1 0)))

;; Edition directory C string: "ed-" and an edition id.
(def adm_edition_dir_valid ((dn (ptr u8))) -> i64
  (if (or (ptr-null? dn) (!= (at dn 0) 101) (!= (at dn 1) 100) (!= (at dn 2) 45)) (return 0))
  (return (if (= (call-leaf adm_c_hex dn 3) 16) 1 0)))

;; Length of the raw name nm (1..max bytes of [A-Za-z0-9_-]), or -1.
(def- adm_c_raw ((nm (ptr u8)) (max i64)) -> i64
  (if (ptr-null? nm) (return -1))
  (let ((n i64 (call-leaf adm_c_cls nm 0 max 287984085547089920 576460745995190270)))
    (return (if (< n 1) -1 n))))

;; Raw database name, 1..120 bytes.
(def adm_raw_name_valid ((nm (ptr u8))) -> i64
  (return (if (> (call-leaf adm_c_raw nm 120) 0) 1 0)))

;; Bridge store id, 1..64 bytes of the raw name alphabet: 0 or ADM_ERR_BAD_ARG.
(def adm_bridge_validate_store_id ((sid (ptr u8))) -> i64
  (return (if (> (call-leaf adm_c_raw sid 64) 0) 0 -1)))

;; Encoded database name C string.
(def adm_enc_name_valid ((nm (ptr u8))) -> i64
  (if (ptr-null? nm) (return 0))
  (return (if (> (call-leaf adm_c_enc nm 0) 0) 1 0)))

;; Encode a raw name into out[0..cap) with a NUL, each capital as `+` and its small letter; else ADM_ERR_BAD_ARG.
(def adm_encode_name ((raw (ptr u8)) (out (ptr u8 mut)) (cap i64)) -> i64
  (local-buf b 128)
  (let ((n i64 (call-leaf adm_c_raw raw 120)) (i i64 0) (o i64 0))
    (if (or (< n 0) (ptr-null? out)) (return -1))
    (while (< i n)
      (let ((c i64 (at raw i)))
        (put! b (bit-and i 127) c)
        (set! o (+ o (if (u<= (- c 65) 25) 2 1))))
      (set! i (+ i 1)))
    (if (<= cap o) (return -1))
    (set! i 0)
    (set! o 0)
    (while (< i n)
      (let ((c i64 (at b (bit-and i 127))))
        (if (u<= (- c 65) 25) (progn (put! out o 43) (set! o (+ o 1)) (set! c (+ c 32))))
        (put! out o (bit-and c 255)))
      (set! i (+ i 1))
      (set! o (+ o 1)))
    (put! out o 0)
    (return 0)))

;; Boot id C string.
(def adm_boot_id_valid ((id (ptr u8))) -> i64
  (if (ptr-null? id) (return 0))
  (return (if (> (call-leaf adm_c_boot id 0) 0) 1 0)))

;; Bridge query tag: 1..64 bytes of [0-9A-Za-z._:-] without "..".
(def adm_bridge_query_tag_valid ((tag (ptr u8))) -> i64
  (if (ptr-null? tag) (return 0))
  (let ((n i64 (call-leaf adm_c_cls tag 0 64 576284830442979328 576460745995190270)) (i i64 1))
    (while (< i n)
      (if (and (= (at tag i) 46) (= (at tag (- i 1)) 46)) (return 0))
      (set! i (+ i 1)))
    (return (if (> n 0) 1 0))))

;; Class of an engine file name: 1 = written when a database is created, 2 = any other log or row segment, 0 = neither.
(def- adm_c_file ((p (ptr u8))) -> i64
  (if (ptr-null? p) (return 0))
  (let ((n i64 (call-leaf adm_c_cls p 0 32 576284830442979328 576460745995190270))
        (d i64 4))
    (if (< n 10) (return 0))
    (let ((w i64 (call-leaf adm_c_rd p 0 8))
          (x i64 (call-leaf adm_c_rd p (- n 5) 5))
          (e i64 (- n 5)))
      ;; manifest.0, manifest.1 and genesis.adms
      (if (and (= n 10) (= w 0x74736566696e616d) (= (bit-or (call-leaf adm_c_rd p 8 2) 256) 0x312e)) (return 1))
      (if (and (= n 12) (= w 0x2e736973656e6567) (= x 0x736d64612e)) (return 1))
      ;; log-<seq>.adml, where creation writes only log-1
      (if (and (= (bit-and w 4294967295) 0x2d676f6c) (= x 0x6c6d64612e))
        (let ((v i64 (call-leaf adm_c_dec p 4 e)))
          (return
            (cond
              ((< v 1) 0)
              ((= v 1) 1)
              (t 2)))))
      ;; seg-<seq>-<n>.adms
      (if (or (!= (bit-and w 4294967295) 0x2d676573) (!= x 0x736d64612e)) (return 0))
      (while (and (< d e) (!= (at p d) 45)) (set! d (+ d 1)))
      (return (if (and (> (call-leaf adm_c_dec p 4 d) 0) (>= (call-leaf adm_c_dec p (+ d 1) e) 0)) 2 0)))))

;; Engine file name C string.
(def adm_engine_file_name_valid ((fname (ptr u8))) -> i64
  (return (if (> (call-leaf adm_c_file fname) 0) 1 0)))

;; 1 iff fname is an engine file that creation never writes, which proves the edition was used.
(def adm_post_create_engine_file ((fname (ptr u8))) -> i64
  (return (if (= (call-leaf adm_c_file fname) 2) 1 0)))

;; Marker name ".intent-failed-<boot id, or unknown>" into out[0..cap) with a NUL; else ADM_ERR_BAD_ARG.
(def adm_intent_failed_filename ((known i64) (id (ptr u8)) (out (ptr u8 mut)) (cap i64)) -> i64
  (local-buf b 128)
  (let ((n i64 7) (k i64 (bit-and known 255)) (i i64 0))
    (if (or (ptr-null? out) (and (!= k 0) (ptr-null? id))) (return -1))
    (if (!= k 0) (set! n (call-leaf adm_c_boot id 0)))
    (if (or (< n 0) (<= cap (+ n 15))) (return -1))
    (while (and (!= k 0) (< i n))
      (put! b (bit-and i 127) (at id i))
      (set! i (+ i 1)))
    (set! i 0)
    (call-leaf adm_c_wr out 0 8 0x2d746e65746e692e)
    (call-leaf adm_c_wr out 7 8 0x2d64656c6961662d)
    (if (= k 0) (call-leaf adm_c_wr out 15 7 0x6e776f6e6b6e75))
    (while (and (!= k 0) (< i n))
      (put! out (+ 15 i) (at b (bit-and i 127)))
      (set! i (+ i 1)))
    (put! out (+ 15 n) 0)
    (return 0)))

;; 1 iff fname is an ".intent-failed-" marker not proven to name a different known boot than cur, else 0.
(def adm_intent_failed_active ((fname (ptr u8)) (known i64) (cur (ptr u8))) -> i64
  (if (ptr-null? fname) (return 0))
  (let ((i i64 0) (n i64 0))
    (while (< i 15)
      (let ((w i64 (if (< i 8) 0x2d746e65746e692e 0x2d64656c696166)))
        (if (!= (at fname i) (bit-and (shr w (shl (bit-and i 7) 3)) 255)) (return 0)))
      (set! i (+ i 1)))
    (if (or (= (bit-and known 255) 0) (ptr-null? cur)) (return 1))
    (set! n (call-leaf adm_c_boot cur 0))
    (if (or (< n 0) (< (call-leaf adm_c_boot fname 15) 0)) (return 1))
    (set! i 0)
    (while (and (< i n) (= (at fname (+ 15 i)) (at cur i))) (set! i (+ i 1)))
    (return (if (and (= i n) (= (at fname (+ 15 n)) 0)) 1 0))))

;; Sequence in a file name: mode 0 the decimal after "log-" (any suffix), mode 1 exactly "seg-<n>-0.adms"; 0 otherwise.
(def adm_hc_parse_seq_name ((mode i64) (p (ptr u8))) -> i64
  (if (ptr-null? p) (return 0))
  (let ((m i64 (bit-and mode 4294967295)) (n i64 0) (i i64 4) (e i64 4))
    (while (and (<= n 64) (!= (at p n) 0)) (set! n (+ n 1)))
    (if (or (< n 5) (> n 64) (u> m 1)) (return 0))
    (if (!= (call-leaf adm_c_rd p 0 4) (if (= m 0) 0x2d676f6c 0x2d676573)) (return 0))
    (while (u<= (- (at p e) 48) 9) (set! e (+ e 1)))
    (while (and (= m 0) (< i e) (= (at p i) 48)) (set! i (+ i 1)))
    (if (and (= m 1) (or (!= (- n e) 7) (!= (call-leaf adm_c_rd p e 7) 0x736d64612e302d))) (return 0))
    (let ((v i64 (call-leaf adm_c_dec p i e)))
      (return (if (> v 0) v 0)))))

;; ---------------------------------------------------------------------------
;; Section 4: Adapter records (ADMK, ADMT, ADMD, ADMF) and the ADMN slot header
;; ---------------------------------------------------------------------------

;; Store a record: magic, version 1, the header words w0 and w1, then from byte o (which may lie inside them) the
;; edition id rec[eo..], the nl-byte name rec[no..] and the bl-byte boot id rec[1..], and the CRC32C of all that. Its
;; length goes to olen. ADM_ERR_BAD_ARG when it does not fit out.
(def- adm_c_store ((magic i64) (w0 i64) (w1 i64) (o i64) (rec (ptr u8)) (eo i64) (no i64) (nl i64) (bl i64)
                   (out (slice u8 mut)) (olen (ptr u8 mut))) -> i64
  (local-buf s 512)
  (let ((m i64 (+ 16 nl))
        (e i64 (+ 16 (+ nl bl)))
        (i i64 0))
    (if (or (< (len out) 24) (< (len out) (+ o (+ e 4)))) (return -1))
    (while (< i e)
      (put! s
        (bit-and i 511)
        (at rec
          (cond
            ((< i 16) (+ eo i))
            ((< i m) (+ no (- i 16)))
            (t (+ 1 (- i m))))))
      (set! i (+ i 1)))
    (put-u64! out 0 (bit-or magic 4294967296))
    (put-u64! out 8 w0)
    (put-u64! out 16 w1)
    (set! i 0)
    (while (< i e)
      (put! out (+ o i) (at s (bit-and i 511)))
      (set! i (+ i 1)))
    (slice-sub body out 0 (+ o e))
    (put-u32! out (+ o e) (bit-and (call-leaf adm_hc_crc32c_hw body) 4294967295))
    (return (call-leaf adm_c_wr olen 0 8 (+ o (+ e 4))))))

;; The strings of a record back into a struct: b[o..] holds the edition id, the nl-byte name and the bl-byte boot id.
;; Each goes with a NUL to out[eo..], out[no..] and, when boot is 1, out[1..].
(def- adm_c_load ((b (slice u8)) (o i64) (nl i64) (bl i64) (out (ptr u8 mut)) (eo i64) (no i64) (boot i64)) -> i64
  (local-buf s 512)
  (let ((m i64 (+ 16 nl))
        (e i64 (+ 16 (+ nl bl)))
        (i i64 0))
    (while (<= i (- e 8))
      (put-u64! s (bit-and i 504) (load-u64 b (+ o i)))
      (set! i (+ i 8)))
    (while (< i e)
      (put! s (bit-and i 511) (at b (+ o i)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i e)
      (put! out
        (cond
          ((< i 16) (+ eo i))
          ((< i m) (+ no (- i 16)))
          (t (+ 1 (- i m))))
        (at s (bit-and i 511)))
      (set! i (+ i 1)))
    (put! out (+ eo 16) 0)
    (put! out (+ no nl) 0)
    (if (= boot 1) (put! out (+ 1 bl) 0))
    (return 0)))

;; The caller has checked the minimum length. Compare magic and version together, then check the CRC32C trailer.
(def- adm_c_frame ((b (slice u8)) (magic i64)) -> i64
  (let ((n i64 (- (len b) 4)))
    (if (!= (load-u64 b 0) (bit-or magic 4294967296)) (return 0))
    (slice-sub body b 0 n)
    (return (if (= (load-u32 b n) (call-leaf adm_hc_crc32c_hw body)) 1 0))))

;; 1 iff b holds the edition id ed at o and the nl-byte name nm after it, and both are valid. Equal strings are valid
;; together, so only the expected ones are checked.
(def- adm_c_owner ((b (slice u8)) (o i64) (nl i64) (ed (ptr u8)) (nm (ptr u8))) -> i64
  (if (or (!= (call-leaf adm_c_hex ed 0) 16) (!= (call-leaf adm_c_enc nm 0) nl)) (return 0))
  (return (bit-and (call-leaf adm_c_same b o 16 ed) (call-leaf adm_c_same b (+ o 16) nl nm))))

;; AdmCreationRec {mode, cls, heap_budget @8, ed_id @16, enc_name @33} to magic(4) ver(4) mode cls pad(2) budget(8)
;; name-len(2) ed-id(16) name crc(4).
(def- adm_c_put_creation ((magic i64) (rec (ptr u8)) (out (slice u8 mut)) (olen (ptr u8 mut))) -> i64
  (if (or (ptr-null? rec) (slice-null? out) (ptr-null? olen)) (return -1))
  (let ((m i64 (at rec 0)) (c i64 (at rec 1)) (hb i64 (call-leaf adm_c_rd rec 8 8)) (nl i64 (call-leaf adm_c_enc rec 33)))
    (if (or (< nl 0) (!= (call-leaf adm_c_hex rec 16) 16) (= (call-leaf adm_c_dur m c) 0)
            (u> (- hb 1) 1152921504606846974))
      (return -1))
    (return (call-leaf adm_c_store magic (bit-or (bit-or m (shl c 8)) (shl hb 32)) (bit-or (shr hb 32) (shl nl 32)) 22
                       rec 16 33 nl 0 out olen))))

;; Inverse of adm_c_put_creation, or ADM_ERR_BAD_RECORD.
(def- adm_c_get_creation ((magic i64) (b (slice u8)) (ed (ptr u8)) (nm (ptr u8)) (out (ptr u8 mut))) -> i64
  (let ((n i64 (len b)))
    (if (or (slice-null? b) (ptr-null? ed) (ptr-null? nm) (ptr-null? out) (< n 43) (> n 282)) (return -2))
    (let ((mc i64 (load-u32 b 8)) (hb i64 (load-u64 b 12)) (nl i64 (load-u16 b 20)))
      (if (or (!= n (+ 42 nl)) (= (call-leaf adm_c_dur (bit-and mc 255) (shr mc 8)) 0)
              (u> (- hb 1) 1152921504606846974) (= (call-leaf adm_c_frame b magic) 0)
              (= (call-leaf adm_c_owner b 22 nl ed nm) 0))
        (return -2))
      (call-leaf adm_c_load b 22 nl 0 out 16 33 0)
      (call-leaf adm_c_wr out 0 2 mc)
      (call-leaf adm_c_wr out 8 8 hb)
      (return 0))))

;; .created record (ADMK).
(def adm_admk_encode ((rec (ptr u8)) (out (slice u8 mut)) (olen (ptr u8 mut))) -> i64
  (return (call-leaf adm_c_put_creation 0x4b4d4441 rec out olen)))
(def adm_admk_decode ((b (slice u8)) (ed (ptr u8)) (nm (ptr u8)) (out (ptr u8 mut))) -> i64
  (return (call-leaf adm_c_get_creation 0x4b4d4441 b ed nm out)))

;; .stable record (ADMT).
(def adm_admt_encode ((rec (ptr u8)) (out (slice u8 mut)) (olen (ptr u8 mut))) -> i64
  (return (call-leaf adm_c_put_creation 0x544d4441 rec out olen)))
(def adm_admt_decode ((b (slice u8)) (ed (ptr u8)) (nm (ptr u8)) (out (ptr u8 mut))) -> i64
  (return (call-leaf adm_c_get_creation 0x544d4441 b ed nm out)))

;; .destroying record (ADMD): AdmDestroyRec {mode, cls, ed_id @2, enc_name @19} to magic(4) ver(4) mode cls pad(2)
;; name-len(2) ed-id(16) name crc(4).
(def adm_admd_encode ((rec (ptr u8)) (out (slice u8 mut)) (olen (ptr u8 mut))) -> i64
  (if (or (ptr-null? rec) (slice-null? out) (ptr-null? olen)) (return -1))
  (let ((m i64 (at rec 0)) (c i64 (at rec 1)) (nl i64 (call-leaf adm_c_enc rec 19)))
    (if (or (< nl 0) (!= (call-leaf adm_c_hex rec 2) 16) (= (call-leaf adm_c_dur m c) 0))
      (return -1))
    (return (call-leaf adm_c_store 0x444d4441 (bit-or (bit-or m (shl c 8)) (shl nl 32)) 0 14 rec 2 19 nl 0 out olen))))

;; Inverse of adm_admd_encode, or ADM_ERR_BAD_RECORD.
(def adm_admd_decode ((b (slice u8)) (ed (ptr u8)) (nm (ptr u8)) (out (ptr u8 mut))) -> i64
  (let ((n i64 (len b)))
    (if (or (slice-null? b) (ptr-null? ed) (ptr-null? nm) (ptr-null? out) (< n 35) (> n 274)) (return -2))
    (let ((mc i64 (load-u32 b 8)) (nl i64 (load-u16 b 12)))
      (if (or (!= n (+ 34 nl)) (= (call-leaf adm_c_dur (bit-and mc 255) (shr mc 8)) 0)
              (= (call-leaf adm_c_frame b 0x444d4441) 0) (= (call-leaf adm_c_owner b 14 nl ed nm) 0))
        (return -2))
      (call-leaf adm_c_load b 14 nl 0 out 2 19 0)
      (call-leaf adm_c_wr out 0 2 mc)
      (return 0))))

;; .write-failed record (ADMF): AdmWriteFailedRec {boot_known, boot_id @1, ed_id @130, enc_name @147} to magic(4) ver(4)
;; known pad(3) name-len(2) boot-len(2) ed-id(16) name boot-id crc(4). An unknown boot must have an empty id.
(def adm_admf_encode ((rec (ptr u8)) (out (slice u8 mut)) (olen (ptr u8 mut))) -> i64
  (if (or (ptr-null? rec) (slice-null? out) (ptr-null? olen)) (return -1))
  (let* ((k i64 (if (= (at rec 0) 0) 0 1)) (nl i64 (call-leaf adm_c_enc rec 147))
         (bl i64 (if (= k 1) (call-leaf adm_c_boot rec 1) (if (= (at rec 1) 0) 0 -1))))
    (if (or (< nl 0) (< bl 0) (!= (call-leaf adm_c_hex rec 130) 16)) (return -1))
    (return (call-leaf adm_c_store 0x464d4441 (bit-or k (bit-or (shl nl 32) (shl bl 48))) 0 16 rec 130 147 nl bl
                       out olen))))

;; 1 iff b[o..o+n) is a boot id (see adm_c_boot_ok).
(def- adm_c_boot_in ((b (slice u8)) (o i64) (n i64)) -> i64
  (let ((i i64 0) (w i64 0))
    (if (> n 128) (return 0))
    (while (< i n)
      (let ((c i64 (at b (+ o i))))
        (if (or (> c 127) (= (bit-and (shr (if (< c 64) 576284830442979328 576460745995190270) (bit-and c 63)) 1) 0))
          (return 0))
        (if (< i 8) (set! w (bit-or w (shl c (shl i 3))))))
      (set! i (+ i 1)))
    (return (call-leaf adm_c_boot_ok n w))))

;; Inverse of adm_admf_encode, or ADM_ERR_BAD_RECORD.
(def adm_admf_decode ((b (slice u8)) (ed (ptr u8)) (nm (ptr u8)) (out (ptr u8 mut))) -> i64
  (let ((n i64 (len b)))
    (if (or (slice-null? b) (ptr-null? ed) (ptr-null? nm) (ptr-null? out) (< n 37) (> n 404)) (return -2))
    (let ((k i64 (load-u32 b 8)) (nl i64 (load-u16 b 12)) (bl i64 (load-u16 b 14)))
      (if (or (!= n (+ 36 (+ nl bl))) (> k 1) (= (call-leaf adm_c_frame b 0x464d4441) 0)
              (= (call-leaf adm_c_owner b 16 nl ed nm) 0)
              (= (if (= k 0) (if (= bl 0) 1 0) (call-leaf adm_c_boot_in b (+ 32 nl) bl)) 0))
        (return -2))
      (call-leaf adm_c_load b 16 nl bl out 130 147 1)
      (put! out 0 (bit-and k 255))
      (return 0))))

;; Validate a 64 KiB ADMN v1 slot and fill AdmSlotHeader {gen, mode @8, cls @9, heap_budget @16}, or
;; ADM_ERR_BAD_RECORD. A budget outside 0..2^60-1 reads as -1.
(def adm_admn_slot_header ((b (slice u8)) (out (ptr u8 mut))) -> i64
  (if (or (slice-null? b) (ptr-null? out) (!= (len b) 65536)) (return -2))
  (let ((gen i64 (load-u64 b 8)) (mc i64 (load-u16 b 16)) (hb i64 (load-u64 b 20)))
    (if (or (u> (- gen 1) 1152921504606846974) (= (call-leaf adm_c_dur (bit-and mc 255) (shr mc 8)) 0)
            (= (call-leaf adm_c_frame b 0x4e4d4441) 0))
      (return -2))
    (call-leaf adm_c_wr out 0 8 gen)
    (call-leaf adm_c_wr out 8 2 mc)
    (call-leaf adm_c_wr out 16 8 (if (u> hb 1152921504606846975) -1 hb))
    (return 0)))

;; ---------------------------------------------------------------------------
;; Section 5: /proc/self/mountinfo durability class
;; ---------------------------------------------------------------------------

;; Offset of byte c in s[i..e), or e.
(def- adm_c_find ((s (slice u8)) (i i64) (e i64) (c i64)) -> i64
  (let ((p i64 i))
    (while (and (< p e) (!= (at s p) c)) (set! p (+ p 1)))
    (return p)))

;; Next space-delimited token of s[i..e) as start << 32 | end; start = e when there is none.
(def- adm_c_tok ((s (slice u8)) (i i64) (e i64)) -> i64
  (let ((p i64 i))
    (while (and (< p e) (= (at s p) 32)) (set! p (+ p 1)))
    (return (bit-or (shl p 32) (call-leaf adm_c_find s p e 32)))))

;; Token number k (1 = the first) of s[i..e), in the same form.
(def- adm_c_nth ((s (slice u8)) (i i64) (e i64) (k i64)) -> i64
  (let ((tk i64 i) (j i64 0))
    (while (< j k)
      (set! tk (call-leaf adm_c_tok s (bit-and tk 4294967295) e))
      (set! j (+ j 1)))
    (return tk)))

;; 1 iff s[b..e) is the canonical decimal of v.
(def- adm_c_num ((s (slice u8)) (b i64) (e i64) (v u64)) -> i64
  (let ((p i64 e) (r i64 v))
    (if (or (>= b e) (and (= (at s b) 48) (> (- e b) 1))) (return 0))
    (while (> p b)
      (set! p (- p 1))
      (let ((q i64 (udiv r 10)))
        (if (!= (at s p) (+ 48 (- r (* q 10)))) (return 0))
        (set! r q)))
    (return (if (= r 0) 1 0))))

;; 1 iff the token tk is the canonical decimal pair "maj:min".
(def- adm_c_dev ((s (slice u8)) (tk i64) (maj i64) (min i64)) -> i64
  (let* ((b i64 (shr tk 32)) (e i64 (bit-and tk 4294967295)) (c i64 (call-leaf adm_c_find s b e 58)))
    (if (>= c e) (return 0))
    (return (bit-and (call-leaf adm_c_num s b c maj) (call-leaf adm_c_num s (+ c 1) e min)))))

;; 1 iff the n >= 8 bytes at s[off..] are a word: w0 its first 8 bytes, w2 its last 8, and w1 bytes 8..15 when n > 16.
(def- adm_c_word ((s (slice u8)) (off i64) (n i64) (w0 i64) (w1 i64) (w2 i64)) -> i64
  (if (or (!= (load-u64 s off) w0) (!= (load-u64 s (+ off (- n 8))) w2)) (return 0))
  (return (if (or (<= n 16) (= (load-u64 s (+ off 8)) w1)) 1 0)))

;; 1 iff the comma-separated token tk has the n-byte option (w0, w1, w2; see adm_c_word), or it and a ":" suffix when
;; colon is 1.
(def- adm_c_opt ((s (slice u8)) (tk i64) (colon i64) (n i64) (w0 i64) (w1 i64) (w2 i64)) -> i64
  (let ((p i64 (shr tk 32)) (e i64 (bit-and tk 4294967295)))
    (while (<= p e)
      (let* ((q i64 (call-leaf adm_c_find s p e 44)) (r i64 (+ p n)))
        (if (and (<= r q) (= (call-leaf adm_c_word s p n w0 w1 w2) 1))
          (if (or (= r q) (and (= colon 1) (= (at s r) 58))) (return 1)))
        (set! p (+ q 1))))
    (return 0)))

;; The option test over the mount options a and the superblock options b.
(def- adm_c_opts ((s (slice u8)) (a i64) (b i64) (colon i64) (n i64) (w0 i64) (w1 i64) (w2 i64)) -> i64
  (return (bit-or (call-leaf adm_c_opt s a colon n w0 w1 w2) (call-leaf adm_c_opt s b colon n w0 w1 w2))))

;; One mount line s[i..e) under 2048 bytes: 0 = another device, 1 = power-safe ext4 or f2fs, -1 = anything unproven.
(def- adm_c_mount ((s (slice u8)) (i i64) (e i64) (maj i64) (min i64)) -> i64
  (let ((tk i64 (call-leaf adm_c_nth s i e 3)))
    (if (= (call-leaf adm_c_dev s tk maj min) 0) (return 0))
    (let* ((a i64 (call-leaf adm_c_nth s (bit-and tk 4294967295) e 3)) (u i64 a))
      (while (or (!= (- (bit-and u 4294967295) (shr u 32)) 1) (!= (at s (shr u 32)) 45) (= u a))
        (set! u (call-leaf adm_c_tok s (bit-and u 4294967295) e))
        (if (>= (shr u 32) e) (return -1)))
      (let* ((f i64 (call-leaf adm_c_tok s (bit-and u 4294967295) e))
             (b i64 (call-leaf adm_c_nth s (bit-and f 4294967295) e 2)) (fs i64 (shr f 32)))
        ;; nobarrier or barrier=0 breaks ext4 and f2fs alike.
        (if (or (>= (shr b 32) e) (!= (- (bit-and f 4294967295) fs) 4)
                (= (call-leaf adm_c_opts s a b 0 9 0x6569727261626f6e 0 0x726569727261626f) 1)
                (= (call-leaf adm_c_opts s a b 0 9 0x3d72656972726162 0 0x303d726569727261) 1))
          (return -1))
        (if (= (load-u32 s fs) 0x34747865) (return 1)) ; ext4
        ;; f2fs without checkpoint=disable[:...] and with fsync_mode=posix or fsync_mode=strict.
        (if (or (!= (load-u32 s fs) 0x73663266)
                (= (call-leaf adm_c_opts s a b 1 18 0x696f706b63656863 0x62617369643d746e 0x656c62617369643d) 1))
          (return -1))
        (return (if (= (bit-or (call-leaf adm_c_opts s a b 0 16 0x6f6d5f636e797366 0 0x7869736f703d6564)
                               (call-leaf adm_c_opts s a b 0 17 0x6f6d5f636e797366 0x63697274733d6564
                                          0x7463697274733d65)) 1)
                  1 -1))))))

;; End of the line at i: the offset of its newline, or -1 when the text ends first or the line has a NUL or CR. Eight
;; bytes at a time while none is below 14.
(def- adm_c_eol ((s (slice u8)) (i i64)) -> i64
  (let ((p i64 i) (n i64 (len s)))
    (while (< p n)
      (if (<= p (- n 8))
        (let ((w i64 (load-u64 s p)))
          (if (= (bit-and (bit-and (- w 0x0e0e0e0e0e0e0e0e) (bit-not w)) 0x8080808080808080) 0)
            (progn (set! p (+ p 8)) (continue)))))
      (let ((c i64 (at s p)))
        (if (= c 10) (return p))
        (if (or (= c 0) (= c 13)) (return -1)))
      (set! p (+ p 1)))
    (return -1)))

;; Durability class of device maj:min from mountinfo text: 2 (power) iff the device is listed and every listing is a
;; power-safe mount, else 1 (term). Text over 4 MiB, a NUL or CR, a cut last line, or an overlong line naming the
;; device all fail closed to 1.
(def adm_hc_parse_mountinfo_class ((s (slice u8)) (maj u64) (min u64)) -> i64
  (let ((n i64 (len s)) (i i64 0) (r i64 1))
    (if (or (slice-null? s) (u> n 4194304) (u> maj 1152921504606846975) (u> min 1152921504606846975)) (return 1))
    (while (< i n)
      (let ((e i64 (call-leaf adm_c_eol s i)))
        (if (< e 0) (return 1))
        (if (>= (- e i) 2048)
          (let ((tk i64 i))
            (while (< (shr tk 32) e)
              (set! tk (call-leaf adm_c_tok s (bit-and tk 4294967295) e))
              (if (= (call-leaf adm_c_dev s tk maj min) 1) (return 1))))
          (let ((k i64 (call-leaf adm_c_mount s i e maj min)))
            (if (< k 0) (return 1))
            (if (= k 1) (set! r 2))))
        (set! i (+ e 1))))
    (return r)))
