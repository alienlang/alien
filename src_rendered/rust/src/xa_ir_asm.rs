// [Alien pure view (rust) | 546 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of string chunks, label names, or mnemonics used across IR and assembler passes.
pub type XaIrStrList = Vec<String>;

/// List of fixnum integers used for register indices, opcodes, and packed byte chunks.
pub type XaIrIntList = Vec<i64>;

/// Pair of strings for two-part assembler and label records.
pub type XaIrStrPair = (String, String);

/// Pair of fixnum integers for offset/size and code/data records.
pub type XaIrIntPair = (i64, i64);

/// String-to-integer map alias for assembler label and symbol tables.
pub type XaIrIdMap = HashMap<String, i64>;

/// String membership set alias for assembler label and routine tables.
pub type XaIrStrSet = HashMap<String, bool>;

/// Construct an ELF emission result bundling hex text, byte size, code/data sizes, and resolved label map.
pub fn make_xa_elfres(xaerhex: String, xaerbytes: i64, xaercode: i64, xaerdata: i64, xaerlabels: Val) -> Vec<Val> {
    vec![xaerhex, xaerbytes, xaercode, xaerdata, xaerlabels]
}

/// Extract the hex-encoded ELF image string from an ELF emission result.
pub fn xa_elfres_xaerhex(item: Vec<Val>) -> String {
    nth(0, item)
}

/// Extract the total ELF file byte length from an ELF emission result.
pub fn xa_elfres_xaerbytes(item: Vec<Val>) -> i64 {
    nth(1, item)
}

/// Extract the .text machine-code byte length from an ELF emission result.
pub fn xa_elfres_xaercode(item: Vec<Val>) -> i64 {
    nth(2, item)
}

/// Extract the .data section byte length from an ELF emission result.
pub fn xa_elfres_xaerdata(item: Vec<Val>) -> i64 {
    nth(3, item)
}

/// Extract the final label-to-vaddr map from an ELF emission result.
pub fn xa_elfres_xaerlabels(item: Vec<Val>) -> Val {
    nth(4, item)
}

/// Concatenate two strings using Stage-0-safe fixed-arity cat.
pub fn xa_cat2(s1: String, s2: String) -> String {
    concat(s1, s2)
}

/// Concatenate three strings using Stage-0-safe fixed-arity cat.
pub fn xa_cat3(s1: String, s2: String, s3: String) -> String {
    concat(s1, s2, s3)
}

/// Concatenate four strings without variadic cat overhead in Stage-0.
pub fn xa_cat4(s1: String, s2: String, s3: String, s4: String) -> String {
    concat(s1, concat(s2, s3, s4))
}

/// Concatenate five strings via nested fixed-arity cat calls for Stage-0 compatibility.
pub fn xa_cat5(s1: String, s2: String, s3: String, s4: String, s5: String) -> String {
    concat(s1, xa_cat4(s2, s3, s4, s5))
}

/// Pairwise-merge adjacent strings in one O(n) pass so tree-joining avoids quadratic copying.
pub fn xa_join_pass(xs: XaIrStrList, acc: XaIrStrList) -> XaIrStrList {
    if xs.is_none() {
        reverse(acc)
    } else if tail(xs).is_none() {
        reverse(cons(head(xs), acc))
    } else {
        let merged = concat(head(xs), nth(1, xs));
        xa_join_pass(tail(tail(xs)), cons(merged, acc))
    }
}

/// Concatenate a list of string chunks in O(n log n) via repeated pairwise merges.
pub fn xa_join_chunks(xs: XaIrStrList) -> String {
    if xs.is_none() {
        ""
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        xa_join_chunks(xa_join_pass(xs, None))
    }
}

/// Reverse an accumulated string-chunk list and join it via balanced pairwise concatenation.
pub fn xa_join_rev(revxs: XaIrStrList) -> String {
    xa_join_chunks(reverse(revxs))
}

/// Prepend elements in reverse order, processing pairs of elements per tail-loop iteration.
pub fn xa_rev_prepend(xs: Vec<Val>, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let rest = tail(xs);
        let out = cons(head(xs), acc);
        if rest.is_none() {
            out
        } else {
            xa_rev_prepend(tail(rest), cons(head(rest), out))
        }
    }
}

/// Append two lists, copying only the first rather than building and then copying its reversal.
pub fn xa_append_fast(xs: Vec<Val>, ys: Vec<Val>) -> Vec<Val> {
    append(xs, ys)
}

/// Tail-recursive list-length counter used by IR and Alien-S validation.
pub fn xa_list_len_loop(xs: Vec<Val>, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else {
        xa_list_len_loop(tail(xs), al_wrap((acc + 1)))
    }
}

/// Compute the length of a proper list in O(n) without risking Stage-0 stack overflow.
pub fn xa_list_len(xs: Vec<Val>) -> i64 {
    xa_list_len_loop(xs, 0)
}

/// Abort compilation with an explicit diagnostic when an unknown x86-64 IR mnemonic is encountered.
pub fn xa_op_id_bad(op: String) -> i64 {
    panic!("{}", concat("Unknown IR opcode: ", op));
}

/// Map 'a'-prefixed x86-64 IR mnemonics (add/and/adc/ascii/align/SSE add) to dense integer opcode IDs.
pub fn xa_op_id_a(op: String) -> i64 {
    if (op == "add-ri") {
        11
    } else if (op == "add-rr") {
        23
    } else if (op == "and-ri") {
        31
    } else if (op == "and-rr") {
        26
    } else if (op == "adc-rr") {
        29
    } else if (op == "ascii") {
        48
    } else if (op == "align8") {
        50
    } else if (op == "align16") {
        51
    } else if (op == "addsd-xx") {
        86
    } else if (op == "addpd-xx") {
        99
    } else if (op == "addss-xx") {
        118
    } else if (op == "addps-xx") {
        169
    } else {
        xa_op_id_bad(op)
    }
}

/// Map 'c'-prefixed x86-64 IR mnemonics (cmp/call/cpuid/cqo/cmovcc/FP conversions) to opcode IDs.
pub fn xa_op_id_c(op: String) -> i64 {
    if (op == "cmp-ri") {
        10
    } else if (op == "cmp-rr") {
        22
    } else if (op == "call") {
        9
    } else if (op == "call-r") {
        59
    } else if (op == "cpuid") {
        103
    } else if (op == "cqo") {
        52
    } else if (op == "cmovcc") {
        76
    } else if (op == "cvtsi2sd-xr") {
        92
    } else if (op == "cvttsd2si-rx") {
        93
    } else if (op == "cvtss2sd-xx") {
        116
    } else if (op == "cvtsd2ss-xx") {
        117
    } else {
        xa_op_id_bad(op)
    }
}

/// Map the primary 'm'-prefixed x86-64 IR mov/movzx mnemonics to dense integer opcode IDs.
pub fn xa_op_id_m(op: String) -> i64 {
    if (op == "mov-rr") {
        1
    } else if (op == "mov-rm") {
        2
    } else if (op == "mov-mr") {
        3
    } else if (op == "mov-ri") {
        4
    } else if (op == "mov-rrip") {
        16
    } else if (op == "mov-ripr") {
        17
    } else if (op == "mov-mr8") {
        39
    } else if (op == "movzx-rm8") {
        38
    } else if (op == "movzx-rx8") {
        40
    } else if (op == "mov-xr8") {
        41
    } else if (op == "mov-rx32") {
        42
    } else {
        xa_op_id_m2(op)
    }
}

/// Map extended 'm'-prefixed IR mnemonics (indexed/32-bit/16-bit/TLS/SSE/mul) to opcode IDs.
pub fn xa_op_id_m2(op: String) -> i64 {
    if (op == "mov-xr32") {
        43
    } else if (op == "mov-rx64") {
        44
    } else if (op == "mov-xr64") {
        45
    } else if (op == "mov-rr32") {
        56
    } else if (op == "mov-rgs") {
        70
    } else if (op == "mov-gsr") {
        71
    } else if (op == "mul-r") {
        63
    } else if (op == "movq-xr") {
        79
    } else if (op == "movq-rx") {
        80
    } else if (op == "movdqu-xm") {
        81
    } else if (op == "mulsd-xx") {
        88
    } else if (op == "mulpd-xx") {
        100
    } else if (op == "movsd-xx") {
        94
    } else if (op == "movsd-xm") {
        95
    } else if (op == "movsd-mx") {
        96
    } else if (op == "movupd-xm") {
        97
    } else if (op == "movupd-mx") {
        98
    } else if (op == "movss-xm") {
        114
    } else if (op == "movss-mx") {
        115
    } else if (op == "mulss-xx") {
        119
    } else if (op == "mulps-xx") {
        170
    } else if (op == "movsxd-rx32") {
        120
    } else if (op == "mov-rm32") {
        135
    } else if (op == "mov-mr32") {
        136
    } else if (op == "movzx-rb") {
        141
    } else if (op == "mov-mi64") {
        142
    } else if (op == "movsx-rm16") {
        143
    } else if (op == "mov-mr16") {
        144
    } else if (op == "movsx-rr") {
        145
    } else if (op == "mov-gsi64") {
        150
    } else if (op == "movdqu-mx") {
        151
    } else if (op == "movdqa-xx") {
        152
    } else {
        xa_op_id_bad(op)
    }
}

/// Map 'p'-prefixed IR mnemonics (push/pop/popcnt/pause/SSE/SSSE3 packed ops) to dense opcode IDs.
pub fn xa_op_id_p(op: String) -> i64 {
    if (op == "push") {
        18
    } else if (op == "pop") {
        19
    } else if (op == "push-i") {
        20
    } else if (op == "popcnt-rr") {
        69
    } else if (op == "pause") {
        75
    } else if (op == "pcmpeqb-xx") {
        82
    } else if (op == "por-xx") {
        83
    } else if (op == "pmovmskb-rx") {
        84
    } else if (op == "punpcklqdq-xx") {
        85
    } else if (op == "punpckhqdq-xx") {
        153
    } else if (op == "paddd-xx") {
        154
    } else if (op == "pshufd-xxi") {
        155
    } else if (op == "pshufb-xx") {
        156
    } else if (op == "palignr-xxi") {
        157
    } else if (op == "pxor-xx") {
        168
    } else {
        xa_op_id_bad(op)
    }
}

/// Map 's'-prefixed IR mnemonics (sub/sbb/shifts/syscall/SSE scalar/setcc/SHA-NI) to opcode IDs.
pub fn xa_op_id_s(op: String) -> i64 {
    if (op == "sub-ri") {
        12
    } else if (op == "sub-rr") {
        24
    } else if (op == "sbb-rr") {
        30
    } else if (op == "shl-ri") {
        34
    } else if (op == "shr-ri") {
        35
    } else if (op == "sar-ri") {
        36
    } else if (op == "syscall") {
        53
    } else if (op == "shl-rcl") {
        57
    } else if (op == "shr-rcl") {
        58
    } else if (op == "sar-rcl") {
        67
    } else if (op == "subsd-xx") {
        87
    } else if (op == "sqrtsd-xx") {
        90
    } else if (op == "setcc") {
        140
    } else if (op == "sha256rnds2-xx") {
        158
    } else if (op == "sha256msg1-xx") {
        159
    } else if (op == "sha256msg2-xx") {
        160
    } else {
        xa_op_id_bad(op)
    }
}

/// Map primary AVX/AVX2/FMA 'v'-prefixed f64 and vzeroupper IR mnemonics to opcode IDs.
pub fn xa_op_id_v(op: String) -> i64 {
    if (op == "vzeroupper") {
        105
    } else if (op == "vmovupd-ym") {
        106
    } else if (op == "vmovupd-my") {
        107
    } else if (op == "vaddpd-yyy") {
        108
    } else if (op == "vmulpd-yyy") {
        109
    } else if (op == "vfmadd231pd-yyy") {
        110
    } else if (op == "vfmadd231sd-xxx") {
        161
    } else if (op == "vbroadcastsd-ym") {
        111
    } else if (op == "vextractf128-xyi") {
        112
    } else if (op == "vpxor-yyy") {
        113
    } else {
        xa_op_id_v2(op)
    }
}

/// Map secondary AVX/AVX2/FMA 'v'-prefixed f32 and packed-integer IR mnemonics to opcode IDs.
pub fn xa_op_id_v2(op: String) -> i64 {
    if (op == "vmovups-ym") {
        121
    } else if (op == "vmovups-my") {
        122
    } else if (op == "vaddps-yyy") {
        123
    } else if (op == "vmulps-yyy") {
        124
    } else if (op == "vfmadd231ps-yyy") {
        125
    } else if (op == "vfmadd231ss-xxx") {
        162
    } else if (op == "vbroadcastss-ym") {
        126
    } else if (op == "vmovdqu-ym") {
        127
    } else if (op == "vmovdqu-my") {
        128
    } else if (op == "vpaddd-yyy") {
        129
    } else if (op == "vpmulld-yyy") {
        130
    } else if (op == "vpcmpeqb-yyy") {
        131
    } else if (op == "vpmovmskb-ry") {
        132
    } else if (op == "vpbroadcastb-yx") {
        133
    } else if (op == "vcvtps2pd-ym") {
        134
    } else if (op == "vmovapd-yy") {
        164
    } else if (op == "vbroadcastsd-yx") {
        165
    } else if (op == "vbroadcastss-yx") {
        166
    } else if (op == "vcvtps2pd-yx") {
        167
    } else if (op == "vpmovsxdq-ym") {
        171
    } else if (op == "vpaddq-yyy") {
        172
    } else if (op == "vpmovsxdq-yx") {
        173
    } else if (op == "vpor-yyy") {
        174
    } else if (op == "vfmadd213pd-yyy") {
        175
    } else if (op == "vfmadd213ps-yyy") {
        176
    } else {
        xa_op_id_bad(op)
    }
}

/// Dispatch an IR mnemonic string (or passthrough integer ID) by first byte to its numeric opcode.
pub fn xa_op_id(op: Val) -> i64 {
    if numberp(op) {
        op
    } else if (op.len() == 0) {
        panic!("{}", "Empty IR opcode");
    } else {
        match al_at(op, 0) {
            97 => {
                xa_op_id_a(op)
            }
            98 => {
                if (op == "bsf-rr") {
                    78
                } else if (op == "bsr-rr") {
                    139
                } else if (op == "bswap32") {
                    138
                } else {
                    xa_op_id_bad(op)
                }
            }
            99 => {
                xa_op_id_c(op)
            }
            100 => {
                if (op == "div-r") {
                    65
                } else if (op == "divsd-xx") {
                    89
                } else {
                    xa_op_id_bad(op)
                }
            }
            105 => {
                if (op == "imul-rr") {
                    37
                } else if (op == "imul-r") {
                    64
                } else if (op == "idiv-r") {
                    66
                } else if (op == "imul-rri") {
                    77
                } else {
                    xa_op_id_bad(op)
                }
            }
            106 => {
                if (op == "jcc") {
                    5
                } else if (op == "jcc-s") {
                    6
                } else if (op == "jmp") {
                    7
                } else if (op == "jmp-s") {
                    8
                } else if (op == "jmp-r") {
                    60
                } else {
                    xa_op_id_bad(op)
                }
            }
            108 => {
                if (op == "label") {
                    0
                } else if (op == "lea-rm") {
                    14
                } else if (op == "lea-rip") {
                    15
                } else if (op == "lea-sib") {
                    148
                } else if (op == "lock-xadd-mr") {
                    72
                } else if (op == "lock-xchg-mr") {
                    73
                } else if (op == "lock-cmpxchg-mr") {
                    74
                } else {
                    xa_op_id_bad(op)
                }
            }
            109 => {
                xa_op_id_m(op)
            }
            110 => {
                if (op == "neg-r") {
                    61
                } else if (op == "not-r") {
                    62
                } else {
                    xa_op_id_bad(op)
                }
            }
            111 => {
                if (op == "or-rr") {
                    25
                } else if (op == "or-ri") {
                    32
                } else {
                    xa_op_id_bad(op)
                }
            }
            112 => {
                xa_op_id_p(op)
            }
            113 => {
                if (op == "quad-data") {
                    46
                } else if (op == "quad-label") {
                    47
                } else {
                    xa_op_id_bad(op)
                }
            }
            114 => {
                if (op == "ret") {
                    21
                } else if (op == "rep-movsb") {
                    54
                } else if (op == "rep-movsq") {
                    55
                } else if (op == "rdtsc") {
                    68
                } else if (op == "ror-ri32") {
                    137
                } else {
                    xa_op_id_bad(op)
                }
            }
            115 => {
                xa_op_id_s(op)
            }
            116 => {
                if (op == "test-ri") {
                    13
                } else if (op == "test-rr") {
                    28
                } else {
                    xa_op_id_bad(op)
                }
            }
            117 => {
                if (op == "ucomisd-xx") {
                    91
                } else if (op == "unpcklpd-xx") {
                    101
                } else if (op == "unpckhpd-xx") {
                    102
                } else {
                    xa_op_id_bad(op)
                }
            }
            118 => {
                xa_op_id_v(op)
            }
            120 => {
                if (op == "xor-rr") {
                    27
                } else if (op == "xor-rr32") {
                    163
                } else if (op == "xor-ri") {
                    33
                } else if (op == "xgetbv") {
                    104
                } else {
                    xa_op_id_bad(op)
                }
            }
            122 => {
                if (op == "zero-bytes") {
                    49
                } else {
                    xa_op_id_bad(op)
                }
            }
            _ => {
                xa_op_id_bad(op)
            }
        }
    }
}

/// Tail-recursively convert any string-head IR instructions into dense numeric-opcode form.
pub fn xa_norm_insts_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if numberp(op) {
            xa_norm_insts_loop(tail(xs), cons(ins, acc))
        } else {
            let nins = cons(xa_op_id(op), tail(ins));
            xa_norm_insts_loop(tail(xs), cons(nins, acc))
        }
    }
}

/// Fast-path scan checking whether an instruction list still contains string mnemonics needing normalization.
pub fn xa_has_str_op_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if numberp(head(head(xs))).is_none() {
        true
    } else {
        xa_has_str_op_p(tail(xs))
    }
}

/// Normalize an IR stream to numeric opcodes only if any string mnemonics are present.
pub fn xa_norm_insts(xs: Val) -> Val {
    if xa_has_str_op_p(xs).is_none() {
        xs
    } else {
        xa_norm_insts_loop(xs, None)
    }
}

/// Prepend a zero-operand x86-64 IR instruction onto a reverse instruction accumulator.
pub fn xa_op0(op: Val, acc: Val) -> Val {
    cons(vec![xa_op_id(op)], acc)
}

/// Prepend a one-operand x86-64 IR instruction onto a reverse instruction accumulator.
pub fn xa_op1(op: Val, x: Val, acc: Val) -> Val {
    cons(vec![xa_op_id(op), x], acc)
}

/// Prepend a two-operand x86-64 IR instruction onto a reverse instruction accumulator.
pub fn xa_op2(op: Val, x: Val, y: Val, acc: Val) -> Val {
    cons(vec![xa_op_id(op), x, y], acc)
}

/// Prepend a three-operand x86-64 IR instruction onto a reverse instruction accumulator.
pub fn xa_op3(op: Val, x: Val, y: Val, z: Val, acc: Val) -> Val {
    cons(vec![xa_op_id(op), x, y, z], acc)
}

/// Detect symbols with the 'xa-' prefix so xa-asm/xa-emit pass helper calls through unchanged.
pub fn xa_asm_is_xa_sym_p(s: Val) -> Val {
    if symbolp(s).is_none() {
        None
    } else {
        let st = string_downcase(s.to_string());
        (
            (st.len() >= 3) &&
            ((&st[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-")
        )
    }
}

/// Reject nested xa-asm/xa-emit/xa-cmod-upd/xa-fnctx-upd macros inside instruction pipelines.
pub fn xa_asm_forbid_nested_p(s: Val) -> Val {
    if symbolp(s).is_none() {
        None
    } else {
        let st = string_downcase(s.to_string());
        ((st == "xa-asm") || ((st == "xa-emit") || ((st == "xa-cmod-upd") || (st == "xa-fnctx-upd"))))
    }
}

/// Verify an S-expression operand list is nil-terminated before macro-expanding IR steps.
pub fn xa_asm_proper_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xa_asm_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Lower one xa-asm step into a threaded xa-op0..3 call or pass through a valid xa-* helper.
pub fn xa_asm_step(op: Val) -> Val {
    if (symbolp(op) && (!op.is_none()) && (!(al_eq(op, true)))) {
        if al_truthy(xa_asm_forbid_nested_p(op)) {
            panic!("{}", concat("xa-asm: nested macro step not allowed: ", op.to_string()));
        } else {
            op
        }
    } else if (pairp(op) && al_truthy(xa_asm_is_xa_sym_p(head(op)))) {
        if al_truthy(xa_asm_forbid_nested_p(head(op))) {
            panic!("{}", concat("xa-asm: nested macro step not allowed: ", head(op).to_string()));
        } else {
            op
        }
    } else if (pairp(op) && symbolp(head(op)) && al_truthy(xa_asm_proper_list_p(tail(op)))) {
        let mn = string_downcase(head(op).to_string());
        let id = xa_op_id(mn);
        let args = tail(op);
        let n = xa_list_len(args);
        if (n == 0) {
            vec![sym("xa-op0"), id]
        } else if (n == 1) {
            vec![sym("xa-op1"), id, nth(0, args)]
        } else if (n == 2) {
            vec![sym("xa-op2"), id, nth(0, args), nth(1, args)]
        } else if (n == 3) {
            vec![sym("xa-op3"), id, nth(0, args), nth(1, args), nth(2, args)]
        } else {
            panic!("{}", concat("xa-asm: invalid operand count for ", mn));
        }
    } else {
        panic!("{}", "xa-asm: invalid instruction form");
    }
}

/// Tail-recursively expand every step in an xa-asm body into a list of ->> pipeline forms.
pub fn xa_asm_steps_loop(ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_asm_steps_loop(tail(ops), cons(xa_asm_step(head(ops)), acc))
    }
}

/// Compile-time macro threading x86-64 IR instructions onto a reverse accumulator via ->>.
// macro
pub fn xa_asm(acc: Val, ops: Val) -> Val {
    cons(sym("->>"), cons(acc, xa_asm_steps_loop(ops, None)))
}

/// Lower one xa-emit step into an xa-cmod-emit call or pass through a valid xa-* module helper.
pub fn xa_emit_step(op: Val) -> Val {
    if (symbolp(op) && (!op.is_none()) && (!(al_eq(op, true)))) {
        if al_truthy(xa_asm_forbid_nested_p(op)) {
            panic!("{}", concat("xa-emit: nested macro step not allowed: ", op.to_string()));
        } else {
            op
        }
    } else if (pairp(op) && al_truthy(xa_asm_is_xa_sym_p(head(op)))) {
        if al_truthy(xa_asm_forbid_nested_p(head(op))) {
            panic!("{}", concat("xa-emit: nested macro step not allowed: ", head(op).to_string()));
        } else {
            op
        }
    } else if (pairp(op) && symbolp(head(op)) && al_truthy(xa_asm_proper_list_p(tail(op)))) {
        let mn = string_downcase(head(op).to_string());
        let id = xa_op_id(mn);
        let args = tail(op);
        let n = xa_list_len(args);
        if (n > 4) {
            panic!("{}", concat("xa-emit: invalid operand count for ", mn));
        } else {
            vec![sym("xa-cmod-emit"), cons(sym("list"), cons(id, args))]
        }
    } else {
        panic!("{}", "xa-emit: invalid instruction form");
    }
}

/// Tail-recursively expand every step in an xa-emit body into a list of ->> pipeline forms.
pub fn xa_emit_steps_loop(ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_emit_steps_loop(tail(ops), cons(xa_emit_step(head(ops)), acc))
    }
}

/// Compile-time macro threading x86-64 IR instructions directly onto a compiler module state via ->>.
// macro
pub fn xa_emit(mod_: Val, ops: Val) -> Val {
    cons(sym("->>"), cons(mod_, xa_emit_steps_loop(ops, None)))
}

/// (xa-sys-fn-onto NAME PARAMS BODY ACC) lowers a routine body (the registry-gated public entry point; the ungated
/// emitter xa-sys-emit-routine is for the registry path and the frontend selftest only) to the SAME instruction list `xa-asm` builds (same
/// opcodes, same labels), so it can replace hand-written (xa-asm acc (mov-rr ..) ...) lists byte for byte. ACC is the
/// LAST argument, so it also works as a step inside (xa-asm acc ...) / (->> acc ...). PARAMS and BODY are quoted data
/// (quasiquote for computed label names); BODY = ATTR... STMT...
///   NAME    "label" (no '.')               PARAMS  ((local reg) ...)  locals are bound to EXPLICIT registers
///   ATTR    (result reg) (clobbers reg...) (may-gc)   -- no register allocator: the programmer names registers
/// Statements: (set D E) E = reg|int|(load64 p off)|(load8 p off)|(lea p off)|(tls off)|(sym "l")|(sym-val "l");
///   (store64 p off v) (store8 p off v) (tls-store off v); (add|sub|and|or|xor|shl|shr|sar|mul D X); (cmp A B) (test A B);
///   32-bit: (set D (load32 P OFF)) = zero-extending mov r32,[m]; (store32 P OFF V); (ror32 D N<32); (bswap32 D)
///   atomics: (lock-xadd P OFF V) (lock-xchg P OFF V) (lock-cmpxchg P OFF V)  [lock xadd/xchg/cmpxchg qword [P+OFF], V; xadd/xchg write V, cmpxchg compares with and writes rax, flags are usable by jump-if]
///   (neg r) (not r) (shl-cl r) (shr-cl r) (sar-cl r) (mul-wide r) (imul-wide r) (div r) (idiv r) (cqo) (cmov CC D S)
///   (mul3 D S IMM32) (adc D S) (sbb D S) (rep-movsb) (jump-if sign|nosign T) (sign flag after test/arith)
///   (mov32 D S) (syscall) (push r) (pop r) (call-r r [nogc]) (jump-r r [nogc]);
///   indexed memory: (set D (load64x B I)) (set D (load8x B I)) (set D (load32x B I)) (store64x B I V) (store8x B I V) (store32x B I V)  [B + I*8 / B + I / B + I*4];
///   leaf frame: (frame-enter N) ... (frame-leave)  (push rbp; mov rbp,rsp; sub rsp,N ; rbp-relative -N..-8);
///   (alloca N D) scratch below the frame, address in D; (falls-into "next") continue into the next registered routine;
///   (jump T) (jump-if CC T) (call T) (tail-call T) (label L) (entry "global-alias") (ret) (prologue N RAW) (epilogue)
///   (epilogue-tail T) (reg local rN) (extern "name" gc|nogc|fatal) (raw (ir-op operand...));  T = "name" strings
///   (if (CC A B) (then S...) [(else S...)]) (while (CC A B) S...) (loop S...) (break) (continue) (break-if (CC A B))
/// CC = eq ne ult uge ule ugt lt ge le gt ovf (jcc o).  (jump-r r fatal): unchecked noreturn indirect jump, allowed in a frame.  Registers: rax rcx rdx rbx rsp rbp rsi rdi r8..r15, heap-ptr=r12, heap-limit=r13.
/// WHAT THIS IS: an authoring discipline for TRUSTED compiler source, i.e. a lint that catches the classes of mistakes
/// found in review. It is NOT a security boundary and makes no claim against hostile input (its input is the
/// compiler's own runtime source), and it is not a verifier of the emitted machine code.
/// ENFORCED (each item has regression tests in xa-sys-selftest; nothing else is claimed):
///  * shapes and operand ranges for every op, raw included: register operands 0..15, shift counts 0..63,
///    displacements / compare / arithmetic immediates 32-bit, mov-ri constants in [-2^63, 2^64), no floats;
///  * targets: every call/jump target is a known runtime ABI (xa-sys-abi-*, or an (extern ...) declared at the top
///    level BEFORE its first use) or a label of this routine (labels must start with NAME. ; generated labels cannot
///    be jumped to); unknown targets are rejected;
///  * may-gc: a call/jump to a GC-capable routine (table, any rt_alloc*/rt_gc*/*_alloc* global name, extern gc, and
///    every indirect call-r/jump-r unless written (... nogc), which is an ASSERTION nobody checks) is rejected unless
///    the routine is marked (may-gc). The nogc/fatal ABI entries (tables, and the externs of every routine in
///    xa-sys-ported-routines; xa-sys-fn-onto refuses unregistered routines) are machine-checked by xa-sys-selftest
///    against the emitted runtime call graph, where call-r/jmp-r count as reaching the allocator. rt_fatal and
///    rt_sb_unwind_cstr are axiomatic noreturn roots. NOT checked: that a (may-gc) routine spills and reloads its
///    live pointers, and that caller-saved registers are not live across a call;
///  * clobbers: a written callee-saved register (rbx rsp rbp r12-r15) must be listed in (clobbers ...) (caller-saved
///    ones are rejected in the list). Implicit effects (mul/div/cqo write rax/rdx, syscall rax/rcx/r11, shifts read
///    cl, div reads rdx:rax) are recorded but have NO effect on any check: implicit reads and writes are unchecked;
///  * structured stack discipline: push/pop depth is tracked per path (unreachable paths do not contribute), pop
///    needs a push, depth must be 0 at ret/external jumps/tail-calls/epilogues (local jumps and labels carry a recorded depth, all paths must agree), if arms and loop exits must agree and
///    loop bodies must balance. rsp (and rbp in a prologued routine) may appear only as a destination, a memory base
///    or a compare operand: copying or combining it into another register is rejected for EVERY op, stores with base
///    rsp and lea of rsp are rejected. A routine that writes rsp directly needs (clobbers rsp) and is then on its own;
///  * reachability: a statement after a terminator (ret/jump/tail-call/epilogue/epilogue-tail/jump-r/break/continue/
///    call to a fatal routine) is rejected until the next label, and a routine whose end is reachable is rejected;
///  * frames: (prologue N RAW) appears once at the top level (never inside if/while/loop, never after an (entry) or
///    (frame-enter)); only straight-line FRAMELESS code may precede it (no label/entry, empty push stack, no jump/call/
///    address-of a label of this routine, no write to a callee-saved register without (clobbers ...), no memory access
///    through rbp, which would be the caller's frame); a jump to a machine-checked fatal ABI routine is allowed from
///    inside a frame; (jump-r r fatal) is an UNCHECKED author assertion that every target never returns; N in 3..4096, RAW a multiple of 8
///    (existing hand asm does not 16-byte align frames); rbp is never written; DIRECT rbp-relative accesses (sys and
///    raw) must hit the local slots -40 .. -(8*(N+1)+RAW); ret and any jump/tail-call to a non-local target are
///    rejected in a prologued routine (use (epilogue) / (epilogue-tail T), T outside the routine); the epilogue must
///    be present, and code after it is unreachable. (frame-enter N) is the same discipline for the plain leaf frame
///    (window -N .. -8, left by frame-leave); indexed accesses with an rbp base inside a frame are rejected, and the
///    address (alloca N D) returns is NOT tracked. NOT checked: pointers derived with (lea rbp ..) and then moved or
///    offset through another register;
///  * labels: local labels start with NAME. , no duplicates, no NAME.L<digits>; entry aliases are global, unique and
///    never after a prologue; a routine may not redefine a label already in ACC; routine names may not contain '.'.
///    A collision with a label of a hand-written routine emitted LATER is detected only by the selftest (duplicate
///    labels in the emitted runtime).
/// NOT checked: the PARAMS registers and (result r) are documentation plus local-name aliases (distinct registers
/// required); `raw` accepts only the same whitelist of straight-line ops as the statements; stack depth, memory
/// safety and machine-code correctness are otherwise the author's responsibility.
/// Generated labels are NAME.L<n> with a per-routine counter (deterministic).
/// Map Alien-S register names (rax..r15 plus heap-ptr=r12, heap-limit=r13) to hardware numbers 0..15.
pub fn xa_sys_reg_num(nm: Val) -> Val {
    if (nm == "rax") {
        0
    } else if (nm == "rcx") {
        1
    } else if (nm == "rdx") {
        2
    } else if (nm == "rbx") {
        3
    } else if (nm == "rsp") {
        4
    } else if (nm == "rbp") {
        5
    } else if (nm == "rsi") {
        6
    } else if (nm == "rdi") {
        7
    } else if (nm == "r8") {
        8
    } else if (nm == "r9") {
        9
    } else if (nm == "r10") {
        10
    } else if (nm == "r11") {
        11
    } else if (nm == "r12") {
        12
    } else if (nm == "r13") {
        13
    } else if (nm == "r14") {
        14
    } else if (nm == "r15") {
        15
    } else if (nm == "heap-ptr") {
        12
    } else if (nm == "heap-limit") {
        13
    } else {
        None
    }
}

/// Convert a non-boolean symbol into its lowercased Alien-S identifier string, or nil otherwise.
pub fn xa_sys_sym_name(x: Val) -> Val {
    if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        string_downcase(x.to_string())
    } else {
        None
    }
}

/// Check that an Alien-S numeric literal is a non-float fixnum within the 63-bit signed range.
pub fn xa_sys_int_p(v: Val) -> Val {
    (numberp(v) && ((!f64p(v)) && ((v >= -4611686018427387904) && (v <= 4611686018427387903))))
}

/// Validate that an Alien-S immediate or displacement fits in a signed 32-bit x86-64 encoding.
pub fn xa_sys_i32_p(v: Val) -> Val {
    (if al_truthy(xa_sys_int_p(v)) { ((v >= -2147483648) && (v <= 2147483647)) } else { None })
}

/// Validate that an Alien-S 64-bit shift count is an integer in 0..63.
pub fn xa_sys_shift_p(v: Val) -> Val {
    (if al_truthy(xa_sys_int_p(v)) { ((v >= 0) && (v <= 63)) } else { None })
}

/// Validate that an integer register operand is a valid x86-64 GPR index 0..15.
pub fn xa_sys_reg_p(v: Val) -> Val {
    (if al_truthy(xa_sys_int_p(v)) { ((v >= 0) && (v <= 15)) } else { None })
}

/// Validate that an Alien-S 64-bit immediate fits in [-2^63, 2^64) and is not an f64.
pub fn xa_sys_i64_p(v: Val) -> Val {
    (
        numberp(v) &&
        ((!f64p(v)) && ((v >= (0 - (2147483648 * 4294967296))) && (v < (4294967296 * 4294967296))))
    )
}

/// Test whether a string begins with a given prefix without allocating slices when too short.
pub fn xa_sys_prefix_p(str1: String, pfx: String) -> bool {
    (
        (str1.len() >= pfx.len()) &&
        ((&str1[0..pfx.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)
    )
}

/// Linear substring search used to classify Alien-S label names and allocator patterns.
pub fn xa_sys_contains_loop(str1: String, pat: String, i: i64) -> bool {
    if ((i + pat.len()) > str1.len()) {
        None
    } else if ((&str1[i..(i + pat.len())] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pat) {
        true
    } else {
        xa_sys_contains_loop(str1, pat, (i + 1))
    }
}

/// Verify that a label suffix consists solely of ASCII decimal digits (for NAME.L<n> reservation).
pub fn xa_sys_digits_p(str1: String, i: i64) -> bool {
    if (i >= str1.len()) {
        true
    } else if ((al_at(str1, i) >= 48) && (al_at(str1, i) <= 57)) {
        xa_sys_digits_p(str1, (i + 1))
    } else {
        None
    }
}

/// Detect labels matching the compiler-reserved NAME.L<digits> pattern so user labels cannot collide.
pub fn xa_sys_gen_name_p(nm: String, pfx: String) -> bool {
    if al_truthy(xa_sys_prefix_p(nm, concat(pfx, ".L"))) {
        (if (nm.len() > (pfx.len() + 2)) { xa_sys_digits_p(nm, (pfx.len() + 2)) } else { None })
    } else {
        None
    }
}

/// Look up a local register alias in the Alien-S parameter/reg association list.
pub fn xa_sys_env_find(env: Vec<Val>, nm: String) -> Val {
    if env.is_none() {
        None
    } else if (head(head(env)) == nm) {
        nth(1, head(env))
    } else {
        xa_sys_env_find(tail(env), nm)
    }
}

/// Resolve an Alien-S register symbol through local aliases first, then hardware register names.
pub fn xa_sys_reg_of(x: Val, env: Vec<Val>) -> Val {
    let nm = xa_sys_sym_name(x);
    if nm.is_none() {
        None
    } else {
        let b = xa_sys_env_find(env, nm);
        if b.is_none() {
            xa_sys_reg_num(nm)
        } else {
            b
        }
    }
}

/// Linear membership test over Alien-S keyword, ABI, register, and label lists.
pub fn xa_sys_memq<A>(x: A, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == x) {
        true
    } else {
        xa_sys_memq(x, tail(xs))
    }
}

/// Tail-recursively reverse-append a prefix list onto a tail list for Alien-S state updates.
pub fn xa_sys_revapp<A>(acc: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if acc.is_none() {
        tail_2
    } else {
        xa_sys_revapp(tail(acc), cons(head(acc), tail_2))
    }
}

/// compile state: (steps ctr err env written may-gc loops used defined pro prefix clobbers externs epilogue
///                 frame-bytes depth reachable nest window-top falls-into label-depth-table rbp-unframed-use)   [slots 0..21]
/// Slots added after the original layout are NAMED (never a bare literal, so two features cannot silently share one):
/// xa-sys-slot-falls = 19, xa-sys-slot-ldepth = 20, xa-sys-slot-rbpuse = 21 (set when memory is addressed through rbp with no frame yet); xa-sys-state-size is the length of the initial state in xa-sys-compile.
/// tests/alien_s_selftest.aln asserts the names are distinct, in range, and that no bare 19/20 slot index appears here.
/// Named index (19) of the falls-into target slot in the 22-element Alien-S compile state.
pub fn xa_sys_slot_falls() -> Val {
    19
}

/// Named index (20) of the local-label push-depth table in the Alien-S compile state.
pub fn xa_sys_slot_ldepth() -> Val {
    20
}

/// Named index (21) recording unframed rbp memory reads so a later prologue rejects them.
pub fn xa_sys_slot_rbpuse() -> Val {
    21
}

/// Named index (22) recording an explicit (caller-frame lo hi) window for frameless rbp stores.
pub fn xa_sys_slot_cframe() -> Val {
    22
}

/// Expected tuple length (23) of the Alien-S compile state vector, verified by selftest.
pub fn xa_sys_state_size() -> Val {
    23
}

/// Tail-recursively rebuild the Alien-S compile state list with one slot replaced.
pub fn xa_sys_st_set_loop(xs: Val, i: Val, v: Val, k: Val, acc: Val) -> Val {
    if (k == i) {
        xa_sys_revapp(acc, cons(v, tail(xs)))
    } else {
        xa_sys_st_set_loop(tail(xs), i, v, (k + 1), cons(head(xs), acc))
    }
}

/// Functionally update a single numbered slot in the immutable Alien-S compile state.
pub fn xa_sys_st_set(st: Val, i: Val, v: Val) -> Val {
    xa_sys_st_set_loop(st, i, v, 0, None)
}

/// Record the first Alien-S lint/compile error in state slot 2 while preserving earlier errors.
pub fn xa_sys_err(st: Val, msg: Val) -> Val {
    if (nth(2, st)).is_none() {
        xa_sys_st_set(st, 2, msg)
    } else {
        st
    }
}

/// Prepend one lowered IR step or frame marker onto the Alien-S state's step list.
pub fn xa_sys_emit(st: Val, step: Val) -> Val {
    xa_sys_st_set(st, 0, cons(step, nth(0, st)))
}

/// Build a zero-operand numeric-opcode IR instruction list for Alien-S emission.
pub fn xa_sys_op0(mn: Val) -> Val {
    vec![xa_op_id(mn)]
}

/// Build a one-operand numeric-opcode IR instruction list for Alien-S emission.
pub fn xa_sys_op1(mn: Val, a: Val) -> Val {
    vec![xa_op_id(mn), a]
}

/// Build a two-operand numeric-opcode IR instruction list for Alien-S emission.
pub fn xa_sys_op2(mn: Val, a: Val, b: Val) -> Val {
    vec![xa_op_id(mn), a, b]
}

/// Build a three-operand numeric-opcode IR instruction list for Alien-S emission.
pub fn xa_sys_op3(mn: Val, a: Val, b: Val, c: Val) -> Val {
    vec![xa_op_id(mn), a, b, c]
}

/// Verify an Alien-S form is a proper nil-terminated list before inspecting its head or length.
pub fn xa_sys_proper_p(f: Val) -> Val {
    xa_asm_proper_list_p(f)
}

/// Extract the lowercased operator name of a well-formed Alien-S S-expression statement.
pub fn xa_sys_head(f: Val) -> Val {
    if (pairp(f) && al_truthy(xa_sys_proper_p(f))) {
        xa_sys_sym_name(head(f))
    } else {
        None
    }
}

/// label operand: a string (build computed names with quasiquote/cat in the calling emitter), else nil
pub fn xa_sys_lbl_op(x: Val) -> Val {
    if stringp(x) {
        x
    } else {
        None
    }
}

/// Format a deterministic per-routine generated control-flow label NAME.L<n>.
pub fn xa_sys_gen_label(st: Val, n: Val) -> Val {
    concat(nth(10, st), ".L", n.to_string())
}

/// ---- known routine ABIs ----
/// "gc" = may allocate / collect; "nogc" = never reaches rt_alloc/rt_gc; "fatal" = never returns to its caller
/// (error exit). Every nogc and fatal entry is machine-checked against the emitted runtime by xa-sys-selftest;
/// the two roots are axioms (rt_fatal prints and exit_group(1)s or unwinds to a catch frame; rt_sb_unwind_cstr
/// restores the sandbox host context). A routine may also declare (extern "x" nogc|fatal|gc) in its own body: the
/// selftest verifies the registered routines' nogc/fatal externs the same way.
/// Return the built-in table of runtime routines known to allocate or trigger GC.
pub fn xa_sys_abi_gc_names() -> Val {
    vec![
        "rt_alloc",
        "rt_alloc_big",
        "rt_alloc_cell",
        "rt_alloc_clo",
        "rt_alloc_large",
        "rt_alloc_retry",
        "rt_alloc_slow",
        "rt_gc",
        "rt_gc_copy",
        "rt_gc_chkmin",
        "rt_gc_major",
        "rt_gc_msz",
        "rt_b_cons",
        "rt_cons_slow"
    ]
}

/// Return the built-in table of runtime helpers machine-checked to never reach GC.
pub fn xa_sys_abi_nogc_names() -> Val {
    vec![
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_cadr",
        "rt_b_cddr",
        "rt_b_caar",
        "rt_b_cdar",
        "rt_ret_nil",
        "rt_ret_t"
    ]
}

/// Return the axiomatic noreturn fatal error roots (rt_fatal and rt_sb_unwind_cstr).
pub fn xa_sys_abi_fatal_roots() -> Val {
    vec!["rt_fatal", "rt_sb_unwind_cstr"]
}

/// Return built-in error helper routines machine-checked to never return to callers.
pub fn xa_sys_abi_fatal_helpers() -> Val {
    vec![
        "rt_err_pair",
        "rt_sandbox_fuel_err",
        "rt_bytes_notstr",
        "rt_prim_oob",
        "rt_io_err",
        "rt_os_notstr",
        "rt_sandbox_mem_err",
        "rt_ux_notnum"
    ]
}

/// Heuristically classify any rt_alloc*, rt_gc*, or *_alloc* runtime label as GC-capable.
pub fn xa_sys_gc_by_name_p(nm: Val) -> Val {
    al_or(
        xa_sys_prefix_p(nm, "rt_alloc"),
        || al_or(xa_sys_prefix_p(nm, "rt_gc"), || xa_sys_contains_loop(nm, "_alloc", 0))
    )
}

/// Look up a routine's static GC/nogc/fatal ABI classification from the built-in tables.
pub fn xa_sys_abi_static(nm: Val) -> Val {
    if al_truthy(xa_sys_memq(nm, xa_sys_abi_gc_names())) {
        "gc"
    } else if al_truthy(xa_sys_memq(nm, xa_sys_abi_fatal_roots())) {
        "fatal"
    } else if al_truthy(xa_sys_gc_by_name_p(nm)) {
        "gc"
    } else if al_truthy(xa_sys_memq(nm, xa_sys_abi_nogc_names())) {
        "nogc"
    } else if al_truthy(xa_sys_memq(nm, xa_sys_abi_fatal_helpers())) {
        "fatal"
    } else {
        None
    }
}

/// Look up a routine's ABI classification from per-routine (extern ...) declarations.
pub fn xa_sys_abi_extern(nm: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == nm) {
        nth(1, head(xs))
    } else {
        xa_sys_abi_extern(nm, tail(xs))
    }
}

/// Resolve a target label's effective ABI class (static tables first, then local externs).
pub fn xa_sys_abi_of(nm: Val, st: Val) -> Val {
    let g = xa_sys_abi_static(nm);
    if g.is_none() {
        xa_sys_abi_extern(nm, nth(12, st))
    } else {
        g
    }
}

/// Reject calls or jumps to GC-capable routines unless the enclosing Alien-S routine declares (may-gc).
pub fn xa_sys_check_gc(st: Val, g: Val, what: Val) -> Val {
    if ((g == "gc") && (nth(5, st)).is_none()) {
        xa_sys_err(st, concat("call to GC-capable routine ", what, " from a routine not marked (may-gc)"))
    } else {
        st
    }
}

/// Test whether a label string belongs to the current Alien-S routine (prefixed with NAME.).
pub fn xa_sys_local_p(x: Val, st: Val) -> Val {
    xa_sys_prefix_p(x, concat(nth(10, st), "."))
}

/// register a call/jump target (local labels are never classified by name)
pub fn xa_sys_target_st(x: Val, st: Val) -> Val {
    if (!stringp(x)) {
        xa_sys_err(st, "bad call/jump target")
    } else if al_truthy(xa_sys_local_p(x, st)) {
        xa_sys_st_set(st, 7, cons(x, nth(7, st)))
    } else {
        let g = xa_sys_abi_of(x, st);
        if g.is_none() {
            xa_sys_st_set(st, 7, cons(x, nth(7, st)))
        } else {
            xa_sys_check_gc(st, g, x)
        }
    }
}

/// Validate and return a call/jump target operand string for Alien-S emission.
pub fn xa_sys_target_op(x: Val) -> Val {
    xa_sys_lbl_op(x)
}

/// ---- condition codes ----
/// Translate an Alien-S condition keyword (eq/ult/lt/ovf/...) to the x86-64 IR condition code.
pub fn xa_sys_cc(nm: Val) -> Val {
    if (nm == "eq") {
        "e"
    } else if (nm == "ne") {
        "ne"
    } else if (nm == "ult") {
        "b"
    } else if (nm == "uge") {
        "ae"
    } else if (nm == "ule") {
        "be"
    } else if (nm == "ugt") {
        "a"
    } else if (nm == "lt") {
        "l"
    } else if (nm == "ge") {
        "ge"
    } else if (nm == "le") {
        "le"
    } else if (nm == "gt") {
        "g"
    } else if (nm == "ovf") {
        "o"
    } else {
        None
    }
}

/// Translate an Alien-S condition keyword to its negated x86-64 IR condition code for branch inversion.
pub fn xa_sys_cc_inv(nm: Val) -> Val {
    if (nm == "eq") {
        "ne"
    } else if (nm == "ne") {
        "e"
    } else if (nm == "ult") {
        "ae"
    } else if (nm == "uge") {
        "b"
    } else if (nm == "ule") {
        "a"
    } else if (nm == "ugt") {
        "be"
    } else if (nm == "lt") {
        "ge"
    } else if (nm == "ge") {
        "l"
    } else if (nm == "le") {
        "g"
    } else if (nm == "gt") {
        "le"
    } else if (nm == "ovf") {
        "no"
    } else {
        None
    }
}

/// Validate that a raw condition-code string is one of the 14 supported x86-64 Jcc/CMOVcc codes.
pub fn xa_sys_cc_raw_p(c: Val) -> Val {
    xa_sys_memq(c, vec!["o", "no", "b", "ae", "e", "ne", "be", "a", "s", "ns", "l", "ge", "le", "g"])
}

/// ---- the single checked instruction emitter (statements and raw both go through it) ----
/// operand roles: r register, i 32-bit imm, I 64-bit imm, d 32-bit displacement, s shift 0..63, t 32-bit tls offset,
/// l label string, c condition-code string
pub fn xa_sys_spec(mn: Val) -> Val {
    if (mn == "mov-rr") {
        "rr"
    } else if (mn == "mov-ri") {
        "rI"
    } else if (mn == "mov-rm") {
        "rrd"
    } else if (mn == "mov-mr") {
        "rdr"
    } else if (mn == "mov-mr8") {
        "rdr"
    } else if (mn == "movzx-rm8") {
        "rrd"
    } else if (mn == "lea-rm") {
        "rrd"
    } else if (mn == "lea-rip") {
        "rl"
    } else if (mn == "mov-rrip") {
        "rl"
    } else if (mn == "mov-rgs") {
        "rt"
    } else if (mn == "mov-gsr") {
        "tr"
    } else if (mn == "mov-rm32") {
        "rrd"
    } else if (mn == "mov-mr32") {
        "rdr"
    } else if al_truthy(xa_sys_memq(mn, vec!["lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"])) {
        "rdr"
    } else if (mn == "ror-ri32") {
        "rk"
    } else if (mn == "bswap32") {
        "r"
    } else if al_truthy(xa_sys_memq(mn, vec!["mov-rx64", "mov-xr64", "movzx-rx8", "mov-xr8", "mov-rx32", "mov-xr32"])) {
        "rrr"
    } else {
        xa_sys_spec2(mn)
    }
}

/// Return the operand-role format string for ALU, shift, unary, and zero-operand Alien-S ops.
pub fn xa_sys_spec2(mn: Val) -> Val {
    if al_truthy(xa_sys_memq(mn, vec!["add-ri", "sub-ri", "and-ri", "or-ri", "xor-ri", "cmp-ri", "test-ri"])) {
        "ri"
    } else if al_truthy(xa_sys_memq(mn, vec![
        "add-rr",
        "sub-rr",
        "and-rr",
        "or-rr",
        "xor-rr",
        "cmp-rr",
        "test-rr",
        "imul-rr",
        "mov-rr32",
        "popcnt-rr",
        "bsf-rr",
        "bsr-rr",
        "adc-rr",
        "sbb-rr"
    ])) {
        "rr"
    } else if al_truthy(xa_sys_memq(mn, vec!["shl-ri", "shr-ri", "sar-ri"])) {
        "rs"
    } else if (mn == "imul-rri") {
        "rri"
    } else if (mn == "cmovcc") {
        "crr"
    } else if al_truthy(xa_sys_memq(mn, vec![
        "neg-r",
        "not-r",
        "push",
        "pop",
        "shl-rcl",
        "shr-rcl",
        "sar-rcl",
        "mul-r",
        "imul-r",
        "div-r",
        "idiv-r",
        "call-r",
        "jmp-r"
    ])) {
        "r"
    } else if al_truthy(xa_sys_memq(mn, vec!["cqo", "syscall", "rep-movsb"])) {
        ""
    } else {
        None
    }
}

/// Validate one lowered operand against its single-character role code (r/i/I/d/s/k/t/l/c).
pub fn xa_sys_arg_bad(c: Val, a: Val) -> Val {
    if (c == "r") {
        (!al_truthy(xa_sys_reg_p(a)))
    } else if (c == "i") {
        (!al_truthy(xa_sys_i32_p(a)))
    } else if (c == "I") {
        (!al_truthy(xa_sys_i64_p(a)))
    } else if (c == "d") {
        (!al_truthy(xa_sys_i32_p(a)))
    } else if (c == "s") {
        (!al_truthy(xa_sys_shift_p(a)))
    } else if (c == "k") {
        (!(al_truthy(xa_sys_shift_p(a)) && (a <= 31)))
    } else if (c == "t") {
        (!al_truthy(xa_sys_i32_p(a)))
    } else if (c == "l") {
        (!stringp(a))
    } else if (c == "c") {
        (!(stringp(a) && al_truthy(xa_sys_cc_raw_p(a))))
    } else {
        true
    }
}

/// Scan lowered operands against an op's spec string, returning the first failing index or nil.
pub fn xa_sys_args_bad_at(spec: Val, args: Val, i: Val) -> Val {
    if args.is_none() {
        if (i == spec.len()) {
            None
        } else {
            i
        }
    } else if (i >= spec.len()) {
        i
    } else if al_truthy(xa_sys_arg_bad((&spec[i..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), head(args))) {
        i
    } else {
        xa_sys_args_bad_at(spec, tail(args), (i + 1))
    }
}

/// write class: which registers an op writes
pub fn xa_sys_first_write_ops() -> Val {
    vec![
        "mov-rr",
        "mov-ri",
        "mov-rm",
        "movzx-rm8",
        "lea-rm",
        "lea-rip",
        "mov-rrip",
        "mov-rgs",
        "add-ri",
        "add-rr",
        "sub-ri",
        "sub-rr",
        "and-ri",
        "and-rr",
        "or-ri",
        "or-rr",
        "xor-ri",
        "xor-rr",
        "shl-ri",
        "shr-ri",
        "sar-ri",
        "imul-rr",
        "imul-rri",
        "neg-r",
        "not-r",
        "pop",
        "shl-rcl",
        "shr-rcl",
        "sar-rcl",
        "mov-rr32",
        "popcnt-rr",
        "bsf-rr",
        "bsr-rr",
        "mov-rx64",
        "movzx-rx8",
        "mov-rx32",
        "mov-rm32",
        "ror-ri32",
        "bswap32",
        "adc-rr",
        "sbb-rr"
    ]
}

/// Return the list of hardware register indices (explicit and implicit) modified by an IR instruction.
pub fn xa_sys_writes(mn: Val, args: Val) -> Val {
    if al_truthy(xa_sys_memq(mn, xa_sys_first_write_ops())) {
        vec![head(args)]
    } else if (mn == "cmovcc") {
        vec![nth(1, args)]
    } else if al_truthy(xa_sys_memq(mn, vec!["lock-xadd-mr", "lock-xchg-mr"])) {
        vec![nth(2, args)]
    } else if (mn == "lock-cmpxchg-mr") {
        vec![0]
    } else if al_truthy(xa_sys_memq(mn, vec!["mul-r", "imul-r", "div-r", "idiv-r"])) {
        vec![0, 2]
    } else if (mn == "cqo") {
        vec![2]
    } else if (mn == "rep-movsb") {
        vec![1, 6, 7]
    } else if (mn == "syscall") {
        vec![0, 1, 11]
    } else {
        None
    }
}

/// Mark every register in a write list as modified in the Alien-S compile state.
pub fn xa_sys_written_all(st: Val, rs: Val) -> Val {
    if rs.is_none() {
        st
    } else {
        xa_sys_written_all(xa_sys_written(st, head(rs)), tail(rs))
    }
}

/// Record a modified register and reject writes to rbp once a prologue/frame is active.
pub fn xa_sys_written(st: Val, r: Val) -> Val {
    if ((r == 5) && al_truthy(nth(9, st))) {
        xa_sys_err(st, "writes rbp inside a routine with a prologue (the frame pointer is fixed)")
    } else if al_truthy(xa_sys_memq(r, nth(4, st))) {
        st
    } else {
        xa_sys_st_set(st, 4, cons(r, nth(4, st)))
    }
}

/// memory roles: (base-index off-index kind)
pub fn xa_sys_memrole(mn: Val) -> Val {
    if (mn == "mov-rm") {
        vec![1, 2, "load"]
    } else if (mn == "movzx-rm8") {
        vec![1, 2, "load"]
    } else if (mn == "mov-mr") {
        vec![0, 1, "store"]
    } else if (mn == "mov-mr8") {
        vec![0, 1, "store"]
    } else if (mn == "lea-rm") {
        vec![1, 2, "lea"]
    } else if (mn == "mov-rm32") {
        vec![1, 2, "load"]
    } else if (mn == "mov-mr32") {
        vec![0, 1, "store"]
    } else if al_truthy(xa_sys_memq(mn, vec!["lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"])) {
        vec![0, 1, "store"]
    } else if (mn == "mov-rx64") {
        vec![1, None, "load"]
    } else if (mn == "movzx-rx8") {
        vec![1, None, "load"]
    } else if (mn == "mov-xr64") {
        vec![0, None, "store"]
    } else if (mn == "mov-xr8") {
        vec![0, None, "store"]
    } else if (mn == "mov-rx32") {
        vec![1, None, "load"]
    } else if (mn == "mov-xr32") {
        vec![0, None, "store"]
    } else {
        None
    }
}

/// index of a register operand whose VALUE is copied into another register / pushed
/// Enforce Alien-S memory safety rules: forbid rsp stores/lea, frameless rbp stores/lea (unless caller-frame bounded), and out-of-window or indexed rbp accesses.
pub fn xa_sys_mem_err(what: Val, mn: Val, args: Val, st: Val) -> Val {
    let r = xa_sys_memrole(mn);
    if r.is_none() {
        None
    } else {
        let b = nth(nth(0, r), args);
        let off = (if (nth(1, r)).is_none() { None } else { nth(nth(1, r), args) });
        let k = nth(2, r);
        if ((b == 4) && (k == "store")) {
            concat(what, ": stores through rsp are rejected (the return address lives there)")
        } else if ((b == 4) && (k == "lea")) {
            concat(what, ": lea of rsp is rejected (stack aliasing)")
        } else if ((b == 5) && (nth(9, st)).is_none() && ((k == "store") || (k == "lea"))) {
            let cf = nth(xa_sys_slot_cframe(), st);
            if cf.is_none() {
                concat(what, if (k == "lea") {
                    ": lea through rbp in a frameless routine is rejected (use prologue, frame-enter, or caller-frame)"
                } else {
                    ": stores through rbp in a frameless routine are rejected (use prologue, frame-enter, or caller-frame)"
                })
            } else if off.is_none() {
                concat(what, ": an indexed store with an rbp base in a frameless routine cannot be window-checked (rejected)")
            } else if (!((off >= head(cf)) && (off <= tail(cf)))) {
                concat(what, if (k == "lea") {
                    ": rbp lea offset outside the declared caller-frame window"
                } else {
                    ": rbp store offset outside the declared caller-frame window"
                })
            } else {
                None
            }
        } else if ((b == 5) && al_truthy(nth(9, st)) && off.is_none()) {
            concat(what, ": an indexed access with an rbp base inside a frame cannot be window-checked (rejected)")
        } else if ((b == 5) && al_truthy(nth(9, st)) && (!((off <= nth(18, st)) && (off >= (0 - nth(14, st)))))) {
            concat(what, ": rbp offset outside the prologue's local slots (-40 .. -frame)")
        } else {
            None
        }
    }
}

/// a memory operand based on rbp while no frame exists addresses the CALLER's frame: remember it (a later prologue rejects it)
pub fn xa_sys_note_rbp(mn: Val, args: Val, st: Val) -> Val {
    let r = xa_sys_memrole(mn);
    if ((!r.is_none()) && (nth(nth(0, r), args) == 5) && (nth(9, st)).is_none()) {
        xa_sys_st_set(st, xa_sys_slot_rbpuse(), true)
    } else {
        st
    }
}

/// operand index that is the destination register of OP (nil: none; implicit destinations are not operands)
pub fn xa_sys_dest_idx(mn: Val) -> Val {
    if al_truthy(xa_sys_memq(mn, xa_sys_first_write_ops())) {
        0
    } else if (mn == "cmovcc") {
        1
    } else {
        None
    }
}

/// Recognize flag-only compare/test ops whose register reads do not copy rsp/rbp values.
pub fn xa_sys_compare_op_p(mn: Val) -> Val {
    xa_sys_memq(mn, vec!["cmp-ri", "cmp-rr", "test-ri", "test-rr"])
}

/// STRUCTURAL rule: rsp and rbp may appear as a register operand only as the destination,
/// as a memory base (the memory checks above then apply), in a compare, or (for frameless rbp) in push;
/// every other read is rejected so no op can copy or combine it into another register.
pub fn xa_sys_copy_scan(spec: Val, args: Val, i: Val, mn: Val, st: Val) -> Val {
    if args.is_none() {
        None
    } else if (((&spec[i..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "r") &&
        ((head(args) == 4) || ((head(args) == 5) && (al_truthy(nth(9, st)) || (!(mn == "push"))))) &&
        (!(i == xa_sys_dest_idx(mn))) &&
        (!(al_truthy(xa_sys_memrole(mn)) && (i == nth(0, xa_sys_memrole(mn))))) &&
        (!al_truthy(xa_sys_compare_op_p(mn)))) {
        true
    } else {
        xa_sys_copy_scan(spec, tail(args), (i + 1), mn, st)
    }
}

/// Return an error message if an instruction leaks rsp (or framed rbp) into another register.
pub fn xa_sys_copy_err(what: Val, mn: Val, args: Val, st: Val) -> Val {
    if al_truthy(xa_sys_copy_scan(xa_sys_spec(mn), args, 0, mn, st)) {
        concat(what, ": copying rsp (or rbp in a prologued routine) into another register is rejected")
    } else {
        None
    }
}

/// Update the tracked push/pop stack depth for push/pop ops and reject stack underflow.
pub fn xa_sys_depth_st(mn: Val, st: Val) -> Val {
    if (mn == "push") {
        xa_sys_st_set(st, 15, (nth(15, st) + 1))
    } else if (mn == "pop") {
        if (nth(15, st) <= 0) {
            xa_sys_err(st, "pop without a matching push")
        } else {
            xa_sys_st_set(st, 15, (nth(15, st) - 1))
        }
    } else {
        st
    }
}

/// Single checked Alien-S instruction gateway enforcing spec, ranges, memory, copy, write, and push rules.
pub fn xa_sys_emit_op(what: Val, mn: Val, args: Val, st: Val) -> Val {
    let spec = xa_sys_spec(mn);
    let bad = (if spec.is_none() { None } else { xa_sys_args_bad_at(spec, args, 0) });
    if spec.is_none() {
        xa_sys_err(st, concat(what, ": op ", mn, " is not supported"))
    } else if (!bad.is_none()) {
        xa_sys_err(st, concat(what, ": operand ", bad.to_string(), " of ", mn, " is missing, out of range or has the wrong type"))
    } else if (!(xa_sys_mem_err(what, mn, args, st)).is_none()) {
        xa_sys_err(st, xa_sys_mem_err(what, mn, args, st))
    } else if (!(xa_sys_copy_err(what, mn, args, st)).is_none()) {
        xa_sys_err(st, xa_sys_copy_err(what, mn, args, st))
    } else {
        xa_sys_emit(xa_sys_depth_st(mn, xa_sys_written_all(xa_sys_note_rbp(mn, args, st), xa_sys_writes(mn, args))), cons(xa_op_id(mn), args))
    }
}

/// ---- statements ----
/// Verify that the tracked push/pop stack depth is zero before a frame exit or external transfer.
pub fn xa_sys_need_depth0(st: Val, what: Val) -> Val {
    if (nth(15, st) == 0) {
        None
    } else {
        xa_sys_err(st, concat(what, ": needs an empty push stack (control flow must not depend on stack contents)"))
    }
}

/// Resolve a register or local-alias token against the current Alien-S state environment.
pub fn xa_sys_r(x: Val, st: Val) -> Val {
    xa_sys_reg_of(x, nth(3, st))
}

/// Lower (set D (load64|load32|load8|lea P OFF)) with 32-bit displacement validation.
pub fn xa_sys_h_set_mem(d: Val, mn: Val, e: Val, st: Val) -> Val {
    let p = xa_sys_r(nth(1, e), st);
    let off = nth(2, e);
    if ((xa_list_len(e) == 3) && (!p.is_none()) && numberp(off)) {
        if al_truthy(xa_sys_i32_p(off)) {
            xa_sys_emit_op(xa_sys_head(e), mn, vec![d, p, off], st)
        } else {
            xa_sys_err(st, concat(xa_sys_head(e), ": displacement is not a 32-bit integer"))
        }
    } else {
        xa_sys_err(st, concat(xa_sys_head(e), ": expected (", xa_sys_head(e), " <reg> <int offset>)"))
    }
}

/// Lower indexed memory loads (load64x/load32x/load8x) into scaled SIB IR instructions.
pub fn xa_sys_h_set_idx(d: Val, mn: Val, e: Val, st: Val) -> Val {
    let b = xa_sys_r(nth(1, e), st);
    let i = xa_sys_r(nth(2, e), st);
    if ((xa_list_len(e) == 3) && (!b.is_none()) && (!i.is_none())) {
        xa_sys_emit_op(xa_sys_head(e), mn, vec![d, b, i], st)
    } else {
        xa_sys_err(st, concat(xa_sys_head(e), ": expected (", xa_sys_head(e), " <base reg> <index reg>)"))
    }
}

/// Lower RIP-relative symbol address/value loads (sym/sym-val) into lea-rip or mov-rrip.
pub fn xa_sys_h_set_lbl(d: Val, mn: Val, e: Val, st: Val) -> Val {
    let l = xa_sys_lbl_op(nth(1, e));
    if ((xa_list_len(e) == 2) && (!l.is_none())) {
        xa_sys_emit_op(xa_sys_head(e), mn, vec![d, l], st)
    } else {
        xa_sys_err(st, concat(xa_sys_head(e), ": expected a label"))
    }
}

/// Dispatch compound RHS expressions of (set D ...) covering loads, lea, RIP symbols, and TLS.
pub fn xa_sys_h_set_pair(d: Val, e: Val, st: Val) -> Val {
    let h = xa_sys_head(e);
    if (h == "load64") {
        xa_sys_h_set_mem(d, "mov-rm", e, st)
    } else if (h == "load8") {
        xa_sys_h_set_mem(d, "movzx-rm8", e, st)
    } else if (h == "lea") {
        xa_sys_h_set_mem(d, "lea-rm", e, st)
    } else if (h == "load64x") {
        xa_sys_h_set_idx(d, "mov-rx64", e, st)
    } else if (h == "load8x") {
        xa_sys_h_set_idx(d, "movzx-rx8", e, st)
    } else if (h == "load32x") {
        xa_sys_h_set_idx(d, "mov-rx32", e, st)
    } else if (h == "sym") {
        xa_sys_h_set_lbl(d, "lea-rip", e, st)
    } else if (h == "sym-val") {
        xa_sys_h_set_lbl(d, "mov-rrip", e, st)
    } else if ((h == "tls") && (xa_list_len(e) == 2) && al_truthy(xa_sys_i32_p(nth(1, e)))) {
        xa_sys_emit_op("tls", "mov-rgs", vec![d, nth(1, e)], st)
    } else if (h == "tls") {
        xa_sys_err(st, "tls: expected (tls <32-bit integer offset>)")
    } else if (h == "load32") {
        xa_sys_h_set_mem(d, "mov-rm32", e, st)
    } else {
        xa_sys_err(st, "set: unknown expression op")
    }
}

/// Lower the RHS of (set D E) across 64-bit immediates, compound memory/TLS ops, and registers.
pub fn xa_sys_h_set_expr(d: Val, e: Val, st: Val) -> Val {
    if (numberp(e) || f64p(e)) {
        if al_truthy(xa_sys_i64_p(e)) {
            xa_sys_emit_op("set", "mov-ri", vec![d, e], st)
        } else {
            xa_sys_err(st, "set: immediate must be an integer in [-2^63, 2^64)")
        }
    } else if pairp(e) {
        xa_sys_h_set_pair(d, e, st)
    } else {
        let s = xa_sys_r(e, st);
        if s.is_none() {
            xa_sys_err(st, "set: bad register name")
        } else {
            xa_sys_emit_op("set", "mov-rr", vec![d, s], st)
        }
    }
}

/// Validate and lower an Alien-S (set <reg> <expr>) assignment statement.
pub fn xa_sys_h_set(f: Val, st: Val) -> Val {
    let d = xa_sys_r(nth(1, f), st);
    if (!(xa_list_len(f) == 3)) {
        xa_sys_err(st, "set: expected (set <reg> <expr>)")
    } else if d.is_none() {
        xa_sys_err(st, "set: bad register name")
    } else {
        xa_sys_h_set_expr(d, nth(2, f), st)
    }
}

/// Validate and lower base+disp32 stores and LOCK atomic memory updates (store64/32/8, lock-*).
pub fn xa_sys_h_store(mn: Val, f: Val, st: Val) -> Val {
    let p = xa_sys_r(nth(1, f), st);
    let v = xa_sys_r(nth(3, f), st);
    if (!((xa_list_len(f) == 4) && (!p.is_none()) && numberp(nth(2, f)) && (!v.is_none()))) {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <reg> <int offset> <reg>)"))
    } else if (!(al_truthy(xa_sys_i32_p(nth(2, f))))) {
        xa_sys_err(st, concat(xa_sys_head(f), ": displacement is not a 32-bit integer"))
    } else {
        xa_sys_emit_op(xa_sys_head(f), mn, vec![p, nth(2, f), v], st)
    }
}

/// Validate and lower indexed stores (store64x/store32x/store8x) using base and index registers.
pub fn xa_sys_h_store_idx(mn: Val, f: Val, st: Val) -> Val {
    let b = xa_sys_r(nth(1, f), st);
    let i = xa_sys_r(nth(2, f), st);
    let v = xa_sys_r(nth(3, f), st);
    if ((xa_list_len(f) == 4) && (!b.is_none()) && (!i.is_none()) && (!v.is_none())) {
        xa_sys_emit_op(xa_sys_head(f), mn, vec![b, i, v], st)
    } else {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <base reg> <index reg> <reg>)"))
    }
}

/// Validate and lower a GS-segment TLS store (tls-store <disp32> <reg>).
pub fn xa_sys_h_tls_store(f: Val, st: Val) -> Val {
    let v = xa_sys_r(nth(2, f), st);
    if ((xa_list_len(f) == 3) && al_truthy(xa_sys_i32_p(nth(1, f))) && (!v.is_none())) {
        xa_sys_emit_op("tls-store", "mov-gsr", vec![nth(1, f), v], st)
    } else {
        xa_sys_err(st, "tls-store: expected (tls-store <32-bit integer offset> <reg>)")
    }
}

/// two-operand arithmetic / compare (A op= X) with a register or immediate X
pub fn xa_sys_h_arith(mn_rr: Val, mn_ri: Val, write: Val, f: Val, st: Val) -> Val {
    let d = xa_sys_r(nth(1, f), st);
    let x = nth(2, f);
    let rx = xa_sys_r(x, st);
    let what = mn_rr;
    if ((!(xa_list_len(f) == 3)) || d.is_none()) {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <reg> <reg|int>) with a valid register"))
    } else if numberp(x) {
        if al_truthy(xa_sys_i32_p(x)) {
            xa_sys_emit_op(what, mn_ri, vec![d, x], st)
        } else {
            xa_sys_err(st, concat(what, ": immediate is not a 32-bit integer"))
        }
    } else if rx.is_none() {
        xa_sys_err(st, concat(what, ": bad register name"))
    } else {
        xa_sys_emit_op(what, mn_rr, vec![d, rx], st)
    }
}

/// Validate and lower constant-count 64-bit shift statements (shl/shr/sar) with shift in 0..63.
pub fn xa_sys_h_shift(mn: Val, f: Val, st: Val) -> Val {
    let d = xa_sys_r(nth(1, f), st);
    if (!((xa_list_len(f) == 3) && (!d.is_none()))) {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <reg> <int 0..63>)"))
    } else if (!(al_truthy(xa_sys_shift_p(nth(2, f))))) {
        xa_sys_err(st, concat(xa_sys_head(f), ": shift count must be an integer in 0..63"))
    } else {
        xa_sys_emit_op(xa_sys_head(f), mn, vec![d, nth(2, f)], st)
    }
}

/// Validate and lower 32-bit immediate rotate-right (ror32) with count in 0..31.
pub fn xa_sys_h_ror32(f: Val, st: Val) -> Val {
    let d = xa_sys_r(nth(1, f), st);
    if (!((xa_list_len(f) == 3) && (!d.is_none()))) {
        xa_sys_err(st, "ror32: expected (ror32 <reg> <int 0..31>)")
    } else if (!(al_truthy(xa_sys_shift_p(nth(2, f))) && (nth(2, f) <= 31))) {
        xa_sys_err(st, "ror32: rotate count must be an integer in 0..31")
    } else {
        xa_sys_emit_op("ror32", "ror-ri32", vec![d, nth(2, f)], st)
    }
}

/// Validate and lower two-operand signed multiply into imul-rr or imul-rri (D = D * imm32).
pub fn xa_sys_h_mul(f: Val, st: Val) -> Val {
    let d = xa_sys_r(nth(1, f), st);
    let x = nth(2, f);
    let rx = xa_sys_r(x, st);
    if ((!(xa_list_len(f) == 3)) || d.is_none()) {
        xa_sys_err(st, "mul: expected (mul <reg> <reg|int>)")
    } else if (numberp(x) && (!al_truthy(xa_sys_i32_p(x)))) {
        xa_sys_err(st, "mul: immediate is not a 32-bit integer")
    } else if numberp(x) {
        xa_sys_emit_op("mul", "imul-rri", vec![d, d, x], st)
    } else if rx.is_none() {
        xa_sys_err(st, "mul: bad register name")
    } else {
        xa_sys_emit_op("mul", "imul-rr", vec![d, rx], st)
    }
}

/// (mul3 D S IMM): D = S * IMM (imul r64, r/m64, imm32)
pub fn xa_sys_h_mul3(f: Val, st: Val) -> Val {
    let d = xa_sys_r(nth(1, f), st);
    let sr = xa_sys_r(nth(2, f), st);
    let x = nth(3, f);
    if ((xa_list_len(f) == 4) && (!d.is_none()) && (!sr.is_none()) && al_truthy(xa_sys_i32_p(x))) {
        xa_sys_emit_op("mul3", "imul-rri", vec![d, sr, x], st)
    } else {
        xa_sys_err(st, "mul3: expected (mul3 <reg> <reg> <32-bit integer>)")
    }
}

/// one-register statements: (neg r) (not r) (shl-cl r) ... (mul-wide r) (div r)
pub fn xa_sys_h_reg1(mn: Val, f: Val, st: Val) -> Val {
    let r = xa_sys_r(nth(1, f), st);
    if ((xa_list_len(f) == 2) && (!r.is_none())) {
        xa_sys_emit_op(xa_sys_head(f), mn, vec![r], st)
    } else {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <reg>)"))
    }
}

/// Validate and lower zero-operand Alien-S statements (cqo, syscall, rep-movsb).
pub fn xa_sys_h_reg0(mn: Val, f: Val, st: Val) -> Val {
    if (xa_list_len(f) == 1) {
        xa_sys_emit_op(xa_sys_head(f), mn, None, st)
    } else {
        xa_sys_err(st, concat(xa_sys_head(f), ": takes no operands"))
    }
}

/// Validate and lower two-register Alien-S statements (adc, sbb, mov32).
pub fn xa_sys_h_reg2(mn: Val, f: Val, st: Val) -> Val {
    let d = xa_sys_r(nth(1, f), st);
    let s = xa_sys_r(nth(2, f), st);
    if ((xa_list_len(f) == 3) && (!d.is_none()) && (!s.is_none())) {
        xa_sys_emit_op(xa_sys_head(f), mn, vec![d, s], st)
    } else {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <reg> <reg>)"))
    }
}

/// Validate and lower conditional register move (cmov <cc> D S), rejecting ovf.
pub fn xa_sys_h_cmov(f: Val, st: Val) -> Val {
    let cc = xa_sys_cc(xa_sys_sym_name(nth(1, f)));
    let d = xa_sys_r(nth(2, f), st);
    let s = xa_sys_r(nth(3, f), st);
    if ((xa_list_len(f) == 4) &&
        (!cc.is_none()) &&
        (!(xa_sys_sym_name(nth(1, f)) == "ovf")) &&
        (!d.is_none()) &&
        (!s.is_none())) {
        xa_sys_emit_op("cmov", "cmovcc", vec![cc, d, s], st)
    } else {
        xa_sys_err(st, "cmov: expected (cmov <cc> <reg> <reg>)")
    }
}

/// Validate and lower (push r) and (pop r) through the depth-tracked checked emitter.
pub fn xa_sys_h_pushpop(mn: Val, f: Val, st: Val) -> Val {
    let r = xa_sys_r(nth(1, f), st);
    if ((xa_list_len(f) == 2) && (!r.is_none())) {
        xa_sys_emit_op(xa_sys_head(f), mn, vec![r], st)
    } else {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected a register"))
    }
}

/// Check whether an indirect call/jump form carries the trailing nogc assertion flag.
pub fn xa_sys_flag_nogc_p(f: Val, n: Val) -> Val {
    ((xa_list_len(f) == n) && (xa_sys_sym_name(nth((n - 1), f)) == "nogc"))
}

/// indirect (call-r r [nogc]) / (jump-r r [nogc|fatal]): the target is unknown, so it counts as GC-capable unless nogc
/// Check whether an indirect jump form carries the trailing unchecked fatal assertion flag.
pub fn xa_sys_flag_fatal_p(f: Val) -> Val {
    ((xa_list_len(f) == 3) && (xa_sys_sym_name(nth(2, f)) == "fatal"))
}

/// (jump-r r fatal): an indirect jump the author ASSERTS never returns (every target is a fatal routine); unlike the
/// machine-checked fatal ABI entries this claim is NOT verified. It is the only indirect jump allowed in a frame.
pub fn xa_sys_h_indirect(mn: Val, f: Val, st: Val) -> Val {
    let r = xa_sys_r(nth(1, f), st);
    if (!((!r.is_none()) &&
        ((xa_list_len(f) == 2) ||
            al_truthy(xa_sys_flag_nogc_p(f, 3)) ||
            ((mn == "jmp-r") && al_truthy(xa_sys_flag_fatal_p(f)))))) {
        xa_sys_err(st, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <reg> [nogc])"))
    } else if ((mn == "jmp-r") && al_truthy(nth(9, st)) && (!al_truthy(xa_sys_flag_fatal_p(f)))) {
        xa_sys_err(st, "jump-r in a routine with a prologue (use (epilogue) first, or (jump-r r fatal))")
    } else if ((mn == "jmp-r") && (!(xa_sys_need_depth0(st, "jump-r")).is_none())) {
        xa_sys_need_depth0(st, "jump-r")
    } else {
        let st2 = xa_sys_emit_op(xa_sys_head(f), mn, vec![r], if (al_truthy(xa_sys_flag_nogc_p(f, 3)) || al_truthy(xa_sys_flag_fatal_p(f))) {
            st
        } else {
            xa_sys_check_gc(st, "gc", concat("(", xa_sys_head(f), " ...) indirect target"))
        });
        if (mn == "jmp-r") {
            xa_sys_dead(st2)
        } else {
            st2
        }
    }
}

/// a jump to an external (known-ABI) routine from a prologued routine would leave the frame without the epilogue
/// a jump to ANY non-local target (an external routine, the routine's own name, an entry alias) from a prologued
/// routine would leave or restart the frame without the epilogue
pub fn xa_sys_leaves_frame_p(x: Val, st: Val) -> Val {
    if al_truthy(nth(9, st)) {
        (stringp(x) && ((!(al_truthy(xa_sys_local_p(x, st)))) && (!(xa_sys_abi_of(x, st) == "fatal"))))
    } else {
        None
    }
}

/// Mark subsequent straight-line Alien-S statements unreachable until the next label or entry.
pub fn xa_sys_dead(st: Val) -> Val {
    xa_sys_st_set(st, 16, None)
}

/// Validate and lower direct (call T) and (jump T), checking GC ABI, frame exit, depth, and reachability.
pub fn xa_sys_h_call(mn: Val, f: Val, st: Val) -> Val {
    let st0 = xa_sys_target_st(nth(1, f), st);
    let o = xa_sys_target_op(nth(1, f));
    let st1 = if ((mn == "jmp") && (!o.is_none()) && (xa_list_len(f) == 2)) {
        xa_sys_jump_depth(st0, o, xa_sys_head(f))
    } else {
        st0
    };
    if ((!(xa_list_len(f) == 2)) || o.is_none()) {
        xa_sys_err(st1, concat(xa_sys_head(f), ": expected (", xa_sys_head(f), " <target>)"))
    } else if (!(nth(2, st1)).is_none()) {
        st1
    } else if ((mn == "jmp") && al_truthy(xa_sys_leaves_frame_p(o, st))) {
        xa_sys_err(st1, "jump to an external routine from a routine with a prologue (use (epilogue) first)")
    } else if (mn == "jmp") {
        xa_sys_dead(xa_sys_emit(st1, xa_sys_op1(mn, o)))
    } else if (xa_sys_abi_of(o, st1) == "fatal") {
        xa_sys_dead(xa_sys_emit(st1, xa_sys_op1(mn, o)))
    } else {
        xa_sys_emit(st1, xa_sys_op1(mn, o))
    }
}

/// Lower (tail-call T) as a direct jump while rejecting it inside framed routines.
pub fn xa_sys_h_tail_call(f: Val, st: Val) -> Val {
    if al_truthy(nth(9, st)) {
        xa_sys_err(st, "tail-call in a routine with a prologue (use (epilogue) first)")
    } else {
        xa_sys_h_call("jmp", f, st)
    }
}

/// Extend Alien-S condition codes with sign/nosign flag tests for (jump-if ...) statements.
pub fn xa_sys_jcc(nm: Val) -> Val {
    if (nm == "sign") {
        "s"
    } else if (nm == "nosign") {
        "ns"
    } else {
        xa_sys_cc(nm)
    }
}

/// Validate and lower conditional (jump-if <cc> T) with target ABI, depth-merge, and frame-exit checks.
pub fn xa_sys_h_jump_if(f: Val, st: Val) -> Val {
    let cc = xa_sys_jcc(xa_sys_sym_name(nth(1, f)));
    let st0 = xa_sys_target_st(nth(2, f), st);
    let o = xa_sys_target_op(nth(2, f));
    let st1 = if ((!o.is_none()) && (xa_list_len(f) == 3)) {
        xa_sys_jump_depth(st0, o, "jump-if")
    } else {
        st0
    };
    if (!(xa_list_len(f) == 3)) {
        xa_sys_err(st, "jump-if: expected (jump-if <cc> <target>)")
    } else if cc.is_none() {
        xa_sys_err(st, "jump-if: bad condition code")
    } else if o.is_none() {
        xa_sys_err(st1, "jump-if: bad target")
    } else if (!(nth(2, st1)).is_none()) {
        st1
    } else if al_truthy(xa_sys_leaves_frame_p(o, st)) {
        xa_sys_err(st1, "jump to an external routine from a routine with a prologue (use (epilogue) first)")
    } else {
        xa_sys_emit(st1, xa_sys_op2("jcc", cc, o))
    }
}

/// Validate and lower frameless (ret), requiring empty push stack and marking subsequent code dead.
pub fn xa_sys_h_ret(f: Val, st: Val) -> Val {
    if (!(xa_list_len(f) == 1)) {
        xa_sys_err(st, "ret: takes no operands")
    } else if al_truthy(nth(9, st)) {
        xa_sys_err(st, "ret in a routine with a prologue (use (epilogue))")
    } else if (!(xa_sys_need_depth0(st, "ret")).is_none()) {
        xa_sys_need_depth0(st, "ret")
    } else {
        xa_sys_dead(xa_sys_emit(st, xa_sys_op0("ret")))
    }
}

/// Validate and lower (epilogue) for prologued GC frames, recording epilogue presence and ending reachability.
pub fn xa_sys_h_epilogue(f: Val, st: Val) -> Val {
    if (!(xa_list_len(f) == 1)) {
        xa_sys_err(st, "epilogue: takes no operands")
    } else if (nth(9, st)).is_none() {
        xa_sys_err(st, "epilogue without a prologue")
    } else if (!(nth(18, st) == -40)) {
        xa_sys_err(st, "epilogue after frame-enter (use frame-leave)")
    } else if (!(xa_sys_need_depth0(st, "epilogue")).is_none()) {
        xa_sys_need_depth0(st, "epilogue")
    } else {
        xa_sys_dead(xa_sys_emit(xa_sys_st_set(st, 13, true), vec![sym("epi")]))
    }
}

/// (epilogue-tail T): pop the frame and jump to T (the frame-pop-then-tail-jump idiom)
pub fn xa_sys_h_epilogue_tail(f: Val, st: Val) -> Val {
    let st1 = xa_sys_target_st(nth(1, f), st);
    let o = xa_sys_target_op(nth(1, f));
    if (!((xa_list_len(f) == 2) && (!o.is_none()))) {
        xa_sys_err(st1, "epilogue-tail: expected (epilogue-tail <target>)")
    } else if (nth(9, st)).is_none() {
        xa_sys_err(st1, "epilogue-tail without a prologue")
    } else if (!(nth(18, st) == -40)) {
        xa_sys_err(st1, "epilogue-tail after frame-enter (use frame-leave)")
    } else if al_truthy(xa_sys_local_p(o, st)) {
        xa_sys_err(st1, "epilogue-tail: the target must be outside the routine (frame code after the pop would run without a frame)")
    } else if (!(xa_sys_need_depth0(st1, "epilogue-tail")).is_none()) {
        xa_sys_need_depth0(st1, "epilogue-tail")
    } else {
        xa_sys_dead(xa_sys_emit(xa_sys_emit(xa_sys_st_set(st1, 13, true), vec![sym("epinr")]), xa_sys_op1("jmp", o)))
    }
}

/// Reset Alien-S control-flow state to reachable at push depth 0 for a new global entry point.
pub fn xa_sys_label_live(st: Val) -> Val {
    xa_sys_st_set(xa_sys_st_set(st, 16, true), 15, 0)
}

/// Stack depth across LOCAL jumps (slot (xa-sys-slot-ldepth) = ((label depth) ...)): a jump or jump-if to a local label records the push
/// depth it arrives with (or must equal the depth another path recorded); the label then continues at that depth, so a
/// value pushed on one path may be popped after the merge. Every path into a label must agree; any other transfer
/// (external jump, tail-call, ret, epilogue, ...) still needs an empty push stack.
/// Look up a local label's recorded incoming push-stack depth in the label-depth table.
pub fn xa_sys_ld_find(tbl: Val, l: Val) -> Val {
    if tbl.is_none() {
        None
    } else if (nth(0, head(tbl)) == l) {
        head(tbl)
    } else {
        xa_sys_ld_find(tail(tbl), l)
    }
}

/// Record or verify the incoming push-stack depth for local jumps, or require depth 0 externally.
pub fn xa_sys_jump_depth(st: Val, o: Val, what: Val) -> Val {
    if (!(stringp(o) && al_truthy(xa_sys_local_p(o, st)))) {
        let d0 = xa_sys_need_depth0(st, what);
        if d0.is_none() {
            st
        } else {
            d0
        }
    } else {
        let e = xa_sys_ld_find(nth(xa_sys_slot_ldepth(), st), o);
        if e.is_none() {
            xa_sys_st_set(st, xa_sys_slot_ldepth(), cons(vec![o, nth(15, st)], nth(xa_sys_slot_ldepth(), st)))
        } else if (nth(1, e) == nth(15, st)) {
            st
        } else {
            xa_sys_err(st, concat(what, ": push depth differs from another path into ", o))
        }
    }
}

/// Reconcile fallthrough and branch-target push-stack depths when defining a local label.
pub fn xa_sys_label_depth(st: Val, l: Val) -> Val {
    let e = xa_sys_ld_find(nth(xa_sys_slot_ldepth(), st), l);
    if e.is_none() {
        if al_truthy(nth(16, st)) {
            xa_sys_st_set(st, xa_sys_slot_ldepth(), cons(vec![l, nth(15, st)], nth(xa_sys_slot_ldepth(), st)))
        } else {
            xa_sys_st_set(xa_sys_st_set(st, 15, 0), xa_sys_slot_ldepth(), cons(vec![l, 0], nth(xa_sys_slot_ldepth(), st)))
        }
    } else if (!(al_truthy(nth(16, st)))) {
        xa_sys_st_set(st, 15, nth(1, e))
    } else if (nth(1, e) == nth(15, st)) {
        st
    } else {
        xa_sys_err(st, concat("label ", l, ": push depth differs from another path into it"))
    }
}

/// Validate and define a routine-local NAME.* label, enforcing uniqueness, naming, and depth agreement.
pub fn xa_sys_h_label(f: Val, st: Val) -> Val {
    let l = xa_sys_lbl_op(nth(1, f));
    let pfx = concat(nth(10, st), ".");
    if (!((xa_list_len(f) == 2) && (!l.is_none()))) {
        xa_sys_err(st, "label: expected (label \"name\")")
    } else if (!(al_truthy(xa_sys_prefix_p(l, pfx)))) {
        xa_sys_err(st, concat("label: local labels must start with ", pfx))
    } else if al_truthy(xa_sys_gen_name_p(l, nth(10, st))) {
        xa_sys_err(st, concat("label: ", l, " is reserved for generated labels (NAME.L<digits>)"))
    } else if al_truthy(xa_sys_memq(l, nth(8, st))) {
        xa_sys_err(st, concat("label: duplicate label ", l))
    } else {
        let st2 = xa_sys_label_depth(st, l);
        if (nth(2, st2)).is_none() {
            xa_sys_emit(xa_sys_st_set(xa_sys_st_set(st2, 8, cons(l, nth(8, st2))), 16, true), xa_sys_op1("label", l))
        } else {
            st2
        }
    }
}

/// (entry "name"): a second GLOBAL label at the current address (e.g. rt_b_null / rt_b_not share one body)
pub fn xa_sys_h_entry(f: Val, st: Val) -> Val {
    let l = xa_sys_lbl_op(nth(1, f));
    if (!((xa_list_len(f) == 2) && (!l.is_none()))) {
        xa_sys_err(st, "entry: expected (entry \"name\")")
    } else if (l.len() == 0) {
        xa_sys_err(st, "entry: the name may not be empty")
    } else if al_truthy(nth(9, st)) {
        xa_sys_err(st, "entry after a prologue is rejected (an alias would enter the frame code without a frame)")
    } else if al_truthy(xa_sys_contains_loop(l, ".", 0)) {
        xa_sys_err(st, "entry: a global entry name may not contain '.'")
    } else if al_truthy(xa_sys_memq(l, nth(8, st))) {
        xa_sys_err(st, concat("entry: duplicate label ", l))
    } else if (al_truthy(nth(16, st)) && (!(xa_sys_need_depth0(st, "entry")).is_none())) {
        xa_sys_need_depth0(st, "entry")
    } else {
        xa_sys_emit(xa_sys_label_live(xa_sys_st_set(st, 8, cons(l, nth(8, st)))), xa_sys_op1("label", l))
    }
}

/// steps (newest first) that name a label of this routine in ANY operand (jmp, jcc, call, lea-rip, mov-rrip, ...); used to keep
/// frameless code before a prologue free of references into the framed region
pub fn xa_sys_step_names_local_p(args: Val, nm: Val) -> Val {
    if args.is_none() {
        None
    } else if (stringp(head(args)) && al_truthy(xa_sys_prefix_p(head(args), concat(nm, ".")))) {
        true
    } else {
        xa_sys_step_names_local_p(tail(args), nm)
    }
}

/// Detect any pre-prologue step referencing a local label so frameless prefixes stay straight-line.
pub fn xa_sys_local_jump_before_p(steps: Val, nm: Val) -> Val {
    if steps.is_none() {
        None
    } else if (pairp(head(steps)) && al_truthy(xa_sys_step_names_local_p(tail(head(steps)), nm))) {
        true
    } else {
        xa_sys_local_jump_before_p(tail(steps), nm)
    }
}

/// Validate and emit a GC-safe (prologue N RAW) frame setup, rejecting unsafe pre-prologue prefixes.
pub fn xa_sys_h_prologue(f: Val, st: Val) -> Val {
    let n = nth(1, f);
    let raw = nth(2, f);
    if (!((xa_list_len(f) == 3) && al_truthy(xa_sys_int_p(n)) && al_truthy(xa_sys_int_p(raw)))) {
        xa_sys_err(st, "prologue: expected (prologue <nslots> <rawbytes>)")
    } else if (!(nth(17, st) == 0)) {
        xa_sys_err(st, "prologue: only valid at the top level of a routine (not inside if/while/loop)")
    } else if (!(nth(9, st)).is_none()) {
        xa_sys_err(st, "prologue must appear once (and not after frame-enter)")
    } else if (!(tail(nth(8, st))).is_none()) {
        xa_sys_err(st, "prologue: no label or entry may precede it (frameless code before the prologue must be straight-line)")
    } else if (!(nth(15, st) == 0)) {
        xa_sys_err(st, "prologue: needs an empty push stack")
    } else if al_truthy(xa_sys_local_jump_before_p(nth(0, st), nth(10, st))) {
        xa_sys_err(st, "prologue: a jump, call or address-of a local label before the prologue could skip it")
    } else if (!(xa_sys_clobber_bad(nth(4, st), st)).is_none()) {
        xa_sys_err(st, "prologue: the frameless prefix writes a callee-saved register without (clobbers ...) (the prologue would save the modified value)")
    } else if (!(nth(xa_sys_slot_cframe(), st)).is_none()) {
        xa_sys_err(st, "prologue: incompatible with (caller-frame ...)")
    } else if al_truthy(nth(xa_sys_slot_rbpuse(), st)) {
        xa_sys_err(st, "prologue: the frameless prefix addresses memory through rbp (the caller's frame; unchecked)")
    } else if ((n < 3) || (n > 4096)) {
        xa_sys_err(st, "prologue: nslots must be in 3..4096")
    } else if ((raw < 0) || (raw > 1048576) || (!(al_mod(raw, 8) == 0))) {
        xa_sys_err(st, "prologue: rawbytes must be a multiple of 8 in 0..1048576")
    } else {
        xa_sys_emit(xa_sys_st_set(xa_sys_st_set(xa_sys_st_set(st, 9, true), 14, ((8 * (n + 1)) + raw)), 18, -40), vec![sym("pro"), n, raw])
    }
}

/// (frame-enter N): the leaf frame  push rbp; mov rbp,rsp; sub rsp,N  (no saved registers, no GC marker);
/// rbp-relative accesses must hit -N .. -8. Left with (frame-leave).
pub fn xa_sys_h_frame_enter(f: Val, st: Val) -> Val {
    let n = nth(1, f);
    if (!((xa_list_len(f) == 2) && al_truthy(xa_sys_int_p(n)))) {
        xa_sys_err(st, "frame-enter: expected (frame-enter <bytes>)")
    } else if (!(xa_list_len(nth(0, st)) == 1)) {
        xa_sys_err(st, "frame-enter must be the first statement (and appear once)")
    } else if (!(nth(xa_sys_slot_cframe(), st)).is_none()) {
        xa_sys_err(st, "frame-enter: incompatible with (caller-frame ...)")
    } else if ((n < 8) || (n > 1048576) || (!(al_mod(n, 8) == 0))) {
        xa_sys_err(st, "frame-enter: bytes must be a multiple of 8 in 8..1048576")
    } else {
        xa_sys_emit(xa_sys_emit(xa_sys_emit(xa_sys_st_set(xa_sys_st_set(xa_sys_st_set(st, 9, true), 14, n), 18, -8), xa_sys_op1("push", 5)), xa_sys_op2("mov-rr", 5, 4)), xa_sys_op2("sub-ri", 4, n))
    }
}

/// Validate and emit the leaf-frame teardown (mov rsp,rbp; pop rbp; ret) matching frame-enter.
pub fn xa_sys_h_frame_leave(f: Val, st: Val) -> Val {
    if (!(xa_list_len(f) == 1)) {
        xa_sys_err(st, "frame-leave: takes no operands")
    } else if (!(nth(18, st) == -8)) {
        xa_sys_err(st, "frame-leave without a frame-enter")
    } else if (!(xa_sys_need_depth0(st, "frame-leave")).is_none()) {
        xa_sys_need_depth0(st, "frame-leave")
    } else {
        xa_sys_dead(xa_sys_emit(xa_sys_emit(xa_sys_emit(xa_sys_st_set(st, 13, true), xa_sys_op2("mov-rr", 4, 5)), xa_sys_op1("pop", 5)), xa_sys_op0("ret")))
    }
}

/// (alloca N dst): reserve N bytes of scratch below the frame and put its address in dst (the only way to take a
/// stack address; the pointer's later use is NOT checked)
pub fn xa_sys_h_alloca(f: Val, st: Val) -> Val {
    let n = nth(1, f);
    let d = xa_sys_r(nth(2, f), st);
    if (!((xa_list_len(f) == 3) && al_truthy(xa_sys_int_p(n)) && (!d.is_none()))) {
        xa_sys_err(st, "alloca: expected (alloca <bytes> <reg>)")
    } else if (nth(9, st)).is_none() {
        xa_sys_err(st, "alloca: only inside a frame (prologue / frame-enter)")
    } else if ((d == 4) || (d == 5)) {
        xa_sys_err(st, "alloca: the destination may not be rsp/rbp")
    } else if ((n < 8) || (n > 1048576) || (!(al_mod(n, 8) == 0))) {
        xa_sys_err(st, "alloca: bytes must be a multiple of 8 in 8..1048576")
    } else {
        xa_sys_emit(xa_sys_emit(xa_sys_written(st, d), xa_sys_op2("sub-ri", 4, n)), xa_sys_op2("mov-rr", d, 4))
    }
}

/// (falls-into "name"): the routine intentionally continues into the next registered routine (no code emitted)
pub fn xa_sys_h_falls_into(f: Val, st: Val) -> Val {
    if (!((xa_list_len(f) == 2) && stringp(nth(1, f)))) {
        xa_sys_err(st, "falls-into: expected (falls-into \"name\")")
    } else if al_truthy(nth(9, st)) {
        xa_sys_err(st, "falls-into in a routine with a frame")
    } else if (!(xa_sys_need_depth0(st, "falls-into")).is_none()) {
        xa_sys_need_depth0(st, "falls-into")
    } else {
        xa_sys_dead(xa_sys_st_set(xa_sys_emit(st, vec![sym("falls"), nth(1, f)]), xa_sys_slot_falls(), nth(1, f)))
    }
}

/// Bind a fresh local alias name to an existing hardware register in the Alien-S environment.
pub fn xa_sys_h_reg(f: Val, st: Val) -> Val {
    let nm = xa_sys_sym_name(nth(1, f));
    let r = xa_sys_r(nth(2, f), st);
    if ((xa_list_len(f) == 3) &&
        (!nm.is_none()) &&
        xa_sys_reg_num(nm).is_none() &&
        (!r.is_none()) &&
        (xa_sys_env_find(nth(3, st), nm)).is_none()) {
        xa_sys_st_set(st, 3, cons(vec![nm, r], nth(3, st)))
    } else {
        xa_sys_err(st, "reg: expected (reg <new-name> <register>)")
    }
}

/// (extern "name" gc|nogc|fatal): declare an external routine's ABI BEFORE its first use. gc is conservative;
/// nogc/fatal are claims that xa-sys-selftest verifies against the emitted runtime for every registered routine.
pub fn xa_sys_h_extern(f: Val, st: Val) -> Val {
    let g = xa_sys_sym_name(nth(2, f));
    if (!(nth(17, st) == 0)) {
        xa_sys_err(st, "extern: only valid at the top level of a routine (not inside if/while/loop)")
    } else if (!((xa_list_len(f) == 3) &&
        stringp(nth(1, f)) &&
        al_truthy(xa_sys_memq(g, vec!["gc", "nogc", "fatal"])))) {
        xa_sys_err(st, "extern: expected (extern \"name\" gc|nogc|fatal)")
    } else if (!(xa_sys_abi_static(nth(1, f))).is_none()) {
        xa_sys_err(st, concat("extern: ", nth(1, f), " already has a known ABI"))
    } else if al_truthy(xa_sys_local_p(nth(1, f), st)) {
        xa_sys_err(st, "extern: a local label cannot be declared extern")
    } else if (!(xa_sys_abi_extern(nth(1, f), nth(12, st))).is_none()) {
        xa_sys_err(st, concat("extern: ", nth(1, f), " is already declared"))
    } else if al_truthy(xa_sys_memq(nth(1, f), nth(7, st))) {
        xa_sys_err(st, concat("extern: ", nth(1, f), " must be declared before its first use"))
    } else {
        xa_sys_st_set(st, 12, cons(vec![nth(1, f), g], nth(12, st)))
    }
}

/// Escape hatch emitting a whitelisted straight-line IR op through the full Alien-S safety checker.
pub fn xa_sys_h_raw(f: Val, st: Val) -> Val {
    let r = nth(1, f);
    let mn = (if (xa_list_len(f) == 2) { xa_sys_head(r) } else { None });
    if mn.is_none() {
        xa_sys_err(st, "raw: expected (raw (<ir-op> operand...))")
    } else if (xa_sys_spec(mn).is_none() || (mn == "call-r") || (mn == "jmp-r")) {
        xa_sys_err(st, concat("raw: op ", mn, " is not allowed (control flow, labels and ops the checker cannot analyse are rejected)"))
    } else {
        xa_sys_emit_op("raw", mn, tail(r), st)
    }
}

/// ---- structured control flow (mutually recursive with xa-sys-forms) ----
/// Emit an unconditional internal jump used when lowering structured Alien-S control flow.
pub fn xa_sys_jmp_to(l: Val, st: Val) -> Val {
    xa_sys_emit(st, xa_sys_op1("jmp", l))
}

/// Emit a compiler-generated label used when lowering structured Alien-S if/while/loop constructs.
pub fn xa_sys_lbl_at(l: Val, st: Val) -> Val {
    xa_sys_emit(st, xa_sys_op1("label", l))
}

/// Emit an inverted conditional branch to skip an Alien-S if-arm or exit a while-loop.
pub fn xa_sys_jcc_inv(c: Val, l: Val, st: Val) -> Val {
    xa_sys_emit(st, xa_sys_op2("jcc", xa_sys_cc_inv(xa_sys_head(c)), l))
}

/// Validate structured control-flow comparison shapes (cc A B), rejecting flag-only ovf.
pub fn xa_sys_cond_ok_p(c: Val) -> Val {
    (
        (xa_list_len(c) == 3) &&
        ((!xa_sys_cc(xa_sys_head(c)).is_none()) && (!(xa_sys_head(c) == "ovf")))
    )
}

/// Lower a structured (cc A B) comparison condition into cmp-rr or cmp-ri.
pub fn xa_sys_emit_cond(c: Val, st: Val) -> Val {
    if al_truthy(xa_sys_cond_ok_p(c)) {
        xa_sys_h_arith("cmp-rr", "cmp-ri", None, cons(sym("cmp"), tail(c)), st)
    } else {
        xa_sys_err(st, "bad condition: expected (eq|ne|ult|uge|ule|ugt|lt|ge|le|gt A B)")
    }
}

/// Validate that an Alien-S (if cond (then ...) [(else ...)]) form has well-formed arm wrappers.
pub fn xa_sys_if_shape_ok_p(f: Val) -> Val {
    let th = nth(2, f);
    let el = nth(3, f);
    let n = xa_list_len(f);
    (
        (n >= 3) &&
        ((n <= 4) && ((xa_sys_head(th) == "then") && ((n == 3) || (xa_sys_head(el) == "else"))))
    )
}

/// merge the two arms of an if: unreachable arms do not contribute a depth
pub fn xa_sys_if_merge(st: Val, r1: Val, d1: Val, r2: Val, d2: Val, d0: Val) -> Val {
    if (al_truthy(r1) && al_truthy(r2)) {
        if (d1 == d2) {
            xa_sys_st_set(xa_sys_st_set(st, 16, true), 15, d1)
        } else {
            xa_sys_err(st, "if: the arms leave different push depths")
        }
    } else if al_truthy(r1) {
        xa_sys_st_set(xa_sys_st_set(st, 16, true), 15, d1)
    } else if al_truthy(r2) {
        xa_sys_st_set(xa_sys_st_set(st, 16, true), 15, d2)
    } else {
        xa_sys_st_set(xa_sys_st_set(st, 16, None), 15, d0)
    }
}

/// Lower a nested statement block while incrementing/restoring nesting depth to guard top-level-only ops.
pub fn xa_sys_arm(forms: Val, st: Val) -> Val {
    let n0 = nth(17, st);
    xa_sys_st_set(xa_sys_forms(forms, xa_sys_st_set(st, 17, (n0 + 1))), 17, n0)
}

/// Lower structured Alien-S (if ...) with generated labels and merged push-depth/reachability tracking.
pub fn xa_sys_h_if(f: Val, st0: Val) -> Val {
    if (xa_sys_if_shape_ok_p(f).is_none() || (xa_sys_cond_ok_p(nth(1, f))).is_none()) {
        xa_sys_err(st0, "if: expected (if (cc a b) (then stmt...) [(else stmt...)])")
    } else {
        let c = nth(1, f);
        let n = nth(1, st0);
        let d0 = nth(15, st0);
        let lend = xa_sys_gen_label(st0, n);
        let lelse = xa_sys_gen_label(st0, (n + 1));
        let has_else = (xa_list_len(f) == 4);
        let st1 = xa_sys_st_set(st0, 1, (n + 2));
        let st2 = xa_sys_emit_cond(c, st1);
        let st3 = xa_sys_jcc_inv(c, (if al_truthy(has_else) { lelse } else { lend }), st2);
        let st4 = xa_sys_arm(tail(nth(2, f)), st3);
        if al_truthy(has_else) {
            let r1 = nth(16, st4);
            let d1 = nth(15, st4);
            let st5 = xa_sys_st_set(xa_sys_st_set((if al_truthy(r1) { xa_sys_jmp_to(lend, st4) } else { st4 }), 15, d0), 16, true);
            let st6 = xa_sys_lbl_at(lelse, st5);
            let st7 = xa_sys_arm(tail(nth(3, f)), st6);
            xa_sys_if_merge(xa_sys_lbl_at(lend, st7), r1, d1, nth(16, st7), nth(15, st7), d0)
        } else {
            xa_sys_if_merge(xa_sys_lbl_at(lend, st4), nth(16, st4), nth(15, st4), true, d0, d0)
        }
    }
}

/// loop stack entry: (break-label continue-label entry-depth exit-depth broke)
pub fn xa_sys_push_loop(st: Val, brk: Val, cont: Val, exit0: Val) -> Val {
    xa_sys_st_set(st, 6, cons(vec![brk, cont, nth(15, st), exit0, None], nth(6, st)))
}

/// Tail-recursively replace one field in the active loop descriptor tuple.
pub fn xa_sys_loop_upd_loop(xs: Val, i: Val, v: Val, k: Val, acc: Val) -> Val {
    if (k == i) {
        xa_sys_revapp(acc, cons(v, tail(xs)))
    } else {
        xa_sys_loop_upd_loop(tail(xs), i, v, (k + 1), cons(head(xs), acc))
    }
}

/// Update one field of the innermost active loop descriptor on the Alien-S loop stack.
pub fn xa_sys_loop_upd(st: Val, i: Val, v: Val) -> Val {
    xa_sys_st_set(st, 6, cons(xa_sys_loop_upd_loop(head(nth(6, st)), i, v, 0, None), tail(nth(6, st))))
}

/// leave a loop: the body end (if reachable) must be balanced; the state after the loop is its exit state
pub fn xa_sys_pop_loop(st: Val, kind: Val) -> Val {
    let top = head(nth(6, st));
    let entry = nth(2, top);
    let st1 = if (al_truthy(nth(16, st)) && (!(nth(15, st) == entry))) {
        xa_sys_err(st, "loop body leaves a net push/pop")
    } else {
        st
    };
    let st2 = xa_sys_st_set(st1, 6, tail(nth(6, st1)));
    if (kind == "while") {
        xa_sys_st_set(xa_sys_st_set(st2, 16, true), 15, entry)
    } else {
        xa_sys_st_set(xa_sys_st_set(st2, 16, nth(4, top)), 15, (if al_truthy(nth(4, top)) { nth(3, top) } else { entry }))
    }
}

/// Lower structured Alien-S (while (cc A B) ...) with balanced push-depth checking.
pub fn xa_sys_h_while(f: Val, st0: Val) -> Val {
    if ((xa_list_len(f) < 2) || (xa_sys_cond_ok_p(nth(1, f))).is_none()) {
        xa_sys_err(st0, "while: expected (while (cc a b) stmt...)")
    } else {
        let c = nth(1, f);
        let n = nth(1, st0);
        let ltop = xa_sys_gen_label(st0, n);
        let lend = xa_sys_gen_label(st0, (n + 1));
        let st1 = xa_sys_lbl_at(ltop, xa_sys_st_set(st0, 1, (n + 2)));
        let st2 = xa_sys_jcc_inv(c, lend, xa_sys_emit_cond(c, st1));
        let st3 = xa_sys_arm(tail(tail(f)), xa_sys_push_loop(st2, lend, ltop, nth(15, st2)));
        let st4 = xa_sys_lbl_at(lend, xa_sys_jmp_to(ltop, st3));
        xa_sys_pop_loop(st4, "while")
    }
}

/// Lower infinite Alien-S (loop ...) whose post-loop reachability depends on break/break-if exits.
pub fn xa_sys_h_loop(f: Val, st0: Val) -> Val {
    let n = nth(1, st0);
    let ltop = xa_sys_gen_label(st0, n);
    let lend = xa_sys_gen_label(st0, (n + 1));
    let st1 = xa_sys_lbl_at(ltop, xa_sys_st_set(st0, 1, (n + 2)));
    let st2 = xa_sys_arm(tail(f), xa_sys_push_loop(st1, lend, ltop, None));
    let st3 = xa_sys_lbl_at(lend, xa_sys_jmp_to(ltop, st2));
    xa_sys_pop_loop(st3, "loop")
}

/// record a loop exit at the current depth; all exits of one loop must agree
pub fn xa_sys_note_exit(st: Val, what: Val) -> Val {
    let top = head(nth(6, st));
    let ex = nth(3, top);
    if (al_truthy(ex) && (!(ex == nth(15, st)))) {
        xa_sys_err(st, concat(what, ": push depth differs from the other exits of the loop"))
    } else {
        xa_sys_loop_upd(xa_sys_loop_upd(st, 3, nth(15, st)), 4, true)
    }
}

/// Lower (break) and (continue) against the innermost loop while enforcing consistent exit/entry push depths.
pub fn xa_sys_h_break(idx: Val, f: Val, st: Val) -> Val {
    if (!(xa_list_len(f) == 1)) {
        xa_sys_err(st, concat(xa_sys_head(f), ": takes no operands"))
    } else if (nth(6, st)).is_none() {
        xa_sys_err(st, concat(xa_sys_head(f), ": outside of a loop"))
    } else if ((idx == 1) && (!(nth(15, st) == nth(2, head(nth(6, st)))))) {
        xa_sys_err(st, "continue: push depth differs from the loop entry")
    } else if (idx == 1) {
        xa_sys_dead(xa_sys_jmp_to(nth(1, head(nth(6, st))), st))
    } else {
        let st1 = xa_sys_note_exit(st, "break");
        xa_sys_dead(xa_sys_jmp_to(nth(0, head(nth(6, st))), st1))
    }
}

/// Lower conditional loop exit (break-if (cc A B)) and record its push depth on the loop descriptor.
pub fn xa_sys_h_break_if(f: Val, st: Val) -> Val {
    if ((!(xa_list_len(f) == 2)) || (xa_sys_cond_ok_p(nth(1, f))).is_none()) {
        xa_sys_err(st, "break-if: expected (break-if (cc a b))")
    } else if (nth(6, st)).is_none() {
        xa_sys_err(st, "break-if: outside of a loop")
    } else {
        let st1 = xa_sys_note_exit(st, "break-if");
        xa_sys_emit(xa_sys_emit_cond(nth(1, f), st1), xa_sys_op2("jcc", xa_sys_cc(xa_sys_head(nth(1, f))), nth(0, head(nth(6, st)))))
    }
}

/// Primary Alien-S statement dispatcher covering assignments, stores, atomics, ALU, shifts, and multiplies.
pub fn xa_sys_form_a(h: Val, f: Val, st: Val) -> Val {
    if (h == "set") {
        xa_sys_h_set(f, st)
    } else if (h == "store64") {
        xa_sys_h_store("mov-mr", f, st)
    } else if (h == "store8") {
        xa_sys_h_store("mov-mr8", f, st)
    } else if (h == "store32") {
        xa_sys_h_store("mov-mr32", f, st)
    } else if (h == "lock-xadd") {
        xa_sys_h_store("lock-xadd-mr", f, st)
    } else if (h == "lock-xchg") {
        xa_sys_h_store("lock-xchg-mr", f, st)
    } else if (h == "lock-cmpxchg") {
        xa_sys_h_store("lock-cmpxchg-mr", f, st)
    } else if (h == "tls-store") {
        xa_sys_h_tls_store(f, st)
    } else if (h == "store64x") {
        xa_sys_h_store_idx("mov-xr64", f, st)
    } else if (h == "store8x") {
        xa_sys_h_store_idx("mov-xr8", f, st)
    } else if (h == "store32x") {
        xa_sys_h_store_idx("mov-xr32", f, st)
    } else if (h == "add") {
        xa_sys_h_arith("add-rr", "add-ri", true, f, st)
    } else if (h == "sub") {
        xa_sys_h_arith("sub-rr", "sub-ri", true, f, st)
    } else if (h == "and") {
        xa_sys_h_arith("and-rr", "and-ri", true, f, st)
    } else if (h == "or") {
        xa_sys_h_arith("or-rr", "or-ri", true, f, st)
    } else if (h == "xor") {
        xa_sys_h_arith("xor-rr", "xor-ri", true, f, st)
    } else if (h == "cmp") {
        xa_sys_h_arith("cmp-rr", "cmp-ri", None, f, st)
    } else if (h == "test") {
        xa_sys_h_arith("test-rr", "test-ri", None, f, st)
    } else if (h == "shl") {
        xa_sys_h_shift("shl-ri", f, st)
    } else if (h == "shr") {
        xa_sys_h_shift("shr-ri", f, st)
    } else if (h == "sar") {
        xa_sys_h_shift("sar-ri", f, st)
    } else if (h == "mul") {
        xa_sys_h_mul(f, st)
    } else if (h == "mul3") {
        xa_sys_h_mul3(f, st)
    } else {
        xa_sys_form_b(h, f, st)
    }
}

/// Secondary Alien-S statement dispatcher covering unary ops, wide mul/div, syscall, cmov, stack, and indirect calls.
pub fn xa_sys_form_b(h: Val, f: Val, st: Val) -> Val {
    if (h == "bswap32") {
        xa_sys_h_reg1("bswap32", f, st)
    } else if (h == "ror32") {
        xa_sys_h_ror32(f, st)
    } else if (h == "neg") {
        xa_sys_h_reg1("neg-r", f, st)
    } else if (h == "not") {
        xa_sys_h_reg1("not-r", f, st)
    } else if (h == "shl-cl") {
        xa_sys_h_reg1("shl-rcl", f, st)
    } else if (h == "shr-cl") {
        xa_sys_h_reg1("shr-rcl", f, st)
    } else if (h == "sar-cl") {
        xa_sys_h_reg1("sar-rcl", f, st)
    } else if (h == "mul-wide") {
        xa_sys_h_reg1("mul-r", f, st)
    } else if (h == "imul-wide") {
        xa_sys_h_reg1("imul-r", f, st)
    } else if (h == "div") {
        xa_sys_h_reg1("div-r", f, st)
    } else if (h == "idiv") {
        xa_sys_h_reg1("idiv-r", f, st)
    } else if (h == "cqo") {
        xa_sys_h_reg0("cqo", f, st)
    } else if (h == "rep-movsb") {
        xa_sys_h_reg0("rep-movsb", f, st)
    } else if (h == "adc") {
        xa_sys_h_reg2("adc-rr", f, st)
    } else if (h == "sbb") {
        xa_sys_h_reg2("sbb-rr", f, st)
    } else if (h == "syscall") {
        xa_sys_h_reg0("syscall", f, st)
    } else if (h == "mov32") {
        xa_sys_h_reg2("mov-rr32", f, st)
    } else if (h == "cmov") {
        xa_sys_h_cmov(f, st)
    } else if (h == "push") {
        xa_sys_h_pushpop("push", f, st)
    } else if (h == "pop") {
        xa_sys_h_pushpop("pop", f, st)
    } else if (h == "call-r") {
        xa_sys_h_indirect("call-r", f, st)
    } else if (h == "jump-r") {
        xa_sys_h_indirect("jmp-r", f, st)
    } else {
        xa_sys_form_c(h, f, st)
    }
}

/// Tertiary Alien-S statement dispatcher covering direct calls/jumps, labels, frames, externs, and raw ops.
pub fn xa_sys_form_c(h: Val, f: Val, st: Val) -> Val {
    if (h == "jump") {
        xa_sys_h_call("jmp", f, st)
    } else if (h == "tail-call") {
        xa_sys_h_tail_call(f, st)
    } else if (h == "call") {
        xa_sys_h_call("call", f, st)
    } else if (h == "jump-if") {
        xa_sys_h_jump_if(f, st)
    } else if (h == "label") {
        xa_sys_h_label(f, st)
    } else if (h == "entry") {
        xa_sys_h_entry(f, st)
    } else if (h == "ret") {
        xa_sys_h_ret(f, st)
    } else if (h == "prologue") {
        xa_sys_h_prologue(f, st)
    } else if (h == "epilogue") {
        xa_sys_h_epilogue(f, st)
    } else if (h == "frame-enter") {
        xa_sys_h_frame_enter(f, st)
    } else if (h == "frame-leave") {
        xa_sys_h_frame_leave(f, st)
    } else if (h == "alloca") {
        xa_sys_h_alloca(f, st)
    } else if (h == "falls-into") {
        xa_sys_h_falls_into(f, st)
    } else if (h == "epilogue-tail") {
        xa_sys_h_epilogue_tail(f, st)
    } else if (h == "reg") {
        xa_sys_h_reg(f, st)
    } else if (h == "extern") {
        xa_sys_h_extern(f, st)
    } else if (h == "raw") {
        xa_sys_h_raw(f, st)
    } else {
        xa_sys_form_d(h, f, st)
    }
}

/// Structured control-flow dispatcher for Alien-S if, while, loop, break, continue, and break-if.
pub fn xa_sys_form_d(h: Val, f: Val, st: Val) -> Val {
    if (h == "if") {
        xa_sys_h_if(f, st)
    } else if (h == "while") {
        xa_sys_h_while(f, st)
    } else if (h == "loop") {
        xa_sys_h_loop(f, st)
    } else if (h == "break") {
        xa_sys_h_break(0, f, st)
    } else if (h == "continue") {
        xa_sys_h_break(1, f, st)
    } else if (h == "break-if") {
        xa_sys_h_break_if(f, st)
    } else {
        xa_sys_err(st, concat("unknown Alien-S op: ", (if h.is_none() { "?" } else { h })))
    }
}

/// Validate statement shape and reachability before dispatching an Alien-S form.
pub fn xa_sys_form(f: Val, st: Val) -> Val {
    let h = xa_sys_head(f);
    if h.is_none() {
        xa_sys_err(st, "bad statement: expected (op args...)")
    } else if ((nth(16, st)).is_none() && (!(h == "label")) && (!(h == "entry"))) {
        xa_sys_err(st, "unreachable statement after a terminator (ret/jump/tail-call/epilogue/break/continue/fatal call)")
    } else {
        xa_sys_form_a(h, f, st)
    }
}

/// Sequentially lower a list of Alien-S statements, short-circuiting on the first recorded error.
pub fn xa_sys_forms(fs: Val, st: Val) -> Val {
    if (fs.is_none() || (!(nth(2, st)).is_none())) {
        st
    } else {
        xa_sys_forms(tail(fs), xa_sys_form(head(fs), st))
    }
}

/// ---- routine header + finalisation ----
/// Check whether a hardware register is already bound to an earlier Alien-S parameter alias.
pub fn xa_sys_params_reg_used(env: Val, r: Val) -> Val {
    if env.is_none() {
        None
    } else if (nth(1, head(env)) == r) {
        true
    } else {
        xa_sys_params_reg_used(tail(env), r)
    }
}

/// Validate and build the initial parameter-to-register alias map with distinct registers and names.
pub fn xa_sys_params(ps: Val, env: Val) -> Val {
    if ps.is_none() {
        env
    } else if stringp(env) {
        env
    } else {
        let p = head(ps);
        let nm = (if (pairp(p) && (xa_list_len(p) == 2)) { xa_sys_sym_name(nth(0, p)) } else { None });
        let r = (if nm.is_none() { None } else { xa_sys_reg_num(xa_sys_sym_name(nth(1, p))) });
        if (nm.is_none() || r.is_none()) {
            "params: expected ((name reg) ...) with a valid register name"
        } else if (!xa_sys_reg_num(nm).is_none()) {
            concat("params: local name shadows a machine register: ", nm)
        } else if (!(xa_sys_env_find(env, nm)).is_none()) {
            concat("params: duplicate local ", nm)
        } else if al_truthy(xa_sys_params_reg_used(env, r)) {
            concat("params: two locals are bound to the same register (", nm, ")")
        } else {
            xa_sys_params(tail(ps), cons(vec![nm, r], env))
        }
    }
}

/// Convert a list of register symbols in (clobbers ...) into validated hardware register numbers.
pub fn xa_sys_reg_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if xa_sys_reg_num(xa_sys_sym_name(head(xs))).is_none() {
        None
    } else {
        xa_sys_reg_list(tail(xs), cons(xa_sys_reg_num(xa_sys_sym_name(head(xs))), acc))
    }
}

/// Identify x86-64 callee-saved / runtime-pinned registers (rbx, rsp, rbp, r12-r15).
pub fn xa_sys_callee_saved_p(r: Val) -> Val {
    ((r == 3) || ((r == 4) || ((r == 5) || ((r >= 12) && (r <= 15)))))
}

/// Detect whether a (clobbers ...) register list mistakenly names caller-saved registers.
pub fn xa_sys_caller_saved_any(rs: Val) -> Val {
    if rs.is_none() {
        None
    } else if al_truthy(xa_sys_callee_saved_p(head(rs))) {
        xa_sys_caller_saved_any(tail(rs))
    } else {
        true
    }
}

/// leading attribute forms (result r) (clobbers r...) (may-gc); returns (state body), or (message) on error
pub fn xa_sys_attrs(fs: Val, st: Val) -> Val {
    let h = (if fs.is_none() { None } else { xa_sys_head(head(fs)) });
    if (h == "may-gc") {
        xa_sys_attrs(tail(fs), xa_sys_st_set(st, 5, true))
    } else if (h == "result") {
        if ((xa_list_len(head(fs)) == 2) &&
            (!(xa_sys_reg_num(xa_sys_sym_name(nth(1, head(fs))))).is_none())) {
            xa_sys_attrs(tail(fs), st)
        } else {
            cons("result: bad register name", None)
        }
    } else if (h == "clobbers") {
        let rs = xa_sys_reg_list(tail(head(fs)), None);
        if (rs.is_none() && pairp(tail(head(fs)))) {
            cons("clobbers: bad register name", None)
        } else if al_truthy(xa_sys_caller_saved_any(rs)) {
            cons("clobbers: caller-saved registers are always writable; list only rbx rsp rbp r12-r15", None)
        } else {
            xa_sys_attrs(tail(fs), xa_sys_st_set(st, 11, xa_sys_revapp(rs, nth(11, st))))
        }
    } else if (h == "caller-frame") {
        if (!(xa_list_len(head(fs)) == 3)) {
            cons("caller-frame: expected (caller-frame <lo> <hi>)", None)
        } else {
            let lo = nth(1, head(fs));
            let hi = nth(2, head(fs));
            if (!(al_truthy(xa_sys_int_p(lo)) && al_truthy(xa_sys_int_p(hi)))) {
                cons("caller-frame: expected (caller-frame <lo> <hi>)", None)
            } else if ((lo < -1048576) || (hi > -40) || (lo > hi)) {
                cons("caller-frame: window must satisfy -1048576 <= lo <= hi <= -40", None)
            } else if (!(nth(xa_sys_slot_cframe(), st)).is_none()) {
                cons("caller-frame: duplicate declaration", None)
            } else {
                xa_sys_attrs(tail(fs), xa_sys_st_set(st, xa_sys_slot_cframe(), cons(lo, hi)))
            }
        }
    } else {
        vec![st, fs]
    }
}

/// Find the first modified callee-saved register not permitted by (clobbers ...) or a GC prologue.
pub fn xa_sys_clobber_bad(ws: Val, st: Val) -> Val {
    if ws.is_none() {
        None
    } else if (al_truthy(xa_sys_callee_saved_p(head(ws))) &&
        (!(al_truthy(xa_sys_memq(head(ws), nth(11, st))))) &&
        (!(al_truthy(nth(9, st)) && ((head(ws) == 3) || (head(ws) == 14) || (head(ws) == 15))))) {
        head(ws)
    } else {
        xa_sys_clobber_bad(tail(ws), st)
    }
}

/// Find the first referenced target label neither defined locally nor declared via ABI/extern.
pub fn xa_sys_undef_target(us: Val, defs: Val) -> Val {
    if us.is_none() {
        None
    } else if al_truthy(xa_sys_memq(head(us), defs)) {
        xa_sys_undef_target(tail(us), defs)
    } else {
        head(us)
    }
}

/// Run end-of-routine Alien-S checks (clobbers, targets, epilogue, push depth, non-falloff) and return steps.
pub fn xa_sys_finish(st: Val) -> Val {
    let bad = xa_sys_clobber_bad(nth(4, st), st);
    let und = xa_sys_undef_target(nth(7, st), nth(8, st));
    if (!(nth(2, st)).is_none()) {
        vec!["err", nth(2, st)]
    } else if (!bad.is_none()) {
        vec!["err", concat("writes callee-saved register ", bad.to_string(), " without (clobbers ...)")]
    } else if (!und.is_none()) {
        vec!["err", concat("unknown call/jump target (declare it with (extern ...)): ", und)]
    } else if (al_truthy(nth(9, st)) && (nth(13, st)).is_none()) {
        vec!["err", "prologue without a matching (epilogue)"]
    } else if (!(nth(15, st) == 0)) {
        vec!["err", "unbalanced push/pop at the end of the routine"]
    } else if al_truthy(nth(16, st)) {
        vec![
            "err",
            "the routine can fall off its end (finish with ret/jump/tail-call/epilogue/epilogue-tail/jump-r or a fatal call)"
        ]
    } else {
        vec!["ok", reverse(nth(0, st))]
    }
}

/// Emit the routine entry label, lower the body statements, and finalize Alien-S validation.
pub fn xa_sys_run(name_op: Val, attrs_res: Val) -> Val {
    if stringp(head(attrs_res)) {
        vec!["err", head(attrs_res)]
    } else {
        let st = head(attrs_res);
        let st1 = xa_sys_emit(xa_sys_st_set(st, 8, vec![name_op]), xa_sys_op1("label", name_op));
        xa_sys_finish(xa_sys_forms(nth(1, attrs_res), st1))
    }
}

/// Reject empty routine names or names containing '.' which would confuse local-label prefixing.
pub fn xa_sys_name_bad_p(nm: Val) -> Val {
    al_or(xa_sys_contains_loop(nm, ".", 0), || (nm.len() == 0))
}

/// (xa-sys-compile name params forms) -> ("ok" steps) | ("err" message)
/// the initial compile state; its length must equal xa-sys-state-size (asserted by the selftest)
pub fn xa_sys_st0(name_op: Val, env: Val) -> Val {
    vec![
        None,
        0,
        None,
        (if stringp(env) { None } else { env }),
        None,
        None,
        None,
        None,
        None,
        None,
        name_op,
        None,
        None,
        None,
        None,
        0,
        true,
        0,
        None,
        None,
        None,
        None,
        None
    ]
}

/// Compile and lint one Alien-S routine into ("ok" steps) or ("err" message) without touching accumulators.
pub fn xa_sys_compile(name: Val, params: Val, forms: Val) -> Val {
    let name_op = xa_sys_lbl_op(name);
    let env = xa_sys_params(params, None);
    let st0 = xa_sys_st0(name_op, env);
    if name_op.is_none() {
        vec!["err", "sys-fn: name must be a string"]
    } else if al_truthy(xa_sys_name_bad_p(name_op)) {
        vec!["err", "sys-fn: a routine name may not be empty or contain '.'"]
    } else if stringp(env) {
        vec!["err", env]
    } else if (!al_truthy(xa_sys_proper_p(forms))) {
        vec!["err", "sys-fn: malformed body"]
    } else {
        xa_sys_run(name_op, xa_sys_attrs(forms, st0))
    }
}

/// Expand one Alien-S marker (pro/epi/epinr/falls) or raw IR step onto an xa-asm accumulator.
pub fn xa_sys_apply_one(s: Val, acc: Val) -> Val {
    if (head(s) == sym("pro")) {
        xa_rt_pro_with(nth(1, s), nth(2, s), acc)
    } else if (head(s) == sym("epi")) {
        xa_rt_epi_onto(acc)
    } else if (head(s) == sym("falls")) {
        acc
    } else if (head(s) == sym("epinr")) {
        xa_asm(acc, mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5))
    } else {
        cons(s, acc)
    }
}

/// Apply a validated list of lowered Alien-S steps onto an xa-asm instruction accumulator.
pub fn xa_sys_apply(steps: Val, acc: Val) -> Val {
    if steps.is_none() {
        acc
    } else {
        xa_sys_apply(tail(steps), xa_sys_apply_one(head(steps), acc))
    }
}

/// labels this routine defines must not already exist in ACC (second definition of the same routine name etc.)
pub fn xa_sys_acc_dup(acc: Val, defs: Val) -> Val {
    if acc.is_none() {
        None
    } else if ((head(head(acc)) == 0) && al_truthy(xa_sys_memq(nth(1, head(acc)), defs))) {
        nth(1, head(acc))
    } else {
        xa_sys_acc_dup(tail(acc), defs)
    }
}

/// Collect every label string defined in a lowered Alien-S step list for duplicate detection.
pub fn xa_sys_step_labels(steps: Val, acc: Val) -> Val {
    if steps.is_none() {
        acc
    } else if (head(head(steps)) == 0) {
        xa_sys_step_labels(tail(steps), cons(nth(1, head(steps)), acc))
    } else {
        xa_sys_step_labels(tail(steps), acc)
    }
}

/// (xa-sys-fn-onto NAME PARAMS BODY ACC): emit one Alien-S routine onto ACC (an `xa-asm` accumulator), so it is usable
/// as a step inside (xa-asm acc ...). PARAMS/BODY are DATA ('(...) or quasiquote for computed names); a malformed
/// routine raises a compile error naming the routine. (A function, not a macro: macro helper sets are capped at 10000
/// source elements by the compiler's sandbox guard.)
pub fn xa_sys_emit_routine(name: Val, params: Val, body: Val, acc: Val) -> Val {
    let r = xa_sys_compile(name, params, body);
    if (head(r) == "ok") {
        let dup = xa_sys_acc_dup(acc, xa_sys_step_labels(nth(1, r), None));
        if dup.is_none() {
            xa_sys_apply(nth(1, r), acc)
        } else {
            panic!("{}", concat("xa-sys-fn ", name.to_string(), ": label already defined earlier: ", dup));
        }
    } else {
        panic!("{}", concat("xa-sys-fn ", name.to_string(), ": ", nth(1, r)));
    }
}

/// Emit cnt pushes of rax (= tag 7 nil) to zero-initialize large GC root frames.
pub fn xa_rt_pro_loop(cnt: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        acc
    } else {
        let buf = xa_asm(acc, push(0));
        xa_rt_pro_loop((cnt - 1), buf)
    }
}

/// Emit cnt compact push-imm 7 instructions to initialize small GC root slots to nil.
pub fn xa_rt_pro_push7_loop(cnt: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        acc
    } else {
        let buf = xa_asm(acc, push_i(7));
        xa_rt_pro_push7_loop((cnt - 1), buf)
    }
}

/// Initialize extra GC-traced stack frame slots with tagged nil (7) using inline pushes or rax.
pub fn xa_rt_pro_slots(extra: Val, acc: Val) -> Val {
    if (extra <= 0) {
        acc
    } else if (extra <= 4) {
        xa_rt_pro_push7_loop(extra, acc)
    } else {
        let buf = xa_asm(acc, mov_ri(0, 7));
        xa_rt_pro_loop(extra, buf)
    }
}

/// Emit the standard Alien runtime GC-scannable frame prologue: push rbp, nslots tag, rbx/r14/r15, nil slots, and raw scratch.
pub fn xa_rt_pro_with(nslots: Val, rawb: Val, acc: Val) -> Val {
    let buf = xa_asm(acc, push(5));
    let buf_2 = xa_asm(buf, mov_rr(5, 4));
    let buf_3 = xa_asm(buf_2, push_i(nslots));
    let buf_4 = xa_asm(buf_3, push(3));
    let buf_5 = xa_asm(buf_4, push(14));
    let buf_6 = xa_asm(buf_5, push(15));
    let extra = (nslots - 3);
    let buf_7 = xa_rt_pro_slots(extra, buf_6);
    if (rawb > 0) {
        xa_asm(buf_7, sub_ri(4, rawb))
    } else {
        buf_7
    }
}

/// Emit the standard Alien runtime frame epilogue restoring r15/r14/rbx/rsp/rbp and returning.
pub fn xa_rt_epi_onto(acc: Val) -> Val {
    xa_asm(acc, mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), ret())
}

/// Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl (shared by the legacy,
/// portable-runtime, and AIR XAO data emitters).
pub fn xa_rt_data_cstr(lbl: Val, text: Val, acc: Val) -> Val {
    xa_asm(acc, label(lbl), ascii(text), zero_bytes(1), align8())
}

/// Emit a labeled 64-bit integer scalar word into .data.
pub fn xa_rt_data_q(lbl: Val, val: Val, acc: Val) -> Val {
    let buf = xa_asm(acc, label(lbl));
    xa_asm(buf, quad_data(val))
}

/// Convert a 0-based local frame slot index to its negative rbp byte offset below the saved prologue registers
/// (shared by the legacy code generator and the buffer-based init/quote emitters).
pub fn xa_slot_off(slot: i64) -> i64 {
    let s8 = (slot * 8);
    (-40 - s8)
}

/// Emits one static 40-byte first-class builtin closure descriptor (header 10272, entry label, arity, nenv=0, self=nil),
/// self-aligned to 8 bytes: its tagged value is address + 4, so an odd start after an unaligned record reads as tag 5.
pub fn xa_rt_data_bclo(clbl: Val, flbl: Val, arity: Val, acc: Val) -> Val {
    xa_asm(acc, align8(), label(clbl), quad_data(10272), quad_label(flbl), quad_data(arity), quad_data(0), quad_data(7))
}

/// Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words.
pub fn xa_rt_act_emit_u32s_onto(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let w0 = head(xs);
        let w1 = nth(1, xs);
        let q = ((w1 * 4294967296) + w0);
        xa_rt_act_emit_u32s_onto(tail(tail(xs)), xa_asm(acc, quad_data(q)))
    }
}

/// Return the 64 FIPS 180-4 SHA-256 round constants K[0..63].
pub fn xa_rt_act_sha_k_list() -> Val {
    vec![
        1116352408,
        1899447441,
        3049323471,
        3921009573,
        961987163,
        1508970993,
        2453635748,
        2870763221,
        3624381080,
        310598401,
        607225278,
        1426881987,
        1925078388,
        2162078206,
        2614888103,
        3248222580,
        3835390401,
        4022224774,
        264347078,
        604807628,
        770255983,
        1249150122,
        1555081692,
        1996064986,
        2554220882,
        2821834349,
        2952996808,
        3210313671,
        3336571891,
        3584528711,
        113926993,
        338241895,
        666307205,
        773529912,
        1294757372,
        1396182291,
        1695183700,
        1986661051,
        2177026350,
        2456956037,
        2730485921,
        2820302411,
        3259730800,
        3345764771,
        3516065817,
        3600352804,
        4094571909,
        275423344,
        430227734,
        506948616,
        659060556,
        883997877,
        958139571,
        1322822218,
        1537002063,
        1747873779,
        1955562222,
        2024104815,
        2227730452,
        2361852424,
        2428436474,
        2756734187,
        3204031479,
        3329325298
    ]
}

/// Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
/// Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
pub fn xa_rt_act_emit_shani_group_onto(g: Val, acc: Val) -> Val {
    let m0 = (3 + (g & 3));
    let m1 = (3 + ((g + 1) & 3));
    let m3 = (3 + ((g + 3) & 3));
    let koff = (g * 16);
    let a1 = (if (g < 4) { xa_asm(acc, movdqu_xm(m0, 6, koff), pshufb_xx(m0, 8)) } else { acc });
    let a2 = xa_asm(a1, movdqu_xm(0, 8, koff), paddd_xx(0, m0), sha256rnds2_xx(2, 1));
    let a3 = if ((g >= 3) && (g <= 14)) {
        xa_asm(a2, movdqa_xx(7, m0), palignr_xxi(7, m3, 4), paddd_xx(m1, 7), sha256msg2_xx(m1, m0))
    } else {
        a2
    };
    let a4 = xa_asm(a3, pshufd_xxi(0, 0, 14), sha256rnds2_xx(1, 2));
    if ((g >= 1) && (g <= 12)) {
        xa_asm(a4, sha256msg1_xx(m3, m0))
    } else {
        a4
    }
}

/// Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63).
pub fn xa_rt_act_emit_shani_groups_loop(g: Val, acc: Val) -> Val {
    if (g >= 16) {
        acc
    } else {
        xa_rt_act_emit_shani_groups_loop((g + 1), xa_rt_act_emit_shani_group_onto(g, acc))
    }
}

/// Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
/// Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
pub fn xa_rt_act_emit_shani_64rounds_onto(acc: Val) -> Val {
    let __th_1 = xa_asm(acc, movdqa_xx(9, 1), movdqa_xx(10, 2));
    let __th_2 = xa_rt_act_emit_shani_groups_loop(0, __th_1);
    let __th_3 = xa_op2("paddd-xx", 1, 9, __th_2);
    xa_op2("paddd-xx", 2, 10, __th_3)
}

/// Compare two equal-length strings right-to-left so label suffixes (e.g. .L123) diverge immediately.
pub fn xa_str_cmp_rev(s1: String, s2: String, idx: i64) -> i64 {
    if (idx < 0) {
        0
    } else {
        let c1 = al_at(s1, idx);
        let c2 = al_at(s2, idx);
        if (c1 < c2) {
            -1
        } else if (c1 > c2) {
            1
        } else {
            xa_str_cmp_rev(s1, s2, al_wrap((idx - 1)))
        }
    }
}

/// Fast length-first, reverse-byte string comparator providing a total order for AVL symbol trees.
pub fn xa_str_cmp(s1: String, s2: String) -> i64 {
    if (s1 == s2) {
        0
    } else {
        let l1 = s1.len();
        let l2 = s2.len();
        if (l1 < l2) {
            -1
        } else if (l1 > l2) {
            1
        } else {
            xa_str_cmp_rev(s1, s2, al_wrap((l1 - 1)))
        }
    }
}

/// Return the greater of two numbers (used for AVL subtree height maintenance).
pub fn xa_max2(x: Val, y: Val) -> Val {
    if (x > y) {
        x
    } else {
        y
    }
}

/// Insert or update a key-value entry in an immutable Stage-0 AVL map.
pub fn xa_avl_put(k: Val, v: Val, tr: Val) -> Val {
    map_put((if tr.is_none() { HashMap::new() } else { tr }), k, v)
}

/// Look up a string key in an AVL tree, returning (t . val) if present or nil if absent.
pub fn xa_avl_get(k: Val, tr: Val) -> Val {
    if tr.is_none() {
        None
    } else {
        let v = tr.get(k);
        if v.is_none() {
            if tr.contains_key(k) {
                cons(true, None)
            } else {
                None
            }
        } else {
            cons(true, v)
        }
    }
}

/// Look up a key in a hash-map symbol table, returning (t . val) to disambiguate stored nil from absent.
pub fn xa_sb_get(s: Val, sb: Val) -> Val {
    if sb.is_none() {
        None
    } else {
        let v = sb.get(s);
        if v.is_none() {
            if sb.contains_key(s) {
                cons(true, None)
            } else {
                None
            }
        } else {
            cons(true, v)
        }
    }
}

/// Insert or update a key in a hash-map symbol table, lazily allocating the map when nil.
pub fn xa_sb_put(s: Val, v: Val, sb: Val) -> Val {
    map_put((if sb.is_none() { HashMap::new() } else { sb }), s, v)
}

/// Non-consing lookup: returns the stored value directly (nil if absent).
/// ONLY use on maps whose stored values are never nil (else absent vs nil is ambiguous).
pub fn xa_sb_get_val(s: Val, sb: Val) -> Val {
    if sb.is_none() {
        None
    } else {
        sb.get(s)
    }
}

/// Non-consing membership test.
pub fn xa_sb_has_p(s: Val, sb: Val) -> Val {
    if sb.is_none() {
        None
    } else {
        sb.contains_key(s)
    }
}

/// Look up a label's address/entry in the assembler label map, returning (t . val) or nil.
pub fn xa_lbl_get(lbl: Val, ltbl: Val) -> Val {
    if ltbl.is_none() {
        None
    } else {
        let v = ltbl.get(lbl);
        if v.is_none() {
            if ltbl.contains_key(lbl) {
                cons(true, None)
            } else {
                None
            }
        } else {
            cons(true, v)
        }
    }
}

/// Record a label's address/entry in the assembler label map, lazily creating the map if nil.
pub fn xa_lbl_put(lbl: Val, v: Val, ltbl: Val) -> Val {
    map_put((if ltbl.is_none() { HashMap::new() } else { ltbl }), lbl, v)
}

/// Map x86-64 GPR number 0..15 to its 64-bit Intel/GAS register name (rax..r15).
pub fn xa_reg_name(r: i64) -> String {
    match r {
        0 => {
            "rax"
        }
        1 => {
            "rcx"
        }
        2 => {
            "rdx"
        }
        3 => {
            "rbx"
        }
        4 => {
            "rsp"
        }
        5 => {
            "rbp"
        }
        6 => {
            "rsi"
        }
        7 => {
            "rdi"
        }
        8 => {
            "r8"
        }
        9 => {
            "r9"
        }
        10 => {
            "r10"
        }
        11 => {
            "r11"
        }
        12 => {
            "r12"
        }
        13 => {
            "r13"
        }
        14 => {
            "r14"
        }
        _ => {
            "r15"
        }
    }
}

/// Map x86-64 GPR number 0..15 to its low 8-bit register name (al..r15b).
pub fn xa_reg8_name(r: i64) -> String {
    match r {
        0 => {
            "al"
        }
        1 => {
            "cl"
        }
        2 => {
            "dl"
        }
        3 => {
            "bl"
        }
        4 => {
            "spl"
        }
        5 => {
            "bpl"
        }
        6 => {
            "sil"
        }
        7 => {
            "dil"
        }
        8 => {
            "r8b"
        }
        9 => {
            "r9b"
        }
        10 => {
            "r10b"
        }
        11 => {
            "r11b"
        }
        12 => {
            "r12b"
        }
        13 => {
            "r13b"
        }
        14 => {
            "r14b"
        }
        _ => {
            "r15b"
        }
    }
}

/// Map x86-64 GPR number 0..15 to its 32-bit register name (eax..r15d).
pub fn xa_reg32_name(r: i64) -> String {
    match r {
        0 => {
            "eax"
        }
        1 => {
            "ecx"
        }
        2 => {
            "edx"
        }
        3 => {
            "ebx"
        }
        4 => {
            "esp"
        }
        5 => {
            "ebp"
        }
        6 => {
            "esi"
        }
        7 => {
            "edi"
        }
        8 => {
            "r8d"
        }
        9 => {
            "r9d"
        }
        10 => {
            "r10d"
        }
        11 => {
            "r11d"
        }
        12 => {
            "r12d"
        }
        13 => {
            "r13d"
        }
        14 => {
            "r14d"
        }
        _ => {
            "r15d"
        }
    }
}

/// Map x86-64 GPR number 0..15 to its 16-bit register name (ax..r15w).
pub fn xa_reg16_name(r: i64) -> String {
    match r {
        0 => {
            "ax"
        }
        1 => {
            "cx"
        }
        2 => {
            "dx"
        }
        3 => {
            "bx"
        }
        4 => {
            "sp"
        }
        5 => {
            "bp"
        }
        6 => {
            "si"
        }
        7 => {
            "di"
        }
        8 => {
            "r8w"
        }
        9 => {
            "r9w"
        }
        10 => {
            "r10w"
        }
        11 => {
            "r11w"
        }
        12 => {
            "r12w"
        }
        13 => {
            "r13w"
        }
        14 => {
            "r14w"
        }
        _ => {
            "r15w"
        }
    }
}

/// Format an XMM vector register index as its Intel/GAS name (xmm0..xmm15).
pub fn xa_xmm_name(r: i64) -> String {
    concat("xmm", r.to_string())
}

/// Format a YMM AVX register index as its Intel/GAS name (ymm0..ymm15).
pub fn xa_ymm_name(r: i64) -> String {
    concat("ymm", r.to_string())
}

/// Map a condition-code mnemonic string (o/b/e/l/g/...) to its 4-bit x86-64 opcode nibble 0..15.
pub fn xa_cc_code(cc: String) -> i64 {
    if (cc.len() == 0) {
        15
    } else {
        match al_at(cc, 0) {
            110 => {
                if (cc == "ne") {
                    5
                } else if (cc == "no") {
                    1
                } else if (cc == "ns") {
                    9
                } else {
                    15
                }
            }
            101 => {
                if (cc == "e") {
                    4
                } else {
                    15
                }
            }
            108 => {
                if (cc == "l") {
                    12
                } else if (cc == "le") {
                    14
                } else {
                    15
                }
            }
            103 => {
                if (cc == "ge") {
                    13
                } else {
                    15
                }
            }
            97 => {
                if (cc == "a") {
                    7
                } else if (cc == "ae") {
                    3
                } else {
                    15
                }
            }
            98 => {
                if (cc == "b") {
                    2
                } else if (cc == "be") {
                    6
                } else {
                    15
                }
            }
            111 => {
                if (cc == "o") {
                    0
                } else {
                    15
                }
            }
            115 => {
                if (cc == "s") {
                    8
                } else {
                    15
                }
            }
            _ => {
                15
            }
        }
    }
}

/// Format the low 8 bits of an integer as a two-character lowercase hex string via table slice.
pub fn xa_hex_byte(b: i64) -> String {
    let u = (b & 255);
    let off = al_wrap((u << 1));
    (&"000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff"[off..al_wrap((off + 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Format a 16-bit integer as four little-endian lowercase hex characters.
pub fn xa_hex_u16(n: i64) -> String {
    let u = (n & 65535);
    let b0 = (u & 255);
    let b1 = (u >> 8);
    concat(xa_hex_byte(b0), xa_hex_byte(b1))
}

/// Format a 32-bit integer as eight little-endian lowercase hex characters.
pub fn xa_hex_u32(n: i64) -> String {
    let u = (n & 4294967295);
    let lo = (u & 65535);
    let hi = (u >> 16);
    concat(xa_hex_u16(lo), xa_hex_u16(hi))
}

/// Format a 64-bit integer as sixteen little-endian lowercase hex characters.
pub fn xa_hex_u64(n: Val) -> String {
    let lo = al_mod(n, 4294967296);
    let diff = (n - lo);
    let q = al_div(diff, 4294967296);
    let hi = al_mod(q, 4294967296);
    concat(xa_hex_u32(lo), xa_hex_u32(hi))
}

/// Build a hex string of cnt zero bytes using 8-byte chunks for fast padding.
pub fn xa_hex_zeros_loop(cnt: i64, acc: XaIrStrList) -> String {
    if (cnt <= 0) {
        xa_join_rev(acc)
    } else if (cnt >= 8) {
        xa_hex_zeros_loop(al_wrap((cnt - 8)), cons("0000000000000000", acc))
    } else {
        xa_hex_zeros_loop(al_wrap((cnt - 1)), cons("00", acc))
    }
}

/// Tail-recursively hex-encode bytes of an ASCII/raw string slice into a chunk accumulator.
pub fn xa_hex_str_loop(s: String, idx: i64, lim: i64, acc: XaIrStrList) -> String {
    if (idx >= lim) {
        xa_join_rev(acc)
    } else {
        let cc = al_at(s, idx);
        xa_hex_str_loop(s, al_wrap((idx + 1)), lim, cons(xa_hex_byte(cc), acc))
    }
}

/// Encode a raw byte string into lowercase hex for ELF hex output.
pub fn xa_hex_ascii(s: String) -> String {
    xa_hex_str_loop(s, 0, s.len(), None)
}

/// Pack 1 machine-code byte into a tagged fixnum chunk (byte count 1 in bits 56..63).
pub fn xa_pk1(b0: i64) -> i64 {
    (72057594037927936 | (b0 & 255))
}

/// Pack 2 machine-code bytes little-endian into a single fixnum chunk (length 2 in high byte).
pub fn xa_pk2(b0: i64, b1: i64) -> i64 {
    (144115188075855872 | ((b0 & 255) | al_wrap(((b1 & 255) << 8))))
}

/// Pack 3 machine-code bytes little-endian into a single fixnum chunk (length 3 in high byte).
pub fn xa_pk3(b0: i64, b1: i64, b2: i64) -> i64 {
    (216172782113783808 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | al_wrap(((b2 & 255) << 16)))))
}

/// Pack 4 machine-code bytes little-endian into a single fixnum chunk (length 4 in high byte).
pub fn xa_pk4(b0: i64, b1: i64, b2: i64, b3: i64) -> i64 {
    (288230376151711744 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | al_wrap(((b3 & 255) << 24))))))
}

/// Pack 5 machine-code bytes little-endian into a single fixnum chunk (length 5 in high byte).
pub fn xa_pk5(b0: i64, b1: i64, b2: i64, b3: i64, b4: i64) -> i64 {
    (360287970189639680 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | (al_wrap(((b3 & 255) << 24)) | al_wrap(((b4 & 255) << 32)))))))
}

/// Pack 6 machine-code bytes little-endian into a single fixnum chunk (length 6 in high byte).
pub fn xa_pk6(b0: i64, b1: i64, b2: i64, b3: i64, b4: i64, b5: i64) -> i64 {
    (432345564227567616 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | (al_wrap(((b3 & 255) << 24)) | (al_wrap(((b4 & 255) << 32)) | al_wrap(((b5 & 255) << 40))))))))
}

/// Pack a little-endian 32-bit word into a 4-byte fixnum chunk (length 4 in bits 56..63).
pub fn xa_pk_u32(n: i64) -> i64 {
    (288230376151711744 | (n & 4294967295))
}

/// Pack 1 prefix/opcode byte followed by a little-endian 32-bit word into a 5-byte fixnum chunk.
pub fn xa_pk1_u32(b0: i64, n: i64) -> i64 {
    (360287970189639680 | ((b0 & 255) | al_wrap(((n & 4294967295) << 8))))
}

/// Pack 2 prefix/opcode bytes followed by a little-endian 32-bit word into a 6-byte fixnum chunk.
pub fn xa_pk2_u32(b0: i64, b1: i64, n: i64) -> i64 {
    (432345564227567616 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | al_wrap(((n & 4294967295) << 16)))))
}

/// Pack 3 prefix/opcode/ModRM bytes followed by a little-endian 32-bit word into a 7-byte fixnum chunk.
pub fn xa_pk3_u32(b0: i64, b1: i64, b2: i64, n: i64) -> i64 {
    (504403158265495552 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | al_wrap(((n & 4294967295) << 24))))))
}

/// Emit a 64-bit little-endian integer as two 4-byte packed chunks onto the raw byte stream.
pub fn xa_push_u64_raw(n: Val, acc: Val) -> Val {
    if ((n >= 0) && (n <= 1152921504606846975)) {
        let lo = (n & 4294967295);
        let hi = (n >> 32);
        cons(xa_pk_u32(hi), cons(xa_pk_u32(lo), acc))
    } else {
        let lo = al_mod(n, 4294967296);
        let diff = (n - lo);
        let q = al_div(diff, 4294967296);
        let hi = al_mod(q, 4294967296);
        let a1 = cons(xa_pk_u32(lo), acc);
        cons(xa_pk_u32(hi), a1)
    }
}

/// Emit cnt bytes of NOP alignment padding as few instructions using pre-packed 1..7-byte fixnum chunks: the
/// recommended multi-byte forms 0F 1F /0 (3..7 bytes) and 90 / 90 90 for 1..2, so fall-through paths decode fast.
pub fn xa_push_nops_raw(cnt: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        acc
    } else if (cnt >= 7) {
        xa_push_nops_raw(al_wrap((cnt - 7)), cons(504403158273892111, acc))
    } else {
        match cnt {
            6 => {
                cons(432345565370453862, acc)
            }
            5 => {
                cons(360287970194104079, acc)
            }
            4 => {
                cons(288230376155913999, acc)
            }
            3 => {
                cons(216172782113791759, acc)
            }
            2 => {
                cons(144115188075892880, acc)
            }
            _ => {
                cons(72057594037928080, acc)
            }
        }
    }
}

/// Test whether an integer fits in unsigned 32-bit range [0, 2^32 - 1] (enables shorter mov r32, imm32).
pub fn xa_u32_fits(n: Val) -> Val {
    ((n >= 0) && (n <= 4294967295))
}

/// Test whether an integer fits in signed 32-bit range [-2^31, 2^31 - 1].
pub fn xa_i32_fits(n: Val) -> Val {
    ((n >= -2147483648) && (n <= 2147483647))
}

/// Assert that a displacement, immediate, or branch offset fits in signed 32-bit range.
pub fn xa_chk_i32(n: Val, ctx: Val) -> Val {
    if al_truthy(xa_i32_fits(n)) {
        n
    } else {
        panic!("{}", concat("32-bit immediate/disp/rel out of range: ", ctx));
    }
}

/// Verifies a signed 32-bit relocation fits in `i32`, formatting the label name only on overflow to keep the hot path allocation-free.
pub fn xa_chk_i32_lbl(n: Val, lbl: Val) -> Val {
    if ((n >= -2147483648) && (n <= 2147483647)) {
        n
    } else {
        panic!("{}", concat("32-bit immediate/disp/rel out of range: ", xa_gas_lbl(lbl)));
    }
}

/// Test whether a displacement, immediate, or short-branch offset fits in signed 8-bit [-128, 127].
pub fn xa_i8_fits(n: i64) -> bool {
    ((n >= -128) && (n <= 127))
}

/// Return 1 if register index is extended (r8..r15 / xmm8..xmm15), else 0 for REX/VEX encoding.
pub fn xa_reg_hi(r: i64) -> i64 {
    if (r >= 8) {
        1
    } else {
        0
    }
}

/// Extract the low 3-bit hardware register encoding field (0..7).
pub fn xa_reg_lo(r: i64) -> i64 {
    (r & 7)
}

/// Compose an x86-64 REX prefix byte (0x40 | W<<3 | R<<2 | X<<1 | B).
pub fn xa_rex(w: i64, r: i64, x: i64, b: i64) -> i64 {
    (64 | (al_wrap((w << 3)) | (al_wrap((r << 2)) | (al_wrap((x << 1)) | b))))
}

/// Encodes a 64-bit x86-64 REX.W (`0x48`) prefix byte with `R` and `B` high-register bits and `X=0`.
pub fn xa_rex_w1(rhi: i64, bhi: i64) -> i64 {
    (72 | (al_wrap((rhi << 2)) | bhi))
}

/// Encodes an x86-64 REX prefix byte with configurable `W`, `R`, and `B` bits and `X=0`.
pub fn xa_rex_rb(w: i64, rhi: i64, bhi: i64) -> i64 {
    ((64 | al_wrap((w << 3))) | (al_wrap((rhi << 2)) | bhi))
}

/// Encodes a 64-bit REX.W (`0x48`) prefix byte with only the `B` register-extension bit set.
pub fn xa_rex_b(bhi: i64) -> i64 {
    (72 | bhi)
}

/// Compose an x86-64 ModR/M byte (mod<<6 | reg<<3 | rm).
pub fn xa_modrm(m: i64, reg: i64, rm: i64) -> i64 {
    (al_wrap((m << 6)) | (al_wrap((reg << 3)) | rm))
}

/// O1 streaming peephole emitter: folds push/pop, jmp-to-next-label, redundant movs, and dead imm loads.
/// It has no lookahead, so only flag-preserving shifts by 0 are dropped here (never `add/sub/or/xor r, 0`).
pub fn xa_peep_emit(ins: Val, acc: Val) -> Val {
    let op2 = head(ins);
    if acc.is_none() {
        match op2 {
            1 | 94 => {
                if (nth(1, ins) == nth(2, ins)) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            34 | 35 | 36 => {
                if (nth(2, ins) == 0) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            _ => {
                cons(ins, acc)
            }
        }
    } else {
        let prev = head(acc);
        let op1 = head(prev);
        match op2 {
            0 => {
                if (((op1 == 7) || (op1 == 8)) && (nth(1, prev) == nth(1, ins))) {
                    cons(ins, tail(acc))
                } else {
                    cons(ins, acc)
                }
            }
            1 => {
                if (nth(1, ins) == nth(2, ins)) {
                    acc
                } else if (op1 == 1) {
                    xa_peep_fold_movmov(prev, ins, acc)
                } else if ((op1 == 4) && (nth(1, prev) == nth(1, ins))) {
                    xa_peep_emit(ins, tail(acc))
                } else {
                    cons(ins, acc)
                }
            }
            2 => {
                if ((op1 == 3) && (nth(1, prev) == 5) && (nth(2, ins) == 5) && (nth(2, prev) == nth(3, ins))) {
                    xa_peep_fold_storeload(nth(3, prev), nth(1, ins), acc)
                } else if ((op1 == 2) &&
                    (nth(1, prev) == nth(1, ins)) &&
                    (nth(2, prev) == nth(2, ins)) &&
                    (nth(3, prev) == nth(3, ins)) &&
                    (!(nth(1, prev) == nth(2, prev)))) {
                    acc
                } else {
                    if (nth(2, ins) == 5) {
                        let fw = xa_peep_fwd_storeload2(ins, acc);
                        if fw.is_none() {
                            cons(ins, acc)
                        } else {
                            fw
                        }
                    } else {
                        cons(ins, acc)
                    }
                }
            }
            4 => {
                if (((op1 == 4) || (op1 == 1)) && (nth(1, prev) == nth(1, ins))) {
                    xa_peep_emit(ins, tail(acc))
                } else {
                    cons(ins, acc)
                }
            }
            34 | 35 | 36 => {
                if (nth(2, ins) == 0) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            19 => {
                if (op1 == 18) {
                    xa_peep_fold_pp(nth(1, prev), nth(1, ins), tail(acc))
                } else {
                    cons(ins, acc)
                }
            }
            79 => {
                if ((op1 == 79) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            80 => {
                if (((op1 == 79) && (nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
                    ((op1 == 80) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins)))) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            94 => {
                if (nth(1, ins) == nth(2, ins)) {
                    acc
                } else if ((op1 == 94) &&
                    (((nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
                        ((nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))))) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            _ => {
                cons(ins, acc)
            }
        }
    }
}

/// O1 peephole rule canceling back-to-back inverse or overwritten mov-rr pairs.
pub fn xa_peep_fold_movmov(prev: Val, ins: Val, acc: Val) -> Val {
    let p1 = nth(1, prev);
    let p2 = nth(2, prev);
    let i1 = nth(1, ins);
    let i2 = nth(2, ins);
    if ((p1 == i2) && (p2 == i1)) {
        acc
    } else if (p1 == i1) {
        if (p2 == i2) {
            acc
        } else if (!(i2 == i1)) {
            xa_peep_emit(ins, tail(acc))
        } else {
            cons(ins, acc)
        }
    } else {
        cons(ins, acc)
    }
}

/// Fold push src; pop dst into nothing (same reg) or mov-rr dst, src during O1 peephole.
pub fn xa_peep_fold_pp(src: Val, dst: Val, acc: Val) -> Val {
    if (src == dst) {
        acc
    } else {
        xa_peep_emit(vec![1, dst, src], acc)
    }
}

/// Forward a value stored to [rbp+off] directly into an immediate reload from the same stack slot.
pub fn xa_peep_fold_storeload(sreg: Val, dreg: Val, acc: Val) -> Val {
    if (sreg == dreg) {
        acc
    } else {
        xa_peep_emit(vec![1, dreg, sreg], acc)
    }
}

/// Detect flag-preserving no-op IR instructions (self-moves, shifts by 0) to drop anywhere. `add/sub/or/xor r, 0`
/// are NOT listed: they rewrite ZF/SF/PF/CF/OF, so they may only be elided when the next real instruction kills EFLAGS.
pub fn xa_peep_nop_p(ins: Val) -> Val {
    let op = head(ins);
    match op {
        1 | 94 => {
            (nth(1, ins) == nth(2, ins))
        }
        34 | 35 | 36 => {
            (nth(2, ins) == 0)
        }
        _ => {
            None
        }
    }
}

/// Tail-recursively drive the O1 peephole pass over an IR stream; returns `'xa-need-norm` if symbolic opcodes appear.
pub fn xa_peep_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let i1 = head(xs);
        let r1 = tail(xs);
        let op = head(i1);
        match op {
            0 | 1 | 2 | 4 | 19 | 79 | 80 | 94 => {
                xa_peep_loop(r1, xa_peep_emit(i1, acc))
            }
            34 | 35 | 36 => {
                if (nth(2, i1) == 0) {
                    xa_peep_loop(r1, acc)
                } else {
                    xa_peep_loop(r1, cons(i1, acc))
                }
            }
            11 | 12 | 32 | 33 => {
                if ((nth(2, i1) == 0) && al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(r1)))) {
                    xa_peep_loop(r1, acc)
                } else {
                    xa_peep_loop(r1, cons(i1, acc))
                }
            }
            _ => {
                if numberp(op) {
                    xa_peep_loop(r1, cons(i1, acc))
                } else {
                    sym("xa-need-norm")
                }
            }
        }
    }
}

/// Run the O1 peephole optimizer over an instruction list, normalizing symbolic opcodes lazily on demand.
pub fn xa_peephole(insts: Val) -> Val {
    let res = xa_peep_loop(insts, None);
    if al_eq(res, sym("xa-need-norm")) {
        xa_peep_loop(xa_norm_insts_loop(insts, None), None)
    } else {
        res
    }
}

/// Identify data/alignment pseudo-ops (opcodes 46..51) that must survive dead-code stripping at O2.
pub fn xa_o2_pseudo_p(op: Val) -> Val {
    ((op >= 46) && (op <= 51))
}

/// Identify unconditional control-flow terminators (jmp, jmp-s, ret, jmp-r) that start dead-code regions at O2.
pub fn xa_o2_term_p(op: Val) -> Val {
    ((op == 7) || ((op == 8) || ((op == 21) || (op == 60))))
}

/// Test whether an instruction is a direct jmp or jcc targeting a specific label.
pub fn xa_o2_branch_to_p(ins: Val, lbl: Val) -> Val {
    let op = head(ins);
    if ((op == 7) || (op == 8)) {
        (nth(1, ins) == lbl)
    } else if ((op == 5) || (op == 6)) {
        (nth(2, ins) == lbl)
    } else {
        None
    }
}

/// Test whether an instruction unconditionally overwrites a register without reading it first.
pub fn xa_o2_overwrites_reg_p(ins: Val, reg: Val) -> Val {
    let op = head(ins);
    match op {
        4 | 16 => {
            (nth(1, ins) == reg)
        }
        1 | 2 | 14 => {
            ((nth(1, ins) == reg) && (!(nth(2, ins) == reg)))
        }
        _ => {
            None
        }
    }
}

/// Advance past consecutive numeric label definitions to inspect the first real instruction at that address.
pub fn xa_o2_skip_labels(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_eq(head(head(xs)), 0) {
        xa_o2_skip_labels(tail(xs))
    } else {
        xs
    }
}

/// Promote a small jump-threading alist to a hash map when more than 8 labels are recorded.
pub fn xa_o2_fwd_alist_to_map(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let e = head(xs);
        xa_o2_fwd_alist_to_map(tail(xs), map_put(m, head(e), tail(e)))
    }
}

/// Insert a label -> forward-target entry into the O2 jump-threading table (alist for <=8 entries, hash map above).
pub fn xa_o2_fwd_put(lbl: Val, val: Val, tbl: Val, cnt: Val) -> Val {
    if (cnt < 8) {
        cons(cons(lbl, val), tbl)
    } else if (cnt == 8) {
        map_put(xa_o2_fwd_alist_to_map(reverse(tbl), HashMap::new()), lbl, val)
    } else {
        map_put(tbl, lbl, val)
    }
}

/// Build the O2 jump-threading table mapping labels that land directly on jmp or ret to their targets;
/// returns `'xa-need-norm` if any symbolic (non-numeric) opcode is encountered.
pub fn xa_o2_build_fwd_loop(xs: Val, tbl: Val, cnt: Val) -> Val {
    if xs.is_none() {
        tbl
    } else {
        let ins = head(xs);
        let op = head(ins);
        if al_eq(op, 0) {
            let nxt = xa_o2_skip_labels(tail(xs));
            if nxt.is_none() {
                xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
            } else {
                let lbl = nth(1, ins);
                let ni = head(nxt);
                let nop = head(ni);
                if (!numberp(nop)) {
                    sym("xa-need-norm")
                } else if ((nop == 7) || (nop == 8)) {
                    let dst = nth(1, ni);
                    if (!(lbl == dst)) {
                        xa_o2_build_fwd_loop(tail(xs), xa_o2_fwd_put(lbl, cons(1, dst), tbl, cnt), al_wrap((cnt + 1)))
                    } else {
                        xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
                    }
                } else if (nop == 21) {
                    xa_o2_build_fwd_loop(tail(xs), xa_o2_fwd_put(lbl, cons(2, true), tbl, cnt), al_wrap((cnt + 1)))
                } else {
                    xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
                }
            }
        } else if numberp(op) {
            xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
        } else {
            sym("xa-need-norm")
        }
    }
}

/// Chase up to hops entries in the O2 jump-threading table, collapsing jump chains and jmp-to-ret.
pub fn xa_o2_resolve_lbl(lbl: Val, ftbl: Val, hops: Val, isjmp: Val) -> Val {
    if (hops <= 0) {
        cons(1, lbl)
    } else {
        let ent = xa_lbl_get_val(lbl, ftbl);
        if ent.is_none() {
            cons(1, lbl)
        } else if (head(ent) == 2) {
            if al_truthy(isjmp) {
                cons(2, true)
            } else {
                cons(1, lbl)
            }
        } else {
            let dst = tail(ent);
            if (dst == lbl) {
                cons(1, lbl)
            } else {
                xa_o2_resolve_lbl(dst, ftbl, al_wrap((hops - 1)), isjmp)
            }
        }
    }
}

/// Rewrite jmp/jcc targets through the O2 jump-threading table (converting jmp-to-ret into ret).
pub fn xa_o2_thread_inst(ins: Val, ftbl: Val) -> Val {
    if ftbl.is_none() {
        ins
    } else {
        let op = head(ins);
        if ((op == 7) || (op == 8)) {
            let lbl = nth(1, ins);
            let res = xa_o2_resolve_lbl(lbl, ftbl, 4, true);
            if (head(res) == 2) {
                vec![21]
            } else if (!(tail(res) == lbl)) {
                vec![7, tail(res)]
            } else {
                ins
            }
        } else if ((op == 5) || (op == 6)) {
            let lbl = nth(2, ins);
            let res = xa_o2_resolve_lbl(lbl, ftbl, 4, None);
            if (!(tail(res) == lbl)) {
                vec![5, nth(1, ins), tail(res)]
            } else {
                ins
            }
        } else {
            ins
        }
    }
}

/// Register-only instruction (no store, call, branch, label or implicit register) that a stack-slot reload may be
/// forwarded across: returns its destination register, -1 if it writes only flags, or nil if it is not such an op.
pub fn xa_peep_fwd_dst(x: Val) -> Val {
    match head(x) {
        1 | 2 | 4 | 14 | 15 | 16 | 11 | 12 | 23 | 24 | 25 | 26 | 27 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 77 | 61 | 62 | 38 | 40 | 42 | 44 | 163 => {
            nth(1, x)
        }
        10 | 13 | 22 | 28 => {
            -1
        }
        _ => {
            None
        }
    }
}

/// Walk back over at most `k` already-emitted instructions looking for a store `mov [rbp+off], S` or prior load
/// `mov R, [rbp+off]` that a reload of [rbp+off] can be forwarded from; `wmask` accumulates registers written on the
/// way. Only register-only ops, conditional branches (fall-through path), and 8-byte stores (`mov-mr`/`mov-mi64`) to
/// OTHER, non-overlapping rbp slots may intervene; anything writing rbp is a blocker. Returns source reg, or nil.
pub fn xa_peep_fwd_find(xs: Val, off: Val, k: Val, wmask: Val) -> Val {
    if (xs.is_none() || (k <= 0)) {
        None
    } else {
        let x = head(xs);
        let op = head(x);
        if (op == 3) {
            if (!(nth(1, x) == 5)) {
                None
            } else if (nth(2, x) == off) {
                let sr = nth(3, x);
                if ((sr == 5) || (sr == 4) || (!((wmask & al_wrap((1 << (sr & 63)))) == 0))) {
                    None
                } else {
                    sr
                }
            } else if ((al_wrap((nth(2, x) - off)) >= 8) || (al_wrap((off - nth(2, x))) >= 8)) {
                xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
            } else {
                None
            }
        } else if (op == 142) {
            if ((nth(1, x) == 5) && ((al_wrap((nth(2, x) - off)) >= 8) || (al_wrap((off - nth(2, x))) >= 8))) {
                xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
            } else {
                None
            }
        } else if (op == 2) {
            let xd = nth(1, x);
            if (xd == 5) {
                None
            } else if ((nth(2, x) == 5) &&
                (nth(3, x) == off) &&
                (!(xd == 4)) &&
                ((wmask & al_wrap((1 << (xd & 63)))) == 0)) {
                xd
            } else {
                xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), (wmask | al_wrap((1 << (xd & 63)))))
            }
        } else if ((op == 5) || (op == 6)) {
            xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
        } else {
            let xd = xa_peep_fwd_dst(x);
            if xd.is_none() {
                None
            } else if (xd == -1) {
                xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
            } else if (xd == 5) {
                None
            } else {
                xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), (wmask | al_wrap((1 << (xd & 63)))))
            }
        }
    }
}

/// Store/load-to-load forwarding: `mov [rbp+off], S` or `mov S, [rbp+off]` followed by `mov D, [rbp+off]` becomes
/// `mov D, S` (or drops the reload when D = S) when intervening instructions leave S and the slot intact (no GC).
/// Returns the new accumulator, or nil when the pattern does not apply.
pub fn xa_peep_fwd_storeload2(ins: Val, acc: Val) -> Val {
    if (acc.is_none() || (!(nth(2, ins) == 5))) {
        None
    } else {
        let sr = xa_peep_fwd_find(acc, nth(3, ins), 8, 0);
        if sr.is_none() {
            None
        } else if (sr == nth(1, ins)) {
            acc
        } else {
            cons(vec![1, nth(1, ins), sr], acc)
        }
    }
}

/// O2 peephole rule folding dead lea overwrites and combining lea + mov-rm/lea displacements within i32.
pub fn xa_peep_o2_fold_lea(prev: Val, ins: Val, op2: Val, acc: Val, rem: Val) -> Val {
    if (nth(1, prev) == nth(1, ins)) {
        if (op2 == 4) {
            xa_peep_o2_emit(ins, tail(acc), rem)
        } else if ((op2 == 1) && (!(nth(2, ins) == nth(1, ins)))) {
            xa_peep_o2_emit(ins, tail(acc), rem)
        } else if (((op2 == 2) || (op2 == 14)) && (nth(1, prev) == nth(2, ins))) {
            let sum_2 = (nth(3, prev) + nth(3, ins));
            if al_truthy(xa_i32_fits(sum_2)) {
                xa_peep_o2_emit(vec![op2, nth(1, ins), nth(2, prev), sum_2], tail(acc), rem)
            } else {
                cons(ins, acc)
            }
        } else {
            cons(ins, acc)
        }
    } else {
        cons(ins, acc)
    }
}

/// Test whether an instruction writes a register or imposes a barrier to cross-instruction peephole copy tracking.
pub fn xa_peep_op_modifies_reg_p(ins: Val, reg: Val) -> Val {
    let op = head(ins);
    match op {
        3 | 10 | 13 | 17 | 22 | 28 | 39 | 41 | 43 | 45 | 71 | 75 | 136 | 142 | 144 | 150 | 79 | 81 | 82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 94 | 95 | 96 | 97 | 98 | 99 | 100 | 101 | 102 | 105 | 106 | 107 | 108 | 109 | 110 | 111 | 112 | 113 | 114 | 115 | 116 | 117 | 118 | 119 | 121 | 122 | 123 | 124 | 125 | 126 | 127 | 128 | 129 | 130 | 131 | 133 | 134 | 161 | 162 | 164 | 165 | 166 | 167 | 168 | 169 | 170 | 171 | 172 | 173 | 174 | 175 | 176 => {
            None
        }
        1 | 2 | 4 | 11 | 12 | 14 | 15 | 16 | 23 | 24 | 25 | 26 | 27 | 29 | 30 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 70 | 77 | 78 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 138 | 139 | 141 | 143 | 148 | 163 => {
            (nth(1, ins) == reg)
        }
        76 | 140 | 145 => {
            (nth(2, ins) == reg)
        }
        _ => {
            true
        }
    }
}

/// Test whether a single lookahead instruction is guaranteed to clobber EFLAGS without reading them.
pub fn xa_peep_eflags_safe_next_p(ins: Val) -> Val {
    if pairp(ins).is_none() {
        None
    } else {
        match head(ins) {
            9 | 10 | 11 | 12 | 13 | 21 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 31 | 32 | 33 | 59 | 163 => {
                true
            }
            _ => {
                None
            }
        }
    }
}

/// Test whether EFLAGS is provably dead across at most `depth` straight-line non-flag-reading instructions before
/// reaching an instruction that unconditionally kills EFLAGS without reading them.
pub fn xa_peep_eflags_dead_p(xs: Val, depth: Val) -> Val {
    if (xs.is_none() || (depth <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if al_truthy(xa_peep_nop_p(ins)) {
            xa_peep_eflags_dead_p(tail(xs), depth)
        } else if ((op == 50) || (op == 51)) {
            xa_peep_eflags_dead_p(tail(xs), depth)
        } else if al_truthy(xa_peep_eflags_safe_next_p(ins)) {
            true
        } else {
            match op {
                1 | 2 | 3 | 4 | 14 | 15 | 16 | 17 | 18 | 19 | 34 | 35 | 36 | 38 | 39 | 40 | 41 | 42 | 43 | 44 | 45 | 56 | 70 | 71 | 135 | 136 | 142 | 150 => {
                    xa_peep_eflags_dead_p(tail(xs), al_wrap((depth - 1)))
                }
                _ => {
                    None
                }
            }
        }
    }
}

/// Detect `add/sub/or/xor r, 0`: its only effect is on EFLAGS, so it is droppable only when the next real
/// instruction overwrites EFLAGS without reading them (else `je`/`jo`/`setcc` would observe stale flags).
pub fn xa_peep_dead_zero_alu_p(ins: Val, next_ins: Val) -> Val {
    let op = head(ins);
    if ((op == 11) || (op == 12) || (op == 32) || (op == 33)) {
        (if (nth(2, ins) == 0) { xa_peep_eflags_safe_next_p(next_ins) } else { None })
    } else {
        None
    }
}

/// Scan lookahead instruction stream skipping nops and align directives to find the next real instruction.
pub fn xa_peep_next_real_ins(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(xa_peep_nop_p(head(xs))) {
        xa_peep_next_real_ins(tail(xs))
    } else if al_truthy({
        let op = head(head(xs));
        (al_eq(op, 50) || al_eq(op, 51))
    }) {
        xa_peep_next_real_ins(tail(xs))
    } else {
        head(xs)
    }
}

/// Drop a dead pure register producer `prev2` sitting immediately behind a non-reading `mov-mr`/`mov-mi64` store
/// `prev` when `ins` unconditionally overwrites `prev2`'s destination register without reading it.
pub fn xa_peep_o2_dead_before_store(prev: Val, ins: Val, acc: Val, rem: Val) -> Val {
    if tail(acc).is_none() {
        None
    } else {
        let prev2 = head(tail(acc));
        let op2a = head(prev2);
        if ((op2a == 1) || (op2a == 4) || (op2a == 14) || ((op2a == 2) && (nth(2, prev2) == 5))) {
            let ra = nth(1, prev2);
            let op1 = head(prev);
            if (al_truthy(xa_o2_overwrites_reg_p(ins, ra)) &&
                (!(nth(1, prev) == ra)) &&
                ((op1 == 142) || (!(nth(3, prev) == ra)))) {
                xa_peep_o2_emit(ins, cons(prev, tail(tail(acc))), rem)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Process mov-rr against immediate previous instruction in O2 peephole pass.
pub fn xa_peep_o2_emit_mov(prev: Val, ins: Val, acc: Val, rem: Val) -> Val {
    let op1 = head(prev);
    if (op1 == 1) {
        xa_peep_o2_fold_movmov(prev, ins, acc, rem)
    } else if (op1 == 14) {
        xa_peep_o2_fold_lea(prev, ins, 1, acc, rem)
    } else if ((op1 == 4) && (nth(1, prev) == nth(1, ins)) && (!(nth(2, ins) == nth(1, ins)))) {
        xa_peep_o2_emit(ins, tail(acc), rem)
    } else if ((op1 == 2) &&
        (nth(2, prev) == 5) &&
        (nth(1, prev) == nth(1, ins)) &&
        (!(nth(2, ins) == nth(1, ins)))) {
        xa_peep_o2_emit(ins, tail(acc), rem)
    } else if ((op1 == 3) || (op1 == 142)) {
        let ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem);
        if ds.is_none() {
            cons(ins, acc)
        } else {
            ds
        }
    } else {
        cons(ins, acc)
    }
}

/// Fold `mov r, 0` into the shorter zero-latency `xor r64, r64` (`27`) when EFLAGS is provably dead and
/// the next instruction does not immediately overwrite or copy-fold `r`.
pub fn xa_peep_o2_zero_ri(ins: Val, acc: Val, rem: Val) -> Val {
    if ((nth(2, ins) == 0) &&
        (!(pairp(rem) &&
            (al_truthy(xa_o2_overwrites_reg_p(head(rem), nth(1, ins))) ||
                ((head(head(rem)) == 1) && (nth(2, head(rem)) == nth(1, ins)))))) &&
        al_truthy(xa_peep_eflags_dead_p(rem, 3))) {
        cons(vec![27, nth(1, ins), nth(1, ins)], acc)
    } else {
        cons(ins, acc)
    }
}

/// Primary O2 streaming peephole emitter adding label branch-fallthrough elimination, base forwarding, and lea folding.
/// EFLAGS-visible rewrites (zero-imm ALU elision, add/sub/shl/sar folds) lazily inspect `rem` for a flag-killing next instruction.
pub fn xa_peep_o2_emit(ins: Val, acc: Val, rem: Val) -> Val {
    let op2 = head(ins);
    if acc.is_none() {
        if (op2 == 4) {
            xa_peep_o2_zero_ri(ins, acc, rem)
        } else if (((op2 == 11) || (op2 == 12) || (op2 == 32) || (op2 == 33)) &&
            (nth(2, ins) == 0) &&
            al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
            acc
        } else {
            cons(ins, acc)
        }
    } else {
        let prev = head(acc);
        let op1 = head(prev);
        match op2 {
            0 => {
                xa_peep_o2_emit_lbl(ins, acc, rem)
            }
            1 => {
                if (nth(1, ins) == nth(2, ins)) {
                    acc
                } else if ((!tail(acc).is_none()) && (head(head(tail(acc))) == 1)) {
                    let prev2 = head(tail(acc));
                    let ra = nth(1, prev2);
                    let rb = nth(2, prev2);
                    let i1 = nth(1, ins);
                    let i2 = nth(2, ins);
                    if ((((i1 == rb) && (i2 == ra)) || ((i1 == ra) && (i2 == rb))) &&
                        (xa_peep_op_modifies_reg_p(prev, ra)).is_none() &&
                        (xa_peep_op_modifies_reg_p(prev, rb)).is_none()) {
                        acc
                    } else {
                        xa_peep_o2_emit_mov(prev, ins, acc, rem)
                    }
                } else {
                    xa_peep_o2_emit_mov(prev, ins, acc, rem)
                }
            }
            2 => {
                if (op1 == 1) {
                    if ((nth(1, prev) == nth(1, ins)) && (nth(1, prev) == nth(2, ins))) {
                        xa_peep_o2_emit(vec![2, nth(1, ins), nth(2, prev), nth(3, ins)], tail(acc), rem)
                    } else {
                        xa_peep_o2_emit_copy3(prev, ins, acc, rem)
                    }
                } else if (op1 == 14) {
                    xa_peep_o2_fold_lea(prev, ins, 2, acc, rem)
                } else if ((op1 == 3) && (nth(1, prev) == 5) && (nth(2, ins) == 5) && (nth(2, prev) == nth(3, ins))) {
                    xa_peep_o2_fold_storeload(nth(3, prev), nth(1, ins), acc, rem)
                } else if ((op1 == 2) &&
                    (nth(1, prev) == nth(1, ins)) &&
                    (nth(2, prev) == nth(2, ins)) &&
                    (nth(3, prev) == nth(3, ins)) &&
                    (!(nth(1, prev) == nth(2, prev)))) {
                    acc
                } else {
                    let ds = if ((op1 == 3) || (op1 == 142)) {
                        xa_peep_o2_dead_before_store(prev, ins, acc, rem)
                    } else {
                        None
                    };
                    if (!ds.is_none()) {
                        ds
                    } else if (nth(2, ins) == 5) {
                        let fw = xa_peep_fwd_storeload2(ins, acc);
                        if fw.is_none() {
                            cons(ins, acc)
                        } else {
                            fw
                        }
                    } else {
                        cons(ins, acc)
                    }
                }
            }
            3 => {
                if ((op1 == 1) && (nth(3, ins) == nth(1, prev)) && (!(nth(1, prev) == nth(2, prev)))) {
                    cons(vec![3, nth(1, ins), nth(2, ins), nth(2, prev)], acc)
                } else if ((op1 == 2) &&
                    (nth(2, prev) == 5) &&
                    (nth(1, ins) == 5) &&
                    (nth(1, prev) == nth(3, ins)) &&
                    (nth(3, prev) == nth(2, ins)) &&
                    (!(nth(1, prev) == 5))) {
                    acc
                } else if ((op1 == 3) && (nth(1, prev) == 5) && (nth(1, ins) == 5) && (nth(2, prev) == nth(2, ins))) {
                    xa_peep_o2_emit(ins, tail(acc), rem)
                } else {
                    cons(ins, acc)
                }
            }
            4 => {
                if (op1 == 14) {
                    xa_peep_o2_fold_lea(prev, ins, 4, acc, rem)
                } else if ((op1 == 4) && (nth(1, prev) == nth(1, ins))) {
                    xa_peep_o2_emit(ins, tail(acc), rem)
                } else if (op1 == 1) {
                    if (nth(1, prev) == nth(1, ins)) {
                        xa_peep_o2_emit(ins, tail(acc), rem)
                    } else {
                        xa_peep_o2_emit_copy3(prev, ins, acc, rem)
                    }
                } else if ((op1 == 2) && (nth(2, prev) == 5) && (nth(1, prev) == nth(1, ins))) {
                    xa_peep_o2_emit(ins, tail(acc), rem)
                } else if ((op1 == 3) || (op1 == 142)) {
                    let ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem);
                    if (!ds.is_none()) {
                        ds
                    } else {
                        xa_peep_o2_zero_ri(ins, acc, rem)
                    }
                } else {
                    xa_peep_o2_zero_ri(ins, acc, rem)
                }
            }
            11 => {
                if ((nth(2, ins) == 0) && al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
                    acc
                } else if ((op1 == 11) &&
                    (nth(1, prev) == nth(1, ins)) &&
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
                    let sum_2 = (nth(2, prev) + nth(2, ins));
                    if (sum_2 == 0) {
                        tail(acc)
                    } else if al_truthy(xa_i32_fits(sum_2)) {
                        xa_peep_o2_emit(vec![11, nth(1, ins), sum_2], tail(acc), rem)
                    } else {
                        cons(ins, acc)
                    }
                } else {
                    cons(ins, acc)
                }
            }
            12 => {
                if ((nth(2, ins) == 0) && al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
                    acc
                } else if ((op1 == 12) &&
                    (nth(1, prev) == nth(1, ins)) &&
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
                    let sum_2 = (nth(2, prev) + nth(2, ins));
                    if (sum_2 == 0) {
                        tail(acc)
                    } else if al_truthy(xa_i32_fits(sum_2)) {
                        xa_peep_o2_emit(vec![12, nth(1, ins), sum_2], tail(acc), rem)
                    } else {
                        cons(ins, acc)
                    }
                } else {
                    cons(ins, acc)
                }
            }
            14 => {
                if (op1 == 1) {
                    if ((nth(1, prev) == nth(1, ins)) && (nth(1, prev) == nth(2, ins))) {
                        xa_peep_o2_emit(vec![14, nth(1, ins), nth(2, prev), nth(3, ins)], tail(acc), rem)
                    } else {
                        xa_peep_o2_emit_copy3(prev, ins, acc, rem)
                    }
                } else if (op1 == 14) {
                    xa_peep_o2_fold_lea(prev, ins, 14, acc, rem)
                } else if ((op1 == 3) || (op1 == 142)) {
                    let ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem);
                    if ds.is_none() {
                        cons(ins, acc)
                    } else {
                        ds
                    }
                } else {
                    cons(ins, acc)
                }
            }
            16 => {
                if (op1 == 1) {
                    xa_peep_o2_emit_copy3(prev, ins, acc, rem)
                } else if ((op1 == 3) || (op1 == 142)) {
                    let ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem);
                    if ds.is_none() {
                        cons(ins, acc)
                    } else {
                        ds
                    }
                } else {
                    cons(ins, acc)
                }
            }
            19 => {
                if (op1 == 18) {
                    xa_peep_o2_fold_pp(nth(1, prev), nth(1, ins), tail(acc), rem)
                } else {
                    cons(ins, acc)
                }
            }
            31 => {
                if ((op1 == 31) && (nth(1, prev) == nth(1, ins))) {
                    let k = (nth(2, prev) & nth(2, ins));
                    xa_peep_o2_emit(vec![31, nth(1, ins), k], tail(acc), rem)
                } else {
                    cons(ins, acc)
                }
            }
            34 => {
                if (nth(2, ins) == 0) {
                    acc
                } else if ((op1 == 34) &&
                    (nth(1, prev) == nth(1, ins)) &&
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
                    let k1 = nth(2, prev);
                    let k2 = nth(2, ins);
                    let sum_2 = (k1 + k2);
                    if ((k1 > 0) && (k1 < 64) && (k2 > 0) && (k2 < 64) && (sum_2 < 64)) {
                        xa_peep_o2_emit(vec![34, nth(1, ins), sum_2], tail(acc), rem)
                    } else {
                        cons(ins, acc)
                    }
                } else {
                    cons(ins, acc)
                }
            }
            36 => {
                if (nth(2, ins) == 0) {
                    acc
                } else if ((op1 == 36) &&
                    (nth(1, prev) == nth(1, ins)) &&
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
                    let k1 = nth(2, prev);
                    let k2 = nth(2, ins);
                    let sum_2 = (k1 + k2);
                    if ((k1 > 0) && (k1 < 64) && (k2 > 0) && (k2 < 64) && (sum_2 < 64)) {
                        xa_peep_o2_emit(vec![36, nth(1, ins), sum_2], tail(acc), rem)
                    } else {
                        cons(ins, acc)
                    }
                } else {
                    cons(ins, acc)
                }
            }
            35 => {
                if (nth(2, ins) == 0) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            32 | 33 => {
                if ((nth(2, ins) == 0) && al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            79 => {
                if ((op1 == 79) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            80 => {
                if (((op1 == 79) && (nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
                    ((op1 == 80) && (nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins)))) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            94 => {
                if ((op1 == 94) &&
                    (((nth(1, prev) == nth(2, ins)) && (nth(2, prev) == nth(1, ins))) ||
                        ((nth(1, prev) == nth(1, ins)) && (nth(2, prev) == nth(2, ins))))) {
                    acc
                } else {
                    cons(ins, acc)
                }
            }
            _ => {
                cons(ins, acc)
            }
        }
    }
}

/// Drop redundant jumps/conditional branches immediately preceding their target label (even across align16).
pub fn xa_peep_o2_emit_lbl(ins: Val, acc: Val, rem: Val) -> Val {
    let lbl = nth(1, ins);
    let prev = head(acc);
    if al_truthy(xa_o2_branch_to_p(prev, lbl)) {
        xa_peep_o2_emit(ins, tail(acc), rem)
    } else if ((head(prev) == 51) &&
        (!tail(acc).is_none()) &&
        al_truthy(xa_o2_branch_to_p(head(tail(acc)), lbl))) {
        xa_peep_o2_emit(ins, cons(prev, tail(tail(acc))), rem)
    } else {
        cons(ins, acc)
    }
}

/// Identify single-destination producer ops (mov/lea/mov-rrip) eligible for O2 3-instruction copy retargeting.
pub fn xa_peep_o2_copy3_src_p(op: Val) -> Val {
    ((op == 1) || ((op == 2) || ((op == 14) || ((op == 4) || (op == 16)))))
}

/// Retarget a producer instruction directly to the final destination register in O2 copy3 folding.
pub fn xa_peep_o2_copy3_rewrite(prev2: Val, rc: Val) -> Val {
    let op2a = head(prev2);
    if ((op2a == 2) || (op2a == 14)) {
        vec![op2a, rc, nth(2, prev2), nth(3, prev2)]
    } else {
        vec![op2a, rc, nth(2, prev2)]
    }
}

/// Identify register-immediate ALU/shift opcodes eligible for O2 `mov rA,rB; op rA,imm; mov rB,rA; kill rA` folding.
pub fn xa_peep_o2_alu_ri_p(op: Val) -> Val {
    (
        (op == 11) ||
        (
            (op == 12) ||
            ((op == 31) || ((op == 32) || ((op == 33) || ((op == 34) || ((op == 35) || (op == 36))))))
        )
    )
}

/// O2 3/4-instruction window collapsing `prod rB; mov rC, rB; kill rB` into `prod rC`, and collapsing
/// `mov rA, rB; alu-ri rA, imm; mov rB, rA; kill rA` directly into `alu-ri rB, imm` (exact same EFLAGS).
pub fn xa_peep_o2_emit_copy3(prev: Val, ins: Val, acc: Val, rem: Val) -> Val {
    if ((!tail(acc).is_none()) && (head(prev) == 1)) {
        let prev2 = head(tail(acc));
        let op2a = head(prev2);
        if (al_truthy(xa_peep_o2_copy3_src_p(op2a)) &&
            (nth(2, prev) == nth(1, prev2)) &&
            (!(nth(1, prev) == nth(2, prev))) &&
            al_truthy(xa_o2_overwrites_reg_p(ins, nth(1, prev2)))) {
            let rc = nth(1, prev);
            if ((op2a == 1) && (rc == nth(2, prev2))) {
                xa_peep_o2_emit(ins, tail(tail(acc)), rem)
            } else {
                xa_peep_o2_emit(ins, cons(xa_peep_o2_copy3_rewrite(prev2, rc), tail(tail(acc))), rem)
            }
        } else if (al_truthy(xa_peep_o2_alu_ri_p(op2a)) &&
            (nth(2, prev) == nth(1, prev2)) &&
            (!(nth(1, prev) == nth(2, prev))) &&
            (!tail(tail(acc)).is_none()) &&
            al_truthy(xa_o2_overwrites_reg_p(ins, nth(1, prev2)))) {
            let prev3 = head(tail(tail(acc)));
            if ((head(prev3) == 1) && (nth(1, prev3) == nth(1, prev2)) && (nth(2, prev3) == nth(1, prev))) {
                xa_peep_o2_emit(ins, cons(vec![op2a, nth(1, prev), nth(2, prev2)], tail(tail(tail(acc)))), rem)
            } else {
                cons(ins, acc)
            }
        } else {
            cons(ins, acc)
        }
    } else {
        cons(ins, acc)
    }
}

/// O2 peephole rule canceling redundant/inverse mov-rr pairs or delegating to 3-instruction copy folding.
pub fn xa_peep_o2_fold_movmov(prev: Val, ins: Val, acc: Val, rem: Val) -> Val {
    let p1 = nth(1, prev);
    let p2 = nth(2, prev);
    let i1 = nth(1, ins);
    let i2 = nth(2, ins);
    if ((p1 == i2) && (p2 == i1)) {
        acc
    } else if (p1 == i1) {
        if (p2 == i2) {
            acc
        } else if (!(i2 == i1)) {
            xa_peep_o2_emit(ins, tail(acc), rem)
        } else {
            cons(ins, acc)
        }
    } else {
        xa_peep_o2_emit_copy3(prev, ins, acc, rem)
    }
}

/// Fold push src; pop dst into nothing or mov-rr dst, src during O2 peephole.
pub fn xa_peep_o2_fold_pp(src: Val, dst: Val, acc: Val, rem: Val) -> Val {
    if (src == dst) {
        acc
    } else {
        xa_peep_o2_emit(vec![1, dst, src], acc, rem)
    }
}

/// Forward a stored rbp stack value directly into a subsequent reload during O2 peephole.
pub fn xa_peep_o2_fold_storeload(sreg: Val, dreg: Val, acc: Val, rem: Val) -> Val {
    if (sreg == dreg) {
        acc
    } else {
        xa_peep_o2_emit(vec![1, dreg, sreg], acc, rem)
    }
}

/// Canonicalize zero-offset (lea-rm dst src 0) into (mov-rr dst src) so O2 copy folds apply.
pub fn xa_peep_o2_norm_lea(ins: Val) -> Val {
    if ((head(ins) == 14) && (nth(3, ins) == 0)) {
        vec![1, nth(1, ins), nth(2, ins)]
    } else {
        ins
    }
}

/// Tail-recursively run one O2 pass combining dead-code elimination, jump threading, and peephole folding.
pub fn xa_peep_o2_loop(xs: Val, acc: Val, ftbl: Val, dead: Val, chg: Val) -> Val {
    if xs.is_none() {
        cons(reverse(acc), chg)
    } else {
        let orig = head(xs);
        let r1 = tail(xs);
        let op0 = head(orig);
        if al_truthy(dead) {
            if (op0 == 0) {
                let a1 = xa_peep_o2_emit(orig, acc, r1);
                xa_peep_o2_loop(r1, a1, ftbl, None, if al_truthy(chg) {
                    chg
                } else {
                    (!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc)))
                })
            } else if ((op0 >= 46) && (op0 <= 51)) {
                xa_peep_o2_loop(r1, cons(orig, acc), ftbl, true, chg)
            } else {
                xa_peep_o2_loop(r1, acc, ftbl, true, true)
            }
        } else {
            match op0 {
                0 | 2 | 3 | 4 | 11 | 12 | 16 | 19 | 31 | 32 | 33 | 79 | 80 => {
                    let a1 = xa_peep_o2_emit(orig, acc, r1);
                    xa_peep_o2_loop(r1, a1, ftbl, None, if al_truthy(chg) {
                        chg
                    } else {
                        (!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc)))
                    })
                }
                1 => {
                    if (nth(1, orig) == nth(2, orig)) {
                        xa_peep_o2_loop(r1, acc, ftbl, None, true)
                    } else {
                        let a1 = xa_peep_o2_emit(orig, acc, r1);
                        xa_peep_o2_loop(r1, a1, ftbl, None, if al_truthy(chg) {
                            chg
                        } else {
                            (!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc)))
                        })
                    }
                }
                14 => {
                    let i0 = (if (nth(3, orig) == 0) { vec![1, nth(1, orig), nth(2, orig)] } else { orig });
                    if ((head(i0) == 1) && (nth(1, i0) == nth(2, i0))) {
                        xa_peep_o2_loop(r1, acc, ftbl, None, true)
                    } else {
                        let a1 = xa_peep_o2_emit(i0, acc, r1);
                        xa_peep_o2_loop(r1, a1, ftbl, None, if al_truthy(chg) {
                            chg
                        } else {
                            (!(al_eq(i0, orig) && pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc)))
                        })
                    }
                }
                34 | 36 => {
                    if (nth(2, orig) == 0) {
                        xa_peep_o2_loop(r1, acc, ftbl, None, true)
                    } else {
                        let a1 = xa_peep_o2_emit(orig, acc, r1);
                        xa_peep_o2_loop(r1, a1, ftbl, None, if al_truthy(chg) {
                            chg
                        } else {
                            (!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc)))
                        })
                    }
                }
                35 => {
                    if (nth(2, orig) == 0) {
                        xa_peep_o2_loop(r1, acc, ftbl, None, true)
                    } else {
                        xa_peep_o2_loop(r1, cons(orig, acc), ftbl, None, chg)
                    }
                }
                94 => {
                    if (nth(1, orig) == nth(2, orig)) {
                        xa_peep_o2_loop(r1, acc, ftbl, None, true)
                    } else {
                        let a1 = xa_peep_o2_emit(orig, acc, r1);
                        xa_peep_o2_loop(r1, a1, ftbl, None, if al_truthy(chg) {
                            chg
                        } else {
                            (!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc)))
                        })
                    }
                }
                7 | 8 => {
                    let ti = (if ftbl.is_none() { orig } else { xa_o2_thread_inst(orig, ftbl) });
                    let nchg = (if al_truthy(chg) { chg } else { (!(al_eq(ti, orig))) });
                    xa_peep_o2_loop(r1, cons(ti, acc), ftbl, true, nchg)
                }
                5 | 6 => {
                    let ti = (if ftbl.is_none() { orig } else { xa_o2_thread_inst(orig, ftbl) });
                    let nchg = (if al_truthy(chg) { chg } else { (!(al_eq(ti, orig))) });
                    xa_peep_o2_loop(r1, cons(ti, acc), ftbl, None, nchg)
                }
                21 | 60 => {
                    xa_peep_o2_loop(r1, cons(orig, acc), ftbl, true, chg)
                }
                _ => {
                    xa_peep_o2_loop(r1, cons(orig, acc), ftbl, None, chg)
                }
            }
        }
    }
}

/// Runs one `-O2` IR peephole/jump-threading/DCE pass and returns `(insts . changed-p)` so `xa-peephole-o2` skips redundant passes.
pub fn xa_peep_o2_pass_chg(insts: Val) -> Val {
    let ftbl = xa_o2_build_fwd_loop(insts, None, 0);
    if al_eq(ftbl, sym("xa-need-norm")) {
        let n = xa_norm_insts_loop(insts, None);
        let ftbl2 = xa_o2_build_fwd_loop(n, None, 0);
        xa_peep_o2_loop(n, None, ftbl2, None, None)
    } else {
        xa_peep_o2_loop(insts, None, ftbl, None, None)
    }
}

/// Build the jump-threading table and execute one full O2 optimization pass over an IR stream.
pub fn xa_peep_o2_pass(insts: Val) -> Val {
    head(xa_peep_o2_pass_chg(insts))
}

/// Run two consecutive O2 peephole/threading/DCE passes so secondary simplifications converge.
pub fn xa_peephole_o2(insts: Val) -> Val {
    let p1 = xa_peep_o2_pass_chg(insts);
    if al_truthy(tail(p1)) {
        xa_peep_o2_pass(head(p1))
    } else {
        head(p1)
    }
}

/// Bitmask with bits 0..k-1 set: the GC slots a running count of k scans.
pub fn xa_gcd_lowmask(k: Val) -> Val {
    if (k <= 0) {
        0
    } else {
        al_wrap((al_wrap((1 << (k & 63))) - 1))
    }
}

/// Count of slots needed to cover a slot mask: one plus the index of its highest set bit (0 when empty).
pub fn xa_gcd_hibit(m: Val, i: Val) -> Val {
    if (m == 0) {
        i
    } else {
        xa_gcd_hibit((m >> 1), al_wrap((i + 1)))
    }
}

/// Memory operand of an IR instruction as (base disp width kind): kind 0 load, 1 validating 8-byte store,
/// 2 other store, 3 read-modify-write, 4 lea, 5 indexed (disp/width unknown); nil when it has none.
pub fn xa_gcd_memop(ins: Val) -> Val {
    let op = head(ins);
    match op {
        2 | 135 | 143 | 38 => {
            vec![
                nth(2, ins),
                nth(3, ins),
                {
                    match op {
                        2 => {
                            8
                        }
                        135 => {
                            4
                        }
                        143 => {
                            2
                        }
                        _ => {
                            1
                        }
                    }
                },
                0
            ]
        }
        81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 171 => {
            vec![
                nth(2, ins),
                nth(3, ins),
                {
                    match op {
                        106 | 121 | 127 => {
                            32
                        }
                        81 | 97 | 134 | 171 => {
                            16
                        }
                        114 | 126 => {
                            4
                        }
                        _ => {
                            8
                        }
                    }
                },
                0
            ]
        }
        3 => {
            vec![nth(1, ins), nth(2, ins), 8, 1]
        }
        142 => {
            vec![
                nth(1, ins),
                nth(2, ins),
                8,
                (if ((nth(3, ins) == 7) || ((nth(3, ins) & 7) == 0)) { 1 } else { 2 })
            ]
        }
        39 | 136 | 144 | 96 | 98 | 107 | 115 | 122 | 128 | 151 => {
            vec![
                nth(1, ins),
                nth(2, ins),
                {
                    match op {
                        39 => {
                            1
                        }
                        144 => {
                            2
                        }
                        136 | 115 => {
                            4
                        }
                        96 => {
                            8
                        }
                        98 | 151 => {
                            16
                        }
                        _ => {
                            32
                        }
                    }
                },
                2
            ]
        }
        72 | 73 | 74 => {
            vec![nth(1, ins), nth(2, ins), 8, 3]
        }
        14 => {
            vec![nth(2, ins), nth(3, ins), 0, 4]
        }
        40 | 42 | 44 | 120 | 148 => {
            vec![nth(2, ins), None, None, 5]
        }
        41 | 43 | 45 => {
            vec![nth(1, ins), None, None, 5]
        }
        _ => {
            None
        }
    }
}

/// Register operand positions (excluding memory bases) of a known IR opcode, or 'unk for an opcode the pass does not model.
pub fn xa_gcd_regpos(op: Val) -> Val {
    match op {
        0 | 5 | 6 | 7 | 8 | 9 | 20 | 21 | 46 | 47 | 48 | 49 | 50 | 51 | 52 | 53 | 54 | 55 | 68 | 75 | 103 | 104 | 105 | 142 | 150 => {
            None
        }
        1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 77 | 78 | 139 | 163 => {
            vec![1, 2]
        }
        4 | 10 | 11 | 12 | 13 | 31 | 32 | 33 | 34 | 35 | 36 | 15 | 16 | 18 | 19 | 57 | 58 | 59 | 60 | 61 | 62 | 63 | 64 | 65 | 66 | 67 | 70 | 80 | 84 | 93 | 132 | 137 | 138 | 141 => {
            vec![1]
        }
        2 | 14 | 38 | 135 | 143 => {
            vec![1]
        }
        3 | 39 | 136 | 144 | 72 | 73 | 74 => {
            vec![3]
        }
        17 | 71 | 79 | 92 | 140 => {
            vec![2]
        }
        40 | 42 | 44 | 120 | 148 => {
            vec![1, 3]
        }
        41 | 43 | 45 => {
            vec![2, 3]
        }
        76 | 145 => {
            vec![2, 3]
        }
        81 | 82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 94 | 95 | 96 | 97 | 98 | 99 | 100 | 101 | 102 | 106 | 107 | 108 | 109 | 110 | 111 | 112 | 113 | 114 | 115 | 116 | 117 | 118 | 119 | 121 | 122 | 123 | 124 | 125 | 126 | 127 | 128 | 129 | 130 | 131 | 133 | 134 | 151 | 152 | 153 | 154 | 155 | 156 | 157 | 158 | 159 | 160 | 161 | 162 | 164 | 165 | 166 | 167 | 168 | 169 | 170 | 171 | 172 | 173 | 174 | 175 | 176 => {
            None
        }
        _ => {
            sym("unk")
        }
    }
}

/// True when register r occupies one of the given operand positions of ins.
pub fn xa_gcd_reg_at_p(ins: Val, poss: Val, r: Val) -> Val {
    if poss.is_none() {
        None
    } else if (nth(head(poss), ins) == r) {
        true
    } else {
        xa_gcd_reg_at_p(ins, tail(poss), r)
    }
}

/// Slot mask of the rbp-relative byte range [lo, lo+w) inside the GC area of an n-slot frame, or -1 when the range
/// touches the count header or straddles the GC area boundary (0 when it lies wholly outside the area).
pub fn xa_gcd_range_mask(lo: Val, w: Val, n: Val) -> Val {
    let hi = al_wrap((lo + al_wrap(((if (w < 1) { 1 } else { w }) - 1))));
    let gclo = al_wrap((-8 - al_wrap((8 * n))));
    if (lo >= 0) {
        0
    } else if (hi < gclo) {
        0
    } else if (hi >= -8) {
        -1
    } else if (lo < gclo) {
        -1
    } else {
        let ihi = (al_wrap((-9 - lo)) >> 3);
        let ilo = (al_wrap((-9 - hi)) >> 3);
        (xa_gcd_lowmask(al_wrap((ihi + 1))) & (xa_gcd_lowmask(ilo) ^ -1))
    }
}

/// True when ins may sit between a slot-address lea and the call that consumes it: a simple move/lea/store that
/// neither reads nor overwrites any pending staged-pointer register.
pub fn xa_gcd_window_ok_p(ins: Val, regs: Val) -> Val {
    let op = head(ins);
    match op {
        4 | 15 | 16 | 70 => {
            (!(al_truthy(xa_sys_memq(nth(1, ins), regs))))
        }
        1 => {
            (
                (!(al_truthy(xa_sys_memq(nth(1, ins), regs)))) &&
                (!(al_truthy(xa_sys_memq(nth(2, ins), regs))))
            )
        }
        2 | 14 => {
            (
                (!(al_truthy(xa_sys_memq(nth(1, ins), regs)))) &&
                (!(al_truthy(xa_sys_memq(nth(2, ins), regs))))
            )
        }
        3 => {
            (
                (!(al_truthy(xa_sys_memq(nth(1, ins), regs)))) &&
                (!(al_truthy(xa_sys_memq(nth(3, ins), regs))))
            )
        }
        142 => {
            (!(al_truthy(xa_sys_memq(nth(1, ins), regs))))
        }
        _ => {
            None
        }
    }
}

/// Caller-saved registers that may carry a staged-argument slot pointer into the call that consumes it.
pub fn xa_gcd_scratch_reg_p(r: Val) -> Val {
    xa_sys_memq(r, vec![0, 1, 2, 6, 7, 8, 9, 10, 11])
}

/// Jump tables emitted to the data section, as label -> list of target labels (data entries in forward order).
pub fn xa_gcd_jtables(ds: Val, cur: Val, acc: Val) -> Val {
    if ds.is_none() {
        acc
    } else if (head(head(ds)) == 0) {
        xa_gcd_jtables(tail(ds), nth(1, head(ds)), acc)
    } else if ((head(head(ds)) == 47) && (!cur.is_none())) {
        xa_gcd_jtables(tail(ds), cur, map_put(acc, cur, cons(nth(1, head(ds)), (if acc.contains_key(cur) { acc.get(cur) } else { None }))))
    } else {
        xa_gcd_jtables(tail(ds), None, acc)
    }
}

/// Data entries a function added to the module data accumulator: the prefix of CUR before OLD, in forward order.
pub fn xa_gcd_new_data(cur: Val, old: Val, acc: Val) -> Val {
    if (cur.is_none() || al_eq(cur, old)) {
        acc
    } else {
        xa_gcd_new_data(tail(cur), old, cons(head(cur), acc))
    }
}

/// Label pre-pass over the instruction chunks: (ids leas jmpr-p count), IDS numbering the function's labels 0, 1,
/// ... in order (map label -> id), LEAS the labels materialized by lea-rip, JMPR-P whether it has an indirect jump,
/// COUNT the number of label definitions (more than the size of IDS only if a label is defined twice).
pub fn xa_gcd_label_ids(xs: Val, chunks: Val, k: Val, ids: Val, leas: Val, jr: Val) -> Val {
    if xs.is_none() {
        if chunks.is_none() {
            vec![ids, leas, jr, k]
        } else {
            xa_gcd_label_ids(head(chunks), tail(chunks), k, ids, leas, jr)
        }
    } else if al_eq(head(head(xs)), 0) {
        xa_gcd_label_ids(tail(xs), chunks, al_wrap((k + 1)), map_put(ids, head(tail(head(xs))), k), leas, jr)
    } else if al_eq(head(head(xs)), 15) {
        xa_gcd_label_ids(tail(xs), chunks, k, ids, cons(head(tail(tail(head(xs)))), leas), jr)
    } else if al_eq(head(head(xs)), 60) {
        xa_gcd_label_ids(tail(xs), chunks, k, ids, leas, true)
    } else {
        xa_gcd_label_ids(tail(xs), chunks, k, ids, leas, jr)
    }
}

/// Ids of the labels of a list that the function defines (address-taken code labels = possible landing pads).
pub fn xa_gcd_local_ids(ls: Val, ids: Val, acc: Val) -> Val {
    if ls.is_none() {
        acc
    } else if (ids.contains_key(head(ls)) && (!(al_truthy(xa_sys_memq(ids.get(head(ls)), acc))))) {
        xa_gcd_local_ids(tail(ls), ids, cons(ids.get(head(ls)), acc))
    } else {
        xa_gcd_local_ids(tail(ls), ids, acc)
    }
}

/// True when ins may disturb a jump-table dispatch register rb between its table load and the jmp-r: control flow,
/// an opcode the pass does not model, or any use of rb as a register operand or memory base.
pub fn xa_gcd_jt_touch_p(ins: Val, rb: Val) -> Val {
    let op = head(ins);
    let rp = xa_gcd_regpos(op);
    let mo = xa_gcd_memop(ins);
    al_or(
        xa_sys_memq(op, vec![0, 5, 6, 7, 8, 9, 21, 46, 47, 48, 49, 59, 60]),
        || if al_eq(rp, sym("unk")) {
            true
        } else {
            al_or(xa_gcd_reg_at_p(ins, rp, rb), || ((!mo.is_none()) && (head(mo) == rb)))
        }
    )
}

/// True when the instructions after a table load, up to K of them, reach the jmp-r JINS itself without disturbing rb.
pub fn xa_gcd_jt_gap_ok_p(xs: Val, jins: Val, rb: Val, k: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_eq(head(xs), jins) {
        true
    } else if ((k <= 0) || al_truthy(xa_gcd_jt_touch_p(head(xs), rb))) {
        None
    } else {
        xa_gcd_jt_gap_ok_p(tail(xs), jins, rb, al_wrap((k - 1)))
    }
}

/// True when TAIL (the instruction list from a lea-rip of a jump table) is exactly a dispatch through it ending at the
/// jmp-r JINS: lea-rip rA, table; mov rB, [rA + idx*8]; up to two instructions that leave rB alone; jmp-r rB.
pub fn xa_gcd_jt_match_p(tail_2: Val, jins: Val) -> Val {
    let lea = head(tail_2);
    let ld = (if pairp(tail(tail_2)) { head(tail(tail_2)) } else { None });
    if pairp(ld) {
        if al_eq(head(lea), 15) {
            if al_eq(head(ld), 44) {
                if (nth(2, ld) == nth(1, lea)) {
                    if (nth(1, ld) == nth(1, jins)) {
                        xa_gcd_jt_gap_ok_p(tail(tail(tail_2)), jins, nth(1, jins), 2)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Ids of a jump table's targets, or 'all when a target is not a label of this function.
pub fn xa_gcd_table_ids(ls: Val, ids: Val, acc: Val) -> Val {
    if ls.is_none() {
        acc
    } else if ids.contains_key(head(ls)) {
        xa_gcd_table_ids(tail(ls), ids, cons(ids.get(head(ls)), acc))
    } else {
        sym("all")
    }
}

/// Copy the forward state with field k replaced.
pub fn xa_gcd_st(st: Val, k: Val, v: Val) -> Val {
    map_put(st, k, v)
}

/// Flush the pending GC slot effects as an event.
pub fn xa_gcd_flush(gen: Val, kill: Val, evs: Val) -> Val {
    if ((gen == 0) && (kill == 0)) {
        evs
    } else {
        cons(vec![0, gen, kill], evs)
    }
}

/// Effect of an rbp-based memory operand (base disp width kind) or 'bail: (gen kill st).
pub fn xa_gcd_fwd_rbp(ins: Val, i: Val, mo: Val, gen: Val, kill: Val, st: Val) -> Val {
    let m = xa_gcd_range_mask(nth(1, mo), nth(2, mo), st[2]);
    let knd = nth(3, mo);
    let pregs = st[5];
    if al_truthy(st[4]) {
        sym("bail")
    } else if (knd == 5) {
        sym("bail")
    } else if (m < 0) {
        sym("bail")
    } else if (m == 0) {
        vec![gen, kill, st]
    } else if ((!pregs.is_none()) && (!(knd == 4))) {
        sym("bail")
    } else if (knd == 0) {
        vec![(gen | (m & (kill ^ -1))), kill, st]
    } else if ((knd == 1) && ((nth(1, mo) & 7) == 0) && (m == (m & al_wrap((0 - m))))) {
        vec![gen, (kill | m), st]
    } else if ((knd == 4) &&
        al_truthy(xa_gcd_scratch_reg_p(nth(1, ins))) &&
        (!(al_truthy(xa_sys_memq(nth(1, ins), pregs))))) {
        vec![
            gen,
            kill,
            map_put(map_put((if pregs.is_none() { map_put(st, 11, i) } else { st }), 5, cons(nth(1, ins), pregs)), 6, (st[6] | xa_gcd_lowmask(xa_gcd_hibit(m, 0))))
        ]
    } else {
        sym("bail")
    }
}

/// Effect of any other instruction (register operands, memory operands, lea-rip) or 'bail: (gen kill st).
pub fn xa_gcd_fwd_mem(ins: Val, i: Val, gen: Val, kill: Val, st: Val) -> Val {
    let rp = xa_gcd_regpos(head(ins));
    let pregs = st[5];
    if al_eq(rp, sym("unk")) {
        sym("bail")
    } else if al_truthy(xa_gcd_reg_at_p(ins, rp, 5)) {
        sym("bail")
    } else if ((!pregs.is_none()) && (!(al_truthy(xa_gcd_window_ok_p(ins, pregs))))) {
        sym("bail")
    } else if al_eq(head(ins), 15) {
        vec![gen, kill, map_put(st, 7, nth(2, ins))]
    } else {
        let mo = xa_gcd_memop(ins);
        if mo.is_none() {
            vec![gen, kill, st]
        } else if al_eq(head(mo), 4) {
            if ((nth(3, mo) == 4) && al_truthy(st[4])) {
                vec![gen, kill, st]
            } else {
                sym("bail")
            }
        } else if al_eq(head(mo), 5) {
            xa_gcd_fwd_rbp(ins, i, mo, gen, kill, st)
        } else {
            vec![gen, kill, st]
        }
    }
}

/// Generic forward step through xa-gcd-fwd-mem.
pub fn xa_gcd_fwd_gen(xs: Val, i: Val, gen: Val, kill: Val, evs: Val, st: Val) -> Val {
    let r = xa_gcd_fwd_mem(head(xs), i, gen, kill, st);
    if al_eq(r, sym("bail")) {
        sym("bail")
    } else if al_eq(head(head(xs)), 15) {
        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), nth(0, r), nth(1, r), evs, map_put(nth(2, r), 8, xs))
    } else {
        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), nth(0, r), nth(1, r), evs, nth(2, r))
    }
}

/// Close a block at an exit: flush, emit the exit event and leave frame-dead mode (no staged pointer may be pending).
pub fn xa_gcd_fwd_exit(xs: Val, i: Val, gen: Val, kill: Val, evs: Val, st: Val) -> Val {
    if (!st[5].is_none()) {
        sym("bail")
    } else {
        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![4], xa_gcd_flush(gen, kill, evs)), (if al_truthy(st[4]) { map_put(st, 4, None) } else { st }))
    }
}

/// Forward validation pass over the instruction chunks: checks every rbp use, records GC slot effects, labels,
/// branches, calls and exits as reversed events. Returns (events . instruction-count) or 'bail. Code after the
/// epilogue's mov rsp, rbp may only pop rbp, use non-rbp operands and leave the function.
pub fn xa_gcd_fwd(xs: Val, i: Val, gen: Val, kill: Val, evs: Val, st: Val) -> Val {
    if xs.is_none() {
        let more = st[9];
        if (!more.is_none()) {
            xa_gcd_fwd(head(more), i, gen, kill, evs, map_put(st, 9, tail(more)))
        } else if ((!st[5].is_none()) || al_truthy(st[4])) {
            sym("bail")
        } else {
            cons(xa_gcd_flush(gen, kill, evs), i)
        }
    } else {
        let ins = head(xs);
        let op = head(ins);
        match op {
            10 | 11 | 12 | 13 | 31 | 32 | 33 | 34 | 35 | 36 | 4 | 61 | 62 | 63 | 64 | 65 | 66 | 57 | 58 | 67 | 18 | 20 | 70 | 137 | 138 => {
                if (al_eq(head(tail(ins)), 5) || (!st[5].is_none())) {
                    xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
                } else {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                }
            }
            22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 77 | 78 | 139 | 163 => {
                if (al_eq(head(tail(ins)), 5) || al_eq(head(tail(tail(ins))), 5) || (!st[5].is_none())) {
                    xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
                } else {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                }
            }
            2 => {
                let b = head(tail(tail(ins)));
                if (al_eq(b, 5) && st[5].is_none() && (!al_truthy(st[4])) && (!(al_eq(head(tail(ins)), 5)))) {
                    let m = xa_gcd_range_mask(nth(3, ins), 8, st[2]);
                    if (m == 0) {
                        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                    } else if (m > 0) {
                        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), (gen | (m & (kill ^ -1))), kill, evs, st)
                    } else {
                        sym("bail")
                    }
                } else if (al_eq(b, 5) || al_eq(b, 4) || al_eq(head(tail(ins)), 5) || (!st[5].is_none())) {
                    xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
                } else {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                }
            }
            3 => {
                let b = head(tail(ins));
                if (al_eq(b, 5) && st[5].is_none() && (!al_truthy(st[4])) && (!(al_eq(nth(3, ins), 5)))) {
                    let m = xa_gcd_range_mask(nth(2, ins), 8, st[2]);
                    if (m == 0) {
                        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                    } else if ((m > 0) && ((nth(2, ins) & 7) == 0)) {
                        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, (kill | m), evs, st)
                    } else {
                        sym("bail")
                    }
                } else if (al_eq(b, 5) || al_eq(b, 4) || al_eq(nth(3, ins), 5) || (!st[5].is_none())) {
                    xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
                } else {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                }
            }
            0 => {
                if (al_truthy(st[4]) || (!st[5].is_none())) {
                    sym("bail")
                } else {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![1, st[0].get(head(tail(ins))), i], xa_gcd_flush(gen, kill, evs)), st)
                }
            }
            5 | 6 => {
                let id = st[0].get(nth(2, ins));
                if (al_truthy(st[4]) || (!st[5].is_none())) {
                    sym("bail")
                } else if (!id.is_none()) {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![2, id, i], xa_gcd_flush(gen, kill, evs)), st)
                } else if al_truthy(st[1]) {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![7, i, 0], xa_gcd_flush(gen, kill, evs)), st)
                } else {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                }
            }
            7 | 8 => {
                let id = st[0].get(head(tail(ins)));
                if (!st[5].is_none()) {
                    sym("bail")
                } else if (!id.is_none()) {
                    if al_truthy(st[4]) {
                        sym("bail")
                    } else {
                        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![3, id, i], xa_gcd_flush(gen, kill, evs)), st)
                    }
                } else if (al_truthy(st[1]) && (!al_truthy(st[4]))) {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![4], cons(vec![7, i, 1], xa_gcd_flush(gen, kill, evs))), st)
                } else {
                    xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
                }
            }
            60 => {
                if ((!st[5].is_none()) || al_eq(head(tail(ins)), 5)) {
                    sym("bail")
                } else if al_truthy(st[4]) {
                    xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
                } else {
                    let tl = st[7];
                    let jt = st[10];
                    let tids = if ((!tl.is_none()) &&
                            pairp(st[8]) &&
                            jt.contains_key(tl) &&
                            al_truthy(xa_gcd_jt_match_p(st[8], ins))) {
                        xa_gcd_table_ids(jt.get(tl), st[0], None)
                    } else {
                        sym("all")
                    };
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![5, tids, i], xa_gcd_flush(gen, kill, evs)), st)
                }
            }
            9 | 59 => {
                if al_truthy(st[4]) {
                    sym("bail")
                } else if (al_eq(op, 59) && al_eq(head(tail(ins)), 5)) {
                    sym("bail")
                } else {
                    let sp = (if (al_eq(op, 9) && st[3].contains_key(head(tail(ins)))) { 2 } else { 1 });
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(
                        vec![6, i, st[6], sp, (if st[5].is_none() { i } else { st[11] })],
                        xa_gcd_flush(gen, kill, evs)
                    ), (if st[5].is_none() { st } else { map_put(map_put(st, 5, None), 6, 0) }))
                }
            }
            21 => {
                if al_truthy(st[4]) {
                    xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
                } else {
                    sym("bail")
                }
            }
            46 | 47 | 48 | 49 => {
                if al_truthy(st[4]) {
                    sym("bail")
                } else {
                    xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
                }
            }
            1 => {
                if (al_eq(head(tail(ins)), 4) && al_eq(head(tail(tail(ins))), 5)) {
                    if (al_truthy(st[4]) || (!st[5].is_none())) {
                        sym("bail")
                    } else {
                        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons(vec![4], xa_gcd_flush(gen, kill, evs)), map_put(st, 4, true))
                    }
                } else if (al_eq(head(tail(ins)), 5) || al_eq(head(tail(tail(ins))), 5) || (!st[5].is_none())) {
                    xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
                } else {
                    xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                }
            }
            19 => {
                if al_eq(head(tail(ins)), 5) {
                    if al_truthy(st[4]) {
                        xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                    } else {
                        sym("bail")
                    }
                } else {
                    xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
                }
            }
            _ => {
                xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
            }
        }
    }
}

/// Live-in of label id t while walking backward: this pass's value when the label was already visited and is
/// near (CUR lists the visited labels k, k+1, ... in order), else -1 - (the previous pass's value), flagging staleness.
pub fn xa_gcd_lv(t1: Val, k: Val, cur: Val, old: Val) -> Val {
    let d = al_wrap((t1 - k));
    if ((d >= 0) && (d < 48)) {
        nth(d, cur)
    } else {
        al_wrap((-1 - al_vec_ref(old, t1)))
    }
}

/// Union of the live-ins of a list of label ids as (mask . stale-p).
pub fn xa_gcd_lv_union(ts: Val, k: Val, cur: Val, old: Val, acc: Val, stale: Val) -> Val {
    if ts.is_none() {
        cons(acc, stale)
    } else {
        let v = xa_gcd_lv(head(ts), k, cur, old);
        if (v < 0) {
            xa_gcd_lv_union(tail(ts), k, cur, old, (acc | al_wrap((-1 - v))), true)
        } else {
            xa_gcd_lv_union(tail(ts), k, cur, old, (acc | v), stale)
        }
    }
}

/// List of label ids 0..n-1.
pub fn xa_gcd_iota(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_gcd_iota(al_wrap((n - 1)), cons(al_wrap((n - 1)), acc))
    }
}

/// Backward state vector: 0 old (previous pass values), 1 handler ids, 2 n labels, 3 changed-p, 4 stale-p.
/// One backward liveness pass over the reversed events. LIVE is the GC slot set live at the current point, K the id
/// of the nearest following label (its block region), CUR this pass's label values. Records every GC safepoint as
/// (vec idx live-after region ins) in program order, INS the index its count store goes before. Returns (vec cur entry-live records changed-p stale-p).
pub fn xa_gcd_bwd(evs: Val, live: Val, k: Val, cur: Val, recs: Val, bs: Val) -> Val {
    if evs.is_none() {
        vec![cur, live, recs, bs[3], bs[4]]
    } else {
        let e = head(evs);
        let tag = e[0];
        match tag {
            0 => {
                xa_gcd_bwd(tail(evs), (e[1] | (live & (e[2] ^ -1))), k, cur, recs, bs)
            }
            1 => {
                let id = e[1];
                xa_gcd_bwd(tail(evs), live, id, cons(live, cur), recs, (if (al_truthy(bs[3]) || (live == al_vec_ref(bs[0], id))) { bs } else { map_put(bs, 3, true) }))
            }
            2 | 3 => {
                let v = xa_gcd_lv(e[1], k, cur, bs[0]);
                xa_gcd_bwd(tail(evs), ((if (tag == 2) { live } else { 0 }) | (if (v < 0) { al_wrap((-1 - v)) } else { v })), k, cur, recs, (if ((v < 0) && (!al_truthy(bs[4]))) { map_put(bs, 4, true) } else { bs }))
            }
            4 => {
                xa_gcd_bwd(tail(evs), 0, k, cur, recs, bs)
            }
            5 => {
                let u = xa_gcd_lv_union((if al_eq(e[1], sym("all")) { xa_gcd_iota(bs[2], None) } else { e[1] }), k, cur, bs[0], 0, None);
                xa_gcd_bwd(tail(evs), head(u), k, cur, recs, (if (al_truthy(tail(u)) && (!al_truthy(bs[4]))) { map_put(bs, 4, true) } else { bs }))
            }
            6 => {
                let hu = (if bs[1].is_none() { cons(0, None) } else { xa_gcd_lv_union(bs[1], k, cur, bs[0], 0, None) });
                let la = ((live | e[2]) | head(hu));
                let bs1 = (if (al_truthy(tail(hu)) && (!al_truthy(bs[4]))) { map_put(bs, 4, true) } else { bs });
                xa_gcd_bwd(tail(evs), la, k, cur, (if al_eq(e[3], 1) { cons(vec![e[1], la, k, e[4]], recs) } else { recs }), bs1)
            }
            7 => {
                let hu = xa_gcd_lv_union(bs[1], k, cur, bs[0], 0, None);
                let la = ((if al_eq(e[2], 0) { live } else { 0 }) | head(hu));
                let bs1 = (if (al_truthy(tail(hu)) && (!al_truthy(bs[4]))) { map_put(bs, 4, true) } else { bs });
                xa_gcd_bwd(tail(evs), la, k, cur, cons(vec![e[1], la, k, e[1]], recs), bs1)
            }
            _ => {
                xa_gcd_bwd(tail(evs), live, k, cur, recs, bs)
            }
        }
    }
}

/// Iterate backward passes to a fixed point; returns (entry-live . records) or nil after 40 passes.
pub fn xa_gcd_solve(evs: Val, nl: Val, hids: Val, old: Val, n: Val) -> Val {
    if (n > 40) {
        None
    } else {
        let r = xa_gcd_bwd(evs, 0, nl, None, None, vec![old, hids, nl, None, None]);
        if (al_truthy(r[3]) && al_truthy(r[4])) {
            xa_gcd_solve(evs, nl, hids, apply(vec, r[0]), al_wrap((n + 1)))
        } else {
            cons(r[1], r[2])
        }
    }
}

/// List of k zeros.
pub fn xa_gcd_zeros(k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_gcd_zeros(al_wrap((k - 1)), cons(0, acc))
    }
}

/// Decide the count stores over the GC safepoint records in program order. BASE here is the count floor F: the
/// count in [rbp-8] never drops below it and slots below it stay valid (filled by the prologue, always scanned). The
/// count known to be in [rbp-8] is F at every block region start (label) and the stored need after each store; a
/// safepoint whose live slots reach past it stores its need (F or one past its highest live slot) after nil-filling
/// every dead slot between F and the need. Returns the plan ((idx fills count) ...) in ascending instruction order.
pub fn xa_gcd_decide(recs: Val, l: Val, rg: Val, base: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        let rc = head(recs);
        let l1 = (if al_eq(rc[2], rg) { l } else { base });
        let le = rc[1];
        let h = xa_gcd_hibit(le, 0);
        let nd = (if (h > base) { h } else { base });
        if (l1 >= nd) {
            xa_gcd_decide(tail(recs), l1, rc[2], base, acc)
        } else {
            xa_gcd_decide(tail(recs), nd, rc[2], base, cons(vec![rc[3], (xa_gcd_lowmask(nd) & ((le | xa_gcd_lowmask(base)) ^ -1)), nd], acc))
        }
    }
}

/// Prepend nil stores for every slot in mask m (slot i lives at [rbp-16-8i]) onto a reversed accumulator.
pub fn xa_gcd_emit_fills(m: Val, i: Val, acc: Val) -> Val {
    if (m == 0) {
        acc
    } else if ((m & 1) == 1) {
        xa_gcd_emit_fills((m >> 1), al_wrap((i + 1)), cons(vec![142, 5, al_wrap((-16 - al_wrap((8 * i)))), 7], acc))
    } else {
        xa_gcd_emit_fills((m >> 1), al_wrap((i + 1)), acc)
    }
}

/// Instruction indices of the labels, in id order (label events arrive in reverse program order, highest id first).
pub fn xa_gcd_label_pos(evs: Val, acc: Val) -> Val {
    if evs.is_none() {
        acc
    } else if al_eq(head(evs)[0], 1) {
        xa_gcd_label_pos(tail(evs), cons(head(evs)[2], acc))
    } else {
        xa_gcd_label_pos(tail(evs), acc)
    }
}

/// Smallest index among label ids TS whose position is at or before instruction i, or -1.
pub fn xa_gcd_min_back(ts: Val, pos: Val, i: Val, acc: Val) -> Val {
    if ts.is_none() {
        acc
    } else {
        let q = al_vec_ref(pos, head(ts));
        xa_gcd_min_back(tail(ts), pos, i, (if ((q <= i) && ((acc < 0) || (q < acc))) { q } else { acc }))
    }
}

/// Back-edge intervals (start . end) of the event CFG: a local jump, jump-table jump (any label for 'all) or, with
/// landing pads HIDS, a safepoint that may reach a label at or before it closes a possible cycle [start, end].
pub fn xa_gcd_back_edges(evs: Val, pos: Val, hids: Val, all: Val, acc: Val) -> Val {
    if evs.is_none() {
        acc
    } else {
        let e = head(evs);
        let tag = e[0];
        let b = {
            match tag {
                2 | 3 => {
                    if (al_vec_ref(pos, e[1]) <= e[2]) {
                        al_vec_ref(pos, e[1])
                    } else {
                        -1
                    }
                }
                5 => {
                    xa_gcd_min_back((if al_eq(e[1], sym("all")) { all } else { e[1] }), pos, e[2], -1)
                }
                6 | 7 => {
                    if hids.is_none() {
                        -1
                    } else {
                        xa_gcd_min_back(hids, pos, e[1], -1)
                    }
                }
                _ => {
                    -1
                }
            }
        };
        xa_gcd_back_edges(tail(evs), pos, hids, all, (if (b < 0) { acc } else { cons(cons(b, (if (tag >= 6) { e[1] } else { e[2] })), acc) }))
    }
}

/// True when position q starts a back-edge interval closed from hot code (before COLD): a loop head label. Jumps
/// from the out-of-line slow paths back into the body are returns from rare paths, not loops.
pub fn xa_gcd_loop_head_p(q: Val, ivs: Val, cold: Val) -> Val {
    if ivs.is_none() {
        None
    } else if ((head(head(ivs)) == q) && (tail(head(ivs)) < cold)) {
        true
    } else {
        xa_gcd_loop_head_p(q, tail(ivs), cold)
    }
}

/// Largest count needed by a hot GC safepoint record (before instruction COLD) in a loop head's block region (the
/// label opening its region is a back-edge target, so it runs on every iteration that passes the head), at least M.
/// Those needs become the count floor set once by the prologue instead of count stores repeated per iteration;
/// safepoints elsewhere in a loop (one arm of a dispatch, slow paths) keep count stores on their own paths.
pub fn xa_gcd_loop_floor(recs: Val, cold: Val, ivs: Val, pos: Val, m: Val) -> Val {
    if recs.is_none() {
        m
    } else {
        let rc = head(recs);
        let h = xa_gcd_hibit(rc[1], 0);
        let k = rc[2];
        xa_gcd_loop_floor(tail(recs), cold, ivs, pos, if ((h > m) &&
                (rc[0] < cold) &&
                (k > 0) &&
                al_truthy(xa_gcd_loop_head_p(al_vec_ref(pos, al_wrap((k - 1))), ivs, cold))) {
            h
        } else {
            m
        })
    }
}

/// True when some GC safepoint record needs more than M slots.
pub fn xa_gcd_needs_above_p(recs: Val, m: Val) -> Val {
    if recs.is_none() {
        None
    } else if (xa_gcd_hibit(head(recs)[1], 0) > m) {
        true
    } else {
        xa_gcd_needs_above_p(tail(recs), m)
    }
}

/// Push the instruction chunks onto the reversed accumulator ACC (the caller's code buffer), each planned
/// safepoint preceded by its nil fills and its count store.
pub fn xa_gcd_rewrite(xs: Val, chunks: Val, i: Val, plan: Val, acc: Val) -> Val {
    if xs.is_none() {
        if chunks.is_none() {
            acc
        } else {
            xa_gcd_rewrite(head(chunks), tail(chunks), i, plan, acc)
        }
    } else if plan.is_none() {
        xa_gcd_rewrite(None, chunks, i, plan, xa_rev_prepend(xs, acc))
    } else if (i == head(head(plan))) {
        let p = head(plan);
        xa_gcd_rewrite(tail(xs), chunks, al_wrap((i + 1)), tail(plan), cons(head(xs), cons(vec![142, 5, -8, nth(2, p)], xa_gcd_emit_fills(nth(1, p), 0, acc))))
    } else {
        xa_gcd_rewrite(tail(xs), chunks, al_wrap((i + 1)), plan, cons(head(xs), acc))
    }
}

/// Push instruction chunks unchanged onto a reversed accumulator.
pub fn xa_gcd_push_chunks(chunks: Val, acc: Val) -> Val {
    if chunks.is_none() {
        acc
    } else {
        xa_gcd_push_chunks(tail(chunks), xa_rev_prepend(head(chunks), acc))
    }
}

/// Entry point. CHUNKS: a counted function's instructions after its prologue, as a list of forward instruction lists
/// (numeric opcodes; anything else makes the pass decline); NS: its GC slot count (slot i at [rbp-16-8i]); BASE:
/// slots 0..BASE-1 the prologue always fills (saved callee roots); DNEW/DOLD: the module data accumulator after and
/// before the function was compiled (its jump tables are the data entries in between, read only when it has an
/// indirect jump); NOGC: call targets that can neither collect nor unwind (map label -> t, nil = none); COLD: index of the first
/// instruction of the out-of-line cold code (slow paths), or a huge number. Returns (initmask plan count) for
/// xa-gcd-rewrite, or nil when the pass does not apply (keep the full nil-filling prologue). COUNT, the count the
/// prologue pushes, is the floor F: the largest need of the hot-code safepoints that may repeat inside a loop (BASE
/// when none). INITMASK = every non-base slot below F plus the slots read before written; PLAN = the count stores
/// raising the count above F where needed. nil when F = NS (that is the full prologue). In a function that
/// materializes the address of one of its own labels (a catch landing pad), every call and external jump may also
/// enter every such label.
pub fn xa_gcd_run(chunks: Val, ns: Val, base: Val, dnew: Val, dold: Val, nogc: Val, cold: Val) -> Val {
    if ((ns <= base) || (ns > 50) || chunks.is_none()) {
        None
    } else {
        let lp = xa_gcd_label_ids(head(chunks), tail(chunks), 0, HashMap::new(), None, None);
        let ids = head(lp);
        let hids = xa_gcd_local_ids(nth(1, lp), ids, None);
        let jt = if al_truthy(nth(2, lp)) {
            xa_gcd_jtables(xa_gcd_new_data(dnew, dold, None), None, HashMap::new())
        } else {
            HashMap::new()
        };
        let st0 = vec![
            ids,
            (!hids.is_none()),
            ns,
            (if nogc.is_none() { HashMap::new() } else { nogc }),
            None,
            None,
            0,
            None,
            None,
            tail(chunks),
            jt,
            0
        ];
        let fw = xa_gcd_fwd(head(chunks), 0, 0, 0, None, st0);
        if (al_eq(fw, sym("bail")) || (!(nth(3, lp) == ids.len()))) {
            None
        } else {
            let nl = ids.len();
            let sol = xa_gcd_solve(head(fw), nl, hids, apply(vec, xa_gcd_zeros(nl, None)), 0);
            let fl = (if sol.is_none() { ns } else { (if (!(al_truthy(xa_gcd_needs_above_p(tail(sol), base)))) { base } else { {
                let pos = apply(vec, xa_gcd_label_pos(head(fw), None));
                xa_gcd_loop_floor(tail(sol), cold, xa_gcd_back_edges(head(fw), pos, hids, xa_gcd_iota(nl, None), None), pos, base)
            } }) });
            if (fl >= ns) {
                None
            } else {
                vec![
                    ((xa_gcd_lowmask(fl) | head(sol)) & (xa_gcd_lowmask(base) ^ -1)),
                    xa_gcd_decide(tail(sol), fl, -1, fl, None),
                    fl
                ]
            }
        }
    }
}

/// Format a [base +/- disp] memory operand in Intel-syntax GAS assembly.
pub fn xa_gas_mem(base: i64, disp: i64) -> String {
    let bn = xa_reg_name(base);
    if (disp == 0) {
        xa_cat3("[", bn, "]")
    } else if (disp > 0) {
        xa_cat5("[", bn, " + ", disp.to_string(), "]")
    } else {
        let negd = (0 - disp);
        xa_cat5("[", bn, " - ", negd.to_string(), "]")
    }
}

/// Format a scaled SIB [base + idx*scale +/- disp] memory operand in Intel-syntax GAS assembly.
pub fn xa_gas_idxmem_disp(base: i64, idx: i64, scale: i64, disp: i64) -> String {
    let bn = xa_reg_name(base);
    let iname = xa_reg_name(idx);
    let idxpart = (if (scale == 1) { iname } else { concat(iname, concat("*", scale.to_string())) });
    let dpart = (if (disp == 0) { "" } else { (if (disp > 0) { concat(" + ", disp.to_string()) } else { concat(" - ", (0 - disp).to_string()) }) });
    concat("[", concat(bn, concat(" + ", concat(idxpart, concat(dpart, "]")))))
}

/// Format a zero-displacement scaled SIB [base + idx*scale] operand in Intel-syntax GAS assembly.
pub fn xa_gas_idxmem(base: i64, idx: i64, scale: i64) -> String {
    xa_gas_idxmem_disp(base, idx, scale, 0)
}

/// Format a raw string's bytes as a comma-separated decimal list for GAS .byte directives.
pub fn xa_gas_bytes_loop(s: String, idx: i64, lim: i64, acc: XaIrStrList) -> String {
    if (idx >= lim) {
        xa_join_rev(acc)
    } else {
        let cc = al_at(s, idx);
        let piece = cc.to_string();
        if acc.is_none() {
            xa_gas_bytes_loop(s, al_wrap((idx + 1)), lim, vec![piece])
        } else {
            xa_gas_bytes_loop(s, al_wrap((idx + 1)), lim, cons(piece, cons(", ", acc)))
        }
    }
}

/// Map numeric ALU/shift/compare IR opcodes to their GAS Intel mnemonic strings.
pub fn xa_gas_alu_op(op: i64) -> String {
    match op {
        23 | 11 => {
            "add"
        }
        24 | 12 => {
            "sub"
        }
        26 | 31 => {
            "and"
        }
        25 | 32 => {
            "or"
        }
        27 | 33 => {
            "xor"
        }
        29 => {
            "adc"
        }
        30 => {
            "sbb"
        }
        22 | 10 => {
            "cmp"
        }
        28 | 13 => {
            "test"
        }
        34 => {
            "shl"
        }
        35 => {
            "shr"
        }
        36 => {
            "sar"
        }
        _ => {
            "imul"
        }
    }
}

/// Render a raw byte string as a GAS .byte directive line (or empty string if length 0).
pub fn xa_gas_ascii(s: String) -> String {
    if (s.len() == 0) {
        ""
    } else {
        let body = xa_gas_bytes_loop(s, 0, s.len(), None);
        xa_cat3("  .byte ", body, "\n")
    }
}

/// Format a label ID as a GAS symbol name, prefixing numeric local labels with '.L'.
pub fn xa_gas_lbl(lbl: Val) -> Val {
    if numberp(lbl) {
        concat(".L", lbl.to_string())
    } else {
        lbl
    }
}

/// Render one normalized x86-64 IR instruction as an Intel-syntax GAS assembly line.
pub fn xa_gas_inst(ins: Val) -> Val {
    let op = head(ins);
    match op {
        0 => {
            concat(xa_gas_lbl(nth(1, ins)), ":\n")
        }
        1 => {
            xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
        }
        2 => {
            xa_gas_rm("  mov ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        3 => {
            xa_gas_mr("  mov qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
        }
        4 => {
            xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", ", (nth(2, ins)).to_string(), "\n")
        }
        5 | 6 => {
            xa_cat5("  j", nth(1, ins), " ", xa_gas_lbl(nth(2, ins)), "\n")
        }
        7 | 8 => {
            xa_cat3("  jmp ", xa_gas_lbl(nth(1, ins)), "\n")
        }
        9 => {
            xa_cat3("  call ", xa_gas_lbl(nth(1, ins)), "\n")
        }
        10 | 11 | 12 | 13 | 31 | 32 | 33 | 34 | 35 | 36 => {
            xa_gas_alu_line(concat("  ", xa_gas_alu_op(op)), xa_reg_name(nth(1, ins)), (nth(2, ins)).to_string())
        }
        14 => {
            xa_gas_learm(nth(1, ins), nth(2, ins), nth(3, ins))
        }
        15 => {
            xa_cat5("  lea ", xa_reg_name(nth(1, ins)), ", [rip + ", xa_gas_lbl(nth(2, ins)), "]\n")
        }
        16 => {
            xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", qword ptr [rip + ", xa_gas_lbl(nth(2, ins)), "]\n")
        }
        17 => {
            xa_cat5("  mov qword ptr [rip + ", xa_gas_lbl(nth(1, ins)), "], ", xa_reg_name(nth(2, ins)), "\n")
        }
        18 => {
            xa_cat3("  push ", xa_reg_name(nth(1, ins)), "\n")
        }
        19 => {
            xa_cat3("  pop ", xa_reg_name(nth(1, ins)), "\n")
        }
        20 => {
            xa_cat3("  push ", (nth(1, ins)).to_string(), "\n")
        }
        21 => {
            "  ret\n"
        }
        38 => {
            xa_gas_movzxrm(nth(1, ins), nth(2, ins), nth(3, ins))
        }
        39 => {
            xa_gas_mr("  mov byte ptr ", nth(1, ins), nth(2, ins), xa_reg8_name(nth(3, ins)))
        }
        40 => {
            xa_gas_rx_disp("  movzx ", xa_reg_name(nth(1, ins)), ", byte ptr ", nth(2, ins), nth(3, ins), 1, xa_idx_disp(ins))
        }
        41 => {
            xa_gas_xr_disp("  mov byte ptr ", nth(1, ins), nth(2, ins), 1, xa_idx_disp(ins), xa_reg8_name(nth(3, ins)))
        }
        42 => {
            xa_gas_rx_disp("  mov ", xa_reg32_name(nth(1, ins)), ", dword ptr ", nth(2, ins), nth(3, ins), 4, xa_idx_disp(ins))
        }
        43 => {
            xa_gas_xr_disp("  mov dword ptr ", nth(1, ins), nth(2, ins), 4, xa_idx_disp(ins), xa_reg32_name(nth(3, ins)))
        }
        44 => {
            xa_gas_rx_disp("  mov ", xa_reg_name(nth(1, ins)), ", qword ptr ", nth(2, ins), nth(3, ins), 8, xa_idx_disp(ins))
        }
        45 => {
            xa_gas_xr_disp("  mov qword ptr ", nth(1, ins), nth(2, ins), 8, xa_idx_disp(ins), xa_reg_name(nth(3, ins)))
        }
        46 => {
            xa_cat3("  .quad ", (nth(1, ins)).to_string(), "\n")
        }
        47 => {
            xa_cat3("  .quad ", xa_gas_lbl(nth(1, ins)), "\n")
        }
        48 => {
            xa_gas_ascii(nth(1, ins))
        }
        49 => {
            xa_cat3("  .zero ", (nth(1, ins)).to_string(), "\n")
        }
        50 => {
            "  .p2align 3\n"
        }
        51 => {
            "  .p2align 4\n"
        }
        52 => {
            "  cqo\n"
        }
        53 => {
            "  syscall\n"
        }
        54 => {
            "  rep movsb\n"
        }
        55 => {
            "  rep movsq\n"
        }
        56 => {
            xa_cat5("  mov ", xa_reg32_name(nth(1, ins)), ", ", xa_reg32_name(nth(2, ins)), "\n")
        }
        135 => {
            xa_cat5("  mov ", xa_reg32_name(nth(1, ins)), ", dword ptr ", xa_gas_mem(nth(2, ins), nth(3, ins)), "\n")
        }
        136 => {
            xa_cat5("  mov dword ptr ", xa_gas_mem(nth(1, ins), nth(2, ins)), ", ", xa_reg32_name(nth(3, ins)), "\n")
        }
        137 => {
            xa_cat5("  ror ", xa_reg32_name(nth(1, ins)), ", ", (nth(2, ins)).to_string(), "\n")
        }
        138 => {
            xa_cat3("  bswap ", xa_reg32_name(nth(1, ins)), "\n")
        }
        57 => {
            xa_cat3("  shl ", xa_reg_name(nth(1, ins)), ", cl\n")
        }
        58 => {
            xa_cat3("  shr ", xa_reg_name(nth(1, ins)), ", cl\n")
        }
        59 => {
            xa_cat3("  call ", xa_reg_name(nth(1, ins)), "\n")
        }
        60 => {
            xa_cat3("  jmp ", xa_reg_name(nth(1, ins)), "\n")
        }
        61 => {
            xa_cat3("  neg ", xa_reg_name(nth(1, ins)), "\n")
        }
        62 => {
            xa_cat3("  not ", xa_reg_name(nth(1, ins)), "\n")
        }
        63 => {
            xa_cat3("  mul ", xa_reg_name(nth(1, ins)), "\n")
        }
        64 => {
            xa_cat3("  imul ", xa_reg_name(nth(1, ins)), "\n")
        }
        65 => {
            xa_cat3("  div ", xa_reg_name(nth(1, ins)), "\n")
        }
        66 => {
            xa_cat3("  idiv ", xa_reg_name(nth(1, ins)), "\n")
        }
        67 => {
            xa_cat3("  sar ", xa_reg_name(nth(1, ins)), ", cl\n")
        }
        68 => {
            "  rdtsc\n"
        }
        69 => {
            xa_cat5("  popcnt ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
        }
        70 => {
            xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", qword ptr gs:[", (nth(2, ins)).to_string(), "]\n")
        }
        71 => {
            xa_cat5("  mov qword ptr gs:[", (nth(1, ins)).to_string(), "], ", xa_reg_name(nth(2, ins)), "\n")
        }
        72 => {
            xa_gas_mr("  lock xadd qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
        }
        73 => {
            xa_gas_mr("  lock xchg qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
        }
        74 => {
            xa_gas_mr("  lock cmpxchg qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
        }
        75 => {
            "  pause\n"
        }
        76 => {
            xa_cat5("  cmov", nth(1, ins), " ", xa_reg_name(nth(2, ins)), xa_cat3(", ", xa_reg_name(nth(3, ins)), "\n"))
        }
        77 => {
            xa_cat5("  imul ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), xa_cat3(", ", (nth(3, ins)).to_string(), "\n"))
        }
        78 => {
            xa_cat5("  bsf ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
        }
        139 => {
            xa_cat5("  bsr ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
        }
        79 => {
            xa_cat5("  movq ", xa_xmm_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
        }
        80 => {
            xa_cat5("  movq ", xa_reg_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        81 => {
            xa_gas_movdquxm(nth(1, ins), nth(2, ins), nth(3, ins))
        }
        82 => {
            xa_gas_xx("  pcmpeqb ", nth(1, ins), nth(2, ins))
        }
        83 => {
            xa_gas_xx("  por ", nth(1, ins), nth(2, ins))
        }
        84 => {
            xa_cat5("  pmovmskb ", xa_reg32_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        85 => {
            xa_gas_xx("  punpcklqdq ", nth(1, ins), nth(2, ins))
        }
        86 => {
            xa_gas_xx("  addsd ", nth(1, ins), nth(2, ins))
        }
        87 => {
            xa_gas_xx("  subsd ", nth(1, ins), nth(2, ins))
        }
        88 => {
            xa_gas_xx("  mulsd ", nth(1, ins), nth(2, ins))
        }
        89 => {
            xa_gas_xx("  divsd ", nth(1, ins), nth(2, ins))
        }
        90 => {
            xa_gas_xx("  sqrtsd ", nth(1, ins), nth(2, ins))
        }
        91 => {
            xa_gas_xx("  ucomisd ", nth(1, ins), nth(2, ins))
        }
        92 => {
            xa_cat5("  cvtsi2sd ", xa_xmm_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
        }
        93 => {
            xa_cat5("  cvttsd2si ", xa_reg_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        94 => {
            xa_gas_xx("  movsd ", nth(1, ins), nth(2, ins))
        }
        95 => {
            xa_gas_movsdxm(nth(1, ins), nth(2, ins), nth(3, ins))
        }
        96 => {
            xa_gas_mr("  movsd qword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
        }
        97 => {
            xa_gas_xm("  movupd ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        98 => {
            xa_gas_mr("  movupd xmmword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
        }
        99 => {
            xa_gas_xx("  addpd ", nth(1, ins), nth(2, ins))
        }
        100 => {
            xa_gas_xx("  mulpd ", nth(1, ins), nth(2, ins))
        }
        101 => {
            xa_gas_xx("  unpcklpd ", nth(1, ins), nth(2, ins))
        }
        102 => {
            xa_gas_xx("  unpckhpd ", nth(1, ins), nth(2, ins))
        }
        103 => {
            "  cpuid\n"
        }
        104 => {
            "  xgetbv\n"
        }
        105 => {
            "  vzeroupper\n"
        }
        106 => {
            xa_gas_ym("  vmovupd ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        107 => {
            xa_gas_mr("  vmovupd ymmword ptr ", nth(1, ins), nth(2, ins), xa_ymm_name(nth(3, ins)))
        }
        108 => {
            xa_gas_yyy("  vaddpd ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        109 => {
            xa_gas_yyy("  vmulpd ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        110 => {
            xa_gas_yyy("  vfmadd231pd ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        111 => {
            xa_gas_ym("  vbroadcastsd ", "qword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        112 => {
            xa_cat5("  vextractf128 ", xa_xmm_name(nth(1, ins)), ", ", xa_ymm_name(nth(2, ins)), xa_cat3(", ", (nth(3, ins)).to_string(), "\n"))
        }
        113 => {
            xa_gas_yyy("  vpxor ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        114 => {
            xa_gas_xm("  movss ", "dword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        115 => {
            xa_gas_mr("  movss dword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
        }
        116 => {
            xa_gas_xx("  cvtss2sd ", nth(1, ins), nth(2, ins))
        }
        117 => {
            xa_gas_xx("  cvtsd2ss ", nth(1, ins), nth(2, ins))
        }
        118 => {
            xa_gas_xx("  addss ", nth(1, ins), nth(2, ins))
        }
        119 => {
            xa_gas_xx("  mulss ", nth(1, ins), nth(2, ins))
        }
        120 => {
            xa_gas_rx_disp("  movsxd ", xa_reg_name(nth(1, ins)), ", dword ptr ", nth(2, ins), nth(3, ins), 4, xa_idx_disp(ins))
        }
        121 => {
            xa_gas_ym("  vmovups ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        134 => {
            xa_gas_ym("  vcvtps2pd ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        122 => {
            xa_gas_mr("  vmovups ymmword ptr ", nth(1, ins), nth(2, ins), xa_ymm_name(nth(3, ins)))
        }
        123 => {
            xa_gas_yyy("  vaddps ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        124 => {
            xa_gas_yyy("  vmulps ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        125 => {
            xa_gas_yyy("  vfmadd231ps ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        126 => {
            xa_gas_ym("  vbroadcastss ", "dword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        127 => {
            xa_gas_ym("  vmovdqu ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        128 => {
            xa_gas_mr("  vmovdqu ymmword ptr ", nth(1, ins), nth(2, ins), xa_ymm_name(nth(3, ins)))
        }
        129 => {
            xa_gas_yyy("  vpaddd ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        130 => {
            xa_gas_yyy("  vpmulld ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        131 => {
            xa_gas_yyy("  vpcmpeqb ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        132 => {
            xa_cat5("  vpmovmskb ", xa_reg32_name(nth(1, ins)), ", ", xa_ymm_name(nth(2, ins)), "\n")
        }
        133 => {
            xa_cat5("  vpbroadcastb ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        140 => {
            xa_cat5("  set", nth(1, ins), " ", xa_reg8_name(nth(2, ins)), "\n")
        }
        141 => {
            xa_cat5("  movzx ", xa_reg32_name(nth(1, ins)), ", ", xa_reg8_name(nth(1, ins)), "\n")
        }
        142 => {
            xa_gas_mr("  mov qword ptr ", nth(1, ins), nth(2, ins), (nth(3, ins)).to_string())
        }
        143 => {
            xa_cat5("  movsx ", xa_reg_name(nth(1, ins)), ", word ptr ", xa_gas_mem(nth(2, ins), nth(3, ins)), "\n")
        }
        144 => {
            xa_gas_mr("  mov word ptr ", nth(1, ins), nth(2, ins), xa_reg16_name(nth(3, ins)))
        }
        145 => {
            xa_gas_movsx_rr(nth(1, ins), nth(2, ins), nth(3, ins))
        }
        148 => {
            xa_cat5("  lea ", xa_reg_name(nth(1, ins)), ", ", xa_gas_idxmem_disp(nth(2, ins), nth(3, ins), al_wrap((1 << (nth(4, ins) & 63))), nth(5, ins)), "\n")
        }
        150 => {
            xa_cat5("  mov qword ptr gs:[", (nth(1, ins)).to_string(), "], ", (nth(2, ins)).to_string(), "\n")
        }
        151 => {
            xa_gas_mr("  movdqu xmmword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
        }
        152 => {
            xa_gas_xx("  movdqa ", nth(1, ins), nth(2, ins))
        }
        153 => {
            xa_gas_xx("  punpckhqdq ", nth(1, ins), nth(2, ins))
        }
        154 => {
            xa_gas_xx("  paddd ", nth(1, ins), nth(2, ins))
        }
        155 => {
            xa_cat5("  pshufd ", xa_xmm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), xa_cat3(", ", (nth(3, ins)).to_string(), "\n"))
        }
        156 => {
            xa_gas_xx("  pshufb ", nth(1, ins), nth(2, ins))
        }
        157 => {
            xa_cat5("  palignr ", xa_xmm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), xa_cat3(", ", (nth(3, ins)).to_string(), "\n"))
        }
        158 => {
            xa_cat5("  sha256rnds2 ", xa_xmm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), ", xmm0\n")
        }
        159 => {
            xa_gas_xx("  sha256msg1 ", nth(1, ins), nth(2, ins))
        }
        160 => {
            xa_gas_xx("  sha256msg2 ", nth(1, ins), nth(2, ins))
        }
        161 => {
            xa_gas_xxx("  vfmadd231sd ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        162 => {
            xa_gas_xxx("  vfmadd231ss ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        163 => {
            xa_cat5("  xor ", xa_reg32_name(nth(1, ins)), ", ", xa_reg32_name(nth(2, ins)), "\n")
        }
        164 => {
            xa_cat5("  vmovapd ", xa_ymm_name(nth(1, ins)), ", ", xa_ymm_name(nth(2, ins)), "\n")
        }
        165 => {
            xa_cat5("  vbroadcastsd ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        166 => {
            xa_cat5("  vbroadcastss ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        167 => {
            xa_cat5("  vcvtps2pd ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        168 => {
            xa_gas_xx("  pxor ", nth(1, ins), nth(2, ins))
        }
        169 => {
            xa_gas_xx("  addps ", nth(1, ins), nth(2, ins))
        }
        170 => {
            xa_gas_xx("  mulps ", nth(1, ins), nth(2, ins))
        }
        171 => {
            xa_gas_ym("  vpmovsxdq ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        172 => {
            xa_gas_yyy("  vpaddq ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        173 => {
            xa_cat5("  vpmovsxdq ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
        }
        174 => {
            xa_gas_yyy("  vpor ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        175 => {
            xa_gas_yyy("  vfmadd213pd ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        176 => {
            xa_gas_yyy("  vfmadd213ps ", nth(1, ins), nth(2, ins), nth(3, ins))
        }
        _ => {
            xa_gas_alu_line(concat("  ", xa_gas_alu_op(op)), xa_reg_name(nth(1, ins)), xa_reg_name(nth(2, ins)))
        }
    }
}

/// Render a register-to-register sign-extension (8/16/32 -> 64) in Intel-syntax GAS.
pub fn xa_gas_movsx_rr(wty: Val, rd: Val, rs: Val) -> Val {
    let dn = xa_reg_name(rd);
    match wty {
        32 => {
            xa_cat5("  movsxd ", dn, ", ", xa_reg32_name(rs), "\n")
        }
        16 => {
            xa_cat5("  movsx ", dn, ", ", xa_reg16_name(rs), "\n")
        }
        _ => {
            xa_cat5("  movsx ", dn, ", ", xa_reg8_name(rs), "\n")
        }
    }
}

/// Render a 64-bit memory-to-register load instruction line in Intel-syntax GAS.
pub fn xa_gas_rm(pfx: Val, dst: Val, base: Val, disp: Val) -> Val {
    let m = xa_gas_mem(base, disp);
    xa_cat5(pfx, xa_reg_name(dst), ", qword ptr ", m, "\n")
}

/// Render a base+disp lea instruction line in Intel-syntax GAS.
pub fn xa_gas_learm(dst: Val, base: Val, disp: Val) -> Val {
    let m = xa_gas_mem(base, disp);
    xa_cat5("  lea ", xa_reg_name(dst), ", ", m, "\n")
}

/// Render a register/immediate-to-memory store instruction line in Intel-syntax GAS.
pub fn xa_gas_mr(pfx: Val, base: Val, disp: Val, rname: Val) -> Val {
    let m = xa_gas_mem(base, disp);
    xa_cat5(pfx, m, ", ", rname, "\n")
}

/// Render an indexed SIB memory-to-register load with optional displacement in GAS.
pub fn xa_gas_rx_disp(pfx: Val, rname: Val, mid: Val, base: Val, idx: Val, sc: Val, disp: Val) -> Val {
    let m = xa_gas_idxmem_disp(base, idx, sc, disp);
    xa_cat5(pfx, rname, mid, m, "\n")
}

/// Render an indexed SIB register-to-memory store with optional displacement in GAS.
pub fn xa_gas_xr_disp(pfx: Val, base: Val, idx: Val, sc: Val, disp: Val, rname: Val) -> Val {
    let m = xa_gas_idxmem_disp(base, idx, sc, disp);
    xa_cat5(pfx, m, ", ", rname, "\n")
}

/// Render a zero-displacement indexed SIB memory load in Intel-syntax GAS.
pub fn xa_gas_rx(pfx: Val, rname: Val, mid: Val, base: Val, idx: Val, sc: Val) -> Val {
    xa_gas_rx_disp(pfx, rname, mid, base, idx, sc, 0)
}

/// Render a zero-displacement indexed SIB memory store in Intel-syntax GAS.
pub fn xa_gas_xr(pfx: Val, base: Val, idx: Val, sc: Val, rname: Val) -> Val {
    xa_gas_xr_disp(pfx, base, idx, sc, 0, rname)
}

/// Render a zero-extending byte memory load (movzx r64, byte ptr [base+disp]) in GAS.
pub fn xa_gas_movzxrm(dst: Val, base: Val, disp: Val) -> Val {
    let m = xa_gas_mem(base, disp);
    xa_cat5("  movzx ", xa_reg_name(dst), ", byte ptr ", m, "\n")
}

/// Render an XMM memory-load instruction line with explicit pointer width in GAS.
pub fn xa_gas_xm(pfx: Val, ptr: Val, xmm: Val, base: Val, disp: Val) -> Val {
    let m = xa_gas_mem(base, disp);
    xa_cat5(pfx, xa_xmm_name(xmm), concat(", ", ptr), m, "\n")
}

/// Render an unaligned 128-bit movdqu XMM load in Intel-syntax GAS.
pub fn xa_gas_movdquxm(xmm: Val, base: Val, disp: Val) -> Val {
    xa_gas_xm("  movdqu ", "xmmword ptr ", xmm, base, disp)
}

/// Render a scalar 64-bit movsd XMM load in Intel-syntax GAS.
pub fn xa_gas_movsdxm(xmm: Val, base: Val, disp: Val) -> Val {
    xa_gas_xm("  movsd ", "qword ptr ", xmm, base, disp)
}

/// Render a two-operand XMM-to-XMM SSE instruction line in Intel-syntax GAS.
pub fn xa_gas_xx(pfx: Val, xdst: Val, xsrc: Val) -> Val {
    xa_cat5(pfx, xa_xmm_name(xdst), ", ", xa_xmm_name(xsrc), "\n")
}

/// Render a YMM memory-load/broadcast AVX instruction line in Intel-syntax GAS.
pub fn xa_gas_ym(pfx: Val, ptr: Val, ymm: Val, base: Val, disp: Val) -> Val {
    let m = xa_gas_mem(base, disp);
    xa_cat5(pfx, xa_ymm_name(ymm), concat(", ", ptr), m, "\n")
}

/// Render a three-operand YMM AVX/AVX2/FMA instruction line in Intel-syntax GAS.
pub fn xa_gas_yyy(pfx: Val, ydst: Val, ysrc1: Val, ysrc2: Val) -> Val {
    xa_cat5(pfx, xa_ymm_name(ydst), ", ", xa_ymm_name(ysrc1), xa_cat3(", ", xa_ymm_name(ysrc2), "\n"))
}

/// Render a scalar three-operand VEX instruction with XMM operands in Intel syntax.
pub fn xa_gas_xxx(pfx: Val, dst: Val, src1: Val, src2: Val) -> Val {
    xa_cat5(pfx, xa_xmm_name(dst), ", ", xa_xmm_name(src1), xa_cat3(", ", xa_xmm_name(src2), "\n"))
}

/// Format a generic two-operand Intel-syntax GAS ALU instruction line.
pub fn xa_gas_alu_line(pfx: String, lhs: String, rhs: String) -> String {
    let head_2 = concat(pfx, " ");
    let tail_2 = concat(", ", rhs);
    xa_cat4(head_2, lhs, tail_2, "\n")
}

/// Tail-recursively render an entire normalized IR list into Intel-syntax GAS text.
pub fn xa_emit_gas_loop(insts: Vec<Val>, acc: XaIrStrList) -> String {
    if insts.is_none() {
        xa_join_rev(acc)
    } else {
        xa_emit_gas_loop(tail(insts), cons(xa_gas_inst(head(insts)), acc))
    }
}

/// Emit a complete Linux x86-64 .s assembly file (.text, .data, .bss) for optional GAS cross-checks.
pub fn xa_emit_gas(codeinsts: Vec<Val>, datainsts: Vec<Val>, bsssize: i64) -> String {
    let hdr = ".intel_syntax noprefix\n.text\n.global _start\n";
    let ctxt = xa_emit_gas_loop(xa_norm_insts(codeinsts), None);
    let dhdr = "\n.data\n.p2align 3\n";
    let dtxt = xa_emit_gas_loop(xa_norm_insts(datainsts), None);
    let btxt = xa_cat3("\n.bss\n.p2align 3\nxa_bss_base:\n  .zero ", bsssize.to_string(), "\n");
    xa_cat5(hdr, ctxt, dhdr, dtxt, btxt)
}

/// Compute the encoded byte length of ModR/M + optional SIB (rsp/r12) + disp0/8/32 tail.
pub fn xa_mem_tail_len(base: i64, disp: i64) -> i64 {
    let bl = (base & 7);
    let sib = (if (bl == 4) { 1 } else { 0 });
    if ((disp == 0) && (!(bl == 5))) {
        al_wrap((1 + sib))
    } else if ((disp >= -128) && (disp <= 127)) {
        al_wrap((2 + sib))
    } else {
        al_wrap((5 + sib))
    }
}

/// Extract the optional 5th-element displacement from an indexed SIB IR instruction (default 0).
pub fn xa_idx_disp(ins: Vec<Val>) -> i64 {
    let t4 = tail(tail(tail(tail(ins))));
    if pairp(t4) {
        head(t4)
    } else {
        0
    }
}

/// Compute ModR/M + SIB + disp0/8/32 tail length for indexed SIB instructions (handling rbp/r13 disp0).
pub fn xa_idx_disp_tail_len(base: i64, disp: i64) -> i64 {
    let bl = (base & 7);
    if ((disp == 0) && (!(bl == 5))) {
        2
    } else if ((disp >= -128) && (disp <= 127)) {
        3
    } else {
        6
    }
}

/// Compute the zero-displacement indexed SIB ModR/M+SIB(+disp8 for rbp/r13) byte length.
pub fn xa_idx_tail_len(base: i64) -> i64 {
    xa_idx_disp_tail_len(base, 0)
}

/// Compute bytes (0..7) needed to align an offset or vaddr up to an 8-byte boundary.
pub fn xa_align8_pad(n: i64) -> i64 {
    (al_wrap((0 - n)) & 7)
}

/// Compute bytes (0..15) needed to align an offset or vaddr up to a 16-byte boundary.
pub fn xa_align16_pad(n: i64) -> i64 {
    (al_wrap((0 - n)) & 15)
}

/// Return exact encoded x86-64 machine-code byte length of any IR instruction (must match xa-enc-inst-raw).
pub fn xa_inst_size(ins: Val, pos: Val) -> Val {
    match head(ins) {
        0 => {
            0
        }
        2 | 14 => {
            al_wrap((2 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
        }
        3 | 39 => {
            al_wrap((2 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
        }
        135 => {
            al_wrap(((if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) { 2 } else { 1 }) + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
        }
        136 => {
            al_wrap(((if ((nth(3, ins) >= 8) || (nth(1, ins) >= 8)) { 2 } else { 1 }) + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
        }
        137 => {
            if (nth(1, ins) >= 8) {
                4
            } else {
                3
            }
        }
        138 => {
            if (nth(1, ins) >= 8) {
                3
            } else {
                2
            }
        }
        4 => {
            xa_movri_size(nth(1, ins), nth(2, ins))
        }
        5 => {
            6
        }
        6 | 8 | 52 | 53 | 54 | 68 | 75 => {
            2
        }
        7 | 9 | 69 | 79 | 80 | 92 | 93 => {
            5
        }
        10 | 11 | 12 | 31 | 32 | 33 => {
            xa_aluri_size(nth(2, ins))
        }
        13 => {
            xa_testri_size(nth(1, ins), nth(2, ins))
        }
        15 | 16 | 17 => {
            7
        }
        18 | 19 => {
            al_wrap((1 + xa_reg_hi(nth(1, ins))))
        }
        20 => {
            xa_pushi_size(nth(1, ins))
        }
        21 => {
            1
        }
        34 | 35 | 36 | 37 | 76 | 78 | 139 => {
            4
        }
        38 => {
            al_wrap((3 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
        }
        40 => {
            al_wrap((3 + xa_idx_disp_tail_len(nth(2, ins), xa_idx_disp(ins))))
        }
        41 | 43 | 45 => {
            al_wrap((2 + xa_idx_disp_tail_len(nth(1, ins), xa_idx_disp(ins))))
        }
        42 | 44 => {
            al_wrap((2 + xa_idx_disp_tail_len(nth(2, ins), xa_idx_disp(ins))))
        }
        46 | 47 => {
            8
        }
        48 => {
            (nth(1, ins)).len()
        }
        49 => {
            nth(1, ins)
        }
        50 => {
            xa_align8_pad(pos)
        }
        51 => {
            xa_align16_pad(pos)
        }
        59 | 60 => {
            al_wrap((2 + xa_reg_hi(nth(1, ins))))
        }
        70 | 71 => {
            9
        }
        72 | 74 => {
            al_wrap((4 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
        }
        73 => {
            al_wrap((3 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
        }
        77 => {
            xa_aluri_size(nth(3, ins))
        }
        81 => {
            let tl = xa_mem_tail_len(nth(2, ins), nth(3, ins));
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                al_wrap((4 + tl))
            } else {
                al_wrap((3 + tl))
            }
        }
        82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 94 | 99 | 100 | 101 | 102 | 116 | 117 | 118 | 119 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                5
            } else {
                4
            }
        }
        84 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                5
            } else {
                4
            }
        }
        95 | 97 | 114 => {
            let tl = xa_mem_tail_len(nth(2, ins), nth(3, ins));
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                al_wrap((4 + tl))
            } else {
                al_wrap((3 + tl))
            }
        }
        96 | 98 | 115 => {
            let tl = xa_mem_tail_len(nth(1, ins), nth(2, ins));
            if ((nth(1, ins) >= 8) || (nth(3, ins) >= 8)) {
                al_wrap((4 + tl))
            } else {
                al_wrap((3 + tl))
            }
        }
        103 => {
            2
        }
        104 | 105 => {
            3
        }
        106 | 111 | 121 | 126 | 127 | 134 => {
            al_wrap((4 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
        }
        107 | 122 | 128 => {
            al_wrap((4 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
        }
        108 | 109 | 110 | 113 | 123 | 124 | 125 | 129 | 130 | 131 | 132 | 133 | 161 | 162 => {
            5
        }
        112 => {
            6
        }
        120 => {
            al_wrap((2 + xa_idx_disp_tail_len(nth(2, ins), xa_idx_disp(ins))))
        }
        140 => {
            if (nth(2, ins) >= 4) {
                4
            } else {
                3
            }
        }
        141 => {
            if (nth(1, ins) >= 4) {
                4
            } else {
                3
            }
        }
        142 => {
            al_wrap((6 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
        }
        143 => {
            al_wrap((3 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
        }
        144 => {
            al_wrap(((if ((nth(1, ins) >= 8) || (nth(3, ins) >= 8)) { 3 } else { 2 }) + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
        }
        145 => {
            if (nth(1, ins) == 32) {
                3
            } else {
                4
            }
        }
        148 => {
            al_wrap((2 + xa_idx_disp_tail_len(nth(2, ins), nth(5, ins))))
        }
        150 => {
            13
        }
        151 => {
            let tl = xa_mem_tail_len(nth(1, ins), nth(2, ins));
            if ((nth(1, ins) >= 8) || (nth(3, ins) >= 8)) {
                al_wrap((4 + tl))
            } else {
                al_wrap((3 + tl))
            }
        }
        152 | 153 | 154 | 158 | 159 | 160 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                5
            } else {
                4
            }
        }
        164 | 165 | 166 | 167 | 172 | 173 | 174 | 175 | 176 => {
            5
        }
        168 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                5
            } else {
                4
            }
        }
        169 | 170 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                4
            } else {
                3
            }
        }
        171 => {
            al_wrap((4 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
        }
        155 | 156 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                6
            } else {
                5
            }
        }
        157 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                7
            } else {
                6
            }
        }
        163 => {
            if ((nth(1, ins) >= 8) || (nth(2, ins) >= 8)) {
                3
            } else {
                2
            }
        }
        _ => {
            3
        }
    }
}

/// Add 1 to an instruction tail size (Stage-0 sizing helper).
pub fn xa_sz_plus1(n: Val) -> Val {
    al_wrap((1 + n))
}

/// Add 2 to an instruction tail size (Stage-0 sizing helper).
pub fn xa_sz_plus2(n: Val) -> Val {
    al_wrap((2 + n))
}

/// Add 3 to an instruction tail size (Stage-0 sizing helper).
pub fn xa_sz_plus3(n: Val) -> Val {
    al_wrap((3 + n))
}

/// Add 4 to an instruction tail size (Stage-0 sizing helper).
pub fn xa_sz_plus4(n: Val) -> Val {
    al_wrap((4 + n))
}

/// Return encoded byte size of push imm (2 bytes for i8, 5 bytes for i32).
pub fn xa_pushi_size(imm: Val) -> Val {
    if al_truthy(xa_i8_fits(imm)) {
        2
    } else {
        5
    }
}

/// Test whether an indexed IR opcode is a store (41/43/45) rather than a load.
pub fn xa_op_is_xr(op: Val) -> Val {
    ((op == 41) || ((op == 43) || (op == 45)))
}

/// Compute zero-displacement indexed load/store byte size by selecting the base register operand.
pub fn xa_idx_size_pick(ins: Val, op: Val) -> Val {
    if al_truthy(xa_op_is_xr(op)) {
        al_wrap((2 + xa_idx_tail_len(nth(1, ins))))
    } else {
        al_wrap((2 + xa_idx_tail_len(nth(2, ins))))
    }
}

/// Return exact byte size of mov-ri: 5/6 (u32 zero-ext), 7 (sign-ext i32), or 10 (full movabs i64).
pub fn xa_movri_size(dst: Val, imm: Val) -> Val {
    if al_truthy(xa_u32_fits(imm)) {
        al_wrap((5 + xa_reg_hi(dst)))
    } else if al_truthy(xa_i32_fits(imm)) {
        7
    } else {
        10
    }
}

/// Return exact byte size of test-ri: compact 8-bit test for 0..127, else 7-byte REX.W test imm32.
pub fn xa_testri_size(dst: Val, imm: Val) -> Val {
    if ((imm >= 0) && (imm <= 127)) {
        xa_testri8_size(dst)
    } else {
        7
    }
}

/// Return exact byte size of compact 8-bit test r8, imm8 (2 for al, 3 for cl/dl/bl, 4 with REX).
pub fn xa_testri8_size(dst: Val) -> Val {
    if (dst == 0) {
        2
    } else if (dst <= 3) {
        3
    } else {
        4
    }
}

/// Return exact byte size of REX.W ALU r64, imm (4 bytes for sign-extended i8, else 7 for i32).
pub fn xa_aluri_size(imm: Val) -> Val {
    if al_truthy(xa_i8_fits(imm)) {
        4
    } else {
        7
    }
}

/// Alias delegating to xa-inst-size for exact instruction sizing.
pub fn xa_inst_size_clean(ins: Val, pos: Val) -> Val {
    xa_inst_size(ins, pos)
}

/// Map register-register ALU/compare/test IR opcodes to their primary x86-64 opcode byte.
pub fn xa_alu_rr_opcode(op: Val) -> Val {
    match op {
        23 => {
            1
        }
        25 => {
            9
        }
        29 => {
            17
        }
        30 => {
            25
        }
        26 => {
            33
        }
        24 => {
            41
        }
        27 => {
            49
        }
        22 => {
            57
        }
        28 => {
            133
        }
        _ => {
            137
        }
    }
}

/// Map register-immediate ALU IR opcodes to their ModR/M /reg opcode extension (0..7).
pub fn xa_alu_ri_ext(op: Val) -> Val {
    match op {
        11 => {
            0
        }
        32 => {
            1
        }
        31 => {
            4
        }
        12 => {
            5
        }
        33 => {
            6
        }
        _ => {
            7
        }
    }
}

/// Map unary/wide-mul/div IR opcodes (61..66) to their 0xF7 ModR/M /reg extension (2..7).
pub fn xa_unary_ext(op: Val) -> Val {
    match op {
        62 => {
            2
        }
        61 => {
            3
        }
        63 => {
            4
        }
        64 => {
            5
        }
        65 => {
            6
        }
        _ => {
            7
        }
    }
}

/// Map shift IR opcodes (shl/shr/sar) to their 0xC1/0xD3 ModR/M /reg extension (4/5/7).
pub fn xa_shift_ext(op: Val) -> Val {
    match op {
        34 => {
            4
        }
        35 => {
            5
        }
        _ => {
            7
        }
    }
}

/// Linearly looks up a key in a small `(key . val)` alist (returning `nil` if absent) so small functions avoid hash-map allocation.
pub fn xa_alist_get_val(k: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let e = head(xs);
        if (head(e) == k) {
            tail(e)
        } else {
            xa_alist_get_val(k, tail(xs))
        }
    }
}

/// Looks up a label in a polymorphic table (`nil`, small alist, or hash map), returning its bound value or `nil`.
pub fn xa_lbl_get_val(lbl: Val, tbl: Val) -> Val {
    if tbl.is_none() {
        None
    } else if pairp(tbl) {
        xa_alist_get_val(lbl, tbl)
    } else {
        tbl.get(lbl)
    }
}

/// Resolve a label's virtual address from the symbol table or abort on an undefined label.
pub fn xa_lookup_label(lbl: Val, tbl: Val) -> Val {
    let dst = xa_lbl_get_val(lbl, tbl);
    if dst.is_none() {
        panic!("{}", concat("Unknown x86 label: ", xa_gas_lbl(lbl)));
    } else {
        dst
    }
}

/// Represent cnt zero-padding bytes compactly as a negative integer run-length chunk.
pub fn xa_push_zeros_raw(cnt: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        acc
    } else {
        cons(al_wrap((0 - cnt)), acc)
    }
}

/// Push a non-empty raw byte string directly onto the packed machine-code chunk list.
pub fn xa_push_ascii_raw(s: Val, acc: Val) -> Val {
    if (s.len() == 0) {
        acc
    } else {
        cons(s, acc)
    }
}

/// Pack a REX.W register-register encoding directly; its prefix and ModR/M fields already fit in one byte.
pub fn xa_enc_rr_word(opc: i64, dst: i64, src: i64) -> i64 {
    let rex = xa_rex_w1(xa_reg_hi(src), xa_reg_hi(dst));
    let mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst));
    (216172782113783808 | (rex | (al_wrap((opc << 8)) | al_wrap((mrm << 16)))))
}

/// Encode 64-bit register-to-register mov (REX.W 0x89 ModRM) into a packed 3-byte chunk.
pub fn xa_enc_movrr_raw(dst: Val, src: Val, acc: Val) -> Val {
    cons(xa_enc_rr_word(137, dst, src), acc)
}

/// Direct x86-64/SSE/AVX2/SHA-NI binary encoder emitting packed byte chunks.
pub fn xa_enc_inst_raw(ins: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    let op = head(ins);
    match op {
        0 => {
            acc
        }
        1 => {
            xa_enc_movrr_raw(nth(1, ins), nth(2, ins), acc)
        }
        2 => {
            xa_enc_memop_raw(1, 139, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        135 => {
            xa_enc_memop32_raw(139, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        136 => {
            xa_enc_memop32_raw(137, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        137 => {
            xa_enc_ror32_raw(nth(1, ins), nth(2, ins), acc)
        }
        138 => {
            xa_enc_bswap32_raw(nth(1, ins), acc)
        }
        3 => {
            xa_enc_memop_raw(1, 137, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        4 => {
            xa_enc_movri_raw(nth(1, ins), nth(2, ins), acc)
        }
        5 => {
            xa_enc_jcc_raw(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
        }
        6 => {
            xa_enc_jccs_raw(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
        }
        7 => {
            xa_enc_rel5_raw(233, nth(1, ins), vaddr, lbls, acc)
        }
        8 => {
            xa_enc_jmps_raw_to(nth(1, ins), vaddr, lbls, acc)
        }
        9 => {
            xa_enc_rel5_raw(232, nth(1, ins), vaddr, lbls, acc)
        }
        10 | 11 | 12 | 31 | 32 | 33 => {
            xa_enc_aluri_raw(op, nth(1, ins), nth(2, ins), acc)
        }
        13 => {
            xa_enc_testri_raw(nth(1, ins), nth(2, ins), acc)
        }
        14 => {
            xa_enc_memop_raw(1, 141, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        15 => {
            xa_enc_ripop_raw(141, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
        }
        16 => {
            xa_enc_ripop_raw(139, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
        }
        17 => {
            xa_enc_ripop_raw(137, nth(2, ins), nth(1, ins), vaddr, lbls, acc)
        }
        18 => {
            xa_enc_pushpop_raw(80, nth(1, ins), acc)
        }
        19 => {
            xa_enc_pushpop_raw(88, nth(1, ins), acc)
        }
        20 => {
            xa_enc_pushi_raw(nth(1, ins), acc)
        }
        21 => {
            cons(xa_pk1(195), acc)
        }
        22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 => {
            xa_enc_alurr_raw(ins, op, acc)
        }
        34 | 35 | 36 => {
            xa_enc_shiftr_raw(op, nth(1, ins), nth(2, ins), acc)
        }
        37 => {
            xa_enc_imulrr_raw(nth(1, ins), nth(2, ins), acc)
        }
        38 => {
            xa_enc_movzx_mem_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        39 => {
            xa_enc_memop_raw(0, 136, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        40 => {
            xa_enc_movzx_idx_disp_raw(nth(1, ins), nth(2, ins), nth(3, ins), xa_idx_disp(ins), acc)
        }
        41 => {
            xa_enc_idxop_disp_raw(0, 136, nth(3, ins), nth(1, ins), nth(2, ins), 0, xa_idx_disp(ins), acc)
        }
        42 => {
            xa_enc_idxop_disp_raw(0, 139, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
        }
        43 => {
            xa_enc_idxop_disp_raw(0, 137, nth(3, ins), nth(1, ins), nth(2, ins), 2, xa_idx_disp(ins), acc)
        }
        44 => {
            xa_enc_idxop_disp_raw(1, 139, nth(1, ins), nth(2, ins), nth(3, ins), 3, xa_idx_disp(ins), acc)
        }
        45 => {
            xa_enc_idxop_disp_raw(1, 137, nth(3, ins), nth(1, ins), nth(2, ins), 3, xa_idx_disp(ins), acc)
        }
        46 => {
            xa_push_u64_raw(nth(1, ins), acc)
        }
        47 => {
            xa_push_u64_raw(xa_lookup_label(nth(1, ins), lbls), acc)
        }
        48 => {
            xa_push_ascii_raw(nth(1, ins), acc)
        }
        49 => {
            xa_push_zeros_raw(nth(1, ins), acc)
        }
        50 => {
            xa_push_zeros_raw(xa_align8_pad(vaddr), acc)
        }
        51 => {
            xa_push_nops_raw(xa_align16_pad(vaddr), acc)
        }
        52 => {
            cons(xa_pk2(72, 153), acc)
        }
        53 => {
            cons(xa_pk2(15, 5), acc)
        }
        54 => {
            cons(xa_pk2(243, 164), acc)
        }
        55 => {
            cons(xa_pk3(243, 72, 165), acc)
        }
        56 => {
            xa_enc_movrr32_raw(nth(1, ins), nth(2, ins), acc)
        }
        57 => {
            xa_enc_shiftcl_raw(4, nth(1, ins), acc)
        }
        58 => {
            xa_enc_shiftcl_raw(5, nth(1, ins), acc)
        }
        59 => {
            xa_enc_regff_raw(2, nth(1, ins), acc)
        }
        60 => {
            xa_enc_regff_raw(4, nth(1, ins), acc)
        }
        67 => {
            xa_enc_shiftcl_raw(7, nth(1, ins), acc)
        }
        68 => {
            cons(xa_pk2(15, 49), acc)
        }
        69 => {
            xa_enc_popcnt_raw(nth(1, ins), nth(2, ins), acc)
        }
        70 => {
            xa_enc_gsop_raw(139, nth(1, ins), nth(2, ins), acc)
        }
        71 => {
            xa_enc_gsop_raw(137, nth(2, ins), nth(1, ins), acc)
        }
        72 => {
            xa_enc_lock0f_raw(193, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        73 => {
            xa_enc_lockxchg_raw(nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        74 => {
            xa_enc_lock0f_raw(177, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        75 => {
            cons(xa_pk2(243, 144), acc)
        }
        76 => {
            xa_enc_cmovcc_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        77 => {
            xa_enc_imulrri_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        78 => {
            xa_enc_bsf_raw(nth(1, ins), nth(2, ins), acc)
        }
        139 => {
            xa_enc_bsr_raw(nth(1, ins), nth(2, ins), acc)
        }
        79 => {
            xa_enc_pfx_rexw_xr_raw(102, 110, nth(1, ins), nth(2, ins), acc)
        }
        80 => {
            xa_enc_pfx_rexw_xr_raw(102, 126, nth(2, ins), nth(1, ins), acc)
        }
        81 => {
            xa_enc_movdquxm_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        82 => {
            xa_enc_xx_raw(102, 116, nth(1, ins), nth(2, ins), acc)
        }
        83 => {
            xa_enc_xx_raw(102, 235, nth(1, ins), nth(2, ins), acc)
        }
        84 => {
            xa_enc_pmovmskb_raw(nth(1, ins), nth(2, ins), acc)
        }
        85 => {
            xa_enc_xx_raw(102, 108, nth(1, ins), nth(2, ins), acc)
        }
        86 => {
            xa_enc_xx_raw(242, 88, nth(1, ins), nth(2, ins), acc)
        }
        87 => {
            xa_enc_xx_raw(242, 92, nth(1, ins), nth(2, ins), acc)
        }
        88 => {
            xa_enc_xx_raw(242, 89, nth(1, ins), nth(2, ins), acc)
        }
        89 => {
            xa_enc_xx_raw(242, 94, nth(1, ins), nth(2, ins), acc)
        }
        90 => {
            xa_enc_xx_raw(242, 81, nth(1, ins), nth(2, ins), acc)
        }
        91 => {
            xa_enc_xx_raw(102, 46, nth(1, ins), nth(2, ins), acc)
        }
        92 => {
            xa_enc_pfx_rexw_xr_raw(242, 42, nth(1, ins), nth(2, ins), acc)
        }
        93 => {
            xa_enc_cvttsd2si_raw(nth(1, ins), nth(2, ins), acc)
        }
        94 => {
            xa_enc_xx_raw(242, 16, nth(1, ins), nth(2, ins), acc)
        }
        95 => {
            xa_enc_pfx_xmem_raw(242, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        96 => {
            xa_enc_pfx_xmem_raw(242, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        97 => {
            xa_enc_pfx_xmem_raw(102, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        98 => {
            xa_enc_pfx_xmem_raw(102, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        99 => {
            xa_enc_xx_raw(102, 88, nth(1, ins), nth(2, ins), acc)
        }
        100 => {
            xa_enc_xx_raw(102, 89, nth(1, ins), nth(2, ins), acc)
        }
        101 => {
            xa_enc_xx_raw(102, 20, nth(1, ins), nth(2, ins), acc)
        }
        102 => {
            xa_enc_xx_raw(102, 21, nth(1, ins), nth(2, ins), acc)
        }
        103 => {
            cons(xa_pk2(15, 162), acc)
        }
        104 => {
            cons(xa_pk3(15, 1, 208), acc)
        }
        105 => {
            cons(xa_pk3(197, 248, 119), acc)
        }
        106 => {
            xa_enc_vex_ymem_raw(1, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        107 => {
            xa_enc_vex_ymem_raw(1, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        108 => {
            xa_enc_vex_yyy_raw(1, 0, 88, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        109 => {
            xa_enc_vex_yyy_raw(1, 0, 89, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        110 => {
            xa_enc_vex_yyy_raw(2, 1, 184, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        111 => {
            xa_enc_vex_ymem_raw(2, 25, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        112 => {
            xa_enc_vextractf128_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        113 => {
            xa_enc_vex_yyy_raw(1, 0, 239, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        114 => {
            xa_enc_pfx_xmem_raw(243, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        115 => {
            xa_enc_pfx_xmem_raw(243, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        116 => {
            xa_enc_xx_raw(243, 90, nth(1, ins), nth(2, ins), acc)
        }
        117 => {
            xa_enc_xx_raw(242, 90, nth(1, ins), nth(2, ins), acc)
        }
        118 => {
            xa_enc_xx_raw(243, 88, nth(1, ins), nth(2, ins), acc)
        }
        119 => {
            xa_enc_xx_raw(243, 89, nth(1, ins), nth(2, ins), acc)
        }
        120 => {
            xa_enc_idxop_disp_raw(1, 99, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
        }
        121 => {
            xa_enc_vex_ymem_pp_raw(1, 0, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        134 => {
            xa_enc_vex_ymem_pp_raw(1, 0, 90, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        122 => {
            xa_enc_vex_ymem_pp_raw(1, 0, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        123 => {
            xa_enc_vex_yyy_pp_raw(1, 0, 0, 88, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        124 => {
            xa_enc_vex_yyy_pp_raw(1, 0, 0, 89, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        125 => {
            xa_enc_vex_yyy_pp_raw(2, 1, 0, 184, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        126 => {
            xa_enc_vex_ymem_pp_raw(2, 1, 24, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        127 => {
            xa_enc_vex_ymem_pp_raw(1, 2, 111, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        128 => {
            xa_enc_vex_ymem_pp_raw(1, 2, 127, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        129 => {
            xa_enc_vex_yyy_pp_raw(1, 1, 0, 254, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        130 => {
            xa_enc_vex_yyy_pp_raw(2, 1, 0, 64, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        131 => {
            xa_enc_vex_yyy_pp_raw(1, 1, 0, 116, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        132 => {
            xa_enc_vex_yy_pp_raw(1, 1, 215, nth(1, ins), nth(2, ins), acc)
        }
        133 => {
            xa_enc_vex_yy_pp_raw(2, 1, 120, nth(1, ins), nth(2, ins), acc)
        }
        140 => {
            xa_enc_setcc_raw(nth(1, ins), nth(2, ins), acc)
        }
        141 => {
            xa_enc_movzx_rb_raw(nth(1, ins), acc)
        }
        142 => {
            xa_enc_mov_mi64_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        143 => {
            xa_enc_movsx_rm16_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        144 => {
            xa_enc_mov_mr16_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        145 => {
            xa_enc_movsx_rr_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        148 => {
            xa_enc_idxop_disp_raw(1, 141, nth(1, ins), nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins), acc)
        }
        150 => {
            xa_enc_mov_gsi64_raw(nth(1, ins), nth(2, ins), acc)
        }
        151 => {
            xa_enc_pfx_xmem_raw(243, 127, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        152 => {
            xa_enc_xx_raw(102, 111, nth(1, ins), nth(2, ins), acc)
        }
        153 => {
            xa_enc_xx_raw(102, 109, nth(1, ins), nth(2, ins), acc)
        }
        154 => {
            xa_enc_xx_raw(102, 254, nth(1, ins), nth(2, ins), acc)
        }
        155 => {
            xa_enc_xxi_raw(102, 112, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        156 => {
            xa_enc_pfx_0f38_xx_raw(102, 0, nth(1, ins), nth(2, ins), acc)
        }
        157 => {
            xa_enc_pfx_0f3a_xxi_raw(102, 15, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        158 => {
            xa_enc_0f38_xx_raw(203, nth(1, ins), nth(2, ins), acc)
        }
        159 => {
            xa_enc_0f38_xx_raw(204, nth(1, ins), nth(2, ins), acc)
        }
        160 => {
            xa_enc_0f38_xx_raw(205, nth(1, ins), nth(2, ins), acc)
        }
        161 => {
            xa_enc_vex_rrr_pp_raw(2, 1, 1, 0, 185, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        162 => {
            xa_enc_vex_rrr_pp_raw(2, 1, 0, 0, 185, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        163 => {
            xa_enc_xorrr32_raw(nth(1, ins), nth(2, ins), acc)
        }
        164 => {
            xa_enc_vex_yy_pp_raw(1, 1, 40, nth(1, ins), nth(2, ins), acc)
        }
        165 => {
            xa_enc_vex_yy_pp_raw(2, 1, 25, nth(1, ins), nth(2, ins), acc)
        }
        166 => {
            xa_enc_vex_yy_pp_raw(2, 1, 24, nth(1, ins), nth(2, ins), acc)
        }
        167 => {
            xa_enc_vex_yy_pp_raw(1, 0, 90, nth(1, ins), nth(2, ins), acc)
        }
        168 => {
            xa_enc_xx_raw(102, 239, nth(1, ins), nth(2, ins), acc)
        }
        169 => {
            xa_enc_0f_xx_raw(88, nth(1, ins), nth(2, ins), acc)
        }
        170 => {
            xa_enc_0f_xx_raw(89, nth(1, ins), nth(2, ins), acc)
        }
        171 => {
            xa_enc_vex_ymem_pp_raw(2, 1, 37, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        172 => {
            xa_enc_vex_yyy_pp_raw(1, 1, 0, 212, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        173 => {
            xa_enc_vex_yy_pp_raw(2, 1, 37, nth(1, ins), nth(2, ins), acc)
        }
        174 => {
            xa_enc_vex_yyy_pp_raw(1, 1, 0, 235, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        175 => {
            xa_enc_vex_yyy_raw(2, 1, 168, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        176 => {
            xa_enc_vex_yyy_pp_raw(2, 1, 0, 168, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        _ => {
            xa_enc_unary_raw(op, nth(1, ins), acc)
        }
    }
}

/// Encode a 2-byte short unconditional jump (0xEB rel8), failing closed if target exceeds i8.
pub fn xa_enc_jmps_raw_to(lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    let dst = xa_lookup_label(lbl, lbls);
    let nxt = al_wrap((vaddr + 2));
    let rel = al_wrap((dst - nxt));
    if xa_i8_fits(rel).is_none() {
        panic!("{}", concat("Short jmp out of range: ", xa_gas_lbl(lbl)));
    } else {
        cons(xa_pk2(235, rel), acc)
    }
}

/// Encode a 2-byte short conditional jump (0x70+cc rel8), failing closed if target exceeds i8.
pub fn xa_enc_jccs_raw(cc: Val, lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    let ccnum = xa_cc_code(cc);
    let dst = xa_lookup_label(lbl, lbls);
    let nxt = al_wrap((vaddr + 2));
    let rel = al_wrap((dst - nxt));
    if xa_i8_fits(rel).is_none() {
        panic!("{}", concat("Short jcc out of range: ", xa_gas_lbl(lbl)));
    } else {
        let opc = al_wrap((112 + ccnum));
        cons(xa_pk2(opc, rel), acc)
    }
}

/// Encodes a 5-byte PC-relative `jmp`/`call` (`opc` + checked `rel32` from `vaddr+5`) using a pre-resolved target address.
pub fn xa_enc_rel5_dst(opc: Val, lbl: Val, dst: Val, vaddr: Val, acc: Val) -> Val {
    let nxt = al_wrap((vaddr + 5));
    let rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl);
    cons((360287970189639680 | (opc | al_wrap(((rel & 4294967295) << 8)))), acc)
}

/// Encode a 5-byte rel32 direct jmp (0xE9) or call (0xE8) relative to the next instruction vaddr.
pub fn xa_enc_rel5_raw(opc: Val, lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    xa_enc_rel5_dst(opc, lbl, xa_lookup_label(lbl, lbls), vaddr, acc)
}

/// Encodes a 6-byte near `jcc` (`0F 80+cc` + checked `rel32` from `vaddr+6`) using a pre-resolved target address.
pub fn xa_enc_jcc_dst(cc: Val, lbl: Val, dst: Val, vaddr: Val, acc: Val) -> Val {
    let ccnum = xa_cc_code(cc);
    let nxt = al_wrap((vaddr + 6));
    let rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl);
    cons(
        (432345564227567631 | (al_wrap((al_wrap((128 + ccnum)) << 8)) | al_wrap(((rel & 4294967295) << 16)))),
        acc
    )
}

/// Encode a 6-byte near conditional jump (0x0F 0x80+cc rel32) relative to the next instruction vaddr.
pub fn xa_enc_jcc_raw(cc: Val, lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    xa_enc_jcc_dst(cc, lbl, xa_lookup_label(lbl, lbls), vaddr, acc)
}

/// Encode a 32-bit zero-extending mov r32, r32 (REX 0x89 ModRM).
pub fn xa_enc_movrr32_raw(dst: Val, src: Val, acc: Val) -> Val {
    let rex = xa_rex(0, xa_reg_hi(src), 0, xa_reg_hi(dst));
    let mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst));
    cons(xa_pk3(rex, 137, mrm), acc)
}

/// Emit a 32-bit XOR with only the REX bits needed to address extended registers.
pub fn xa_enc_xorrr32_raw(dst: Val, src: Val, acc: Val) -> Val {
    let r = xa_reg_hi(src);
    let b = xa_reg_hi(dst);
    let mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst));
    if ((r | b) == 0) {
        cons(xa_pk2(49, mrm), acc)
    } else {
        cons(xa_pk3(xa_rex(0, r, 0, b), 49, mrm), acc)
    }
}

/// Assert that a register number lies in 0..15 before emitting REX/ModRM bits.
pub fn xa_chk_reg16(r: Val, what: Val) -> Val {
    if ((r >= 0) && (r <= 15)) {
        r
    } else {
        panic!("{}", concat(what, ": register out of range 0..15: ", r.to_string()));
    }
}

/// 32-bit forms: the REX prefix (0x40|R<<2|B) is emitted only when an extension bit is needed
/// Encode 32-bit immediate rotate-right (optional REX.B 0xC1 /1 imm8) with range checks.
pub fn xa_enc_ror32_raw(dst: Val, cnt: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(dst, "ror-ri32");
    let mrm = xa_modrm(3, 1, xa_reg_lo(d));
    let c = xa_chk_shift(cnt);
    if (xa_reg_hi(d) == 1) {
        cons(xa_pk4(65, 193, mrm, c), acc)
    } else {
        cons(xa_pk3(193, mrm, c), acc)
    }
}

/// Encode 32-bit byte-swap (optional REX.B 0x0F 0xC8+rd) for big-endian/hash conversions.
pub fn xa_enc_bswap32_raw(dst: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(dst, "bswap32");
    if (xa_reg_hi(d) == 1) {
        cons(xa_pk3(65, 15, al_wrap((200 + xa_reg_lo(d)))), acc)
    } else {
        cons(xa_pk2(15, al_wrap((200 + xa_reg_lo(d)))), acc)
    }
}

/// mov r32,[m] (opc 139) / mov [m],r32 (opc 137): REX only for r8-r15
pub fn xa_enc_memop32_raw(opc: Val, r: Val, base: Val, disp: Val, acc: Val) -> Val {
    let rr = xa_chk_reg16(r, "mov r32,[m]");
    let bb = xa_chk_reg16(base, "mov r32,[m]");
    if ((xa_reg_hi(rr) == 0) && (xa_reg_hi(bb) == 0)) {
        xa_enc_memop32_nr(opc, rr, bb, disp, acc)
    } else {
        xa_enc_memop_raw(0, opc, rr, bb, disp, acc)
    }
}

/// Encode 32-bit memory load/store without a REX prefix when both registers are in rax..rdi.
pub fn xa_enc_memop32_nr(opc: Val, r: Val, base: Val, disp: Val, acc: Val) -> Val {
    let rl = xa_reg_lo(r);
    let bl = xa_reg_lo(base);
    let hassib = (bl == 4);
    if ((disp == 0) && (!(bl == 5))) {
        if al_truthy(hassib) {
            cons(xa_pk3(opc, xa_modrm(0, rl, bl), 36), acc)
        } else {
            cons(xa_pk2(opc, xa_modrm(0, rl, bl)), acc)
        }
    } else if al_truthy(xa_i8_fits(disp)) {
        if al_truthy(hassib) {
            cons(xa_pk4(opc, xa_modrm(1, rl, bl), 36, disp), acc)
        } else {
            cons(xa_pk3(opc, xa_modrm(1, rl, bl), disp), acc)
        }
    } else {
        let d32 = xa_chk_i32(disp, "mem32");
        if al_truthy(hassib) {
            cons(xa_pk1_u32(36, d32), cons(xa_pk2(opc, xa_modrm(2, rl, bl)), acc))
        } else {
            cons(xa_pk2_u32(opc, xa_modrm(2, rl, bl), d32), acc)
        }
    }
}

/// Validate that a 32-bit rotate immediate lies in 0..31 before encoding.
pub fn xa_chk_shift(n: Val) -> Val {
    if ((n >= 0) && (n <= 31)) {
        n
    } else {
        panic!("{}", concat("ror-ri32: rotate count out of range 0..31: ", n.to_string()));
    }
}

/// Encode 64-bit variable shift by cl (REX.W 0xD3 /ext).
pub fn xa_enc_shiftcl_raw(ext: Val, dst: Val, acc: Val) -> Val {
    let rex = xa_rex(1, 0, 0, xa_reg_hi(dst));
    let mrm = xa_modrm(3, ext, xa_reg_lo(dst));
    cons(xa_pk3(rex, 211, mrm), acc)
}

/// Encode 64-bit push (0x50+rd) or pop (0x58+rd), prepending REX.B (0x41) for r8..r15.
pub fn xa_enc_pushpop_raw(baseop: Val, r: Val, acc: Val) -> Val {
    let opb = al_wrap((baseop + xa_reg_lo(r)));
    if (xa_reg_hi(r) == 1) {
        cons(xa_pk2(65, opb), acc)
    } else {
        cons(xa_pk1(opb), acc)
    }
}

/// Encode push immediate using 2-byte sign-extended 0x6A for i8 or 5-byte 0x68 for i32.
pub fn xa_enc_pushi_raw(imm: Val, acc: Val) -> Val {
    if al_truthy(xa_i8_fits(imm)) {
        cons(xa_pk2(106, imm), acc)
    } else {
        cons(xa_pk1_u32(104, xa_chk_i32(imm, "push-i")), acc)
    }
}

/// Encode indirect register call (0xFF /2) or jmp (0xFF /4) with optional REX.B for r8..r15.
pub fn xa_enc_regff_raw(ext: Val, r: Val, acc: Val) -> Val {
    let mrm = xa_modrm(3, ext, xa_reg_lo(r));
    if (xa_reg_hi(r) == 1) {
        cons(xa_pk3(65, 255, mrm), acc)
    } else {
        cons(xa_pk2(255, mrm), acc)
    }
}

/// Encode 64-bit conditional move (REX.W 0x0F 0x40+cc ModRM).
pub fn xa_enc_cmovcc_raw(cc: Val, dst: Val, src: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src));
    let opc2 = (64 + xa_cc_code(cc));
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src));
    cons(xa_pk4(rex, 15, opc2, mrm), acc)
}

/// Encode 3-operand 64-bit imul r64, r64, imm using 0x6B (i8) or 0x69 (i32).
pub fn xa_enc_imulrri_raw(dst: Val, src: Val, imm: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src));
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src));
    if al_truthy(xa_i8_fits(imm)) {
        cons(xa_pk4(rex, 107, mrm, imm), acc)
    } else {
        cons(xa_pk3_u32(rex, 105, mrm, xa_chk_i32(imm, "imul-rri")), acc)
    }
}

/// Encode 64-bit bit-scan-forward (REX.W 0x0F 0xBC ModRM) for trailing-zero counts.
pub fn xa_enc_bsf_raw(dst: Val, src: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src));
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src));
    cons(xa_pk4(rex, 15, 188, mrm), acc)
}

/// Encode 64-bit bit-scan-reverse (REX.W 0x0F 0xBD ModRM) for highest-set-bit/CLZ.
pub fn xa_enc_bsr_raw(dst: Val, src: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src));
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src));
    cons(xa_pk4(rex, 15, 189, mrm), acc)
}

/// Encode prefixed REX.W 0x0F XMM/GPR transfer or conversion ops (movq, cvtsi2sd).
pub fn xa_enc_pfx_rexw_xr_raw(pfx: Val, opc2: Val, xmm: Val, gpr: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(xmm), 0, xa_reg_hi(gpr));
    let mrm = xa_modrm(3, xa_reg_lo(xmm), xa_reg_lo(gpr));
    cons(xa_pk5(pfx, rex, 15, opc2, mrm), acc)
}

/// Encode prefixed 0x0F XMM memory load/store (movsd/movss/movupd/movdqu) with optional REX.
pub fn xa_enc_pfx_xmem_raw(pfx: Val, opc2: Val, xmm: Val, base: Val, disp: Val, acc: Val) -> Val {
    let x = xa_chk_reg16(xmm, "pfx-xmem");
    let b = xa_chk_reg16(base, "pfx-xmem");
    let xhi = xa_reg_hi(x);
    let bhi = xa_reg_hi(b);
    let xlo = xa_reg_lo(x);
    let blo = xa_reg_lo(b);
    let a1 = if ((xhi == 1) || (bhi == 1)) {
        cons(xa_pk4(pfx, xa_rex(0, xhi, 0, bhi), 15, opc2), acc)
    } else {
        cons(xa_pk3(pfx, 15, opc2), acc)
    };
    xa_enc_mem_tail_raw(xlo, blo, disp, a1)
}

/// Encode unaligned 128-bit XMM load (0xF3 [REX] 0x0F 0x6F [base+disp]).
pub fn xa_enc_movdquxm_raw(xmm: Val, base: Val, disp: Val, acc: Val) -> Val {
    xa_enc_pfx_xmem_raw(243, 111, xmm, base, disp, acc)
}

/// Encode prefixed 0x0F XMM-to-XMM SSE2 ops (arithmetic, compare, unpack, move) with optional REX.
pub fn xa_enc_xx_raw(pfx: Val, opc2: Val, xdst: Val, xsrc: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(xdst, "xx");
    let s = xa_chk_reg16(xsrc, "xx");
    let dhi = xa_reg_hi(d);
    let shi = xa_reg_hi(s);
    let mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s));
    if ((dhi == 1) || (shi == 1)) {
        cons(xa_pk5(pfx, xa_rex(0, dhi, 0, shi), 15, opc2, mrm), acc)
    } else {
        cons(xa_pk4(pfx, 15, opc2, mrm), acc)
    }
}

/// Validate an unsigned 8-bit immediate (0..255) for SSE/SSSE3 immediate instructions.
pub fn xa_chk_u8(n: Val, what: Val) -> Val {
    if (numberp(n) && (n >= 0) && (n <= 255)) {
        n
    } else {
        panic!("{}", concat("Invalid u8 immediate in ", what, ": ", n.to_string()));
    }
}

/// Encode prefixed 0x0F XMM-to-XMM immediate ops (e.g. pshufd: 0x66 [REX] 0x0F opc2 ModRM imm8).
pub fn xa_enc_xxi_raw(pfx: Val, opc2: Val, xdst: Val, xsrc: Val, imm8: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(xdst, "xxi");
    let s = xa_chk_reg16(xsrc, "xxi");
    let ib = xa_chk_u8(imm8, "xxi");
    let dhi = xa_reg_hi(d);
    let shi = xa_reg_hi(s);
    let mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s));
    if ((dhi == 1) || (shi == 1)) {
        cons(xa_pk6(pfx, xa_rex(0, dhi, 0, shi), 15, opc2, mrm, ib), acc)
    } else {
        cons(xa_pk5(pfx, 15, opc2, mrm, ib), acc)
    }
}

/// Encode prefixed 3-byte 0x0F 0x38 XMM-to-XMM ops (e.g. pshufb: 0x66 [REX] 0x0F 0x38 opc3 ModRM).
pub fn xa_enc_pfx_0f38_xx_raw(pfx: Val, opc3: Val, xdst: Val, xsrc: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(xdst, "pfx-0f38");
    let s = xa_chk_reg16(xsrc, "pfx-0f38");
    let dhi = xa_reg_hi(d);
    let shi = xa_reg_hi(s);
    let mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s));
    if ((dhi == 1) || (shi == 1)) {
        cons(xa_pk6(pfx, xa_rex(0, dhi, 0, shi), 15, 56, opc3, mrm), acc)
    } else {
        cons(xa_pk5(pfx, 15, 56, opc3, mrm), acc)
    }
}

/// Encode prefixed 3-byte 0x0F 0x3A XMM-to-XMM immediate ops (e.g. palignr: 0x66 [REX] 0x0F 0x3A opc3 ModRM imm8).
pub fn xa_enc_pfx_0f3a_xxi_raw(pfx: Val, opc3: Val, xdst: Val, xsrc: Val, imm8: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(xdst, "pfx-0f3a");
    let s = xa_chk_reg16(xsrc, "pfx-0f3a");
    let ib = xa_chk_u8(imm8, "pfx-0f3a");
    let dhi = xa_reg_hi(d);
    let shi = xa_reg_hi(s);
    let mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s));
    if ((dhi == 1) || (shi == 1)) {
        cons(xa_pk1(ib), cons(xa_pk6(pfx, xa_rex(0, dhi, 0, shi), 15, 58, opc3, mrm), acc))
    } else {
        cons(xa_pk6(pfx, 15, 58, opc3, mrm, ib), acc)
    }
}

/// Encode unprefixed 3-byte 0x0F 0x38 XMM-to-XMM SHA-NI ops ([REX] 0x0F 0x38 opc3 ModRM: sha256rnds2/msg1/msg2).
pub fn xa_enc_0f38_xx_raw(opc3: Val, xdst: Val, xsrc: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(xdst, "0f38-xx");
    let s = xa_chk_reg16(xsrc, "0f38-xx");
    let dhi = xa_reg_hi(d);
    let shi = xa_reg_hi(s);
    let mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s));
    if ((dhi == 1) || (shi == 1)) {
        cons(xa_pk5(xa_rex(0, dhi, 0, shi), 15, 56, opc3, mrm), acc)
    } else {
        cons(xa_pk4(15, 56, opc3, mrm), acc)
    }
}

/// Encode unprefixed 2-byte 0x0F XMM-to-XMM packed-single SSE ops ([REX] 0x0F opc2 ModRM: addps/mulps).
pub fn xa_enc_0f_xx_raw(opc2: Val, xdst: Val, xsrc: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(xdst, "0f-xx");
    let s = xa_chk_reg16(xsrc, "0f-xx");
    let dhi = xa_reg_hi(d);
    let shi = xa_reg_hi(s);
    let mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s));
    if ((dhi == 1) || (shi == 1)) {
        cons(xa_pk4(xa_rex(0, dhi, 0, shi), 15, opc2, mrm), acc)
    } else {
        cons(xa_pk3(15, opc2, mrm), acc)
    }
}

/// Encode scalar f64 movsd memory load or store with 0xF2 prefix.
pub fn xa_enc_movsdmem_raw(opc2: Val, xmm: Val, base: Val, disp: Val, acc: Val) -> Val {
    xa_enc_pfx_xmem_raw(242, opc2, xmm, base, disp, acc)
}

/// Encode SSE2 pmovmskb r32, xmm (0x66 [REX] 0x0F 0xD7) extracting 16 byte sign bits.
pub fn xa_enc_pmovmskb_raw(gpr: Val, xsrc: Val, acc: Val) -> Val {
    let ghi = xa_reg_hi(gpr);
    let xhi = xa_reg_hi(xsrc);
    let mrm = xa_modrm(3, xa_reg_lo(gpr), xa_reg_lo(xsrc));
    if ((ghi == 1) || (xhi == 1)) {
        cons(xa_pk5(102, xa_rex(0, ghi, 0, xhi), 15, 215, mrm), acc)
    } else {
        cons(xa_pk4(102, 15, 215, mrm), acc)
    }
}

/// Encode truncating f64-to-i64 conversion (0xF2 REX.W 0x0F 0x2C ModRM).
pub fn xa_enc_cvttsd2si_raw(gpr: Val, xmm: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(gpr), 0, xa_reg_hi(xmm));
    let mrm = xa_modrm(3, xa_reg_lo(gpr), xa_reg_lo(xmm));
    cons(xa_pk5(242, rex, 15, 44, mrm), acc)
}

/// Compose 3-byte VEX byte 1 (~R<<7 | ~X=1<<6 | ~B<<5 | mmmmm) with no SIB index extension.
pub fn xa_vex_b1(r: Val, b: Val, m5: Val) -> Val {
    ((al_wrap((al_wrap((1 - r)) << 7)) | 64) | (al_wrap((al_wrap((1 - b)) << 5)) | m5))
}

/// Compose 3-byte VEX byte 2 (W<<7 | ~vvvv<<3 | L<<2 | pp) for AVX/AVX2/FMA.
pub fn xa_vex_b2_pp(w: Val, vreg: Val, l: Val, pp: Val) -> Val {
    (al_wrap((w << 7)) | (al_wrap((al_wrap((15 - (vreg & 15))) << 3)) | (al_wrap((l << 2)) | pp)))
}

/// Compose 3-byte VEX byte 2 with fixed pp=0x66 (1) for double-precision AVX/FMA ops.
pub fn xa_vex_b2(w: Val, vreg: Val) -> Val {
    xa_vex_b2_pp(w, vreg, 1, 1)
}

/// Encode a 3-operand VEX register instruction with the selected vector length.
pub fn xa_enc_vex_rrr_pp_raw(m5: Val, pp: Val, w: Val, l: Val, opc: Val, dst: Val, src1: Val, src2: Val, acc: Val) -> Val {
    let b1 = xa_vex_b1(xa_reg_hi(dst), xa_reg_hi(src2), m5);
    let b2 = xa_vex_b2_pp(w, src1, l, pp);
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src2));
    cons(xa_pk5(196, b1, b2, opc, mrm), acc)
}

/// Encode a 3-operand 256-bit VEX register-register instruction (0xC4 b1 b2 opc ModRM).
pub fn xa_enc_vex_yyy_pp_raw(m5: Val, pp: Val, w: Val, opc: Val, ydst: Val, ysrc1: Val, ysrc2: Val, acc: Val) -> Val {
    xa_enc_vex_rrr_pp_raw(m5, pp, w, 1, opc, ydst, ysrc1, ysrc2, acc)
}

/// Encode a 3-operand 256-bit VEX instruction with mandatory 0x66 prefix (pp=1).
pub fn xa_enc_vex_yyy_raw(m5: Val, w: Val, opc: Val, ydst: Val, ysrc1: Val, ysrc2: Val, acc: Val) -> Val {
    xa_enc_vex_yyy_pp_raw(m5, 1, w, opc, ydst, ysrc1, ysrc2, acc)
}

/// Encode a 256-bit VEX YMM memory load/store/broadcast with base+disp tail.
pub fn xa_enc_vex_ymem_pp_raw(m5: Val, pp: Val, opc: Val, yreg: Val, base: Val, disp: Val, acc: Val) -> Val {
    let b1 = xa_vex_b1(xa_reg_hi(yreg), xa_reg_hi(base), m5);
    let b2 = xa_vex_b2_pp(0, 0, 1, pp);
    let a1 = cons(xa_pk4(196, b1, b2, opc), acc);
    xa_enc_mem_tail_raw(xa_reg_lo(yreg), xa_reg_lo(base), disp, a1)
}

/// Encode a 256-bit VEX YMM memory op with mandatory 0x66 prefix (pp=1).
pub fn xa_enc_vex_ymem_raw(m5: Val, opc: Val, yreg: Val, base: Val, disp: Val, acc: Val) -> Val {
    xa_enc_vex_ymem_pp_raw(m5, 1, opc, yreg, base, disp, acc)
}

/// Encode a 2-operand 256-bit VEX register-register op (vpmovmskb, vpbroadcastb) with vvvv=0.
pub fn xa_enc_vex_yy_pp_raw(m5: Val, pp: Val, opc: Val, dst: Val, src: Val, acc: Val) -> Val {
    let b1 = xa_vex_b1(xa_reg_hi(dst), xa_reg_hi(src), m5);
    let b2 = xa_vex_b2_pp(0, 0, 1, pp);
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src));
    cons(xa_pk5(196, b1, b2, opc, mrm), acc)
}

/// Encode AVX vextractf128 xmm, ymm, imm8 (3-byte VEX map 0F3A, opcode 0x19).
pub fn xa_enc_vextractf128_raw(xdst: Val, ysrc: Val, imm8: Val, acc: Val) -> Val {
    let b1 = xa_vex_b1(xa_reg_hi(ysrc), xa_reg_hi(xdst), 3);
    let b2 = xa_vex_b2(0, 0);
    let mrm = xa_modrm(3, xa_reg_lo(ysrc), xa_reg_lo(xdst));
    cons(xa_pk6(196, b1, b2, 25, mrm, (imm8 & 255)), acc)
}

/// Encode a register-register ALU/compare/test operation using its opcode and the shared REX.W register fields.
pub fn xa_enc_alurr_raw(ins: Val, op: Val, acc: Val) -> Val {
    let operands = tail(ins);
    cons(xa_enc_rr_word(xa_alu_rr_opcode(op), head(operands), head(tail(operands))), acc)
}

/// Encodes a 7-byte REX.W RIP-relative instruction (`lea`/`mov` from `vaddr+7`) using a pre-resolved target address.
pub fn xa_enc_ripop_dst(opc: Val, r: Val, lbl: Val, dst: Val, vaddr: Val, acc: Val) -> Val {
    let rex = xa_rex_w1(xa_reg_hi(r), 0);
    let mrm = xa_modrm(0, xa_reg_lo(r), 5);
    let nxt = al_wrap((vaddr + 7));
    let rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl);
    cons(
        (504403158265495552 | (rex | (al_wrap((opc << 8)) | (al_wrap((mrm << 16)) | al_wrap(((rel & 4294967295) << 24)))))),
        acc
    )
}

/// Encode a 7-byte RIP-relative 64-bit lea/load/store (REX.W opc ModRM(0,r,5) rel32).
pub fn xa_enc_ripop_raw(opc: Val, r: Val, lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    xa_enc_ripop_dst(opc, r, lbl, xa_lookup_label(lbl, lbls), vaddr, acc)
}

/// Encode 64-bit immediate load using shortest form: 32-bit zero-ext, sign-ext i32, or 10-byte movabs.
pub fn xa_enc_movri_raw(dst: Val, imm: Val, acc: Val) -> Val {
    let hi = xa_reg_hi(dst);
    let dlo = xa_reg_lo(dst);
    if al_truthy(xa_u32_fits(imm)) {
        xa_enc_movri_u32(hi, dlo, imm, acc)
    } else {
        let rex = xa_rex(1, 0, 0, hi);
        if al_truthy(xa_i32_fits(imm)) {
            cons(xa_pk3_u32(rex, 199, xa_modrm(3, 0, dlo), imm), acc)
        } else {
            let opb = (184 + dlo);
            let a1 = cons(xa_pk2(rex, opb), acc);
            xa_push_u64_raw(imm, a1)
        }
    }
}

/// Encode 32-bit xor r32, r32 zero-idiom helper (currently unused by movri-raw to keep sizing simple).
pub fn xa_enc_movri_zero(hi: Val, dlo: Val, acc: Val) -> Val {
    let mrm = xa_modrm(3, dlo, dlo);
    if (hi == 1) {
        cons(xa_pk3(69, 49, mrm), acc)
    } else {
        cons(xa_pk2(49, mrm), acc)
    }
}

/// Encode 5/6-byte mov r32, imm32 which implicitly zero-extends to the full 64-bit GPR.
pub fn xa_enc_movri_u32(hi: Val, dlo: Val, imm: Val, acc: Val) -> Val {
    let opb = (184 + dlo);
    if (hi == 1) {
        cons(xa_pk2_u32(65, opb, imm), acc)
    } else {
        cons(xa_pk1_u32(opb, imm), acc)
    }
}

/// Encode base+disp memory load/store/lea with REX and automatic rsp/r12 SIB and rbp/r13 disp8 handling.
pub fn xa_enc_memop_raw(w: Val, opc: Val, r: Val, base: Val, disp: Val, acc: Val) -> Val {
    let rex = xa_rex(w, xa_reg_hi(r), 0, xa_reg_hi(base));
    let rl = xa_reg_lo(r);
    let bl = xa_reg_lo(base);
    let hassib = (bl == 4);
    if ((disp == 0) && (!(bl == 5))) {
        xa_enc_mem0_raw(rex, opc, xa_modrm(0, rl, bl), hassib, acc)
    } else if al_truthy(xa_i8_fits(disp)) {
        xa_enc_mem8_raw(rex, opc, xa_modrm(1, rl, bl), hassib, disp, acc)
    } else {
        xa_enc_mem32_raw(rex, opc, xa_modrm(2, rl, bl), hassib, disp, acc)
    }
}

/// Emit mod=00 memory encoding bytes with optional 0x24 SIB byte when base is rsp/r12.
pub fn xa_enc_mem0_raw(rex: Val, opc: Val, mrm: Val, hassib: Val, acc: Val) -> Val {
    if al_truthy(hassib) {
        cons(xa_pk4(rex, opc, mrm, 36), acc)
    } else {
        cons(xa_pk3(rex, opc, mrm), acc)
    }
}

/// Emit mod=01 disp8 memory encoding bytes with optional 0x24 SIB byte.
pub fn xa_enc_mem8_raw(rex: Val, opc: Val, mrm: Val, hassib: Val, disp: Val, acc: Val) -> Val {
    if al_truthy(hassib) {
        cons(xa_pk5(rex, opc, mrm, 36, disp), acc)
    } else {
        cons(xa_pk4(rex, opc, mrm, disp), acc)
    }
}

/// Emit mod=10 disp32 memory encoding bytes with optional 0x24 SIB byte.
pub fn xa_enc_mem32_raw(rex: Val, opc: Val, mrm: Val, hassib: Val, disp: Val, acc: Val) -> Val {
    let d32 = xa_chk_i32(disp, "mem32");
    if al_truthy(hassib) {
        cons(xa_pk1_u32(36, d32), cons(xa_pk3(rex, opc, mrm), acc))
    } else {
        cons(xa_pk3_u32(rex, opc, mrm, d32), acc)
    }
}

/// Encode 64-bit population count (0xF3 REX.W 0x0F 0xB8 ModRM).
pub fn xa_enc_popcnt_raw(dst: Val, src: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src));
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src));
    cons(xa_pk5(243, rex, 15, 184, mrm), acc)
}

/// Encode 9-byte GS-segment TLS load/store (0x65 REX.W opc ModRM(0,r,4) SIB(0x25) disp32).
pub fn xa_enc_gsop_raw(opc: Val, r: Val, off: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(r), 0, 0);
    let mrm = xa_modrm(0, xa_reg_lo(r), 4);
    let a1 = cons(xa_pk5(101, rex, opc, mrm, 37), acc);
    cons(xa_pk_u32(xa_chk_i32(off, "gs-offset")), a1)
}

/// Emit mod=00 ModRM(+SIB) tail bytes after a multi-byte prefix/opcode.
pub fn xa_enc_mem_tail0_raw(rl: Val, bl: Val, hassib: Val, acc: Val) -> Val {
    let mrm = xa_modrm(0, rl, bl);
    if al_truthy(hassib) {
        cons(xa_pk2(mrm, 36), acc)
    } else {
        cons(xa_pk1(mrm), acc)
    }
}

/// Emit mod=01 ModRM(+SIB)+disp8 tail bytes after a multi-byte prefix/opcode.
pub fn xa_enc_mem_tail8_raw(rl: Val, bl: Val, hassib: Val, disp: Val, acc: Val) -> Val {
    let mrm = xa_modrm(1, rl, bl);
    if al_truthy(hassib) {
        cons(xa_pk3(mrm, 36, disp), acc)
    } else {
        cons(xa_pk2(mrm, disp), acc)
    }
}

/// Emit mod=10 ModRM(+SIB)+disp32 tail bytes after a multi-byte prefix/opcode.
pub fn xa_enc_mem_tail32_raw(rl: Val, bl: Val, hassib: Val, disp: Val, acc: Val) -> Val {
    let d32 = xa_chk_i32(disp, "mem-tail32");
    let mrm = xa_modrm(2, rl, bl);
    if al_truthy(hassib) {
        cons(xa_pk2_u32(mrm, 36, d32), acc)
    } else {
        cons(xa_pk1_u32(mrm, d32), acc)
    }
}

/// Emit ModRM + optional rsp/r12 SIB + disp0/8/32 tail for SSE, VEX, LOCK, and 16-bit memory ops.
pub fn xa_enc_mem_tail_raw(rl: Val, bl: Val, disp: Val, acc: Val) -> Val {
    let hassib = (bl == 4);
    if ((disp == 0) && (!(bl == 5))) {
        xa_enc_mem_tail0_raw(rl, bl, hassib, acc)
    } else if al_truthy(xa_i8_fits(disp)) {
        xa_enc_mem_tail8_raw(rl, bl, hassib, disp, acc)
    } else {
        xa_enc_mem_tail32_raw(rl, bl, hassib, disp, acc)
    }
}

/// Encode 64-bit LOCK 0x0F atomic memory ops (lock xadd 0xC1, lock cmpxchg 0xB1).
pub fn xa_enc_lock0f_raw(opc2: Val, r: Val, base: Val, disp: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(base));
    let rl = xa_reg_lo(r);
    let bl = xa_reg_lo(base);
    let a1 = cons(xa_pk4(240, rex, 15, opc2), acc);
    xa_enc_mem_tail_raw(rl, bl, disp, a1)
}

/// Encode 64-bit LOCK XCHG [base+disp], r64 (0xF0 REX.W 0x87 + memory tail).
pub fn xa_enc_lockxchg_raw(r: Val, base: Val, disp: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(base));
    let rl = xa_reg_lo(r);
    let bl = xa_reg_lo(base);
    let a1 = cons(xa_pk3(240, rex, 135), acc);
    xa_enc_mem_tail_raw(rl, bl, disp, a1)
}

/// Encode 64-bit zero-extending byte memory load (REX.W 0x0F 0xB6 [base+disp]).
pub fn xa_enc_movzx_mem_raw(r: Val, base: Val, disp: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(base));
    let rl = xa_reg_lo(r);
    let bl = xa_reg_lo(base);
    let hassib = (bl == 4);
    if ((disp == 0) && (!(bl == 5))) {
        xa_enc_mz0_raw(rex, xa_modrm(0, rl, bl), hassib, acc)
    } else if al_truthy(xa_i8_fits(disp)) {
        xa_enc_mz8_raw(rex, xa_modrm(1, rl, bl), hassib, disp, acc)
    } else {
        xa_enc_mz32_raw(rex, xa_modrm(2, rl, bl), hassib, disp, acc)
    }
}

/// Emit mod=00 encoding for movzx r64, byte ptr [base] with optional rsp/r12 SIB.
pub fn xa_enc_mz0_raw(rex: Val, mrm: Val, hassib: Val, acc: Val) -> Val {
    if al_truthy(hassib) {
        cons(xa_pk5(rex, 15, 182, mrm, 36), acc)
    } else {
        cons(xa_pk4(rex, 15, 182, mrm), acc)
    }
}

/// Emit mod=01 disp8 encoding for movzx r64, byte ptr [base+disp8] with optional SIB.
pub fn xa_enc_mz8_raw(rex: Val, mrm: Val, hassib: Val, disp: Val, acc: Val) -> Val {
    if al_truthy(hassib) {
        cons(xa_pk3(mrm, 36, disp), cons(xa_pk3(rex, 15, 182), acc))
    } else {
        cons(xa_pk5(rex, 15, 182, mrm, disp), acc)
    }
}

/// Emit mod=10 disp32 encoding for movzx r64, byte ptr [base+disp32] with optional SIB.
pub fn xa_enc_mz32_raw(rex: Val, mrm: Val, hassib: Val, disp: Val, acc: Val) -> Val {
    let d32 = xa_chk_i32(disp, "mz32");
    let a1 = cons(xa_pk3(rex, 15, 182), acc);
    if al_truthy(hassib) {
        cons(xa_pk2_u32(mrm, 36, d32), a1)
    } else {
        cons(xa_pk1_u32(mrm, d32), a1)
    }
}

/// Encode indexed byte load movzx r64, byte ptr [base + idx + disp], rejecting rsp as SIB index.
pub fn xa_enc_movzx_idx_disp_raw(r: Val, base: Val, idx: Val, disp: Val, acc: Val) -> Val {
    if (idx == 4) {
        panic!("{}", "x86-64 SIB index cannot be rsp (reg 4)");
    } else {
        let rex = xa_rex(1, xa_reg_hi(r), xa_reg_hi(idx), xa_reg_hi(base));
        let rl = xa_reg_lo(r);
        let bl = xa_reg_lo(base);
        let il = xa_reg_lo(idx);
        let sib = ((il * 8) + bl);
        if ((disp == 0) && (!(bl == 5))) {
            cons(xa_pk5(rex, 15, 182, xa_modrm(0, rl, 4), sib), acc)
        } else if al_truthy(xa_i8_fits(disp)) {
            cons(xa_pk3(xa_modrm(1, rl, 4), sib, disp), cons(xa_pk3(rex, 15, 182), acc))
        } else {
            let d32 = xa_chk_i32(disp, "mz-idx32");
            cons(xa_pk_u32(d32), cons(xa_pk5(rex, 15, 182, xa_modrm(2, rl, 4), sib), acc))
        }
    }
}

/// Encode zero-displacement indexed byte load movzx r64, byte ptr [base + idx].
pub fn xa_enc_movzx_idx_raw(r: Val, base: Val, idx: Val, acc: Val) -> Val {
    xa_enc_movzx_idx_disp_raw(r, base, idx, 0, acc)
}

/// Encode scaled SIB indexed load/store/lea [base + idx*(1<<sc) + disp], validating index != rsp and scale 0..3.
pub fn xa_enc_idxop_disp_raw(w: Val, opc: Val, r: Val, base: Val, idx: Val, sc: Val, disp: Val, acc: Val) -> Val {
    if (idx == 4) {
        panic!("{}", "x86-64 SIB index cannot be rsp (reg 4)");
    } else {
        let _sc = if ((sc >= 0) && (sc <= 3)) {
            sc
        } else {
            panic!("{}", concat("Invalid SIB scale log2: ", sc.to_string()))
        };
        let rex = xa_rex(w, xa_reg_hi(r), xa_reg_hi(idx), xa_reg_hi(base));
        let rl = xa_reg_lo(r);
        let bl = xa_reg_lo(base);
        let il = xa_reg_lo(idx);
        let sib = (((_sc * 64) + (il * 8)) + bl);
        if ((disp == 0) && (!(bl == 5))) {
            cons(xa_pk4(rex, opc, xa_modrm(0, rl, 4), sib), acc)
        } else if al_truthy(xa_i8_fits(disp)) {
            cons(xa_pk5(rex, opc, xa_modrm(1, rl, 4), sib, disp), acc)
        } else {
            let d32 = xa_chk_i32(disp, "idxop-disp32");
            cons(xa_pk_u32(d32), cons(xa_pk4(rex, opc, xa_modrm(2, rl, 4), sib), acc))
        }
    }
}

/// Encode zero-displacement scaled SIB indexed load/store/lea.
pub fn xa_enc_idxop_raw(w: Val, opc: Val, r: Val, base: Val, idx: Val, sc: Val, acc: Val) -> Val {
    xa_enc_idxop_disp_raw(w, opc, r, base, idx, sc, 0, acc)
}

/// Encode byte conditional set (0x0F 0x90+cc r8), inserting REX=0x40 for spl/bpl/sil/dil and 0x41 for r8b..r15b.
pub fn xa_enc_setcc_raw(cc: Val, dst: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(dst, "setcc");
    let opc2 = al_wrap((144 + xa_cc_code(cc)));
    let mrm = xa_modrm(3, 0, xa_reg_lo(d));
    if (d <= 3) {
        cons(xa_pk3(15, opc2, mrm), acc)
    } else if (d <= 7) {
        cons(xa_pk4(64, 15, opc2, mrm), acc)
    } else {
        cons(xa_pk4(65, 15, opc2, mrm), acc)
    }
}

/// Encode in-place byte-to-64-bit zero-extension movzx r32, r8 with proper REX for regs 4..15.
pub fn xa_enc_movzx_rb_raw(dst: Val, acc: Val) -> Val {
    let d = xa_chk_reg16(dst, "movzx-rb");
    let dl = xa_reg_lo(d);
    let mrm = xa_modrm(3, dl, dl);
    if (d <= 3) {
        cons(xa_pk3(15, 182, mrm), acc)
    } else if (d <= 7) {
        cons(xa_pk4(64, 15, 182, mrm), acc)
    } else {
        cons(xa_pk4(69, 15, 182, mrm), acc)
    }
}

/// Encode sign-extended 32-bit immediate store to 64-bit memory (REX.W 0xC7 /0 [base+disp], imm32).
pub fn xa_enc_mov_mi64_raw(base: Val, disp: Val, imm: Val, acc: Val) -> Val {
    let b = xa_chk_reg16(base, "mov-mi64");
    let i32 = xa_chk_i32(imm, "mov-mi64");
    let rex = xa_rex(1, 0, 0, xa_reg_hi(b));
    let __th_1 = acc;
    let __th_2 = cons(xa_pk2(rex, 199), __th_1);
    let __th_3 = xa_enc_mem_tail_raw(0, xa_reg_lo(b), disp, __th_2);
    cons(xa_pk_u32(i32), __th_3)
}

/// Encode sign-extending 16-bit memory load (REX.W 0x0F 0xBF [base+disp]).
pub fn xa_enc_movsx_rm16_raw(rd: Val, base: Val, disp: Val, acc: Val) -> Val {
    let r = xa_chk_reg16(rd, "movsx-rm16");
    let b = xa_chk_reg16(base, "movsx-rm16");
    let rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(b));
    let a1 = cons(xa_pk3(rex, 15, 191), acc);
    xa_enc_mem_tail_raw(xa_reg_lo(r), xa_reg_lo(b), disp, a1)
}

/// Encode 16-bit register store to memory (0x66 [REX] 0x89 [base+disp], r16).
pub fn xa_enc_mov_mr16_raw(base: Val, disp: Val, rs: Val, acc: Val) -> Val {
    let b = xa_chk_reg16(base, "mov-mr16");
    let r = xa_chk_reg16(rs, "mov-mr16");
    let rhi = xa_reg_hi(r);
    let bhi = xa_reg_hi(b);
    let a1 = if ((rhi == 1) || (bhi == 1)) {
        cons(xa_pk3(102, xa_rex(0, rhi, 0, bhi), 137), acc)
    } else {
        cons(xa_pk2(102, 137), acc)
    };
    xa_enc_mem_tail_raw(xa_reg_lo(r), xa_reg_lo(b), disp, a1)
}

/// Encode 8/16/32-to-64-bit sign-extending register move (0x0F 0xBE / 0x0F 0xBF / 0x63).
pub fn xa_enc_movsx_rr_raw(wty: Val, rd: Val, rs: Val, acc: Val) -> Val {
    let r = xa_chk_reg16(rd, "movsx-rr");
    let s = xa_chk_reg16(rs, "movsx-rr");
    let rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(s));
    let mrm = xa_modrm(3, xa_reg_lo(r), xa_reg_lo(s));
    match wty {
        32 => {
            cons(xa_pk3(rex, 99, mrm), acc)
        }
        16 => {
            cons(xa_pk4(rex, 15, 191, mrm), acc)
        }
        8 => {
            cons(xa_pk4(rex, 15, 190, mrm), acc)
        }
        _ => {
            panic!("{}", concat("movsx-rr: invalid width: ", wty.to_string()));
        }
    }
}

/// Encode 13-byte GS-segment 64-bit immediate store (0x65 0x48 0xC7 0x04 0x25 off32 imm32).
pub fn xa_enc_mov_gsi64_raw(off: Val, imm: Val, acc: Val) -> Val {
    let o32 = xa_chk_i32(off, "mov-gsi64-off");
    let i32 = xa_chk_i32(imm, "mov-gsi64-imm");
    let __th_1 = acc;
    let __th_2 = cons(xa_pk5(101, 72, 199, 4, 37), __th_1);
    let __th_3 = cons(xa_pk_u32(o32), __th_2);
    cons(xa_pk_u32(i32), __th_3)
}

/// Encode 2-operand 64-bit signed multiply (REX.W 0x0F 0xAF ModRM).
pub fn xa_enc_imulrr_raw(dst: Val, src: Val, acc: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src));
    let mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src));
    cons(xa_pk4(rex, 15, 175, mrm), acc)
}

/// Encode 64-bit immediate shift (REX.W 0xC1 /ext imm8).
pub fn xa_enc_shiftr_raw(op: Val, dst: Val, cnt: Val, acc: Val) -> Val {
    let rex = xa_rex(1, 0, 0, xa_reg_hi(dst));
    let mrm = xa_modrm(3, xa_shift_ext(op), xa_reg_lo(dst));
    cons(xa_pk4(rex, 193, mrm, cnt), acc)
}

/// Encode 64-bit 0xF7 unary/wide-mul/div ops (not, neg, mul, imul, div, idiv).
pub fn xa_enc_unary_raw(op: Val, dst: Val, acc: Val) -> Val {
    let rex = xa_rex(1, 0, 0, xa_reg_hi(dst));
    let mrm = xa_modrm(3, xa_unary_ext(op), xa_reg_lo(dst));
    cons(xa_pk3(rex, 247, mrm), acc)
}

/// Encode test r64, imm using compact 8-bit test for 0..127 or REX.W 0xF7 /0 imm32 otherwise.
pub fn xa_enc_testri_raw(dst: Val, imm: Val, acc: Val) -> Val {
    if ((imm >= 0) && (imm <= 127)) {
        xa_enc_testri8_raw(dst, imm, acc)
    } else {
        let rex = xa_rex(1, 0, 0, xa_reg_hi(dst));
        let mrm = xa_modrm(3, 0, xa_reg_lo(dst));
        cons(xa_pk3_u32(rex, 247, mrm, xa_chk_i32(imm, "test-ri")), acc)
    }
}

/// Encode compact 8-bit test r8, imm8 (0xA8 for al, 0xF6 /0 with REX for spl..r15b).
pub fn xa_enc_testri8_raw(dst: Val, imm: Val, acc: Val) -> Val {
    if (dst == 0) {
        cons(xa_pk2(168, imm), acc)
    } else if (dst <= 3) {
        cons(xa_pk3(246, xa_modrm(3, 0, dst), imm), acc)
    } else if (dst <= 7) {
        cons(xa_pk4(64, 246, xa_modrm(3, 0, dst), imm), acc)
    } else {
        cons(xa_pk4(65, 246, xa_modrm(3, 0, xa_reg_lo(dst)), imm), acc)
    }
}

/// Encode 64-bit ALU/cmp r64, imm using 0x83 (sign-extended i8) or 0x81 (i32).
pub fn xa_enc_aluri_raw(op: Val, dst: Val, imm: Val, acc: Val) -> Val {
    let rex = xa_rex(1, 0, 0, xa_reg_hi(dst));
    let mrm = xa_modrm(3, xa_alu_ri_ext(op), xa_reg_lo(dst));
    if al_truthy(xa_i8_fits(imm)) {
        cons(xa_pk4(rex, 131, mrm, imm), acc)
    } else {
        cons(xa_pk3_u32(rex, 129, mrm, xa_chk_i32(imm, "alu-ri")), acc)
    }
}

/// Assembler pass 1: walk an IR stream computing exact section size and recording label virtual addresses.
pub fn xa_pass1_loop(insts: Val, pos: Val, vbase: Val, tbl: Val) -> Val {
    if insts.is_none() {
        cons(pos, tbl)
    } else {
        let ins = head(insts);
        let rest = tail(insts);
        let op = head(ins);
        match op {
            0 => {
                xa_pass1_loop(rest, pos, vbase, xa_lbl_put(head(tail(ins)), al_wrap((vbase + pos)), tbl))
            }
            46 | 47 => {
                xa_pass1_loop(rest, al_wrap((pos + 8)), vbase, tbl)
            }
            48 => {
                xa_pass1_loop(rest, al_wrap((pos + head(tail(ins)).len())), vbase, tbl)
            }
            49 => {
                xa_pass1_loop(rest, al_wrap((pos + head(tail(ins)))), vbase, tbl)
            }
            50 => {
                xa_pass1_loop(rest, al_wrap((pos + xa_align8_pad(pos))), vbase, tbl)
            }
            _ => {
                xa_pass1_loop(rest, al_wrap((pos + xa_inst_size(ins, pos))), vbase, tbl)
            }
        }
    }
}

/// Use one chunk for common data words. The generic encoder handles arbitrary-precision integers.
pub fn xa_push_data_u64_raw(n: Val, acc: Val) -> Val {
    if al_eq(n, 0) {
        cons(-8, acc)
    } else if ((n >= -1152921504606846976) && (n <= 1152921504606846975)) {
        cons(bytes_u64(n), acc)
    } else {
        xa_push_u64_raw(n, acc)
    }
}

/// Assembler pass 2: encode IR at its resolved vaddr, using one byte chunk per data word.
pub fn xa_pass2_raw_loop(insts: Val, pos: Val, vbase: Val, lbls: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let rest = tail(insts);
        let op = head(ins);
        match op {
            0 => {
                xa_pass2_raw_loop(rest, pos, vbase, lbls, acc)
            }
            46 => {
                xa_pass2_raw_loop(rest, al_wrap((pos + 8)), vbase, lbls, xa_push_data_u64_raw(head(tail(ins)), acc))
            }
            47 => {
                xa_pass2_raw_loop(rest, al_wrap((pos + 8)), vbase, lbls, xa_push_data_u64_raw(xa_lookup_label(head(tail(ins)), lbls), acc))
            }
            48 => {
                let s = head(tail(ins));
                let n = s.len();
                xa_pass2_raw_loop(rest, al_wrap((pos + n)), vbase, lbls, (if (n == 0) { acc } else { cons(s, acc) }))
            }
            49 => {
                let n = head(tail(ins));
                xa_pass2_raw_loop(rest, al_wrap((pos + n)), vbase, lbls, xa_push_zeros_raw(n, acc))
            }
            50 => {
                let pad = xa_align8_pad(pos);
                xa_pass2_raw_loop(rest, al_wrap((pos + pad)), vbase, lbls, xa_push_zeros_raw(xa_align8_pad(al_wrap((vbase + pos))), acc))
            }
            _ => {
                let sz = xa_inst_size(ins, pos);
                let va = al_wrap((vbase + pos));
                let nacc = xa_enc_inst_raw(ins, va, lbls, acc);
                xa_pass2_raw_loop(rest, al_wrap((pos + sz)), vbase, lbls, nacc)
            }
        }
    }
}

/// Round a byte offset up to the next 4096-byte Linux ELF page boundary.
pub fn xa_page_align(n: Val) -> Val {
    let rem = al_mod(n, 4096);
    if (rem == 0) {
        n
    } else {
        let diff = (4096 - rem);
        (n + diff)
    }
}

/// Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64) declaring `phnum` PHDRs at offset 64.
pub fn xa_push_elf_ehdr_phnum_raw(entry: Val, phnum: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(xa_pk4(127, 69, 76, 70), __th_1);
    let __th_3 = cons(xa_pk4(2, 1, 1, 0), __th_2);
    let __th_4 = cons(-8, __th_3);
    let __th_5 = cons(xa_pk4(2, 0, 62, 0), __th_4);
    let __th_6 = cons(xa_pk4(1, 0, 0, 0), __th_5);
    let __th_7 = xa_push_u64_raw(entry, __th_6);
    let __th_8 = xa_push_u64_raw(64, __th_7);
    let __th_9 = cons(-12, __th_8);
    let __th_10 = cons(xa_pk4(64, 0, 56, 0), __th_9);
    let __th_11 = cons(xa_pk_u32(phnum), __th_10);
    cons(-4, __th_11)
}

/// Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64, 2 PHDRs).
pub fn xa_push_elf_ehdr_raw(entry: Val, acc: Val) -> Val {
    xa_push_elf_ehdr_phnum_raw(entry, 2, acc)
}

/// First code byte offset of a 3-PHDR AIR ELF image: 64-byte header + 3 x 56-byte PHDRs + the 40-byte JIT note.
pub fn xa_elf_air_jit_code_off() -> Val {
    272
}

/// Emit the PT_NOTE PHDR (file offset 232, inside the first PT_LOAD) followed by the 40-byte `ALIEN_AIR_1` note
/// (type 0x41495201) whose NUL-terminated 15-char `desc` (`M4B_X64_JIT_V01`, `A64_AIR_JIT_V01`) tags JIT-capable
/// AIR compiler binaries; it must be the last PHDR so the note bytes land at 232..272.
pub fn xa_push_air_jit_note_raw(vbase: Val, desc: Val, acc: Val) -> Val {
    if (!(stringp(desc) && (desc.len() == 15))) {
        panic!("{}", "AIR JIT ELF note descriptor must be a 15-byte string");
    } else {
        let nva = (vbase + 232);
        let __th_1 = acc;
        let __th_2 = cons(xa_pk_u32(4), __th_1);
        let __th_3 = cons(xa_pk_u32(4), __th_2);
        let __th_4 = xa_push_u64_raw(232, __th_3);
        let __th_5 = xa_push_u64_raw(nva, __th_4);
        let __th_6 = xa_push_u64_raw(nva, __th_5);
        let __th_7 = xa_push_u64_raw(40, __th_6);
        let __th_8 = xa_push_u64_raw(40, __th_7);
        let __th_9 = xa_push_u64_raw(4, __th_8);
        let __th_10 = cons(xa_pk_u32(12), __th_9);
        let __th_11 = cons(xa_pk_u32(16), __th_10);
        let __th_12 = cons(xa_pk_u32(1095324161), __th_11);
        let __th_13 = cons(concat("ALIEN_", "AIR_1"), __th_12);
        let __th_14 = cons(-1, __th_13);
        let __th_15 = cons(desc, __th_14);
        cons(-1, __th_15)
    }
}

/// Emit one 56-byte PT_LOAD ELF64 program header with 4096-byte page alignment.
pub fn xa_push_elf_phdr_raw(flags: Val, off: Val, vaddr: Val, filesz: Val, memsz: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(xa_pk_u32(1), __th_1);
    let __th_3 = cons(xa_pk_u32(flags), __th_2);
    let __th_4 = xa_push_u64_raw(off, __th_3);
    let __th_5 = xa_push_u64_raw(vaddr, __th_4);
    let __th_6 = xa_push_u64_raw(vaddr, __th_5);
    let __th_7 = xa_push_u64_raw(filesz, __th_6);
    let __th_8 = xa_push_u64_raw(memsz, __th_7);
    xa_push_u64_raw(4096, __th_8)
}

/// Return the non-negative magnitude of an integer for branch-relaxation distance bounds.
pub fn xa_abs_val(n: Val) -> Val {
    if (n < 0) {
        (0 - n)
    } else {
        n
    }
}

/// Pre-relaxation pass recording each label's initial vaddr and cumulative alignment-directive count.
pub fn xa_pass1_align_loop(insts: Val, pos: Val, vbase: Val, acnt: Val, tbl: Val) -> Val {
    if insts.is_none() {
        cons(pos, tbl)
    } else {
        let ins = head(insts);
        let op = head(ins);
        if (op == 0) {
            xa_pass1_align_loop(tail(insts), pos, vbase, acnt, xa_lbl_put(nth(1, ins), cons(al_wrap((vbase + pos)), acnt), tbl))
        } else {
            let sz = xa_inst_size(ins, pos);
            if ((op == 51) || (op == 50)) {
                xa_pass1_align_loop(tail(insts), al_wrap((pos + sz)), vbase, al_wrap((acnt + 1)), tbl)
            } else {
                xa_pass1_align_loop(tail(insts), al_wrap((pos + sz)), vbase, acnt, tbl)
            }
        }
    }
}

/// Conservatively prove a branch fits in rel8 even if intervening align directives add up to 15 bytes each.
pub fn xa_can_short_br_p(lbl: Val, va: Val, acnt: Val, tbl: Val) -> Val {
    let info = xa_sb_get_val(lbl, tbl);
    if info.is_none() {
        None
    } else {
        let dstva = head(info);
        let dstac = tail(info);
        let delta = al_wrap((al_wrap((dstva - va)) - 2));
        let dist = xa_abs_val(delta);
        let ddelta = al_wrap((dstac - acnt));
        let dac = xa_abs_val(ddelta);
        let pad = al_wrap((dac * 15));
        (al_wrap((dist + pad)) <= 120)
    }
}

/// Single-pass branch relaxation: shrink qualifying jmp/jcc to 2-byte short forms while recording final label vaddrs.
pub fn xa_relax_pass1_loop(insts: Val, oldp: Val, newp: Val, vbase: Val, acnt: Val, tbla: Val, tbl1: Val, acc: Val) -> Val {
    if insts.is_none() {
        vec![newp, tbl1, reverse(acc)]
    } else {
        let ins = head(insts);
        let op = head(ins);
        if (op == 0) {
            xa_relax_pass1_loop(tail(insts), oldp, newp, vbase, acnt, tbla, xa_lbl_put(nth(1, ins), al_wrap((vbase + newp)), tbl1), cons(ins, acc))
        } else if (op == 51) {
            xa_relax_p1_align16(ins, tail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc)
        } else if (op == 50) {
            xa_relax_p1_align8(ins, tail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc)
        } else {
            let va = al_wrap((vbase + oldp));
            if ((op == 5) && al_truthy(xa_can_short_br_p(nth(2, ins), va, acnt, tbla))) {
                xa_relax_pass1_loop(tail(insts), al_wrap((oldp + 6)), al_wrap((newp + 2)), vbase, acnt, tbla, tbl1, cons(vec![6, nth(1, ins), nth(2, ins)], acc))
            } else if ((op == 7) && al_truthy(xa_can_short_br_p(nth(1, ins), va, acnt, tbla))) {
                xa_relax_pass1_loop(tail(insts), al_wrap((oldp + 5)), al_wrap((newp + 2)), vbase, acnt, tbla, tbl1, cons(vec![8, nth(1, ins)], acc))
            } else {
                let sz = xa_inst_size(ins, oldp);
                xa_relax_pass1_loop(tail(insts), al_wrap((oldp + sz)), al_wrap((newp + sz)), vbase, acnt, tbla, tbl1, cons(ins, acc))
            }
        }
    }
}

/// Track old vs relaxed 16-byte alignment padding deltas during branch relaxation.
pub fn xa_relax_p1_align16(ins: Val, rem: Val, oldp: Val, newp: Val, vbase: Val, acnt: Val, tbla: Val, tbl1: Val, acc: Val) -> Val {
    let osz = xa_align16_pad(oldp);
    let nsz = xa_align16_pad(newp);
    xa_relax_pass1_loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1)), tbla, tbl1, cons(ins, acc))
}

/// Track old vs relaxed 8-byte alignment padding deltas during branch relaxation.
pub fn xa_relax_p1_align8(ins: Val, rem: Val, oldp: Val, newp: Val, vbase: Val, acnt: Val, tbla: Val, tbl1: Val, acc: Val) -> Val {
    let osz = xa_align8_pad(oldp);
    let nsz = xa_align8_pad(newp);
    xa_relax_pass1_loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1)), tbla, tbl1, cons(ins, acc))
}

/// Normalize, pre-measure, and relax a code IR chunk into final size, label table, and shrunk IR.
pub fn xa_relax_code_chunk(insts: Val, startpos: Val, vbase: Val, seedtbl: Val) -> Val {
    let ninsts = xa_norm_insts(insts);
    let p1a = xa_pass1_align_loop(ninsts, startpos, vbase, 0, None);
    xa_relax_pass1_loop(ninsts, startpos, startpos, vbase, 0, tail(p1a), seedtbl, None)
}

/// Assemble code/data/bss into a 2-segment (RX text + RW data/bss) static ELF64 image at vbase 0x400000.
pub fn xa_emit_elf_core(codeinsts: Val, datainsts: Val, bsssize: Val) -> Val {
    let vbase = 4194304;
    let codeoff = 176;
    let rel = xa_relax_code_chunk(codeinsts, codeoff, vbase, None);
    let codeend = head(rel);
    let tbl1 = nth(1, rel);
    let rcode = nth(2, rel);
    let dnorm = xa_norm_insts(datainsts);
    let dataoff = xa_page_align(codeend);
    let datavaddr = (vbase + dataoff);
    let p1d = xa_pass1_loop(dnorm, 0, datavaddr, tbl1);
    let datasz = head(p1d);
    let tbl2 = tail(p1d);
    let bsspad = xa_align8_pad(datasz);
    let bssvaddr = ((datavaddr + datasz) + bsspad);
    let tbl3 = xa_lbl_put("xa_bss_base", bssvaddr, tbl2);
    let entry = xa_lookup_label("_start", tbl3);
    let dmemsz = ((datasz + bsspad) + bsssize);
    let r0 = xa_push_elf_ehdr_raw(entry, None);
    let r1 = xa_push_elf_phdr_raw(5, 0, vbase, codeend, codeend, r0);
    let r2 = xa_push_elf_phdr_raw(6, dataoff, datavaddr, datasz, dmemsz, r1);
    let r3 = xa_pass2_raw_loop(rcode, codeoff, vbase, tbl3, r2);
    let padlen = (dataoff - codeend);
    let r4 = xa_push_zeros_raw(padlen, r3);
    let r5 = xa_pass2_raw_loop(dnorm, 0, datavaddr, tbl3, r4);
    let chunks = reverse(r5);
    let totbytes = (dataoff + datasz);
    let codesz = (codeend - codeoff);
    vec![chunks, totbytes, codesz, datasz, tbl3]
}

/// Assemble a static ELF64 binary by reusing a pre-relaxed runtime prefix chunk for fast incremental builds.
pub fn xa_emit_elf_pfx(pfx: Val, ucode: Val, udata: Val, bsssize: Val) -> Val {
    let vbase = 4194304;
    let codeoff = 176;
    let rtrcode = head(pfx);
    let rtend = nth(1, pfx);
    let rttbl = nth(2, pfx);
    let rtdata = nth(3, pfx);
    let urel = xa_relax_code_chunk(ucode, rtend, vbase, rttbl);
    let codeend = head(urel);
    let tbl1 = nth(1, urel);
    let urcode = nth(2, urel);
    let dataoff = xa_page_align(codeend);
    let datavaddr = (vbase + dataoff);
    let p1rd = xa_pass1_loop(rtdata, 0, datavaddr, tbl1);
    let rtdsz = head(p1rd);
    let p1ud = xa_pass1_loop(udata, rtdsz, datavaddr, tail(p1rd));
    let datasz = head(p1ud);
    let tbl2 = tail(p1ud);
    let bsspad = xa_align8_pad(datasz);
    let bssvaddr = ((datavaddr + datasz) + bsspad);
    let tbl3 = xa_lbl_put("xa_bss_base", bssvaddr, tbl2);
    let entry = xa_lookup_label("_start", tbl3);
    let dmemsz = ((datasz + bsspad) + bsssize);
    let r0 = xa_push_elf_ehdr_raw(entry, None);
    let r1 = xa_push_elf_phdr_raw(5, 0, vbase, codeend, codeend, r0);
    let r2 = xa_push_elf_phdr_raw(6, dataoff, datavaddr, datasz, dmemsz, r1);
    let r3a = xa_pass2_raw_loop(rtrcode, codeoff, vbase, tbl3, r2);
    let r3 = xa_pass2_raw_loop(urcode, rtend, vbase, tbl3, r3a);
    let padlen = (dataoff - codeend);
    let r4 = xa_push_zeros_raw(padlen, r3);
    let r5a = xa_pass2_raw_loop(rtdata, 0, datavaddr, tbl3, r4);
    let r5 = xa_pass2_raw_loop(udata, rtdsz, datavaddr, tbl3, r5a);
    let chunks = reverse(r5);
    let totbytes = (dataoff + datasz);
    cons(totbytes, chunks)
}

/// Assemble code/data/bss into (totbytes . packed-chunks) ready for direct binary ELF output.
pub fn xa_emit_elf_packed(codeinsts: Val, datainsts: Val, bsssize: Val) -> Val {
    let core = xa_emit_elf_core(codeinsts, datainsts, bsssize);
    cons(nth(1, core), head(core))
}

/// Seed an assembler label map from an association list of host runtime symbol addresses for JIT linking.
pub fn xa_build_sym_tbl_loop(alist: Val, tbl: Val) -> Val {
    if alist.is_none() {
        tbl
    } else {
        let ent = head(alist);
        xa_build_sym_tbl_loop(tail(alist), xa_lbl_put(head(ent), tail(ent), tbl))
    }
}

/// Assemble W^X JIT code+page-aligned data at jitvbase against host symbols, returning entry/globals addresses.
pub fn xa_emit_jit_packed(ucode: Val, udata: Val, symalist: Val, jitvbase: Val) -> Val {
    let seedtbl = xa_build_sym_tbl_loop(symalist, None);
    let urel = xa_relax_code_chunk(ucode, 0, jitvbase, seedtbl);
    let codeend = head(urel);
    let tbl1 = nth(1, urel);
    let urcode = nth(2, urel);
    let dnorm = xa_norm_insts(udata);
    let dataoff = xa_page_align(codeend);
    let datavaddr = (jitvbase + dataoff);
    let p1d = xa_pass1_loop(dnorm, 0, datavaddr, tbl1);
    let datasz = head(p1d);
    let tbl2 = tail(p1d);
    let initaddr = xa_lookup_label("xa_init_program", tbl2);
    let expaddr = xa_lookup_label("xa_exports_table", tbl2);
    let gsaddr = xa_lookup_label("xa_user_globals_start", tbl2);
    let geaddr = xa_lookup_label("xa_user_globals_end", tbl2);
    let r1 = xa_pass2_raw_loop(urcode, 0, jitvbase, tbl2, None);
    let padlen = (dataoff - codeend);
    let r2 = xa_push_zeros_raw(padlen, r1);
    let r3 = xa_pass2_raw_loop(dnorm, 0, datavaddr, tbl2, r2);
    let chunks = reverse(r3);
    let totbytes = (dataoff + datasz);
    vec![totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks]
}

/// Initialize a streaming incremental assembler state (current-pos global-label-map reverse-chunk-acc).
pub fn xa_stream_new(startpos: Val, seedtbl: Val) -> Val {
    vec![startpos, seedtbl, None]
}

/// Emit a rel32 jmp/call opcode byte plus an unresolved (label . next-vaddr) patch placeholder.
pub fn xa_stream_push_rel5(opc: Val, lbl: Val, vaddr: Val, acc: Val) -> Val {
    let pfx = xa_pk1(opc);
    let a1 = cons(pfx, acc);
    let nxt = al_wrap((vaddr + 5));
    let ref_ = cons(lbl, nxt);
    cons(ref_, a1)
}

/// Emit a resolved rel32 jmp/call immediately if target is known, else emit a streaming patch ref.
pub fn xa_stream_enc_rel5(opc: Val, lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    let dst = xa_lbl_get_val(lbl, lbls);
    if dst.is_none() {
        xa_stream_push_rel5(opc, lbl, vaddr, acc)
    } else {
        xa_enc_rel5_dst(opc, lbl, dst, vaddr, acc)
    }
}

/// Emit a near jcc 2-byte opcode plus an unresolved (label . next-vaddr) patch placeholder.
pub fn xa_stream_push_jcc(cc: Val, lbl: Val, vaddr: Val, acc: Val) -> Val {
    let ccnum = xa_cc_code(cc);
    let opc2 = al_wrap((128 + ccnum));
    let pfx = xa_pk2(15, opc2);
    let a1 = cons(pfx, acc);
    let nxt = al_wrap((vaddr + 6));
    let ref_ = cons(lbl, nxt);
    cons(ref_, a1)
}

/// Emit a resolved near jcc immediately if target is known, else emit a streaming patch ref.
pub fn xa_stream_enc_jcc(cc: Val, lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    let dst = xa_lbl_get_val(lbl, lbls);
    if dst.is_none() {
        xa_stream_push_jcc(cc, lbl, vaddr, acc)
    } else {
        xa_enc_jcc_dst(cc, lbl, dst, vaddr, acc)
    }
}

/// Emit a RIP-relative op's REX+opcode+ModRM prefix plus an unresolved (label . next-vaddr) placeholder.
pub fn xa_stream_push_ripop(opc: Val, r: Val, lbl: Val, vaddr: Val, acc: Val) -> Val {
    let rex = xa_rex_w1(xa_reg_hi(r), 0);
    let mrm = xa_modrm(0, xa_reg_lo(r), 5);
    let pfx = (216172782113783808 | (rex | (al_wrap((opc << 8)) | al_wrap((mrm << 16)))));
    let a1 = cons(pfx, acc);
    let nxt = al_wrap((vaddr + 7));
    let ref_ = cons(lbl, nxt);
    cons(ref_, a1)
}

/// Emit a resolved RIP-relative op immediately if target is known, else emit a streaming patch ref.
pub fn xa_stream_enc_ripop(opc: Val, r: Val, lbl: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    let dst = xa_lbl_get_val(lbl, lbls);
    if dst.is_none() {
        xa_stream_push_ripop(opc, r, lbl, vaddr, acc)
    } else {
        xa_enc_ripop_dst(opc, r, lbl, dst, vaddr, acc)
    }
}

/// Streaming pass-2 instruction encoder deferring forward rel32/RIP references as patch pairs.
pub fn xa_stream_enc_inst(ins: Val, vaddr: Val, lbls: Val, acc: Val) -> Val {
    let op = head(ins);
    match op {
        7 => {
            xa_stream_enc_rel5(233, nth(1, ins), vaddr, lbls, acc)
        }
        9 => {
            xa_stream_enc_rel5(232, nth(1, ins), vaddr, lbls, acc)
        }
        5 => {
            xa_stream_enc_jcc(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
        }
        15 => {
            xa_stream_enc_ripop(141, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
        }
        16 => {
            xa_stream_enc_ripop(139, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
        }
        17 => {
            xa_stream_enc_ripop(137, nth(2, ins), nth(1, ins), vaddr, lbls, acc)
        }
        _ => {
            xa_enc_inst_raw(ins, vaddr, lbls, acc)
        }
    }
}

/// Tail-recursively encode one relaxed IR chunk in streaming mode onto the shared chunk accumulator.
pub fn xa_stream_pass2_loop(insts: Val, pos: Val, vbase: Val, lbls: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let sz = xa_inst_size(ins, pos);
        let va = al_wrap((vbase + pos));
        let nacc = xa_stream_enc_inst(ins, va, lbls, acc);
        xa_stream_pass2_loop(tail(insts), al_wrap((pos + sz)), vbase, lbls, nacc)
    }
}

/// Packs a pass-1 byte offset and alignment count into one fixnum `(pos << 20) | acnt` (falling back to a
/// cons pair) for allocation-free short-branch checks.
pub fn xa_pack_pos_acnt(pos: Val, acnt: Val) -> Val {
    if ((pos >= 0) && (pos < 1099511627776) && (acnt >= 0) && (acnt < 1048576)) {
        (al_wrap((pos << 20)) | acnt)
    } else {
        cons(pos, acnt)
    }
}

/// Conservatively tests whether a branch can relax to a 2-byte `rel8` encoding, adding 15 bytes per
/// intervening align directive and requiring total distance <= 120.
pub fn xa_can_short_br_pos_p(lbl: Val, pos: Val, acnt: Val, tbl: Val) -> Val {
    let info = xa_lbl_get_val(lbl, tbl);
    if info.is_none() {
        None
    } else {
        let dstp = (if pairp(info) { head(info) } else { (info >> 20) });
        let dstac = (if pairp(info) { tail(info) } else { (info & 1048575) });
        let delta = al_wrap((al_wrap((dstp - pos)) - 2));
        let dist = (if (delta < 0) { al_wrap((0 - delta)) } else { delta });
        let ddelta = al_wrap((dstac - acnt));
        let dac = (if (ddelta < 0) { al_wrap((0 - ddelta)) } else { ddelta });
        let pad = al_wrap((dac * 15));
        (al_wrap((dist + pad)) <= 120)
    }
}

/// Fused pass-1 scan over one function's numeric IR that sizes instructions and records compact label,
/// relaxable-branch, and align events in 5 registers (`meta` packs hasbr|acnt<<1|nlbls<<21); returns `nil`
/// if symbolic opcodes require normalization.
pub fn xa_stream_pass1_align_fn(insts: Val, pos: Val, run: Val, evts: Val, meta: Val) -> Val {
    if insts.is_none() {
        vec![pos, run, evts, (meta >> 21), (!((meta & 1) == 0))]
    } else {
        let ins = head(insts);
        let rest = tail(insts);
        let op = head(ins);
        match op {
            0 => {
                let lbl = head(tail(ins));
                let pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575));
                xa_stream_pass1_align_fn(rest, pos, 0, cons(cons(al_wrap((run << 6)), cons(pa, lbl)), evts), al_wrap((meta + 2097152)))
            }
            1 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 3)), al_wrap((run + 3)), evts, meta)
            }
            2 | 14 => {
                let t1 = tail(ins);
                let t2 = tail(t1);
                let bl = (head(t2) & 7);
                let disp = head(tail(t2));
                let sib = (if (bl == 4) { 1 } else { 0 });
                let sz = (if ((disp == 0) && (!(bl == 5))) { al_wrap((3 + sib)) } else { (if ((disp >= -128) && (disp <= 127)) { al_wrap((4 + sib)) } else { al_wrap((7 + sib)) }) });
                xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
            }
            3 | 39 => {
                let t1 = tail(ins);
                let bl = (head(t1) & 7);
                let disp = head(tail(t1));
                let sib = (if (bl == 4) { 1 } else { 0 });
                let sz = (if ((disp == 0) && (!(bl == 5))) { al_wrap((3 + sib)) } else { (if ((disp >= -128) && (disp <= 127)) { al_wrap((4 + sib)) } else { al_wrap((7 + sib)) }) });
                xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
            }
            4 => {
                let t1 = tail(ins);
                let sz = xa_movri_size(head(t1), head(tail(t1)));
                xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
            }
            5 => {
                let lbl = head(tail(tail(ins)));
                let pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575));
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 6)), 0, cons(cons((al_wrap((run << 6)) | 5), cons(pa, lbl)), evts), (meta | 1))
            }
            6 | 8 | 52 | 53 | 54 | 68 | 75 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 2)), al_wrap((run + 2)), evts, meta)
            }
            7 => {
                let lbl = head(tail(ins));
                let pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575));
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 5)), 0, cons(cons((al_wrap((run << 6)) | 7), cons(pa, lbl)), evts), (meta | 1))
            }
            9 | 69 | 79 | 80 | 92 | 93 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 5)), al_wrap((run + 5)), evts, meta)
            }
            10 | 11 | 12 | 31 | 32 | 33 => {
                let imm = head(tail(tail(ins)));
                let sz = (if ((imm >= -128) && (imm <= 127)) { 4 } else { 7 });
                xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
            }
            13 => {
                let t1 = tail(ins);
                let sz = xa_testri_size(head(t1), head(tail(t1)));
                xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
            }
            15 | 16 | 17 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 7)), al_wrap((run + 7)), evts, meta)
            }
            18 | 19 => {
                let sz = (if (head(tail(ins)) >= 8) { 2 } else { 1 });
                xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
            }
            21 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 1)), al_wrap((run + 1)), evts, meta)
            }
            22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 3)), al_wrap((run + 3)), evts, meta)
            }
            34 | 35 | 36 | 37 | 76 | 78 | 139 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + 4)), al_wrap((run + 4)), evts, meta)
            }
            51 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + xa_align16_pad(pos))), 0, cons((al_wrap((run << 6)) | 51), evts), al_wrap((meta + 2)))
            }
            50 => {
                xa_stream_pass1_align_fn(rest, al_wrap((pos + xa_align8_pad(pos))), 0, cons((al_wrap((run << 6)) | 50), evts), al_wrap((meta + 2)))
            }
            _ => {
                if numberp(op) {
                    let sz = xa_inst_size(ins, pos);
                    xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
                } else {
                    None
                }
            }
        }
    }
}

/// Populates a hash map of label -> packed `(pos, acnt)` from compact pass-1 events for branch-relaxation lookup (>8 labels).
pub fn xa_build_tbla_map(fevts: Val, tbl: Val) -> Val {
    if fevts.is_none() {
        tbl
    } else {
        let ev = head(fevts);
        if (pairp(ev) && ((head(ev) & 63) == 0)) {
            let pl = tail(ev);
            xa_build_tbla_map(tail(fevts), map_put(tbl, tail(pl), head(pl)))
        } else {
            xa_build_tbla_map(tail(fevts), tbl)
        }
    }
}

/// Builds an alist of `(lbl . packed (pos, acnt))` from compact pass-1 events for branch relaxation (<=8 labels).
pub fn xa_build_tbla_alist(fevts: Val, tbl: Val) -> Val {
    if fevts.is_none() {
        tbl
    } else {
        let ev = head(fevts);
        if (pairp(ev) && ((head(ev) & 63) == 0)) {
            let pl = tail(ev);
            xa_build_tbla_alist(tail(fevts), cons(cons(tail(pl), head(pl)), tbl))
        } else {
            xa_build_tbla_alist(tail(fevts), tbl)
        }
    }
}

/// Commits final global and local label virtual addresses directly from compact pass-1 events when a function has no relaxable branches.
pub fn xa_apply_evts_nobr(fevts: Val, vbase: Val, usemap: Val, gtbl: Val, ltbl: Val) -> Val {
    if fevts.is_none() {
        cons(gtbl, ltbl)
    } else {
        let ev = head(fevts);
        if (pairp(ev) && ((head(ev) & 63) == 0)) {
            let pl = tail(ev);
            let pa = head(pl);
            let lbl = tail(pl);
            let pos = (if pairp(pa) { head(pa) } else { (pa >> 20) });
            let addr = al_wrap((vbase + pos));
            if numberp(lbl) {
                xa_apply_evts_nobr(tail(fevts), vbase, usemap, gtbl, (if al_truthy(usemap) { map_put(ltbl, lbl, addr) } else { cons(cons(lbl, addr), ltbl) }))
            } else {
                xa_apply_evts_nobr(tail(fevts), vbase, usemap, map_put((if gtbl.is_none() { HashMap::new() } else { gtbl }), lbl, addr), ltbl)
            }
        } else {
            xa_apply_evts_nobr(tail(fevts), vbase, usemap, gtbl, ltbl)
        }
    }
}

/// Relax and stream-encode a top-level IR chunk, updating position, global labels, and chunk accumulator.
pub fn xa_stream_add_ir(insts: Val, vbase: Val, sst: Val) -> Val {
    xa_stream_add_fn_ir(insts, vbase, sst)
}

/// Walks compact pass-1 events in one pass to relax eligible `jcc`/`jmp` branches to 2-byte `rel8` form, recompute
/// align padding and label addresses, and record per-branch short flags.
pub fn xa_relax_fn_events(evts: Val, newp: Val, vbase: Val, tbla: Val, usemap: Val, gtbl: Val, ltbl: Val, brflags: Val) -> Val {
    if evts.is_none() {
        vec![newp, gtbl, ltbl, reverse(brflags)]
    } else {
        let ev = head(evts);
        let rest = tail(evts);
        if pairp(ev) {
            let hdr = head(ev);
            let op = (hdr & 63);
            let p0 = al_wrap((newp + (hdr >> 6)));
            let pl = tail(ev);
            let pa = head(pl);
            let lbl = tail(pl);
            match op {
                0 => {
                    let addr = al_wrap((vbase + p0));
                    if numberp(lbl) {
                        xa_relax_fn_events(rest, p0, vbase, tbla, usemap, gtbl, (if al_truthy(usemap) { map_put(ltbl, lbl, addr) } else { cons(cons(lbl, addr), ltbl) }), brflags)
                    } else {
                        xa_relax_fn_events(rest, p0, vbase, tbla, usemap, map_put((if gtbl.is_none() { HashMap::new() } else { gtbl }), lbl, addr), ltbl, brflags)
                    }
                }
                5 => {
                    let oldp = (if pairp(pa) { head(pa) } else { (pa >> 20) });
                    let acnt = (if pairp(pa) { tail(pa) } else { (pa & 1048575) });
                    if al_truthy(xa_can_short_br_pos_p(lbl, oldp, acnt, tbla)) {
                        xa_relax_fn_events(rest, al_wrap((p0 + 2)), vbase, tbla, usemap, gtbl, ltbl, cons(true, brflags))
                    } else {
                        xa_relax_fn_events(rest, al_wrap((p0 + 6)), vbase, tbla, usemap, gtbl, ltbl, cons(None, brflags))
                    }
                }
                _ => {
                    let oldp = (if pairp(pa) { head(pa) } else { (pa >> 20) });
                    let acnt = (if pairp(pa) { tail(pa) } else { (pa & 1048575) });
                    if al_truthy(xa_can_short_br_pos_p(lbl, oldp, acnt, tbla)) {
                        xa_relax_fn_events(rest, al_wrap((p0 + 2)), vbase, tbla, usemap, gtbl, ltbl, cons(true, brflags))
                    } else {
                        xa_relax_fn_events(rest, al_wrap((p0 + 5)), vbase, tbla, usemap, gtbl, ltbl, cons(None, brflags))
                    }
                }
            }
        } else {
            let op = (ev & 63);
            let p0 = al_wrap((newp + (ev >> 6)));
            if (op == 51) {
                xa_relax_fn_events(rest, al_wrap((p0 + xa_align16_pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags)
            } else {
                xa_relax_fn_events(rest, al_wrap((p0 + xa_align8_pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags)
            }
        }
    }
}

/// Per-function streaming encoder routing numeric local labels to ltbl and named labels to gtbl.
pub fn xa_stream_fn_enc_inst(ins: Val, vaddr: Val, gtbl: Val, ltbl: Val, acc: Val) -> Val {
    let op = head(ins);
    match op {
        7 => {
            let lbl = nth(1, ins);
            xa_stream_enc_rel5(233, lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        9 => {
            let lbl = nth(1, ins);
            xa_stream_enc_rel5(232, lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        5 => {
            let lbl = nth(2, ins);
            xa_stream_enc_jcc(nth(1, ins), lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        15 => {
            let lbl = nth(2, ins);
            xa_stream_enc_ripop(141, nth(1, ins), lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        16 => {
            let lbl = nth(2, ins);
            xa_stream_enc_ripop(139, nth(1, ins), lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        17 => {
            let lbl = nth(1, ins);
            xa_stream_enc_ripop(137, nth(2, ins), lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        6 => {
            let lbl = nth(2, ins);
            xa_enc_jccs_raw(nth(1, ins), lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        8 => {
            let lbl = nth(1, ins);
            xa_enc_jmps_raw_to(lbl, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        47 => {
            let lbl = nth(1, ins);
            xa_enc_inst_raw(ins, vaddr, (if numberp(lbl) { ltbl } else { gtbl }), acc)
        }
        _ => {
            xa_enc_inst_raw(ins, vaddr, gtbl, acc)
        }
    }
}

/// 6-register direct self-TCO pass-2 encoder for one function's relaxed IR (valid whenever `vbase` is 16-byte aligned).
/// Inlines the hot `memop`/`movri`/`aluri`/`testri` encoders to eliminate mutual tail-call frame churn.
pub fn xa_stream_fn_pass2_loop(insts: Val, va: Val, gtbl: Val, ltbl: Val, brflags: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let rest = tail(insts);
        let op = head(ins);
        match op {
            0 => {
                xa_stream_fn_pass2_loop(rest, va, gtbl, ltbl, brflags, acc)
            }
            1 => {
                let t1 = tail(ins);
                let dst = head(t1);
                let src = head(tail(t1));
                let rex = xa_rex_w1(xa_reg_hi(src), xa_reg_hi(dst));
                let mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113818880 | (rex | al_wrap((mrm << 16)))), acc))
            }
            2 | 14 => {
                let t1 = tail(ins);
                let t2 = tail(t1);
                let r = head(t1);
                let base = head(t2);
                let disp = head(tail(t2));
                let opc8 = (if (op == 2) { 35584 } else { 36096 });
                let hdr = (xa_rex_w1(xa_reg_hi(r), xa_reg_hi(base)) | opc8);
                let rl = xa_reg_lo(r);
                let bl = xa_reg_lo(base);
                let hassib = (bl == 4);
                if ((disp == 0) && (!(bl == 5))) {
                    let h3 = (hdr | al_wrap((xa_modrm(0, rl, bl) << 16)));
                    if al_truthy(hassib) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376755691520 | h3), acc))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | h3), acc))
                    }
                } else if ((disp >= -128) && (disp <= 127)) {
                    let h3 = (hdr | al_wrap((xa_modrm(1, rl, bl) << 16)));
                    if al_truthy(hassib) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970793619456 | (h3 | al_wrap(((disp & 255) << 32)))), acc))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151711744 | (h3 | al_wrap(((disp & 255) << 24)))), acc))
                    }
                } else {
                    let d32 = (xa_chk_i32(disp, "mem32") & 4294967295);
                    let h3 = (hdr | al_wrap((xa_modrm(2, rl, bl) << 16)));
                    if al_truthy(hassib) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 8)), gtbl, ltbl, brflags, cons((360287970189639716 | al_wrap((d32 << 8))), cons((216172782113783808 | h3), acc)))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons((504403158265495552 | (h3 | al_wrap((d32 << 24)))), acc))
                    }
                }
            }
            3 | 39 => {
                let t1 = tail(ins);
                let t2 = tail(t1);
                let base = head(t1);
                let disp = head(t2);
                let r = head(tail(t2));
                let is3 = (op == 3);
                let opc8 = (if al_truthy(is3) { 35072 } else { 34816 });
                let hdr = (xa_rex_rb((if al_truthy(is3) { 1 } else { 0 }), xa_reg_hi(r), xa_reg_hi(base)) | opc8);
                let rl = xa_reg_lo(r);
                let bl = xa_reg_lo(base);
                let hassib = (bl == 4);
                if ((disp == 0) && (!(bl == 5))) {
                    let h3 = (hdr | al_wrap((xa_modrm(0, rl, bl) << 16)));
                    if al_truthy(hassib) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376755691520 | h3), acc))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | h3), acc))
                    }
                } else if ((disp >= -128) && (disp <= 127)) {
                    let h3 = (hdr | al_wrap((xa_modrm(1, rl, bl) << 16)));
                    if al_truthy(hassib) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970793619456 | (h3 | al_wrap(((disp & 255) << 32)))), acc))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151711744 | (h3 | al_wrap(((disp & 255) << 24)))), acc))
                    }
                } else {
                    let d32 = (xa_chk_i32(disp, "mem32") & 4294967295);
                    let h3 = (hdr | al_wrap((xa_modrm(2, rl, bl) << 16)));
                    if al_truthy(hassib) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 8)), gtbl, ltbl, brflags, cons((360287970189639716 | al_wrap((d32 << 8))), cons((216172782113783808 | h3), acc)))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons((504403158265495552 | (h3 | al_wrap((d32 << 24)))), acc))
                    }
                }
            }
            4 => {
                let t1 = tail(ins);
                let dst = head(t1);
                let imm = head(tail(t1));
                let hi = xa_reg_hi(dst);
                let dlo = xa_reg_lo(dst);
                if al_truthy(xa_u32_fits(imm)) {
                    let opb = al_wrap((184 + dlo));
                    if (hi == 1) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 6)), gtbl, ltbl, brflags, cons((432345564227567681 | (al_wrap((opb << 8)) | al_wrap((imm << 16)))), acc))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970189639680 | (opb | al_wrap((imm << 8)))), acc))
                    }
                } else {
                    let rex = xa_rex_b(hi);
                    if al_truthy(xa_i32_fits(imm)) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons(
                            (504403158265546496 | (rex | (al_wrap((xa_modrm(3, 0, dlo) << 16)) | al_wrap(((imm & 4294967295) << 24))))),
                            acc
                        ))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 10)), gtbl, ltbl, brflags, xa_push_u64_raw(imm, cons(xa_pk2(rex, al_wrap((184 + dlo))), acc)))
                    }
                }
            }
            5 => {
                let t1 = tail(ins);
                let cc = head(t1);
                let lbl = head(tail(t1));
                let issh = (if pairp(brflags) { head(brflags) } else { None });
                let nbr = (if pairp(brflags) { tail(brflags) } else { None });
                if al_truthy(issh) {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, nbr, xa_enc_jccs_raw(cc, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                } else {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 6)), gtbl, ltbl, nbr, xa_stream_enc_jcc(cc, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                }
            }
            6 => {
                let t1 = tail(ins);
                let cc = head(t1);
                let lbl = head(tail(t1));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, xa_enc_jccs_raw(cc, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
            }
            7 => {
                let lbl = head(tail(ins));
                let issh = (if pairp(brflags) { head(brflags) } else { None });
                let nbr = (if pairp(brflags) { tail(brflags) } else { None });
                if al_truthy(issh) {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, nbr, xa_enc_jmps_raw_to(lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                } else {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, nbr, xa_stream_enc_rel5(233, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                }
            }
            8 => {
                let lbl = head(tail(ins));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, xa_enc_jmps_raw_to(lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
            }
            9 => {
                let lbl = head(tail(ins));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, xa_stream_enc_rel5(232, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
            }
            10 | 11 | 12 | 31 | 32 | 33 => {
                let t1 = tail(ins);
                let dst = head(t1);
                let imm = head(tail(t1));
                let rex = xa_rex_b(xa_reg_hi(dst));
                let mrm = xa_modrm(3, xa_alu_ri_ext(op), xa_reg_lo(dst));
                if ((imm >= -128) && (imm <= 127)) {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151745280 | (rex | (al_wrap((mrm << 16)) | al_wrap(((imm & 255) << 24))))), acc))
                } else {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons(
                        (504403158265528576 | (rex | (al_wrap((mrm << 16)) | al_wrap(((xa_chk_i32(imm, "alu-ri") & 4294967295) << 24))))),
                        acc
                    ))
                }
            }
            13 => {
                let t1 = tail(ins);
                let dst = head(t1);
                let imm = head(tail(t1));
                if ((imm >= 0) && (imm <= 127)) {
                    if (dst == 0) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons(xa_pk2(168, imm), acc))
                    } else if (dst <= 3) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113784054 | (al_wrap((xa_modrm(3, 0, dst) << 8)) | al_wrap((imm << 16)))), acc))
                    } else if (dst <= 7) {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151774784 | (al_wrap((xa_modrm(3, 0, dst) << 16)) | al_wrap((imm << 24)))), acc))
                    } else {
                        xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons(
                            (288230376151774785 | (al_wrap((xa_modrm(3, 0, xa_reg_lo(dst)) << 16)) | al_wrap((imm << 24)))),
                            acc
                        ))
                    }
                } else {
                    let rex = xa_rex_b(xa_reg_hi(dst));
                    let mrm = xa_modrm(3, 0, xa_reg_lo(dst));
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons(
                        (504403158265558784 | (rex | (al_wrap((mrm << 16)) | al_wrap(((xa_chk_i32(imm, "test-ri") & 4294967295) << 24))))),
                        acc
                    ))
                }
            }
            15 => {
                let t1 = tail(ins);
                let r = head(t1);
                let lbl = head(tail(t1));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, xa_stream_enc_ripop(141, r, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
            }
            16 => {
                let t1 = tail(ins);
                let r = head(t1);
                let lbl = head(tail(t1));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, xa_stream_enc_ripop(139, r, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
            }
            17 => {
                let t1 = tail(ins);
                let lbl = head(t1);
                let r = head(tail(t1));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, xa_stream_enc_ripop(137, r, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
            }
            18 => {
                let r = head(tail(ins));
                let hi = xa_reg_hi(r);
                let opb = al_wrap((80 + xa_reg_lo(r)));
                if (hi == 1) {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons(xa_pk2(65, opb), acc))
                } else {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons(xa_pk1(opb), acc))
                }
            }
            19 => {
                let r = head(tail(ins));
                let hi = xa_reg_hi(r);
                let opb = al_wrap((88 + xa_reg_lo(r)));
                if (hi == 1) {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons(xa_pk2(65, opb), acc))
                } else {
                    xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons(xa_pk1(opb), acc))
                }
            }
            21 => {
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons(xa_pk1(195), acc))
            }
            22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 => {
                let t1 = tail(ins);
                let dst = head(t1);
                let src = head(tail(t1));
                let opc = xa_alu_rr_opcode(op);
                let rex = xa_rex_w1(xa_reg_hi(src), xa_reg_hi(dst));
                let mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | (rex | (al_wrap((opc << 8)) | al_wrap((mrm << 16))))), acc))
            }
            34 | 35 | 36 => {
                let t1 = tail(ins);
                let dst = head(t1);
                let cnt = head(tail(t1));
                let ext = {
                    match op {
                        34 => {
                            4
                        }
                        35 => {
                            5
                        }
                        _ => {
                            7
                        }
                    }
                };
                let rex = xa_rex_b(xa_reg_hi(dst));
                let mrm = xa_modrm(3, ext, xa_reg_lo(dst));
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151761152 | (rex | (al_wrap((mrm << 16)) | al_wrap(((cnt & 255) << 24))))), acc))
            }
            37 => {
                let t1 = tail(ins);
                xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, xa_enc_imulrr_raw(head(t1), head(tail(t1)), acc))
            }
            _ => {
                let sz = xa_inst_size(ins, va);
                let nacc = xa_stream_fn_enc_inst(ins, va, gtbl, ltbl, acc);
                xa_stream_fn_pass2_loop(rest, al_wrap((va + sz)), gtbl, ltbl, brflags, nacc)
            }
        }
    }
}

/// Fallback pass-2 loop for rare unaligned `vbase` values where `align8`/`align16` padding depends on `pos` rather than `vbase + pos`.
pub fn xa_stream_fn_pass2_unaligned(insts: Val, pos: Val, vbase: Val, gtbl: Val, ltbl: Val, brflags: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let rest = tail(insts);
        let op = head(ins);
        let va = al_wrap((vbase + pos));
        match op {
            5 => {
                let t1 = tail(ins);
                let cc = head(t1);
                let lbl = head(tail(t1));
                let issh = (if pairp(brflags) { head(brflags) } else { None });
                let nbr = (if pairp(brflags) { tail(brflags) } else { None });
                if al_truthy(issh) {
                    xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 2)), vbase, gtbl, ltbl, nbr, xa_enc_jccs_raw(cc, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                } else {
                    xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 6)), vbase, gtbl, ltbl, nbr, xa_stream_enc_jcc(cc, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                }
            }
            7 => {
                let lbl = head(tail(ins));
                let issh = (if pairp(brflags) { head(brflags) } else { None });
                let nbr = (if pairp(brflags) { tail(brflags) } else { None });
                if al_truthy(issh) {
                    xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 2)), vbase, gtbl, ltbl, nbr, xa_enc_jmps_raw_to(lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                } else {
                    xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 5)), vbase, gtbl, ltbl, nbr, xa_stream_enc_rel5(233, lbl, va, (if numberp(lbl) { ltbl } else { gtbl }), acc))
                }
            }
            _ => {
                let sz = xa_inst_size(ins, pos);
                let nacc = xa_stream_fn_enc_inst(ins, va, gtbl, ltbl, acc);
                xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + sz)), vbase, gtbl, ltbl, brflags, nacc)
            }
        }
    }
}

/// Dispatch pass-2 encoding for one function to the 6-register aligned fast path or the unaligned fallback.
pub fn xa_stream_fn_pass2(insts: Val, pos: Val, vbase: Val, gtbl: Val, ltbl: Val, brflags: Val, acc: Val) -> Val {
    if ((vbase & 15) == 0) {
        xa_stream_fn_pass2_loop(insts, al_wrap((vbase + pos)), gtbl, ltbl, brflags, acc)
    } else {
        xa_stream_fn_pass2_unaligned(insts, pos, vbase, gtbl, ltbl, brflags, acc)
    }
}

/// Per-function streaming assembler: runs pass-1 sizing (normalizing symbolic IR on demand), applies fast-path
/// or relaxed label layout, and encodes pass-2 bytes.
pub fn xa_stream_add_fn_ir_norm(ninsts: Val, pos: Val, vbase: Val, gtbl: Val, acc: Val) -> Val {
    let p1 = xa_stream_pass1_align_fn(ninsts, pos, 0, None, 0);
    if p1.is_none() {
        xa_stream_add_fn_ir_norm(xa_norm_insts_loop(ninsts, None), pos, vbase, gtbl, acc)
    } else {
        let endpos = nth(0, p1);
        let tailrun = nth(1, p1);
        let evts = nth(2, p1);
        let nlbls = nth(3, p1);
        let hasbr = nth(4, p1);
        if (nlbls == 0) {
            vec![endpos, gtbl, xa_stream_fn_pass2(ninsts, pos, vbase, gtbl, None, None, acc)]
        } else if hasbr.is_none() {
            let fevts = reverse(evts);
            let usemap = (nlbls > 8);
            let tp = xa_apply_evts_nobr(fevts, vbase, usemap, gtbl, (if al_truthy(usemap) { HashMap::new() } else { None }));
            let gtbl1 = head(tp);
            let ltbl1 = tail(tp);
            let nacc = xa_stream_fn_pass2(ninsts, pos, vbase, gtbl1, ltbl1, None, acc);
            vec![endpos, gtbl1, nacc]
        } else {
            let fevts = reverse(evts);
            let usemap = (nlbls > 8);
            let tbla = if al_truthy(usemap) {
                xa_build_tbla_map(fevts, HashMap::new())
            } else {
                xa_build_tbla_alist(fevts, None)
            };
            let rel = xa_relax_fn_events(fevts, pos, vbase, tbla, usemap, gtbl, (if al_truthy(usemap) { HashMap::new() } else { None }), None);
            let newpos = al_wrap((head(rel) + tailrun));
            let gtbl1 = nth(1, rel);
            let ltbl1 = nth(2, rel);
            let brflags = nth(3, rel);
            let nacc = xa_stream_fn_pass2(ninsts, pos, vbase, gtbl1, ltbl1, brflags, acc);
            vec![newpos, gtbl1, nacc]
        }
    }
}

/// Relax and stream-encode one function's IR without polluting the global label table with numeric local labels.
pub fn xa_stream_add_fn_ir(insts: Val, vbase: Val, sst: Val) -> Val {
    xa_stream_add_fn_ir_norm(insts, head(sst), vbase, nth(1, sst), nth(2, sst))
}

/// Resolves reversed XAO chunk relocations against the final label table into an `i64-vec` of
/// `(fwd-idx, packed-rel32)` patches, failing on unknown labels or `i32` overflow.
pub fn xa_stream_resolve_rels_rev(rrels: Val, last: Val, cvbase: Val, tbl: Val, acc: Val) -> Val {
    if rrels.is_none() {
        acc.clone()
    } else {
        let rent = head(rrels);
        let fwd_idx = al_wrap((last - head(rent)));
        let el = tail(rent);
        let lbl = head(el);
        let dst = tbl.get(lbl);
        if dst.is_none() {
            panic!("{}", concat("Unknown x86 label: ", xa_gas_lbl(lbl)));
        } else {
            let nxt = al_wrap((cvbase + tail(el)));
            let rel = al_wrap((dst - nxt));
            if ((rel >= -2147483648) && (rel <= 2147483647)) {
                let pk = (288230376151711744 | (rel & 4294967295));
                xa_stream_resolve_rels_rev(tail(rrels), last, cvbase, tbl, cons(fwd_idx, cons(pk, acc)))
            } else {
                panic!("{}", concat("32-bit immediate/disp/rel out of range: ", xa_gas_lbl(lbl)));
            }
        }
    }
}

/// Resolve deferred relocations for a pre-assembled XAO cache chunk into an i64-vec of (idx, packed-rel32) patches.
pub fn xa_stream_resolve_rels(rels: Val, last: Val, cvbase: Val, tbl: Val, acc: Val) -> Val {
    if rels.is_none() {
        None.clone()
    } else if tbl.is_none() {
        panic!("{}", concat("Unknown x86 label: ", xa_gas_lbl(head(tail(head(rels))))));
    } else {
        xa_stream_resolve_rels_rev(reverse(rels), last, cvbase, tbl, None)
    }
}

/// Produce a patched (pvec rvec) pair for an XAO cached code chunk against the final global label map.
pub fn xa_stream_resolve_chunk(el: Val, tbl: Val) -> Val {
    let pvec = al_at(el, 0);
    let plen = al_at(el, 1);
    let rels = al_at(el, 2);
    let cvbase = al_at(el, 3);
    let rvec = xa_stream_resolve_rels(rels, al_wrap((plen - 1)), cvbase, tbl, None);
    vec![pvec, rvec]
}

/// Resolve one deferred streaming (label . next-vaddr) pair into a packed 4-byte rel32 chunk.
pub fn xa_stream_resolve_ref(el: Val, rem: Val, tbl: Val, out: Val) -> Val {
    let lbl = head(el);
    let dst = xa_lookup_label(lbl, tbl);
    let nxt = tail(el);
    let rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl);
    let pk = xa_pk_u32(rel);
    xa_stream_resolve_loop(rem, tbl, cons(pk, out))
}

/// Worker resolving one `(el . tbl)` chunk-relocation task in parallel.
pub fn xa_stream_resolve_chunk_task(task: Val) -> Val {
    xa_stream_resolve_chunk(head(task), tail(task))
}

/// Collect all deferred XAO/parallel chunk vectors from `revacc` into a reverse task list for parallel resolution.
pub fn xa_stream_collect_vec_tasks(revacc: Val, tbl: Val, cnt: Val, acc: Val) -> Val {
    if revacc.is_none() {
        cons(cnt, acc)
    } else {
        let el = head(revacc);
        if vecp(el) {
            xa_stream_collect_vec_tasks(tail(revacc), tbl, al_wrap((cnt + 1)), cons(cons(el, tbl), acc))
        } else {
            xa_stream_collect_vec_tasks(tail(revacc), tbl, cnt, acc)
        }
    }
}

/// Convert a list of tasks into a vector for `pmap-vec`.
pub fn xa_stream_tasks_to_vec(xs: Val) -> Val {
    if xs.is_none() {
        vec![]
    } else {
        apply(vec, xs)
    }
}

/// Reverse the streaming chunk accumulator while substituting pre-resolved chunk vectors and patching scalar rel32 refs.
pub fn xa_stream_resolve_par_loop(revacc: Val, tbl: Val, res_vec: Val, vidx: Val, out: Val) -> Val {
    if revacc.is_none() {
        out
    } else {
        let el = head(revacc);
        if pairp(el) {
            let lbl = head(el);
            let dst = xa_lookup_label(lbl, tbl);
            let nxt = tail(el);
            let rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl);
            let pk = xa_pk_u32(rel);
            xa_stream_resolve_par_loop(tail(revacc), tbl, res_vec, vidx, cons(pk, out))
        } else if vecp(el) {
            xa_stream_resolve_par_loop(tail(revacc), tbl, res_vec, al_wrap((vidx + 1)), cons(al_at(res_vec, vidx), out))
        } else {
            xa_stream_resolve_par_loop(tail(revacc), tbl, res_vec, vidx, cons(el, out))
        }
    }
}

/// Resolve code chunks into the existing forward data tail, parallelizing when at least four vectors exist.
pub fn xa_stream_resolve_all(revacc: Val, tbl: Val, out: Val) -> Val {
    let vc = xa_stream_collect_vec_tasks(revacc, tbl, 0, None);
    let cnt = head(vc);
    if (cnt >= 4) {
        let tasks = xa_stream_tasks_to_vec(reverse(tail(vc)));
        let res_vec = pmap_vec(xa_stream_resolve_chunk_task, tasks);
        xa_stream_resolve_par_loop(revacc, tbl, res_vec, 0, out)
    } else {
        xa_stream_resolve_loop(revacc, tbl, out)
    }
}

/// Reverse the streaming chunk accumulator while patching every deferred relocation and XAO chunk vector.
pub fn xa_stream_resolve_loop(revacc: Val, tbl: Val, out: Val) -> Val {
    if revacc.is_none() {
        out
    } else {
        let el = head(revacc);
        if pairp(el) {
            xa_stream_resolve_ref(el, tail(revacc), tbl, out)
        } else if vecp(el) {
            xa_stream_resolve_loop(tail(revacc), tbl, cons(xa_stream_resolve_chunk(el, tbl), out))
        } else {
            xa_stream_resolve_loop(tail(revacc), tbl, cons(el, out))
        }
    }
}

/// Finalize a streaming assembler session with .data/.bss layout, ELF64 headers, and relocation patching; a non-nil
/// `note-desc` adds the AIR JIT capability PT_NOTE (the stream must then start at `xa-elf-air-jit-code-off`).
pub fn xa_stream_finish_elf_opts(sst: Val, rtdata: Val, udata: Val, bsssize: Val, note_desc: Val) -> Val {
    let vbase = 4194304;
    let codeend = head(sst);
    let tbl1 = nth(1, sst);
    let codeacc = nth(2, sst);
    let rtnorm = xa_norm_insts(rtdata);
    let unorm = xa_norm_insts(udata);
    let dataoff = xa_page_align(codeend);
    let datavaddr = (vbase + dataoff);
    let p1rd = xa_pass1_loop(rtnorm, 0, datavaddr, tbl1);
    let rtdsz = head(p1rd);
    let p1ud = xa_pass1_loop(unorm, rtdsz, datavaddr, tail(p1rd));
    let datasz = head(p1ud);
    let tbl2 = tail(p1ud);
    let bsspad = xa_align8_pad(datasz);
    let bssvaddr = ((datavaddr + datasz) + bsspad);
    let tbl3 = xa_lbl_put("xa_bss_base", bssvaddr, tbl2);
    let entry = xa_lookup_label("_start", tbl3);
    let dmemsz = ((datasz + bsspad) + bsssize);
    let padlen = (dataoff - codeend);
    let r5a = xa_pass2_raw_loop(rtnorm, 0, datavaddr, tbl3, None);
    let r5 = xa_pass2_raw_loop(unorm, rtdsz, datavaddr, tbl3, r5a);
    let datachunks = reverse(r5);
    let bodychunks = xa_stream_resolve_all(codeacc, tbl3, xa_push_zeros_raw(padlen, datachunks));
    let note_p = (!note_desc.is_none());
    let h0 = xa_push_elf_ehdr_phnum_raw(entry, (if al_truthy(note_p) { 3 } else { 2 }), None);
    let h1 = xa_push_elf_phdr_raw(5, 0, vbase, codeend, codeend, h0);
    let h2 = xa_push_elf_phdr_raw(6, dataoff, datavaddr, datasz, dmemsz, h1);
    let h3 = (if al_truthy(note_p) { xa_push_air_jit_note_raw(vbase, note_desc, h2) } else { h2 });
    let chunks = xa_rev_prepend(h3, bodychunks);
    let totbytes = (dataoff + datasz);
    cons(totbytes, chunks)
}

/// Finalize a streaming assembler session into a plain 2-PHDR static ELF64 image.
pub fn xa_stream_finish_elf(sst: Val, rtdata: Val, udata: Val, bsssize: Val) -> Val {
    xa_stream_finish_elf_opts(sst, rtdata, udata, bsssize, None)
}

/// Finalize a streaming W^X JIT session with page-aligned user data, relocation patching, and export addresses.
pub fn xa_stream_finish_jit(sst: Val, udata: Val, jitvbase: Val) -> Val {
    let codeend = head(sst);
    let tbl1 = nth(1, sst);
    let codeacc = nth(2, sst);
    let dnorm = xa_norm_insts(udata);
    let dataoff = xa_page_align(codeend);
    let datavaddr = (jitvbase + dataoff);
    let p1d = xa_pass1_loop(dnorm, 0, datavaddr, tbl1);
    let datasz = head(p1d);
    let tbl2 = tail(p1d);
    let initaddr = xa_lookup_label("xa_init_program", tbl2);
    let expaddr = xa_lookup_label("xa_exports_table", tbl2);
    let gsaddr = xa_lookup_label("xa_user_globals_start", tbl2);
    let geaddr = xa_lookup_label("xa_user_globals_end", tbl2);
    let padlen = (dataoff - codeend);
    let r2 = xa_push_zeros_raw(padlen, codeacc);
    let r3 = xa_pass2_raw_loop(dnorm, 0, datavaddr, tbl2, r2);
    let chunks = xa_stream_resolve_loop(r3, tbl2, None);
    let totbytes = (dataoff + datasz);
    vec![totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks]
}

/// Decode cnt packed little-endian bytes from a fixnum chunk into lowercase hex text.
pub fn xa_pk_hex_loop(val: i64, cnt: i64, acc: XaIrStrList) -> String {
    if (cnt <= 0) {
        xa_join_rev(acc)
    } else {
        let b = (val & 255);
        let nxt = (val >> 8);
        xa_pk_hex_loop(nxt, al_wrap((cnt - 1)), cons(xa_hex_byte(b), acc))
    }
}

/// Hex-render an XAO i64-vec chunk while splicing patched relocation words from rvec in index order.
pub fn xa_pvec_chunk_hex_loop(pvec: Vec<i64>, plen: i64, rvec: Vec<i64>, rlen: i64, pi: i64, ri: i64, acc: XaIrStrList) -> String {
    if (pi >= plen) {
        xa_join_rev(acc)
    } else {
        let has_rel = ((ri < rlen) && (pi == al_vec_ref(rvec, ri)));
        let v = (if al_truthy(has_rel) { al_vec_ref(rvec, al_wrap((ri + 1))) } else { al_vec_ref(pvec, pi) });
        let nri = (if al_truthy(has_rel) { al_wrap((ri + 2)) } else { ri });
        let h = (if (v < 0) { xa_hex_zeros_loop((0 - v), None) } else { xa_pk_hex_loop(v, (v >> 56), None) });
        xa_pvec_chunk_hex_loop(pvec, plen, rvec, rlen, al_wrap((pi + 1)), nri, cons(h, acc))
    }
}

/// Convert any emitted chunk form (string, XAO patch vector, negative zero-run, or packed fixnum) to hex.
pub fn xa_chunk_to_hex(ch: Val) -> String {
    if stringp(ch) {
        xa_hex_ascii(ch)
    } else if vecp(ch) {
        let pvec = al_at(ch, 0);
        let rvec = al_at(ch, 1);
        xa_pvec_chunk_hex_loop(pvec, pvec.len(), rvec, rvec.len(), 0, 0, None)
    } else if (ch < 0) {
        xa_hex_zeros_loop((0 - ch), None)
    } else {
        let cnt = (ch >> 56);
        xa_pk_hex_loop(ch, cnt, None)
    }
}

/// Tail-recursively convert an entire packed ELF chunk list into one hex string.
pub fn xa_chunks_to_hex_loop(xs: Vec<Val>, acc: XaIrStrList) -> String {
    if xs.is_none() {
        xa_join_rev(acc)
    } else {
        xa_chunks_to_hex_loop(tail(xs), cons(xa_chunk_to_hex(head(xs)), acc))
    }
}

/// Assemble code/data/bss into an xa-elfres record containing the full hex-encoded ELF64 image.
pub fn xa_emit_elf_hex(codeinsts: Val, datainsts: Val, bsssize: Val) -> Val {
    let core = xa_emit_elf_core(codeinsts, datainsts, bsssize);
    let fullhex = xa_chunks_to_hex_loop(head(core), None);
    make_xa_elfres(fullhex, nth(1, core), nth(2, core), nth(3, core), nth(4, core))
}

