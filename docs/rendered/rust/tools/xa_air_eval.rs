// [Alien pure view (rust) | 475 fns, 0 structs | 33 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Homogeneous list of strings (formatted tokens, function order, CLI args).
pub type XaaeStrList = Vec<String>;

/// Homogeneous list of fixnum integers (0..255 byte lists, kind metadata, unpacked float parts).
pub type XaaeIntList = Vec<i64>;

/// Set of exited/dead arena generation ids (`gen -> bool`).
pub type XaaeGenSet = HashMap<i64, bool>;

/// Map from virtual addresses to fixnum metadata (arena generation ids or allocation byte sizes).
pub type XaaeIntMap = HashMap<i64, i64>;

/// Sparse word-addressed virtual memory and Thread Context slot map (`addr/offset -> word/val`).
pub type XaaeMemMap = HashMap<i64, Val>;

/// String-keyed metadata table (blocks, functions, data labels, SSA valtypes, CLI config).
pub type XaaeStrMap = HashMap<String, Val>;

/// Runtime SSA environment mapping string var names and symbol MV-count tags to values.
pub type XaaeEnvMap = HashMap<Val, Val>;

/// Stack of active arena frames pairing `(gen-id . owner-frame-id)`.
pub type XaaeArenaStack = Vec<(i64, i64)>;

/// Explicit tail-recursive formatter stack of `(0 . literal-str)` and `(1 . runtime-val)` entries.
pub type XaaeFmtStk = Vec<(i64, Val)>;

/// Parser result pair `(t . value)` on success or `(nil . error-msg)` on failure.
pub type XaaeParseRes = (bool, Val);

/// Homogeneous list of key-value or element pairs.
pub type XaaePairList<A, B> = Vec<(A, B)>;

/// Unary predicate function type.
pub type XaaePred<A> = Box<dyn Fn(A) -> bool>;

/// Homogeneous list of arbitrary runtime or AST values.
pub type XaaeAnyList = Vec<Val>;

/// Homogeneous flat vector of arbitrary runtime or AST values.
pub type XaaeAnyVec = Vec<Val>;

/// Self-test case outcome #(name passed-p got-str expected-str).
pub type XaaeStResult = (String, bool, String, String);

/// List of recorded self-test case outcomes.
pub type XaaeStList = Vec<XaaeStResult>;

/// Minimum signed 61-bit Alien fixnum (-2^60), lower bound for unboxed fixnum arithmetic.
pub fn xaire_fx_min() -> Val {
    -1152921504606846976
}

/// Maximum signed 61-bit Alien fixnum (2^60 - 1), upper bound before BigInt promotion.
pub fn xaire_fx_max() -> Val {
    1152921504606846975
}

/// Half-modulus (2^60) used for two's-complement sign folding of 61-bit fixnums.
pub fn xaire_fx_half() -> Val {
    1152921504606846976
}

/// Full 61-bit wraparound modulus (2^61) for h.fx.* wrapping arithmetic.
pub fn xaire_fx_mod() -> Val {
    2305843009213693952
}

/// Signed 64-bit minimum (-2^63), also used as the IEEE-754 f64->i64 overflow/NaN sentinel.
pub fn xaire_i64_min() -> Val {
    -9223372036854775808
}

/// Signed 64-bit maximum (2^63 - 1) for AIR-L i64 bounds and overflow checks.
pub fn xaire_i64_max() -> Val {
    9223372036854775807
}

/// Unsigned 64-bit sign-bit threshold (2^63) for two's-complement wrapping and f64 sign bits.
pub fn xaire_i64_half() -> Val {
    bigint("9223372036854775808")
}

/// Full 64-bit modulus (2^64) for AIR-L unsigned wrapping and high-half multiply scaling.
pub fn xaire_u64_mod() -> Val {
    bigint("18446744073709551616")
}

/// Full 32-bit modulus (2^32) for splitting 64-bit bitwise ops into fixnum-safe halves.
pub fn xaire_u32_mod() -> Val {
    4294967296
}

/// Checks whether a runtime value is a non-float integer within the signed 61-bit fixnum range.
pub fn xaire_fixnum_p(v: Val) -> bool {
    (numberp(v) && ((v >= -1152921504606846976) && (v <= 1152921504606846975)))
}

/// Wraps an arbitrary integer into signed 61-bit two's-complement range for h.fx.* ops.
pub fn xaire_fx_wrap(n: Val) -> Val {
    let r = al_mod(n, xaire_fx_mod());
    if (r >= xaire_fx_half()) {
        (r - xaire_fx_mod())
    } else {
        r
    }
}

/// Host fixnums fit in signed i64. Keep the original modulo path for boxed integers.
pub fn xaire_i64_wrap(n: Val) -> Val {
    if al_truthy(xaire_fixnum_p(n)) {
        n
    } else {
        let r = al_mod(n, xaire_u64_mod());
        if (r >= xaire_i64_half()) {
            (r - xaire_u64_mod())
        } else {
            r
        }
    }
}

/// Tail-recursive accumulator for computing 2^k in chunked 16/4/1-bit steps.
pub fn xaire_pow2_loop(k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else if (k >= 16) {
        xaire_pow2_loop((k - 16), (acc * 65536))
    } else if (k >= 4) {
        xaire_pow2_loop((k - 4), (acc * 16))
    } else {
        xaire_pow2_loop((k - 1), (acc * 2))
    }
}

/// Computes exact integer 2^k (clamping non-positive exponents to 1) for bit-width masks and shifts.
pub fn xaire_pow2(k: Val) -> Val {
    if (k <= 0) {
        1
    } else {
        xaire_pow2_loop(k, 1)
    }
}

/// Maps an AIR scalar type name to its bit width (1..64) for integer wrapping and sign/zero extension.
pub fn xaire_type_bits(ty: Val) -> i64 {
    if (ty == "i8") {
        8
    } else if (ty == "i16") {
        16
    } else if (ty == "i32") {
        32
    } else if (ty == "i64") {
        64
    } else if (ty == "f32") {
        32
    } else if (ty == "f64") {
        64
    } else if (ty == "ptr") {
        64
    } else if (ty == "val") {
        64
    } else if (ty == "b1") {
        1
    } else {
        64
    }
}

/// Computes byte size of an AIR scalar or SIMD vector type for memory alignment and stride calculations.
pub fn xaire_type_bytes(ty: Val) -> i64 {
    if stringp(ty) {
        if (ty == "i8") {
            1
        } else if (ty == "i16") {
            2
        } else if (ty == "i32") {
            4
        } else if (ty == "f32") {
            4
        } else if (ty == "b1") {
            1
        } else if ((ty == "i64") || (ty == "f64") || (ty == "ptr") || (ty == "val")) {
            8
        } else {
            8
        }
    } else if (pairp(ty) && (head(ty) == sym("vec"))) {
        (xaire_type_bytes(nth(1, ty)) * nth(2, ty))
    } else {
        8
    }
}

/// Wraps an integer into signed two's-complement range for an arbitrary AIR integer bit width.
pub fn xaire_int_wrap(n: Val, w: Val) -> Val {
    if (w == 64) {
        xaire_i64_wrap(n)
    } else {
        let m = xaire_pow2(w);
        let h = xaire_pow2((w - 1));
        let r = al_mod(n, m);
        if (r >= h) {
            (r - m)
        } else {
            r
        }
    }
}

/// Masks an integer into unsigned [0, 2^w) range for bitwise, shift, and unsigned AIR-L operations.
pub fn xaire_uwrap(n: Val, w: Val) -> Val {
    if (w == 64) {
        al_mod(n, xaire_u64_mod())
    } else {
        al_mod(n, xaire_pow2(w))
    }
}

/// Splits 64-bit values into 32-bit halves so bitwise AND/OR/XOR stay within 61-bit host fixnums.
pub fn xaire_u64_binop(a: Val, b: Val, kind: Val) -> Val {
    let ua = xaire_uwrap(a, 64);
    let ub = xaire_uwrap(b, 64);
    let m = xaire_u32_mod();
    let alo = al_mod(ua, m);
    let ahi = al_div(ua, m);
    let blo = al_mod(ub, m);
    let bhi = al_div(ub, m);
    let rlo = {
        match kind {
            0 => {
                (alo & blo)
            }
            1 => {
                (alo | blo)
            }
            _ => {
                (alo ^ blo)
            }
        }
    };
    let rhi = {
        match kind {
            0 => {
                (ahi & bhi)
            }
            1 => {
                (ahi | bhi)
            }
            _ => {
                (ahi ^ bhi)
            }
        }
    };
    ((rhi * m) + rlo)
}

/// Exact 64-bit unsigned bitwise AND implemented via 32-bit fixnum half-words.
pub fn xaire_u64_and(a: Val, b: Val) -> Val {
    xaire_u64_binop(a, b, 0)
}

/// Exact 64-bit unsigned bitwise OR implemented via 32-bit fixnum half-words.
pub fn xaire_u64_or(a: Val, b: Val) -> Val {
    xaire_u64_binop(a, b, 1)
}

/// Exact 64-bit unsigned bitwise XOR implemented via 32-bit fixnum half-words.
pub fn xaire_u64_xor(a: Val, b: Val) -> Val {
    xaire_u64_binop(a, b, 2)
}

/// Computes width-masked bitwise complement by subtracting from 2^w - 1.
pub fn xaire_u64_not(a: Val, w: Val) -> Val {
    let u = xaire_uwrap(a, w);
    let m = (if (w == 64) { xaire_u64_mod() } else { xaire_pow2(w) });
    ((m - 1) - u)
}

/// Tail-recursive bit-counting loop over an unsigned integer for l.popcnt.
pub fn xaire_popcnt_loop(u: Val, acc: Val) -> Val {
    if (u <= 0) {
        acc
    } else {
        xaire_popcnt_loop(al_div(u, 2), (acc + al_mod(u, 2)))
    }
}

/// Counts set bits in a width-masked integer for the AIR-L l.popcnt instruction.
pub fn xaire_popcnt(a: Val, w: Val) -> Val {
    xaire_popcnt_loop(xaire_uwrap(a, w), 0)
}

/// Tail-recursive bit-length counter used by l.clz and dyadic float normalization.
pub fn xaire_bitlen_loop(u: Val, acc: Val) -> Val {
    if (u <= 0) {
        acc
    } else {
        xaire_bitlen_loop(al_div(u, 2), (acc + 1))
    }
}

/// Counts leading zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.clz.
pub fn xaire_clz64(a: Val) -> Val {
    let u = xaire_uwrap(a, 64);
    if (u == 0) {
        64
    } else {
        (64 - xaire_bitlen_loop(u, 0))
    }
}

/// Tail-recursive trailing-zero counter that halts at the lowest set bit.
pub fn xaire_ctz_loop(u: Val, acc: Val) -> Val {
    if ((u <= 0) || (al_mod(u, 2) == 1)) {
        acc
    } else {
        xaire_ctz_loop(al_div(u, 2), (acc + 1))
    }
}

/// Counts trailing zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.ctz.
pub fn xaire_ctz64(a: Val) -> Val {
    let u = xaire_uwrap(a, 64);
    if (u == 0) {
        64
    } else {
        xaire_ctz_loop(u, 0)
    }
}

/// Tail-recursive byte-reversal loop shifting one octet per step for l.bswap.
pub fn xaire_bswap_loop(u: Val, nbytes: Val, acc: Val) -> Val {
    if (nbytes <= 0) {
        acc
    } else {
        xaire_bswap_loop(al_div(u, 256), (nbytes - 1), ((acc * 256) + al_mod(u, 256)))
    }
}

/// Reverses byte order of a w-bit integer and re-wraps as signed for AIR-L l.bswap.
pub fn xaire_bswap(a: Val, w: Val) -> Val {
    let nb = al_div(w, 8);
    xaire_int_wrap(xaire_bswap_loop(xaire_uwrap(a, w), nb, 0), w)
}

/// Performs 32-bit right rotation modulo 32, wrapping signed only when the destination width is i32.
pub fn xaire_rotr32(a: Val, k: Val, w: Val) -> Val {
    let u = xaire_uwrap(a, 32);
    let r = al_mod(k, 32);
    let res = if (r == 0) {
        u
    } else {
        {
            let p = xaire_pow2(r);
            let p2 = xaire_pow2((32 - r));
            let lo = al_mod(u, p);
            let hi = al_div(u, p);
            ((lo * p2) + hi)
        }
    };
    if (w == 32) {
        xaire_int_wrap(res, 32)
    } else {
        res
    }
}

/// Truncated-toward-zero integer division matching x86-64 IDIV/AIR-L l.sdiv semantics.
pub fn xaire_trunc_div(a: Val, b: Val) -> Val {
    let neg = (!((a < 0) == (b < 0)));
    let aa = (if (a < 0) { (0 - a) } else { a });
    let bb = (if (b < 0) { (0 - b) } else { b });
    let q = al_div(aa, bb);
    if al_truthy(neg) {
        (0 - q)
    } else {
        q
    }
}

/// Truncated-toward-zero integer remainder whose sign matches the dividend for AIR-L l.srem.
pub fn xaire_trunc_rem(a: Val, b: Val) -> Val {
    (a - (xaire_trunc_div(a, b) * b))
}

/// Tail-recursive counter for computing proper-list length without host stack growth.
pub fn xaire_list_len_loop<A>(xs: Vec<A>, n: i64) -> i64 {
    if xs.is_none() {
        n
    } else {
        xaire_list_len_loop(tail(xs), al_wrap((n + 1)))
    }
}

/// Computes the length of a proper list in O(n) tail-recursively.
pub fn xaire_list_len<A>(xs: Vec<A>) -> i64 {
    xaire_list_len_loop(xs, 0)
}

/// Verifies that a host value is a nil-terminated proper list (rejecting dotted pairs).
pub fn xaire_proper_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xaire_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Tail-recursively reverses a prefix list onto a tail list.
pub fn xaire_rev_append<A>(rxs: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if rxs.is_none() {
        tail_2
    } else {
        xaire_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Tail-recursive list concatenation built on reverse and xaire-rev-append.
pub fn xaire_append<A>(xs: Vec<A>, ys: Vec<A>) -> Vec<A> {
    xaire_rev_append(reverse(xs), ys)
}

/// Tail-recursive loop rebuilding a list with one indexed element replaced.
pub fn xaire_list_set_loop<A>(xs: Vec<A>, idx: i64, v: A, i: i64, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xaire_list_set_loop(tail(xs), idx, v, (i + 1), cons((if (i == idx) { v } else { head(xs) }), acc))
    }
}

/// Functional indexed update for struct field lists without mutating host state.
pub fn xaire_list_set<A>(xs: Vec<A>, idx: i64, v: A) -> Vec<A> {
    xaire_list_set_loop(xs, idx, v, 0, None)
}

/// Tail-recursively checks whether every element of a list satisfies an effect-polymorphic unary predicate.
// !caps: !e
pub fn xaire_list_every<A>(pred: impl Fn(A) -> bool, xs: Vec<A>) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(pred(head(xs))) {
        xaire_list_every(pred, tail(xs))
    } else {
        None
    }
}

/// Tail-recursively maps an effect-polymorphic unary function over a list, preserving element order.
// !caps: !e
pub fn xaire_list_map_loop<A, B>(f: impl Fn(A) -> B, xs: Vec<A>, acc: Vec<B>) -> Vec<B> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xaire_list_map_loop(f, tail(xs), cons(f(head(xs)), acc))
    }
}

/// Tail-recursive loop interspersing single spaces between string fragments.
pub fn xaire_join_sp_loop(xs: XaaeStrList, acc: XaaeStrList) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let nxt = tail(xs);
        if nxt.is_none() {
            bytes_concat(reverse(cons(head(xs), acc)))
        } else {
            xaire_join_sp_loop(nxt, cons(" ", cons(head(xs), acc)))
        }
    }
}

/// Joins a list of formatted strings with spaces for multi-value and trap output.
pub fn xaire_join_sp(xs: XaaeStrList) -> String {
    if xs.is_none() {
        ""
    } else {
        xaire_join_sp_loop(xs, None)
    }
}

/// Decodes an ASCII hex digit code point to 0..15, returning -1 on invalid characters.
pub fn xaire_hex_val(cc: i64) -> i64 {
    if ((cc >= 48) && (cc <= 57)) {
        al_wrap((cc - 48))
    } else if ((cc >= 97) && (cc <= 102)) {
        al_wrap((cc - 87))
    } else if ((cc >= 65) && (cc <= 70)) {
        al_wrap((cc - 55))
    } else {
        -1
    }
}

/// Tail-recursive hex accumulator returning nil if any character is non-hexadecimal.
pub fn xaire_parse_hex_loop(s: String, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let d = xaire_hex_val(al_at(s, i));
        if (d < 0) {
            None
        } else {
            xaire_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))
        }
    }
}

/// Parses an unsigned hexadecimal string for #x... IEEE-754 bit-pattern float literals.
pub fn xaire_parse_hex(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else {
        xaire_parse_hex_loop(s, 0, n, 0)
    }
}

/// Checks that every character in a string slice is an ASCII decimal digit.
pub fn xaire_all_digits_p(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else {
        let cc = al_at(s, i);
        if ((cc >= 48) && (cc <= 57)) {
            xaire_all_digits_p(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Safely parses an optional-sign decimal integer string (e.g., --fuel), returning nil on invalid text.
pub fn xaire_parse_int_str(s: String) -> Val {
    let n = s.len();
    if (n == 0) {
        None
    } else if ((n > 1) && (al_at(s, 0) == 45) && al_truthy(xaire_all_digits_p(s, 1, n))) {
        (s as i64)
    } else if al_truthy(xaire_all_digits_p(s, 0, n)) {
        (s as i64)
    } else {
        None
    }
}

/// Converts a nibble 0..15 to its lowercase ASCII hexadecimal single-byte string.
pub fn xaire_hex_digit_ch(d: i64) -> String {
    if (d < 10) {
        bytes_byte(al_wrap((48 + d)))
    } else {
        bytes_byte(al_wrap((87 + d)))
    }
}

/// Tail-recursive unsigned integer to lowercase hex digit accumulator.
pub fn xaire_to_hex_loop(u: Val, acc: XaaeStrList) -> String {
    if (u == 0) {
        if acc.is_none() {
            "0"
        } else {
            bytes_concat(acc)
        }
    } else {
        xaire_to_hex_loop(al_div(u, 16), cons(xaire_hex_digit_ch(al_mod(u, 16)), acc))
    }
}

/// Formats a 64-bit unsigned address or value in lowercase hexadecimal for diagnostics and ptr printing.
pub fn xaire_to_hex(u: Val) -> String {
    xaire_to_hex_loop(xaire_uwrap(u, 64), None)
}

/// Normalizes an AIR symbol or string token to a non-empty identifier string (lowercasing strings).
pub fn xaire_ident_str(x: Val) -> Option<String> {
    if symbolp(x) {
        let s = symbol_to_string(x);
        if (s.len() > 0) {
            s
        } else {
            None
        }
    } else if stringp(x) {
        if (x.len() > 0) {
            string_downcase(x)
        } else {
            None
        }
    } else {
        None
    }
}

/// Extracts a valid AIR SSA variable or parameter identifier, rejecting the reserved boolean symbol t.
pub fn xaire_val_ident_str(x: Val) -> Option<String> {
    let s = xaire_ident_str(x);
    if (s.is_none() || (s == "t")) {
        None
    } else {
        s
    }
}

/// Converts a host list to a host vector, handling the empty-list case cleanly.
pub fn xaire_list_to_vec<A>(xs: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        vec![]
    } else {
        apply(vec, xs)
    }
}

/// Tail-recursive reverse-index traversal converting a host vector into a list.
pub fn xaire_vec_to_list_loop<A>(v: Vec<A>, i: i64, acc: Vec<A>) -> Vec<A> {
    if (i < 0) {
        acc
    } else {
        xaire_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_vec_ref(v, i), acc))
    }
}

/// Materializes a host vector's elements as a list for uniform traversal and formatting.
pub fn xaire_vec_to_list<A>(v: Vec<A>) -> Vec<A> {
    xaire_vec_to_list_loop(v, al_wrap((v.len() - 1)), None)
}

/// Constant f64 value 2^64 used to accelerate large-exponent ldexp scaling.
pub fn xaire_f64_two64() -> f64 {
    (f64(4294967296) * f64(4294967296))
}

/// Constructs IEEE-754 negative zero (-0.0) to preserve signed-zero rounding rules.
pub fn xaire_f64_neg_zero() -> f64 {
    (f64(0) * f64(-1))
}

/// Constructs a canonical IEEE-754 quiet NaN via 0.0 / 0.0.
pub fn xaire_f64_nan() -> f64 {
    (f64(0) / f64(0))
}

/// Constructs IEEE-754 positive infinity (+inf).
pub fn xaire_f64_inf() -> f64 {
    f64("inf")
}

/// Constructs IEEE-754 negative infinity (-inf).
pub fn xaire_f64_ninf() -> f64 {
    f64("-inf")
}

/// Tests IEEE-754 NaN via reflexivity failure (x != x).
pub fn xaire_f64_nan_p(x: f64) -> bool {
    (!(x == x))
}

/// Distinguishes -0.0 from +0.0 using the sign of 1.0 / x.
pub fn xaire_f64_neg_zero_p(x: f64) -> bool {
    ((x == f64(0)) && ((f64(1) / x) < f64(0)))
}

/// Tail-recursive power-of-two scaling (x * 2^k) in 64-bit and 1-bit steps without libm.
pub fn xaire_f64_ldexp(x: f64, k: i64) -> f64 {
    if (k == 0) {
        x
    } else if (k >= 64) {
        xaire_f64_ldexp((x * xaire_f64_two64()), (k - 64))
    } else if (k >= 1) {
        xaire_f64_ldexp((x * f64(2)), (k - 1))
    } else if (k <= -64) {
        xaire_f64_ldexp((x / xaire_f64_two64()), (k + 64))
    } else {
        xaire_f64_ldexp((x / f64(2)), (k + 1))
    }
}

/// Decodes a raw 64-bit IEEE-754 bit pattern (normals, subnormals, inf, NaN, -0.0) into an f64.
pub fn xaire_bits_to_f64(u64: Val) -> f64 {
    let u = xaire_uwrap(u64, 64);
    let sign = al_div(u, xaire_i64_half());
    let rem1 = al_mod(u, xaire_i64_half());
    let p52 = 4503599627370496;
    let exp = al_div(rem1, p52);
    let frac = al_mod(rem1, p52);
    let mag = (if (exp == 2047) { (if (frac == 0) { xaire_f64_inf() } else { xaire_f64_nan() }) } else { (if (exp == 0) { (if (frac == 0) { f64(0) } else { xaire_f64_ldexp(f64(frac), -1074) }) } else { xaire_f64_ldexp(f64((p52 + frac)), (exp - 1075)) }) });
    if al_truthy(xaire_f64_nan_p(mag)) {
        mag
    } else if (sign == 1) {
        (mag * f64(-1))
    } else {
        mag
    }
}

/// Normalizes a positive f64 into [2^52, 2^53) while tracking its biased IEEE-754 exponent.
pub fn xaire_f64_scale_step(ax: f64, e: i64, lo: f64, hi: f64) -> (f64, i64) {
    if (ax < lo) {
        xaire_f64_scale_step((ax * f64(2)), (e - 1), lo, hi)
    } else if (!(ax < hi)) {
        xaire_f64_scale_step((ax / f64(2)), (e + 1), lo, hi)
    } else {
        cons(ax, e)
    }
}

/// Encodes an f64 into its exact 64-bit IEEE-754 bit pattern (canonical qNaN for NaN, preserving -0.0).
pub fn xaire_f64_to_bits(x: f64) -> Val {
    if al_truthy(xaire_f64_nan_p(x)) {
        9221120237041090560
    } else if (x == xaire_f64_inf()) {
        9218868437227405312
    } else if (x == xaire_f64_ninf()) {
        bigint("18442240474082181120")
    } else if (x == f64(0)) {
        if al_truthy(xaire_f64_neg_zero_p(x)) {
            xaire_i64_half()
        } else {
            0
        }
    } else {
        let sign = (if (x < f64(0)) { 1 } else { 0 });
        let ax = (if (sign == 1) { (x * f64(-1)) } else { x });
        let p52 = 4503599627370496;
        let min_norm = xaire_f64_ldexp(f64(1), -1022);
        let sign_bit = (sign * xaire_i64_half());
        if (ax < min_norm) {
            let frac = f64_to_int(xaire_f64_ldexp(ax, 1074));
            (sign_bit + frac)
        } else {
            let lo = f64(p52);
            let hi = f64((p52 * 2));
            let sc = xaire_f64_scale_step(ax, 1075, lo, hi);
            let mant = f64_to_int(head(sc));
            let exp = tail(sc);
            let frac = (mant - p52);
            (sign_bit + ((exp * p52) + frac))
        }
    }
}

/// Decodes a 32-bit IEEE-754 binary32 bit pattern into an exact f64 representation.
pub fn xaire_bits32_to_f64(u32: Val) -> f64 {
    let u = xaire_uwrap(u32, 32);
    let p31 = 2147483648;
    let p23 = 8388608;
    let sign = al_div(u, p31);
    let rem1 = al_mod(u, p31);
    let exp = al_div(rem1, p23);
    let frac = al_mod(rem1, p23);
    let mag = (if (exp == 255) { (if (frac == 0) { xaire_f64_inf() } else { xaire_f64_nan() }) } else { (if (exp == 0) { (if (frac == 0) { f64(0) } else { xaire_f64_ldexp(f64(frac), -149) }) } else { xaire_f64_ldexp(f64((p23 + frac)), (exp - 150)) }) });
    if al_truthy(xaire_f64_nan_p(mag)) {
        mag
    } else if (sign == 1) {
        (mag * f64(-1))
    } else {
        mag
    }
}

/// Rounds an f64 to IEEE-754 binary32 bits using exact round-to-nearest-even across normal and subnormal ranges.
pub fn xaire_f64_to_bits32(x: f64) -> i64 {
    if al_truthy(xaire_f64_nan_p(x)) {
        2143289344
    } else if (x == xaire_f64_inf()) {
        2139095040
    } else if (x == xaire_f64_ninf()) {
        4286578688
    } else if (x == f64(0)) {
        if al_truthy(xaire_f64_neg_zero_p(x)) {
            2147483648
        } else {
            0
        }
    } else {
        let u64 = xaire_f64_to_bits(x);
        let p52 = 4503599627370496;
        let sign = al_div(u64, xaire_i64_half());
        let rem1 = al_mod(u64, xaire_i64_half());
        let exp64 = al_div(rem1, p52);
        let frac64 = al_mod(rem1, p52);
        let mant53 = (p52 + frac64);
        let e64 = (exp64 - 1075);
        let sb32 = (sign * 2147483648);
        if (e64 <= -203) {
            sb32
        } else {
            let shift = (-126 - (e64 + 52));
            let total_r = (if (shift > 0) { (29 + shift) } else { 29 });
            let den = xaire_pow2(total_r);
            let q = al_div(mant53, den);
            let rem = al_mod(mant53, den);
            let half = al_div(den, 2);
            let up = ((rem > half) || ((rem == half) && (al_mod(q, 2) == 1)));
            let q1 = (if al_truthy(up) { (q + 1) } else { q });
            if (shift > 0) {
                if (q1 >= 8388608) {
                    (sb32 + 8388608)
                } else {
                    (sb32 + q1)
                }
            } else {
                let exp32 = ((exp64 - 896) + (if (q1 >= 16777216) { 1 } else { 0 }));
                let q2 = (if (q1 >= 16777216) { al_div(q1, 2) } else { q1 });
                if (exp32 >= 255) {
                    (sb32 + 2139095040)
                } else {
                    (sb32 + ((exp32 * 8388608) + (q2 - 8388608)))
                }
            }
        }
    }
}

/// Rounds an f64 value to single-precision binary32 semantics via binary32 bit round-trip.
pub fn xaire_round_f32(x: f64) -> f64 {
    xaire_bits32_to_f64(xaire_f64_to_bits32(x))
}

/// Implements AIR-L l.cvt.i64.f64 truncating toward zero and returning INT64_MIN on NaN, inf, or |x| >= 2^63.
pub fn xaire_cvt_f64_to_i64(x: f64) -> Val {
    let u = xaire_f64_to_bits(x);
    let p52 = 4503599627370496;
    let sign = al_div(u, xaire_i64_half());
    let rem1 = al_mod(u, xaire_i64_half());
    let exp = al_div(rem1, p52);
    let frac = al_mod(rem1, p52);
    if (exp == 2047) {
        xaire_i64_min()
    } else if (exp < 1023) {
        0
    } else {
        let ub = (exp - 1023);
        if (ub >= 63) {
            xaire_i64_min()
        } else {
            let m = (p52 + frac);
            let mag = (if (ub >= 52) { (m * xaire_pow2((ub - 52))) } else { al_div(m, xaire_pow2((52 - ub))) });
            if (sign == 1) {
                (0 - mag)
            } else {
                mag
            }
        }
    }
}

/// Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) to binary64 round-to-nearest-even.
pub fn xaire_round_dyadic_f64(mag: Val, exp: i64, sign: i64) -> f64 {
    if (mag == 0) {
        if (sign == 1) {
            xaire_f64_neg_zero()
        } else {
            f64(0)
        }
    } else {
        let bl = xaire_bitlen_loop(mag, 0);
        let sh = (bl - 53);
        let e_top = (exp + (bl - 1));
        if (e_top > 1023) {
            if (sign == 1) {
                xaire_f64_ninf()
            } else {
                xaire_f64_inf()
            }
        } else if (e_top < -1075) {
            if (sign == 1) {
                xaire_f64_neg_zero()
            } else {
                f64(0)
            }
        } else {
            let sh1 = (if (e_top < -1022) { (-1074 - exp) } else { sh });
            let mant = if (sh1 <= 0) {
                (mag * xaire_pow2((0 - sh1)))
            } else {
                {
                    let d = xaire_pow2(sh1);
                    let q = al_div(mag, d);
                    let rem = al_mod(mag, d);
                    let half = al_div(d, 2);
                    let up = ((rem > half) || ((rem == half) && (al_mod(q, 2) == 1)));
                    if al_truthy(up) {
                        (q + 1)
                    } else {
                        q
                    }
                }
            };
            let exp1 = (exp + sh1);
            let p52 = 4503599627370496;
            let p53 = 9007199254740992;
            let norm_mant = (if (mant >= p53) { al_div(mant, 2) } else { mant });
            let norm_exp = (if (mant >= p53) { (exp1 + 1) } else { exp1 });
            let top_e = (norm_exp + 52);
            if (top_e > 1023) {
                if (sign == 1) {
                    xaire_f64_ninf()
                } else {
                    xaire_f64_inf()
                }
            } else if (norm_mant < p52) {
                xaire_bits_to_f64(((sign * xaire_i64_half()) + norm_mant))
            } else {
                let biased = (top_e + 1023);
                xaire_bits_to_f64(((sign * xaire_i64_half()) + ((biased * p52) + (norm_mant - p52))))
            }
        }
    }
}

/// Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) directly to binary32 without double rounding.
pub fn xaire_round_dyadic_f32(mag: Val, exp: i64, sign: i64) -> f64 {
    if (mag == 0) {
        if (sign == 1) {
            xaire_f64_neg_zero()
        } else {
            f64(0)
        }
    } else {
        let bl = xaire_bitlen_loop(mag, 0);
        let sh = (bl - 24);
        let e_top = (exp + (bl - 1));
        if (e_top > 127) {
            if (sign == 1) {
                xaire_f64_ninf()
            } else {
                xaire_f64_inf()
            }
        } else if (e_top < -150) {
            if (sign == 1) {
                xaire_f64_neg_zero()
            } else {
                f64(0)
            }
        } else {
            let sh1 = (if (e_top < -126) { (-149 - exp) } else { sh });
            let mant = if (sh1 <= 0) {
                (mag * xaire_pow2((0 - sh1)))
            } else {
                {
                    let d = xaire_pow2(sh1);
                    let q = al_div(mag, d);
                    let rem = al_mod(mag, d);
                    let half = al_div(d, 2);
                    let up = ((rem > half) || ((rem == half) && (al_mod(q, 2) == 1)));
                    if al_truthy(up) {
                        (q + 1)
                    } else {
                        q
                    }
                }
            };
            let exp1 = (exp + sh1);
            let p23 = 8388608;
            let p24 = 16777216;
            let norm_mant = (if (mant >= p24) { al_div(mant, 2) } else { mant });
            let norm_exp = (if (mant >= p24) { (exp1 + 1) } else { exp1 });
            let top_e = (norm_exp + 23);
            if (top_e > 127) {
                if (sign == 1) {
                    xaire_f64_ninf()
                } else {
                    xaire_f64_inf()
                }
            } else if (norm_mant < p23) {
                xaire_bits32_to_f64(((sign * 2147483648) + norm_mant))
            } else {
                let biased = (top_e + 127);
                xaire_bits32_to_f64(((sign * 2147483648) + ((biased * p23) + (norm_mant - p23))))
            }
        }
    }
}

/// Unpacks a finite f64 into exact integer components (list sign significand exponent) for software FMA.
pub fn xaire_f64_unpack_fin(x: f64) -> XaaeIntList {
    let u = xaire_f64_to_bits(x);
    let p52 = 4503599627370496;
    let sign = al_div(u, xaire_i64_half());
    let rem1 = al_mod(u, xaire_i64_half());
    let exp = al_div(rem1, p52);
    let frac = al_mod(rem1, p52);
    if ((exp == 0) && (frac == 0)) {
        vec![sign, 0, 0]
    } else if (exp == 0) {
        vec![sign, frac, -1074]
    } else {
        vec![sign, (p52 + frac), (exp - 1075)]
    }
}

/// Computes single-rounding IEEE-754 fused multiply-add (a*b + c) for f64/f32 using exact BigInt arithmetic and sticky bits.
pub fn xaire_fma_core(a: f64, b: f64, c: f64, is_f32: bool) -> f64 {
    if (al_truthy(xaire_f64_nan_p(a)) ||
        al_truthy(xaire_f64_nan_p(b)) ||
        al_truthy(xaire_f64_nan_p(c))) {
        xaire_f64_nan()
    } else if ((a == xaire_f64_inf()) ||
        (a == xaire_f64_ninf()) ||
        (b == xaire_f64_inf()) ||
        (b == xaire_f64_ninf())) {
        if ((a == f64(0)) || (b == f64(0))) {
            xaire_f64_nan()
        } else {
            let p = (a * b);
            let pneg = (p < f64(0));
            if ((c == xaire_f64_inf()) && al_truthy(pneg)) {
                xaire_f64_nan()
            } else if ((c == xaire_f64_ninf()) && (!al_truthy(pneg))) {
                xaire_f64_nan()
            } else {
                p
            }
        }
    } else if ((c == xaire_f64_inf()) || (c == xaire_f64_ninf())) {
        c
    } else {
        let ua = xaire_f64_unpack_fin(a);
        let ub = xaire_f64_unpack_fin(b);
        let uc = xaire_f64_unpack_fin(c);
        let sa = nth(0, ua);
        let ma = nth(1, ua);
        let ea = nth(2, ua);
        let sb = nth(0, ub);
        let mb = nth(1, ub);
        let eb = nth(2, ub);
        let sc = nth(0, uc);
        let mc = nth(1, uc);
        let ec = nth(2, uc);
        let psign = (if (sa == sb) { 0 } else { 1 });
        let pmag = (ma * mb);
        let pexp = (ea + eb);
        if ((pmag == 0) && (mc == 0)) {
            if ((psign == 1) && (sc == 1)) {
                xaire_f64_neg_zero()
            } else {
                f64(0)
            }
        } else if (pmag == 0) {
            if al_truthy(is_f32) {
                xaire_round_f32(c)
            } else {
                c
            }
        } else if (mc == 0) {
            if al_truthy(is_f32) {
                xaire_round_dyadic_f32(pmag, pexp, psign)
            } else {
                xaire_round_dyadic_f64(pmag, pexp, psign)
            }
        } else {
            let p_signed = (if (psign == 1) { (0 - pmag) } else { pmag });
            let c_signed = (if (sc == 1) { (0 - mc) } else { mc });
            let diff = (pexp - ec);
            if (diff > 120) {
                let sh = (diff - 120);
                let d = xaire_pow2(sh);
                let c_hi = xaire_trunc_div(c_signed, d);
                let c_stk = (if (al_mod(c_signed, d) == 0) { 0 } else { (if (c_signed < 0) { -1 } else { 1 }) });
                let p_sc = (p_signed * xaire_pow2(120));
                let tot = (p_sc + (c_hi + c_stk));
                let tsign = (if (tot < 0) { 1 } else { 0 });
                let tmag = (if (tot < 0) { (0 - tot) } else { tot });
                if (tot == 0) {
                    f64(0)
                } else if al_truthy(is_f32) {
                    xaire_round_dyadic_f32(tmag, (pexp - 120), tsign)
                } else {
                    xaire_round_dyadic_f64(tmag, (pexp - 120), tsign)
                }
            } else if (diff < -120) {
                let sh = (-120 - diff);
                let d = xaire_pow2(sh);
                let p_hi = xaire_trunc_div(p_signed, d);
                let p_stk = (if (al_mod(p_signed, d) == 0) { 0 } else { (if (p_signed < 0) { -1 } else { 1 }) });
                let c_sc = (c_signed * xaire_pow2(120));
                let tot = (c_sc + (p_hi + p_stk));
                let tsign = (if (tot < 0) { 1 } else { 0 });
                let tmag = (if (tot < 0) { (0 - tot) } else { tot });
                if (tot == 0) {
                    f64(0)
                } else if al_truthy(is_f32) {
                    xaire_round_dyadic_f32(tmag, (ec - 120), tsign)
                } else {
                    xaire_round_dyadic_f64(tmag, (ec - 120), tsign)
                }
            } else {
                let base_e = (if (pexp < ec) { pexp } else { ec });
                let p_sc = (p_signed * xaire_pow2((pexp - base_e)));
                let c_sc = (c_signed * xaire_pow2((ec - base_e)));
                let tot = (p_sc + c_sc);
                if (tot == 0) {
                    f64(0)
                } else {
                    let tsign = (if (tot < 0) { 1 } else { 0 });
                    let tmag = (if (tot < 0) { (0 - tot) } else { tot });
                    if al_truthy(is_f32) {
                        xaire_round_dyadic_f32(tmag, base_e, tsign)
                    } else {
                        xaire_round_dyadic_f64(tmag, base_e, tsign)
                    }
                }
            }
        }
    }
}

/// Double-precision single-rounding FMA wrapper for AIR-L l.fma and SIMD f64 v.fma.
pub fn xaire_f64_fma(a: f64, b: f64, c: f64) -> f64 {
    xaire_fma_core(a, b, c, None)
}

/// Single-precision single-rounding FMA wrapper avoiding double rounding via direct binary32 rounding.
pub fn xaire_f32_fma(a: f64, b: f64, c: f64) -> f64 {
    xaire_fma_core(a, b, c, true)
}

/// Evaluates ordered and unordered IEEE-754 floating-point comparison predicates for AIR-L l.fcmp.
pub fn xaire_fcmp(pred: String, a: f64, b: f64) -> bool {
    let ord = ((a == a) && (b == b));
    if ((pred == "eq") || (pred == "oeq") || (pred == "==")) {
        (if al_truthy(ord) { (a == b) } else { None })
    } else if ((pred == "ne") || (pred == "une") || (pred == "!=")) {
        ((!al_truthy(ord)) || (!(a == b)))
    } else if (pred == "one") {
        (if al_truthy(ord) { (!(a == b)) } else { None })
    } else if (pred == "ueq") {
        ((!al_truthy(ord)) || (a == b))
    } else if ((pred == "lt") || (pred == "olt") || (pred == "<")) {
        (if al_truthy(ord) { (a < b) } else { None })
    } else if ((pred == "le") || (pred == "ole") || (pred == "<=")) {
        (if al_truthy(ord) { ((a < b) || (a == b)) } else { None })
    } else if ((pred == "gt") || (pred == "ogt") || (pred == ">")) {
        (if al_truthy(ord) { (a > b) } else { None })
    } else if ((pred == "ge") || (pred == "oge") || (pred == ">=")) {
        (if al_truthy(ord) { ((a > b) || (a == b)) } else { None })
    } else if (pred == "ult") {
        ((!al_truthy(ord)) || (a < b))
    } else if (pred == "ule") {
        ((!al_truthy(ord)) || ((a < b) || (a == b)))
    } else if (pred == "ugt") {
        ((!al_truthy(ord)) || (a > b))
    } else if (pred == "uge") {
        ((!al_truthy(ord)) || ((a > b) || (a == b)))
    } else if (pred == "ord") {
        ord
    } else if (pred == "uno") {
        (!al_truthy(ord))
    } else {
        (if al_truthy(ord) { (a == b) } else { None })
    }
}

/// Wraps a signed 64-bit wrapped integer as a tagged AIR-L raw i64 runtime value.
pub fn xaire_mk_i64(n: Val) -> Val {
    vec![sym("xaire-i64"), xaire_i64_wrap(n)]
}

/// Wraps an integer masked to the signed bit width of an AIR integer type as a raw i64 value.
pub fn xaire_mk_int_typed(n: Val, ty: Val) -> Val {
    vec![sym("xaire-i64"), xaire_int_wrap(n, xaire_type_bits(ty))]
}

/// Wraps an unboxed host f64 as a tagged AIR-L raw float value.
pub fn xaire_mk_f64(x: Val) -> Val {
    vec![sym("xaire-f64"), x]
}

/// Wraps an unsigned 64-bit address as a tagged AIR-L raw pointer value.
pub fn xaire_mk_ptr(addr: Val) -> Val {
    vec![sym("xaire-ptr"), xaire_uwrap(addr, 64)]
}

/// Wraps a boolean condition as a tagged AIR b1 value using pre-allocated singleton pairs.
pub fn xaire_mk_b1(b: Val) -> Val {
    if b.is_none() {
        vec![sym("xaire-b1"), None]
    } else {
        vec![sym("xaire-b1"), true]
    }
}

/// Constructs a tagged SIMD vector value pairing its element type name with a list of raw lane values.
pub fn xaire_mk_vec(ety: Val, elems: Val) -> Val {
    vec![sym("xaire-vec"), ety, elems]
}

/// Constructs a tagged AIR-L heap reference pairing a 64-bit aligned base address with a 3-bit Alien value tag.
pub fn xaire_mk_href(addr: Val, tag: Val) -> Val {
    vec![sym("xaire-href"), xaire_uwrap(addr, 64), tag]
}

/// Constructs a tagged AIR-H closure value holding the target function name and captured environment list.
pub fn xaire_mk_clo(fn_name: Val, caps: Val) -> Val {
    vec![sym("xaire-clo"), fn_name, caps]
}

/// Constructs a tagged AIR-H struct value pairing its kind name with an ordered field list.
pub fn xaire_mk_struct(kind: Val, fields: Val) -> Val {
    vec![sym("xaire-struct"), kind, fields]
}

/// Wraps an arena-allocated value with its generation id so use-after-free can be detected after arena exit.
pub fn xaire_mk_aobj(gen: Val, payload: Val) -> Val {
    vec![sym("xaire-aobj"), gen, payload]
}

/// Checks whether a runtime value is an internal tagged record with a specific symbol head.
pub fn xaire_tag_head_p(v: Val, tag: Symbol) -> bool {
    (pairp(v) && al_eq(head(v), tag))
}

/// Recognizes unboxed AIR-L raw values (i64, f64, ptr, b1, SIMD vec) distinct from boxed val objects.
pub fn xaire_raw_p(v: Val) -> bool {
    (
        pairp(v) &&
        (
            al_eq(head(v), sym("xaire-i64")) ||
            (
                al_eq(head(v), sym("xaire-f64")) ||
                (
                    al_eq(head(v), sym("xaire-ptr")) ||
                    (al_eq(head(v), sym("xaire-b1")) || al_eq(head(v), sym("xaire-vec")))
                )
            )
        )
    )
}

/// Wraps a closure thunk as an interpreter future value for `rt_b_future`/`rt_b_force`.
pub fn xaire_mk_fut(clo: Val) -> Val {
    vec![sym("xaire-fut"), clo]
}

/// Recognizes interpreter-internal boxed wrapper records that must not be treated as user cons pairs.
pub fn xaire_special_val_p(v: Val) -> bool {
    (
        pairp(v) &&
        (
            al_eq(head(v), sym("xaire-href")) ||
            (
                al_eq(head(v), sym("xaire-clo")) ||
                (
                    al_eq(head(v), sym("xaire-fut")) ||
                    (
                        al_eq(head(v), sym("xaire-struct")) ||
                        (al_eq(head(v), sym("xaire-aobj")) || al_eq(head(v), sym("xaire-hamt-fallback")))
                    )
                )
            )
        )
    )
}

/// Extracts an integer from raw i64/ptr/b1 or boxed integer values for permissive AIR-L integer consumers.
pub fn xaire_unwrap_int(v: Val) -> Val {
    if al_truthy(xaire_tag_head_p(v, sym("xaire-i64"))) {
        nth(1, v)
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-ptr"))) {
        nth(1, v)
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-b1"))) {
        if al_truthy(nth(1, v)) {
            1
        } else {
            0
        }
    } else if numberp(v) {
        v
    } else {
        None
    }
}

/// Extracts an integer only from raw i64 or boxed integer values, rejecting pointers and b1 booleans.
pub fn xaire_unwrap_strict_int(v: Val) -> Val {
    if al_truthy(xaire_tag_head_p(v, sym("xaire-i64"))) {
        nth(1, v)
    } else if numberp(v) {
        v
    } else {
        None
    }
}

/// Extracts a host f64 from either a raw xaire-f64 wrapper or a boxed host f64.
pub fn xaire_unwrap_f64(v: Val) -> Val {
    if al_truthy(xaire_tag_head_p(v, sym("xaire-f64"))) {
        nth(1, v)
    } else if f64p(v) {
        v
    } else {
        None
    }
}

/// Interprets a b1, raw i64 (nonzero), or boxed val (non-nil) as a branch/select truth value.
pub fn xaire_b1_true_p(v: Val) -> bool {
    if pairp(v) {
        let h = head(v);
        if al_eq(h, sym("xaire-b1")) {
            (!head(tail(v)).is_none())
        } else if al_eq(h, sym("xaire-i64")) {
            (!(head(tail(v)) == 0))
        } else {
            true
        }
    } else {
        (!v.is_none())
    }
}

/// Dereference arena wrapper (checking dead_gens). Returns (values ok v-or-trap).
pub fn xaire_deref(v: Val, dead_gens: XaaeGenSet) -> (bool, Val) {
    if (pairp(v) && al_eq(head(v), sym("xaire-aobj"))) {
        let gen = head(tail(v));
        let payload = head(tail(tail(v)));
        if dead_gens.contains_key(gen) {
            (None, vec![
                sym("trap"),
                "arena-use-after-free",
                concat("deref of dead arena generation ", gen.to_string())
            ])
        } else {
            xaire_deref(payload, dead_gens)
        }
    } else {
        (true, v)
    }
}

/// Tags a newly allocated value with the innermost active arena generation, or leaves it bare outside arenas.
pub fn xaire_wrap_arena(v: Val, arena_stack: XaaeArenaStack) -> Val {
    if arena_stack.is_none() {
        v
    } else {
        xaire_mk_aobj(head(head(arena_stack)), v)
    }
}

/// Tail-recursive deep check ensuring no nested dead arena objects exist
/// Prepends a list of values onto the dead-arena traversal worklist.
pub fn xaire_push_all_wl<A>(xs: Vec<A>, wl: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        wl
    } else {
        xaire_push_all_wl(tail(xs), cons(head(xs), wl))
    }
}

/// Pushes all keys and values of a map onto the dead-arena traversal worklist.
pub fn xaire_push_map_wl<Kt, Vt>(ks: Vec<Kt>, m: HashMap<Kt, Vt>, wl: XaaeAnyList) -> XaaeAnyList {
    if ks.is_none() {
        wl
    } else {
        let k = head(ks);
        xaire_push_map_wl(tail(ks), m, cons(k, cons(m.get(k), wl)))
    }
}

/// Iteratively walks nested values and hrefs via an explicit worklist, trapping on any dead arena generation.
pub fn xaire_check_no_dead_wl(wl: XaaeAnyList, dead_gens: XaaeGenSet, agen: XaaeIntMap) -> (bool, Val) {
    if wl.is_none() {
        (true, None)
    } else {
        let cur = head(wl);
        let rem = tail(wl);
        let (ok, dv): (bool, _) = xaire_deref(cur, dead_gens);
        if ok.is_none() {
            (None, dv)
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) {
            let addr = nth(1, dv);
            let g = agen.get(addr);
            if (numberp(g) && dead_gens.contains_key(g)) {
                (None, vec![sym("trap"), "arena-use-after-free", concat("dead arena href 0x", xaire_to_hex(addr))])
            } else {
                xaire_check_no_dead_wl(rem, dead_gens, agen)
            }
        } else if al_truthy(xaire_raw_p(dv)) {
            xaire_check_no_dead_wl(rem, dead_gens, agen)
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))) {
            xaire_check_no_dead_wl(xaire_push_all_wl(nth(2, dv), rem), dead_gens, agen)
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-fut"))) {
            xaire_check_no_dead_wl(cons(nth(1, dv), rem), dead_gens, agen)
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
            xaire_check_no_dead_wl(xaire_push_all_wl(nth(2, dv), rem), dead_gens, agen)
        } else if pairp(dv) {
            xaire_check_no_dead_wl(cons(head(dv), cons(tail(dv), rem)), dead_gens, agen)
        } else if vecp(dv) {
            xaire_check_no_dead_wl(xaire_push_all_wl(xaire_vec_to_list(dv), rem), dead_gens, agen)
        } else if mapp(dv) {
            xaire_check_no_dead_wl(xaire_push_map_wl(map_keys(dv), dv, rem), dead_gens, agen)
        } else {
            xaire_check_no_dead_wl(rem, dead_gens, agen)
        }
    }
}

/// Tail-recursive deep structural equality (checking dead-gens at every level; closures compared by eq)
/// Pushes element-wise pairs from two lists onto the deep structural-equality worklist.
pub fn xaire_push_zip_wl<A, B>(xs: Vec<A>, ys: Vec<B>, wl: XaaePairList<A, B>) -> XaaePairList<A, B> {
    if (xs.is_none() || ys.is_none()) {
        wl
    } else {
        xaire_push_zip_wl(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), wl))
    }
}

/// Verifies matching map keys and pushes corresponding value pairs onto the deep equality worklist.
pub fn xaire_push_map_cmp_wl<Kt, Vt>(ks: Vec<Kt>, m1: HashMap<Kt, Vt>, m2: HashMap<Kt, Vt>, wl: XaaePairList<Vt, Vt>) -> (bool, XaaePairList<Vt, Vt>) {
    if ks.is_none() {
        (true, wl)
    } else {
        let k = head(ks);
        if (!m2.contains_key(k)) {
            (None, None)
        } else {
            xaire_push_map_cmp_wl(tail(ks), m1, m2, cons(cons(m1.get(k), m2.get(k)), wl))
        }
    }
}

/// Accumulates 32-bit little-endian unsigned limbs of a tag-6 heap BigInt href from highest to lowest limb.
pub fn xaire_href_bigint_mag(mem: XaaeMemMap, addr: Val, i: i64, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        let limb = xaire_read_bytes_le_loop(mem, (addr + 24 + (i * 4)), 0, 4, 0);
        xaire_href_bigint_mag(mem, addr, (i - 1), ((acc * 4294967296) + limb))
    }
}

/// Reconstructs the signed host integer value of a tag-6 heap BigInt href (header kind 48, sign at +8, nlimbs at +16, u32 limbs at +24).
pub fn xaire_href_bigint_val(addr: Val, mem: XaaeMemMap) -> Val {
    let hk = xaire_href_hdr_kind(addr, mem);
    let sign = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
    let nl = xaire_unwrap_int(xaire_mem_load(mem, (addr + 16), "i64"));
    if (numberp(hk) && (hk == 48) && numberp(sign) && numberp(nl) && (nl >= 0) && (nl <= 16384)) {
        let mag = xaire_href_bigint_mag(mem, addr, (nl - 1), 0);
        if (sign < 0) {
            (0 - mag)
        } else {
            mag
        }
    } else {
        None
    }
}

/// Reads raw f64 or i64 fields from a kind-120/152 heap struct href (starting at offset 16 up to totb) as host values.
pub fn xaire_href_raw_struct_fields(mem: XaaeMemMap, addr: Val, off: i64, totb: i64, is_f64: bool, acc: XaaeAnyList) -> XaaeAnyList {
    if (off >= totb) {
        reverse(acc)
    } else {
        let el = if al_truthy(is_f64) {
            xaire_unwrap_f64(xaire_mem_load(mem, (addr + off), "f64"))
        } else {
            xaire_unwrap_int(xaire_mem_load(mem, (addr + off), "i64"))
        };
        xaire_href_raw_struct_fields(mem, addr, (off + 8), totb, is_f64, cons(el, acc))
    }
}

/// Dereferences arena wrappers and reifies single-level heap hrefs (pairs, vecs, boxed f64, BigInt) from virtual memory.
pub fn xaire_deref_mem(v: Val, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> (bool, Val) {
    if (!pairp(v)) {
        (true, v)
    } else {
        let (ok, dv): (bool, _) = xaire_deref(v, dead_gens);
        if ok.is_none() {
            (None, dv)
        } else if (pairp(dv) && al_eq(head(dv), sym("xaire-href")) && (!mem.is_none())) {
            let addr = head(tail(dv));
            let htag = head(tail(tail(dv)));
            if (htag == 1) {
                (true, cons(xaire_mem_load(mem, (addr + 8), "val"), xaire_mem_load(mem, (addr + 16), "val")))
            } else if (htag == 5) {
                let hk = xaire_href_hdr_kind(addr, mem);
                if (numberp(hk) && (hk == 104)) {
                    let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
                    (true, xaire_list_to_vec(xaire_href_vec_to_list(mem, addr, 0, vlen, None)))
                } else if (numberp(hk) && (hk == 216)) {
                    (true, xaire_unwrap_f64(xaire_mem_load(mem, (addr + 8), "f64")))
                } else {
                    (true, dv)
                }
            } else if (htag == 6) {
                let iv = xaire_href_bigint_val(addr, mem);
                if numberp(iv) {
                    (true, iv)
                } else {
                    (true, dv)
                }
            } else {
                (true, dv)
            }
        } else {
            (true, dv)
        }
    }
}

/// Walks a cons spine (unwrapping arena wrappers and tag-1 heap hrefs) for top-level result reification.
pub fn xaire_reify_mem_collect_spine(cur: Val, mem: XaaeMemMap, rev_acc: XaaeAnyList) -> Val {
    if al_truthy(xaire_tag_head_p(cur, sym("xaire-aobj"))) {
        xaire_reify_mem_collect_spine(nth(2, cur), mem, rev_acc)
    } else if cur.is_none() {
        (reverse(rev_acc), None)
    } else if (al_truthy(xaire_tag_head_p(cur, sym("xaire-href"))) && (nth(2, cur) == 1) && (!mem.is_none())) {
        let addr = nth(1, cur);
        xaire_reify_mem_collect_spine(xaire_mem_load(mem, (addr + 16), "val"), mem, cons(xaire_mem_load(mem, (addr + 8), "val"), rev_acc))
    } else if (pairp(cur) && (!al_truthy(xaire_raw_p(cur))) && (!al_truthy(xaire_special_val_p(cur)))) {
        xaire_reify_mem_collect_spine(tail(cur), mem, cons(head(cur), rev_acc))
    } else {
        (reverse(rev_acc), cur)
    }
}

/// Explicit-stack iterative loop materializing AIR-L heap hrefs and arena wrappers at arbitrary nesting depth.
pub fn xaire_reify_mem_loop(mode: Symbol, v: Val, stk: XaaeAnyList, mem: XaaeMemMap) -> Val {
    if al_eq(mode, sym("enter")) {
        if al_truthy(xaire_tag_head_p(v, sym("xaire-aobj"))) {
            xaire_reify_mem_loop(sym("enter"), nth(2, v), stk, mem)
        } else if (al_truthy(xaire_tag_head_p(v, sym("xaire-href"))) && (!mem.is_none())) {
            let addr = nth(1, v);
            let htag = nth(2, v);
            if (htag == 1) {
                let (elems, tail_2) = xaire_reify_mem_collect_spine(v, mem, None);
                xaire_reify_mem_loop(sym("enter"), head(elems), cons(vec![sym("list-elems"), tail(elems), None, (!tail_2.is_none()), tail_2], stk), mem)
            } else if (htag == 5) {
                let hk = xaire_href_hdr_kind(addr, mem);
                if (numberp(hk) && (hk == 104)) {
                    let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
                    if (numberp(vlen) && (vlen >= 0)) {
                        let items = xaire_href_vec_to_list(mem, addr, 0, vlen, None);
                        if items.is_none() {
                            xaire_reify_mem_loop(sym("ret"), vec![], stk, mem)
                        } else {
                            xaire_reify_mem_loop(sym("enter"), head(items), cons(vec![sym("vec-items"), tail(items), None], stk), mem)
                        }
                    } else {
                        xaire_reify_mem_loop(sym("ret"), v, stk, mem)
                    }
                } else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
                    let totb = xaire_href_totb(addr, mem);
                    if (totb >= 16) {
                        let fs = xaire_href_raw_struct_fields(mem, addr, 16, totb, (hk == 120), None);
                        xaire_reify_mem_loop(sym("enter"), xaire_mem_load(mem, (addr + 8), "val"), cons(vec![sym("raw-struct"), fs], stk), mem)
                    } else {
                        xaire_reify_mem_loop(sym("ret"), v, stk, mem)
                    }
                } else if (numberp(hk) && (hk == 216)) {
                    xaire_reify_mem_loop(sym("ret"), xaire_unwrap_f64(xaire_mem_load(mem, (addr + 8), "f64")), stk, mem)
                } else {
                    xaire_reify_mem_loop(sym("ret"), v, stk, mem)
                }
            } else if (htag == 6) {
                let iv = xaire_href_bigint_val(addr, mem);
                xaire_reify_mem_loop(sym("ret"), (if numberp(iv) { iv } else { v }), stk, mem)
            } else {
                xaire_reify_mem_loop(sym("ret"), v, stk, mem)
            }
        } else if (pairp(v) && (!al_truthy(xaire_raw_p(v))) && (!al_truthy(xaire_special_val_p(v)))) {
            let (elems, tail_2) = xaire_reify_mem_collect_spine(v, mem, None);
            xaire_reify_mem_loop(sym("enter"), head(elems), cons(vec![sym("list-elems"), tail(elems), None, (!tail_2.is_none()), tail_2], stk), mem)
        } else if vecp(v) {
            let items = xaire_vec_to_list(v);
            if items.is_none() {
                xaire_reify_mem_loop(sym("ret"), vec![], stk, mem)
            } else {
                xaire_reify_mem_loop(sym("enter"), head(items), cons(vec![sym("vec-items"), tail(items), None], stk), mem)
            }
        } else if mapp(v) {
            let kvs = xaire_map_plain_pairs(v);
            if kvs.is_none() {
                xaire_reify_mem_loop(sym("ret"), HashMap::new(), stk, mem)
            } else {
                xaire_reify_mem_loop(sym("enter"), head(head(kvs)), cons(vec![sym("map-kvs"), tail(kvs), None, sym("key"), tail(head(kvs)), None], stk), mem)
            }
        } else {
            xaire_reify_mem_loop(sym("ret"), v, stk, mem)
        }
    } else if stk.is_none() {
        v
    } else {
        let fr = head(stk);
        let rest = tail(stk);
        let ftag = head(fr);
        if al_eq(ftag, sym("vec-items")) {
            let rem = nth(1, fr);
            let ndone = cons(v, nth(2, fr));
            if rem.is_none() {
                xaire_reify_mem_loop(sym("ret"), xaire_list_to_vec(reverse(ndone)), rest, mem)
            } else {
                xaire_reify_mem_loop(sym("enter"), head(rem), cons(vec![sym("vec-items"), tail(rem), ndone], rest), mem)
            }
        } else if al_eq(ftag, sym("raw-struct")) {
            xaire_reify_mem_loop(sym("ret"), xaire_list_to_vec(cons(v, nth(1, fr))), rest, mem)
        } else if al_eq(ftag, sym("list-elems")) {
            let rem = nth(1, fr);
            let ndone = cons(v, nth(2, fr));
            let has_tail = nth(3, fr);
            let raw_tail = nth(4, fr);
            if (!rem.is_none()) {
                xaire_reify_mem_loop(sym("enter"), head(rem), cons(vec![sym("list-elems"), tail(rem), ndone, has_tail, raw_tail], rest), mem)
            } else if al_truthy(has_tail) {
                xaire_reify_mem_loop(sym("enter"), raw_tail, cons(vec![sym("list-tail"), ndone], rest), mem)
            } else {
                xaire_reify_mem_loop(sym("ret"), reverse(ndone), rest, mem)
            }
        } else if al_eq(ftag, sym("list-tail")) {
            xaire_reify_mem_loop(sym("ret"), xaire_rt_append_prefix(nth(1, fr), v), rest, mem)
        } else {
            let rem_kvs = nth(1, fr);
            let phase = nth(3, fr);
            let slot = nth(4, fr);
            let rpairs = nth(5, fr);
            if al_eq(phase, sym("key")) {
                xaire_reify_mem_loop(sym("enter"), slot, cons(vec![sym("map-kvs"), rem_kvs, None, sym("val"), v, rpairs], rest), mem)
            } else {
                let np = cons(cons(slot, v), rpairs);
                if rem_kvs.is_none() {
                    xaire_reify_mem_loop(sym("ret"), xaire_map_from_reified(np, HashMap::new()), rest, mem)
                } else {
                    xaire_reify_mem_loop(sym("enter"), head(head(rem_kvs)), cons(vec![sym("map-kvs"), tail(rem_kvs), None, sym("key"), tail(head(rem_kvs)), np], rest), mem)
                }
            }
        }
    }
}

/// Host map of reified (key . value) entries; a key containing NaN gets its own entry with its value kept in the map's
/// registry (as xaire-map-put-key does), so displaying the reified map still shows it.
pub fn xaire_map_from_reified(ps: XaaePairList<Val, Val>, m: XaaeEnvMap) -> XaaeEnvMap {
    if ps.is_none() {
        m
    } else {
        let k = head(head(ps));
        let v = tail(head(ps));
        xaire_map_from_reified(tail(ps), if (k == k) {
            map_put(m, k, v)
        } else {
            map_put(map_put(m, k, xaire_mkv_tag), xaire_nanreg_key(), cons(vec![xaire_mkv_tag, k, v, k], xaire_map_nanreg(m)))
        })
    }
}

/// Converts AIR-L heap hrefs (pairs, vecs, raw structs, boxed f64, BigInt) and arena wrappers into host values iteratively.
pub fn xaire_reify_mem_val(v: Val, mem: XaaeMemMap) -> Val {
    xaire_reify_mem_loop(sym("enter"), v, None, mem)
}

/// Worklist walk: true when a (dereferenced) map key is an AIR-L heap href, or reaches an href, arena wrapper, or
/// internal map-entry box (xaire-mkv / nanreg) through pairs, vectors, structs or maps; such keys need a canonical form
/// because host `equal` would compare their addresses, generations, or internal wrapper boxes.
pub fn xaire_key_canon_loop(wl: XaaeAnyList, top: bool) -> bool {
    if wl.is_none() {
        None
    } else {
        let v = head(wl);
        let rem = tail(wl);
        if al_truthy(xaire_tag_head_p(v, sym("xaire-href"))) {
            true
        } else if al_truthy(xaire_tag_head_p(v, sym("xaire-aobj"))) {
            if al_truthy(top) {
                xaire_key_canon_loop(cons(nth(2, v), rem), None)
            } else {
                true
            }
        } else if al_truthy(xaire_tag_head_p(v, sym("xaire-struct"))) {
            xaire_key_canon_loop(append(nth(2, v), rem), None)
        } else if (al_truthy(xaire_mkv_p(v)) || al_truthy(xaire_nanreg_key_p(v))) {
            true
        } else if (pairp(v) && (!al_truthy(xaire_raw_p(v))) && (!al_truthy(xaire_special_val_p(v)))) {
            xaire_key_canon_loop(cons(head(v), cons(tail(v), rem)), None)
        } else if vecp(v) {
            xaire_key_canon_loop(append(xaire_vec_to_list(v), rem), None)
        } else if mapp(v) {
            xaire_key_canon_loop(xaire_push_map_wl(map_keys(v), v, rem), None)
        } else {
            xaire_key_canon_loop(rem, None)
        }
    }
}

/// Canonical host map key: a key reaching AIR-L heap hrefs (raw structs, pairs, vecs, boxed f64, BigInt) is reified to a
/// host value, so lookups use the same structural `equal` (and map-keys the same order) as native code and alien-eval
/// instead of the virtual address of one particular copy; other keys are used as-is.
pub fn xaire_map_key(dk: Val, mem: XaaeMemMap) -> Val {
    if ((!mem.is_none()) && al_truthy(xaire_key_canon_loop(vec![dk], true))) {
        xaire_reify_mem_val(dk, mem)
    } else {
        dk
    }
}

/// Unforgeable private tag of a map entry stored under a canonical key: #(tag original-key value), or
/// #(tag original-key value canonical-key) for an entry whose key contains NaN (see xaire-map-put-key).
pub fn xaire_mkv_tag(x: Val) -> Val {
    x
}

/// True when a stored map value is a canonical-key entry box.
pub fn xaire_mkv_p(v: Val) -> bool {
    (vecp(v) && ((v.len() >= 3) && ((v.len() <= 4) && al_eq(al_at(v, 0), xaire_mkv_tag))))
}

/// Stored map value -> program value (unboxing a canonical-key entry).
pub fn xaire_mkv_val(v: Val) -> Val {
    if al_truthy(xaire_mkv_p(v)) {
        al_at(v, 2)
    } else {
        v
    }
}

/// Stored map key/value -> the key object the program inserted (raw-struct hrefs stay usable by accessors).
pub fn xaire_mkv_key(k: Val, v: Val) -> Val {
    if al_truthy(xaire_mkv_p(v)) {
        al_at(v, 1)
    } else {
        k
    }
}

/// Host key of a map's NaN-key registry: it holds a private host closure, so no program key is ever equal to it.
pub fn xaire_nanreg_key() -> Val {
    vec![xaire_mkv_tag, sym("nanreg")]
}

/// True for the registry key in a host key list.
pub fn xaire_nanreg_key_p(k: Val) -> bool {
    (vecp(k) && ((k.len() == 2) && al_eq(al_at(k, 0), xaire_mkv_tag)))
}

/// The NaN-key entry boxes #(tag original-key value canonical-key) of a host map (nil when it has none).
pub fn xaire_map_nanreg(m: XaaeEnvMap) -> XaaeAnyList {
    al_map_get_or(m, xaire_nanreg_key(), None)
}

/// Insert KEY -> VAL with structural key semantics. A key needing canonicalization is stored under its reified form with
/// the value boxed together with the original key object, so map-keys returns what the program put. A key containing
/// NaN never equals itself, so (exactly as natively) each such put adds an entry that no get/has/del can find; its host
/// entry only orders it among the keys, and its data lives in the map's registry, matched back by xaire-map-entries.
pub fn xaire_map_put_key(m: XaaeEnvMap, k: Val, v: Val, mem: XaaeMemMap) -> XaaeEnvMap {
    let ck = xaire_map_key(k, mem);
    if (!(ck == ck)) {
        map_put(map_put(m, ck, xaire_mkv_tag), xaire_nanreg_key(), cons(vec![xaire_mkv_tag, k, v, ck], xaire_map_nanreg(m)))
    } else if al_eq(ck, k) {
        map_put(m, k, v)
    } else {
        map_put(m, ck, vec![xaire_mkv_tag, k, v])
    }
}

/// Look up KEY with structural key semantics, unboxing canonical-key entries (nil when absent).
pub fn xaire_map_get_key(m: XaaeEnvMap, k: Val, mem: XaaeMemMap) -> Val {
    xaire_mkv_val(m.get(xaire_map_key(k, mem)))
}

/// Number of program entries of a host map (the NaN-key registry is not one).
pub fn xaire_map_count(m: XaaeEnvMap) -> i64 {
    if m.contains_key(xaire_nanreg_key()) {
        (m.len() - 1)
    } else {
        m.len()
    }
}

/// Merge two host maps like map-merge: NaN-key entries never collide, so both registries survive.
pub fn xaire_map_merge(a: XaaeEnvMap, b: XaaeEnvMap) -> XaaeEnvMap {
    let ra = xaire_map_nanreg(a);
    let rb = xaire_map_nanreg(b);
    let m = map_merge(a, b);
    if (ra.is_none() || rb.is_none()) {
        m
    } else {
        map_put(m, xaire_nanreg_key(), append(rb, ra))
    }
}

/// Element-wise equality of two f64-vec or f32-vec values treating two NaNs as equal.
pub fn xaire_fvec_nan_eq_p(a: Val, b: Val, i: i64, n: i64, is_f32: bool) -> bool {
    if (i >= n) {
        true
    } else {
        let x = (if al_truthy(is_f32) { al_vec_ref(a, i) } else { al_vec_ref(a, i) });
        let y = (if al_truthy(is_f32) { al_vec_ref(b, i) } else { al_vec_ref(b, i) });
        if ((al_truthy(xaire_f64_nan_p(x)) && al_truthy(xaire_f64_nan_p(y))) || (x == y)) {
            xaire_fvec_nan_eq_p(a, b, (i + 1), n, is_f32)
        } else {
            None
        }
    }
}

/// Structural equality treating two NaNs as equal (worklist of pairs), used to match a NaN host key to its registry box.
pub fn xaire_nan_equal_wl(wl: XaaePairList<Val, Val>) -> bool {
    if wl.is_none() {
        true
    } else {
        let a = head(head(wl));
        let b = tail(head(wl));
        let rem = tail(wl);
        if (f64p(a) && f64p(b)) {
            if ((al_truthy(xaire_f64_nan_p(a)) && al_truthy(xaire_f64_nan_p(b))) || (a == b)) {
                xaire_nan_equal_wl(rem)
            } else {
                None
            }
        } else if (pairp(a) && pairp(b)) {
            xaire_nan_equal_wl(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)))
        } else if (vecp(a) && vecp(b)) {
            if (a.len() == b.len()) {
                xaire_nan_equal_wl(xaire_push_zip_wl(xaire_vec_to_list(a), xaire_vec_to_list(b), rem))
            } else {
                None
            }
        } else if (mapp(a) && mapp(b)) {
            if (xaire_map_count(a) == xaire_map_count(b)) {
                xaire_nan_equal_wl(xaire_push_zip_wl(xaire_map_plain_pairs(a), xaire_map_plain_pairs(b), rem))
            } else {
                None
            }
        } else if (f64_vecp(a) && f64_vecp(b)) {
            if ((a.len() == b.len()) && al_truthy(xaire_fvec_nan_eq_p(a, b, 0, a.len(), None))) {
                xaire_nan_equal_wl(rem)
            } else {
                None
            }
        } else if (f32_vecp(a) && f32_vecp(b)) {
            if ((a.len() == b.len()) && al_truthy(xaire_fvec_nan_eq_p(a, b, 0, a.len(), true))) {
                xaire_nan_equal_wl(rem)
            } else {
                None
            }
        } else if (a == b) {
            xaire_nan_equal_wl(rem)
        } else {
            None
        }
    }
}

/// Remove and return the first registry box whose canonical key matches CK up to NaN: (values box rest-of-registry).
pub fn xaire_nanreg_take(reg: XaaeAnyList, ck: Val, acc: XaaeAnyList) -> Val {
    if reg.is_none() {
        (None, reverse(acc))
    } else if al_truthy(xaire_nan_equal_wl(vec![cons(al_at(head(reg), 3), ck)])) {
        (head(reg), append(reverse(acc), tail(reg)))
    } else {
        xaire_nanreg_take(tail(reg), ck, cons(head(reg), acc))
    }
}

/// (host-key . stored-value) entries of a host map in its (canonical, native-matching) key order, without the registry;
/// each NaN key takes one matching registry box (entries with equal-up-to-NaN keys are indistinguishable natively).
pub fn xaire_map_entries_loop(ks: XaaeAnyList, m: XaaeEnvMap, reg: XaaeAnyList, acc: XaaePairList<Val, Val>) -> XaaePairList<Val, Val> {
    if ks.is_none() {
        reverse(acc)
    } else if al_truthy(xaire_nanreg_key_p(head(ks))) {
        xaire_map_entries_loop(tail(ks), m, reg, acc)
    } else if (head(ks) == head(ks)) {
        xaire_map_entries_loop(tail(ks), m, reg, cons(cons(head(ks), m.get(head(ks))), acc))
    } else {
        let (box_, reg1) = xaire_nanreg_take(reg, head(ks), None);
        xaire_map_entries_loop(tail(ks), m, reg1, cons(cons(head(ks), box_), acc))
    }
}

/// All program entries of a host map as (host-key . stored-value), in key order.
pub fn xaire_map_entries(m: XaaeEnvMap) -> XaaePairList<Val, Val> {
    xaire_map_entries_loop(map_keys(m), m, xaire_map_nanreg(m), None)
}

/// Original key objects of a host map in its (canonical, native-matching) key order.
pub fn xaire_map_orig_keys(m: XaaeEnvMap) -> XaaeAnyList {
    xaire_entries_orig_keys(xaire_map_entries(m), None)
}

/// Original key objects of host-map entries.
pub fn xaire_entries_orig_keys(es: XaaePairList<Val, Val>, acc: XaaeAnyList) -> XaaeAnyList {
    if es.is_none() {
        reverse(acc)
    } else {
        xaire_entries_orig_keys(tail(es), cons(xaire_mkv_key(head(head(es)), tail(head(es))), acc))
    }
}

/// True when any stored value of the map is a canonical-key entry box.
pub fn xaire_map_has_mkv_p(ks: XaaeAnyList, m: XaaeEnvMap) -> bool {
    if ks.is_none() {
        None
    } else if al_truthy(xaire_mkv_p(m.get(head(ks)))) {
        true
    } else {
        xaire_map_has_mkv_p(tail(ks), m)
    }
}

/// Rebuild a host map with canonical-key entry boxes replaced by their values and no registry (for printing, equality
/// and reification, where the canonical key prints and compares exactly like the original object).
pub fn xaire_map_plain(m: XaaeEnvMap) -> XaaeEnvMap {
    if ((!m.contains_key(xaire_nanreg_key())) && (!(al_truthy(xaire_map_has_mkv_p(map_keys(m), m))))) {
        m
    } else {
        xaire_plain_from_entries(xaire_map_entries(m), HashMap::new())
    }
}

/// Host map of (host-key -> program-value) from entries (a NaN key is re-added as its own entry, as natively).
pub fn xaire_plain_from_entries(es: XaaePairList<Val, Val>, acc: XaaeEnvMap) -> XaaeEnvMap {
    if es.is_none() {
        acc
    } else {
        xaire_plain_from_entries(tail(es), map_put(acc, head(head(es)), xaire_mkv_val(tail(head(es)))))
    }
}

/// (canonical-key . program-value) pairs of a host map in key order, unboxing canonical-key entries.
pub fn xaire_map_plain_pairs(m: XaaeEnvMap) -> XaaePairList<Val, Val> {
    xaire_entries_plain_pairs(xaire_map_entries(m), None)
}

/// (host-key . program-value) pairs of host-map entries.
pub fn xaire_entries_plain_pairs(es: XaaePairList<Val, Val>, acc: XaaePairList<Val, Val>) -> XaaePairList<Val, Val> {
    if es.is_none() {
        reverse(acc)
    } else {
        xaire_entries_plain_pairs(tail(es), cons(cons(head(head(es)), xaire_mkv_val(tail(head(es)))), acc))
    }
}

/// Reifies a list of return values from virtual memory before finalizing interpreter output.
pub fn xaire_reify_mem_list(vals: XaaeAnyList, mem: XaaeMemMap, dgen: XaaeGenSet, acc: XaaeAnyList) -> XaaeAnyList {
    if vals.is_none() {
        reverse(acc)
    } else {
        xaire_reify_mem_list(tail(vals), mem, dgen, cons(xaire_reify_mem_val(head(vals), mem), acc))
    }
}

/// Compares raw f64 or i64 payload words of two raw-struct heap objects word-by-word.
pub fn xaire_href_raw_payload_eq(a1: Val, a2: Val, off: i64, totb: i64, is_f64: bool, mem: XaaeMemMap) -> bool {
    if (off >= totb) {
        true
    } else if al_truthy(is_f64) {
        let f1 = xaire_unwrap_f64(xaire_mem_load(mem, (a1 + off), "f64"));
        let f2 = xaire_unwrap_f64(xaire_mem_load(mem, (a2 + off), "f64"));
        if (f64p(f1) && f64p(f2) && (f1 == f2)) {
            xaire_href_raw_payload_eq(a1, a2, (off + 8), totb, is_f64, mem)
        } else {
            None
        }
    } else {
        let i1 = xaire_unwrap_int(xaire_mem_load(mem, (a1 + off), "i64"));
        let i2 = xaire_unwrap_int(xaire_mem_load(mem, (a2 + off), "i64"));
        if (numberp(i1) && numberp(i2) && (i1 == i2)) {
            xaire_href_raw_payload_eq(a1, a2, (off + 8), totb, is_f64, mem)
        } else {
            None
        }
    }
}

/// Pushes element pairs of two heap-allocated vec hrefs onto the structural-equality worklist.
pub fn xaire_href_vec_push_wl(a1: Val, a2: Val, i: i64, n: i64, wl: XaaePairList<Val, Val>, mem: XaaeMemMap) -> XaaePairList<Val, Val> {
    if (i >= n) {
        wl
    } else {
        let e1 = xaire_mem_load(mem, (a1 + 16 + (i * 8)), "val");
        let e2 = xaire_mem_load(mem, (a2 + 16 + (i * 8)), "val");
        xaire_href_vec_push_wl(a1, a2, (i + 1), n, cons(cons(e1, e2), wl), mem)
    }
}

/// Compares raw-f64/raw-i64 heap struct payload fields against a host vector's boxed elements.
pub fn xaire_href_raw_vs_vec_eq(a1: Val, v2: XaaeAnyVec, i: i64, k: i64, is_f64: bool, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> Val {
    if (i > k) {
        (true, true)
    } else {
        let (ok2, el2) = xaire_deref_mem(al_vec_ref(v2, i), dead_gens, mem);
        if ok2.is_none() {
            (None, el2)
        } else if al_truthy(is_f64) {
            let f1 = xaire_unwrap_f64(xaire_mem_load(mem, (a1 + 8 + (i * 8)), "f64"));
            let f2 = xaire_unwrap_f64(el2);
            if (f64p(f1) && f64p(f2) && (f1 == f2)) {
                xaire_href_raw_vs_vec_eq(a1, v2, (i + 1), k, is_f64, dead_gens, mem)
            } else {
                (true, None)
            }
        } else {
            let i1 = xaire_unwrap_int(xaire_mem_load(mem, (a1 + 8 + (i * 8)), "i64"));
            let i2 = xaire_unwrap_strict_int(el2);
            if (numberp(i1) && numberp(i2) && (i1 == i2)) {
                xaire_href_raw_vs_vec_eq(a1, v2, (i + 1), k, is_f64, dead_gens, mem)
            } else {
                (true, None)
            }
        }
    }
}

/// Tail-recursive structural equality across host values and heap hrefs, checking dead arenas and comparing closures by eq.
pub fn xaire_deep_equal_wl(wl: XaaePairList<Val, Val>, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> Val {
    if wl.is_none() {
        (true, true)
    } else {
        let pr = head(wl);
        let rem = tail(wl);
        let (ok1, dx) = xaire_deref_mem(head(pr), dead_gens, mem);
        if ok1.is_none() {
            (None, dx)
        } else {
            let (ok2, dy) = xaire_deref_mem(tail(pr), dead_gens, mem);
            if ok2.is_none() {
                (None, dy)
            } else if (al_truthy(xaire_tag_head_p(dx, sym("xaire-clo"))) &&
                al_truthy(xaire_tag_head_p(dy, sym("xaire-clo")))) {
                if al_eq(dx, dy) {
                    xaire_deep_equal_wl(rem, dead_gens, mem)
                } else {
                    (true, None)
                }
            } else if (al_truthy(xaire_tag_head_p(dx, sym("xaire-clo"))) ||
                al_truthy(xaire_tag_head_p(dy, sym("xaire-clo")))) {
                (true, None)
            } else if (al_truthy(xaire_tag_head_p(dx, sym("xaire-fut"))) &&
                al_truthy(xaire_tag_head_p(dy, sym("xaire-fut")))) {
                if al_eq(dx, dy) {
                    xaire_deep_equal_wl(rem, dead_gens, mem)
                } else {
                    (true, None)
                }
            } else if (al_truthy(xaire_tag_head_p(dx, sym("xaire-fut"))) ||
                al_truthy(xaire_tag_head_p(dy, sym("xaire-fut")))) {
                (true, None)
            } else if (al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) &&
                al_truthy(xaire_tag_head_p(dy, sym("xaire-href")))) {
                if ((nth(1, dx) == nth(1, dy)) &&
                    (nth(2, dx) == nth(2, dy)) &&
                    (!((nth(2, dx) == 5) && (!mem.is_none()) && (xaire_href_hdr_kind(nth(1, dx), mem) == 120)))) {
                    xaire_deep_equal_wl(rem, dead_gens, mem)
                } else if ((nth(2, dx) == 5) && (nth(2, dy) == 5) && (!mem.is_none())) {
                    let a1 = nth(1, dx);
                    let a2 = nth(1, dy);
                    let hk1 = xaire_href_hdr_kind(a1, mem);
                    let hk2 = xaire_href_hdr_kind(a2, mem);
                    let tb1 = xaire_href_totb(a1, mem);
                    let tb2 = xaire_href_totb(a2, mem);
                    if (numberp(hk1) &&
                        numberp(hk2) &&
                        (hk1 == hk2) &&
                        ((hk1 == 120) || (hk1 == 152)) &&
                        (tb1 == tb2) &&
                        (tb1 >= 16)) {
                        if al_truthy(xaire_href_raw_payload_eq(a1, a2, 16, tb1, (hk1 == 120), mem)) {
                            let t1 = xaire_mem_load(mem, (a1 + 8), "val");
                            let t2 = xaire_mem_load(mem, (a2 + 8), "val");
                            xaire_deep_equal_wl(cons(cons(t1, t2), rem), dead_gens, mem)
                        } else {
                            (true, None)
                        }
                    } else if (numberp(hk1) && numberp(hk2) && (hk1 == 104) && (hk2 == 104)) {
                        let n1 = xaire_unwrap_int(xaire_mem_load(mem, (a1 + 8), "i64"));
                        let n2 = xaire_unwrap_int(xaire_mem_load(mem, (a2 + 8), "i64"));
                        if (numberp(n1) && numberp(n2) && (n1 == n2)) {
                            xaire_deep_equal_wl(xaire_href_vec_push_wl(a1, a2, 0, n1, rem, mem), dead_gens, mem)
                        } else {
                            (true, None)
                        }
                    } else {
                        (true, None)
                    }
                } else {
                    (true, None)
                }
            } else if (((al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) && (nth(2, dx) == 5) && vecp(dy)) ||
                    (al_truthy(xaire_tag_head_p(dy, sym("xaire-href"))) && (nth(2, dy) == 5) && vecp(dx))) &&
                (!mem.is_none())) {
                let hv = (if al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) { dx } else { dy });
                let vv = (if al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) { dy } else { dx });
                let a1 = nth(1, hv);
                let hk = xaire_href_hdr_kind(a1, mem);
                let tb = xaire_href_totb(a1, mem);
                if (numberp(hk) && ((hk == 120) || (hk == 152)) && (tb >= 16) && (vv.len() == al_div((tb - 8), 8))) {
                    let k = al_div((tb - 16), 8);
                    let (okc, eqp) = xaire_href_raw_vs_vec_eq(a1, vv, 1, k, (hk == 120), dead_gens, mem);
                    if okc.is_none() {
                        (None, eqp)
                    } else if eqp.is_none() {
                        (true, None)
                    } else {
                        let t1 = xaire_mem_load(mem, (a1 + 8), "val");
                        xaire_deep_equal_wl(cons(cons(t1, vv[0]), rem), dead_gens, mem)
                    }
                } else {
                    (true, None)
                }
            } else if (al_truthy(xaire_tag_head_p(dx, sym("xaire-struct"))) &&
                al_truthy(xaire_tag_head_p(dy, sym("xaire-struct")))) {
                let fx = nth(2, dx);
                let fy = nth(2, dy);
                if ((nth(1, dx) == nth(1, dy)) && (xaire_list_len(fx) == xaire_list_len(fy))) {
                    xaire_deep_equal_wl(xaire_push_zip_wl(fx, fy, rem), dead_gens, mem)
                } else {
                    (true, None)
                }
            } else if (pairp(dx) &&
                (!al_truthy(xaire_raw_p(dx))) &&
                (!al_truthy(xaire_special_val_p(dx))) &&
                pairp(dy) &&
                (!al_truthy(xaire_raw_p(dy))) &&
                (!al_truthy(xaire_special_val_p(dy)))) {
                xaire_deep_equal_wl(cons(cons(head(dx), head(dy)), cons(cons(tail(dx), tail(dy)), rem)), dead_gens, mem)
            } else if (vecp(dx) && vecp(dy)) {
                if (dx.len() == dy.len()) {
                    xaire_deep_equal_wl(xaire_push_zip_wl(xaire_vec_to_list(dx), xaire_vec_to_list(dy), rem), dead_gens, mem)
                } else {
                    (true, None)
                }
            } else if (mapp(dx) && mapp(dy)) {
                if (!(xaire_map_count(dx) == xaire_map_count(dy))) {
                    (true, None)
                } else {
                    let (okm, nwl) = xaire_push_map_cmp_wl(map_keys(xaire_map_plain(dx)), xaire_map_plain(dx), xaire_map_plain(dy), rem);
                    if okm.is_none() {
                        (true, None)
                    } else {
                        xaire_deep_equal_wl(nwl, dead_gens, mem)
                    }
                }
            } else if (dx == dy) {
                xaire_deep_equal_wl(rem, dead_gens, mem)
            } else {
                (true, None)
            }
        }
    }
}

/// Computes proper-list length while dereferencing each cons link against dead-arena generations.
pub fn xaire_list_len_deref(xs: Val, dead_gens: XaaeGenSet, n: i64) -> Val {
    let (ok, dv) = xaire_deref(xs, dead_gens);
    if ok.is_none() {
        (None, dv)
    } else if dv.is_none() {
        (true, n)
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        xaire_list_len_deref(tail(dv), dead_gens, al_wrap((n + 1)))
    } else {
        (true, None)
    }
}

/// Computes runtime list length across both host cons lists and tag-1 heap pair hrefs for rt_b_length.
pub fn xaire_rt_list_length(xs: Val, dead_gens: XaaeGenSet, mem: XaaeMemMap, n: i64) -> Val {
    let (ok, dv) = xaire_deref(xs, dead_gens);
    if ok.is_none() {
        (None, dv)
    } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 1)) {
        xaire_rt_list_length(xaire_mem_load(mem, (nth(1, dv) + 16), "val"), dead_gens, mem, al_wrap((n + 1)))
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        xaire_rt_list_length(tail(dv), dead_gens, mem, al_wrap((n + 1)))
    } else {
        (true, vec![n])
    }
}

/// Reverses a list (host pairs or tag-1 hrefs) onto a tail while checking arena liveness; traps on improper lists.
pub fn xaire_rev_append_deref(xs: Val, tail_2: XaaeAnyList, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, dv) = xaire_deref_mem(xs, dead_gens, mem);
    if ok.is_none() {
        (None, dv)
    } else if dv.is_none() {
        (true, tail_2)
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        xaire_rev_append_deref(tail(dv), cons(head(dv), tail_2), dead_gens, mem)
    } else {
        (None, vec![sym("trap"), "type", "h.rev.reuse expects proper list"])
    }
}

/// Marks every 8-byte aligned word of a heap allocation with its owning arena generation for UAF checks.
pub fn xaire_record_alloc_gen(agen: XaaeIntMap, base: Val, off: i64, limit: i64, gen: i64) -> XaaeIntMap {
    if (off >= limit) {
        agen
    } else {
        xaire_record_alloc_gen(map_put(agen, (base + off), gen), base, (off + 8), limit, gen)
    }
}

/// Tail-recursive explicit-stack evacuator for h.arena.exit and h.catch-ret.
/// evst = (list mem hp agen asize)
pub fn xaire_evac_href_step(src_addr: Val, dst_base: Val, off: i64, limit: i64, tag: i64, stk: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: i64, evst: XaaeAnyList) -> Val {
    if (off >= limit) {
        xaire_evac_finish(xaire_mk_href(dst_base, tag), stk, dead_gens, outer_gen, evst)
    } else {
        let mem = nth(0, evst);
        let sw = mem.get((src_addr + off));
        if al_truthy(xaire_tag_head_p(sw, sym("wval"))) {
            xaire_evac_push(nth(1, sw), cons(vec![sym("ev-href-slot"), src_addr, dst_base, off, limit, tag], stk), dead_gens, outer_gen, evst)
        } else if sw.is_none() {
            xaire_evac_href_step(src_addr, dst_base, (off + 8), limit, tag, stk, dead_gens, outer_gen, evst)
        } else {
            let nm = map_put(mem, (dst_base + off), sw);
            xaire_evac_href_step(src_addr, dst_base, (off + 8), limit, tag, stk, dead_gens, outer_gen, vec![nm, nth(1, evst), nth(2, evst), nth(3, evst)])
        }
    }
}

/// Unwinds explicit evacuation continuation frames, rebuilding copied values in the surviving outer generation.
pub fn xaire_evac_finish(val: Val, stk: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: i64, evst: XaaeAnyList) -> Val {
    if stk.is_none() {
        (true, cons(val, evst))
    } else {
        let fr = head(stk);
        let rem = tail(stk);
        let tag = nth(0, fr);
        if al_eq(tag, sym("ev-aobj")) {
            let og = nth(1, fr);
            xaire_evac_finish((if (og == 0) { val } else { xaire_mk_aobj(og, val) }), rem, dead_gens, outer_gen, evst)
        } else if al_eq(tag, sym("ev-href-slot")) {
            let src_addr = nth(1, fr);
            let dst_base = nth(2, fr);
            let off = nth(3, fr);
            let limit = nth(4, fr);
            let htag = nth(5, fr);
            let nm = map_put(nth(0, evst), (dst_base + off), vec![sym("wval"), val]);
            let nev = vec![nm, nth(1, evst), nth(2, evst), nth(3, evst)];
            xaire_evac_href_step(src_addr, dst_base, (off + 8), limit, htag, rem, dead_gens, outer_gen, nev)
        } else if al_eq(tag, sym("ev-cons-l")) {
            xaire_evac_push(nth(2, fr), cons(vec![sym("ev-cons-r"), nth(1, fr), val], rem), dead_gens, outer_gen, evst)
        } else if al_eq(tag, sym("ev-cons-r")) {
            let p = cons(nth(2, fr), val);
            xaire_evac_finish(p, rem, dead_gens, outer_gen, evst)
        } else if al_eq(tag, sym("ev-vec")) {
            let done = cons(val, nth(2, fr));
            let todo = nth(3, fr);
            if todo.is_none() {
                xaire_evac_finish(xaire_list_to_vec(reverse(done)), rem, dead_gens, outer_gen, evst)
            } else {
                xaire_evac_push(head(todo), cons(vec![sym("ev-vec"), nth(1, fr), done, tail(todo)], rem), dead_gens, outer_gen, evst)
            }
        } else if al_eq(tag, sym("ev-struct")) {
            let done = cons(val, nth(3, fr));
            let todo = nth(4, fr);
            if todo.is_none() {
                xaire_evac_finish(xaire_mk_struct(nth(2, fr), reverse(done)), rem, dead_gens, outer_gen, evst)
            } else {
                xaire_evac_push(head(todo), cons(vec![sym("ev-struct"), nth(1, fr), nth(2, fr), done, tail(todo)], rem), dead_gens, outer_gen, evst)
            }
        } else if al_eq(tag, sym("ev-clo")) {
            let done = cons(val, nth(3, fr));
            let todo = nth(4, fr);
            if todo.is_none() {
                xaire_evac_finish(xaire_mk_clo(nth(2, fr), reverse(done)), rem, dead_gens, outer_gen, evst)
            } else {
                xaire_evac_push(head(todo), cons(vec![sym("ev-clo"), nth(1, fr), nth(2, fr), done, tail(todo)], rem), dead_gens, outer_gen, evst)
            }
        } else if al_eq(tag, sym("ev-fut")) {
            xaire_evac_finish(xaire_mk_fut(val), rem, dead_gens, outer_gen, evst)
        } else if al_eq(tag, sym("ev-map-k")) {
            let cur_pair = nth(1, fr);
            xaire_evac_push(tail(cur_pair), cons(vec![sym("ev-map-v"), val, nth(2, fr), nth(3, fr)], rem), dead_gens, outer_gen, evst)
        } else if al_eq(tag, sym("ev-map-v")) {
            let done = cons(cons(nth(1, fr), val), nth(3, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xaire_evac_finish(map_from_pairs(reverse(done)), rem, dead_gens, outer_gen, evst)
            } else {
                xaire_evac_push(head(head(todo)), cons(vec![sym("ev-map-k"), head(todo), tail(todo), done], rem), dead_gens, outer_gen, evst)
            }
        } else {
            xaire_evac_finish(val, rem, dead_gens, outer_gen, evst)
        }
    }
}

/// Extracts a map's entries into an explicit (key . val) list for tail-recursive evacuation and formatting.
pub fn xaire_evac_map_pairs<Kt, Vt>(ks: Vec<Kt>, m: HashMap<Kt, Vt>, acc: XaaePairList<Kt, Vt>) -> XaaePairList<Kt, Vt> {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        xaire_evac_map_pairs(tail(ks), m, cons(cons(k, m.get(k)), acc))
    }
}

/// Inspects a value during arena evacuation, deep-copying younger-generation aobj/href allocations into outer-gen.
pub fn xaire_evac_push(v: Val, stk: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: i64, evst: XaaeAnyList) -> Val {
    if al_truthy(xaire_tag_head_p(v, sym("xaire-aobj"))) {
        let gen = nth(1, v);
        let pl = nth(2, v);
        if dead_gens.contains_key(gen) {
            (None, vec![
                sym("trap"),
                "arena-use-after-free",
                concat("evacuate dead arena generation ", gen.to_string())
            ])
        } else if (gen > outer_gen) {
            xaire_evac_push(pl, cons(vec![sym("ev-aobj"), outer_gen], stk), dead_gens, outer_gen, evst)
        } else {
            xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        }
    } else if al_truthy(xaire_raw_p(v)) {
        xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-href"))) {
        let addr = nth(1, v);
        let htag = nth(2, v);
        let agen = nth(2, evst);
        let g = agen.get(addr);
        if (numberp(g) && dead_gens.contains_key(g)) {
            (None, vec![sym("trap"), "arena-use-after-free", concat("evacuate dead arena href 0x", xaire_to_hex(addr))])
        } else if (numberp(g) && (g > outer_gen)) {
            let asize = nth(3, evst);
            let asz = al_map_get_or(asize, addr, 8);
            let hp = nth(1, evst);
            let nhp = (hp + asz);
            let agen1 = (if (outer_gen > 0) { xaire_record_alloc_gen(agen, hp, 0, asz, outer_gen) } else { agen });
            let __th_1 = asz;
            let __th_2 = map_put(asize, hp, __th_1);
            let __th_3 = vec![nth(0, evst), nhp, agen1, __th_2];
            xaire_evac_href_step(addr, hp, 0, asz, htag, stk, dead_gens, outer_gen, __th_3)
        } else {
            xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        }
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-clo"))) {
        let caps = nth(2, v);
        if caps.is_none() {
            xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        } else {
            xaire_evac_push(head(caps), cons(vec![sym("ev-clo"), 0, nth(1, v), None, tail(caps)], stk), dead_gens, outer_gen, evst)
        }
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-fut"))) {
        xaire_evac_push(nth(1, v), cons(vec![sym("ev-fut")], stk), dead_gens, outer_gen, evst)
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-struct"))) {
        let fs = nth(2, v);
        if fs.is_none() {
            xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        } else {
            xaire_evac_push(head(fs), cons(vec![sym("ev-struct"), 0, nth(1, v), None, tail(fs)], stk), dead_gens, outer_gen, evst)
        }
    } else if pairp(v) {
        xaire_evac_push(head(v), cons(vec![sym("ev-cons-l"), 0, tail(v)], stk), dead_gens, outer_gen, evst)
    } else if vecp(v) {
        let xs = xaire_vec_to_list(v);
        if xs.is_none() {
            xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        } else {
            xaire_evac_push(head(xs), cons(vec![sym("ev-vec"), 0, None, tail(xs)], stk), dead_gens, outer_gen, evst)
        }
    } else if mapp(v) {
        let ks = map_keys(v);
        if ks.is_none() {
            xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        } else {
            let kvs = xaire_evac_map_pairs(ks, v, None);
            xaire_evac_push(head(head(kvs)), cons(vec![sym("ev-map-k"), head(kvs), tail(kvs), None], stk), dead_gens, outer_gen, evst)
        }
    } else {
        xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
    }
}

/// Evacuates a list of escaping values (from h.arena.exit or h.catch-ret) out of dying arena generations.
pub fn xaire_evacuate_list(vals: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: i64, evst: XaaeAnyList, acc: XaaeAnyList) -> Val {
    if vals.is_none() {
        (true, cons(reverse(acc), evst))
    } else {
        let (ok, res) = xaire_evac_push(head(vals), None, dead_gens, outer_gen, evst);
        if ok.is_none() {
            (None, res)
        } else {
            xaire_evacuate_list(tail(vals), dead_gens, outer_gen, tail(res), cons(head(res), acc))
        }
    }
}

/// Canonical formatter (tail-recursive explicit stack)
/// Formats a host f64 using canonical lowercase nan, inf, and -inf spellings for non-finite values.
pub fn xaire_fmt_f64(x: f64) -> String {
    if al_truthy(xaire_f64_nan_p(x)) {
        "nan"
    } else if (x == xaire_f64_inf()) {
        "inf"
    } else if (x == xaire_f64_ninf()) {
        "-inf"
    } else {
        f64_to_str(x)
    }
}

/// Joins a list of strings with a separator string using tail-recursive accumulation.
pub fn xaire_fmt_list_join(xs: XaaeStrList, sep: String, acc: XaaeStrList) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let nxt = tail(xs);
        if nxt.is_none() {
            bytes_concat(reverse(cons(head(xs), acc)))
        } else {
            xaire_fmt_list_join(nxt, sep, cons(sep, cons(head(xs), acc)))
        }
    }
}

/// Schedules reversed map key:value entries onto the explicit formatter stack.
pub fn xaire_push_map_fmt_rev(rkvs: XaaePairList<Val, Val>, stk: XaaeFmtStk) -> XaaeFmtStk {
    if rkvs.is_none() {
        stk
    } else {
        let kv = head(rkvs);
        let nxt = tail(rkvs);
        let s1 = cons(cons(1, head(kv)), cons(cons(0, ":"), cons(cons(1, tail(kv)), stk)));
        if nxt.is_none() {
            s1
        } else {
            xaire_push_map_fmt_rev(nxt, cons(cons(0, " "), s1))
        }
    }
}

/// Decodes raw f64/f32 bit lanes of a SIMD vector into printable floats before formatting.
pub fn xaire_fmt_vec_elems(ety: String, elems: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList {
    if elems.is_none() {
        reverse(acc)
    } else {
        let el = head(elems);
        xaire_fmt_vec_elems(ety, tail(elems), cons(
            (if (ety == "f64") { xaire_bits_to_f64(el) } else { (if (ety == "f32") { xaire_bits32_to_f64(el) } else { el }) }),
            acc
        ))
    }
}

/// Tail-recursive explicit-stack value printer handling raw AIR values, hrefs, closures, structs, lists, vecs, and maps.
pub fn xaire_fmt_loop(stk: XaaeFmtStk, out: XaaeStrList) -> String {
    if stk.is_none() {
        bytes_concat(reverse(out))
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        let item = tail(top);
        if (tag == 0) {
            xaire_fmt_loop(rem, cons(item, out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-aobj"))) {
            xaire_fmt_loop(cons(cons(1, nth(2, item)), rem), out)
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-i64"))) {
            xaire_fmt_loop(rem, cons((nth(1, item)).to_string(), out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-f64"))) {
            xaire_fmt_loop(rem, cons(xaire_fmt_f64(nth(1, item)), out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-b1"))) {
            xaire_fmt_loop(rem, cons((if al_truthy(nth(1, item)) { "t" } else { "nil" }), out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-ptr"))) {
            xaire_fmt_loop(rem, cons(concat("#<ptr 0x", concat(xaire_to_hex(nth(1, item)), ">")), out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-href"))) {
            xaire_fmt_loop(rem, cons(concat("#<href 0x", concat(xaire_to_hex((nth(1, item) + nth(2, item))), ">")), out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-clo"))) {
            xaire_fmt_loop(rem, cons(concat("#<closure ", concat(nth(1, item), ">")), out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-fut"))) {
            xaire_fmt_loop(rem, cons("#<future>", out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-hamt-fallback"))) {
            xaire_fmt_loop(rem, cons("#<hamt-fallback>", out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-struct"))) {
            let fs = nth(2, item);
            xaire_fmt_loop(xaire_push_sep_items(fs, cons(cons(0, ">"), rem)), cons(concat("#<struct ", concat(nth(1, item), " ")), out))
        } else if al_truthy(xaire_tag_head_p(item, sym("xaire-vec"))) {
            let es = xaire_fmt_vec_elems(nth(1, item), nth(2, item), None);
            xaire_fmt_loop(xaire_push_sep_items(es, cons(cons(0, ")"), rem)), cons("#(", out))
        } else if pairp(item) {
            let col = xaire_collect_pair(item, None);
            if (tail(col).is_none() && al_truthy(xaire_quote_form_rev_p(head(col)))) {
                xaire_fmt_loop(cons(cons(1, head(head(col))), rem), cons("'", out))
            } else {
                xaire_fmt_loop(xaire_push_sep_items(reverse(head(col)), if tail(col).is_none() {
                    cons(cons(0, ")"), rem)
                } else {
                    cons(cons(0, " . "), cons(cons(1, tail(col)), cons(cons(0, ")"), rem)))
                }), cons("(", out))
            }
        } else if vecp(item) {
            let es = xaire_vec_to_list(item);
            xaire_fmt_loop(xaire_push_sep_items(es, cons(cons(0, ")"), rem)), cons("#(", out))
        } else if mapp(item) {
            let ks = map_keys(item);
            if ks.is_none() {
                xaire_fmt_loop(rem, cons("#{}", out))
            } else {
                let kvs = xaire_map_plain_pairs(item);
                xaire_fmt_loop(xaire_push_map_fmt_rev(reverse(kvs), cons(cons(0, "}"), rem)), cons("#{", out))
            }
        } else if f64p(item) {
            xaire_fmt_loop(rem, cons(xaire_fmt_f64(item), out))
        } else {
            xaire_fmt_loop(rem, cons(format_sexp(item), out))
        }
    }
}

/// True when reversed proper-list elements spell `(quote x)`, which the native printer abbreviates as `'x`.
pub fn xaire_quote_form_rev_p(ritems: XaaeAnyList) -> bool {
    (
        pairp(ritems) &&
        (
            pairp(tail(ritems)) &&
            (tail(tail(ritems)).is_none() && al_eq(head(tail(ritems)), sym("quote")))
        )
    )
}

/// Walks a cons spine (unwrapping arena objects) to separate list elements from any non-nil dotted tail.
pub fn xaire_collect_pair(p: Val, acc: XaaeAnyList) -> (XaaeAnyList, Val) {
    if al_truthy(xaire_tag_head_p(p, sym("xaire-aobj"))) {
        xaire_collect_pair(nth(2, p), acc)
    } else if (pairp(p) && (!al_truthy(xaire_raw_p(p))) && (!al_truthy(xaire_special_val_p(p)))) {
        xaire_collect_pair(tail(p), cons(head(p), acc))
    } else {
        cons(acc, p)
    }
}

/// Pushes reversed items separated by space tokens onto the explicit formatter stack.
pub fn xaire_push_sep_items_rev(ritems: XaaeAnyList, stk: XaaeFmtStk) -> XaaeFmtStk {
    if ritems.is_none() {
        stk
    } else {
        let it = head(ritems);
        let nxt = tail(ritems);
        let s1 = cons(cons(1, it), stk);
        if nxt.is_none() {
            s1
        } else {
            xaire_push_sep_items_rev(nxt, cons(cons(0, " "), s1))
        }
    }
}

/// Schedules a sequence of values onto the formatter stack in forward order with space separators.
pub fn xaire_push_sep_items(items: XaaeAnyList, stk: XaaeFmtStk) -> XaaeFmtStk {
    xaire_push_sep_items_rev(reverse(items), stk)
}

/// Formats any interpreter runtime value into its canonical printable string representation.
pub fn xaire_format_val(v: Val) -> String {
    xaire_fmt_loop(vec![cons(1, v)], None)
}

/// Kind info: (list kind-num tag)
pub fn xaire_kind_info(name: String) -> XaaeIntList {
    if (name == "pair") {
        vec![8, 1]
    } else if (name == "string") {
        vec![16, 2]
    } else if (name == "symbol") {
        vec![24, 3]
    } else if (name == "closure") {
        vec![32, 4]
    } else if (name == "cell") {
        vec![40, 5]
    } else if (name == "bigint") {
        vec![48, 6]
    } else if (name == "f64-vec") {
        vec![56, 5]
    } else if (name == "pid") {
        vec![72, 5]
    } else if (name == "f32-vec") {
        vec![88, 5]
    } else if (name == "vec") {
        vec![104, 5]
    } else if (name == "raw-f64-struct") {
        vec![120, 5]
    } else if (name == "i64-vec") {
        vec![136, 5]
    } else if (name == "raw-i64-struct") {
        vec![152, 5]
    } else if (name == "map") {
        vec![168, 5]
    } else if (name == "future") {
        vec![176, 5]
    } else if (name == "i32-vec") {
        vec![184, 5]
    } else if (name == "slice") {
        vec![200, 5]
    } else if (name == "strbuf") {
        vec![208, 5]
    } else if (name == "f64") {
        vec![216, 5]
    } else if (name == "hnode") {
        vec![232, 5]
    } else if (name == "u8-vec") {
        vec![248, 5]
    } else {
        None
    }
}

/// Maps a Thread Context (TC) slot name to its byte offset and GC-root boolean flag per the Alien runtime ABI.
pub fn xaire_tc_slot_info(name: String) -> XaaeAnyList {
    if (name == "base") {
        vec![0, None]
    } else if (name == "thread-kind") {
        vec![8, None]
    } else if (name == "nursery-start") {
        vec![16, None]
    } else if (name == "nursery-end") {
        vec![24, None]
    } else if (name == "nursery-size") {
        vec![32, None]
    } else if (name == "old-start") {
        vec![40, None]
    } else if (name == "old-end") {
        vec![48, None]
    } else if (name == "old-bump") {
        vec![56, None]
    } else if (name == "old-alt-start") {
        vec![64, None]
    } else if (name == "old-alt-end") {
        vec![72, None]
    } else if (name == "semi-size") {
        vec![80, None]
    } else if (name == "is-major") {
        vec![96, None]
    } else if (name == "weak-sym-head") {
        vec![104, None]
    } else if (name == "weak-sym-dirty") {
        vec![112, None]
    } else if (name == "remset-buf") {
        vec![120, None]
    } else if (name == "remset-count") {
        vec![128, None]
    } else if (name == "remset-cap") {
        vec![136, None]
    } else if (name == "gc-minor-cnt") {
        vec![144, None]
    } else if (name == "gc-major-cnt") {
        vec![152, None]
    } else if (name == "gc-bytes-alloc") {
        vec![160, None]
    } else if (name == "gc-bytes-live") {
        vec![168, None]
    } else if (name == "extra-argc") {
        vec![200, None]
    } else if (name == "catch-top") {
        vec![208, None]
    } else if (name == "mv-count") {
        vec![216, None]
    } else if (name == "mv-marker") {
        vec![224, None]
    } else if (name == "mv-roots") {
        vec![232, true]
    } else if (name == "non-main") {
        vec![272, None]
    } else if (name == "jit-roots") {
        vec![280, true]
    } else if (name == "sandbox") {
        vec![320, None]
    } else if (name == "jit-chain") {
        vec![400, true]
    } else if (name == "equal-depth") {
        vec![440, None]
    } else if (name == "fmt-depth") {
        vec![448, None]
    } else if (name == "caps-mask") {
        vec![496, None]
    } else if (name == "stack-limit") {
        vec![504, None]
    } else if (name == "extra-args") {
        vec![512, true]
    } else if (name == "catch-records") {
        vec![8704, None]
    } else if (name == "arena-stack") {
        vec![63424, None]
    } else if (name == "sb-stack-limit") {
        vec![65472, None]
    } else if (name == "root-stash") {
        vec![65480, true]
    } else if (name == "arena-base") {
        vec![65488, None]
    } else if (name == "arena-depth") {
        vec![65496, None]
    } else if (name == "errbuf") {
        vec![65536, None]
    } else if (name == "efw") {
        vec![66560, None]
    } else if (name == "ffi-saved-hp") {
        vec![70016, None]
    } else if (name == "ffi-saved-hl") {
        vec![70024, None]
    } else if (name == "ffi-host-gs") {
        vec![70032, None]
    } else if (name == "ffi-depth") {
        vec![70040, None]
    } else if (name == "ffi-last-err") {
        vec![70048, None]
    } else if (name == "ffi-saved-fp") {
        vec![70056, None]
    } else if (name == "ffi-cleanup-top") {
        vec![70064, None]
    } else if (name == "ffi-tramp-prev") {
        vec![70072, None]
    } else {
        None
    }
}

/// Returns the qword array capacity of a named TC slot for bounds-checking indexed l.tc.load/l.tc.store.
pub fn xaire_tc_slot_qwords(name: String) -> i64 {
    if (name == "mv-roots") {
        4
    } else if (name == "extra-args") {
        1024
    } else if (name == "jit-roots") {
        2
    } else if (name == "sandbox") {
        10
    } else if (name == "catch-records") {
        6836
    } else if (name == "arena-stack") {
        256
    } else if (name == "errbuf") {
        128
    } else if (name == "efw") {
        8
    } else if (!xaire_tc_slot_info(name).is_none()) {
        1
    } else {
        0
    }
}

/// Computes the 3-bit Alien runtime tag (0..7, or -1 for raw values) of a dereferenced value for (tag N) fact checks.
pub fn xaire_val_tag(v: Val, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, dv) = xaire_deref(v, dead_gens);
    if ok.is_none() {
        (None, dv)
    } else {
        (true, (if al_truthy(xaire_raw_p(dv)) { -1 } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) { nth(2, dv) } else { (if al_truthy(xaire_fixnum_p(dv)) { 0 } else { (if numberp(dv) { 6 } else { (if dv.is_none() { 7 } else { (if stringp(dv) { 2 } else { (if symbolp(dv) { 3 } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))) { 4 } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-fut"))) { 5 } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) { 5 } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-hamt-fallback"))) { 5 } else { (if pairp(dv) { 1 } else { (if (vecp(dv) ||
            mapp(dv) ||
            f64p(dv) ||
            f64_vecp(dv) ||
            f32_vecp(dv) ||
            i64_vecp(dv) ||
            i32_vecp(dv) ||
            u8_vecp(dv) ||
            al_truthy(slicep(dv)) ||
            al_truthy(strbufp(dv)) ||
            al_truthy(pidp(dv)) ||
            al_truthy(futurep(dv))) { 5 } else { -1 }) }) }) }) }) }) }) }) }) }) }) }) }))
    }
}

/// Reads the masked object-kind subtag (bits 3..7) from an AIR-L heap object's header word at its base address.
pub fn xaire_href_hdr_kind(addr: Val, mem: XaaeMemMap) -> Val {
    let w = mem.get(addr);
    if w.is_none() {
        None
    } else if al_truthy(xaire_tag_head_p(w, sym("wraw"))) {
        (al_mod(nth(1, w), 256) & 248)
    } else if numberp(w) {
        (al_mod(w, 256) & 248)
    } else {
        None
    }
}

/// Recognizes special guard categories (fix, nil, number, list) alongside heap-header kinds.
pub fn xaire_guard_kind_p(k: Val) -> bool {
    (
        stringp(k) &&
        (
            (!xaire_kind_info(k).is_none()) ||
            ((k == "fix") || ((k == "nil") || ((k == "number") || (k == "list"))))
        )
    )
}

/// Checks whether a dereferenced value or heap href matches an AIR kind name (fix, nil, number, list, pair, vec, etc.).
pub fn xaire_val_is_kind_p(v: Val, kname: String, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, dv) = xaire_deref(v, dead_gens);
    if ok.is_none() {
        (None, dv)
    } else if (kname == "fix") {
        (true, xaire_fixnum_p(dv))
    } else if (kname == "nil") {
        (true, dv.is_none())
    } else if (kname == "number") {
        (true, (if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) { {
            let tg = nth(2, dv);
            let hk = xaire_href_hdr_kind(nth(1, dv), mem);
            ((tg == 6) || ((tg == 5) && (numberp(hk) && (hk == 216))))
        } } else { (numberp(dv) || f64p(dv)) }))
    } else if (kname == "list") {
        (true, (if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) { (nth(2, dv) == 1) } else { (
            dv.is_none() ||
            (pairp(dv) && ((!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))))
        ) }))
    } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) {
        let ki = xaire_kind_info(kname);
        let addr = nth(1, dv);
        let tg = nth(2, dv);
        let hk = xaire_href_hdr_kind(addr, mem);
        (true, if (kname == "vec") {
            ((tg == 5) && (numberp(hk) && ((hk == 104) || ((hk == 120) || (hk == 152)))))
        } else {
            ((!ki.is_none()) && ((tg == nth(1, ki)) && (numberp(hk) && (hk == nth(0, ki)))))
        })
    } else {
        (true, (if al_truthy(xaire_raw_p(dv)) { None } else { (if (kname == "pair") { (pairp(dv) && (!al_truthy(xaire_special_val_p(dv)))) } else { (if (kname == "string") { stringp(dv) } else { (if (kname == "symbol") { ((!dv.is_none()) && symbolp(dv)) } else { (if (kname == "closure") { xaire_tag_head_p(dv, sym("xaire-clo")) } else { (if (kname == "bigint") { (numberp(dv) && (!al_truthy(xaire_fixnum_p(dv)))) } else { (if (kname == "f64-vec") { f64_vecp(dv) } else { (if (kname == "pid") { pidp(dv) } else { (if (kname == "f32-vec") { f32_vecp(dv) } else { (if (kname == "vec") { if vecp(dv) {
            true
        } else {
            if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
                (
                    (nth(1, dv) == "vec") ||
                    ((nth(1, dv) == "raw-f64-struct") || (nth(1, dv) == "raw-i64-struct"))
                )
            } else {
                None
            }
        } } else { (if (kname == "raw-f64-struct") { if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
            (nth(1, dv) == "raw-f64-struct")
        } else {
            None
        } } else { (if (kname == "i64-vec") { i64_vecp(dv) } else { (if (kname == "raw-i64-struct") { if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
            (nth(1, dv) == "raw-i64-struct")
        } else {
            None
        } } else { (if (kname == "map") { mapp(dv) } else { (if (kname == "future") { al_or(futurep(dv), || xaire_tag_head_p(dv, sym("xaire-fut"))) } else { (if (kname == "i32-vec") { i32_vecp(dv) } else { (if (kname == "slice") { slicep(dv) } else { (if (kname == "strbuf") { strbufp(dv) } else { (if (kname == "f64") { f64p(dv) } else { (if (kname == "u8-vec") { u8_vecp(dv) } else { (if (kname == "cell") { if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
            (nth(1, dv) == "cell")
        } else {
            None
        } } else { (if (kname == "hnode") { if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
            (nth(1, dv) == "hnode")
        } else {
            None
        } } else { None }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }) }))
    }
}

/// Computes logical length of a collection, string, struct, href, or list for dynamic (len-of ...) fact verification.
pub fn xaire_val_len(v: Val, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, dv) = xaire_deref(v, dead_gens);
    if ok.is_none() {
        (None, dv)
    } else if vecp(dv) {
        (true, dv.len())
    } else if stringp(dv) {
        (true, dv.len())
    } else if mapp(dv) {
        (true, xaire_map_count(dv))
    } else if f64_vecp(dv) {
        (true, dv.len())
    } else if f32_vecp(dv) {
        (true, dv.len())
    } else if i64_vecp(dv) {
        (true, dv.len())
    } else if i32_vecp(dv) {
        (true, dv.len())
    } else if u8_vecp(dv) {
        (true, dv.len())
    } else if al_truthy(slicep(dv)) {
        (true, dv.len())
    } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
        (true, xaire_list_len(nth(2, dv)))
    } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (!mem.is_none())) {
        let addr = nth(1, dv);
        let htag = nth(2, dv);
        if (htag == 1) {
            let (okl, rlen) = xaire_rt_list_length(dv, dead_gens, mem, 0);
            if okl.is_none() {
                (None, rlen)
            } else {
                (true, head(rlen))
            }
        } else if (htag == 5) {
            let hk = xaire_href_hdr_kind(addr, mem);
            if ((hk == 104) ||
                (hk == 168) ||
                (hk == 56) ||
                (hk == 88) ||
                (hk == 136) ||
                (hk == 184) ||
                (hk == 248)) {
                (true, xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64")))
            } else if ((hk == 120) || (hk == 152)) {
                (true, al_div((xaire_href_totb(addr, mem) - 8), 8))
            } else if (hk == 200) {
                (true, xaire_unwrap_int(xaire_mem_load(mem, (addr + 24), "i64")))
            } else {
                (true, None)
            }
        } else {
            (true, None)
        }
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        xaire_list_len_deref(dv, dead_gens, 0)
    } else if dv.is_none() {
        (true, 0)
    } else {
        (true, None)
    }
}

/// Dynamically verifies a single AIR §4.2 fact (fix, nonzero, kind, tag, range, len-of) under --check-facts.
pub fn xaire_check_fact(v: Val, fact: Val, env: XaaeEnvMap, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: String) -> Val {
    let (ok0, dv) = xaire_deref(v, dead_gens);
    if ok0.is_none() {
        (None, dv)
    } else if stringp(fact) {
        if (fact == "fix") {
            if al_truthy(xaire_fixnum_p(dv)) {
                (true, None)
            } else {
                (None, vec![sym("fact-fail"), concat(ctx, ": expected fix, got ", xaire_format_val(v))])
            }
        } else if (fact == "nonzero") {
            let nv = xaire_unwrap_strict_int(dv);
            let fv = xaire_unwrap_f64(dv);
            if numberp(nv) {
                if (!(nv == 0)) {
                    (true, None)
                } else {
                    (None, vec![sym("fact-fail"), concat(ctx, ": expected nonzero, got 0")])
                }
            } else if f64p(fv) {
                if (!(fv == f64(0))) {
                    (true, None)
                } else {
                    (None, vec![sym("fact-fail"), concat(ctx, ": expected nonzero f64, got 0.0")])
                }
            } else {
                (None, vec![sym("fact-fail"), concat(ctx, ": nonzero on non-numeric ", xaire_format_val(v))])
            }
        } else {
            (true, None)
        }
    } else if pairp(fact) {
        let hd = head(fact);
        if (hd == "kind") {
            let k = nth(1, fact);
            let (ok, res) = xaire_val_is_kind_p(dv, k, dead_gens, mem);
            if ok.is_none() {
                (None, res)
            } else if al_truthy(res) {
                (true, None)
            } else {
                (None, vec![
                    sym("fact-fail"),
                    concat(ctx, ": expected (kind ", concat(k, concat("), got ", xaire_format_val(v))))
                ])
            }
        } else if (hd == "tag") {
            let tg = nth(1, fact);
            let (ok, actual) = xaire_val_tag(dv, dead_gens, mem);
            if ok.is_none() {
                (None, actual)
            } else if (actual == tg) {
                (true, None)
            } else {
                (None, vec![
                    sym("fact-fail"),
                    concat(ctx, ": expected (tag ", concat(tg.to_string(), concat("), got tag ", actual.to_string())))
                ])
            }
        } else if (hd == "range") {
            let lo = nth(1, fact);
            let hi = nth(2, fact);
            let nv = xaire_unwrap_strict_int(dv);
            if (numberp(nv) && (nv >= lo) && (nv <= hi)) {
                (true, None)
            } else {
                (None, vec![
                    sym("fact-fail"),
                    concat(ctx, ": expected (range ", concat(lo.to_string(), concat(" ", concat(hi.to_string(), concat("), got ", xaire_format_val(v))))))
                ])
            }
        } else if (hd == "len-of") {
            let tname = nth(1, fact);
            let nv = xaire_unwrap_strict_int(dv);
            let th = env.contains_key(tname);
            if (!al_truthy(th)) {
                (None, vec![sym("fact-fail"), concat(ctx, ": len-of target not in scope: ", tname)])
            } else {
                let (ok, tlen) = xaire_val_len(env.get(tname), dead_gens, mem);
                if ok.is_none() {
                    (None, tlen)
                } else if (numberp(nv) && numberp(tlen) && (nv == tlen)) {
                    (true, None)
                } else {
                    (None, vec![
                        sym("fact-fail"),
                        concat(ctx, ": expected (len-of ", concat(tname, concat(")=", concat(tlen.to_string(), concat(", got ", xaire_format_val(v))))))
                    ])
                }
            }
        } else {
            (true, None)
        }
    } else {
        (true, None)
    }
}

/// Checks a list of AIR facts against a value, halting on the first fact-fail or dead-arena trap.
pub fn xaire_check_facts_list(v: Val, facts: XaaeAnyList, env: XaaeEnvMap, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: String) -> Val {
    if facts.is_none() {
        (true, None)
    } else {
        let (ok, err) = xaire_check_fact(v, head(facts), env, dead_gens, mem, ctx);
        if ok.is_none() {
            (None, err)
        } else {
            xaire_check_facts_list(v, tail(facts), env, dead_gens, mem, ctx)
        }
    }
}

/// Initial virtual heap bump pointer (0x10000000) above the raw data segment.
pub fn xaire_hp_init() -> i64 {
    268435456
}

/// Initializes the simulated Thread Context map with nursery bounds, caps-mask, and virtual stack pointer.
pub fn xaire_tc_init() -> XaaeMemMap {
    let tc = HashMap::new();
    let tc_2 = map_put(tc, 0, 0);
    let tc_3 = map_put(tc_2, 16, 268435456);
    let tc_4 = map_put(tc_3, 24, 268500992);
    let tc_5 = map_put(tc_4, 32, 65536);
    let tc_6 = map_put(tc_5, 200, 0);
    let tc_7 = map_put(tc_6, 208, 0);
    let tc_8 = map_put(tc_7, 216, 0);
    let tc_9 = map_put(tc_8, 496, 1023);
    let tc_10 = map_put(tc_9, 65496, 0);
    let tc_11 = map_put(tc_10, -1, 268500992);
    let tc_12 = map_put(tc_11, -2, 536870912);
    tc_12
}

/// Encodes a runtime value into its 64-bit tagged Alien machine word representation (nil=7, t=19, fixnum<<3, href|tag).
pub fn xaire_val_to_word64(v: Val) -> Val {
    if al_truthy(xaire_tag_head_p(v, sym("xaire-href"))) {
        xaire_uwrap((nth(1, v) + nth(2, v)), 64)
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-ptr"))) {
        nth(1, v)
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-i64"))) {
        xaire_uwrap(nth(1, v), 64)
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-f64"))) {
        xaire_f64_to_bits(nth(1, v))
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-b1"))) {
        if al_truthy(nth(1, v)) {
            1
        } else {
            0
        }
    } else if v.is_none() {
        7
    } else if al_eq(v, true) {
        19
    } else if al_truthy(xaire_fixnum_p(v)) {
        xaire_uwrap((v * 8), 64)
    } else if f64p(v) {
        xaire_f64_to_bits(v)
    } else {
        0
    }
}

/// Decodes a 64-bit tagged Alien machine word back into nil, t, a signed fixnum, or a tagged heap href.
pub fn xaire_word64_to_val(u64: Val) -> Val {
    let tg = al_mod(u64, 8);
    if (u64 == 7) {
        None
    } else if (u64 == 19) {
        true
    } else if (tg == 0) {
        al_div(xaire_i64_wrap(u64), 8)
    } else {
        xaire_mk_href((u64 - tg), tg)
    }
}

/// Decode as a signed word, then arithmetically shift past the three tag bits.
/// This also discards nonzero tag bits on inputs that were not already aligned.
pub fn xaire_fix_word_to_val(w: Val) -> Val {
    let n = xaire_i64_wrap(w);
    if al_truthy(xaire_fixnum_p(n)) {
        (n >> 3)
    } else {
        al_div(n, 8)
    }
}

/// Extracts a 64-bit unsigned integer from a virtual-memory word cell (wraw, wval, or bare int).
pub fn xaire_word_as_u64(w: Val) -> Val {
    if w.is_none() {
        0
    } else if al_truthy(xaire_tag_head_p(w, sym("wraw"))) {
        nth(1, w)
    } else if al_truthy(xaire_tag_head_p(w, sym("wval"))) {
        xaire_val_to_word64(nth(1, w))
    } else if numberp(w) {
        xaire_uwrap(w, 64)
    } else {
        0
    }
}

/// Extracts a boxed runtime value from a virtual-memory word cell, preserving host objects stored as wval.
pub fn xaire_word_as_val(w: Val) -> Val {
    if w.is_none() {
        None
    } else if al_truthy(xaire_tag_head_p(w, sym("wval"))) {
        nth(1, w)
    } else if al_truthy(xaire_tag_head_p(w, sym("wraw"))) {
        xaire_word64_to_val(nth(1, w))
    } else if numberp(w) {
        xaire_word64_to_val(xaire_uwrap(w, 64))
    } else {
        w
    }
}

/// Reads a single byte from an arbitrary byte address inside the 8-byte-aligned word memory map.
pub fn xaire_read_byte(mem: XaaeMemMap, addr: Val) -> i64 {
    let off = al_mod(addr, 8);
    let waddr = (addr - off);
    let u = xaire_word_as_u64(mem.get(waddr));
    al_mod(al_div(u, xaire_pow2((off * 8))), 256)
}

/// Updates a single byte inside an 8-byte word cell, converting the touched word into raw wraw bits.
pub fn xaire_write_byte(mem: XaaeMemMap, addr: Val, b: Val) -> XaaeMemMap {
    let off = al_mod(addr, 8);
    let waddr = (addr - off);
    let u = xaire_word_as_u64(mem.get(waddr));
    let sh = xaire_pow2((off * 8));
    let oldb = al_mod(al_div(u, sh), 256);
    let nu = ((u - (oldb * sh)) + (al_mod(b, 256) * sh));
    map_put(mem, waddr, vec![sym("wraw"), nu])
}

/// Tail-recursively reads n little-endian bytes from virtual memory into an unsigned integer.
pub fn xaire_read_bytes_le_loop(mem: XaaeMemMap, addr: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let b = xaire_read_byte(mem, (addr + i));
        xaire_read_bytes_le_loop(mem, addr, al_wrap((i + 1)), n, (acc + (b * xaire_pow2((i * 8)))))
    }
}

/// Tail-recursively writes the low n little-endian bytes of an unsigned integer into virtual memory.
pub fn xaire_write_bytes_le_loop(mem: XaaeMemMap, addr: Val, u: Val, i: i64, n: i64) -> XaaeMemMap {
    if (i >= n) {
        mem
    } else {
        xaire_write_bytes_le_loop(xaire_write_byte(mem, (addr + i), al_mod(u, 256)), addr, al_div(u, 256), al_wrap((i + 1)), n)
    }
}

/// Loads a typed AIR value (val, ptr, f64, f32, b1, i64..i8) from virtual memory, preserving wval on aligned val loads.
pub fn xaire_mem_load(mem: XaaeMemMap, addr: Val, ty: Val) -> Val {
    if ((ty == "val") && (al_mod(addr, 8) == 0)) {
        xaire_word_as_val(mem.get(addr))
    } else if (ty == "val") {
        xaire_word64_to_val(xaire_read_bytes_le_loop(mem, addr, 0, 8, 0))
    } else if (ty == "ptr") {
        let u = if (al_mod(addr, 8) == 0) {
            xaire_word_as_u64(mem.get(addr))
        } else {
            xaire_read_bytes_le_loop(mem, addr, 0, 8, 0)
        };
        xaire_mk_ptr(u)
    } else if (ty == "f64") {
        let u = if (al_mod(addr, 8) == 0) {
            xaire_word_as_u64(mem.get(addr))
        } else {
            xaire_read_bytes_le_loop(mem, addr, 0, 8, 0)
        };
        xaire_mk_f64(xaire_bits_to_f64(u))
    } else if (ty == "f32") {
        let u = xaire_read_bytes_le_loop(mem, addr, 0, 4, 0);
        xaire_mk_f64(xaire_bits32_to_f64(u))
    } else if (ty == "b1") {
        let b = xaire_read_byte(mem, addr);
        xaire_mk_b1((!(b == 0)))
    } else if (ty == "i64") {
        let u = if (al_mod(addr, 8) == 0) {
            xaire_word_as_u64(mem.get(addr))
        } else {
            xaire_read_bytes_le_loop(mem, addr, 0, 8, 0)
        };
        xaire_mk_i64(u)
    } else if ((ty == "i32") || (ty == "i16") || (ty == "i8")) {
        let w = xaire_type_bits(ty);
        let nb = al_div(w, 8);
        let u = xaire_read_bytes_le_loop(mem, addr, 0, nb, 0);
        xaire_mk_int_typed(u, ty)
    } else {
        xaire_mk_i64(xaire_read_bytes_le_loop(mem, addr, 0, 8, 0))
    }
}

/// Stores a typed AIR value into virtual memory, using wval for aligned val stores and little-endian bytes otherwise.
pub fn xaire_mem_store(mem: XaaeMemMap, addr: Val, ty: Val, v: Val) -> XaaeMemMap {
    if ((ty == "val") && (al_mod(addr, 8) == 0)) {
        map_put(mem, addr, vec![sym("wval"), v])
    } else if (ty == "val") {
        xaire_write_bytes_le_loop(mem, addr, xaire_val_to_word64(v), 0, 8)
    } else if (ty == "ptr") {
        let u = xaire_uwrap(xaire_unwrap_int(v), 64);
        if (al_mod(addr, 8) == 0) {
            map_put(mem, addr, vec![sym("wraw"), u])
        } else {
            xaire_write_bytes_le_loop(mem, addr, u, 0, 8)
        }
    } else if (ty == "f64") {
        let u = xaire_f64_to_bits(xaire_unwrap_f64(v));
        if (al_mod(addr, 8) == 0) {
            map_put(mem, addr, vec![sym("wraw"), u])
        } else {
            xaire_write_bytes_le_loop(mem, addr, u, 0, 8)
        }
    } else if (ty == "f32") {
        let u = xaire_f64_to_bits32(xaire_unwrap_f64(v));
        xaire_write_bytes_le_loop(mem, addr, u, 0, 4)
    } else if (ty == "b1") {
        xaire_write_byte(mem, addr, (if al_truthy(xaire_b1_true_p(v)) { 1 } else { 0 }))
    } else if (ty == "i64") {
        let u = xaire_uwrap(xaire_unwrap_int(v), 64);
        if (al_mod(addr, 8) == 0) {
            map_put(mem, addr, vec![sym("wraw"), u])
        } else {
            xaire_write_bytes_le_loop(mem, addr, u, 0, 8)
        }
    } else if ((ty == "i32") || (ty == "i16") || (ty == "i8")) {
        let w = xaire_type_bits(ty);
        let nb = al_div(w, 8);
        let u = xaire_uwrap(xaire_unwrap_int(v), w);
        xaire_write_bytes_le_loop(mem, addr, u, 0, nb)
    } else {
        xaire_write_bytes_le_loop(mem, addr, xaire_uwrap(xaire_unwrap_int(v), 64), 0, 8)
    }
}

/// Validates that the stored value matches the float or integer/pointer memory type before calling xaire-mem-store.
pub fn xaire_mem_store_safe(mem: XaaeMemMap, addr: Val, ty: Val, v: Val, op: String) -> Val {
    if ((ty == "f64") || (ty == "f32")) {
        let fv = xaire_unwrap_f64(v);
        if f64p(fv) {
            (true, xaire_mem_store(mem, addr, ty, v))
        } else {
            (None, vec![sym("trap"), "type", concat(op, ": expected f64 for ", concat(ty, " store"))])
        }
    } else if ((ty == "ptr") || (ty == "i64") || (ty == "i32") || (ty == "i16") || (ty == "i8")) {
        let iv = xaire_unwrap_int(v);
        if numberp(iv) {
            (true, xaire_mem_store(mem, addr, ty, v))
        } else {
            (None, vec![sym("trap"), "type", concat(op, ": expected int/ptr for ", concat(ty, " store"))])
        }
    } else {
        (true, xaire_mem_store(mem, addr, ty, v))
    }
}

/// Checks whether the 8-byte word containing an address belongs to a dead arena generation, trapping on UAF.
pub fn xaire_check_addr_live(addr: Val, dead_gens: XaaeGenSet, alloc_gens: XaaeIntMap) -> Val {
    let aligned = (addr - al_mod(addr, 8));
    let agen = alloc_gens.get(aligned);
    if (numberp(agen) && dead_gens.contains_key(agen)) {
        (None, vec![
            sym("trap"),
            "arena-use-after-free",
            concat("access to dead arena address 0x", xaire_to_hex(addr))
        ])
    } else {
        (true, addr)
    }
}

/// Extracts an effective base address from a ptr, tag-folded href (base + tag), or int and verifies arena liveness.
pub fn xaire_base_addr(base: Val, dead_gens: XaaeGenSet, alloc_gens: XaaeIntMap) -> Val {
    let (ok, dv) = xaire_deref(base, dead_gens);
    if ok.is_none() {
        (None, dv)
    } else {
        let addr = (if al_truthy(xaire_tag_head_p(dv, sym("xaire-ptr"))) { nth(1, dv) } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) { (nth(1, dv) + nth(2, dv)) } else { (if numberp(dv) { dv } else { None }) }) });
        if addr.is_none() {
            (None, vec![sym("trap"), "type", concat("expected ptr/val address, got ", xaire_format_val(base))])
        } else {
            xaire_check_addr_live(addr, dead_gens, alloc_gens)
        }
    }
}

/// Forward word-granularity copy loop preserving wval boxed entries when src, dst, and length are 8-byte aligned.
pub fn xaire_memcpy_words_loop(mem: XaaeMemMap, dst: Val, src: Val, i: Val, n: Val) -> XaaeMemMap {
    if (i >= n) {
        mem
    } else {
        let w = mem.get((src + i));
        let nm = (if w.is_none() { map_del(mem, (dst + i)) } else { map_put(mem, (dst + i), w) });
        xaire_memcpy_words_loop(nm, dst, src, (i + 8), n)
    }
}

/// Zero-initializes 8-byte words across an allocated stack buffer for l.alloca.
pub fn xaire_zero_mem_loop(mem: XaaeMemMap, base: Val, off: i64, limit: i64) -> XaaeMemMap {
    if (off >= limit) {
        mem
    } else {
        xaire_zero_mem_loop(map_put(mem, (base + off), vec![sym("wraw"), 0]), base, (off + 8), limit)
    }
}

/// Backward word-granularity copy loop preserving wval entries for overlapping aligned regions.
pub fn xaire_memcpy_words_rev_loop(mem: XaaeMemMap, dst: Val, src: Val, i: Val) -> XaaeMemMap {
    if (i < 0) {
        mem
    } else {
        let w = mem.get((src + i));
        let nm = (if w.is_none() { map_del(mem, (dst + i)) } else { map_put(mem, (dst + i), w) });
        xaire_memcpy_words_rev_loop(nm, dst, src, (i - 8))
    }
}

/// Forward byte-by-byte memory copy loop for unaligned transfers.
pub fn xaire_memcpy_loop(mem: XaaeMemMap, dst: Val, src: Val, i: Val, n: Val) -> XaaeMemMap {
    if (i >= n) {
        mem
    } else {
        let b = xaire_read_byte(mem, (src + i));
        xaire_memcpy_loop(xaire_write_byte(mem, (dst + i), b), dst, src, (i + 1), n)
    }
}

/// Backward byte-by-byte memory copy loop handling overlapping unaligned transfers safely.
pub fn xaire_memcpy_rev_loop(mem: XaaeMemMap, dst: Val, src: Val, i: Val) -> XaaeMemMap {
    if (i < 0) {
        mem
    } else {
        let b = xaire_read_byte(mem, (src + i));
        xaire_memcpy_rev_loop(xaire_write_byte(mem, (dst + i), b), dst, src, (i - 1))
    }
}

/// Copies n bytes in virtual memory, preserving wval objects on aligned copies and handling overlap safely.
pub fn xaire_memcpy(mem: XaaeMemMap, dst: Val, src: Val, n: Val) -> XaaeMemMap {
    if (n <= 0) {
        mem
    } else if ((al_mod(dst, 8) == 0) && (al_mod(src, 8) == 0) && (al_mod(n, 8) == 0)) {
        if ((dst > src) && (dst < (src + n))) {
            xaire_memcpy_words_rev_loop(mem, dst, src, (n - 8))
        } else {
            xaire_memcpy_words_loop(mem, dst, src, 0, n)
        }
    } else if ((dst > src) && (dst < (src + n))) {
        xaire_memcpy_rev_loop(mem, dst, src, (n - 1))
    } else {
        xaire_memcpy_loop(mem, dst, src, 0, n)
    }
}

/// Tail-recursive byte fill loop implementing AIR-L l.memset.
pub fn xaire_memset_loop(mem: XaaeMemMap, dst: Val, bytev: Val, i: Val, n: Val) -> XaaeMemMap {
    if (i >= n) {
        mem
    } else {
        xaire_memset_loop(xaire_write_byte(mem, (dst + i), bytev), dst, bytev, (i + 1), n)
    }
}

/// Wraps a successful parser result as (t . value).
pub fn xaire_ok(v: Val) -> XaaeParseRes {
    cons(true, v)
}

/// Wraps a parser failure diagnostic as (nil . message).
pub fn xaire_err(msg: String) -> XaaeParseRes {
    cons(None, msg)
}

/// Tests whether a parser result pair represents an error.
pub fn xaire_err_p(r: XaaeParseRes) -> bool {
    head(r).is_none()
}

/// Tail-recursively maps an effect-polymorphic fallible parser function over a list, short-circuiting on the first error.
// !caps: !e
pub fn xaire_parse_map_loop<A>(parse_fn: impl Fn(A) -> XaaeParseRes, xs: Vec<A>, acc: XaaeAnyList) -> XaaeParseRes {
    if xs.is_none() {
        xaire_ok(reverse(acc))
    } else {
        let r = parse_fn(head(xs));
        if al_truthy(xaire_err_p(r)) {
            r
        } else {
            xaire_parse_map_loop(parse_fn, tail(xs), cons(tail(r), acc))
        }
    }
}

/// Parses S-expressions non-trappingly via `try-parse-lisp` (skipping an optional `#!` shebang),
/// returning `(t . forms)` on success or `(nil . msg)` on syntax error.
pub fn xaire_safe_parse_lisp(src: String) -> XaaeParseRes {
    let r = try_parse_lisp(src);
    if al_eq(r[0], sym("ok")) {
        xaire_ok(r[1])
    } else {
        xaire_err(r[1])
    }
}

/// Recognizes valid AIR scalar type names (val, i64/i32/i16/i8, f64/f32, ptr, b1).
pub fn xaire_scalar_type_p(ty: Val) -> bool {
    (
        (ty == "val") ||
        (
            (ty == "i64") ||
            (
                (ty == "i32") ||
                (
                    (ty == "i16") ||
                    ((ty == "i8") || ((ty == "f64") || ((ty == "f32") || ((ty == "ptr") || (ty == "b1")))))
                )
            )
        )
    )
}

/// Recognizes valid SIMD vector lane element types (i64..i8, f64, f32).
pub fn xaire_vec_elem_p(ty: Val) -> bool {
    (
        (ty == "i64") ||
        ((ty == "i32") || ((ty == "i16") || ((ty == "i8") || ((ty == "f64") || (ty == "f32")))))
    )
}

/// Parses an AIR scalar type name or SIMD vector type form `(v|vec ELEM LANES)`.
pub fn xaire_parse_type(form: Val) -> XaaeParseRes {
    if symbolp(form) {
        let s = symbol_to_string(form);
        if al_truthy(xaire_scalar_type_p(s)) {
            xaire_ok(s)
        } else {
            xaire_err(concat("invalid type ", s))
        }
    } else if stringp(form) {
        if al_truthy(xaire_scalar_type_p(form)) {
            xaire_ok(form)
        } else {
            xaire_err(concat("invalid type ", form))
        }
    } else if (pairp(form) && al_truthy(xaire_proper_list_p(form)) && (xaire_list_len(form) == 3)) {
        let hd = xaire_ident_str(head(form));
        let el = xaire_ident_str(nth(1, form));
        let lanes = nth(2, form);
        if (((hd == "v") || (hd == "vec")) &&
            stringp(el) &&
            al_truthy(xaire_vec_elem_p(el)) &&
            numberp(lanes) &&
            (lanes >= 1) &&
            (lanes <= 65536)) {
            xaire_ok(vec![sym("vec"), el, lanes])
        } else {
            xaire_err("invalid vector type")
        }
    } else {
        xaire_err("invalid type form")
    }
}

/// Recognizes valid bare symbolic AIR §4.2 fact names (fix, nonzero, immutable, unique, young, noescape).
pub fn xaire_fact_valid_str_p(s: Val) -> bool {
    (
        (s == "fix") ||
        (
            (s == "nonzero") ||
            ((s == "immutable") || ((s == "unique") || ((s == "young") || (s == "noescape"))))
        )
    )
}

/// Parses a single AIR fact annotation: bare fact name or structured `(kind K)`, `(tag N)`, `(range LO HI)`, `(len-of V)`.
pub fn xaire_parse_fact(form: Val) -> XaaeParseRes {
    if symbolp(form) {
        let s = symbol_to_string(form);
        if al_truthy(xaire_fact_valid_str_p(s)) {
            xaire_ok(s)
        } else {
            xaire_err(concat("invalid fact ", s))
        }
    } else if stringp(form) {
        if al_truthy(xaire_fact_valid_str_p(form)) {
            xaire_ok(form)
        } else {
            xaire_err(concat("invalid fact ", form))
        }
    } else if (pairp(form) && al_truthy(xaire_proper_list_p(form))) {
        let hd = xaire_ident_str(head(form));
        let n = xaire_list_len(form);
        if ((hd == "kind") && (n == 2)) {
            let k = xaire_ident_str(nth(1, form));
            if (stringp(k) && (!xaire_kind_info(k).is_none())) {
                xaire_ok(vec!["kind", k])
            } else {
                xaire_err("invalid kind in fact")
            }
        } else if ((hd == "tag") && (n == 2)) {
            let tg = nth(1, form);
            if (numberp(tg) && (tg >= 0) && (tg <= 7)) {
                xaire_ok(vec!["tag", tg])
            } else {
                xaire_err("invalid tag in fact")
            }
        } else if ((hd == "range") && (n == 3)) {
            let lo = nth(1, form);
            let hi = nth(2, form);
            if (numberp(lo) && numberp(hi) && (lo <= hi)) {
                xaire_ok(vec!["range", lo, hi])
            } else {
                xaire_err("invalid range in fact")
            }
        } else if ((hd == "len-of") && (n == 2)) {
            let vn = xaire_val_ident_str(nth(1, form));
            if stringp(vn) {
                xaire_ok(vec!["len-of", vn])
            } else {
                xaire_err("invalid len-of in fact")
            }
        } else {
            xaire_err("invalid fact form")
        }
    } else {
        xaire_err("invalid fact form")
    }
}

/// Tail-recursively parses a list of AIR fact annotations, short-circuiting on the first error.
pub fn xaire_parse_facts_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    xaire_parse_map_loop(xaire_parse_fact, xs, acc)
}

/// Parses a function or block parameter as bare `name` (default val) or `(name type [facts...])`.
pub fn xaire_parse_param(form: Val) -> XaaeParseRes {
    if symbolp(form) {
        let nm = xaire_val_ident_str(form);
        if nm.is_none() {
            xaire_err("invalid param name")
        } else {
            xaire_ok(vec![nm, "val", None])
        }
    } else if (pairp(form) && al_truthy(xaire_proper_list_p(form)) && (xaire_list_len(form) >= 2)) {
        let nm = xaire_val_ident_str(head(form));
        if nm.is_none() {
            xaire_err("invalid param name")
        } else {
            let tr = xaire_parse_type(nth(1, form));
            if al_truthy(xaire_err_p(tr)) {
                tr
            } else {
                let rest = tail(tail(form));
                if rest.is_none() {
                    xaire_ok(vec![nm, tail(tr), None])
                } else if tail(rest).is_none() {
                    let f1 = head(rest);
                    if f1.is_none() {
                        xaire_ok(vec![nm, tail(tr), None])
                    } else {
                        let sfr = xaire_parse_fact(f1);
                        if (!al_truthy(xaire_err_p(sfr))) {
                            xaire_ok(vec![nm, tail(tr), vec![tail(sfr)]])
                        } else if (pairp(f1) && al_truthy(xaire_proper_list_p(f1))) {
                            let lfr = xaire_parse_facts_loop(f1, None);
                            if al_truthy(xaire_err_p(lfr)) {
                                lfr
                            } else {
                                xaire_ok(vec![nm, tail(tr), tail(lfr)])
                            }
                        } else {
                            sfr
                        }
                    }
                } else {
                    let fr = xaire_parse_facts_loop(rest, None);
                    if al_truthy(xaire_err_p(fr)) {
                        fr
                    } else {
                        xaire_ok(vec![nm, tail(tr), tail(fr)])
                    }
                }
            }
        }
    } else {
        xaire_err("malformed parameter")
    }
}

/// Parses a parameter list into `(name type facts)` triples.
pub fn xaire_parse_params_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    xaire_parse_map_loop(xaire_parse_param, xs, acc)
}

/// Parses the return type list following `->` in a function signature.
pub fn xaire_parse_rets_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    xaire_parse_map_loop(xaire_parse_type, xs, acc)
}

/// Checks whether a string uses the `#x...` / `#X...` 64-bit IEEE-754 hex float literal prefix.
pub fn xaire_hex_imm_p(s: String) -> bool {
    let n = s.len();
    if ((n < 3) || (n > 18)) {
        None
    } else {
        ((al_at(s, 0) == 35) && ((al_at(s, 1) == 120) || (al_at(s, 1) == 88)))
    }
}

/// Advances an index past contiguous ASCII decimal digits for float literal validation.
pub fn xaire_scan_digits(s: String, i: i64, n: i64) -> i64 {
    if ((i >= n) || (al_at(s, i) < 48) || (al_at(s, i) > 57)) {
        i
    } else {
        xaire_scan_digits(s, al_wrap((i + 1)), n)
    }
}

/// Validates decimal/scientific float literal syntax so invalid text traps cleanly before calling host `f64`.
pub fn xaire_fl_lit_valid_p(s: String) -> bool {
    let n = s.len();
    let c0 = (if (n > 0) { al_at(s, 0) } else { 0 });
    let i1 = (if ((c0 == 45) || (c0 == 43)) { 1 } else { 0 });
    let e1 = xaire_scan_digits(s, i1, n);
    if (e1 == i1) {
        None
    } else {
        let dot = ((e1 < n) && (al_at(s, e1) == 46));
        let e2 = (if al_truthy(dot) { xaire_scan_digits(s, al_wrap((e1 + 1)), n) } else { e1 });
        if (al_truthy(dot) && (e2 == al_wrap((e1 + 1)))) {
            None
        } else {
            let e3 = if ((e2 < n) && ((al_at(s, e2) == 101) || (al_at(s, e2) == 69))) {
                {
                    let j = if ((al_wrap((e2 + 1)) < n) &&
                            ((al_at(s, al_wrap((e2 + 1))) == 45) || (al_at(s, al_wrap((e2 + 1))) == 43))) {
                        al_wrap((e2 + 2))
                    } else {
                        al_wrap((e2 + 1))
                    };
                    let k = xaire_scan_digits(s, j, n);
                    if (k == j) {
                        -1
                    } else {
                        k
                    }
                }
            } else {
                e2
            };
            (e3 == n)
        }
    }
}

/// Parses a float token string supporting `#x` IEEE-754 bit patterns, +/-inf, nan, and validated decimal literals.
pub fn xaire_parse_f64_str(s: String) -> Val {
    let low = string_downcase(s);
    if al_truthy(xaire_hex_imm_p(s)) {
        let u = xaire_parse_hex((&s[2..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if u.is_none() {
            None
        } else {
            xaire_bits_to_f64(u)
        }
    } else if ((low == "inf") || (low == "+inf")) {
        xaire_f64_inf()
    } else if (low == "-inf") {
        xaire_f64_ninf()
    } else if (low == "nan") {
        xaire_f64_nan()
    } else if al_truthy(xaire_fl_lit_valid_p(s)) {
        f64(s)
    } else {
        None
    }
}

/// Parses the argument of an `(f ...)` immediate float operand into an `imm-f` AST node.
pub fn xaire_parse_f_operand(v: Val) -> XaaeParseRes {
    if f64p(v) {
        xaire_ok(vec![sym("imm-f"), v])
    } else if numberp(v) {
        xaire_ok(vec![sym("imm-f"), f64(v)])
    } else if (symbolp(v) || stringp(v)) {
        let s = (if symbolp(v) { symbol_to_string(v) } else { v });
        let fv = xaire_parse_f64_str(s);
        if f64p(fv) {
            xaire_ok(vec![sym("imm-f"), fv])
        } else {
            xaire_err(concat("invalid float literal ", s))
        }
    } else {
        xaire_err("invalid (f ...) operand")
    }
}

/// Parses a non-block AIR operand: variable, literal, or tagged form (quote, i, f, sym, str, data, type, kind, fact, vec).
pub fn xaire_parse_simple_op(form: Val) -> XaaeParseRes {
    if form.is_none() {
        xaire_ok(vec![sym("imm-nil")])
    } else if (form == true) {
        xaire_ok(vec![sym("imm-t")])
    } else if symbolp(form) {
        let s = symbol_to_string(form);
        if (s.len() > 0) {
            xaire_ok(vec![sym("var"), s])
        } else {
            xaire_err("empty var name")
        }
    } else if numberp(form) {
        xaire_ok(vec![sym("imm-i"), form])
    } else if f64p(form) {
        xaire_ok(vec![sym("imm-f"), form])
    } else if stringp(form) {
        xaire_ok(vec![sym("imm-str"), form])
    } else if (pairp(form) && al_truthy(xaire_proper_list_p(form))) {
        let hd = xaire_ident_str(head(form));
        let n = xaire_list_len(form);
        if ((hd == "quote") && (n == 2)) {
            xaire_ok(vec![sym("imm-quote"), nth(1, form)])
        } else if ((hd == "i") && (n == 2) && numberp(nth(1, form))) {
            xaire_ok(vec![sym("imm-i"), nth(1, form)])
        } else if ((hd == "f") && (n == 2)) {
            xaire_parse_f_operand(nth(1, form))
        } else if ((hd == "sym") && (n == 2)) {
            let v = nth(1, form);
            if symbolp(v) {
                xaire_ok(vec![sym("imm-sym"), symbol_to_string(v)])
            } else if stringp(v) {
                xaire_ok(vec![sym("imm-sym"), string_downcase(v)])
            } else {
                xaire_err("invalid (sym ...)")
            }
        } else if ((hd == "str") && (n == 2) && stringp(nth(1, form))) {
            xaire_ok(vec![sym("imm-str"), nth(1, form)])
        } else if ((hd == "data") && (n == 2)) {
            let lbl = xaire_ident_str(nth(1, form));
            if lbl.is_none() {
                xaire_err("invalid (data ...)")
            } else {
                xaire_ok(vec![sym("imm-data"), lbl])
            }
        } else if ((hd == "type") && (n == 2)) {
            let tr = xaire_parse_type(nth(1, form));
            if al_truthy(xaire_err_p(tr)) {
                tr
            } else {
                xaire_ok(vec![sym("imm-type"), tail(tr)])
            }
        } else if ((hd == "kind") && (n == 2)) {
            let k = xaire_ident_str(nth(1, form));
            if al_truthy(xaire_guard_kind_p(k)) {
                xaire_ok(vec![sym("imm-kind"), k])
            } else {
                xaire_err("unknown kind")
            }
        } else if ((hd == "fact") && (n == 2)) {
            let fr = xaire_parse_fact(nth(1, form));
            if al_truthy(xaire_err_p(fr)) {
                fr
            } else {
                xaire_ok(vec![sym("imm-fact"), tail(fr)])
            }
        } else if ((hd == "v") || (hd == "vec")) {
            let tr = xaire_parse_type(form);
            if al_truthy(xaire_err_p(tr)) {
                tr
            } else {
                xaire_ok(vec![sym("imm-type"), tail(tr)])
            }
        } else {
            xaire_err("malformed operand form")
        }
    } else {
        xaire_err("malformed operand")
    }
}

/// Parses the edge-argument operand list of a block target reference.
pub fn xaire_parse_blk_ref_args(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    xaire_parse_map_loop(xaire_parse_simple_op, xs, acc)
}

/// Parses a block target reference `bname` or `(bname arg...)` into a `blk-ref` AST node.
pub fn xaire_parse_blk_ref(form: Val) -> XaaeParseRes {
    if (symbolp(form) || stringp(form)) {
        let bn = xaire_ident_str(form);
        if bn.is_none() {
            xaire_err("empty block ref")
        } else {
            xaire_ok(vec![sym("blk-ref"), bn, None])
        }
    } else if (pairp(form) && al_truthy(xaire_proper_list_p(form))) {
        let bn = xaire_ident_str(head(form));
        if bn.is_none() {
            xaire_err("empty block ref")
        } else {
            let ar = xaire_parse_blk_ref_args(tail(form), None);
            if al_truthy(xaire_err_p(ar)) {
                ar
            } else {
                xaire_ok(vec![sym("blk-ref"), bn, tail(ar)])
            }
        }
    } else {
        xaire_err("malformed block ref")
    }
}

/// Parse `(blk name ...)` specially; avoid walking other operand lists twice.
pub fn xaire_parse_operand(form: Val) -> XaaeParseRes {
    if (pairp(form) &&
        pairp(tail(form)) &&
        (xaire_ident_str(head(form)) == "blk") &&
        al_truthy(xaire_proper_list_p(tail(form)))) {
        xaire_parse_blk_ref(tail(form))
    } else {
        xaire_parse_simple_op(form)
    }
}

/// Tail-recursively parses a sequence of general AIR operands.
pub fn xaire_parse_op_list(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    xaire_parse_map_loop(xaire_parse_operand, xs, acc)
}

/// Identifies memory, atomic, and SIMD load/store ops that accept an optional leading type operand.
pub fn xaire_op_takes_type0_p(op: String) -> bool {
    (
        (op == "l.load") ||
        (
            (op == "l.load.imm") ||
            (
                (op == "l.load.vol") ||
                (
                    (op == "l.store") ||
                    (
                        (op == "l.loadx") ||
                        (
                            (op == "l.storex") ||
                            (
                                (op == "l.load.acq") ||
                                (
                                    (op == "l.load.sc") ||
                                    (
                                        (op == "l.store.rel") ||
                                        (
                                            (op == "l.store.sc") ||
                                            (
                                                (op == "l.cas") ||
                                                ((op == "l.xchg") || ((op == "l.xadd") || ((op == "v.load") || (op == "v.store"))))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Identifies call, closure, CPU, syscall, symbol-address, and trap ops whose first operand is a bare symbol name.
pub fn xaire_op_takes_sym0_p(op: String) -> bool {
    (
        (op == "call") ||
        (
            (op == "call.u") ||
            (
                (op == "call.rt") ||
                (
                    (op == "call.ext") ||
                    (
                        (op == "call.ext.raw") ||
                        (
                            (op == "tailcall") ||
                            (
                                (op == "tailcall.u") ||
                                (
                                    (op == "tailcall.rt") ||
                                    (
                                        (op == "h.clo.new") ||
                                        ((op == "l.cpu.has") || ((op == "l.sys") || ((op == "l.sym.addr") || (op == "trap"))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Tests whether a raw S-expression form is an explicit `(type ...)` wrapper or valid bare AIR type.
pub fn xaire_type_form_p(x: Val) -> bool {
    al_or(
        if pairp(x) {
            (if al_truthy(xaire_proper_list_p(x)) { (xaire_ident_str(head(x)) == "type") } else { None })
        } else {
            None
        },
        || (!al_truthy(xaire_err_p(xaire_parse_type(x))))
    )
}

/// Parses a leading type operand (explicit `(type T)` or bare `T`) into an `imm-type` node.
pub fn xaire_parse_type_arg0(a0: Val) -> XaaeParseRes {
    if (pairp(a0) && al_truthy(xaire_proper_list_p(a0)) && (xaire_ident_str(head(a0)) == "type")) {
        xaire_parse_simple_op(a0)
    } else {
        let tr = xaire_parse_type(a0);
        if al_truthy(xaire_err_p(tr)) {
            tr
        } else {
            xaire_ok(vec![sym("imm-type"), tail(tr)])
        }
    }
}

/// Parses a leading bare symbol or string name as an `imm-sym` node, falling back to general operand parsing.
pub fn xaire_parse_sym_arg0(a0: Val) -> XaaeParseRes {
    if (symbolp(a0) && (!(a0 == true))) {
        let s = symbol_to_string(a0);
        if (s.len() > 0) {
            xaire_ok(vec![sym("imm-sym"), s])
        } else {
            xaire_err("empty sym arg0")
        }
    } else if stringp(a0) {
        if (a0.len() > 0) {
            xaire_ok(vec![sym("imm-sym"), a0])
        } else {
            xaire_err("empty str arg0")
        }
    } else {
        xaire_parse_operand(a0)
    }
}

/// Parses the kind operand of `h.is` / `h.check` (bare kind or `(kind K)`), including `fix`, `nil`, `number`, and `list`.
pub fn xaire_parse_kind_arg0(a0: Val) -> XaaeParseRes {
    if (pairp(a0) && al_truthy(xaire_proper_list_p(a0)) && (xaire_ident_str(head(a0)) == "kind")) {
        xaire_parse_simple_op(a0)
    } else {
        let k = xaire_ident_str(a0);
        if al_truthy(xaire_guard_kind_p(k)) {
            xaire_ok(vec![sym("imm-kind"), k])
        } else {
            xaire_err("unknown kind")
        }
    }
}

/// Parses the fact operand of `h.refine` (bare fact or `(fact F)`) into an `imm-fact` node.
pub fn xaire_parse_fact_arg(a1: Val) -> XaaeParseRes {
    if (pairp(a1) && al_truthy(xaire_proper_list_p(a1)) && (xaire_ident_str(head(a1)) == "fact")) {
        xaire_parse_simple_op(a1)
    } else {
        let fr = xaire_parse_fact(a1);
        if al_truthy(xaire_err_p(fr)) {
            fr
        } else {
            xaire_ok(vec![sym("imm-fact"), tail(fr)])
        }
    }
}

/// Parses a `switch` / `h.case` dispatch key (nil, t, int, symbol, string, or tagged `(i|sym|str ...)`).
pub fn xaire_parse_sw_key(k: Val) -> XaaeParseRes {
    if k.is_none() {
        xaire_ok(vec![sym("k-nil")])
    } else if al_eq(k, true) {
        xaire_ok(vec![sym("k-t")])
    } else if numberp(k) {
        xaire_ok(vec![sym("k-int"), k])
    } else if symbolp(k) {
        xaire_ok(vec![sym("k-sym"), symbol_to_string(k)])
    } else if stringp(k) {
        xaire_ok(vec![sym("k-str"), k])
    } else if (pairp(k) && al_truthy(xaire_proper_list_p(k)) && (xaire_list_len(k) == 2)) {
        let hd = xaire_ident_str(head(k));
        if ((hd == "i") && numberp(nth(1, k))) {
            xaire_ok(vec![sym("k-int"), nth(1, k)])
        } else if (hd == "sym") {
            let s = xaire_ident_str(nth(1, k));
            if stringp(s) {
                xaire_ok(vec![sym("k-sym"), s])
            } else {
                xaire_err("invalid switch key")
            }
        } else if ((hd == "str") && stringp(nth(1, k))) {
            xaire_ok(vec![sym("k-str"), nth(1, k)])
        } else {
            xaire_err("invalid switch key")
        }
    } else {
        xaire_err("invalid switch key")
    }
}

/// Distinguishes a single tagged switch key `(i|sym|str V)` from a grouped list of multiple keys sharing one arm.
pub fn xaire_sw_key_tag_list_p(k: Val) -> bool {
    if pairp(k) {
        if al_truthy(xaire_proper_list_p(k)) {
            if (xaire_list_len(k) == 2) {
                {
                    let hd = xaire_ident_str(head(k));
                    ((hd == "i") || ((hd == "sym") || (hd == "str")))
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

/// Expands a multi-key arm `((k1 k2 ...) target)` into individual `sw-arm` nodes targeting the same block.
pub fn xaire_parse_sw_key_group(ks: XaaeAnyList, bref: Val, acc: XaaeAnyList) -> XaaeParseRes {
    if ks.is_none() {
        xaire_ok(reverse(acc))
    } else {
        let kr = xaire_parse_sw_key(head(ks));
        if al_truthy(xaire_err_p(kr)) {
            kr
        } else {
            xaire_parse_sw_key_group(tail(ks), bref, cons(vec![sym("sw-arm"), tail(kr), bref], acc))
        }
    }
}

/// Parses a single `(key-or-keys target)` arm of a `switch` or `h.case` dispatch.
pub fn xaire_parse_sw_arm(arm: Val) -> XaaeParseRes {
    if (!(pairp(arm) && al_truthy(xaire_proper_list_p(arm)) && (xaire_list_len(arm) == 2))) {
        xaire_err("malformed switch arm")
    } else {
        let kform = head(arm);
        let br = xaire_parse_blk_ref(nth(1, arm));
        if al_truthy(xaire_err_p(br)) {
            br
        } else if (pairp(kform) &&
            al_truthy(xaire_proper_list_p(kform)) &&
            (!al_truthy(xaire_sw_key_tag_list_p(kform)))) {
            xaire_parse_sw_key_group(kform, tail(br), None)
        } else {
            let kr = xaire_parse_sw_key(kform);
            if al_truthy(xaire_err_p(kr)) {
                kr
            } else {
                xaire_ok(vec![vec![sym("sw-arm"), tail(kr), tail(br)]])
            }
        }
    }
}

/// Parses switch arms in order and accumulates their flattened keys in reverse for a single final reversal.
pub fn xaire_parse_sw_arms(xs: XaaeAnyList, rev_arms: XaaeAnyList) -> XaaeParseRes {
    if xs.is_none() {
        xaire_ok(reverse(rev_arms))
    } else {
        let ar = xaire_parse_sw_arm(head(xs));
        if al_truthy(xaire_err_p(ar)) {
            ar
        } else {
            xaire_parse_sw_arms(tail(xs), xaire_rev_append(tail(ar), rev_arms))
        }
    }
}

/// Checks whether every element of a list has the 2-element shape of a switch arm.
pub fn xaire_all_sw_arms_p(xs: XaaeAnyList) -> bool {
    xaire_list_every((|x: Val| -> bool {
        if pairp(x) {
            (if al_truthy(xaire_proper_list_p(x)) { (xaire_list_len(x) == 2) } else { None })
        } else {
            None
        }
    }), xs)
}

/// Detects grouped `((k1 b1) (k2 b2) ...)` switch-arm syntax without misclassifying a tagged `(i|sym|str ...)` operand.
pub fn xaire_grouped_sw_arms_p(r1: Val) -> bool {
    if r1.is_none() {
        true
    } else if (pairp(r1) && al_truthy(xaire_proper_list_p(r1)) && al_truthy(xaire_all_sw_arms_p(r1))) {
        let a0 = head(r1);
        let hd = xaire_ident_str(head(a0));
        (((!(hd == "i")) && ((!(hd == "sym")) && (!(hd == "str")))) || pairp(nth(1, a0)))
    } else {
        None
    }
}

/// Recognizes a `(default target)` clause in `switch` and `h.case`.
pub fn xaire_default_clause_p(x: Val) -> bool {
    if pairp(x) {
        if al_truthy(xaire_proper_list_p(x)) {
            ((xaire_list_len(x) == 2) && (xaire_ident_str(head(x)) == "default"))
        } else {
            None
        }
    } else {
        None
    }
}

/// Recognizes head tags of structured operands (i, f, sym, str, data, type, kind, fact, blk) to disambiguate flat `h.case` arms.
pub fn xaire_op_tag_hd_p(hd: Val) -> bool {
    (
        (hd == "i") ||
        (
            (hd == "f") ||
            (
                (hd == "sym") ||
                (
                    (hd == "str") ||
                    ((hd == "data") || ((hd == "type") || ((hd == "kind") || ((hd == "fact") || (hd == "blk")))))
                )
            )
        )
    )
}

/// Parses ungrouped `h.case` tail entries supporting `(default ...)`, `(key target)` arms, and bare trailing default targets.
pub fn xaire_parse_hcase_flat(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    if xs.is_none() {
        xaire_ok(acc)
    } else {
        let x = head(xs);
        let rem = tail(xs);
        if (pairp(x) && al_truthy(xaire_proper_list_p(x)) && (xaire_list_len(x) == 2)) {
            let hd = xaire_ident_str(head(x));
            let x1 = nth(1, x);
            if (hd == "default") {
                let dr = xaire_parse_blk_ref(x1);
                if al_truthy(xaire_err_p(dr)) {
                    dr
                } else {
                    xaire_parse_hcase_flat(rem, xaire_append(acc, vec![tail(dr)]))
                }
            } else if (al_truthy(xaire_op_tag_hd_p(hd)) && (!pairp(x1))) {
                let or1 = xaire_parse_operand(x);
                if al_truthy(xaire_err_p(or1)) {
                    or1
                } else {
                    xaire_parse_hcase_flat(rem, xaire_append(acc, vec![tail(or1)]))
                }
            } else {
                let ar = xaire_parse_sw_arm(x);
                if al_truthy(xaire_err_p(ar)) {
                    ar
                } else {
                    xaire_parse_hcase_flat(rem, xaire_append(acc, tail(ar)))
                }
            }
        } else if (rem.is_none() && (symbolp(x) || stringp(x))) {
            let dr = xaire_parse_blk_ref(x);
            if al_truthy(xaire_err_p(dr)) {
                dr
            } else {
                xaire_parse_hcase_flat(rem, xaire_append(acc, vec![tail(dr)]))
            }
        } else {
            let or1 = xaire_parse_operand(x);
            if al_truthy(xaire_err_p(or1)) {
                or1
            } else {
                xaire_parse_hcase_flat(rem, xaire_append(acc, vec![tail(or1)]))
            }
        }
    }
}

/// Parses the arm list and optional `(default ...)` clause of an `h.case` instruction or terminator.
pub fn xaire_parse_hcase_tail(rest: XaaeAnyList) -> XaaeParseRes {
    if rest.is_none() {
        xaire_ok(None)
    } else {
        let r1 = head(rest);
        let tail_2 = tail(rest);
        if (al_truthy(xaire_grouped_sw_arms_p(r1)) &&
            (tail_2.is_none() || al_truthy(xaire_default_clause_p(head(tail_2))))) {
            let ar = xaire_parse_sw_arms(r1, None);
            if al_truthy(xaire_err_p(ar)) {
                ar
            } else if tail_2.is_none() {
                xaire_ok(tail(ar))
            } else {
                let dr = xaire_parse_blk_ref(nth(1, head(tail_2)));
                let rr = xaire_parse_op_list(tail(tail_2), None);
                if al_truthy(xaire_err_p(dr)) {
                    dr
                } else if al_truthy(xaire_err_p(rr)) {
                    rr
                } else {
                    xaire_ok(xaire_append(tail(ar), cons(tail(dr), tail(rr))))
                }
            }
        } else {
            xaire_parse_hcase_flat(rest, None)
        }
    }
}

/// Parses a leading type operand followed by ordinary operands for typed AIR-L instructions.
pub fn xaire_parse_typed0_rest(a0: Val, rest: XaaeAnyList) -> XaaeParseRes {
    let r0 = xaire_parse_type_arg0(a0);
    if al_truthy(xaire_err_p(r0)) {
        r0
    } else {
        let rr = xaire_parse_op_list(rest, None);
        if al_truthy(xaire_err_p(rr)) {
            rr
        } else {
            xaire_ok(cons(tail(r0), tail(rr)))
        }
    }
}

/// Parses a leading symbol operand followed by ordinary operands for named-target instructions.
pub fn xaire_parse_sym0_rest(a0: Val, rest: XaaeAnyList) -> XaaeParseRes {
    let r0 = xaire_parse_sym_arg0(a0);
    if al_truthy(xaire_err_p(r0)) {
        r0
    } else {
        let rr = xaire_parse_op_list(rest, None);
        if al_truthy(xaire_err_p(rr)) {
            rr
        } else {
            xaire_ok(cons(tail(r0), tail(rr)))
        }
    }
}

/// Dispatches op-specific argument parsing rules (types, symbols, kinds, facts, TC slots, predicates, and `h.case`).
pub fn xaire_parse_op_args(op: String, raw_args: XaaeAnyList) -> XaaeParseRes {
    if raw_args.is_none() {
        xaire_ok(None)
    } else {
        let a0 = head(raw_args);
        let rest = tail(raw_args);
        let n = xaire_list_len(raw_args);
        if al_truthy(xaire_op_takes_type0_p(op)) {
            if al_truthy(xaire_type_form_p(a0)) {
                xaire_parse_typed0_rest(a0, rest)
            } else {
                xaire_parse_op_list(raw_args, None)
            }
        } else if ((op == "l.tc.load") || (op == "l.tc.store")) {
            if ((((op == "l.tc.load") && (n >= 2)) || ((op == "l.tc.store") && (n >= 3))) &&
                al_truthy(xaire_type_form_p(a0))) {
                let r0 = xaire_parse_type_arg0(a0);
                let r1 = xaire_parse_sym_arg0(head(rest));
                let rr = xaire_parse_op_list(tail(rest), None);
                if al_truthy(xaire_err_p(r0)) {
                    r0
                } else if al_truthy(xaire_err_p(r1)) {
                    r1
                } else if al_truthy(xaire_err_p(rr)) {
                    rr
                } else {
                    xaire_ok(cons(tail(r0), cons(tail(r1), tail(rr))))
                }
            } else {
                xaire_parse_sym0_rest(a0, rest)
            }
        } else if ((op == "l.store.wb") && (n == 4) && al_truthy(xaire_type_form_p(a0))) {
            xaire_parse_typed0_rest(a0, rest)
        } else if (((op == "l.zext") ||
                (op == "l.sext") ||
                (op == "l.trunc") ||
                (op == "l.bitcast") ||
                (op == "v.broadcast") ||
                (op == "v.movemask") ||
                (op == "v.widen")) &&
            (n == 2) &&
            al_truthy(xaire_type_form_p(a0))) {
            xaire_parse_typed0_rest(a0, rest)
        } else if ((op == "v.extract") && (n == 3) && al_truthy(xaire_type_form_p(a0))) {
            xaire_parse_typed0_rest(a0, rest)
        } else if al_truthy(xaire_op_takes_sym0_p(op)) {
            xaire_parse_sym0_rest(a0, rest)
        } else if ((op == "h.is") || (op == "h.check")) {
            let r0 = xaire_parse_kind_arg0(a0);
            let rr = xaire_parse_op_list(rest, None);
            if al_truthy(xaire_err_p(r0)) {
                r0
            } else if al_truthy(xaire_err_p(rr)) {
                rr
            } else {
                xaire_ok(cons(tail(r0), tail(rr)))
            }
        } else if ((op == "h.refine") && (n == 2)) {
            let r0 = xaire_parse_operand(a0);
            let r1 = xaire_parse_fact_arg(nth(1, raw_args));
            if al_truthy(xaire_err_p(r0)) {
                r0
            } else if al_truthy(xaire_err_p(r1)) {
                r1
            } else {
                xaire_ok(vec![tail(r0), tail(r1)])
            }
        } else if ((op == "h.catch.enter") && (n == 1)) {
            let br1 = if (pairp(a0) && al_truthy(xaire_proper_list_p(a0)) && (xaire_ident_str(head(a0)) == "blk")) {
                xaire_parse_blk_ref(tail(a0))
            } else {
                xaire_parse_blk_ref(a0)
            };
            if al_truthy(xaire_err_p(br1)) {
                br1
            } else {
                xaire_ok(vec![tail(br1)])
            }
        } else if ((op == "l.fcmp") &&
            (n == 3) &&
            (symbolp(a0) ||
                stringp(a0) ||
                (pairp(a0) && al_truthy(xaire_proper_list_p(a0)) && (xaire_ident_str(head(a0)) == "sym")))) {
            xaire_parse_sym0_rest(a0, rest)
        } else if ((op == "v.reduce") &&
            ((n == 2) || (n == 3)) &&
            (symbolp(a0) ||
                stringp(a0) ||
                (pairp(a0) && al_truthy(xaire_proper_list_p(a0)) && (xaire_ident_str(head(a0)) == "sym")))) {
            xaire_parse_sym0_rest(a0, rest)
        } else if ((op == "l.fence") && (n == 1) && symbolp(a0)) {
            xaire_ok(vec![vec![sym("imm-sym"), symbol_to_string(a0)]])
        } else if ((op == "h.struct.new") || ((op == "h.struct.get") && (n == 3))) {
            let k0 = xaire_ident_str(a0);
            if (stringp(k0) && (!xaire_kind_info(k0).is_none())) {
                let rr = xaire_parse_op_list(rest, None);
                if al_truthy(xaire_err_p(rr)) {
                    rr
                } else {
                    xaire_ok(cons(vec![sym("imm-kind"), k0], tail(rr)))
                }
            } else {
                xaire_parse_op_list(raw_args, None)
            }
        } else if (op == "h.case") {
            let r0 = xaire_parse_operand(a0);
            let rr = xaire_parse_hcase_tail(rest);
            if al_truthy(xaire_err_p(r0)) {
                r0
            } else if al_truthy(xaire_err_p(rr)) {
                rr
            } else {
                xaire_ok(cons(tail(r0), tail(rr)))
            }
        } else {
            xaire_parse_op_list(raw_args, None)
        }
    }
}

/// Identifies trailing instruction metadata clauses: `facts`, `src`, `ord`, `reuse`, `cap`, `eff`, `attr`.
pub fn xaire_clause_head_p(x: Val) -> bool {
    if (pairp(x) && al_truthy(xaire_proper_list_p(x))) {
        let hd = xaire_ident_str(head(x));
        (
            (hd == "facts") ||
            (
                (hd == "src") ||
                ((hd == "ord") || ((hd == "reuse") || ((hd == "cap") || ((hd == "eff") || (hd == "attr")))))
            )
        )
    } else {
        None
    }
}

/// Peels recognized trailing metadata clauses off a reversed argument list, preserving operand order.
pub fn xaire_split_tail_clauses(rev_xs: XaaeAnyList, clauses: XaaeAnyList) -> (XaaeAnyList, XaaeAnyList) {
    if (pairp(rev_xs) && al_truthy(xaire_clause_head_p(head(rev_xs)))) {
        xaire_split_tail_clauses(tail(rev_xs), cons(head(rev_xs), clauses))
    } else {
        cons(reverse(rev_xs), clauses)
    }
}

/// Parses trailing metadata clauses into `(facts src attrs)` for instructions and terminators.
pub fn xaire_parse_clauses(xs: XaaeAnyList, facts: XaaeAnyList, src: Val, attrs: XaaeAnyList) -> XaaeParseRes {
    if xs.is_none() {
        xaire_ok(vec![facts, src, reverse(attrs)])
    } else {
        let cl = head(xs);
        if (!(pairp(cl) && al_truthy(xaire_proper_list_p(cl)))) {
            xaire_err("malformed trailing clause")
        } else {
            let hd = xaire_ident_str(head(cl));
            if (hd == "facts") {
                let fr = xaire_parse_facts_loop(tail(cl), None);
                if al_truthy(xaire_err_p(fr)) {
                    fr
                } else {
                    xaire_parse_clauses(tail(xs), xaire_append(facts, tail(fr)), src, attrs)
                }
            } else if (hd == "src") {
                xaire_parse_clauses(tail(xs), facts, nth(1, cl), attrs)
            } else if (hd == "ord") {
                xaire_parse_clauses(tail(xs), facts, src, cons(vec!["ord", xaire_ident_str(nth(1, cl))], attrs))
            } else if (hd == "reuse") {
                let rv = (if (xaire_list_len(cl) == 2) { nth(1, cl) } else { true });
                xaire_parse_clauses(tail(xs), facts, src, cons(vec!["reuse", (!rv.is_none())], attrs))
            } else if (hd == "attr") {
                xaire_parse_clauses(tail(xs), facts, src, cons(vec![xaire_ident_str(nth(1, cl)), nth(2, cl)], attrs))
            } else {
                xaire_parse_clauses(tail(xs), facts, src, attrs)
            }
        }
    }
}

/// Parses one SSA destination binding as `name` (default val) or `(name type)`.
pub fn xaire_parse_dst_spec(spec: Val) -> XaaeParseRes {
    if (symbolp(spec) || stringp(spec)) {
        let nm = xaire_val_ident_str(spec);
        if nm.is_none() {
            xaire_err("invalid dst name")
        } else {
            xaire_ok(vec![nm, "val"])
        }
    } else if (pairp(spec) && al_truthy(xaire_proper_list_p(spec)) && (xaire_list_len(spec) == 2)) {
        let nm = xaire_val_ident_str(head(spec));
        let tr = xaire_parse_type(nth(1, spec));
        if nm.is_none() {
            xaire_err("invalid dst name")
        } else if al_truthy(xaire_err_p(tr)) {
            tr
        } else {
            xaire_ok(vec![nm, tail(tr)])
        }
    } else {
        xaire_err("malformed dst spec")
    }
}

/// Parses a list of SSA destination specifications for multi-result instructions.
pub fn xaire_parse_dsts_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    xaire_parse_map_loop(xaire_parse_dst_spec, xs, acc)
}

/// Disambiguates a single typed destination `(x i64)` from a 2-destination list `(x y)` where `y` is not a type.
pub fn xaire_single_typed_dst_p(dst_form: Val) -> bool {
    if pairp(dst_form) {
        if al_truthy(xaire_proper_list_p(dst_form)) {
            (
                (xaire_list_len(dst_form) == 2) &&
                (
                    (!xaire_val_ident_str(head(dst_form)).is_none()) &&
                    (!(al_truthy(xaire_err_p(xaire_parse_type(nth(1, dst_form))))))
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Parses the LHS destination specification of `(= dsts (op ...))` (empty, single bare/typed, or multi-result list).
pub fn xaire_parse_dsts(dst_form: Val) -> XaaeParseRes {
    if dst_form.is_none() {
        xaire_ok(None)
    } else if symbolp(dst_form) {
        let nm = xaire_val_ident_str(dst_form);
        if nm.is_none() {
            xaire_err("invalid dst")
        } else {
            xaire_ok(vec![vec![nm, "val"]])
        }
    } else if al_truthy(xaire_single_typed_dst_p(dst_form)) {
        let tr = xaire_parse_type(nth(1, dst_form));
        xaire_ok(vec![vec![xaire_val_ident_str(head(dst_form)), tail(tr)]])
    } else if (pairp(dst_form) && al_truthy(xaire_proper_list_p(dst_form))) {
        xaire_parse_dsts_loop(dst_form, None)
    } else {
        xaire_err("malformed dst list")
    }
}

/// Cache the opcode for case dispatch while retaining the spelling for traps and sub-operations.
// local
fn xaire_inst_tag(head_2: Val, op: Option<String>) -> Val {
    if symbolp(head_2) {
        head_2
    } else if op.is_none() {
        None
    } else {
        let tag = string_to_symbol(op);
        if (tag.to_string() == op) {
            tag
        } else {
            None
        }
    }
}

/// Parses a non-terminator AIR instruction (`(= dsts (op ...))` or void `(op ...)`) with trailing clauses.
pub fn xaire_parse_inst(form: Val) -> XaaeParseRes {
    if (!(pairp(form) && al_truthy(xaire_proper_list_p(form)))) {
        xaire_err("malformed instruction")
    } else {
        let hd = xaire_ident_str(head(form));
        if (hd == "=") {
            if (xaire_list_len(form) < 3) {
                xaire_err("(= dst (op ...)) requires dst and op")
            } else {
                let dr = xaire_parse_dsts(nth(1, form));
                let opform = nth(2, form);
                let clauses = tail(tail(tail(form)));
                if al_truthy(xaire_err_p(dr)) {
                    dr
                } else if (!(pairp(opform) && al_truthy(xaire_proper_list_p(opform)))) {
                    xaire_err("expected (op ...) in =")
                } else {
                    let op = xaire_ident_str(head(opform));
                    let ar = (if op.is_none() { xaire_err("empty op") } else { xaire_parse_op_args(op, tail(opform)) });
                    let cr = xaire_parse_clauses(clauses, None, None, None);
                    if al_truthy(xaire_err_p(ar)) {
                        ar
                    } else if al_truthy(xaire_err_p(cr)) {
                        cr
                    } else {
                        let ci = tail(cr);
                        xaire_ok(vec![xaire_inst_tag(head(opform), op), tail(dr), op, tail(ar), nth(0, ci), nth(1, ci), nth(2, ci)])
                    }
                }
            }
        } else {
            let split = xaire_split_tail_clauses(reverse(tail(form)), None);
            let raw_args = head(split);
            let clauses = tail(split);
            let ar = (if hd.is_none() { xaire_err("empty op") } else { xaire_parse_op_args(hd, raw_args) });
            let cr = xaire_parse_clauses(clauses, None, None, None);
            if al_truthy(xaire_err_p(ar)) {
                ar
            } else if al_truthy(xaire_err_p(cr)) {
                cr
            } else {
                let ci = tail(cr);
                xaire_ok(vec![xaire_inst_tag(head(form), hd), None, hd, tail(ar), nth(0, ci), nth(1, ci), nth(2, ci)])
            }
        }
    }
}

/// Splits flat ungrouped `switch` arms from the mandatory `(default target)` clause.
pub fn xaire_split_switch_flat(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    if xs.is_none() {
        xaire_err("switch missing (default ...)")
    } else if al_truthy(xaire_default_clause_p(head(xs))) {
        xaire_ok(vec![reverse(acc), head(xs), tail(xs)])
    } else {
        xaire_split_switch_flat(tail(xs), cons(head(xs), acc))
    }
}

/// Parses a block terminator (`br`, `jump`, `switch`, `ret`, `tailcall*`, `h.catch-ret`, `trap`, `h.case`, `unreachable`).
pub fn xaire_parse_term(form: Val) -> XaaeParseRes {
    if (!(pairp(form) && al_truthy(xaire_proper_list_p(form)))) {
        xaire_err("malformed terminator")
    } else {
        let op = xaire_ident_str(head(form));
        if op.is_none() {
            xaire_err("empty terminator op")
        } else if (op == "br") {
            let raw = tail(form);
            if (xaire_list_len(raw) < 3) {
                xaire_err("br requires cond and 2 targets")
            } else {
                let cnd = xaire_parse_operand(nth(0, raw));
                let b1 = xaire_parse_blk_ref(nth(1, raw));
                let b2 = xaire_parse_blk_ref(nth(2, raw));
                let cr = xaire_parse_clauses(tail(tail(tail(raw))), None, None, None);
                if al_truthy(xaire_err_p(cnd)) {
                    cnd
                } else if al_truthy(xaire_err_p(b1)) {
                    b1
                } else if al_truthy(xaire_err_p(b2)) {
                    b2
                } else if al_truthy(xaire_err_p(cr)) {
                    cr
                } else {
                    xaire_ok(vec![xaire_inst_tag(head(form), op), op, vec![tail(cnd), tail(b1), tail(b2)]])
                }
            }
        } else if (op == "jump") {
            let raw = tail(form);
            if raw.is_none() {
                xaire_err("jump requires target")
            } else {
                let split = xaire_split_tail_clauses(reverse(tail(raw)), None);
                let ra = cons(head(raw), head(split));
                let cr = xaire_parse_clauses(tail(split), None, None, None);
                let br1 = if ((xaire_list_len(ra) == 1) && pairp(head(ra))) {
                    xaire_parse_blk_ref(head(ra))
                } else {
                    {
                        let bn = xaire_ident_str(head(ra));
                        let ar = xaire_parse_blk_ref_args(tail(ra), None);
                        if bn.is_none() {
                            xaire_err("invalid jump target")
                        } else if al_truthy(xaire_err_p(ar)) {
                            ar
                        } else {
                            xaire_ok(vec![sym("blk-ref"), bn, tail(ar)])
                        }
                    }
                };
                if al_truthy(xaire_err_p(br1)) {
                    br1
                } else if al_truthy(xaire_err_p(cr)) {
                    cr
                } else {
                    xaire_ok(vec![xaire_inst_tag(head(form), op), op, vec![tail(br1)], nth(2, tail(cr))])
                }
            }
        } else if (op == "switch") {
            let raw = tail(form);
            if (xaire_list_len(raw) < 2) {
                xaire_err("switch requires value, arms, default")
            } else {
                let vr = xaire_parse_operand(head(raw));
                let rest = tail(raw);
                if al_truthy(xaire_err_p(vr)) {
                    vr
                } else {
                    let r1 = head(rest);
                    if (al_truthy(xaire_grouped_sw_arms_p(r1)) &&
                        (xaire_list_len(rest) >= 2) &&
                        al_truthy(xaire_default_clause_p(nth(1, rest)))) {
                        let ar = xaire_parse_sw_arms(r1, None);
                        let dr = xaire_parse_blk_ref(nth(1, nth(1, rest)));
                        if al_truthy(xaire_err_p(ar)) {
                            ar
                        } else if al_truthy(xaire_err_p(dr)) {
                            dr
                        } else {
                            xaire_ok(vec![xaire_inst_tag(head(form), op), op, cons(tail(vr), xaire_append(tail(ar), vec![tail(dr)]))])
                        }
                    } else {
                        let sr = xaire_split_switch_flat(rest, None);
                        if al_truthy(xaire_err_p(sr)) {
                            sr
                        } else {
                            let si = tail(sr);
                            let ar = xaire_parse_sw_arms(nth(0, si), None);
                            let dr = xaire_parse_blk_ref(nth(1, nth(1, si)));
                            if al_truthy(xaire_err_p(ar)) {
                                ar
                            } else if al_truthy(xaire_err_p(dr)) {
                                dr
                            } else {
                                xaire_ok(vec![xaire_inst_tag(head(form), op), op, cons(tail(vr), xaire_append(tail(ar), vec![tail(dr)]))])
                            }
                        }
                    }
                }
            }
        } else {
            let split = xaire_split_tail_clauses(reverse(tail(form)), None);
            let ar = xaire_parse_op_args(op, head(split));
            let cr = xaire_parse_clauses(tail(split), None, None, None);
            if al_truthy(xaire_err_p(ar)) {
                ar
            } else if al_truthy(xaire_err_p(cr)) {
                cr
            } else {
                xaire_ok(vec![xaire_inst_tag(head(form), op), op, tail(ar), nth(2, tail(cr))])
            }
        }
    }
}

/// Parses a block's instruction sequence and final terminator, rejecting empty blocks without a terminator.
pub fn xaire_parse_blk_body(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes {
    if xs.is_none() {
        xaire_err("block missing terminator")
    } else if tail(xs).is_none() {
        let tr = xaire_parse_term(head(xs));
        if al_truthy(xaire_err_p(tr)) {
            tr
        } else {
            xaire_ok(cons(reverse(acc), tail(tr)))
        }
    } else {
        let ir = xaire_parse_inst(head(xs));
        if al_truthy(xaire_err_p(ir)) {
            ir
        } else {
            xaire_parse_blk_body(tail(xs), cons(tail(ir), acc))
        }
    }
}

/// Parses `(block name (params...) [(attrs ...)] insts... term)` into a `blk` record with a vector of instructions.
pub fn xaire_parse_block(form: Val) -> XaaeParseRes {
    if (!(pairp(form) && al_truthy(xaire_proper_list_p(form)) && (xaire_list_len(form) >= 4))) {
        xaire_err("malformed block")
    } else {
        let hd = xaire_ident_str(head(form));
        let bname = xaire_ident_str(nth(1, form));
        let pforms = nth(2, form);
        let rest = tail(tail(tail(form)));
        if (!(hd == "block")) {
            xaire_err("expected (block ...)")
        } else if bname.is_none() {
            xaire_err("invalid block name")
        } else if (!al_truthy(xaire_proper_list_p(pforms))) {
            xaire_err("block params must be list")
        } else {
            let pr = xaire_parse_params_loop(pforms, None);
            if al_truthy(xaire_err_p(pr)) {
                pr
            } else {
                let has_attrs = if pairp(rest) {
                    if pairp(head(rest)) {
                        if al_truthy(xaire_proper_list_p(head(rest))) {
                            (xaire_ident_str(head(head(rest))) == "attrs")
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                };
                let body = (if al_truthy(has_attrs) { tail(rest) } else { rest });
                let br1 = xaire_parse_blk_body(body, None);
                if al_truthy(xaire_err_p(br1)) {
                    br1
                } else {
                    xaire_ok(vec![sym("blk"), bname, tail(pr), xaire_list_to_vec(head(tail(br1))), tail(tail(br1))])
                }
            }
        }
    }
}

/// Records declared parameter types into a function's `valtypes` map for width-sensitive AIR-L ops.
pub fn xaire_reg_params_types(params: XaaeAnyList, valtypes: XaaeStrMap) -> XaaeStrMap {
    if params.is_none() {
        valtypes
    } else {
        let p = head(params);
        xaire_reg_params_types(tail(params), map_put(valtypes, nth(0, p), nth(1, p)))
    }
}

/// Records declared SSA destination types into a function's `valtypes` map.
pub fn xaire_reg_dsts_types(dsts: XaaeAnyList, op: String, args: XaaeAnyList, valtypes: XaaeStrMap) -> XaaeStrMap {
    if dsts.is_none() {
        valtypes
    } else {
        let d = head(dsts);
        let dname = nth(0, d);
        let __th_1 = d;
        let __th_2 = nth(1, __th_1);
        let __th_3 = map_put(valtypes, dname, __th_2);
        xaire_reg_dsts_types(tail(dsts), op, args, __th_3)
    }
}

/// Walks a block's instruction vector to register all SSA destination types in `valtypes`.
pub fn xaire_reg_insts_types(insts: XaaeAnyVec, i: i64, n: i64, valtypes: XaaeStrMap) -> XaaeStrMap {
    if (i >= n) {
        valtypes
    } else {
        let ins = al_vec_ref(insts, i);
        xaire_reg_insts_types(insts, al_wrap((i + 1)), n, xaire_reg_dsts_types(nth(1, ins), nth(2, ins), nth(3, ins), valtypes))
    }
}

/// Parses all basic blocks of a function into a block map, tracking the entry block name and accumulated `valtypes`.
pub fn xaire_parse_blocks_loop(bforms: XaaeAnyList, blk_map: XaaeStrMap, first_blk: Val, valtypes: XaaeStrMap) -> XaaeParseRes {
    if bforms.is_none() {
        xaire_ok(vec![blk_map, first_blk, valtypes])
    } else {
        let br1 = xaire_parse_block(head(bforms));
        if al_truthy(xaire_err_p(br1)) {
            br1
        } else {
            let blk = tail(br1);
            let bn = nth(1, blk);
            let fb = (if first_blk.is_none() { bn } else { first_blk });
            let vt1 = xaire_reg_params_types(nth(2, blk), valtypes);
            let insts = nth(3, blk);
            let vt2 = xaire_reg_insts_types(insts, 0, insts.len(), vt1);
            xaire_parse_blocks_loop(tail(bforms), map_put(blk_map, bn, blk), fb, vt2)
        }
    }
}

/// Parses `(func name (params...) [-> (rets...)] [(attrs ...)] blocks...)` into an executable `fn` record.
pub fn xaire_parse_func(form: Val) -> XaaeParseRes {
    if (!(pairp(form) && al_truthy(xaire_proper_list_p(form)) && (xaire_list_len(form) >= 4))) {
        xaire_err("malformed func")
    } else {
        let hd = xaire_ident_str(head(form));
        let fname = xaire_ident_str(nth(1, form));
        let pforms = nth(2, form);
        let after_p = tail(tail(tail(form)));
        if (!(hd == "func")) {
            xaire_err("expected (func ...)")
        } else if fname.is_none() {
            xaire_err("invalid func name")
        } else if (!al_truthy(xaire_proper_list_p(pforms))) {
            xaire_err("func params must be list")
        } else {
            let pr = xaire_parse_params_loop(pforms, None);
            if al_truthy(xaire_err_p(pr)) {
                pr
            } else {
                let has_arrow = (pairp(after_p) && (xaire_ident_str(head(after_p)) == "->"));
                let rr = if al_truthy(has_arrow) {
                    if (pairp(tail(after_p)) && al_truthy(xaire_proper_list_p(nth(1, after_p)))) {
                        xaire_parse_rets_loop(nth(1, after_p), None)
                    } else {
                        xaire_err("-> must be followed by return types")
                    }
                } else {
                    xaire_ok(None)
                };
                let body0 = (if al_truthy(has_arrow) { tail(tail(after_p)) } else { after_p });
                if al_truthy(xaire_err_p(rr)) {
                    rr
                } else {
                    let has_attrs = if pairp(body0) {
                        if pairp(head(body0)) {
                            if al_truthy(xaire_proper_list_p(head(body0))) {
                                (xaire_ident_str(head(head(body0))) == "attrs")
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    let bforms = (if al_truthy(has_attrs) { tail(body0) } else { body0 });
                    if bforms.is_none() {
                        xaire_err("func requires at least one block")
                    } else {
                        let br1 = xaire_parse_blocks_loop(bforms, HashMap::new(), None, xaire_reg_params_types(tail(pr), HashMap::new()));
                        if al_truthy(xaire_err_p(br1)) {
                            br1
                        } else {
                            let bi = tail(br1);
                            xaire_ok(vec![
                                sym("fn"),
                                fname,
                                tail(pr),
                                tail(rr),
                                nth(0, bi),
                                nth(1, bi),
                                nth(2, bi),
                                (if al_truthy(has_attrs) { tail(head(body0)) } else { None })
                            ])
                        }
                    }
                }
            }
        }
    }
}

/// Checks that a data payload element is an integer byte in 0..255.
pub fn xaire_byte_int_p(x: Val) -> bool {
    (numberp(x) && ((!f64p(x)) && ((x >= 0) && (x <= 255))))
}

/// Validates that a list contains only integer byte values 0..255.
pub fn xaire_byte_list_ok_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if al_truthy(xaire_byte_int_p(head(xs))) {
            xaire_byte_list_ok_p(tail(xs))
        } else {
            None
        }
    } else {
        None
    }
}

/// Validates and extracts byte elements 0..255 from a vector data payload.
pub fn xaire_byte_vec_to_list(v: XaaeAnyVec, i: i64, n: i64, acc: XaaeIntList) -> Val {
    if (i >= n) {
        (true, reverse(acc))
    } else {
        let b = al_vec_ref(v, i);
        if al_truthy(xaire_byte_int_p(b)) {
            xaire_byte_vec_to_list(v, al_wrap((i + 1)), n, cons(b, acc))
        } else {
            (None, "invalid byte in vector")
        }
    }
}

/// Accepts either a list or vector of bytes 0..255 for `bytes` and `raw` data declarations.
pub fn xaire_extract_byte_list(payload: Val) -> Val {
    if al_truthy(xaire_byte_list_ok_p(payload)) {
        (true, payload)
    } else if vecp(payload) {
        xaire_byte_vec_to_list(payload, 0, payload.len(), None)
    } else {
        (None, "expected list or vector of bytes 0..255")
    }
}

/// Converts a list of byte integers into a host byte-string.
pub fn xaire_byte_list_to_str_loop(bs: XaaeIntList, acc: XaaeStrList) -> String {
    if bs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xaire_byte_list_to_str_loop(tail(bs), cons(bytes_byte(head(bs)), acc))
    }
}

/// Encodes a host string as a NUL-terminated list of byte integers for `raw` data materialization.
pub fn xaire_str_to_cbytes_loop(s: String, i: i64, n: i64, acc: XaaeIntList) -> XaaeIntList {
    if (i >= n) {
        reverse(cons(0, acc))
    } else {
        xaire_str_to_cbytes_loop(s, al_wrap((i + 1)), n, cons(al_at(s, i), acc))
    }
}

/// Resolves a `(data label kind payload)` declaration into its runtime value or deferred `xaire-raw-bytes` buffer.
pub fn xaire_resolve_data_val(kind: String, payload: Val) -> Val {
    if (kind == "string") {
        (true, (if stringp(payload) { payload } else { payload.to_string() }))
    } else if (kind == "bytes") {
        if stringp(payload) {
            (true, payload)
        } else {
            let (ok, bs) = xaire_extract_byte_list(payload);
            if ok.is_none() {
                (None, concat("invalid bytes payload: ", bs))
            } else {
                (true, xaire_byte_list_to_str_loop(bs, None))
            }
        }
    } else if (kind == "raw") {
        if (numberp(payload) && (!f64p(payload))) {
            (true, xaire_mk_i64(payload))
        } else if stringp(payload) {
            (true, vec![sym("xaire-raw-bytes"), xaire_str_to_cbytes_loop(payload, 0, payload.len(), None)])
        } else {
            let (ok, bs) = xaire_extract_byte_list(payload);
            if ok.is_none() {
                (None, concat("invalid raw payload: ", bs))
            } else {
                (true, vec![sym("xaire-raw-bytes"), bs])
            }
        }
    } else if (kind == "symbol") {
        (true, (if symbolp(payload) { payload } else { string_to_symbol(payload.to_string()) }))
    } else if (kind == "bigint") {
        (true, (if numberp(payload) { payload } else { (if stringp(payload) { (payload as i64) } else { (payload.to_string() as i64) }) }))
    } else if (kind == "f64") {
        (true, (if f64p(payload) { payload } else { (if numberp(payload) { f64(payload) } else { (if stringp(payload) { {
            let fv = xaire_parse_f64_str(payload);
            if f64p(fv) {
                fv
            } else {
                f64(0)
            }
        } } else { f64(0) }) }) }))
    } else if (kind == "vec") {
        (true, (if vecp(payload) { payload } else { (if payload.is_none() { vec![] } else { (if al_truthy(xaire_proper_list_p(payload)) { xaire_list_to_vec(payload) } else { vec![payload] }) }) }))
    } else if (kind == "pair") {
        (true, payload)
    } else {
        (true, payload)
    }
}

/// Parses top-level `(air-module ...)` items (`attrs`, `data`, `func`) into data/function maps and declaration order.
pub fn xaire_parse_mod_items(items: XaaeAnyList, data_map: XaaeStrMap, fn_map: XaaeStrMap, fn_order: XaaeStrList) -> XaaeParseRes {
    if items.is_none() {
        xaire_ok(vec![data_map, fn_map, reverse(fn_order)])
    } else {
        let it = head(items);
        if (!(pairp(it) && al_truthy(xaire_proper_list_p(it)))) {
            xaire_err("malformed module item")
        } else {
            let hd = xaire_ident_str(head(it));
            if (hd == "attrs") {
                xaire_parse_mod_items(tail(items), data_map, fn_map, fn_order)
            } else if (hd == "data") {
                if (!(xaire_list_len(it) == 4)) {
                    xaire_err("(data LABEL KIND PAYLOAD) expects 3 args")
                } else {
                    let lbl = xaire_ident_str(nth(1, it));
                    let kind = xaire_ident_str(nth(2, it));
                    let pl = nth(3, it);
                    if (lbl.is_none() || kind.is_none()) {
                        xaire_err("invalid data label/kind")
                    } else {
                        let (ok, dv) = xaire_resolve_data_val(kind, pl);
                        if ok.is_none() {
                            xaire_err(dv)
                        } else {
                            xaire_parse_mod_items(tail(items), map_put(data_map, lbl, dv), fn_map, fn_order)
                        }
                    }
                }
            } else if (hd == "func") {
                let fr = xaire_parse_func(it);
                if al_truthy(xaire_err_p(fr)) {
                    fr
                } else {
                    let fn_ = tail(fr);
                    xaire_parse_mod_items(tail(items), data_map, map_put(fn_map, nth(1, fn_), fn_), cons(nth(1, fn_), fn_order))
                }
            } else {
                xaire_err(concat("unknown module item ", (if stringp(hd) { hd } else { "" })))
            }
        }
    }
}

/// Parses a full AIR-H/AIR-L module string into a `mod` record, reporting syntax or schema errors without crashing.
pub fn xaire_parse_module(src: Val) -> XaaeParseRes {
    if (!stringp(src)) {
        xaire_err("expected string AIR source")
    } else {
        let pr = xaire_safe_parse_lisp(src);
        if al_truthy(xaire_err_p(pr)) {
            pr
        } else {
            let forms = tail(pr);
            if forms.is_none() {
                xaire_err("empty AIR source")
            } else if pairp(tail(forms)) {
                xaire_err("expected single (air-module ...) form")
            } else {
                let m = head(forms);
                if (!(pairp(m) &&
                    al_truthy(xaire_proper_list_p(m)) &&
                    (xaire_list_len(m) >= 2) &&
                    (xaire_ident_str(head(m)) == "air-module"))) {
                    xaire_err("expected (air-module NAME ...)")
                } else {
                    let ir = xaire_parse_mod_items(tail(tail(m)), HashMap::new(), HashMap::new(), None);
                    if al_truthy(xaire_err_p(ir)) {
                        ir
                    } else {
                        let info = tail(ir);
                        xaire_ok(vec![sym("mod"), xaire_ident_str(nth(1, m)), nth(0, info), nth(1, info), nth(2, info)])
                    }
                }
            }
        }
    }
}

/// Engine state is private to the interpreter; AIR values never observe this representation.
pub type XaaeState = Vec<Val>;

/// Reads slot 0 of engine state: the currently executing function record.
// macro
pub fn xaire_st_fn(st: Val) -> Val {
    vec![sym("vec-ref"), st, 0]
}

/// Reads slot 1 of engine state: the currently executing basic block record.
// macro
pub fn xaire_st_blk(st: Val) -> Val {
    vec![sym("vec-ref"), st, 1]
}

/// Reads slot 2 of engine state: the instruction index within the current block.
// macro
pub fn xaire_st_pc(st: Val) -> Val {
    vec![sym("vec-ref"), st, 2]
}

/// Reads slot 3 of engine state: the SSA variable environment map (plus symbol-keyed MV result-count tables).
// macro
pub fn xaire_st_env(st: Val) -> Val {
    vec![sym("vec-ref"), st, 3]
}

/// Reads slot 4 of engine state: the explicit call-return frame stack.
// local
fn xaire_st_cstk(st: XaaeState) -> XaaeAnyList {
    st[4]
}

/// Reads slot 5 of engine state: the dynamic `h.catch.enter` handler stack.
// local
fn xaire_st_kstk(st: XaaeState) -> XaaeAnyList {
    st[5]
}

/// Reads slot 6 of engine state: the active arena stack of `(gen-id . owner-fid)` pairs.
// macro
pub fn xaire_st_astk(st: Val) -> Val {
    vec![sym("vec-ref"), st, 6]
}

/// Reads slot 7 of engine state: the next monotonic arena generation counter.
// macro
pub fn xaire_st_ngen(st: Val) -> Val {
    vec![sym("vec-ref"), st, 7]
}

/// Reads slot 8 of engine state: the map of exited/dead arena generations for UAF detection.
// macro
pub fn xaire_st_dgen(st: Val) -> Val {
    vec![sym("vec-ref"), st, 8]
}

/// Reads slot 9 of engine state: the map from 8-byte aligned heap addresses to owning arena generations.
// local
fn xaire_st_agen(st: XaaeState) -> XaaeIntMap {
    st[9]
}

/// Reads slot 10 of engine state: the virtual memory map of 8-byte aligned addresses to words.
// macro
pub fn xaire_st_mem(st: Val) -> Val {
    vec![sym("vec-ref"), st, 10]
}

/// Reads slot 11 of engine state: the virtual heap bump pointer.
// local
fn xaire_st_hp(st: XaaeState) -> Val {
    st[11]
}

/// Reads slot 12 of engine state: the simulated Thread Context slot map.
// macro
pub fn xaire_st_tc(st: Val) -> Val {
    vec![sym("vec-ref"), st, 12]
}

/// Reads slot 13 of engine state: remaining execution fuel before trapping with `fuel`.
// macro
pub fn xaire_st_fuel(st: Val) -> Val {
    vec![sym("vec-ref"), st, 13]
}

/// Reads slot 14 of engine state: the monotonic cycle counter returned by `l.cycles`.
// local
fn xaire_st_cyc(st: XaaeState) -> Val {
    st[14]
}

/// Reads slot 15 of engine state: the module `(data ...)` label-to-value map.
// macro
pub fn xaire_st_data(st: Val) -> Val {
    vec![sym("vec-ref"), st, 15]
}

/// Reads slot 16 of engine state: the module function-name-to-record map.
// macro
pub fn xaire_st_fmap(st: Val) -> Val {
    vec![sym("vec-ref"), st, 16]
}

/// Reads slot 17 of engine state: the `--check-facts` dynamic verification toggle.
// macro
pub fn xaire_st_chkf(st: Val) -> Val {
    vec![sym("vec-ref"), st, 17]
}

/// Reads slot 18 of engine state: the next monotonic call frame id counter.
// local
fn xaire_st_nfid(st: XaaeState) -> i64 {
    st[18]
}

/// Reads slot 19 of engine state: the current call frame id used to scope catch/arena frames and O(1) TCO.
// local
fn xaire_st_cfid(st: XaaeState) -> i64 {
    st[19]
}

/// Reads slot 20 of engine state: the map from heap allocation base addresses to byte sizes for evacuation.
// local
fn xaire_st_asize(st: XaaeState) -> XaaeIntMap {
    st[20]
}

/// Reads slot 21 of engine state: the active closure value exposed by `l.clo.self`.
// local
fn xaire_st_cur_clo(st: XaaeState) -> Val {
    st[21]
}

/// Advances engine state to the next block/PC/environment while decrementing fuel and incrementing cycles by 1.
// local
fn xaire_st_with_pc(st: XaaeState, fn_: XaaeAnyList, blk: XaaeAnyList, pc: i64, env: XaaeEnvMap) -> XaaeState {
    vec![
        fn_,
        blk,
        pc,
        env,
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        st[9],
        st[10],
        st[11],
        st[12],
        (st[13] - 1),
        (st[14] + 1),
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        st[20],
        st[21]
    ]
}

/// Updates engine state after a memory, heap, or TC mutation while charging the operation's fuel cost.
// local
fn xaire_st_with_mem(st: XaaeState, pc: i64, env: XaaeEnvMap, agen: XaaeIntMap, mem: XaaeMemMap, hp: Val, tc: XaaeMemMap, fuel_cost: Val, asize: XaaeIntMap) -> XaaeState {
    vec![
        st[0],
        st[1],
        pc,
        env,
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        agen,
        mem,
        hp,
        tc,
        (st[13] - fuel_cost),
        (st[14] + fuel_cost),
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        asize,
        st[21]
    ]
}

/// Unwraps an integer/pointer operand or returns a `type` trap naming the instruction.
pub fn xaire_req_int(v: Val, op: String) -> Val {
    let n = xaire_unwrap_int(v);
    if numberp(n) {
        (true, n)
    } else {
        (None, vec![sym("trap"), "type", concat(op, ": expected integer/ptr, got ", xaire_format_val(v))])
    }
}

/// Unwraps an f64 operand or returns a `type` trap naming the instruction.
pub fn xaire_req_f64(v: Val, op: String) -> Val {
    let x = xaire_unwrap_f64(v);
    if f64p(x) {
        (true, x)
    } else {
        (None, vec![sym("trap"), "type", concat(op, ": expected f64, got ", xaire_format_val(v))])
    }
}

/// Marks a failed environment lookup without confusing it with a bound AIR nil value.
// local
fn xaire_missing_operand() -> Val {
    None
}

/// Evaluates a parsed AIR operand using one environment lookup, preserving bound nil and operand traps.
// local
fn xaire_eval_op(op: XaaeAnyList, env: XaaeEnvMap, mod_data: XaaeStrMap, valtypes: XaaeStrMap) -> Val {
    let __xar_case_k = head(op);
    if __xar_case_k == sym("var") {
        let nm = head(tail(op));
        let v = al_map_get_or(env, nm, xaire_missing_operand);
        if al_eq(v, xaire_missing_operand) {
            (None, vec![sym("trap"), "user", concat("undefined SSA variable: ", nm)])
        } else {
            (true, v)
        }
    } else if __xar_case_k == sym("imm-i") {
        (true, xaire_mk_i64(head(tail(op))))
    } else if __xar_case_k == sym("imm-f") {
        (true, xaire_mk_f64(head(tail(op))))
    } else if __xar_case_k == sym("imm-nil") {
        (true, None)
    } else if __xar_case_k == sym("imm-t") {
        (true, true)
    } else if __xar_case_k == sym("imm-sym") {
        (true, string_to_symbol(head(tail(op))))
    } else if __xar_case_k == sym("imm-str") || __xar_case_k == sym("imm-quote") {
        (true, head(tail(op)))
    } else if __xar_case_k == sym("imm-data") {
        let lbl = head(tail(op));
        let v = al_map_get_or(mod_data, lbl, xaire_missing_operand);
        if al_eq(v, xaire_missing_operand) {
            (None, vec![sym("trap"), "user", concat("unknown data label: ", lbl)])
        } else {
            (true, v)
        }
    } else {
        (None, vec![sym("trap"), "user", concat("cannot evaluate operand ", format_sexp(op))])
    }
}

/// Collects long operand lists without growing the host stack, trapping at the first undefined operand.
// local
fn xaire_eval_ops_loop(ops: XaaeAnyList, env: XaaeEnvMap, mod_data: XaaeStrMap, valtypes: XaaeStrMap, acc: XaaeAnyList) -> Val {
    if ops.is_none() {
        (true, reverse(acc))
    } else {
        let (ok, v) = xaire_eval_op(head(ops), env, mod_data, valtypes);
        if ok.is_none() {
            (None, v)
        } else {
            xaire_eval_ops_loop(tail(ops), env, mod_data, valtypes, cons(v, acc))
        }
    }
}

/// Build the common zero-, one- and two-operand lists directly, preserving left-to-right traps.
// local
fn xaire_eval_ops(ops: XaaeAnyList, env: XaaeEnvMap, mod_data: XaaeStrMap, valtypes: XaaeStrMap) -> Val {
    if ops.is_none() {
        (true, None)
    } else {
        let (ok, a) = xaire_eval_op(head(ops), env, mod_data, valtypes);
        if ok.is_none() {
            (None, a)
        } else {
            let rest = tail(ops);
            if rest.is_none() {
                (true, vec![a])
            } else {
                let (ok2, b) = xaire_eval_op(head(rest), env, mod_data, valtypes);
                if ok2.is_none() {
                    (None, b)
                } else {
                    let tail_2 = tail(rest);
                    if tail_2.is_none() {
                        (true, vec![a, b])
                    } else {
                        xaire_eval_ops_loop(tail_2, env, mod_data, valtypes, vec![b, a])
                    }
                }
            }
        }
    }
}

/// Determines an operand's static AIR type from `valtypes` (or immediate tag) for width-sensitive ops like `l.sext`/`l.store`.
pub fn xaire_op_val_type(op: XaaeAnyList, valtypes: XaaeStrMap) -> Val {
    let tag = head(op);
    if al_eq(tag, sym("var")) {
        al_map_get_or(valtypes, nth(1, op), "val")
    } else if al_eq(tag, sym("imm-i")) {
        "i64"
    } else if al_eq(tag, sym("imm-f")) {
        "f64"
    } else {
        "val"
    }
}

/// Binds all parameter names to argument values in parallel before fact checks so cross-param `(len-of ...)` sees new bindings.
// local
fn xaire_bind_params_env(params: XaaeAnyList, vals: XaaeAnyList, env: XaaeEnvMap, ctx: String) -> Val {
    if (params.is_none() && vals.is_none()) {
        (true, env)
    } else if (params.is_none() || vals.is_none()) {
        (None, vec![sym("trap"), "arity", concat(ctx, ": parameter arity mismatch")])
    } else {
        xaire_bind_params_env(tail(params), tail(vals), map_put(env, nth(0, head(params)), head(vals)), ctx)
    }
}

/// Runs `--check-facts` assertions on every parameter after the full parameter environment has been bound.
pub fn xaire_check_params_facts(params: XaaeAnyList, env: XaaeEnvMap, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: String) -> Val {
    if params.is_none() {
        (true, None)
    } else {
        let p = head(params);
        let nm = nth(0, p);
        let facts = nth(2, p);
        if facts.is_none() {
            xaire_check_params_facts(tail(params), env, dead_gens, mem, ctx)
        } else {
            let (ok, err) = xaire_check_facts_list(env.get(nm), facts, env, dead_gens, mem, concat(ctx, " param ", nm));
            if ok.is_none() {
                (None, err)
            } else {
                xaire_check_params_facts(tail(params), env, dead_gens, mem, ctx)
            }
        }
    }
}

/// Binds function or block parameters with arity checking and optional `--check-facts` verification.
pub fn xaire_bind_params_loop(params: XaaeAnyList, vals: XaaeAnyList, env: XaaeEnvMap, chk_facts: bool, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: String) -> Val {
    let (ok, nenv) = xaire_bind_params_env(params, vals, env, ctx);
    if ok.is_none() {
        (None, nenv)
    } else if chk_facts.is_none() {
        (true, nenv)
    } else {
        let (ok2, err) = xaire_check_params_facts(params, nenv, dead_gens, mem, ctx);
        if ok2.is_none() {
            (None, err)
        } else {
            (true, nenv)
        }
    }
}

/// Binds instruction SSA destinations to result values and checks trailing `(facts ...)` on dst0 only.
// local
fn xaire_bind_dsts_loop(dsts: XaaeAnyList, vals: XaaeAnyList, env: XaaeEnvMap, facts: XaaeAnyList, chk_facts: bool, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: String) -> Val {
    if dsts.is_none() {
        (true, env)
    } else if vals.is_none() {
        (None, vec![sym("trap"), "arity", concat(ctx, ": missing return value")])
    } else {
        let d = head(dsts);
        let nm = head(d);
        let v = head(vals);
        let env1 = map_put(env, nm, v);
        let rest = tail(dsts);
        if (al_truthy(chk_facts) && (!facts.is_none())) {
            let (ok, err) = xaire_check_facts_list(v, facts, env1, dead_gens, mem, concat(ctx, " dst ", nm));
            if ok.is_none() {
                (None, err)
            } else if rest.is_none() {
                (true, env1)
            } else {
                xaire_bind_dsts_loop(rest, tail(vals), env1, None, chk_facts, dead_gens, mem, ctx)
            }
        } else if rest.is_none() {
            (true, env1)
        } else {
            xaire_bind_dsts_loop(rest, tail(vals), env1, None, chk_facts, dead_gens, mem, ctx)
        }
    }
}

/// Evaluates edge arguments, binds target block parameters (with parallel swap semantics), and transfers control.
pub fn xaire_jump_to_blk(st: XaaeState, fn_: XaaeAnyList, bname: String, edge_arg_ops: XaaeAnyList) -> Val {
    let blk_map = nth(4, fn_);
    let tblk = blk_map.get(bname);
    if tblk.is_none() {
        (None, vec![sym("trap"), "user", concat("unknown block: ", bname)])
    } else {
        let env = xaire_st_env(st);
        let vt = nth(6, fn_);
        let mdata = xaire_st_data(st);
        let (ok, eargs) = xaire_eval_ops(edge_arg_ops, env, mdata, vt);
        if ok.is_none() {
            (None, eargs)
        } else {
            let (ok2, nenv) = xaire_bind_params_loop(nth(2, tblk), eargs, env, xaire_st_chkf(st), xaire_st_dgen(st), xaire_st_mem(st), concat(nth(1, fn_), ":", bname));
            if ok2.is_none() {
                (None, nenv)
            } else {
                (true, xaire_st_with_pc(st, fn_, tblk, 0, nenv))
            }
        }
    }
}

/// Pops any stale `h.catch.enter` entries owned by frames deeper than the returning frame id.
pub fn xaire_drop_catches_for_frame(kstk: XaaeAnyList, rfid: i64) -> XaaeAnyList {
    if kstk.is_none() {
        None
    } else if (nth(0, head(kstk)) > rfid) {
        xaire_drop_catches_for_frame(tail(kstk), rfid)
    } else {
        kstk
    }
}

/// Unwinds the arena stack down to a saved catch depth, marking all unwound arena generations dead.
pub fn xaire_unwind_arenas_to(astk: XaaeArenaStack, target_depth: i64, dgen: XaaeGenSet) -> (XaaeArenaStack, XaaeGenSet) {
    if (xaire_list_len(astk) <= target_depth) {
        cons(astk, dgen)
    } else {
        xaire_unwind_arenas_to(tail(astk), target_depth, map_put(dgen, head(head(astk)), true))
    }
}

/// Tail-recursive 56-bit polynomial hash loop used to synthesize non-aliasing pseudo-addresses.
pub fn xaire_str_hash56_loop(s: String, i: i64, n: i64, h: i64) -> i64 {
    if (i >= n) {
        (1 + al_mod(h, 72057594037927935))
    } else {
        xaire_str_hash56_loop(s, al_wrap((i + 1)), n, al_mod(((h * 131) + (al_at(s, i) + 1)), 72057594037927936))
    }
}

/// Computes a deterministic nonzero 56-bit hash for `l.val.bits` and `l.sym.addr` synthetic pointers.
pub fn xaire_str_hash56(s: String) -> i64 {
    xaire_str_hash56_loop(s, 0, s.len(), 2166136261)
}

/// Share boxed f64 arithmetic between AIR-H instructions and AIR-L runtime fallbacks.
pub fn xaire_boxed_f64_binop(op: String, a: f64, b: f64, astk: XaaeArenaStack) -> Val {
    xaire_wrap_arena((if ((op == "h.add") || (op == "rt_add2") || (op == "rt_b_add")) { (a + b) } else { (if ((op == "h.sub") || (op == "rt_sub2") || (op == "rt_b_sub")) { (a - b) } else { (if ((op == "h.mul") || (op == "rt_mul2") || (op == "rt_b_mul")) { (a * b) } else { (a / b) }) }) }), astk)
}

/// Share the IEEE ordered comparisons admitted by the dynamic numeric operations.
pub fn xaire_boxed_f64_cmp(op: String, a: f64, b: f64) -> bool {
    if ((op == "h.lt") || (op == "rt_b_lt")) {
        (a < b)
    } else if ((op == "h.gt") || (op == "rt_b_gt")) {
        (a > b)
    } else {
        (a == b)
    }
}

/// Map a later direct-fold step's slow path (`rt_add2_fold`, `rt_sub2_fold`, `rt_mul2_fold`) to its binary routine:
/// both trap on a mixed f64/non-f64 pair (only the native diagnostic text differs), so they share one implementation.
pub fn xaire_rt_fold_base(rname: String) -> String {
    if (rname == "rt_add2_fold") {
        "rt_add2"
    } else if (rname == "rt_sub2_fold") {
        "rt_sub2"
    } else if (rname == "rt_mul2_fold") {
        "rt_mul2"
    } else {
        rname
    }
}

/// Implements runtime numeric binary routines (`rt_add2`, `rt_b_add`, etc.) with BigInt arena wrapping and div0 traps.
pub fn xaire_rt_num_binop(rname: String, vals: XaaeAnyList, dgen: XaaeGenSet, astk: XaaeArenaStack, mem: XaaeMemMap) -> Val {
    if (!(xaire_list_len(vals) == 2)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
    } else {
        let (ok1, a) = xaire_deref_mem(nth(0, vals), dgen, mem);
        if ok1.is_none() {
            (None, a)
        } else {
            let (ok2, b) = xaire_deref_mem(nth(1, vals), dgen, mem);
            if ok2.is_none() {
                (None, b)
            } else if (numberp(a) && numberp(b)) {
                if (((rname == "rt_div2") || (rname == "rt_mod2")) && (b == 0)) {
                    (None, vec![sym("trap"), "div0", concat(rname, ": division by zero")])
                } else {
                    let r = (if ((rname == "rt_add2") || (rname == "rt_b_add")) { (a + b) } else { (if ((rname == "rt_sub2") || (rname == "rt_b_sub")) { (a - b) } else { (if ((rname == "rt_mul2") || (rname == "rt_b_mul")) { (a * b) } else { (if (rname == "rt_div2") { al_div(a, b) } else { al_mod(a, b) }) }) }) });
                    (true, vec![(if al_truthy(xaire_fixnum_p(r)) { r } else { xaire_wrap_arena(r, astk) })])
                }
            } else if (f64p(a) && f64p(b) && (!(rname == "rt_mod2"))) {
                (true, vec![xaire_boxed_f64_binop(rname, a, b, astk)])
            } else {
                (None, vec![sym("trap"), "type", concat(rname, " expects matching numbers")])
            }
        }
    }
}

/// Implements runtime numeric comparisons (`rt_b_lt`..`rt_b_num_eq`) over matching integers or f64s.
pub fn xaire_rt_num_cmp(rname: String, vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    if (!(xaire_list_len(vals) == 2)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
    } else {
        let (ok1, a) = xaire_deref_mem(nth(0, vals), dgen, mem);
        if ok1.is_none() {
            (None, a)
        } else {
            let (ok2, b) = xaire_deref_mem(nth(1, vals), dgen, mem);
            if ok2.is_none() {
                (None, b)
            } else if (numberp(a) && numberp(b)) {
                let res = (if (rname == "rt_b_lt") { (a < b) } else { (if (rname == "rt_b_le") { (a <= b) } else { (if (rname == "rt_b_gt") { (a > b) } else { (if (rname == "rt_b_ge") { (a >= b) } else { (a == b) }) }) }) });
                (true, vec![(if al_truthy(res) { true } else { None })])
            } else if (f64p(a) && f64p(b) && (!((rname == "rt_b_le") || (rname == "rt_b_ge")))) {
                (true, vec![(if al_truthy(xaire_boxed_f64_cmp(rname, a, b)) { true } else { None })])
            } else {
                (None, vec![sym("trap"), "type", concat(rname, " expects matching numbers")])
            }
        }
    }
}

/// Dereferences and bounds-checks `(str/slice, i, j)` arguments for `rt_slice_chk` and `rt_str_range_*` routines.
pub fn xaire_check_str_range(s_op: Val, i_op: Val, j_op: Val, dgen: XaaeGenSet, opname: String) -> Val {
    let (ok1, ds) = xaire_deref(s_op, dgen);
    if ok1.is_none() {
        (None, ds)
    } else if (!(stringp(ds) || al_truthy(slicep(ds)))) {
        (None, vec![sym("trap"), "type", concat(opname, ": expected string or slice")])
    } else {
        let s0 = (if al_truthy(slicep(ds)) { slice_to_string(ds) } else { ds });
        let slen = s0.len();
        let (ok2, di) = xaire_deref(i_op, dgen);
        if ok2.is_none() {
            (None, di)
        } else {
            let (ok3, dj) = xaire_deref(j_op, dgen);
            if ok3.is_none() {
                (None, dj)
            } else if ((!al_truthy(xaire_fixnum_p(di))) ||
                (!al_truthy(xaire_fixnum_p(dj))) ||
                (di < 0) ||
                (di > dj) ||
                (dj > slen)) {
                (None, vec![sym("trap"), "bounds", concat(opname, ": range out of bounds")])
            } else {
                (true, vec![s0, di, dj])
            }
        }
    }
}

/// Extracts total allocation byte size from the upper bits of an AIR-L heap object's header word.
pub fn xaire_href_totb(addr: Val, mem: XaaeMemMap) -> Val {
    let w = mem.get(addr);
    if al_truthy(xaire_tag_head_p(w, sym("wraw"))) {
        al_div(nth(1, w), 256)
    } else if numberp(w) {
        al_div(w, 256)
    } else {
        0
    }
}

/// Reads all boxed `val` elements of a tag-5 heap vector href (header kind 104) into a host list.
pub fn xaire_href_vec_to_list(mem: XaaeMemMap, addr: Val, i: i64, n: i64, acc: XaaeAnyList) -> XaaeAnyList {
    if (i >= n) {
        reverse(acc)
    } else {
        xaire_href_vec_to_list(mem, addr, al_wrap((i + 1)), n, cons(xaire_mem_load(mem, (addr + 16 + (i * 8)), "val"), acc))
    }
}

/// Unboxes an f64 from a host float, integer, tag-5 kind-216 heap f64 href, or tag-6 heap BigInt href.
pub fn xaire_rt_unbox_f64(v: Val, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (okd, dv) = xaire_deref(v, dgen);
    if okd.is_none() {
        (None, dv)
    } else if f64p(dv) {
        (true, dv)
    } else if numberp(dv) {
        (true, f64(dv))
    } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 5)) {
        let hk = xaire_href_hdr_kind(nth(1, dv), mem);
        if (numberp(hk) && (hk == 216)) {
            (true, xaire_unwrap_f64(xaire_mem_load(mem, (nth(1, dv) + 8), "f64")))
        } else {
            (None, vec![sym("trap"), "type", "expected f64 or number"])
        }
    } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 6)) {
        let iv = xaire_href_bigint_val(nth(1, dv), mem);
        if numberp(iv) {
            let sign = xaire_unwrap_int(xaire_mem_load(mem, (nth(1, dv) + 8), "i64"));
            (true, (if ((iv == 0) && numberp(sign) && (sign < 0)) { xaire_f64_neg_zero() } else { f64(iv) }))
        } else {
            (None, vec![sym("trap"), "type", "expected f64 or number"])
        }
    } else {
        (None, vec![sym("trap"), "type", "expected f64 or number"])
    }
}

/// Dereferences an index argument and requires a 61-bit fixnum (or raw i64), rejecting BigInts and non-integers.
pub fn xaire_req_fixnum(v: Val, dgen: XaaeGenSet, opname: String) -> Val {
    let (ok, dv) = xaire_deref(v, dgen);
    if ok.is_none() {
        (None, dv)
    } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-i64"))) {
        (true, nth(1, dv))
    } else if al_truthy(xaire_fixnum_p(dv)) {
        (true, dv)
    } else {
        (None, vec![sym("trap"), "type", concat(opname, ": index must be fixnum")])
    }
}

/// Evaluate string-find with the same index boundaries as the native runtime.
pub fn xaire_rt_string_find(vals: XaaeAnyList, dgen: XaaeGenSet) -> Val {
    if (!(xaire_list_len(vals) == 3)) {
        (None, vec![sym("trap"), "arity", "rt_b_string_find expects 3 args"])
    } else {
        let (okh, hay) = xaire_deref(nth(0, vals), dgen);
        if okh.is_none() {
            (None, hay)
        } else {
            let (okn, needle) = xaire_deref(nth(1, vals), dgen);
            if okn.is_none() {
                (None, needle)
            } else if (!(stringp(hay) && stringp(needle))) {
                (None, vec![sym("trap"), "type", "rt_b_string_find expects strings"])
            } else {
                let (oki, start) = xaire_req_fixnum(nth(2, vals), dgen, "rt_b_string_find");
                if oki.is_none() {
                    (None, start)
                } else if (start > hay.len()) {
                    (true, vec![-1])
                } else {
                    let from = (if (start < 0) { 0 } else { start });
                    (true, vec![string_find(hay, needle, from)])
                }
            }
        }
    }
}

/// Wraps a negative string index by adding length and clamps the result into [0, slen] for `rt_b_substring`.
pub fn xaire_clamp_str_idx(idx: i64, slen: i64) -> i64 {
    let i1 = (if (idx < 0) { (idx + slen) } else { idx });
    if (i1 < 0) {
        0
    } else if (i1 > slen) {
        slen
    } else {
        i1
    }
}

/// Tail-recursively indexes a list (host pairs or tag-1 hrefs) for `rt_b_nth`, returning nil past the end.
pub fn xaire_rt_nth_loop(i: i64, xs: Val, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, dv) = xaire_deref_mem(xs, dgen, mem);
    if ok.is_none() {
        (None, dv)
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        if (i == 0) {
            (true, vec![head(dv)])
        } else {
            xaire_rt_nth_loop((i - 1), tail(dv), dgen, mem)
        }
    } else {
        (true, vec![None])
    }
}

/// Tail-recursively reverses a list (host pairs or tag-1 hrefs) stopping at any non-pair, matching `rt_b_reverse`.
pub fn xaire_rt_reverse_loop(xs: Val, acc: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, dv) = xaire_deref_mem(xs, dgen, mem);
    if ok.is_none() {
        (None, dv)
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        xaire_rt_reverse_loop(tail(dv), cons(head(dv), acc), dgen, mem)
    } else {
        (true, acc)
    }
}

/// Converts an f64 to a signed 64-bit integer with exact IEEE-754 range checks matching `rt_b_f64_to_int`.
pub fn xaire_rt_f64_to_int(fv: f64, astk: XaaeArenaStack) -> Val {
    let bits = xaire_f64_to_bits(fv);
    let abs_bits = al_mod(bits, xaire_i64_half());
    if (abs_bits >= 4890909195324358656) {
        if (bits == bigint("14114281232179134464")) {
            (true, vec![xaire_wrap_arena(xaire_i64_min(), astk)])
        } else {
            (None, vec![
                sym("trap"),
                "overflow",
                "f64->int: value is NaN, infinite, or outside the 64-bit integer range"
            ])
        }
    } else {
        let iv = f64_to_int(fv);
        (true, vec![(if al_truthy(xaire_fixnum_p(iv)) { iv } else { xaire_wrap_arena(iv, astk) })])
    }
}

/// Resolve packed-vector, slice and builder entries to the trusted host builtins and their arities.
pub fn xaire_packed_rt_spec(rname: String) -> Val {
    match rname {
        "rt_b_i64_vec_from_list" => {
            cons(1, i64_vec_from_list)
        }
        "rt_b_i64_vec_make" => {
            cons(2, i64_vec_make)
        }
        "rt_b_i64_vecp" => {
            cons(1, i64_vecp)
        }
        "rt_b_i64_vec_len" => {
            cons(1, i64_vec_len)
        }
        "rt_b_i64_vec_ref" => {
            cons(2, i64_vec_ref)
        }
        "rt_b_i64_vec_set" | "rt_fbip_i64_vec_set" => {
            cons(3, i64_vec_set)
        }
        "rt_b_i64_vec_sum" => {
            cons(1, i64_vec_sum)
        }
        "rt_b_f64_vec_from_list" => {
            cons(1, f64_vec_from_list)
        }
        "rt_b_f64_vecp" => {
            cons(1, f64_vecp)
        }
        "rt_b_f64_vec_len" => {
            cons(1, f64_vec_len)
        }
        "rt_b_f64_vec_ref" => {
            cons(2, f64_vec_ref)
        }
        "rt_b_f64_vec_set" | "rt_fbip_f64_vec_set" => {
            cons(3, f64_vec_set)
        }
        "rt_b_f64_vec_sum" => {
            cons(1, f64_vec_sum)
        }
        "rt_b_f64_vec_dot" => {
            cons(2, f64_vec_dot)
        }
        "rt_b_f64_vec_add" => {
            cons(2, f64_vec_add)
        }
        "rt_b_f64_vec_mul" => {
            cons(2, f64_vec_mul)
        }
        "rt_b_f64_vec_scale" => {
            cons(2, f64_vec_scale)
        }
        "rt_b_f64_vec_axpy" | "rt_fbip_f64_vec_axpy" => {
            cons(3, f64_vec_axpy)
        }
        "rt_b_f32_vec_from_list" => {
            cons(1, f32_vec_from_list)
        }
        "rt_b_f32_vec_make" => {
            cons(2, f32_vec_make)
        }
        "rt_b_f32_vecp" => {
            cons(1, f32_vecp)
        }
        "rt_b_f32_vec_len" => {
            cons(1, f32_vec_len)
        }
        "rt_b_f32_vec_ref" => {
            cons(2, f32_vec_ref)
        }
        "rt_b_f32_vec_set" | "rt_fbip_f32_vec_set" => {
            cons(3, f32_vec_set)
        }
        "rt_b_f32_vec_sum" => {
            cons(1, f32_vec_sum)
        }
        "rt_b_f32_vec_dot" => {
            cons(2, f32_vec_dot)
        }
        "rt_b_f32_vec_add" => {
            cons(2, f32_vec_add)
        }
        "rt_b_f32_vec_scale" => {
            cons(2, f32_vec_scale)
        }
        "rt_b_i32_vec_from_list" => {
            cons(1, i32_vec_from_list)
        }
        "rt_b_i32_vec_make" => {
            cons(2, i32_vec_make)
        }
        "rt_b_i32_vecp" => {
            cons(1, i32_vecp)
        }
        "rt_b_i32_vec_len" => {
            cons(1, i32_vec_len)
        }
        "rt_b_i32_vec_ref" => {
            cons(2, i32_vec_ref)
        }
        "rt_b_i32_vec_set" | "rt_fbip_i32_vec_set" => {
            cons(3, i32_vec_set)
        }
        "rt_b_i32_vec_sum" => {
            cons(1, i32_vec_sum)
        }
        "rt_b_i32_vec_dot" => {
            cons(2, i32_vec_dot)
        }
        "rt_b_i32_vec_add" => {
            cons(2, i32_vec_add)
        }
        "rt_b_u8_vec_from_list" => {
            cons(1, u8_vec_from_list)
        }
        "rt_b_u8_vec_make" => {
            cons(2, u8_vec_make)
        }
        "rt_b_u8_vecp" => {
            cons(1, u8_vecp)
        }
        "rt_b_u8_vec_len" => {
            cons(1, u8_vec_len)
        }
        "rt_b_u8_vec_ref" => {
            cons(2, u8_vec_ref)
        }
        "rt_b_u8_vec_set" | "rt_fbip_u8_vec_set" => {
            cons(3, u8_vec_set)
        }
        "rt_b_u8_vec_sum" => {
            cons(1, u8_vec_sum)
        }
        "rt_b_u8_vec_find" => {
            cons(3, u8_vec_find)
        }
        "rt_b_slice" => {
            cons(3, slice)
        }
        "rt_b_slicep" => {
            cons(1, slicep)
        }
        "rt_b_slice_len" => {
            cons(1, slice_len)
        }
        "rt_b_slice_ref" => {
            cons(2, slice_ref)
        }
        "rt_b_slice_to_string" => {
            cons(1, slice_to_string)
        }
        "rt_b_slice_to_symbol" => {
            cons(1, slice_to_symbol)
        }
        "rt_b_slice_eq" => {
            cons(2, slice_eq)
        }
        "rt_b_strbuf_new" => {
            cons(1, strbuf_new)
        }
        "rt_b_strbuf_len" => {
            cons(1, strbuf_len)
        }
        "rt_b_strbuf_to_str" => {
            cons(1, strbuf_to_str)
        }
        "rt_b_strbuf_push_byte" | "rt_fbip_strbuf_push_byte" => {
            cons(2, strbuf_push_byte_bang)
        }
        "rt_b_strbuf_push_str" | "rt_fbip_strbuf_push_str" => {
            cons(2, strbuf_push_str_bang)
        }
        "rt_b_strbuf_push_slice" | "rt_fbip_strbuf_push_slice" => {
            cons(4, strbuf_push_slice_bang)
        }
        "rt_b_strbuf_push_i64" | "rt_fbip_strbuf_push_i64" => {
            cons(2, strbuf_push_i64_bang)
        }
        "rt_b_strbuf_clear" | "rt_fbip_strbuf_clear" => {
            cons(1, strbuf_clear_bang)
        }
        _ => {
            None
        }
    }
}

/// Check arena liveness before reifying a tag-1 heap cell or boxed lane from AIR-L memory.
pub fn xaire_packed_deref(x: Val, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap) -> Val {
    let (ok, dv) = xaire_deref_live_href(x, dgen, agen);
    if ok.is_none() {
        (None, dv)
    } else {
        xaire_deref_mem(dv, dgen, mem)
    }
}

/// Dismantle the VM list spine first (including AIR-L heap pairs); never send VM wrappers to the host builtin.
pub fn xaire_packed_list(xs: Val, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, acc: XaaeAnyList) -> Val {
    let (ok, dv) = xaire_packed_deref(xs, dgen, agen, mem);
    if ok.is_none() {
        (None, dv)
    } else if dv.is_none() {
        (true, reverse(acc))
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        xaire_packed_list(tail(dv), dgen, agen, mem, cons(head(dv), acc))
    } else {
        (None, vec![sym("trap"), "pair", "Expected pair"])
    }
}

/// Dereference argument values, reifying boxed f64 and preserving any VM arena-lifetime trap.
pub fn xaire_packed_args(xs: XaaeAnyList, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, acc: XaaeAnyList) -> Val {
    if xs.is_none() {
        (true, reverse(acc))
    } else {
        let (ok, dv) = xaire_packed_deref(head(xs), dgen, agen, mem);
        if ok.is_none() {
            (None, dv)
        } else {
            xaire_packed_args(tail(xs), dgen, agen, mem, cons(dv, acc))
        }
    }
}

/// Recover the native error type name for a virtual value passed to the host as a wrapper.
// local
fn xaire_virtual_type_name(v: Val, mem: XaaeMemMap) -> Option<String> {
    if al_truthy(xaire_tag_head_p(v, sym("xaire-clo"))) {
        "function"
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-struct"))) {
        if (nth(1, v) == "vec") {
            "vec"
        } else {
            "struct"
        }
    } else if (al_truthy(xaire_tag_head_p(v, sym("xaire-fut"))) ||
        al_truthy(xaire_tag_head_p(v, sym("xaire-hamt-fallback")))) {
        "object"
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-href"))) {
        match nth(2, v) {
            1 => {
                "pair"
            }
            2 => {
                "string"
            }
            3 => {
                "symbol"
            }
            4 => {
                "function"
            }
            6 => {
                "integer"
            }
            5 => {
                match xaire_href_hdr_kind(nth(1, v), mem) {
                    56 => {
                        "f64-vec"
                    }
                    72 => {
                        "pid"
                    }
                    88 => {
                        "f32-vec"
                    }
                    104 => {
                        "vec"
                    }
                    120 | 152 => {
                        "struct"
                    }
                    136 => {
                        "i64-vec"
                    }
                    168 => {
                        "map"
                    }
                    184 => {
                        "i32-vec"
                    }
                    200 => {
                        "slice"
                    }
                    216 => {
                        "f64"
                    }
                    248 => {
                        "u8-vec"
                    }
                    _ => {
                        "object"
                    }
                }
            }
            _ => {
                "object"
            }
        }
    } else if al_truthy(else_) {
        None
    } else {
        None
    }
}

/// Run a checked host builtin and translate its native error into a catchable interpreter trap.
// !caps: !try
pub fn xaire_packed_apply(rname: String, f: Val, args: XaaeAnyList, astk: XaaeArenaStack, mem: XaaeMemMap) -> Val {
    let r = xa_try(
        (|| {
            apply(f, args)
        })
    );
    if al_eq(r[0], sym("ok")) {
        let v = r[1];
        (true, vec![
            if (v.is_none() || symbolp(v) || al_truthy(xaire_fixnum_p(v))) {
                v
            } else {
                xaire_wrap_arena(v, astk)
            }
        ])
    } else {
        let raw = r[1];
        let n = (if stringp(raw) { raw.len() } else { 0 });
        let msg = if ((n > 0) && (al_at(raw, al_wrap((n - 1))) == 10)) {
            (&raw[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            raw
        };
        let kind = (if ((msg == "Index out of bounds") ||
            (stringp(msg) &&
                (msg.len() >= 24) &&
                ((&msg[0..24] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "Vector size out of range"))) { "bounds" } else { (if (msg == "Expected pair") { "pair" } else { "type" }) });
        let strbuf_op = al_or(string_eq_at(rname, 0, "rt_b_strbuf_"), || string_eq_at(rname, 0, "rt_fbip_strbuf_"));
        let prefix = "strbuf: expected builder, got ";
        let virtual_type = if (al_truthy(strbuf_op) && stringp(msg) && al_truthy(string_eq_at(msg, 0, prefix))) {
            xaire_virtual_type_name(head(args), mem)
        } else {
            None
        };
        (None, vec![
            sym("trap"),
            kind,
            (if al_truthy(virtual_type) { concat(prefix, virtual_type, "\n") } else { (if al_truthy(strbuf_op) { raw } else { (if al_truthy(else_) { msg } else { None }) }) })
        ])
    }
}

/// Dispatch constructor and accessor calls through the same fallback for AIR-H, AIR-L and builtin closures.
// !caps: !try
pub fn xaire_call_packed_rt(rname: String, spec: Val, vals: XaaeAnyList, st: XaaeState) -> Val {
    let argc = head(spec);
    let f = tail(spec);
    let dgen = xaire_st_dgen(st);
    let agen = xaire_st_agen(st);
    let mem = xaire_st_mem(st);
    let astk = xaire_st_astk(st);
    if (!(xaire_list_len(vals) == argc)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects ", argc.to_string(), " args")])
    } else if ((rname.len() >= 10) &&
        ((&rname[al_wrap((rname.len() - 10))..rname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "_from_list")) {
        let (ok, xs) = xaire_packed_list(head(vals), dgen, agen, mem, None);
        if ok.is_none() {
            (None, xs)
        } else {
            let (ok2, elems) = xaire_packed_args(xs, dgen, agen, mem, None);
            if ok2.is_none() {
                (None, elems)
            } else {
                xaire_packed_apply(rname, f, vec![elems], astk, mem)
            }
        }
    } else {
        let (ok, args) = xaire_packed_args(vals, dgen, agen, mem, None);
        if ok.is_none() {
            (None, args)
        } else {
            xaire_packed_apply(rname, f, args, astk, mem)
        }
    }
}

/// Recognize the same byte primitives from a direct runtime call or a first-class builtin closure.
pub fn xaire_byte_op(key: String) -> Val {
    match key {
        "bytes-byte" | "rt_b_bytes_byte" => {
            vec!["rt_b_bytes_byte", 1, sym("byte")]
        }
        "bytes-u32" | "rt_b_bytes_u32" => {
            vec!["rt_b_bytes_u32", 1, sym("u32")]
        }
        "bytes-u64" | "rt_b_bytes_u64" => {
            vec!["rt_b_bytes_u64", 1, sym("u64")]
        }
        "bytes-concat" | "rt_b_bytes_concat" => {
            vec!["rt_b_bytes_concat", 1, sym("concat")]
        }
        "bytes-u32-at" | "rt_b_bytes_u32_at" => {
            vec!["rt_b_bytes_u32_at", 2, sym("u32-at"), 4]
        }
        "bytes-u64-at" | "rt_b_bytes_u64_at" => {
            vec!["rt_b_bytes_u64_at", 2, sym("u64-at"), 8]
        }
        "bytes-i64-at" | "rt_b_bytes_i64_at" => {
            vec!["rt_b_bytes_i64_at", 2, sym("i64-at"), 8]
        }
        "bytes-patch-u32" | "rt_b_bytes_patch_u32" => {
            vec!["rt_b_bytes_patch_u32", 3, sym("patch"), 4]
        }
        "bytes-skip-ws" | "rt_b_bytes_skip_ws" => {
            vec!["rt_b_bytes_skip_ws", 2, sym("ws")]
        }
        "bytes-scan-atom" | "rt_b_bytes_scan_atom" => {
            vec!["rt_b_bytes_scan_atom", 2, sym("atom")]
        }
        "bytes-find-byte" | "rt_b_bytes_find_byte" => {
            vec!["rt_b_bytes_find_byte", 3, sym("find")]
        }
        "bytes-find-byte-in" | "rt_b_bytes_find_byte_in" => {
            vec!["rt_b_bytes_find_byte_in", 4, sym("find-in")]
        }
        "bytes-find-json-special" | "rt_b_bytes_find_json_special" => {
            vec!["rt_b_bytes_find_json_special", 3, sym("special")]
        }
        "bytes-skip-json-ws" | "rt_b_bytes_skip_json_ws" => {
            vec!["rt_b_bytes_skip_json_ws", 3, sym("json-ws")]
        }
        "bytes-write-file" | "rt_b_bytes_write_file" => {
            vec!["rt_b_bytes_write_file", 3, sym("write")]
        }
        _ => {
            None
        }
    }
}

/// Resolve the interpreted cons spine and each arena-wrapped string before concatenating.
pub fn xaire_byte_concat(xs: Val, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeStrList) -> Val {
    let (ok, rest) = xaire_deref_mem(xs, dgen, mem);
    if ok.is_none() {
        (None, rest)
    } else if rest.is_none() {
        (true, bytes_concat(reverse(acc)))
    } else if ((!pairp(rest)) || al_truthy(xaire_raw_p(rest)) || al_truthy(xaire_special_val_p(rest))) {
        (None, vec![sym("trap"), "type", "Expected pair"])
    } else {
        let (ok_item, item) = xaire_deref_mem(head(rest), dgen, mem);
        if ok_item.is_none() {
            (None, item)
        } else if (!stringp(item)) {
            (None, vec![sym("trap"), "type", "Expected string"])
        } else {
            xaire_byte_concat(tail(rest), dgen, mem, cons(item, acc))
        }
    }
}

/// Distinguish reader/patch range checks from scanner offsets (which clamp in the native primitive).
pub fn xaire_byte_indexed(op: Symbol, width: Val, text: String, args: XaaeAnyList, dgen: XaaeGenSet, astk: XaaeArenaStack, mem: XaaeMemMap) -> Val {
    let (ok, i) = xaire_deref_mem(head(args), dgen, mem);
    if ok.is_none() {
        (None, i)
    } else if ((!al_truthy(xaire_fixnum_p(i))) ||
        (al_truthy(width) && ((i < 0) || ((i + width) > text.len())))) {
        (None, vec![sym("trap"), "bounds", "Index out of bounds"])
    } else if al_eq(op, sym("ws")) {
        (true, vec![bytes_skip_ws(text, i)])
    } else if al_eq(op, sym("atom")) {
        (true, vec![bytes_scan_atom(text, i)])
    } else if al_eq(op, sym("patch")) {
        let (ok_value, n) = xaire_deref_mem(head(tail(args)), dgen, mem);
        if ok_value.is_none() {
            (None, n)
        } else if (!numberp(n)) {
            (None, vec![sym("trap"), "type", "Expected integer"])
        } else {
            (true, vec![xaire_wrap_arena(bytes_patch_u32(text, i, al_mod(n, 4294967296)), astk)])
        }
    } else if (al_eq(op, sym("find-in")) || al_eq(op, sym("special")) || al_eq(op, sym("json-ws"))) {
        let (ok_end, end) = xaire_deref_mem(head(tail(args)), dgen, mem);
        if ok_end.is_none() {
            (None, end)
        } else if (!al_truthy(xaire_fixnum_p(end))) {
            (None, vec![sym("trap"), "bounds", "Index out of bounds"])
        } else if al_eq(op, sym("special")) {
            (true, vec![bytes_find_json_special(text, i, end)])
        } else if al_eq(op, sym("json-ws")) {
            (true, vec![bytes_skip_json_ws(text, i, end)])
        } else {
            let (ok_byte, n) = xaire_deref_mem(nth(2, args), dgen, mem);
            if ok_byte.is_none() {
                (None, n)
            } else if (!al_truthy(xaire_fixnum_p(n))) {
                (None, vec![sym("trap"), "bounds", "Index out of bounds"])
            } else {
                (true, vec![bytes_find_byte_in(text, i, end, n)])
            }
        }
    } else if al_eq(op, sym("find")) {
        let (ok_byte, n) = xaire_deref_mem(head(tail(args)), dgen, mem);
        if ok_byte.is_none() {
            (None, n)
        } else if (!al_truthy(xaire_fixnum_p(n))) {
            (None, vec![sym("trap"), "bounds", "Index out of bounds"])
        } else {
            (true, vec![bytes_find_byte(text, i, n)])
        }
    } else {
        let n = {
            let __xar_case_k = op;
            if __xar_case_k == sym("u32-at") {
                bytes_u32_at(text, i)
            } else if __xar_case_k == sym("u64-at") {
                bytes_u64_at(text, i)
            } else {
                bytes_i64_at(text, i)
            }
        };
        (true, vec![(if al_truthy(xaire_fixnum_p(n)) { n } else { xaire_wrap_arena(n, astk) })])
    }
}

/// Interpret pure binary primitives without bypassing the interpreter's ban on host filesystem writes.
pub fn xaire_call_byte_op(spec: XaaeAnyList, args: XaaeAnyList, st: XaaeState) -> Val {
    let rname = head(spec);
    let arity = nth(1, spec);
    let op = nth(2, spec);
    let dgen = xaire_st_dgen(st);
    let mem = xaire_st_mem(st);
    let astk = xaire_st_astk(st);
    if (!(xaire_list_len(args) == arity)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects ", arity.to_string(), " args")])
    } else if al_eq(op, sym("write")) {
        (None, vec![sym("trap"), "cap", "bytes-write-file not permitted in interpreter"])
    } else if al_eq(op, sym("concat")) {
        let (ok, text) = xaire_byte_concat(head(args), dgen, mem, None);
        if ok.is_none() {
            (None, text)
        } else {
            (true, vec![xaire_wrap_arena(text, astk)])
        }
    } else if al_eq(op, sym("find-in")) {
        let (ok_byte, n) = xaire_deref_mem(nth(3, args), dgen, mem);
        if ok_byte.is_none() {
            (None, n)
        } else if (!al_truthy(xaire_fixnum_p(n))) {
            (None, vec![sym("trap"), "bounds", "Index out of bounds"])
        } else {
            let (ok, v) = xaire_deref_mem(head(args), dgen, mem);
            if ok.is_none() {
                (None, v)
            } else if (!stringp(v)) {
                (None, vec![sym("trap"), "type", "Expected string"])
            } else {
                xaire_byte_indexed(op, nth(3, spec), v, tail(args), dgen, astk, mem)
            }
        }
    } else {
        let (ok, v) = xaire_deref_mem(head(args), dgen, mem);
        if ok.is_none() {
            (None, v)
        } else if (arity == 1) {
            if (!numberp(v)) {
                (None, vec![sym("trap"), "type", "Expected integer"])
            } else {
                let text = {
                    let __xar_case_k = op;
                    if __xar_case_k == sym("byte") {
                        bytes_byte(al_mod(v, 256))
                    } else if __xar_case_k == sym("u32") {
                        bytes_u32(al_mod(v, 4294967296))
                    } else {
                        bytes_u64(al_mod(v, bigint("18446744073709551616")))
                    }
                };
                (true, vec![(if al_eq(op, sym("byte")) { text } else { xaire_wrap_arena(text, astk) })])
            }
        } else if (!stringp(v)) {
            (None, vec![sym("trap"), "type", "Expected string"])
        } else {
            xaire_byte_indexed(op, nth(3, spec), v, tail(args), dgen, astk, mem)
        }
    }
}

/// Reads a runtime operand without following references past the lifetime of their arena.
pub fn xaire_deref_live_href(v: Val, dgen: XaaeGenSet, agen: XaaeIntMap) -> Val {
    let (ok, dv) = xaire_deref(v, dgen);
    if (al_truthy(ok) && al_truthy(xaire_tag_head_p(dv, sym("xaire-href")))) {
        let (okl, res) = xaire_check_addr_live(nth(1, dv), dgen, agen);
        if al_truthy(okl) {
            (true, dv)
        } else {
            (None, res)
        }
    } else {
        (ok, dv)
    }
}

/// Recognizes a user pair after shallow dereferencing (including AIR-L heap cons cells).
pub fn xaire_rt_pair_p(v: Val) -> bool {
    (pairp(v) && ((!al_truthy(xaire_raw_p(v))) && (!al_truthy(xaire_special_val_p(v)))))
}

/// Checks for a byte match using boxed source arguments and the public runtime errors.
pub fn xaire_rt_string_eq_at(vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    if (!(xaire_list_len(vals) == 3)) {
        (None, vec![sym("trap"), "arity", "rt_b_string_eq_at expects 3 args"])
    } else {
        let (ok1, s) = xaire_deref_mem(nth(0, vals), dgen, mem);
        if ok1.is_none() {
            (None, s)
        } else {
            let (ok2, i) = xaire_deref_mem(nth(1, vals), dgen, mem);
            if ok2.is_none() {
                (None, i)
            } else {
                let (ok3, pat) = xaire_deref_mem(nth(2, vals), dgen, mem);
                if ok3.is_none() {
                    (None, pat)
                } else if ((!stringp(s)) || (!stringp(pat))) {
                    (None, vec![sym("trap"), "type", "Expected string\n"])
                } else if (!numberp(i)) {
                    (None, vec![sym("trap"), "type", "Expected integer\n"])
                } else {
                    (true, vec![
                        if al_truthy(xaire_fixnum_p(i)) {
                            (if (i >= 0) { string_eq_at(s, i, pat) } else { None })
                        } else {
                            None
                        }
                    ])
                }
            }
        }
    }
}

/// Validates each cons cell and string independently, retaining the original first element for singleton joins.
pub fn xaire_rt_join_loop(xs: Val, sep: String, dgen: XaaeGenSet, mem: XaaeMemMap, astk: XaaeArenaStack, first: Val, rev: XaaeStrList) -> Val {
    let (ok, v) = xaire_deref_mem(xs, dgen, mem);
    if ok.is_none() {
        (None, v)
    } else if v.is_none() {
        (true, vec![(if rev.is_none() { "" } else { (if tail(rev).is_none() { first } else { xaire_wrap_arena(string_join(reverse(rev), sep), astk) }) })])
    } else if (!al_truthy(xaire_rt_pair_p(v))) {
        (None, vec![sym("trap"), "type", "Expected pair\n"])
    } else {
        let (oks, s) = xaire_deref(head(v), dgen);
        if oks.is_none() {
            (None, s)
        } else if (!stringp(s)) {
            (None, vec![sym("trap"), "type", "Expected string\n"])
        } else {
            xaire_rt_join_loop(tail(v), sep, dgen, mem, astk, (if rev.is_none() { head(v) } else { first }), cons(s, rev))
        }
    }
}

/// Validates separator and list elements for `rt_b_string_join` (both direct calls and closures).
pub fn xaire_rt_string_join(vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, astk: XaaeArenaStack) -> Val {
    if (!(xaire_list_len(vals) == 2)) {
        (None, vec![sym("trap"), "arity", "rt_b_string_join expects 2 args"])
    } else {
        let (ok, sep) = xaire_deref(nth(1, vals), dgen);
        if ok.is_none() {
            (None, sep)
        } else if (!stringp(sep)) {
            (None, vec![sym("trap"), "type", "Expected string\n"])
        } else {
            xaire_rt_join_loop(head(vals), sep, dgen, mem, astk, None, None)
        }
    }
}

/// Dispatches boxed sequence operations (`len`, `at`, `elt`), delegating packed vectors and slices to `xaire-call-packed-rt`.
// !caps: !try
pub fn xaire_rt_sequence(rname: String, vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, st: XaaeState) -> Val {
    let len_p = (rname == "rt_b_len");
    let elt_p = (rname == "rt_b_elt");
    let n = (if al_truthy(len_p) { 1 } else { 2 });
    if (!(xaire_list_len(vals) == n)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects ", n.to_string(), " args")])
    } else {
        let (ok, v) = xaire_deref_live_href(head(vals), dgen, xaire_st_agen(st));
        if ok.is_none() {
            (None, v)
        } else {
            let href = xaire_tag_head_p(v, sym("xaire-href"));
            let addr = (if al_truthy(href) { nth(1, v) } else { 0 });
            let hk = if (al_truthy(href) && (nth(2, v) == 5) && (!mem.is_none())) {
                xaire_href_hdr_kind(addr, mem)
            } else {
                None
            };
            let hkm = (if numberp(hk) { hk } else { -1 });
            let vec_like = if vecp(v) {
                true
            } else {
                al_or(
                    xaire_tag_head_p(v, sym("xaire-struct")),
                    || ((hkm == 104) || ((hkm == 120) || (hkm == 152)))
                )
            };
            let list_like = if v.is_none() {
                true
            } else {
                al_or(xaire_rt_pair_p(v), || (if al_truthy(href) { (nth(2, v) == 1) } else { None }))
            };
            if al_truthy(len_p) {
                if stringp(v) {
                    (true, vec![v.len()])
                } else if al_truthy(slicep(v)) {
                    (true, vec![v.len()])
                } else if mapp(v) {
                    (true, vec![xaire_map_count(v)])
                } else if (hkm == 168) {
                    xaire_call_rt("rt_b_map_len", vals, st)
                } else if ((hkm == 56) || (hkm == 88) || (hkm == 136) || (hkm == 184) || (hkm == 248)) {
                    (true, vec![xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))])
                } else if (hkm == 200) {
                    (true, vec![xaire_unwrap_int(xaire_mem_load(mem, (addr + 24), "i64"))])
                } else if i64_vecp(v) {
                    (true, vec![v.len()])
                } else if i32_vecp(v) {
                    (true, vec![v.len()])
                } else if u8_vecp(v) {
                    (true, vec![v.len()])
                } else if f64_vecp(v) {
                    (true, vec![v.len()])
                } else if f32_vecp(v) {
                    (true, vec![v.len()])
                } else if al_truthy(vec_like) {
                    xaire_call_rt("rt_b_vec_len", vals, st)
                } else if al_truthy(list_like) {
                    xaire_rt_list_length(v, dgen, mem, 0)
                } else {
                    (None, vec![
                        sym("trap"),
                        "type",
                        concat("len expects str, vec, map, slice, or list, got ", xaire_rt_type_name(v, mem), "\n")
                    ])
                }
            } else if stringp(v) {
                xaire_call_rt((if al_truthy(elt_p) { "rt_b_string_ref" } else { "rt_b_char_code_at" }), vals, st)
            } else if al_truthy(vec_like) {
                xaire_call_rt("rt_b_vec_ref", vals, st)
            } else if ((!al_truthy(elt_p)) && al_truthy(slicep(v))) {
                xaire_call_rt("rt_b_slice_ref", vals, st)
            } else if ((!al_truthy(elt_p)) && i64_vecp(v)) {
                xaire_call_rt("rt_b_i64_vec_ref", vals, st)
            } else if ((!al_truthy(elt_p)) && f64_vecp(v)) {
                xaire_call_rt("rt_b_f64_vec_ref", vals, st)
            } else if ((!al_truthy(elt_p)) && f32_vecp(v)) {
                xaire_call_rt("rt_b_f32_vec_ref", vals, st)
            } else if ((!al_truthy(elt_p)) && i32_vecp(v)) {
                xaire_call_rt("rt_b_i32_vec_ref", vals, st)
            } else if ((!al_truthy(elt_p)) && u8_vecp(v)) {
                xaire_call_rt("rt_b_u8_vec_ref", vals, st)
            } else if (al_truthy(list_like) || al_truthy(elt_p)) {
                xaire_call_rt("rt_b_nth", vec![nth(1, vals), v], st)
            } else {
                (None, vec![
                    sym("trap"),
                    "type",
                    concat("at expects str, list, vec, typed vec, or slice, got ", xaire_rt_type_name(v, mem), "\n")
                ])
            }
        }
    }
}

/// Names boxed values (including AIR-L heap f64, BigInt, and map hrefs) in polymorphic collection diagnostics.
pub fn xaire_rt_type_name(v: Val, mem: XaaeMemMap) -> String {
    if numberp(v) {
        "integer"
    } else if f64p(v) {
        "f64"
    } else if symbolp(v) {
        "symbol"
    } else if mapp(v) {
        "map"
    } else if al_truthy(strbufp(v)) {
        "strbuf"
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-clo"))) {
        "function"
    } else if al_truthy(xaire_tag_head_p(v, sym("xaire-href"))) {
        let tg = nth(2, v);
        if (tg == 6) {
            "integer"
        } else if (tg == 4) {
            "function"
        } else if ((tg == 5) && (!mem.is_none())) {
            let hk = xaire_href_hdr_kind(nth(1, v), mem);
            if (hk == 216) {
                "f64"
            } else if (hk == 168) {
                "map"
            } else if (hk == 208) {
                "strbuf"
            } else {
                "object"
            }
        } else {
            "object"
        }
    } else {
        "object"
    }
}

/// Reads either field without losing access to virtual heap-backed pairs.
pub fn xaire_rt_pair_field(v: Val, car_p: bool, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, p) = xaire_deref_mem(v, dgen, mem);
    if ok.is_none() {
        (None, p)
    } else if p.is_none() {
        (true, None)
    } else if (!al_truthy(xaire_rt_pair_p(p))) {
        (None, vec![sym("trap"), "type", "Expected pair\n"])
    } else {
        (true, (if al_truthy(car_p) { head(p) } else { tail(p) }))
    }
}

/// Implements pair accessors for both runtime calls and first-class closures.
pub fn xaire_rt_accessor(rname: String, vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    if (!(xaire_list_len(vals) == 1)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects 1 arg")])
    } else {
        let (ok, v) = xaire_rt_pair_field(head(vals), ((rname == "rt_b_car") || ((rname == "rt_b_caar") || (rname == "rt_b_cdar"))), dgen, mem);
        if ok.is_none() {
            (None, v)
        } else if ((rname == "rt_b_car") || (rname == "rt_b_cdr")) {
            (true, vec![v])
        } else {
            let (ok2, w) = xaire_rt_pair_field(v, ((rname == "rt_b_caar") || (rname == "rt_b_cadr")), dgen, mem);
            if al_truthy(ok2) {
                (true, vec![w])
            } else {
                (None, w)
            }
        }
    }
}

/// Finds a member tail or association entry without copying it, preserving object identity.
pub fn xaire_rt_list_search(needle: Val, xs: Val, assoc_p: bool, dgen: XaaeGenSet, mem: XaaeMemMap) -> Val {
    let (ok, v) = xaire_deref_mem(xs, dgen, mem);
    if ok.is_none() {
        (None, v)
    } else if (!al_truthy(xaire_rt_pair_p(v))) {
        (true, vec![None])
    } else {
        let (oke, entry) = (if al_truthy(assoc_p) { xaire_deref_mem(head(v), dgen, mem) } else { (true, None) });
        if oke.is_none() {
            (None, entry)
        } else if (al_truthy(assoc_p) && (!al_truthy(xaire_rt_pair_p(entry)))) {
            xaire_rt_list_search(needle, tail(v), assoc_p, dgen, mem)
        } else {
            let (okm, hit) = xaire_deep_equal_wl(vec![cons(needle, (if al_truthy(assoc_p) { head(entry) } else { head(v) }))], dgen, mem);
            if okm.is_none() {
                (None, hit)
            } else if al_truthy(hit) {
                (true, vec![(if al_truthy(assoc_p) { head(v) } else { xs })])
            } else {
                xaire_rt_list_search(needle, tail(v), assoc_p, dgen, mem)
            }
        }
    }
}

/// Moves a reversed prefix onto an arbitrary (possibly dotted) list tail.
pub fn xaire_rt_append_prefix(rev: XaaeAnyList, tail_2: Val) -> Val {
    if rev.is_none() {
        tail_2
    } else {
        xaire_rt_append_prefix(tail(rev), cons(head(rev), tail_2))
    }
}

/// Copies the cons prefixes of each argument except the final tail, which may be any value.
pub fn xaire_rt_append_loop(cur: Val, rest: XaaeAnyList, rev: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, astk: XaaeArenaStack) -> Val {
    if rest.is_none() {
        (true, vec![(if rev.is_none() { cur } else { xaire_wrap_arena(xaire_rt_append_prefix(rev, cur), astk) })])
    } else {
        let (ok, v) = xaire_deref_mem(cur, dgen, mem);
        if ok.is_none() {
            (None, v)
        } else if al_truthy(xaire_rt_pair_p(v)) {
            xaire_rt_append_loop(tail(v), rest, cons(head(v), rev), dgen, mem, astk)
        } else {
            xaire_rt_append_loop(head(rest), tail(rest), rev, dgen, mem, astk)
        }
    }
}

/// Applies the pure collection calls whose result can be represented as a host map or list.
pub fn xaire_rt_map_op(rname: String, vals: XaaeAnyList, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, astk: XaaeArenaStack) -> Val {
    let keys_p = (rname == "rt_b_map_keys");
    let pairs_p = (rname == "rt_b_map_from_pairs");
    let merge_p = (rname == "rt_b_map_merge");
    let n = (if (al_truthy(keys_p) || al_truthy(pairs_p)) { 1 } else { 2 });
    if (!(xaire_list_len(vals) == n)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects ", n.to_string(), " args")])
    } else if al_truthy(pairs_p) {
        xaire_rt_map_pairs(head(vals), HashMap::new(), dgen, agen, mem, astk)
    } else {
        let (ok, m) = xaire_deref_mem(head(vals), dgen, mem);
        if ok.is_none() {
            (None, m)
        } else if (!mapp(m)) {
            (None, vec![sym("trap"), "type", "Expected map\n"])
        } else if al_truthy(keys_p) {
            (true, vec![xaire_wrap_arena(xaire_map_orig_keys(m), astk)])
        } else {
            let (ok2, k) = xaire_deref_mem(nth(1, vals), dgen, mem);
            if ok2.is_none() {
                (None, k)
            } else if al_truthy(merge_p) {
                if (!mapp(k)) {
                    (None, vec![sym("trap"), "type", "Expected map\n"])
                } else {
                    (true, vec![xaire_wrap_arena(xaire_map_merge(m, k), astk)])
                }
            } else {
                let (ok3, err) = xaire_check_no_dead_wl(vec![nth(1, vals)], dgen, agen);
                if al_truthy(ok3) {
                    (true, vec![xaire_wrap_arena(map_del(m, xaire_map_key(k, mem)), astk)])
                } else {
                    (None, err)
                }
            }
        }
    }
}

/// Builds the map in source order so the last occurrence of each key wins.
pub fn xaire_rt_map_pairs(xs: Val, m: XaaeEnvMap, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, astk: XaaeArenaStack) -> Val {
    let (ok, v) = xaire_deref_mem(xs, dgen, mem);
    if ok.is_none() {
        (None, v)
    } else if (!al_truthy(xaire_rt_pair_p(v))) {
        (true, vec![xaire_wrap_arena(m, astk)])
    } else {
        let (oke, entry) = xaire_deref_mem(head(v), dgen, mem);
        if oke.is_none() {
            (None, entry)
        } else if (!al_truthy(xaire_rt_pair_p(entry))) {
            (None, vec![sym("trap"), "type", "Expected pair\n"])
        } else {
            let (okc, err) = xaire_check_no_dead_wl(vec![head(entry)], dgen, agen);
            if okc.is_none() {
                (None, err)
            } else {
                let (okk, key) = xaire_deref_mem(head(entry), dgen, mem);
                if al_truthy(okk) {
                    xaire_rt_map_pairs(tail(v), xaire_map_put_key(m, key, tail(entry), mem), dgen, agen, mem, astk)
                } else {
                    (None, key)
                }
            }
        }
    }
}

/// Host closure sentinel substituted for VM closures during format-sexp/format-program so nested functions print as #<fn>.
pub fn xaire_fmt_fn_sentinel(x: Val) -> Val {
    x
}

/// Unforgeable private closure tag marking pre-formatted opaque AIR-L heap values (e.g. kind-168 maps of any length).
pub fn xaire_fmt_raw_tag(x: Val) -> Val {
    cons(x, None)
}

/// Formats non-structural tag-5 AIR-L heap objects (#<map:N>, packed vecs, pid, future, or #<obj>) in O(1).
pub fn xaire_href_opaque_sexp(addr: Val, hk: i64, mem: XaaeMemMap) -> String {
    if (hk == 168) {
        let mlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
        if (numberp(mlen) && (mlen >= 0)) {
            concat("#<map:", concat(number_to_string(mlen), ">"))
        } else {
            "#<obj>"
        }
    } else if ((hk == 136) || (hk == 56) || (hk == 88) || (hk == 184) || (hk == 248)) {
        let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
        let pfx = (if (hk == 136) { "#<i64-vec:" } else { (if (hk == 56) { "#<f64-vec:" } else { (if (hk == 88) { "#<f32-vec:" } else { (if (hk == 184) { "#<i32-vec:" } else { "#<u8-vec:" }) }) }) });
        if (numberp(vlen) && (vlen >= 0)) {
            concat(pfx, concat(number_to_string(vlen), ">"))
        } else {
            "#<obj>"
        }
    } else if (hk == 176) {
        "#<future>"
    } else if (hk == 72) {
        let pv = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
        if numberp(pv) {
            let u = xaire_uwrap(pv, 64);
            let hi = al_div(u, 4294967296);
            let lo = al_mod(u, 4294967296);
            concat("#<pid:", concat(number_to_string(hi), concat(".", concat(number_to_string(lo), ">"))))
        } else {
            "#<obj>"
        }
    } else {
        "#<obj>"
    }
}

/// Walks a cons spine (host pairs or tag-1 heap hrefs) while checking arena liveness at each link.
/// Returns (values ok elems-in-order dotted-tail), with dotted-tail nil for proper lists.
pub fn xaire_reify_collect_spine(cur: Val, mem: XaaeMemMap, dgen: XaaeGenSet, agen: XaaeIntMap, rev_acc: XaaeAnyList) -> Val {
    let (ok, dv) = xaire_deref_live_href(cur, dgen, agen);
    if ok.is_none() {
        (None, dv, None)
    } else if dv.is_none() {
        (true, reverse(rev_acc), None)
    } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 1) && (!mem.is_none())) {
        let addr = nth(1, dv);
        xaire_reify_collect_spine(xaire_mem_load(mem, (addr + 16), "val"), mem, dgen, agen, cons(xaire_mem_load(mem, (addr + 8), "val"), rev_acc))
    } else if al_truthy(xaire_rt_pair_p(dv)) {
        xaire_reify_collect_spine(tail(dv), mem, dgen, agen, cons(head(dv), rev_acc))
    } else {
        (true, reverse(rev_acc), dv)
    }
}

/// Explicit-stack iterative state machine reifying VM wrappers, closures, and AIR-L heap values at arbitrary depth.
/// Returns (values ok reified-val has-raw-p) without host-stack recursion.
pub fn xaire_reify_sexp_loop(mode: Symbol, v: Val, stk: XaaeAnyList, has_raw: bool, mem: XaaeMemMap, dgen: XaaeGenSet, agen: XaaeIntMap) -> Val {
    if al_eq(mode, sym("enter")) {
        let (ok, dv) = xaire_deref_live_href(v, dgen, agen);
        if ok.is_none() {
            (None, dv, None)
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))) {
            let (okc, err) = xaire_check_no_dead_wl(nth(2, dv), dgen, agen);
            if okc.is_none() {
                (None, err, None)
            } else {
                xaire_reify_sexp_loop(sym("ret"), xaire_fmt_fn_sentinel, stk, has_raw, mem, dgen, agen)
            }
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-fut"))) {
            let (okc, err) = xaire_check_no_dead_wl(vec![nth(1, dv)], dgen, agen);
            if okc.is_none() {
                (None, err, None)
            } else {
                xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<future>"), stk, true, mem, dgen, agen)
            }
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
            let sk = nth(1, dv);
            if ((sk == "vec") || (sk == "raw-f64-struct") || (sk == "raw-i64-struct")) {
                let items = nth(2, dv);
                if items.is_none() {
                    xaire_reify_sexp_loop(sym("ret"), vec![], stk, has_raw, mem, dgen, agen)
                } else {
                    xaire_reify_sexp_loop(sym("enter"), head(items), cons(vec![sym("vec-items"), tail(items), None], stk), has_raw, mem, dgen, agen)
                }
            } else {
                xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, true, mem, dgen, agen)
            }
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) {
            let addr = nth(1, dv);
            let htag = nth(2, dv);
            if ((htag == 1) && (!mem.is_none())) {
                let (oks, elems, tail_2) = xaire_reify_collect_spine(dv, mem, dgen, agen, None);
                if oks.is_none() {
                    (None, elems, None)
                } else {
                    xaire_reify_sexp_loop(sym("enter"), head(elems), cons(vec![sym("list-elems"), tail(elems), None, (!tail_2.is_none()), tail_2], stk), has_raw, mem, dgen, agen)
                }
            } else if (htag == 4) {
                xaire_reify_sexp_loop(sym("ret"), xaire_fmt_fn_sentinel, stk, has_raw, mem, dgen, agen)
            } else if ((htag == 5) && (!mem.is_none())) {
                let hk = xaire_href_hdr_kind(addr, mem);
                if (numberp(hk) && (hk == 104)) {
                    let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
                    if (numberp(vlen) && (vlen >= 0)) {
                        let items = xaire_href_vec_to_list(mem, addr, 0, vlen, None);
                        if items.is_none() {
                            xaire_reify_sexp_loop(sym("ret"), vec![], stk, has_raw, mem, dgen, agen)
                        } else {
                            xaire_reify_sexp_loop(sym("enter"), head(items), cons(vec![sym("vec-items"), tail(items), None], stk), has_raw, mem, dgen, agen)
                        }
                    } else {
                        xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, true, mem, dgen, agen)
                    }
                } else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
                    let totb = xaire_href_totb(addr, mem);
                    if (totb >= 16) {
                        let fs = xaire_href_raw_struct_fields(mem, addr, 16, totb, (hk == 120), None);
                        xaire_reify_sexp_loop(sym("enter"), xaire_mem_load(mem, (addr + 8), "val"), cons(vec![sym("raw-struct"), fs], stk), has_raw, mem, dgen, agen)
                    } else {
                        xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, true, mem, dgen, agen)
                    }
                } else if (numberp(hk) && (hk == 216)) {
                    xaire_reify_sexp_loop(sym("ret"), xaire_unwrap_f64(xaire_mem_load(mem, (addr + 8), "f64")), stk, has_raw, mem, dgen, agen)
                } else if numberp(hk) {
                    xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, xaire_href_opaque_sexp(addr, hk, mem)), stk, true, mem, dgen, agen)
                } else {
                    xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, true, mem, dgen, agen)
                }
            } else if ((htag == 6) && (!mem.is_none())) {
                let iv = xaire_href_bigint_val(addr, mem);
                if numberp(iv) {
                    xaire_reify_sexp_loop(sym("ret"), iv, stk, has_raw, mem, dgen, agen)
                } else {
                    xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, true, mem, dgen, agen)
                }
            } else {
                xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, true, mem, dgen, agen)
            }
        } else if al_truthy(xaire_rt_pair_p(dv)) {
            let (oks, elems, tail_2) = xaire_reify_collect_spine(dv, mem, dgen, agen, None);
            if oks.is_none() {
                (None, elems, None)
            } else {
                xaire_reify_sexp_loop(sym("enter"), head(elems), cons(vec![sym("list-elems"), tail(elems), None, (!tail_2.is_none()), tail_2], stk), has_raw, mem, dgen, agen)
            }
        } else if vecp(dv) {
            let items = xaire_vec_to_list(dv);
            if items.is_none() {
                xaire_reify_sexp_loop(sym("ret"), vec![], stk, has_raw, mem, dgen, agen)
            } else {
                xaire_reify_sexp_loop(sym("enter"), head(items), cons(vec![sym("vec-items"), tail(items), None], stk), has_raw, mem, dgen, agen)
            }
        } else if mapp(dv) {
            let (okm, err) = xaire_check_no_dead_wl(vec![dv], dgen, agen);
            if okm.is_none() {
                (None, err, None)
            } else {
                xaire_reify_sexp_loop(sym("ret"), xaire_map_plain(dv), stk, has_raw, mem, dgen, agen)
            }
        } else {
            xaire_reify_sexp_loop(sym("ret"), dv, stk, has_raw, mem, dgen, agen)
        }
    } else if stk.is_none() {
        (true, v, has_raw)
    } else {
        let fr = head(stk);
        let rest = tail(stk);
        let ftag = head(fr);
        if al_eq(ftag, sym("vec-items")) {
            let rem = nth(1, fr);
            let ndone = cons(v, nth(2, fr));
            if rem.is_none() {
                xaire_reify_sexp_loop(sym("ret"), xaire_list_to_vec(reverse(ndone)), rest, has_raw, mem, dgen, agen)
            } else {
                xaire_reify_sexp_loop(sym("enter"), head(rem), cons(vec![sym("vec-items"), tail(rem), ndone], rest), has_raw, mem, dgen, agen)
            }
        } else if al_eq(ftag, sym("raw-struct")) {
            xaire_reify_sexp_loop(sym("ret"), xaire_list_to_vec(cons(v, nth(1, fr))), rest, has_raw, mem, dgen, agen)
        } else if al_eq(ftag, sym("list-elems")) {
            let rem = nth(1, fr);
            let ndone = cons(v, nth(2, fr));
            let has_tail = nth(3, fr);
            let raw_tail = nth(4, fr);
            if (!rem.is_none()) {
                xaire_reify_sexp_loop(sym("enter"), head(rem), cons(vec![sym("list-elems"), tail(rem), ndone, has_tail, raw_tail], rest), has_raw, mem, dgen, agen)
            } else if al_truthy(has_tail) {
                xaire_reify_sexp_loop(sym("enter"), raw_tail, cons(vec![sym("list-tail"), ndone], rest), has_raw, mem, dgen, agen)
            } else {
                xaire_reify_sexp_loop(sym("ret"), reverse(ndone), rest, has_raw, mem, dgen, agen)
            }
        } else {
            xaire_reify_sexp_loop(sym("ret"), xaire_rt_append_prefix(nth(1, fr), v), rest, has_raw, mem, dgen, agen)
        }
    }
}

/// Reifies VM wrappers, nested closures, and AIR-L heap objects iteratively for S-expression and program formatting.
pub fn xaire_reify_sexp_val(v: Val, mem: XaaeMemMap, dgen: XaaeGenSet, agen: XaaeIntMap) -> Val {
    xaire_reify_sexp_loop(sym("enter"), v, None, None, mem, dgen, agen)
}

/// Collects elements along a reified cons spine while stopping before any opaque `(xaire-fmt-raw-tag . text)` tail.
pub fn xaire_collect_reified_pair(p: Val, acc: XaaeAnyList) -> (XaaeAnyList, Val) {
    if (pairp(p) && (!(al_eq(head(p), xaire_fmt_raw_tag)))) {
        xaire_collect_reified_pair(tail(p), cons(head(p), acc))
    } else {
        cons(acc, p)
    }
}

/// Verifies that a reified host value is a nil-terminated proper list without treating raw-tag cells as pairs.
pub fn xaire_reify_proper_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && (!(al_eq(head(xs), xaire_fmt_raw_tag)))) {
        xaire_reify_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Explicit-stack formatter matching native `format-sexp` at arbitrary nesting depth, including opaque AIR-L heap tags.
pub fn xaire_format_sexp_loop(stk: XaaeFmtStk, out: XaaeStrList) -> String {
    if stk.is_none() {
        bytes_concat(reverse(out))
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        let item = tail(top);
        if (tag == 0) {
            xaire_format_sexp_loop(rem, cons(item, out))
        } else if (pairp(item) && al_eq(head(item), xaire_fmt_raw_tag)) {
            xaire_format_sexp_loop(rem, cons(tail(item), out))
        } else if pairp(item) {
            let col = xaire_collect_reified_pair(item, None);
            xaire_format_sexp_loop(xaire_push_sep_items(reverse(head(col)), if tail(col).is_none() {
                cons(cons(0, ")"), rem)
            } else {
                cons(cons(0, " . "), cons(cons(1, tail(col)), cons(cons(0, ")"), rem)))
            }), cons("(", out))
        } else if vecp(item) {
            let es = xaire_vec_to_list(item);
            xaire_format_sexp_loop(xaire_push_sep_items(es, cons(cons(0, ")"), rem)), cons("#(", out))
        } else {
            xaire_format_sexp_loop(rem, cons(format_sexp(item), out))
        }
    }
}

/// Formats a reified value into its canonical native S-expression string representation.
pub fn xaire_format_sexp_reified(rv: Val) -> String {
    xaire_format_sexp_loop(vec![cons(1, rv)], None)
}

/// Picks a lowercase alphanumeric prefix absent from `flat` so placeholder symbols cannot collide with program text.
pub fn xaire_fresh_raw_prefix(flat: String, pfx: String) -> String {
    if (string_find(flat, pfx, 0) < 0) {
        pfx
    } else {
        xaire_fresh_raw_prefix(flat, concat(pfx, "x"))
    }
}

/// Replaces all occurrences of `needle` in `s` with `rep` tail-recursively.
pub fn xaire_str_replace_loop(s: String, needle: String, rep: String, pos: i64, acc: XaaeStrList) -> String {
    let hit = string_find(s, needle, pos);
    if (hit < 0) {
        bytes_concat(reverse(cons((&s[pos..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else {
        xaire_str_replace_loop(s, needle, rep, (hit + needle.len()), cons(rep, cons((&s[pos..hit] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    }
}

/// Substitutes recorded `(placeholder . raw-text)` pairs back into formatted program output.
pub fn xaire_apply_raw_subs(text: String, subs: XaaePairList<String, String>) -> String {
    if subs.is_none() {
        text
    } else {
        let pr = head(subs);
        xaire_apply_raw_subs(xaire_str_replace_loop(text, head(pr), tail(pr), 0, None), tail(subs))
    }
}

/// Iteratively replaces `(xaire-fmt-raw-tag . text)` leaves with collision-free lowercase symbols for `format-program`.
pub fn xaire_subst_raw_loop(mode: Symbol, v: Val, stk: XaaeAnyList, pfx: String, idx: i64, subs: XaaePairList<String, String>) -> Val {
    if al_eq(mode, sym("enter")) {
        if (pairp(v) && al_eq(head(v), xaire_fmt_raw_tag)) {
            let tok = concat(pfx, concat(number_to_string(idx), "z"));
            xaire_subst_raw_loop(sym("ret"), string_to_symbol(tok), stk, pfx, al_wrap((idx + 1)), cons(cons(tok, tail(v)), subs))
        } else if pairp(v) {
            let col = xaire_collect_reified_pair(v, None);
            let elems = reverse(head(col));
            let tail_2 = tail(col);
            xaire_subst_raw_loop(sym("enter"), head(elems), cons(vec![sym("list-elems"), tail(elems), None, (!tail_2.is_none()), tail_2], stk), pfx, idx, subs)
        } else if vecp(v) {
            let items = xaire_vec_to_list(v);
            if items.is_none() {
                xaire_subst_raw_loop(sym("ret"), vec![], stk, pfx, idx, subs)
            } else {
                xaire_subst_raw_loop(sym("enter"), head(items), cons(vec![sym("vec-items"), tail(items), None], stk), pfx, idx, subs)
            }
        } else {
            xaire_subst_raw_loop(sym("ret"), v, stk, pfx, idx, subs)
        }
    } else if stk.is_none() {
        (v, subs)
    } else {
        let fr = head(stk);
        let rest = tail(stk);
        let ftag = head(fr);
        if al_eq(ftag, sym("vec-items")) {
            let rem = nth(1, fr);
            let ndone = cons(v, nth(2, fr));
            if rem.is_none() {
                xaire_subst_raw_loop(sym("ret"), xaire_list_to_vec(reverse(ndone)), rest, pfx, idx, subs)
            } else {
                xaire_subst_raw_loop(sym("enter"), head(rem), cons(vec![sym("vec-items"), tail(rem), ndone], rest), pfx, idx, subs)
            }
        } else if al_eq(ftag, sym("list-elems")) {
            let rem = nth(1, fr);
            let ndone = cons(v, nth(2, fr));
            let has_tail = nth(3, fr);
            let raw_tail = nth(4, fr);
            if (!rem.is_none()) {
                xaire_subst_raw_loop(sym("enter"), head(rem), cons(vec![sym("list-elems"), tail(rem), ndone, has_tail, raw_tail], rest), pfx, idx, subs)
            } else if al_truthy(has_tail) {
                xaire_subst_raw_loop(sym("enter"), raw_tail, cons(vec![sym("list-tail"), ndone], rest), pfx, idx, subs)
            } else {
                xaire_subst_raw_loop(sym("ret"), reverse(ndone), rest, pfx, idx, subs)
            }
        } else {
            xaire_subst_raw_loop(sym("ret"), xaire_rt_append_prefix(nth(1, fr), v), rest, pfx, idx, subs)
        }
    }
}

/// Formats a reified proper list of forms via host `format-program`, preserving any opaque AIR-L heap summaries.
pub fn xaire_format_program_reified(rv: Val, has_raw: bool) -> String {
    if has_raw.is_none() {
        format_program(rv)
    } else {
        let pfx = xaire_fresh_raw_prefix(xaire_format_sexp_reified(rv), "xairerawtok");
        let (clean, subs) = xaire_subst_raw_loop(sym("enter"), rv, None, pfx, 0, None);
        xaire_apply_raw_subs(format_program(clean), subs)
    }
}

/// Runs public conversion, reader, and digest builtins on dereferenced arguments with source-style traps.
pub fn xaire_rt_text_op(rname: String, vals: XaaeAnyList, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, astk: XaaeArenaStack) -> Val {
    let hmac_p = (rname == "rt_b_hmac_sha256");
    let n = (if al_truthy(hmac_p) { 2 } else { 1 });
    let op = head(vals);
    if (!(xaire_list_len(vals) == n)) {
        (None, vec![sym("trap"), "arity", concat(rname, " expects ", n.to_string(), " args")])
    } else {
        let (okl, lv) = xaire_deref_live_href(op, dgen, agen);
        if okl.is_none() {
            (None, lv)
        } else {
            let (ok, v) = xaire_deref_mem(lv, dgen, mem);
            if ok.is_none() {
                (None, v)
            } else if (rname == "rt_b_number_to_string") {
                if numberp(v) {
                    (true, vec![xaire_wrap_arena(number_to_string(v), astk)])
                } else {
                    (None, vec![sym("trap"), "type", "Expected integer\n"])
                }
            } else if (rname == "rt_b_symbol_to_string") {
                if (v.is_none() || symbolp(v)) {
                    (true, vec![(if v.is_none() { "nil" } else { symbol_to_string(v) })])
                } else {
                    (None, vec![sym("trap"), "type", "Runtime type error\n"])
                }
            } else if ((rname == "rt_b_str") && stringp(v)) {
                (true, vec![op])
            } else if ((rname == "rt_b_str") &&
                (numberp(v) || f64p(v) || al_truthy(slicep(v)) || v.is_none() || symbolp(v))) {
                (true, vec![xaire_wrap_arena(v.to_string(), astk)])
            } else if ((rname == "rt_b_format_sexp") || (rname == "rt_b_str") || (rname == "rt_b_format_program")) {
                let (okc, err) = xaire_check_no_dead_wl(vec![op], dgen, agen);
                if okc.is_none() {
                    (None, err)
                } else {
                    let (okr, rv, has_raw) = xaire_reify_sexp_val(op, mem, dgen, agen);
                    if okr.is_none() {
                        (None, rv)
                    } else if (rname == "rt_b_format_program") {
                        if al_truthy(xaire_reify_proper_list_p(rv)) {
                            (true, vec![xaire_wrap_arena(xaire_format_program_reified(rv, has_raw), astk)])
                        } else {
                            (None, vec![sym("trap"), "type", "Expected pair\n"])
                        }
                    } else {
                        (true, vec![xaire_wrap_arena(xaire_format_sexp_reified(rv), astk)])
                    }
                }
            } else if (!stringp(v)) {
                (None, vec![sym("trap"), "type", "Expected string\n"])
            } else if (rname == "rt_b_parse_lisp") {
                let r = xaire_safe_parse_lisp(v);
                if al_truthy(xaire_err_p(r)) {
                    (None, vec![sym("trap"), "user", tail(r)])
                } else {
                    (true, vec![xaire_wrap_arena(tail(r), astk)])
                }
            } else if al_truthy(hmac_p) {
                let (ok2, s) = xaire_deref_mem(nth(1, vals), dgen, mem);
                if ok2.is_none() {
                    (None, s)
                } else if (!stringp(s)) {
                    (None, vec![sym("trap"), "type", "Expected string\n"])
                } else {
                    (true, vec![xaire_wrap_arena(hmac_sha256(v, s), astk)])
                }
            } else {
                (true, vec![xaire_wrap_arena(sha256(v), astk)])
            }
        }
    }
}

/// Uses the host fixnum operations after checking source-level arity and operand types.
pub fn xaire_rt_fx(op: String, vals: XaaeAnyList, dgen: XaaeGenSet) -> Val {
    let n = xaire_list_len(vals);
    let unary = ((n == 1) && (op == "fx-"));
    if (!(al_truthy(unary) || (n == 2))) {
        (None, vec![sym("trap"), "arity", "Arity mismatch\n"])
    } else {
        let (ok, vs) = xaire_deref_list(vals, dgen, None);
        if ok.is_none() {
            (None, vs)
        } else {
            let a = (if al_truthy(unary) { 0 } else { head(vs) });
            let b = (if al_truthy(unary) { head(vs) } else { nth(1, vs) });
            if (!(al_truthy(xaire_fixnum_p(a)) && al_truthy(xaire_fixnum_p(b)))) {
                (None, vec![sym("trap"), "type", "Expected integer\n"])
            } else if ((b == 0) && ((op == "fx/") || (op == "fxmod"))) {
                (None, vec![sym("trap"), "div0", "Division by zero\n"])
            } else {
                (true, vec![(if (op == "fx+") { al_wrap((a + b)) } else { (if (op == "fx-") { al_wrap((a - b)) } else { (if (op == "fx*") { al_wrap((a * b)) } else { (if (op == "fx/") { al_wrap(al_div(a, b)) } else { (if (op == "fxmod") { al_mod(a, b) } else { (if (op == "fx<") { (a < b) } else { (if (op == "fx>") { (a > b) } else { (if (op == "fx<=") { (a <= b) } else { (if (op == "fx>=") { (a >= b) } else { (if (op == "fx=") { (a == b) } else { (if (op == "fxand") { (a & b) } else { (if (op == "fxor") { (a | b) } else { (if (op == "fxxor") { (a ^ b) } else { (if (op == "fxshl") { al_wrap((a << (b & 63))) } else { (a >> (b & 63)) }) }) }) }) }) }) }) }) }) }) }) }) }) })])
            }
        }
    }
}

/// Maps each fixnum runtime entry point to its source-level builtin name.
pub fn xaire_rt_fx_name(rname: String) -> Val {
    if (rname == "rt_b_fx_add") {
        "fx+"
    } else if ((rname == "rt_b_fx_sub") || (rname == "rt_b_fx_sub_v")) {
        "fx-"
    } else if (rname == "rt_b_fx_mul") {
        "fx*"
    } else if (rname == "rt_b_fx_div") {
        "fx/"
    } else if (rname == "rt_b_fx_mod") {
        "fxmod"
    } else if (rname == "rt_b_fx_lt") {
        "fx<"
    } else if (rname == "rt_b_fx_gt") {
        "fx>"
    } else if (rname == "rt_b_fx_le") {
        "fx<="
    } else if (rname == "rt_b_fx_ge") {
        "fx>="
    } else if (rname == "rt_b_fx_eq") {
        "fx="
    } else if (rname == "rt_b_fxand") {
        "fxand"
    } else if (rname == "rt_b_fxor") {
        "fxor"
    } else if (rname == "rt_b_fxxor") {
        "fxxor"
    } else if (rname == "rt_b_fxshl") {
        "fxshl"
    } else if (rname == "rt_b_fxshr") {
        "fxshr"
    } else {
        None
    }
}

/// Runtime routine fallback for call.rt / tailcall.rt
// !caps: !try
pub fn xaire_call_rt(rname: String, vals: XaaeAnyList, st: XaaeState) -> Val {
    let astk = xaire_st_astk(st);
    let dgen = xaire_st_dgen(st);
    let agen = xaire_st_agen(st);
    let mem = xaire_st_mem(st);
    if ((rname == "rt_b_car") ||
        (rname == "rt_b_cdr") ||
        (rname == "rt_b_caar") ||
        (rname == "rt_b_cadr") ||
        (rname == "rt_b_cdar") ||
        (rname == "rt_b_cddr")) {
        xaire_rt_accessor(rname, vals, dgen, mem)
    } else if ((rname == "rt_b_len") || (rname == "rt_b_at") || (rname == "rt_b_elt")) {
        xaire_rt_sequence(rname, vals, dgen, mem, st)
    } else if ((rname == "rt_b_member") || (rname == "rt_b_assoc")) {
        if (xaire_list_len(vals) == 2) {
            xaire_rt_list_search(head(vals), nth(1, vals), (rname == "rt_b_assoc"), dgen, mem)
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
        }
    } else if (rname == "rt_b_append") {
        xaire_rt_append_loop(head(vals), tail(vals), None, dgen, mem, astk)
    } else if ((rname == "rt_b_map_keys") ||
        (rname == "rt_b_map_del") ||
        (rname == "rt_b_map_from_pairs") ||
        (rname == "rt_b_map_merge")) {
        xaire_rt_map_op(rname, vals, dgen, agen, mem, astk)
    } else if ((rname == "rt_b_str") ||
        (rname == "rt_b_number_to_string") ||
        (rname == "rt_b_symbol_to_string") ||
        (rname == "rt_b_format_sexp") ||
        (rname == "rt_b_format_program") ||
        (rname == "rt_b_parse_lisp") ||
        (rname == "rt_b_sha256") ||
        (rname == "rt_b_hmac_sha256")) {
        xaire_rt_text_op(rname, vals, dgen, agen, mem, astk)
    } else if (rname == "rt_b_future") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dc) = xaire_deref(nth(0, vals), dgen);
            if okd.is_none() {
                (None, dc)
            } else if (!(al_truthy(xaire_tag_head_p(dc, sym("xaire-clo"))))) {
                (None, vec![sym("trap"), "type", "rt_b_future expects closure"])
            } else {
                (true, vec![xaire_wrap_arena(xaire_mk_fut(nth(0, vals)), astk)])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_future expects 1 arg"])
        }
    } else if ((rname == "rt_b_futurep") || (rname == "rt_b_strbufp")) {
        if (xaire_list_len(vals) == 1) {
            let kind = (if (rname == "rt_b_strbufp") { "strbuf" } else { "future" });
            let (okk, res) = xaire_val_is_kind_p(head(vals), kind, dgen, mem);
            if okk.is_none() {
                (None, res)
            } else {
                (true, vec![(if al_truthy(res) { true } else { None })])
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 1 arg")])
        }
    } else if ((rname == "rt_cons_slow") || (rname == "rt_b_cons")) {
        if (xaire_list_len(vals) == 2) {
            (true, vec![xaire_wrap_arena(cons(nth(0, vals), nth(1, vals)), astk)])
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
        }
    } else if (rname == "rt_f64_box") {
        if (xaire_list_len(vals) == 1) {
            let fv = xaire_unwrap_f64(nth(0, vals));
            if f64p(fv) {
                (true, vec![xaire_wrap_arena(fv, astk)])
            } else {
                (None, vec![sym("trap"), "type", "rt_f64_box expects f64"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_f64_box expects 1 arg"])
        }
    } else if (rname == "rt_f64_unbox") {
        if (xaire_list_len(vals) == 1) {
            let (okf, fv) = xaire_rt_unbox_f64(nth(0, vals), dgen, mem);
            if okf.is_none() {
                (None, fv)
            } else {
                (true, vec![xaire_mk_f64(fv)])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_f64_unbox expects 1 arg"])
        }
    } else if ((rname == "rt_val_to_i64") || (rname == "rt_val_to_raw_i64")) {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if (!numberp(dv)) {
                (None, vec![sym("trap"), "type", concat(rname, " expects integer")])
            } else if ((dv < -9223372036854775808) || (dv > 9223372036854775807)) {
                (None, vec![
                    sym("trap"),
                    "overflow",
                    if (rname == "rt_val_to_raw_i64") {
                        "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)"
                    } else {
                        "rt_val_to_i64 integer out of i64 range"
                    }
                ])
            } else {
                (true, vec![xaire_mk_i64(dv)])
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 1 arg")])
        }
    } else if (rname == "rt_i64_to_val") {
        if (xaire_list_len(vals) == 1) {
            let iv = xaire_unwrap_int(nth(0, vals));
            if numberp(iv) {
                (true, vec![(if al_truthy(xaire_fixnum_p(iv)) { iv } else { xaire_wrap_arena(iv, astk) })])
            } else {
                (None, vec![sym("trap"), "type", "rt_i64_to_val expects i64"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_i64_to_val expects 1 arg"])
        }
    } else if (rname == "rt_w1d_in_nursery") {
        if (xaire_list_len(vals) == 1) {
            (true, vec![xaire_mk_i64(0)])
        } else {
            (None, vec![sym("trap"), "arity", "rt_w1d_in_nursery expects 1 arg"])
        }
    } else if al_truthy(string_eq_at(rname, 0, "rt_b_fx")) {
        let op = xaire_rt_fx_name(rname);
        if op.is_none() {
            (None, vec![sym("trap"), "user", concat("unknown runtime routine: ", rname)])
        } else {
            xaire_rt_fx(op, vals, dgen)
        }
    } else if ((rname == "rt_b_f64_add") ||
        (rname == "rt_b_f64_sub") ||
        (rname == "rt_b_f64_mul") ||
        (rname == "rt_b_f64_div")) {
        if (xaire_list_len(vals) == 2) {
            let (ok1, fa) = xaire_rt_unbox_f64(nth(0, vals), dgen, mem);
            if ok1.is_none() {
                (None, fa)
            } else {
                let (ok2, fb) = xaire_rt_unbox_f64(nth(1, vals), dgen, mem);
                if ok2.is_none() {
                    (None, fb)
                } else {
                    let r = (if (rname == "rt_b_f64_add") { (fa + fb) } else { (if (rname == "rt_b_f64_sub") { (fa - fb) } else { (if (rname == "rt_b_f64_mul") { (fa * fb) } else { (fa / fb) }) }) });
                    (true, vec![xaire_wrap_arena(r, astk)])
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
        }
    } else if (rname == "rt_b_f64_sqrt") {
        if (xaire_list_len(vals) == 1) {
            let (ok1, fa) = xaire_rt_unbox_f64(nth(0, vals), dgen, mem);
            if ok1.is_none() {
                (None, fa)
            } else {
                (true, vec![xaire_wrap_arena(f64sqrt(fa), astk)])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_f64_sqrt expects 1 arg"])
        }
    } else if ((rname == "rt_b_f64_lt") || (rname == "rt_b_f64_gt") || (rname == "rt_b_f64_eq")) {
        if (xaire_list_len(vals) == 2) {
            let (ok1, fa) = xaire_rt_unbox_f64(nth(0, vals), dgen, mem);
            if ok1.is_none() {
                (None, fa)
            } else {
                let (ok2, fb) = xaire_rt_unbox_f64(nth(1, vals), dgen, mem);
                if ok2.is_none() {
                    (None, fb)
                } else {
                    let res = (if (rname == "rt_b_f64_lt") { (fa < fb) } else { (if (rname == "rt_b_f64_gt") { (fa > fb) } else { (fa == fb) }) });
                    (true, vec![(if al_truthy(res) { true } else { None })])
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
        }
    } else if ((rname == "rt_add2") ||
        (rname == "rt_sub2") ||
        (rname == "rt_mul2") ||
        (rname == "rt_div2") ||
        (rname == "rt_mod2") ||
        (rname == "rt_b_add") ||
        (rname == "rt_b_sub") ||
        (rname == "rt_b_mul")) {
        xaire_rt_num_binop(rname, vals, dgen, astk, mem)
    } else if ((rname == "rt_add2_fold") || (rname == "rt_sub2_fold") || (rname == "rt_mul2_fold")) {
        xaire_rt_num_binop(xaire_rt_fold_base(rname), vals, dgen, astk, mem)
    } else if ((rname == "rt_b_lt") ||
        (rname == "rt_b_le") ||
        (rname == "rt_b_gt") ||
        (rname == "rt_b_ge") ||
        (rname == "rt_b_num_eq")) {
        xaire_rt_num_cmp(rname, vals, dgen, mem)
    } else if (rname == "rt_b_equal") {
        if (xaire_list_len(vals) == 2) {
            let (oke, eqr) = xaire_deep_equal_wl(vec![cons(nth(0, vals), nth(1, vals))], dgen, mem);
            if oke.is_none() {
                (None, eqr)
            } else {
                (true, vec![(if al_truthy(eqr) { true } else { None })])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_equal expects 2 args"])
        }
    } else if (rname == "rt_b_numberp") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if al_truthy(xaire_raw_p(dv)) {
                (true, vec![None])
            } else {
                (true, vec![(if numberp(dv) { true } else { None })])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_numberp expects 1 arg"])
        }
    } else if (rname == "rt_b_vec") {
        (true, vec![xaire_wrap_arena(xaire_list_to_vec(vals), astk)])
    } else if ((rname == "rt_b_vec_len") || (rname == "rt_b_length")) {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            let is_length = (rname == "rt_b_length");
            let is_heap_vec = if al_truthy(okd) {
                (if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) { (nth(2, dv) == 5) } else { None })
            } else {
                None
            };
            let addr = (if al_truthy(is_heap_vec) { nth(1, dv) } else { 0 });
            let hk = (if al_truthy(is_heap_vec) { xaire_href_hdr_kind(addr, mem) } else { None });
            if okd.is_none() {
                (None, dv)
            } else if vecp(dv) {
                (true, vec![dv.len()])
            } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
                (true, vec![xaire_list_len(nth(2, dv))])
            } else if (hk == 104) {
                (true, vec![xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))])
            } else if ((hk == 120) || (hk == 152)) {
                (true, vec![al_div((xaire_href_totb(addr, mem) - 8), 8)])
            } else if (al_truthy(is_length) && stringp(dv)) {
                (true, vec![dv.len()])
            } else if al_truthy(is_length) {
                xaire_rt_list_length(dv, dgen, mem, 0)
            } else {
                (None, vec![sym("trap"), "type", "rt_b_vec_len expects vec or struct"])
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 1 arg")])
        }
    } else if (rname == "rt_b_vec_ref") {
        if (xaire_list_len(vals) == 2) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if vecp(dv) {
                let (oki, idx) = xaire_resolve_idx(nth(1, vals), dv.len(), "rt_b_vec_ref");
                if oki.is_none() {
                    (None, idx)
                } else {
                    (true, vec![al_vec_ref(dv, idx)])
                }
            } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
                let fs = nth(2, dv);
                let (oki, idx) = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), "rt_b_vec_ref");
                if oki.is_none() {
                    (None, idx)
                } else {
                    (true, vec![nth(idx, fs)])
                }
            } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 5)) {
                let addr = nth(1, dv);
                let hk = xaire_href_hdr_kind(addr, mem);
                if (numberp(hk) && (hk == 104)) {
                    let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), vlen, "rt_b_vec_ref");
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        (true, vec![xaire_mem_load(mem, (addr + 16 + (idx * 8)), "val")])
                    }
                } else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
                    let nfields = al_div((xaire_href_totb(addr, mem) - 8), 8);
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), nfields, "rt_b_vec_ref");
                    if oki.is_none() {
                        (None, idx)
                    } else if (idx == 0) {
                        (true, vec![xaire_mem_load(mem, (addr + 8), "val")])
                    } else if (hk == 120) {
                        (true, vec![xaire_wrap_arena(xaire_unwrap_f64(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "f64")), astk)])
                    } else {
                        let iv = xaire_unwrap_int(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "i64"));
                        (true, vec![(if al_truthy(xaire_fixnum_p(iv)) { iv } else { xaire_wrap_arena(iv, astk) })])
                    }
                } else {
                    (None, vec![sym("trap"), "type", "rt_b_vec_ref expects vec or struct"])
                }
            } else {
                (None, vec![sym("trap"), "type", "rt_b_vec_ref expects vec or struct"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_vec_ref expects 2 args"])
        }
    } else if ((rname == "rt_b_vec_set") || (rname == "rt_fbip_vec_set")) {
        if (xaire_list_len(vals) == 3) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if vecp(dv) {
                let (oki, idx) = xaire_resolve_idx(nth(1, vals), dv.len(), rname);
                if oki.is_none() {
                    (None, idx)
                } else {
                    (true, vec![xaire_wrap_arena(vec_set(dv, idx, nth(2, vals)), astk)])
                }
            } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
                let fs = nth(2, dv);
                let (oki, idx) = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), rname);
                if oki.is_none() {
                    (None, idx)
                } else {
                    (true, vec![xaire_wrap_arena(xaire_mk_struct(nth(1, dv), xaire_list_set(fs, idx, nth(2, vals))), astk)])
                }
            } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 5)) {
                let addr = nth(1, dv);
                let hk = xaire_href_hdr_kind(addr, mem);
                if (numberp(hk) && (hk == 104)) {
                    let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), vlen, rname);
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        let nv = xaire_list_to_vec(xaire_href_vec_to_list(mem, addr, 0, vlen, None));
                        (true, vec![xaire_wrap_arena(vec_set(nv, idx, nth(2, vals)), astk)])
                    }
                } else {
                    (None, vec![sym("trap"), "type", concat(rname, " expects vec or struct")])
                }
            } else {
                (None, vec![sym("trap"), "type", concat(rname, " expects vec or struct")])
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 3 args")])
        }
    } else if (rname == "rt_b_string_eq_at") {
        xaire_rt_string_eq_at(vals, dgen, mem)
    } else if (rname == "rt_b_string_join") {
        xaire_rt_string_join(vals, dgen, mem, astk)
    } else if (rname == "rt_b_string_length") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if stringp(dv) {
                (true, vec![dv.len()])
            } else {
                (None, vec![sym("trap"), "type", "rt_b_string_length expects string"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_string_length expects 1 arg"])
        }
    } else if (rname == "rt_b_string_find") {
        xaire_rt_string_find(vals, dgen)
    } else if (rname == "rt_b_char_code_at") {
        if (xaire_list_len(vals) == 2) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if (!stringp(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_char_code_at expects string"])
            } else {
                let (oki, idx) = xaire_resolve_idx(nth(1, vals), dv.len(), "rt_b_char_code_at");
                if oki.is_none() {
                    (None, idx)
                } else {
                    (true, vec![al_at(dv, idx)])
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_char_code_at expects 2 args"])
        }
    } else if (rname == "rt_b_string_ref") {
        if (xaire_list_len(vals) == 2) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if (!stringp(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_string_ref expects string"])
            } else {
                let (okf, iv) = xaire_req_fixnum(nth(1, vals), dgen, "rt_b_string_ref");
                if okf.is_none() {
                    (None, iv)
                } else {
                    let (oki, idx) = xaire_resolve_idx(iv, dv.len(), "rt_b_string_ref");
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        (true, vec![xaire_wrap_arena(string_ref(dv, idx), astk)])
                    }
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_string_ref expects 2 args"])
        }
    } else if (rname == "rt_b_char_code") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if (!stringp(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_char_code expects string"])
            } else {
                (true, vec![(if (dv.len() == 0) { 0 } else { char_code(dv) })])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_char_code expects 1 arg"])
        }
    } else if (rname == "rt_b_substring") {
        if (xaire_list_len(vals) == 3) {
            let (okd, ds) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, ds)
            } else if (!stringp(ds)) {
                (None, vec![sym("trap"), "type", "rt_b_substring expects string"])
            } else {
                let (ok1, s0) = xaire_req_fixnum(nth(1, vals), dgen, "rt_b_substring");
                if ok1.is_none() {
                    (None, s0)
                } else {
                    let (ok2, e0) = xaire_req_fixnum(nth(2, vals), dgen, "rt_b_substring");
                    if ok2.is_none() {
                        (None, e0)
                    } else {
                        let slen = ds.len();
                        let si = xaire_clamp_str_idx(s0, slen);
                        let ei = xaire_clamp_str_idx(e0, slen);
                        (true, vec![
                            xaire_wrap_arena(if (ei <= si) {
                                ""
                            } else {
                                (&ds[si..ei] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                            }, astk)
                        ])
                    }
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_substring expects 3 args"])
        }
    } else if (rname == "rt_b_string_downcase") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if (!stringp(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_string_downcase expects string"])
            } else {
                (true, vec![xaire_wrap_arena(string_downcase(dv), astk)])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_string_downcase expects 1 arg"])
        }
    } else if (rname == "rt_b_string_to_number") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if (!stringp(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_string_to_number expects string"])
            } else {
                let iv = string_to_number(dv);
                (true, vec![(if al_truthy(xaire_fixnum_p(iv)) { iv } else { xaire_wrap_arena(iv, astk) })])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_string_to_number expects 1 arg"])
        }
    } else if (rname == "rt_b_string_to_symbol") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if (!stringp(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_string_to_symbol expects string"])
            } else {
                (true, vec![string_to_symbol(dv)])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_string_to_symbol expects 1 arg"])
        }
    } else if (rname == "rt_b_sym") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if ((!dv.is_none()) && symbolp(dv)) {
                (true, vec![dv])
            } else if stringp(dv) {
                (true, vec![string_to_symbol(dv)])
            } else if al_truthy(slicep(dv)) {
                (true, vec![string_to_symbol(slice_to_string(dv))])
            } else {
                (None, vec![sym("trap"), "type", "rt_b_sym expects symbol, string, or slice"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_sym expects 1 arg"])
        }
    } else if (rname == "rt_b_int") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if al_truthy(xaire_raw_p(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_int expects number, f64, or string"])
            } else if (numberp(dv) && (!f64p(dv))) {
                (true, vec![(if al_truthy(xaire_fixnum_p(dv)) { dv } else { xaire_wrap_arena(dv, astk) })])
            } else if stringp(dv) {
                let iv = string_to_number(dv);
                (true, vec![(if al_truthy(xaire_fixnum_p(iv)) { iv } else { xaire_wrap_arena(iv, astk) })])
            } else if f64p(dv) {
                xaire_rt_f64_to_int(dv, astk)
            } else {
                (None, vec![sym("trap"), "type", "rt_b_int expects number, f64, or string"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_int expects 1 arg"])
        }
    } else if (rname == "rt_b_f64") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else if al_truthy(xaire_raw_p(dv)) {
                (None, vec![sym("trap"), "type", "rt_b_f64 expects number or string"])
            } else if f64p(dv) {
                (true, vec![xaire_wrap_arena(dv, astk)])
            } else if numberp(dv) {
                (true, vec![xaire_wrap_arena(f64(dv), astk)])
            } else if stringp(dv) {
                (true, vec![xaire_wrap_arena(f64(dv), astk)])
            } else {
                (None, vec![sym("trap"), "type", "rt_b_f64 expects number or string"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_f64 expects 1 arg"])
        }
    } else if (rname == "rt_b_f64_to_int") {
        if (xaire_list_len(vals) == 1) {
            let (okf, fv) = xaire_rt_unbox_f64(nth(0, vals), dgen, mem);
            if okf.is_none() {
                (None, fv)
            } else {
                xaire_rt_f64_to_int(fv, astk)
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_f64_to_int expects 1 arg"])
        }
    } else if (rname == "rt_b_f64_to_str") {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_live_href(nth(0, vals), dgen, agen);
            if okd.is_none() {
                (None, dv)
            } else {
                let (okf, fv) = xaire_rt_unbox_f64(dv, dgen, mem);
                if al_truthy(okf) {
                    (true, vec![xaire_wrap_arena(f64_to_str(fv), astk)])
                } else if (al_truthy(xaire_tag_head_p(fv, sym("trap"))) && (nth(1, fv) == "type")) {
                    (None, vec![sym("trap"), "type", "Expected integer"])
                } else {
                    (None, fv)
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_f64_to_str expects 1 arg"])
        }
    } else if (rname == "rt_f64_to_str_raw") {
        if (xaire_list_len(vals) == 1) {
            let fv = xaire_unwrap_f64(nth(0, vals));
            if f64p(fv) {
                (true, vec![xaire_wrap_arena(f64_to_str(fv), astk)])
            } else {
                (None, vec![sym("trap"), "type", "rt_f64_to_str_raw expects f64"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_f64_to_str_raw expects 1 arg"])
        }
    } else if (rname == "rt_b_nth") {
        if (xaire_list_len(vals) == 2) {
            let (okf, idx) = xaire_req_fixnum(nth(0, vals), dgen, "rt_b_nth");
            if okf.is_none() {
                (None, idx)
            } else if (idx < 0) {
                (true, vec![None])
            } else {
                xaire_rt_nth_loop(idx, nth(1, vals), dgen, mem)
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_nth expects 2 args"])
        }
    } else if (rname == "rt_b_reverse") {
        if (xaire_list_len(vals) == 1) {
            let (okr, revl) = xaire_rt_reverse_loop(nth(0, vals), None, dgen, mem);
            if okr.is_none() {
                (None, revl)
            } else {
                (true, vec![xaire_wrap_arena(revl, astk)])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_reverse expects 1 arg"])
        }
    } else if ((rname == "rt_str_append2") || (rname == "rt_b_string_append")) {
        if ((rname == "rt_str_append2") && (!(xaire_list_len(vals) == 2))) {
            (None, vec![sym("trap"), "arity", "rt_str_append2 expects 2 args"])
        } else {
            let (okd, dvals) = xaire_deref_list(vals, dgen, None);
            if okd.is_none() {
                (None, dvals)
            } else if (!al_truthy(xaire_all_strs_p(dvals))) {
                (None, vec![sym("trap"), "type", concat(rname, " expects strings")])
            } else {
                (true, vec![xaire_wrap_arena(bytes_concat(dvals), astk)])
            }
        }
    } else if (rname == "rt_b_make_map") {
        if (xaire_list_len(vals) == 0) {
            (true, vec![xaire_wrap_arena(HashMap::new(), astk)])
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_make_map expects 0 args"])
        }
    } else if (rname == "rt_b_map_len") {
        if (xaire_list_len(vals) == 1) {
            let (okm, dm) = xaire_deref_live_href(nth(0, vals), dgen, agen);
            if okm.is_none() {
                (None, dm)
            } else if mapp(dm) {
                (true, vec![xaire_map_count(dm)])
            } else if (al_truthy(xaire_tag_head_p(dm, sym("xaire-href"))) && (nth(2, dm) == 5)) {
                let addr = nth(1, dm);
                let kind = xaire_href_hdr_kind(addr, mem);
                if (numberp(kind) && (kind == 168)) {
                    (true, vec![xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))])
                } else {
                    (None, vec![sym("trap"), "type", "Expected map"])
                }
            } else {
                (None, vec![sym("trap"), "type", "Expected map"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_map_len expects 1 arg"])
        }
    } else if ((rname == "rt_b_map_get") ||
        (rname == "rt_b_map_get_sym_raw") ||
        (rname == "rt_b_map_get_raw")) {
        if (xaire_list_len(vals) == 2) {
            let (okd, dm) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dm)
            } else {
                let (okc, err) = xaire_check_no_dead_wl(vec![nth(1, vals)], dgen, agen);
                if okc.is_none() {
                    (None, err)
                } else {
                    let (okd2, dk) = xaire_deref_mem(nth(1, vals), dgen, mem);
                    if okd2.is_none() {
                        (None, dk)
                    } else if (!mapp(dm)) {
                        (None, vec![sym("trap"), "type", concat(rname, " expects map")])
                    } else {
                        (true, vec![xaire_map_get_key(dm, dk, mem)])
                    }
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
        }
    } else if ((rname == "rt_b_map_has") ||
        (rname == "rt_b_map_has_sym_raw") ||
        (rname == "rt_b_map_has_raw")) {
        if (xaire_list_len(vals) == 2) {
            let (okd, dm) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dm)
            } else if (!mapp(dm)) {
                (None, vec![sym("trap"), "type", concat(rname, " expects map")])
            } else {
                let (okc, err) = xaire_check_no_dead_wl(vec![nth(1, vals)], dgen, agen);
                if okc.is_none() {
                    (None, err)
                } else {
                    let (okd2, dk) = xaire_deref_mem(nth(1, vals), dgen, mem);
                    if okd2.is_none() {
                        (None, dk)
                    } else {
                        (true, vec![(if dm.contains_key(xaire_map_key(dk, mem)) { true } else { None })])
                    }
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 2 args")])
        }
    } else if ((rname == "rt_b_map_put") || (rname == "rt_fbip_map_put")) {
        if (xaire_list_len(vals) == 3) {
            let (okd, dm) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dm)
            } else {
                let (okc, err) = xaire_check_no_dead_wl(vec![nth(1, vals)], dgen, agen);
                if okc.is_none() {
                    (None, err)
                } else {
                    let (okd2, dk) = xaire_deref_mem(nth(1, vals), dgen, mem);
                    if okd2.is_none() {
                        (None, dk)
                    } else if (!mapp(dm)) {
                        (None, vec![sym("trap"), "type", concat(rname, " expects map")])
                    } else {
                        (true, vec![xaire_wrap_arena(xaire_map_put_key(dm, dk, nth(2, vals), mem), astk)])
                    }
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(rname, " expects 3 args")])
        }
    } else if (rname == "rt_fbip_reverse") {
        if ((xaire_list_len(vals) < 1) || (xaire_list_len(vals) > 2)) {
            (None, vec![sym("trap"), "arity", "rt_fbip_reverse expects 1 or 2 args"])
        } else {
            let tail_2 = (if (xaire_list_len(vals) >= 2) { nth(1, vals) } else { None });
            let (okr, revl) = xaire_rev_append_deref(nth(0, vals), tail_2, dgen, mem);
            if okr.is_none() {
                (None, revl)
            } else {
                (true, vec![xaire_wrap_arena(revl, astk)])
            }
        }
    } else if (rname == "rt_slice_chk") {
        if (xaire_list_len(vals) == 3) {
            let (oks, rinfo) = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname);
            if oks.is_none() {
                (None, rinfo)
            } else {
                (true, vec![None])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_slice_chk expects 3 args"])
        }
    } else if (rname == "rt_str_range_to_str") {
        if (xaire_list_len(vals) == 3) {
            let (oks, rinfo) = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname);
            if oks.is_none() {
                (None, rinfo)
            } else {
                (true, vec![xaire_wrap_arena((&(nth(0, rinfo))[nth(1, rinfo)..nth(2, rinfo)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), astk)])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_str_range_to_str expects 3 args"])
        }
    } else if (rname == "rt_str_range_to_sym") {
        if (xaire_list_len(vals) == 3) {
            let (oks, rinfo) = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname);
            if oks.is_none() {
                (None, rinfo)
            } else {
                (true, vec![string_to_symbol((&(nth(0, rinfo))[nth(1, rinfo)..nth(2, rinfo)] /* approximate: byte-string sub, panics off a UTF-8 boundary */))])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_str_range_to_sym expects 3 args"])
        }
    } else if (rname == "rt_map_get_str_range") {
        if (xaire_list_len(vals) == 4) {
            let (okm, dm) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okm.is_none() {
                (None, dm)
            } else if (!mapp(dm)) {
                (None, vec![sym("trap"), "type", "rt_map_get_str_range expects map"])
            } else {
                let (oks, rinfo) = xaire_check_str_range(nth(1, vals), nth(2, vals), nth(3, vals), dgen, rname);
                if oks.is_none() {
                    (None, rinfo)
                } else {
                    (true, vec![xaire_mkv_val(dm.get((&(nth(0, rinfo))[nth(1, rinfo)..nth(2, rinfo)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))])
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_map_get_str_range expects 4 args"])
        }
    } else if (rname == "rt_str_range_eq") {
        if (xaire_list_len(vals) == 4) {
            let (oks, rinfo) = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname);
            if oks.is_none() {
                (None, rinfo)
            } else {
                let (ok4, d4) = xaire_deref(nth(3, vals), dgen);
                if ok4.is_none() {
                    (None, d4)
                } else if (stringp(d4) || al_truthy(slicep(d4))) {
                    let s4 = (if al_truthy(slicep(d4)) { slice_to_string(d4) } else { d4 });
                    (true, vec![
                        if ((&(nth(0, rinfo))[nth(1, rinfo)..nth(2, rinfo)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == s4) {
                            true
                        } else {
                            None
                        }
                    ])
                } else {
                    (true, vec![None])
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_str_range_eq expects 4 args"])
        }
    } else if (rname == "rt_b_put") {
        if (xaire_list_len(vals) == 3) {
            let (okd, coll) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, coll)
            } else if mapp(coll) {
                let (okc, err) = xaire_check_no_dead_wl(vec![nth(1, vals)], dgen, agen);
                if okc.is_none() {
                    (None, err)
                } else {
                    let (ok2, dk) = xaire_deref_mem(nth(1, vals), dgen, mem);
                    if ok2.is_none() {
                        (None, dk)
                    } else {
                        (true, vec![xaire_wrap_arena(xaire_map_put_key(coll, dk, nth(2, vals), mem), astk)])
                    }
                }
            } else if vecp(coll) {
                let (oki, idx) = xaire_resolve_idx(nth(1, vals), coll.len(), "rt_b_put");
                if oki.is_none() {
                    (None, idx)
                } else {
                    (true, vec![xaire_wrap_arena(vec_set(coll, idx, nth(2, vals)), astk)])
                }
            } else if (i64_vecp(coll) || f64_vecp(coll) || f32_vecp(coll) || i32_vecp(coll) || u8_vecp(coll)) {
                xaire_call_packed_rt(rname, cons(3, put), vals, st)
            } else {
                (None, vec![sym("trap"), "type", "rt_b_put expects map or vec"])
            }
        } else {
            (None, vec![sym("trap"), "arity", "rt_b_put expects 3 args"])
        }
    } else {
        let pspec = xaire_packed_rt_spec(rname);
        if (!pspec.is_none()) {
            xaire_call_packed_rt(rname, pspec, vals, st)
        } else {
            let bspec = xaire_byte_op(rname);
            if bspec.is_none() {
                (None, vec![sym("trap"), "user", concat("unknown runtime routine: ", rname)])
            } else {
                xaire_call_byte_op(bspec, vals, st)
            }
        }
    }
}

/// Checks that every element in a list is a host number.
pub fn xaire_all_nums_p(xs: XaaeAnyList) -> bool {
    xaire_list_every((|x: Val| -> bool {
        numberp(x)
    }), xs)
}

/// Checks that every element in a list is a host string for string concatenation routines.
pub fn xaire_all_strs_p(xs: XaaeAnyList) -> bool {
    xaire_list_every((|x: Val| -> bool {
        stringp(x)
    }), xs)
}

/// Dereferences every element of a list against `dead-gens`, trapping immediately on any dead arena object.
pub fn xaire_deref_list(xs: XaaeAnyList, dead_gens: XaaeGenSet, acc: XaaeAnyList) -> (bool, Val) {
    if xs.is_none() {
        (true, reverse(acc))
    } else {
        let (ok, dv): (bool, _) = xaire_deref(head(xs), dead_gens);
        if ok.is_none() {
            (None, dv)
        } else {
            xaire_deref_list(tail(xs), dead_gens, cons(dv, acc))
        }
    }
}

/// Check integer index (raw i64 or val int) and support negative indexing
pub fn xaire_resolve_idx(iv: Val, len_n: i64, opname: String) -> Val {
    let idx = xaire_unwrap_strict_int(iv);
    if idx.is_none() {
        (None, vec![sym("trap"), "type", concat(opname, ": index must be integer")])
    } else {
        let idx1 = (if (idx < 0) { (len_n + idx) } else { idx });
        if ((idx1 < 0) || (idx1 >= len_n)) {
            (None, vec![
                sym("trap"),
                "bounds",
                concat(opname, ": index ", concat(idx.to_string(), concat(" out of bounds [0..", concat(len_n.to_string(), ")"))))
            ])
        } else {
            (true, idx1)
        }
    }
}

/// Evaluate generic AIR-H arithmetic with the same integer/f64 split as native code.
pub fn xaire_eval_h_num_op(op: String, a: Val, b: Val, astk: XaaeArenaStack) -> Val {
    if (f64p(a) && f64p(b) && (!(op == "h.mod"))) {
        (true, xaire_boxed_f64_binop(op, a, b, astk))
    } else if ((!numberp(a)) || (!numberp(b))) {
        (None, vec![sym("trap"), "type", concat(op, ": expected integer operands")])
    } else if (op == "h.add") {
        let r = (a + b);
        (true, (if al_truthy(xaire_fixnum_p(r)) { r } else { xaire_wrap_arena(r, astk) }))
    } else if (op == "h.sub") {
        let r = (a - b);
        (true, (if al_truthy(xaire_fixnum_p(r)) { r } else { xaire_wrap_arena(r, astk) }))
    } else if (op == "h.mul") {
        let r = (a * b);
        (true, (if al_truthy(xaire_fixnum_p(r)) { r } else { xaire_wrap_arena(r, astk) }))
    } else if (op == "h.div") {
        if (b == 0) {
            (None, vec![sym("trap"), "div0", "h.div division by zero"])
        } else {
            let r = al_div(a, b);
            (true, (if al_truthy(xaire_fixnum_p(r)) { r } else { xaire_wrap_arena(r, astk) }))
        }
    } else if (op == "h.mod") {
        if (b == 0) {
            (None, vec![sym("trap"), "div0", "h.mod division by zero"])
        } else {
            let r = al_mod(a, b);
            (true, (if al_truthy(xaire_fixnum_p(r)) { r } else { xaire_wrap_arena(r, astk) }))
        }
    } else {
        (None, vec![sym("trap"), "user", concat("unknown h num op ", op)])
    }
}

/// Evaluates 61-bit wrapping fixnum arithmetic and bitwise/shift-mod-64 ops (`h.fx.*`), trapping on non-fixnums or div0.
pub fn xaire_eval_h_fx_op(op: String, a: Val, b: Val) -> Val {
    if ((!al_truthy(xaire_fixnum_p(a))) || (!al_truthy(xaire_fixnum_p(b)))) {
        (None, vec![sym("trap"), "type", concat(op, ": expected fixnum operands")])
    } else if (op == "h.fx.add") {
        (true, xaire_fx_wrap((a + b)))
    } else if (op == "h.fx.sub") {
        (true, xaire_fx_wrap((a - b)))
    } else if (op == "h.fx.mul") {
        (true, xaire_fx_wrap((a * b)))
    } else if (op == "h.fx.div") {
        if (b == 0) {
            (None, vec![sym("trap"), "div0", "h.fx.div division by zero"])
        } else {
            (true, xaire_fx_wrap(al_div(a, b)))
        }
    } else if (op == "h.fx.mod") {
        if (b == 0) {
            (None, vec![sym("trap"), "div0", "h.fx.mod division by zero"])
        } else {
            (true, xaire_fx_wrap(al_mod(a, b)))
        }
    } else if (op == "h.fx.and") {
        (true, (a & b))
    } else if (op == "h.fx.or") {
        (true, (a | b))
    } else if (op == "h.fx.xor") {
        (true, (a ^ b))
    } else if (op == "h.fx.shl") {
        (true, al_wrap((a << ((b & 63) & 63))))
    } else if (op == "h.fx.shr") {
        (true, (a >> ((b & 63) & 63)))
    } else {
        (None, vec![sym("trap"), "user", concat("unknown h.fx op ", op)])
    }
}

/// Evaluate AIR-H identity, deep equality, and fixnum or generic numeric comparisons.
pub fn xaire_eval_h_cmp(op: String, a: Val, b: Val, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> Val {
    if (op == "h.eq") {
        let res = (if (al_truthy(xaire_tag_head_p(a, sym("xaire-href"))) &&
            al_truthy(xaire_tag_head_p(b, sym("xaire-href")))) { ((nth(1, a) == nth(1, b)) && (nth(2, a) == nth(2, b))) } else { al_eq(a, b) });
        (true, xaire_mk_b1(res))
    } else if (op == "h.ne") {
        let res = (if (al_truthy(xaire_tag_head_p(a, sym("xaire-href"))) &&
            al_truthy(xaire_tag_head_p(b, sym("xaire-href")))) { ((nth(1, a) == nth(1, b)) && (nth(2, a) == nth(2, b))) } else { al_eq(a, b) });
        (true, xaire_mk_b1((!al_truthy(res))))
    } else if (op == "h.equal") {
        let (oke, eqr) = xaire_deep_equal_wl(vec![cons(a, b)], dead_gens, mem);
        if oke.is_none() {
            (None, eqr)
        } else {
            (true, xaire_mk_b1(eqr))
        }
    } else if ((op == "h.fx.eq") ||
        (op == "h.fx.lt") ||
        (op == "h.fx.le") ||
        (op == "h.fx.gt") ||
        (op == "h.fx.ge")) {
        if ((!al_truthy(xaire_fixnum_p(a))) || (!al_truthy(xaire_fixnum_p(b)))) {
            (None, vec![sym("trap"), "type", concat(op, ": expected fixnum operands")])
        } else {
            (true, xaire_mk_b1((if (op == "h.fx.eq") { (a == b) } else { (if (op == "h.fx.lt") { (a < b) } else { (if (op == "h.fx.le") { (a <= b) } else { (if (op == "h.fx.gt") { (a > b) } else { (if (op == "h.fx.ge") { (a >= b) } else { None }) }) }) }) })))
        }
    } else {
        let (oka, aa) = xaire_deref_mem(a, dead_gens, mem);
        let (okb, bb) = xaire_deref_mem(b, dead_gens, mem);
        if oka.is_none() {
            (None, aa)
        } else if okb.is_none() {
            (None, bb)
        } else if (numberp(aa) && numberp(bb)) {
            (true, xaire_mk_b1((if (op == "h.num.eq") { (aa == bb) } else { (if (op == "h.lt") { (aa < bb) } else { (if (op == "h.le") { (aa <= bb) } else { (if (op == "h.gt") { (aa > bb) } else { (if (op == "h.ge") { (aa >= bb) } else { None }) }) }) }) })))
        } else if (((op == "h.num.eq") || (op == "h.lt") || (op == "h.gt")) && f64p(aa) && f64p(bb)) {
            (true, xaire_mk_b1(xaire_boxed_f64_cmp(op, aa, bb)))
        } else {
            (None, vec![sym("trap"), "type", concat(op, ": expected integer operands")])
        }
    }
}

/// Evaluates width-masked AIR-L binary integer ops, including `l.sdiv`/`l.srem` INT64_MIN/-1
/// edge cases, 128-bit high-half multiplies (`l.mulh`/`l.umulh`), and `l.rotr32`.
pub fn xaire_eval_l_int2(op: String, a: Val, b: Val, w: i64) -> Val {
    if (op == "l.add") {
        (true, xaire_mk_int_typed((a + b), (if (w == 64) { "i64" } else { concat("i", w.to_string()) })))
    } else if (op == "l.sub") {
        (true, xaire_mk_int_typed((a - b), (if (w == 64) { "i64" } else { concat("i", w.to_string()) })))
    } else if (op == "l.mul") {
        (true, xaire_mk_int_typed((a * b), (if (w == 64) { "i64" } else { concat("i", w.to_string()) })))
    } else if (op == "l.and") {
        (true, xaire_mk_int_typed(xaire_u64_and(a, b), (if (w == 64) { "i64" } else { concat("i", w.to_string()) })))
    } else if (op == "l.or") {
        (true, xaire_mk_int_typed(xaire_u64_or(a, b), (if (w == 64) { "i64" } else { concat("i", w.to_string()) })))
    } else if (op == "l.xor") {
        (true, xaire_mk_int_typed(xaire_u64_xor(a, b), (if (w == 64) { "i64" } else { concat("i", w.to_string()) })))
    } else if (op == "l.shl") {
        let k = al_mod(b, 64);
        let res = xaire_int_wrap((xaire_uwrap(a, w) * xaire_pow2(k)), w);
        (true, xaire_mk_i64(res))
    } else if (op == "l.shr") {
        let k = al_mod(b, 64);
        let res = xaire_int_wrap(al_div(xaire_uwrap(a, w), xaire_pow2(k)), w);
        (true, xaire_mk_i64(res))
    } else if (op == "l.sar") {
        let k = al_mod(b, 64);
        let res = xaire_int_wrap(al_div(xaire_int_wrap(a, w), xaire_pow2(k)), w);
        (true, xaire_mk_i64(res))
    } else if (op == "l.sdiv") {
        let sa = xaire_int_wrap(a, w);
        let sb = xaire_int_wrap(b, w);
        let wmin = (0 - xaire_pow2((w - 1)));
        if (sb == 0) {
            (None, vec![sym("trap"), "div0", "l.sdiv division by zero"])
        } else if ((sa == wmin) && (sb == -1)) {
            (true, xaire_mk_i64(wmin))
        } else {
            (true, xaire_mk_i64(xaire_int_wrap(xaire_trunc_div(sa, sb), w)))
        }
    } else if (op == "l.srem") {
        let sa = xaire_int_wrap(a, w);
        let sb = xaire_int_wrap(b, w);
        let wmin = (0 - xaire_pow2((w - 1)));
        if (sb == 0) {
            (None, vec![sym("trap"), "div0", "l.srem division by zero"])
        } else if ((sa == wmin) && (sb == -1)) {
            (true, xaire_mk_i64(0))
        } else {
            (true, xaire_mk_i64(xaire_int_wrap(xaire_trunc_rem(sa, sb), w)))
        }
    } else if (op == "l.udiv") {
        let ua = xaire_uwrap(a, w);
        let ub = xaire_uwrap(b, w);
        if (ub == 0) {
            (None, vec![sym("trap"), "div0", "l.udiv division by zero"])
        } else {
            (true, xaire_mk_i64(xaire_int_wrap(al_div(ua, ub), w)))
        }
    } else if (op == "l.urem") {
        let ua = xaire_uwrap(a, w);
        let ub = xaire_uwrap(b, w);
        if (ub == 0) {
            (None, vec![sym("trap"), "div0", "l.urem division by zero"])
        } else {
            (true, xaire_mk_i64(xaire_int_wrap(al_mod(ua, ub), w)))
        }
    } else if (op == "l.mulh") {
        let prod = (xaire_i64_wrap(a) * xaire_i64_wrap(b));
        (true, xaire_mk_i64(xaire_i64_wrap(al_div(prod, xaire_u64_mod()))))
    } else if (op == "l.umulh") {
        let prod = (xaire_uwrap(a, 64) * xaire_uwrap(b, 64));
        (true, xaire_mk_i64(xaire_i64_wrap(al_div(prod, xaire_u64_mod()))))
    } else if (op == "l.rotr32") {
        (true, xaire_mk_i64(xaire_rotr32(a, b, w)))
    } else {
        (None, vec![sym("trap"), "user", concat("unknown l int2 op ", op)])
    }
}

/// Maps a host boxed tag-5 value (vec, struct, map, f64, typed vecs, etc.) to its Alien heap header subtag byte.
pub fn xaire_host_tag5_subtag(dv: Val) -> Val {
    if vecp(dv) {
        104
    } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
        let ki = xaire_kind_info(nth(1, dv));
        if ki.is_none() {
            104
        } else {
            nth(0, ki)
        }
    } else if mapp(dv) {
        168
    } else if f64p(dv) {
        216
    } else if al_truthy(slicep(dv)) {
        200
    } else if al_truthy(strbufp(dv)) {
        208
    } else if f64_vecp(dv) {
        56
    } else if f32_vecp(dv) {
        88
    } else if i64_vecp(dv) {
        136
    } else if i32_vecp(dv) {
        184
    } else if u8_vecp(dv) {
        248
    } else if al_truthy(pidp(dv)) {
        72
    } else if (al_truthy(futurep(dv)) || al_truthy(xaire_tag_head_p(dv, sym("xaire-fut")))) {
        176
    } else {
        None
    }
}

/// Fast-path `l.load*` over host-represented boxed values (pairs, closures, f64, vecs, strings, maps, headers at -5).
pub fn xaire_host_load_shortcut(op: String, mty: Val, base: Val, off: Val, dgen: XaaeGenSet) -> Val {
    if (!((op == "l.load") || (op == "l.load.imm") || (op == "l.load.vol"))) {
        (None, None)
    } else {
        let (okd, dv) = xaire_deref(base, dgen);
        if okd.is_none() {
            (sym("err"), dv)
        } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
            if (off == 7) {
                (true, head(dv))
            } else if (off == 15) {
                (true, tail(dv))
            } else {
                (None, None)
            }
        } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))) {
            if ((off >= 36) && (al_mod((off - 36), 8) == 0)) {
                let idx = al_div((off - 36), 8);
                let caps = nth(2, dv);
                if ((idx >= 0) && (idx < xaire_list_len(caps))) {
                    (true, nth(idx, caps))
                } else {
                    (None, None)
                }
            } else {
                (None, None)
            }
        } else if (f64p(dv) && (off == 3)) {
            (true, xaire_mk_f64(dv))
        } else if (vecp(dv) && (off == 3)) {
            (true, xaire_mk_i64(dv.len()))
        } else if (vecp(dv) && (off >= 11) && (al_mod((off - 11), 8) == 0)) {
            let idx = al_div((off - 11), 8);
            if ((idx >= 0) && (idx < dv.len())) {
                (true, al_vec_ref(dv, idx))
            } else {
                (None, None)
            }
        } else if (i64_vecp(dv) && (off == 3)) {
            (true, xaire_mk_i64(dv.len()))
        } else if (i64_vecp(dv) && (mty == "i64") && (off >= 11) && (al_mod((off - 11), 8) == 0)) {
            let idx = al_div((off - 11), 8);
            if ((idx >= 0) && (idx < dv.len())) {
                (true, xaire_mk_i64(al_vec_ref(dv, idx)))
            } else {
                (None, None)
            }
        } else if (f64_vecp(dv) && (off == 3)) {
            (true, xaire_mk_i64(dv.len()))
        } else if (f64_vecp(dv) && (mty == "f64") && (off >= 11) && (al_mod((off - 11), 8) == 0)) {
            let idx = al_div((off - 11), 8);
            if ((idx >= 0) && (idx < dv.len())) {
                (true, xaire_mk_f64(al_vec_ref(dv, idx)))
            } else {
                (None, None)
            }
        } else if (f32_vecp(dv) && (off == 3)) {
            (true, xaire_mk_i64(dv.len()))
        } else if (i32_vecp(dv) && (off == 3)) {
            (true, xaire_mk_i64(dv.len()))
        } else if (u8_vecp(dv) && (off == 3)) {
            (true, xaire_mk_i64(dv.len()))
        } else if (stringp(dv) && (off == 6)) {
            (true, xaire_mk_i64(dv.len()))
        } else if (stringp(dv) && (mty == "i8") && (off >= 14)) {
            let idx = (off - 14);
            if ((idx >= 0) && (idx < dv.len())) {
                (true, xaire_mk_int_typed(al_at(dv, idx), "i8"))
            } else if (idx == dv.len()) {
                (true, xaire_mk_int_typed(0, "i8"))
            } else {
                (None, None)
            }
        } else if (stringp(dv) && (mty == "i64") && (off >= 14) && ((off - 14) < dv.len())) {
            (true, xaire_mk_i64(xaire_str_word(dv, (off - 14), 0, 1, 0)))
        } else if (mapp(dv) && (off == 3)) {
            (true, xaire_mk_i64(xaire_map_count(dv)))
        } else if (mapp(dv) && (off == 11)) {
            if (xaire_map_count(dv) == 0) {
                (true, None)
            } else {
                (true, vec![sym("xaire-hamt-fallback")])
            }
        } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-hamt-fallback"))) && (off == 3)) {
            (true, xaire_mk_i64(4294967296))
        } else if ((al_eq(dv, true) || ((!dv.is_none()) && symbolp(dv))) && (mty == "val") && (off == 5)) {
            (true, (if al_eq(dv, true) { "t" } else { string_downcase(symbol_to_string(dv)) }))
        } else if ((!dv.is_none()) && symbolp(dv) && (off == 13)) {
            (true, xaire_mk_i64(0))
        } else if (off == -5) {
            let st5 = xaire_host_tag5_subtag(dv);
            if st5.is_none() {
                (None, None)
            } else {
                let totb = (if vecp(dv) { (16 + (dv.len() * 8)) } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) { if (nth(1, dv) == "vec") {
                    (16 + (xaire_list_len(nth(2, dv)) * 8))
                } else {
                    ((1 + xaire_list_len(nth(2, dv))) * 8)
                } } else { 16 }) });
                (true, xaire_mk_i64(((totb * 256) + st5)))
            }
        } else {
            (None, None)
        }
    }
}

/// Fast-path indexed `l.loadx` over host vectors (scale 8, disp 11) and strings (i8, scale 1, disp 14).
pub fn xaire_host_loadx_shortcut(base: Val, idx: Val, scale: Val, disp: Val, mty: Val, dgen: XaaeGenSet) -> Val {
    let (okd, dv) = xaire_deref(base, dgen);
    if okd.is_none() {
        (sym("err"), dv)
    } else if (vecp(dv) && (mty == "val") && (scale == 8) && (disp == 11) && (idx >= 0) && (idx < dv.len())) {
        (true, al_vec_ref(dv, idx))
    } else if (i64_vecp(dv) &&
        (mty == "i64") &&
        (scale == 8) &&
        (disp == 11) &&
        (idx >= 0) &&
        (idx < dv.len())) {
        (true, xaire_mk_i64(al_vec_ref(dv, idx)))
    } else if (f64_vecp(dv) &&
        (mty == "f64") &&
        (scale == 8) &&
        (disp == 11) &&
        (idx >= 0) &&
        (idx < dv.len())) {
        (true, xaire_mk_f64(al_vec_ref(dv, idx)))
    } else if (stringp(dv) &&
        (mty == "i8") &&
        (scale == 1) &&
        (disp == 14) &&
        (idx >= 0) &&
        (idx <= dv.len())) {
        (true, xaire_mk_int_typed((if (idx < dv.len()) { al_at(dv, idx) } else { 0 }), "i8"))
    } else {
        (None, None)
    }
}

/// Evaluates 64-bit overflow- and carry/borrow-flagging ops (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`, `l.add.c`, `l.sub.c`).
pub fn xaire_eval_l_ovf(op: String, a: Val, b: Val) -> Val {
    let sa = xaire_i64_wrap(a);
    let sb = xaire_i64_wrap(b);
    if (op == "l.add.ovf") {
        let sum_2 = (sa + sb);
        let res = xaire_i64_wrap(sum_2);
        (true, vec![xaire_mk_i64(res), xaire_mk_b1((!(sum_2 == res)))])
    } else if (op == "l.sub.ovf") {
        let diff = (sa - sb);
        let res = xaire_i64_wrap(diff);
        (true, vec![xaire_mk_i64(res), xaire_mk_b1((!(diff == res)))])
    } else if (op == "l.mul.ovf") {
        let prod = (sa * sb);
        let res = xaire_i64_wrap(prod);
        (true, vec![xaire_mk_i64(res), xaire_mk_b1((!(prod == res)))])
    } else if (op == "l.add.c") {
        let ua = xaire_uwrap(a, 64);
        let ub = xaire_uwrap(b, 64);
        let usum = (ua + ub);
        let carry = (usum >= xaire_u64_mod());
        (true, vec![xaire_mk_i64(xaire_i64_wrap(usum)), xaire_mk_b1(carry)])
    } else if (op == "l.sub.c") {
        let ua = xaire_uwrap(a, 64);
        let ub = xaire_uwrap(b, 64);
        let borrow = (ua < ub);
        (true, vec![xaire_mk_i64(xaire_i64_wrap((ua - ub))), xaire_mk_b1(borrow)])
    } else {
        (None, vec![sym("trap"), "user", concat("unknown ovf op ", op)])
    }
}

/// Evaluates signed and unsigned 64-bit AIR-L integer comparisons (`l.eq`..`l.uge`) returning a `b1`.
pub fn xaire_eval_l_cmp(op: String, a: Val, b: Val) -> Val {
    let sa = xaire_i64_wrap(a);
    let sb = xaire_i64_wrap(b);
    let ua = xaire_uwrap(a, 64);
    let ub = xaire_uwrap(b, 64);
    xaire_mk_b1((if (op == "l.eq") { (ua == ub) } else { (if (op == "l.ne") { (!(ua == ub)) } else { (if (op == "l.lt") { (sa < sb) } else { (if (op == "l.le") { (sa <= sb) } else { (if (op == "l.gt") { (sa > sb) } else { (if (op == "l.ge") { (sa >= sb) } else { (if (op == "l.ult") { (ua < ub) } else { (if (op == "l.ule") { (ua <= ub) } else { (if (op == "l.ugt") { (ua > ub) } else { (if (op == "l.uge") { (ua >= ub) } else { None }) }) }) }) }) }) }) }) }) }))
}

/// Evaluates AIR-L scalar IEEE-754 f64/f32 arithmetic, sqrt, exact FMA, and float/int conversions with INT64_MIN sentinel.
pub fn xaire_eval_l_float(op: String, args: XaaeAnyList, d0ty: Val) -> Val {
    let is_f32 = (d0ty == "f32");
    if (op == "l.fadd") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "l.fadd expects 2 args"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                let (ok2, b) = xaire_req_f64(nth(1, args), op);
                if ok2.is_none() {
                    (None, b)
                } else {
                    let r = (a + b);
                    (true, xaire_mk_f64((if al_truthy(is_f32) { xaire_round_f32(r) } else { r })))
                }
            }
        }
    } else if (op == "l.fsub") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "l.fsub expects 2 args"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                let (ok2, b) = xaire_req_f64(nth(1, args), op);
                if ok2.is_none() {
                    (None, b)
                } else {
                    let r = (a - b);
                    (true, xaire_mk_f64((if al_truthy(is_f32) { xaire_round_f32(r) } else { r })))
                }
            }
        }
    } else if (op == "l.fmul") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "l.fmul expects 2 args"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                let (ok2, b) = xaire_req_f64(nth(1, args), op);
                if ok2.is_none() {
                    (None, b)
                } else {
                    let r = (a * b);
                    (true, xaire_mk_f64((if al_truthy(is_f32) { xaire_round_f32(r) } else { r })))
                }
            }
        }
    } else if (op == "l.fdiv") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "l.fdiv expects 2 args"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                let (ok2, b) = xaire_req_f64(nth(1, args), op);
                if ok2.is_none() {
                    (None, b)
                } else {
                    let r = (a / b);
                    (true, xaire_mk_f64((if al_truthy(is_f32) { xaire_round_f32(r) } else { r })))
                }
            }
        }
    } else if (op == "l.fsqrt") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.fsqrt expects 1 arg"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                let r = f64sqrt(a);
                (true, xaire_mk_f64((if al_truthy(is_f32) { xaire_round_f32(r) } else { r })))
            }
        }
    } else if (op == "l.fma") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", "l.fma expects 3 args"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                let (ok2, b) = xaire_req_f64(nth(1, args), op);
                if ok2.is_none() {
                    (None, b)
                } else {
                    let (ok3, c) = xaire_req_f64(nth(2, args), op);
                    if ok3.is_none() {
                        (None, c)
                    } else {
                        let r = (if al_truthy(is_f32) { xaire_f32_fma(a, b, c) } else { xaire_f64_fma(a, b, c) });
                        (true, xaire_mk_f64(r))
                    }
                }
            }
        }
    } else if (op == "l.cvt.i64.f64") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.cvt.i64.f64 expects 1 arg"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                (true, xaire_mk_i64(xaire_cvt_f64_to_i64(a)))
            }
        }
    } else if (op == "l.cvt.f64.i64") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.cvt.f64.i64 expects 1 arg"])
        } else {
            let (ok1, a) = xaire_req_int(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                (true, xaire_mk_f64(f64(xaire_i64_wrap(a))))
            }
        }
    } else if (op == "l.cvt.f32.f64") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.cvt.f32.f64 expects 1 arg"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                (true, xaire_mk_f64(xaire_round_f32(a)))
            }
        }
    } else if (op == "l.cvt.f64.f32") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.cvt.f64.f32 expects 1 arg"])
        } else {
            let (ok1, a) = xaire_req_f64(nth(0, args), op);
            if ok1.is_none() {
                (None, a)
            } else {
                (true, xaire_mk_f64(a))
            }
        }
    } else {
        (None, vec![sym("trap"), "user", concat("unknown float op ", op)])
    }
}

/// SIMD helpers (float lanes stored as raw bits u64/u32)
/// Decodes a raw binary32 or binary64 SIMD lane bit pattern into a host f64.
pub fn xaire_simd_lane_to_f64(ety: String, bits: Val) -> f64 {
    if (ety == "f32") {
        xaire_bits32_to_f64(bits)
    } else {
        xaire_bits_to_f64(bits)
    }
}

/// Encodes a host f64 into a raw binary32 or binary64 SIMD lane bit pattern.
pub fn xaire_simd_f64_to_lane(ety: String, fv: f64) -> Val {
    if (ety == "f32") {
        xaire_f64_to_bits32(fv)
    } else {
        xaire_f64_to_bits(fv)
    }
}

/// Computes single-lane SIMD addition with binary32/binary64 float rounding or width-masked integer wrap.
pub fn xaire_simd_lane_add(ety: String, a: Val, b: Val) -> Val {
    if ((ety == "f64") || (ety == "f32")) {
        let fa = xaire_simd_lane_to_f64(ety, a);
        let fb = xaire_simd_lane_to_f64(ety, b);
        xaire_simd_f64_to_lane(ety, {
            let r = (fa + fb);
            if (ety == "f32") {
                xaire_round_f32(r)
            } else {
                r
            }
        })
    } else {
        xaire_int_wrap((a + b), xaire_type_bits(ety))
    }
}

/// Computes single-lane SIMD multiplication with binary32/binary64 float rounding or width-masked integer wrap.
pub fn xaire_simd_lane_mul(ety: String, a: Val, b: Val) -> Val {
    if ((ety == "f64") || (ety == "f32")) {
        let fa = xaire_simd_lane_to_f64(ety, a);
        let fb = xaire_simd_lane_to_f64(ety, b);
        xaire_simd_f64_to_lane(ety, {
            let r = (fa * fb);
            if (ety == "f32") {
                xaire_round_f32(r)
            } else {
                r
            }
        })
    } else {
        xaire_int_wrap((a * b), xaire_type_bits(ety))
    }
}

/// Computes single-lane SIMD fused multiply-add using exact single-rounding FMA for floats or wrapped int math.
pub fn xaire_simd_lane_fma(ety: String, a: Val, b: Val, c: Val) -> Val {
    if ((ety == "f64") || (ety == "f32")) {
        let fa = xaire_simd_lane_to_f64(ety, a);
        let fb = xaire_simd_lane_to_f64(ety, b);
        let fc = xaire_simd_lane_to_f64(ety, c);
        xaire_simd_f64_to_lane(ety, (if (ety == "f32") { xaire_f32_fma(fa, fb, fc) } else { xaire_f64_fma(fa, fb, fc) }))
    } else {
        xaire_int_wrap(((a * b) + c), xaire_type_bits(ety))
    }
}

/// Computes single-lane SIMD equality mask (all-ones bitmask on equal non-NaN lanes, 0 otherwise).
pub fn xaire_simd_lane_cmpeq(ety: String, a: Val, b: Val) -> Val {
    if ((ety == "f64") || (ety == "f32")) {
        let fa = xaire_simd_lane_to_f64(ety, a);
        let fb = xaire_simd_lane_to_f64(ety, b);
        let eqp = ((fa == fa) && ((fb == fb) && (fa == fb)));
        if al_truthy(eqp) {
            if (ety == "f32") {
                4294967295
            } else {
                bigint("18446744073709551615")
            }
        } else {
            0
        }
    } else if (a == b) {
        -1
    } else {
        0
    }
}

/// Applies a binary lane op (`v.add`, `v.mul`, `v.cmpeq`) pairwise across two SIMD lane lists.
pub fn xaire_simd_map2(op: String, ety: String, xs: XaaeAnyList, ys: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList {
    if (xs.is_none() || ys.is_none()) {
        reverse(acc)
    } else {
        let a = head(xs);
        let b = head(ys);
        let r = (if (op == "v.add") { xaire_simd_lane_add(ety, a, b) } else { (if (op == "v.mul") { xaire_simd_lane_mul(ety, a, b) } else { xaire_simd_lane_cmpeq(ety, a, b) }) });
        xaire_simd_map2(op, ety, tail(xs), tail(ys), cons(r, acc))
    }
}

/// Applies `v.or` lane-wise: integer lanes OR their width-wrapped bits, float lanes OR their raw bit patterns.
pub fn xaire_simd_or_loop(ety: Val, xs: Val, ys: Val, acc: Val) -> Val {
    if (xs.is_none() || ys.is_none()) {
        reverse(acc)
    } else {
        let r = if ((ety == "f64") || (ety == "f32")) {
            xaire_u64_or(head(xs), head(ys))
        } else {
            {
                let w = xaire_type_bits(ety);
                xaire_int_wrap(xaire_u64_or(xaire_uwrap(head(xs), w), xaire_uwrap(head(ys), w)), w)
            }
        };
        xaire_simd_or_loop(ety, tail(xs), tail(ys), cons(r, acc))
    }
}

/// Widens the n low lanes for `v.widen`: f32 bit patterns to f64 bit patterns, i32 lanes (already sign-wrapped) to i64.
pub fn xaire_simd_widen_loop(sety: Val, dety: Val, xs: Val, n: Val, acc: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        reverse(acc)
    } else {
        xaire_simd_widen_loop(sety, dety, tail(xs), (n - 1), cons(
            if (dety == "f64") {
                xaire_simd_f64_to_lane("f64", xaire_simd_lane_to_f64(sety, head(xs)))
            } else {
                head(xs)
            },
            acc
        ))
    }
}

/// Drops the first k lanes of a lane list.
pub fn xaire_simd_drop(xs: Val, k: Val) -> Val {
    if ((k <= 0) || xs.is_none()) {
        xs
    } else {
        xaire_simd_drop(tail(xs), (k - 1))
    }
}

/// Takes the first n lanes of a lane list.
pub fn xaire_simd_take(xs: Val, n: Val, acc: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        reverse(acc)
    } else {
        xaire_simd_take(tail(xs), (n - 1), cons(head(xs), acc))
    }
}

/// Applies `xaire-simd-lane-fma` element-wise across three SIMD lane lists for `v.fma`.
pub fn xaire_simd_map3(ety: String, xs: XaaeAnyList, ys: XaaeAnyList, zs: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList {
    if (xs.is_none() || ys.is_none() || zs.is_none()) {
        reverse(acc)
    } else {
        xaire_simd_map3(ety, tail(xs), tail(ys), tail(zs), cons(xaire_simd_lane_fma(ety, head(xs), head(ys), head(zs)), acc))
    }
}

/// Builds a lane list of length n filled with a single broadcast scalar value.
pub fn xaire_simd_bcast_loop<A>(n: i64, v: A, acc: Vec<A>) -> Vec<A> {
    if (n <= 0) {
        acc
    } else {
        xaire_simd_bcast_loop((n - 1), v, cons(v, acc))
    }
}

/// Loads n contiguous little-endian SIMD lanes from virtual memory (keeping float lanes as raw bits).
pub fn xaire_simd_load_loop(mem: XaaeMemMap, addr: Val, ety: String, eb: i64, i: i64, n: i64, acc: XaaeAnyList) -> XaaeAnyList {
    if (i >= n) {
        reverse(acc)
    } else {
        let raw = (if (ety == "f64") { xaire_read_bytes_le_loop(mem, (addr + (i * eb)), 0, 8, 0) } else { (if (ety == "f32") { xaire_read_bytes_le_loop(mem, (addr + (i * eb)), 0, 4, 0) } else { xaire_unwrap_int(xaire_mem_load(mem, (addr + (i * eb)), ety)) }) });
        xaire_simd_load_loop(mem, addr, ety, eb, al_wrap((i + 1)), n, cons(raw, acc))
    }
}

/// Stores SIMD lane values contiguously into virtual memory in little-endian element order.
pub fn xaire_simd_store_loop(mem: XaaeMemMap, addr: Val, ety: String, eb: i64, elems: XaaeAnyList, i: i64) -> XaaeMemMap {
    if elems.is_none() {
        mem
    } else {
        let nm = (if (ety == "f64") { xaire_write_bytes_le_loop(mem, (addr + (i * eb)), head(elems), 0, 8) } else { (if (ety == "f32") { xaire_write_bytes_le_loop(mem, (addr + (i * eb)), head(elems), 0, 4) } else { xaire_mem_store(mem, (addr + (i * eb)), ety, xaire_mk_i64(head(elems))) }) });
        xaire_simd_store_loop(nm, addr, ety, eb, tail(elems), al_wrap((i + 1)))
    }
}

/// Packs the sign/MSB bit of each SIMD lane into an integer bitmask for `v.movemask`.
pub fn xaire_simd_movemask_loop(ety: String, elems: XaaeAnyList, bit: Val, acc: Val) -> Val {
    if elems.is_none() {
        acc
    } else {
        let el = head(elems);
        let msb = (if (ety == "f64") { (xaire_uwrap(el, 64) >= xaire_i64_half()) } else { (if (ety == "f32") { (xaire_uwrap(el, 32) >= 2147483648) } else { (xaire_int_wrap(el, xaire_type_bits(ety)) < 0) }) });
        xaire_simd_movemask_loop(ety, tail(elems), (bit * 2), (if al_truthy(msb) { (acc + bit) } else { acc }))
    }
}

/// Verifies that a SIMD vector value matches an optional explicit `(vec ETY LANES)` type operand.
pub fn xaire_simd_vec_matches_mty_p(v0: XaaeAnyList, mty: Val) -> bool {
    (
        mty.is_none() ||
        (
            pairp(mty) &&
            (
                al_eq(head(mty), sym("vec")) &&
                ((nth(1, mty) == nth(1, v0)) && (nth(2, mty) == xaire_list_len(nth(2, v0))))
            )
        )
    )
}

/// Checks whether a horizontal `v.reduce` reduction operator is valid for integer or float lanes.
pub fn xaire_simd_reduce_op_ok_p(rop: String, is_fl: bool) -> bool {
    if ((rop == "add") || (rop == "mul") || (rop == "min") || (rop == "max")) {
        true
    } else if ((rop == "and") || (rop == "or") || (rop == "xor")) {
        (!al_truthy(is_fl))
    } else {
        None
    }
}

/// Horizontally reduces SIMD lanes via add, mul, min, max, and, or, or xor for `v.reduce`.
pub fn xaire_simd_reduce_loop(rop: String, ety: String, elems: XaaeAnyList, acc: Val) -> Val {
    if elems.is_none() {
        acc
    } else {
        let raw = head(elems);
        let is_fl = ((ety == "f64") || (ety == "f32"));
        let x = (if al_truthy(is_fl) { xaire_simd_lane_to_f64(ety, raw) } else { raw });
        let nxt = (if (rop == "mul") { if al_truthy(is_fl) {
            {
                let r = (acc * x);
                if (ety == "f32") {
                    xaire_round_f32(r)
                } else {
                    r
                }
            }
        } else {
            xaire_int_wrap((acc * x), xaire_type_bits(ety))
        } } else { (if (rop == "min") { (if al_truthy(is_fl) { (if (x < acc) { x } else { acc }) } else { (if (x < acc) { x } else { acc }) }) } else { (if (rop == "max") { (if al_truthy(is_fl) { (if (x > acc) { x } else { acc }) } else { (if (x > acc) { x } else { acc }) }) } else { (if (rop == "and") { xaire_int_wrap(xaire_u64_and(acc, x), xaire_type_bits(ety)) } else { (if (rop == "or") { xaire_int_wrap(xaire_u64_or(acc, x), xaire_type_bits(ety)) } else { (if (rop == "xor") { xaire_int_wrap(xaire_u64_xor(acc, x), xaire_type_bits(ety)) } else { if al_truthy(is_fl) {
            {
                let r = (acc + x);
                if (ety == "f32") {
                    xaire_round_f32(r)
                } else {
                    r
                }
            }
        } else {
            xaire_int_wrap((acc + x), xaire_type_bits(ety))
        } }) }) }) }) }) });
        xaire_simd_reduce_loop(rop, ety, tail(elems), nxt)
    }
}

/// Models baseline x86-64 ISA capabilities reported by `l.cpu.has` (avx2, fma, sse2, sse4.2, lzcnt, tzcnt, popcnt, bmi1/2).
pub fn xaire_cpu_has_p(feat: String) -> bool {
    let f = string_downcase(feat);
    (
        (f == "avx2") ||
        (
            (f == "fma") ||
            (
                (f == "sse2") ||
                (
                    (f == "sse4.2") ||
                    ((f == "lzcnt") || ((f == "tzcnt") || ((f == "popcnt") || ((f == "bmi1") || (f == "bmi2")))))
                )
            )
        )
    )
}

/// Separates an optional leading `imm-type` operand from the remaining instruction operands.
pub fn xaire_extract_mty_and_rest(args: XaaeAnyList, default_ty: Val) -> (Val, XaaeAnyList) {
    if (pairp(args) && al_eq(head(head(args)), sym("imm-type"))) {
        cons(nth(1, head(args)), tail(args))
    } else {
        cons(default_ty, args)
    }
}

/// Performs width- and representation-exact equality comparison for atomic `l.cas` (bitwise for floats, width-masked for ints).
pub fn xaire_cas_eq_p(mty: Val, cur: Val, expv: Val) -> bool {
    if (mty == "val") {
        if (al_truthy(xaire_tag_head_p(cur, sym("xaire-href"))) &&
            al_truthy(xaire_tag_head_p(expv, sym("xaire-href")))) {
            ((nth(1, cur) == nth(1, expv)) && (nth(2, cur) == nth(2, expv)))
        } else {
            al_eq(cur, expv)
        }
    } else if (mty == "f64") {
        let fc = xaire_unwrap_f64(cur);
        let fe = xaire_unwrap_f64(expv);
        (f64p(fc) && (f64p(fe) && (xaire_f64_to_bits(fc) == xaire_f64_to_bits(fe))))
    } else if (mty == "f32") {
        let fc = xaire_unwrap_f64(cur);
        let fe = xaire_unwrap_f64(expv);
        (f64p(fc) && (f64p(fe) && (xaire_f64_to_bits32(fc) == xaire_f64_to_bits32(fe))))
    } else if (mty == "b1") {
        (xaire_b1_true_p(cur) == xaire_b1_true_p(expv))
    } else {
        let w = xaire_type_bits(mty);
        let ic = xaire_unwrap_int(cur);
        let ie = xaire_unwrap_int(expv);
        (numberp(ic) && (numberp(ie) && (xaire_uwrap(ic, w) == xaire_uwrap(ie, w))))
    }
}

/// Executes AIR-L memory, heap allocation, tagging, atomic RMW/alignment, memcpy/memset (fuel-charged), and TC slot ops.
pub fn xaire_eval_l_mem(inst: XaaeAnyList, st: XaaeState) -> Val {
    let op = nth(2, inst);
    let args = nth(3, inst);
    let dsts = nth(1, inst);
    let facts = nth(4, inst);
    let d0ty = (if pairp(dsts) { nth(1, head(dsts)) } else { "i64" });
    let fn_ = xaire_st_fn(st);
    let blk = xaire_st_blk(st);
    let pc = xaire_st_pc(st);
    let env = xaire_st_env(st);
    let vt = nth(6, fn_);
    let dgen = xaire_st_dgen(st);
    let agen = xaire_st_agen(st);
    let asize = xaire_st_asize(st);
    let mem = xaire_st_mem(st);
    let hp = xaire_st_hp(st);
    let tc = xaire_st_tc(st);
    let chkf = xaire_st_chkf(st);
    let mdata = xaire_st_data(st);
    if ((op == "l.alloc") || (op == "l.alloc.fill")) {
        let need = (if (op == "l.alloc.fill") { 3 } else { 2 });
        if (xaire_list_len(args) < need) {
            (None, vec![sym("trap"), "arity", concat(op, " missing args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, sz) = xaire_req_int(nth(0, vals), op);
                if ok1.is_none() {
                    (None, sz)
                } else {
                    let (ok2, hdr) = xaire_req_int(nth(1, vals), op);
                    if ok2.is_none() {
                        (None, hdr)
                    } else if (sz < 0) {
                        (None, vec![sym("trap"), "bounds", "l.alloc negative size"])
                    } else {
                        let asz = {
                            let a = (al_div((sz + 7), 8) * 8);
                            if (a < 8) {
                                8
                            } else {
                                a
                            }
                        };
                        let words = al_div(asz, 8);
                        let fcost = (if (op == "l.alloc.fill") { (1 + words) } else { 1 });
                        if ((xaire_st_fuel(st) - fcost) < 0) {
                            (None, vec![sym("trap"), "fuel", concat(op, " fuel limit exhausted")])
                        } else {
                            let base = hp;
                            let nhp = (hp + asz);
                            let m1 = xaire_mem_store(mem, base, "i64", xaire_mk_i64(hdr));
                            let m2 = if (op == "l.alloc.fill") {
                                xaire_alloc_fill_loop(m1, base, 8, asz, nth(2, vals))
                            } else {
                                m1
                            };
                            let agen1 = if xaire_st_astk(st).is_none() {
                                agen
                            } else {
                                xaire_record_alloc_gen(agen, base, 0, asz, head(head(xaire_st_astk(st))))
                            };
                            let asize1 = map_put(asize, base, asz);
                            let res = xaire_mk_ptr(base);
                            let (ok3, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, m2, nth(1, fn_));
                            if ok3.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen1, m2, nhp, tc, fcost, asize1))
                            }
                        }
                    }
                }
            }
        }
    } else if (op == "l.tag") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "l.tag expects 2 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okb, addr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if okb.is_none() {
                    (None, addr)
                } else {
                    let tg = xaire_unwrap_int(nth(1, vals));
                    if (tg.is_none() || (tg < 0) || (tg > 7)) {
                        (None, vec![sym("trap"), "bounds", "l.tag invalid tag"])
                    } else {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_href(addr, tg)], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if (op == "l.addr") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.addr expects 1 arg"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                let (okd, dv) = xaire_deref(v0, dgen);
                if okd.is_none() {
                    (None, dv)
                } else {
                    let addr = (if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) { nth(1, dv) } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-ptr"))) { {
                        let p = nth(1, dv);
                        (p - al_mod(p, 8))
                    } } else { (if dv.is_none() { 0 } else { (if al_truthy(xaire_fixnum_p(dv)) { xaire_uwrap((dv * 8), 64) } else { 0 }) }) }) });
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_ptr(addr)], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if ((op == "l.load") ||
        (op == "l.load.imm") ||
        (op == "l.load.vol") ||
        (op == "l.load.acq") ||
        (op == "l.load.sc")) {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let mty = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects base and off")])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oko, off) = xaire_req_int(nth(1, vals), op);
                if oko.is_none() {
                    (None, off)
                } else {
                    let (okh, hres) = xaire_host_load_shortcut(op, mty, nth(0, vals), off, dgen);
                    if al_eq(okh, sym("err")) {
                        (None, hres)
                    } else if (!okh.is_none()) {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![hres], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    } else {
                        let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                        if okb.is_none() {
                            (None, baddr)
                        } else {
                            let eff = (baddr + off);
                            let w = xaire_type_bytes(mty);
                            let is_atom = ((op == "l.load.acq") || (op == "l.load.sc"));
                            let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                            if okl.is_none() {
                                (None, eff1)
                            } else if (al_truthy(is_atom) && (!(al_mod(eff, w) == 0))) {
                                (None, vec![sym("trap"), "bounds", concat(op, ": unaligned atomic access")])
                            } else {
                                let res = xaire_mem_load(mem, eff, mty);
                                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                                if ok2.is_none() {
                                    (None, nenv)
                                } else {
                                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                                }
                            }
                        }
                    }
                }
            }
        }
    } else if ((op == "l.store") || (op == "l.store.rel") || (op == "l.store.sc") || (op == "l.store.wb")) {
        let mr = xaire_extract_mty_and_rest(args, (if (op == "l.store.wb") { "val" } else { None }));
        let mty0 = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 3) {
            (None, vec![sym("trap"), "arity", concat(op, " expects base, off, val")])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let mty = (if mty0.is_none() { xaire_op_val_type(nth(2, rem), vt) } else { mty0 });
                let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if okb.is_none() {
                    (None, baddr)
                } else {
                    let (oko, off) = xaire_req_int(nth(1, vals), op);
                    if oko.is_none() {
                        (None, off)
                    } else {
                        let eff = (baddr + off);
                        let w = xaire_type_bytes(mty);
                        let is_atom = ((op == "l.store.rel") || (op == "l.store.sc"));
                        let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                        if okl.is_none() {
                            (None, eff1)
                        } else if (al_truthy(is_atom) && (!(al_mod(eff, w) == 0))) {
                            (None, vec![sym("trap"), "bounds", concat(op, ": unaligned atomic access")])
                        } else {
                            let (oks, nm) = xaire_mem_store_safe(mem, eff, mty, nth(2, vals), op);
                            if oks.is_none() {
                                (None, nm)
                            } else {
                                (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, 1, asize))
                            }
                        }
                    }
                }
            }
        }
    } else if (op == "l.loadx") {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let mty = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 2) {
            (None, vec![sym("trap"), "arity", "l.loadx expects base and idx"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oki, idx) = xaire_req_int(nth(1, vals), op);
                if oki.is_none() {
                    (None, idx)
                } else {
                    let scale = (if (xaire_list_len(vals) >= 3) { xaire_unwrap_int(nth(2, vals)) } else { 8 });
                    let disp = (if (xaire_list_len(vals) >= 4) { xaire_unwrap_int(nth(3, vals)) } else { 0 });
                    if (scale.is_none() || disp.is_none()) {
                        (None, vec![sym("trap"), "type", "l.loadx scale/disp must be integer"])
                    } else {
                        let (okh, hres) = xaire_host_loadx_shortcut(nth(0, vals), idx, scale, disp, mty, dgen);
                        if al_eq(okh, sym("err")) {
                            (None, hres)
                        } else if (!okh.is_none()) {
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![hres], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        } else {
                            let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                            if okb.is_none() {
                                (None, baddr)
                            } else {
                                let eff = (baddr + ((idx * scale) + disp));
                                let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                                if okl.is_none() {
                                    (None, eff1)
                                } else {
                                    let res = xaire_mem_load(mem, eff, mty);
                                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                                    if ok2.is_none() {
                                        (None, nenv)
                                    } else {
                                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    } else if (op == "l.storex") {
        let mr = xaire_extract_mty_and_rest(args, None);
        let mty0 = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 3) {
            (None, vec![sym("trap"), "arity", "l.storex expects base, idx, val"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if okb.is_none() {
                    (None, baddr)
                } else {
                    let (oki, idx) = xaire_req_int(nth(1, vals), op);
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        let nvals = xaire_list_len(vals);
                        let scale = (if (nvals >= 4) { xaire_unwrap_int(nth(2, vals)) } else { 8 });
                        let disp = (if (nvals >= 5) { xaire_unwrap_int(nth(3, vals)) } else { 0 });
                        let sval = head(reverse(vals));
                        let mty = (if mty0.is_none() { xaire_op_val_type(head(reverse(rem)), vt) } else { mty0 });
                        if (scale.is_none() || disp.is_none()) {
                            (None, vec![sym("trap"), "type", "l.storex scale/disp must be integer"])
                        } else {
                            let eff = (baddr + ((idx * scale) + disp));
                            let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                            if okl.is_none() {
                                (None, eff1)
                            } else {
                                let (oks, nm) = xaire_mem_store_safe(mem, eff, mty, sval, op);
                                if oks.is_none() {
                                    (None, nm)
                                } else {
                                    (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, 1, asize))
                                }
                            }
                        }
                    }
                }
            }
        }
    } else if (op == "l.cas") {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let mty = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 4) {
            (None, vec![sym("trap"), "arity", "l.cas expects base, off, old, new"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if okb.is_none() {
                    (None, baddr)
                } else {
                    let (oko, off) = xaire_req_int(nth(1, vals), op);
                    if oko.is_none() {
                        (None, off)
                    } else {
                        let eff = (baddr + off);
                        let w = xaire_type_bytes(mty);
                        let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                        if okl.is_none() {
                            (None, eff1)
                        } else if (!(al_mod(eff, w) == 0)) {
                            (None, vec![sym("trap"), "bounds", "l.cas: unaligned atomic access"])
                        } else {
                            let cur = xaire_mem_load(mem, eff, mty);
                            let expv = nth(2, vals);
                            let newv = nth(3, vals);
                            let eqp = xaire_cas_eq_p(mty, cur, expv);
                            let (oks, nm) = (if al_truthy(eqp) { xaire_mem_store_safe(mem, eff, mty, newv, op) } else { (true, mem) });
                            if oks.is_none() {
                                (None, nm)
                            } else {
                                let res = (if (xaire_list_len(dsts) == 2) { vec![cur, xaire_mk_b1(eqp)] } else { vec![cur] });
                                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, res, env, facts, chkf, dgen, nm, nth(1, fn_));
                                if ok2.is_none() {
                                    (None, nenv)
                                } else {
                                    (true, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
                                }
                            }
                        }
                    }
                }
            }
        }
    } else if ((op == "l.xchg") || (op == "l.xadd")) {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let mty = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 3) {
            (None, vec![sym("trap"), "arity", concat(op, " expects base, off, val")])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if okb.is_none() {
                    (None, baddr)
                } else {
                    let (oko, off) = xaire_req_int(nth(1, vals), op);
                    if oko.is_none() {
                        (None, off)
                    } else {
                        let eff = (baddr + off);
                        let w = xaire_type_bytes(mty);
                        let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                        if okl.is_none() {
                            (None, eff1)
                        } else if (!(al_mod(eff, w) == 0)) {
                            (None, vec![sym("trap"), "bounds", concat(op, ": unaligned atomic access")])
                        } else if (op == "l.xchg") {
                            let cur = xaire_mem_load(mem, eff, mty);
                            let arg = nth(2, vals);
                            let (oks, nm) = xaire_mem_store_safe(mem, eff, mty, arg, op);
                            if oks.is_none() {
                                (None, nm)
                            } else {
                                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![cur], env, facts, chkf, dgen, nm, nth(1, fn_));
                                if ok2.is_none() {
                                    (None, nenv)
                                } else {
                                    (true, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
                                }
                            }
                        } else {
                            let cur = xaire_mem_load(mem, eff, mty);
                            let arg = nth(2, vals);
                            let (oka, ia) = xaire_req_int(arg, op);
                            if oka.is_none() {
                                (None, ia)
                            } else {
                                let ic = xaire_unwrap_int(cur);
                                let newv = xaire_mk_int_typed(((if numberp(ic) { ic } else { 0 }) + ia), mty);
                                let (oks, nm) = xaire_mem_store_safe(mem, eff, mty, newv, op);
                                if oks.is_none() {
                                    (None, nm)
                                } else {
                                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![cur], env, facts, chkf, dgen, nm, nth(1, fn_));
                                    if ok2.is_none() {
                                        (None, nenv)
                                    } else {
                                        (true, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    } else if (op == "l.memcpy") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", "l.memcpy expects 3 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, daddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if ok1.is_none() {
                    (None, daddr)
                } else {
                    let (ok2, saddr) = xaire_base_addr(nth(1, vals), dgen, agen);
                    if ok2.is_none() {
                        (None, saddr)
                    } else {
                        let (okn, n) = xaire_req_int(nth(2, vals), op);
                        if okn.is_none() {
                            (None, n)
                        } else if (n < 0) {
                            (None, vec![sym("trap"), "bounds", "l.memcpy negative length"])
                        } else if ((xaire_st_fuel(st) - (1 + n)) < 0) {
                            (None, vec![sym("trap"), "fuel", "l.memcpy fuel limit exhausted"])
                        } else {
                            let nm = xaire_memcpy(mem, daddr, saddr, n);
                            (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, (1 + n), asize))
                        }
                    }
                }
            }
        }
    } else if (op == "l.memset") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", "l.memset expects 3 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, daddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if ok1.is_none() {
                    (None, daddr)
                } else {
                    let (okb, bv) = xaire_req_int(nth(1, vals), op);
                    if okb.is_none() {
                        (None, bv)
                    } else {
                        let (okn, n) = xaire_req_int(nth(2, vals), op);
                        if okn.is_none() {
                            (None, n)
                        } else if (n < 0) {
                            (None, vec![sym("trap"), "bounds", "l.memset negative length"])
                        } else if ((xaire_st_fuel(st) - (1 + n)) < 0) {
                            (None, vec![sym("trap"), "fuel", "l.memset fuel limit exhausted"])
                        } else {
                            let nm = xaire_memset_loop(mem, daddr, bv, 0, n);
                            (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, (1 + n), asize))
                        }
                    }
                }
            }
        }
    } else if (op == "l.tc.load") {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let mty = head(mr);
        let rem = tail(mr);
        let nrem = xaire_list_len(rem);
        let sname = (if (pairp(rem) && pairp(head(rem))) { nth(1, head(rem)) } else { "" });
        let sinfo = xaire_tc_slot_info(sname);
        let qw = xaire_tc_slot_qwords(sname);
        if sinfo.is_none() {
            (None, vec![sym("trap"), "user", concat("unknown TC slot: ", sname)])
        } else if ((!(nrem == 1)) && (!(nrem == 2))) {
            (None, vec![sym("trap"), "arity", "l.tc.load expects slot [idx]"])
        } else {
            let (ok, ivals) = xaire_eval_ops(tail(rem), env, mdata, vt);
            if ok.is_none() {
                (None, ivals)
            } else {
                let (oki, idx) = (if pairp(ivals) { xaire_req_int(head(ivals), op) } else { (true, 0) });
                if oki.is_none() {
                    (None, idx)
                } else if (pairp(ivals) && ((idx < 0) || (idx >= qw))) {
                    (None, vec![sym("trap"), "bounds", concat("l.tc.load index out of bounds for ", sname)])
                } else {
                    let key = (nth(0, sinfo) + (idx * 8));
                    let raw_v = tc.get(key);
                    let res = (if (!raw_v.is_none()) { raw_v } else { (if al_truthy(nth(1, sinfo)) { None } else { (if (mty == "val") { None } else { (if (mty == "ptr") { xaire_mk_ptr(0) } else { (if (mty == "f64") { xaire_mk_f64(f64(0)) } else { xaire_mk_i64(0) }) }) }) }) });
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if (op == "l.tc.store") {
        let mr = xaire_extract_mty_and_rest(args, None);
        let rem = tail(mr);
        let sname = (if (pairp(rem) && pairp(head(rem))) { nth(1, head(rem)) } else { "" });
        let sinfo = xaire_tc_slot_info(sname);
        let qw = xaire_tc_slot_qwords(sname);
        if sinfo.is_none() {
            (None, vec![sym("trap"), "user", concat("unknown TC slot: ", sname)])
        } else {
            let (ok, vals) = xaire_eval_ops(tail(rem), env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else if ((xaire_list_len(vals) < 1) || (xaire_list_len(vals) > 2)) {
                (None, vec![sym("trap"), "arity", "l.tc.store expects slot [idx] val"])
            } else {
                let (oki, idx) = (if (xaire_list_len(vals) == 2) { xaire_req_int(nth(0, vals), op) } else { (true, 0) });
                if oki.is_none() {
                    (None, idx)
                } else if ((xaire_list_len(vals) == 2) && ((idx < 0) || (idx >= qw))) {
                    (None, vec![sym("trap"), "bounds", concat("l.tc.store index out of bounds for ", sname)])
                } else {
                    let sv = (if (xaire_list_len(vals) == 2) { nth(1, vals) } else { nth(0, vals) });
                    let key = (nth(0, sinfo) + (idx * 8));
                    let ntc = map_put(tc, key, sv);
                    (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, mem, hp, ntc, 1, asize))
                }
            }
        }
    } else {
        (None, vec![sym("trap"), "user", concat("unhandled mem op ", op)])
    }
}

/// Initializes payload slots (from offset 8 to limit) of an `l.alloc.fill` allocation with a repeated fill value.
pub fn xaire_alloc_fill_loop(mem: XaaeMemMap, base: Val, off: Val, limit: Val, v: Val) -> XaaeMemMap {
    if (off >= limit) {
        mem
    } else {
        xaire_alloc_fill_loop(xaire_mem_store(mem, (base + off), "val", v), base, (off + 8), limit, v)
    }
}

/// Executes AIR-L SIMD vector instructions (`v.load`, `v.store`, `v.broadcast`, `v.add`, `v.mul`, `v.fma`,
/// `v.cmpeq`, `v.movemask`, `v.reduce`, `v.or`, `v.widen`, `v.extract`, and the no-op `v.zeroupper`).
pub fn xaire_eval_simd(inst: XaaeAnyList, st: XaaeState) -> Val {
    let op = nth(2, inst);
    let args = nth(3, inst);
    let dsts = nth(1, inst);
    let facts = nth(4, inst);
    let d0ty = (if pairp(dsts) { nth(1, head(dsts)) } else { None });
    let fn_ = xaire_st_fn(st);
    let blk = xaire_st_blk(st);
    let pc = xaire_st_pc(st);
    let env = xaire_st_env(st);
    let vt = nth(6, fn_);
    let dgen = xaire_st_dgen(st);
    let agen = xaire_st_agen(st);
    let mem = xaire_st_mem(st);
    let chkf = xaire_st_chkf(st);
    let mdata = xaire_st_data(st);
    if (op == "v.load") {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let vty = head(mr);
        let rem = tail(mr);
        if ((!(pairp(vty) && al_eq(head(vty), sym("vec")))) || (xaire_list_len(rem) < 2)) {
            (None, vec![sym("trap"), "type", "v.load invalid vector type or args"])
        } else {
            let ety = nth(1, vty);
            let lanes = nth(2, vty);
            let eb = xaire_type_bytes(ety);
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if okb.is_none() {
                    (None, baddr)
                } else {
                    let (oko, off) = xaire_req_int(nth(1, vals), op);
                    if oko.is_none() {
                        (None, off)
                    } else {
                        let eff = (baddr + off);
                        let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                        if okl.is_none() {
                            (None, eff1)
                        } else {
                            let elems = xaire_simd_load_loop(mem, eff, ety, eb, 0, lanes, None);
                            let res = xaire_mk_vec(ety, elems);
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    }
                }
            }
        }
    } else if (op == "v.store") {
        let mr = xaire_extract_mty_and_rest(args, None);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 3) {
            (None, vec![sym("trap"), "arity", "v.store expects base, off, vec"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else if (!(al_truthy(xaire_tag_head_p(nth(2, vals), sym("xaire-vec"))))) {
                (None, vec![sym("trap"), "type", "v.store expects vector value"])
            } else {
                let (okb, baddr) = xaire_base_addr(nth(0, vals), dgen, agen);
                if okb.is_none() {
                    (None, baddr)
                } else {
                    let (oko, off) = xaire_req_int(nth(1, vals), op);
                    if oko.is_none() {
                        (None, off)
                    } else {
                        let eff = (baddr + off);
                        let vv = nth(2, vals);
                        let ety = nth(1, vv);
                        let elems = nth(2, vv);
                        let (okl, eff1) = xaire_check_addr_live(eff, dgen, agen);
                        if okl.is_none() {
                            (None, eff1)
                        } else {
                            let nm = xaire_simd_store_loop(mem, eff, ety, xaire_type_bytes(ety), elems, 0);
                            (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, st[11], st[12], 1, st[20]))
                        }
                    }
                }
            }
        }
    } else if (op == "v.broadcast") {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let vty = head(mr);
        let rem = tail(mr);
        if ((!(pairp(vty) && al_eq(head(vty), sym("vec")))) || (xaire_list_len(rem) < 1)) {
            (None, vec![sym("trap"), "type", "v.broadcast invalid vector type or args"])
        } else {
            let ety = nth(1, vty);
            let lanes = nth(2, vty);
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else if ((ety == "f64") || (ety == "f32")) {
                let (okf, fv) = xaire_req_f64(nth(0, vals), op);
                if okf.is_none() {
                    (None, fv)
                } else {
                    let sv = xaire_simd_f64_to_lane(ety, (if (ety == "f32") { xaire_round_f32(fv) } else { fv }));
                    let res = xaire_mk_vec(ety, xaire_simd_bcast_loop(lanes, sv, None));
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            } else {
                let (oki, iv) = xaire_req_int(nth(0, vals), op);
                if oki.is_none() {
                    (None, iv)
                } else {
                    let sv = xaire_int_wrap(iv, xaire_type_bits(ety));
                    let res = xaire_mk_vec(ety, xaire_simd_bcast_loop(lanes, sv, None));
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if ((op == "v.add") || (op == "v.mul") || (op == "v.cmpeq")) {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 2 vectors")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                let v1 = nth(1, vals);
                if ((!(al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))))) ||
                    (!(al_truthy(xaire_tag_head_p(v1, sym("xaire-vec"))))) ||
                    (!(nth(1, v0) == nth(1, v1))) ||
                    (!(xaire_list_len(nth(2, v0)) == xaire_list_len(nth(2, v1))))) {
                    (None, vec![sym("trap"), "type", concat(op, " expects matching xaire-vec operands")])
                } else {
                    let ety = nth(1, v0);
                    let res = xaire_mk_vec(ety, xaire_simd_map2(op, ety, nth(2, v0), nth(2, v1), None));
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if (op == "v.fma") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", "v.fma expects 3 vectors"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                let v1 = nth(1, vals);
                let v2 = nth(2, vals);
                if ((!(al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))))) ||
                    (!(al_truthy(xaire_tag_head_p(v1, sym("xaire-vec"))))) ||
                    (!(al_truthy(xaire_tag_head_p(v2, sym("xaire-vec"))))) ||
                    (!(nth(1, v0) == nth(1, v1))) ||
                    (!(nth(1, v0) == nth(1, v2)))) {
                    (None, vec![sym("trap"), "type", "v.fma expects matching xaire-vec operands"])
                } else {
                    let ety = nth(1, v0);
                    let res = xaire_mk_vec(ety, xaire_simd_map3(ety, nth(2, v0), nth(2, v1), nth(2, v2), None));
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if (op == "v.movemask") {
        let has_ty = (pairp(args) && al_eq(head(head(args)), sym("imm-type")));
        let mty = (if al_truthy(has_ty) { nth(1, head(args)) } else { None });
        let rem = (if al_truthy(has_ty) { tail(args) } else { args });
        if (!(xaire_list_len(rem) == 1)) {
            (None, vec![sym("trap"), "arity", "v.movemask expects exactly 1 vector"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                if (!(al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))))) {
                    (None, vec![sym("trap"), "type", "v.movemask expects xaire-vec"])
                } else if (!(al_truthy(xaire_simd_vec_matches_mty_p(v0, mty)))) {
                    (None, vec![sym("trap"), "type", "v.movemask operand mismatches imm-type"])
                } else {
                    let mask = xaire_simd_movemask_loop(nth(1, v0), nth(2, v0), 1, 0);
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(mask)], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if (op == "v.reduce") {
        let has_rop = (pairp(args) && al_eq(head(head(args)), sym("imm-sym")));
        let rop = (if al_truthy(has_rop) { string_downcase(nth(1, head(args))) } else { "add" });
        let rem0 = (if al_truthy(has_rop) { tail(args) } else { args });
        let has_ty = (pairp(rem0) && al_eq(head(head(rem0)), sym("imm-type")));
        let mty = (if al_truthy(has_ty) { nth(1, head(rem0)) } else { None });
        let rem = (if al_truthy(has_ty) { tail(rem0) } else { rem0 });
        if (!(xaire_list_len(rem) == 1)) {
            (None, vec![sym("trap"), "arity", "v.reduce expects exactly 1 vector"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                if ((!(al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))))) || (nth(2, v0)).is_none()) {
                    (None, vec![sym("trap"), "type", "v.reduce expects non-empty xaire-vec"])
                } else if (!(al_truthy(xaire_simd_vec_matches_mty_p(v0, mty)))) {
                    (None, vec![sym("trap"), "type", "v.reduce operand mismatches imm-type"])
                } else {
                    let ety = nth(1, v0);
                    let es = nth(2, v0);
                    let is_fl = ((ety == "f64") || (ety == "f32"));
                    if (!(al_truthy(xaire_simd_reduce_op_ok_p(rop, is_fl)))) {
                        (None, vec![sym("trap"), "type", concat("v.reduce invalid reduction op ", rop)])
                    } else {
                        let init = (if al_truthy(is_fl) { xaire_simd_lane_to_f64(ety, head(es)) } else { head(es) });
                        let red = xaire_simd_reduce_loop(rop, ety, tail(es), init);
                        let res = (if al_truthy(is_fl) { xaire_mk_f64(red) } else { xaire_mk_int_typed(red, ety) });
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if (op == "v.or") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "v.or expects 2 vectors"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                let v1 = nth(1, vals);
                if ((!(al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))))) ||
                    (!(al_truthy(xaire_tag_head_p(v1, sym("xaire-vec"))))) ||
                    (!(nth(1, v0) == nth(1, v1))) ||
                    (!(xaire_list_len(nth(2, v0)) == xaire_list_len(nth(2, v1))))) {
                    (None, vec![sym("trap"), "type", "v.or expects matching xaire-vec operands"])
                } else {
                    let ety = nth(1, v0);
                    let res = xaire_mk_vec(ety, xaire_simd_or_loop(ety, nth(2, v0), nth(2, v1), None));
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if (op == "v.widen") {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let vty = head(mr);
        let rem = tail(mr);
        if ((!(pairp(vty) && al_eq(head(vty), sym("vec")))) || (!(xaire_list_len(rem) == 1))) {
            (None, vec![sym("trap"), "type", "v.widen invalid vector type or args"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                if ((!(al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))))) ||
                    (xaire_list_len(nth(2, v0)) < nth(2, vty))) {
                    (None, vec![sym("trap"), "type", "v.widen expects a xaire-vec with enough lanes"])
                } else {
                    let res = xaire_mk_vec(nth(1, vty), xaire_simd_widen_loop(nth(1, v0), nth(1, vty), nth(2, v0), nth(2, vty), None));
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if (op == "v.extract") {
        let mr = xaire_extract_mty_and_rest(args, d0ty);
        let rty = head(mr);
        let rem = tail(mr);
        let k_op = (if (pairp(rem) && pairp(tail(rem))) { nth(1, rem) } else { None });
        let k = (if (pairp(k_op) && al_eq(head(k_op), sym("imm-i"))) { nth(1, k_op) } else { -1 });
        if (rty.is_none() || (k < 0) || (!(xaire_list_len(rem) == 2))) {
            (None, vec![sym("trap"), "type", "v.extract expects a type, a vector and an immediate index"])
        } else {
            let (ok, vals) = xaire_eval_ops_loop(vec![head(rem)], env, mdata, vt, None);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                let ety = (if al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))) { nth(1, v0) } else { None });
                let es = (if ety.is_none() { None } else { nth(2, v0) });
                let vec_p = (pairp(rty) && al_eq(head(rty), sym("vec")));
                let m = (if al_truthy(vec_p) { nth(2, rty) } else { 1 });
                let first = (k * m);
                if (ety.is_none() || ((first + m) > xaire_list_len(es))) {
                    (None, vec![sym("trap"), "type", "v.extract lane or part out of range"])
                } else {
                    let part = xaire_simd_take(xaire_simd_drop(es, first), m, None);
                    let lane = head(part);
                    let res = (if al_truthy(vec_p) { xaire_mk_vec(ety, part) } else { (if ((ety == "f64") || (ety == "f32")) { xaire_mk_f64(xaire_simd_lane_to_f64(ety, lane)) } else { xaire_mk_int_typed(lane, ety) }) });
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if (op == "v.zeroupper") {
        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), env))
    } else {
        (None, vec![sym("trap"), "user", concat("unknown simd op ", op)])
    }
}

/// Tests whether a dereferenced scrutinee matches a parsed `switch` / `h.case` key descriptor.
pub fn xaire_match_sw_key_p(v: Val, kdesc: XaaeAnyList) -> bool {
    let ktag = head(kdesc);
    if al_eq(ktag, sym("k-int")) {
        let nv = xaire_unwrap_strict_int(v);
        (numberp(nv) && (nv == nth(1, kdesc)))
    } else if al_eq(ktag, sym("k-sym")) {
        (
            (!v.is_none()) &&
            ((!(al_eq(v, true))) && (symbolp(v) && (symbol_to_string(v) == nth(1, kdesc))))
        )
    } else if al_eq(ktag, sym("k-str")) {
        (stringp(v) && (v == nth(1, kdesc)))
    } else if al_eq(ktag, sym("k-nil")) {
        v.is_none()
    } else if al_eq(ktag, sym("k-t")) {
        al_eq(v, true)
    } else {
        None
    }
}

/// Scans `switch` / `h.case` arms in order, returning the first matching target block or trailing default `blk-ref`.
pub fn xaire_match_case_arms(v: Val, arms: XaaeAnyList, dead_gens: XaaeGenSet) -> Val {
    if arms.is_none() {
        None
    } else {
        let arm = head(arms);
        if al_eq(head(arm), sym("sw-arm")) {
            if al_truthy(xaire_match_sw_key_p(v, nth(1, arm))) {
                nth(2, arm)
            } else {
                xaire_match_case_arms(v, tail(arms), dead_gens)
            }
        } else if al_eq(head(arm), sym("blk-ref")) {
            arm
        } else {
            xaire_match_case_arms(v, tail(arms), dead_gens)
        }
    }
}

/// Checks a function's attribute list for `var-results`, indicating variable-arity multi-value return padding.
pub fn xaire_var_results_p(attrs: XaaeAnyList) -> bool {
    if attrs.is_none() {
        None
    } else if (xaire_ident_str(head(attrs)) == "var-results") {
        true
    } else {
        xaire_var_results_p(tail(attrs))
    }
}

/// Determines whether a call site should pad/truncate multi-value returns (indirect/MV/builtin calls or `var-results` callees).
pub fn xaire_call_fills_results_p(callee_fn: XaaeAnyList, st: XaaeState) -> bool {
    let ins = al_vec_ref(nth(3, xaire_st_blk(st)), xaire_st_pc(st));
    let op = nth(2, ins);
    let args = nth(3, ins);
    let rname = (if ((op == "call.rt") && pairp(args)) { nth(1, head(args)) } else { None });
    if (op == "call.clo") {
        true
    } else {
        if (op == "h.mv.call") {
            true
        } else {
            if (rname == "rt_b_funcall") {
                true
            } else {
                if (rname == "rt_b_apply") {
                    true
                } else {
                    al_or(xaire_var_results_p(nth(7, callee_fn)), || (xaire_list_len(nth(3, callee_fn)) >= 1))
                }
            }
        }
    }
}

/// Removes any existing occurrence of guard kind `k` from a pending ret-guard list before move-to-front insertion.
pub fn xaire_rg_remove(k: Val, rgs: Val, acc: Val) -> Val {
    if rgs.is_none() {
        reverse(acc)
    } else if (k == head(rgs)) {
        xaire_rg_remove(k, tail(rgs), acc)
    } else {
        xaire_rg_remove(k, tail(rgs), cons(head(rgs), acc))
    }
}

/// Inserts guard kind `k` at the front of the active frame's pending ret-guard list (preserving inner-to-outer order).
pub fn xaire_rg_add(k: Val, rgs: Val) -> Val {
    if k.is_none() {
        rgs
    } else {
        cons(k, xaire_rg_remove(k, rgs, None))
    }
}

/// Extracts the string kind from a terminator's `(attr ret-guard <kind>)` attribute, or nil when absent.
pub fn xaire_term_retguard(attrs: Val) -> Val {
    if attrs.is_none() {
        None
    } else if (pairp(head(attrs)) &&
        (xaire_ident_str(head(head(attrs))) == "ret-guard") &&
        pairp(tail(head(attrs)))) {
        let v = nth(1, head(attrs));
        if stringp(v) {
            v
        } else if symbolp(v) {
            symbol_to_string(v)
        } else {
            None
        }
    } else {
        xaire_term_retguard(tail(attrs))
    }
}

/// Records a tailcall's ret-guard kind in O(1) space on the top call-stack frame (or a single `'root-rg` frame).
pub fn xaire_push_tail_rg(rg: Val, st: Val) -> Val {
    if rg.is_none() {
        st
    } else {
        let cstk = xaire_st_cstk(st);
        let ncstk = (if cstk.is_none() { vec![vec![sym("root-rg"), None, None, None, None, -1, None, None, vec![rg]]] } else { (if al_eq(head(head(cstk)), sym("root-rg")) { {
            let fr = head(cstk);
            cons(
                vec![sym("root-rg"), None, None, None, None, -1, None, None, xaire_rg_add(rg, nth(8, fr))],
                tail(cstk)
            )
        } } else { (if al_eq(head(head(cstk)), sym("try-frame")) { {
            let fr = head(cstk);
            cons(
                vec![
                    sym("try-frame"),
                    nth(1, fr),
                    nth(2, fr),
                    nth(3, fr),
                    nth(4, fr),
                    nth(5, fr),
                    nth(6, fr),
                    nth(7, fr),
                    xaire_rg_add(rg, nth(8, fr)),
                    nth(9, fr),
                    nth(10, fr),
                    nth(11, fr)
                ],
                tail(cstk)
            )
        } } else { {
            let fr = head(cstk);
            cons(
                vec![
                    nth(0, fr),
                    nth(1, fr),
                    nth(2, fr),
                    nth(3, fr),
                    nth(4, fr),
                    nth(5, fr),
                    nth(6, fr),
                    nth(7, fr),
                    xaire_rg_add(rg, nth(8, fr))
                ],
                tail(cstk)
            )
        } }) }) });
        vec![
            st[0],
            st[1],
            st[2],
            st[3],
            ncstk,
            st[5],
            st[6],
            st[7],
            st[8],
            st[9],
            st[10],
            st[11],
            st[12],
            st[13],
            st[14],
            st[15],
            st[16],
            st[17],
            st[18],
            st[19],
            st[20],
            st[21]
        ]
    }
}

/// Checks a single return value against a pending list of ret-guard kinds in inner-to-outer order, trapping on mismatch.
pub fn xaire_check_rgs_loop(rgs: Val, v: Val, dgen: Val, mem: Val) -> Val {
    if rgs.is_none() {
        (true, true)
    } else if (head(rgs) == "any") {
        xaire_check_rgs_loop(tail(rgs), v, dgen, mem)
    } else {
        let (okm, hit) = xaire_val_is_kind_p(v, head(rgs), dgen, mem);
        if okm.is_none() {
            (None, hit)
        } else if hit.is_none() {
            (None, vec![sym("trap"), "type", concat("ret-guard failed: expected ", head(rgs))])
        } else {
            xaire_check_rgs_loop(tail(rgs), v, dgen, mem)
        }
    }
}

/// Truncates multi-value results to one value and runs any pending frame ret-guards before resuming the caller.
pub fn xaire_apply_frame_rgs(rgs: Val, rvals: Val, dgen: Val, mem: Val) -> Val {
    if rgs.is_none() {
        (true, rvals)
    } else {
        let v0 = (if pairp(rvals) { head(rvals) } else { None });
        let (ok, err) = xaire_check_rgs_loop(rgs, v0, dgen, mem);
        if ok.is_none() {
            (None, err)
        } else {
            (true, vec![v0])
        }
    }
}

/// Invokes an AIR function (with optional active closure), performing O(1) TCO frame replacement
/// on tail calls and trapping if a tail call occurs inside an active catch or arena region.
pub fn xaire_exec_call_clo(callee_fn: XaaeAnyList, arg_vals: XaaeAnyList, clo_v: Val, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    let cfid = xaire_st_cfid(st);
    let kstk = xaire_st_kstk(st);
    let astk = xaire_st_astk(st);
    if (al_truthy(is_tail) &&
        ((pairp(kstk) && (nth(0, head(kstk)) == cfid)) || (pairp(astk) && (tail(head(astk)) == cfid)))) {
        (None, vec![sym("trap"), "user", "tailcall illegal inside active catch or arena region"])
    } else {
        let fparams = nth(2, callee_fn);
        let bmap = nth(4, callee_fn);
        let entry_name = nth(5, callee_fn);
        let eblk = bmap.get(entry_name);
        let (ok, env1) = xaire_bind_params_loop(fparams, arg_vals, HashMap::new(), xaire_st_chkf(st), xaire_st_dgen(st), xaire_st_mem(st), nth(1, callee_fn));
        if ok.is_none() {
            (None, env1)
        } else {
            let (ok2, env2) = xaire_bind_params_loop(nth(2, eblk), arg_vals, env1, xaire_st_chkf(st), xaire_st_dgen(st), xaire_st_mem(st), concat(nth(1, callee_fn), ":entry"));
            if ok2.is_none() {
                (None, env2)
            } else if al_truthy(is_tail) {
                (true, vec![
                    callee_fn,
                    eblk,
                    0,
                    env2,
                    st[4],
                    kstk,
                    astk,
                    st[7],
                    st[8],
                    st[9],
                    st[10],
                    st[11],
                    st[12],
                    (st[13] - 1),
                    (st[14] + 1),
                    st[15],
                    st[16],
                    st[17],
                    st[18],
                    cfid,
                    st[20],
                    clo_v
                ])
            } else {
                let nfid = st[18];
                let ret_frame = vec![
                    xaire_st_fn(st),
                    xaire_st_blk(st),
                    al_wrap((xaire_st_pc(st) + 1)),
                    xaire_st_env(st),
                    dsts,
                    cfid,
                    xaire_st_cur_clo(st),
                    xaire_call_fills_results_p(callee_fn, st),
                    None
                ];
                (true, vec![
                    callee_fn,
                    eblk,
                    0,
                    env2,
                    cons(ret_frame, st[4]),
                    kstk,
                    astk,
                    st[7],
                    st[8],
                    st[9],
                    st[10],
                    st[11],
                    st[12],
                    (st[13] - 1),
                    (st[14] + 1),
                    st[15],
                    st[16],
                    st[17],
                    (nfid + 1),
                    nfid,
                    st[20],
                    clo_v
                ])
            }
        }
    }
}

/// Direct non-closure wrapper around `xaire-exec-call-clo` for `call`, `call.u`, `tailcall`, and `tailcall.u`.
pub fn xaire_exec_call(callee_fn: XaaeAnyList, arg_vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    xaire_exec_call_clo(callee_fn, arg_vals, None, dsts, is_tail, st)
}

/// Left-folds variadic builtin arithmetic (`+`, `-`, `*`) through two-argument runtime routines.
// !caps: !try
pub fn xaire_fold_rt_binop(rname: String, acc: Val, rest: XaaeAnyList, st: XaaeState) -> Val {
    if rest.is_none() {
        (true, vec![acc])
    } else {
        let (ok, r) = xaire_call_rt(rname, vec![acc, head(rest)], st);
        if ok.is_none() {
            (None, r)
        } else {
            xaire_fold_rt_binop(rname, head(r), tail(rest), st)
        }
    }
}

/// Puts flat alternating key/value closure arguments into acc for the first-class `map` builtin (rt_b_map_new).
// !caps: !try
pub fn xaire_map_new_loop(acc: Val, kvs: XaaeAnyList, st: XaaeState) -> Val {
    if kvs.is_none() {
        (true, vec![acc])
    } else {
        let (ok, r) = xaire_call_rt("rt_b_map_put", vec![acc, head(kvs), head(tail(kvs))], st);
        if ok.is_none() {
            (None, r)
        } else {
            xaire_map_new_loop(head(r), tail(tail(kvs)), st)
        }
    }
}

/// Translate the spelling of a first-class builtin to a packed runtime label, if it is supported.
pub fn xaire_packed_builtin_label(name: String, i: i64, acc: XaaeStrList) -> String {
    if (i >= name.len()) {
        concat("rt_b_", bytes_concat(reverse(acc)))
    } else {
        let ch = al_at(name, i);
        xaire_packed_builtin_label(name, al_wrap((i + 1)), cons(bytes_byte((if (ch == 45) { 95 } else { ch })), acc))
    }
}

/// Dispatches `__xa_b_*` first-class builtin closures inside `call.clo`.
// !caps: !try
pub fn xaire_call_builtin_vals(bname: String, vals: XaaeAnyList, st: XaaeState) -> Val {
    let dgen = xaire_st_dgen(st);
    let astk = xaire_st_astk(st);
    let mem = xaire_st_mem(st);
    if (bname == "vec") {
        xaire_call_rt("rt_b_vec", vals, st)
    } else if (bname == "map") {
        if ((xaire_list_len(vals) & 1) == 1) {
            (None, vec![sym("trap"), "user", "map expects even number of key/value arguments\n"])
        } else {
            let (ok0, r0) = xaire_call_rt("rt_b_make_map", None, st);
            if ok0.is_none() {
                (None, r0)
            } else {
                xaire_map_new_loop(head(r0), vals, st)
            }
        }
    } else if (bname == "error") {
        if vals.is_none() {
            (None, vec![sym("trap"), "user", "error"])
        } else {
            let (okf, parts) = xaire_fmt_trap_vals(vals, dgen, mem, None);
            if okf.is_none() {
                (None, parts)
            } else {
                (None, vec![sym("trap"), "user", xaire_join_sp(parts)])
            }
        }
    } else if (bname == "+") {
        if vals.is_none() {
            (true, vec![0])
        } else if tail(vals).is_none() {
            xaire_call_rt("rt_add2", vec![head(vals), 0], st)
        } else {
            xaire_fold_rt_binop("rt_add2", head(vals), tail(vals), st)
        }
    } else if (bname == "-") {
        if vals.is_none() {
            (None, vec![sym("trap"), "arity", "- expects at least 1 arg"])
        } else if tail(vals).is_none() {
            xaire_call_rt("rt_sub2", vec![0, head(vals)], st)
        } else {
            xaire_fold_rt_binop("rt_sub2", head(vals), tail(vals), st)
        }
    } else if (bname == "*") {
        if vals.is_none() {
            (true, vec![1])
        } else if tail(vals).is_none() {
            xaire_call_rt("rt_mul2", vec![head(vals), 1], st)
        } else {
            xaire_fold_rt_binop("rt_mul2", head(vals), tail(vals), st)
        }
    } else if (bname == "/") {
        xaire_call_rt("rt_div2", vals, st)
    } else if (bname == "mod") {
        xaire_call_rt("rt_mod2", vals, st)
    } else if (bname == "<") {
        xaire_call_rt("rt_b_lt", vals, st)
    } else if (bname == "<=") {
        xaire_call_rt("rt_b_le", vals, st)
    } else if (bname == ">") {
        xaire_call_rt("rt_b_gt", vals, st)
    } else if (bname == ">=") {
        xaire_call_rt("rt_b_ge", vals, st)
    } else if (bname == "=") {
        xaire_call_rt("rt_b_num_eq", vals, st)
    } else if (bname == "equal") {
        xaire_call_rt("rt_b_equal", vals, st)
    } else if (bname == "eq") {
        if (xaire_list_len(vals) == 2) {
            let (ok1, da) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if ok1.is_none() {
                (None, da)
            } else {
                let (ok2, db) = xaire_deref_mem(nth(1, vals), dgen, mem);
                if ok2.is_none() {
                    (None, db)
                } else {
                    (true, vec![
                        (if (al_truthy(xaire_tag_head_p(da, sym("xaire-href"))) &&
                            al_truthy(xaire_tag_head_p(db, sym("xaire-href")))) { (if ((nth(1, da) == nth(1, db)) && (nth(2, da) == nth(2, db))) { true } else { None }) } else { (if al_eq(da, db) { true } else { None }) })
                    ])
                }
            }
        } else {
            (None, vec![sym("trap"), "arity", "eq expects 2 args"])
        }
    } else if (bname == "cons") {
        xaire_call_rt("rt_b_cons", vals, st)
    } else if ((bname == "car") ||
        (bname == "cdr") ||
        (bname == "caar") ||
        (bname == "cadr") ||
        (bname == "cdar") ||
        (bname == "cddr")) {
        xaire_rt_accessor(concat("rt_b_", bname), vals, dgen, mem)
    } else if (bname == "list") {
        (true, vec![xaire_wrap_arena(vals, astk)])
    } else if ((bname == "not") || (bname == "null")) {
        if (xaire_list_len(vals) == 1) {
            let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
            if okd.is_none() {
                (None, dv)
            } else {
                (true, vec![(if dv.is_none() { true } else { None })])
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(bname, " expects 1 arg")])
        }
    } else if (bname == "numberp") {
        xaire_call_rt("rt_b_numberp", vals, st)
    } else if (bname == "strbufp") {
        xaire_call_rt("rt_b_strbufp", vals, st)
    } else if (bname == "strbuf-push-byte!") {
        xaire_call_rt("rt_b_strbuf_push_byte", vals, st)
    } else if (bname == "strbuf-push-str!") {
        xaire_call_rt("rt_b_strbuf_push_str", vals, st)
    } else if (bname == "strbuf-push-slice!") {
        xaire_call_rt("rt_b_strbuf_push_slice", vals, st)
    } else if (bname == "strbuf-push-i64!") {
        xaire_call_rt("rt_b_strbuf_push_i64", vals, st)
    } else if (bname == "strbuf-clear!") {
        xaire_call_rt("rt_b_strbuf_clear", vals, st)
    } else if ((bname == "pairp") ||
        (bname == "stringp") ||
        (bname == "symbolp") ||
        (bname == "vecp") ||
        (bname == "mapp") ||
        (bname == "f64p") ||
        (bname == "slicep") ||
        (bname == "functionp") ||
        (bname == "pidp") ||
        (bname == "futurep")) {
        if (xaire_list_len(vals) == 1) {
            let k = (if (bname == "functionp") { "closure" } else { (if (bname == "stringp") { "string" } else { (if (bname == "mapp") { "map" } else { (&bname[0..al_wrap((bname.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }) });
            let (okk, res) = xaire_val_is_kind_p(nth(0, vals), k, dgen, mem);
            if okk.is_none() {
                (None, res)
            } else {
                (true, vec![(if al_truthy(res) { true } else { None })])
            }
        } else {
            (None, vec![sym("trap"), "arity", concat(bname, " expects 1 arg")])
        }
    } else if (bname == "vec-len") {
        xaire_call_rt("rt_b_vec_len", vals, st)
    } else if (bname == "length") {
        xaire_call_rt("rt_b_length", vals, st)
    } else if (bname == "vec-ref") {
        xaire_call_rt("rt_b_vec_ref", vals, st)
    } else if (bname == "vec-set") {
        xaire_call_rt("rt_b_vec_set", vals, st)
    } else if ((bname == "string-eq-at") || (bname == "bytes-span-eq")) {
        xaire_call_rt("rt_b_string_eq_at", vals, st)
    } else if (bname == "string-join") {
        xaire_call_rt("rt_b_string_join", vals, st)
    } else if (bname == "string-length") {
        xaire_call_rt("rt_b_string_length", vals, st)
    } else if (bname == "string-find") {
        xaire_call_rt("rt_b_string_find", vals, st)
    } else if (bname == "string-ref") {
        xaire_call_rt("rt_b_string_ref", vals, st)
    } else if (bname == "char-code") {
        xaire_call_rt("rt_b_char_code", vals, st)
    } else if ((bname == "sub") || (bname == "substring")) {
        xaire_call_rt("rt_b_substring", vals, st)
    } else if (bname == "string-downcase") {
        xaire_call_rt("rt_b_string_downcase", vals, st)
    } else if (bname == "string-to-number") {
        xaire_call_rt("rt_b_string_to_number", vals, st)
    } else if (bname == "string-to-symbol") {
        xaire_call_rt("rt_b_string_to_symbol", vals, st)
    } else if (bname == "sym") {
        xaire_call_rt("rt_b_sym", vals, st)
    } else if (bname == "int") {
        xaire_call_rt("rt_b_int", vals, st)
    } else if (bname == "f64") {
        xaire_call_rt("rt_b_f64", vals, st)
    } else if (bname == "f64->int") {
        xaire_call_rt("rt_b_f64_to_int", vals, st)
    } else if (bname == "f64->str") {
        xaire_call_rt("rt_b_f64_to_str", vals, st)
    } else if (bname == "nth") {
        xaire_call_rt("rt_b_nth", vals, st)
    } else if ((bname == "char-code-at") || (bname == "byte")) {
        xaire_call_rt("rt_b_char_code_at", vals, st)
    } else if ((bname == "cat") || (bname == "string-append")) {
        xaire_call_rt("rt_b_string_append", vals, st)
    } else if (bname == "make-map") {
        xaire_call_rt("rt_b_make_map", vals, st)
    } else if (bname == "map-len") {
        xaire_call_rt("rt_b_map_len", vals, st)
    } else if ((bname == "get") || (bname == "map-get")) {
        xaire_call_rt("rt_b_map_get", vals, st)
    } else if ((bname == "has") || (bname == "map-has")) {
        xaire_call_rt("rt_b_map_has", vals, st)
    } else if (bname == "map-put") {
        xaire_call_rt("rt_b_map_put", vals, st)
    } else if (bname == "put") {
        xaire_call_rt("rt_b_put", vals, st)
    } else if (bname == "len") {
        xaire_call_rt("rt_b_len", vals, st)
    } else if (bname == "at") {
        xaire_call_rt("rt_b_at", vals, st)
    } else if (bname == "elt") {
        xaire_call_rt("rt_b_elt", vals, st)
    } else if (bname == "append") {
        xaire_call_rt("rt_b_append", vals, st)
    } else if (bname == "assoc") {
        xaire_call_rt("rt_b_assoc", vals, st)
    } else if (bname == "member") {
        xaire_call_rt("rt_b_member", vals, st)
    } else if (bname == "map-keys") {
        xaire_call_rt("rt_b_map_keys", vals, st)
    } else if ((bname == "del") || (bname == "map-del")) {
        xaire_call_rt("rt_b_map_del", vals, st)
    } else if (bname == "map-from-pairs") {
        xaire_call_rt("rt_b_map_from_pairs", vals, st)
    } else if (bname == "map-merge") {
        xaire_call_rt("rt_b_map_merge", vals, st)
    } else if (bname == "str") {
        xaire_call_rt("rt_b_str", vals, st)
    } else if (bname == "format-sexp") {
        xaire_call_rt("rt_b_format_sexp", vals, st)
    } else if (bname == "format-program") {
        xaire_call_rt("rt_b_format_program", vals, st)
    } else if (bname == "parse-lisp") {
        xaire_call_rt("rt_b_parse_lisp", vals, st)
    } else if (bname == "number-to-string") {
        xaire_call_rt("rt_b_number_to_string", vals, st)
    } else if (bname == "symbol-to-string") {
        xaire_call_rt("rt_b_symbol_to_string", vals, st)
    } else if (bname == "sha256") {
        xaire_call_rt("rt_b_sha256", vals, st)
    } else if (bname == "hmac-sha256") {
        xaire_call_rt("rt_b_hmac_sha256", vals, st)
    } else if ((bname == "fx+") ||
        (bname == "fx-") ||
        (bname == "fx*") ||
        (bname == "fx/") ||
        (bname == "fxmod") ||
        (bname == "fx<") ||
        (bname == "fx>") ||
        (bname == "fx<=") ||
        (bname == "fx>=") ||
        (bname == "fx=") ||
        (bname == "fxand") ||
        (bname == "fxor") ||
        (bname == "fxxor") ||
        (bname == "fxshl") ||
        (bname == "fxshr")) {
        xaire_rt_fx(bname, vals, dgen)
    } else if (bname == "f64+") {
        xaire_call_rt("rt_b_f64_add", vals, st)
    } else if (bname == "f64-") {
        xaire_call_rt("rt_b_f64_sub", vals, st)
    } else if (bname == "f64*") {
        xaire_call_rt("rt_b_f64_mul", vals, st)
    } else if (bname == "f64/") {
        xaire_call_rt("rt_b_f64_div", vals, st)
    } else if (bname == "f64<") {
        xaire_call_rt("rt_b_f64_lt", vals, st)
    } else if (bname == "f64>") {
        xaire_call_rt("rt_b_f64_gt", vals, st)
    } else if (bname == "f64=") {
        xaire_call_rt("rt_b_f64_eq", vals, st)
    } else if (bname == "f64sqrt") {
        xaire_call_rt("rt_b_f64_sqrt", vals, st)
    } else if (bname == "reverse") {
        xaire_call_rt("rt_b_reverse", vals, st)
    } else {
        let rname = xaire_packed_builtin_label(bname, 0, None);
        let pspec = xaire_packed_rt_spec(rname);
        if (!pspec.is_none()) {
            xaire_call_packed_rt(rname, pspec, vals, st)
        } else {
            let bspec = xaire_byte_op(bname);
            if bspec.is_none() {
                (sym("unknown"), None)
            } else {
                xaire_call_byte_op(bspec, vals, st)
            }
        }
    }
}

/// AIR SSA identifiers are strings. Symbol keys keep the result-count
/// tables separate from every identifier the parser can introduce.
pub fn xaire_save_result_count(env: XaaeEnvMap, kind: Symbol, name: String, count: Val) -> XaaeEnvMap {
    let counts = al_map_get_or(env, kind, HashMap::new());
    map_put(env, kind, map_put(counts, name, count))
}

/// Looks up a recorded dynamic multi-value result count from an environment's symbol-keyed table.
pub fn xaire_read_result_count(env: XaaeEnvMap, kind: Symbol, name: String) -> Val {
    let counts = env.get(kind);
    if counts.is_none() {
        None
    } else {
        counts.get(name)
    }
}

/// Records the actual returned MV count for multi-destination calls so downstream `catch-result-count` attrs preserve arity.
pub fn xaire_save_call_result_count(dsts: XaaeAnyList, rvals: XaaeAnyList, env: XaaeEnvMap) -> XaaeEnvMap {
    if (dsts.is_none() || tail(dsts).is_none()) {
        env
    } else {
        xaire_save_result_count(env, sym("xaire-call-results"), nth(0, head(dsts)), xaire_list_len(rvals))
    }
}

/// Returns engine state with its Thread Context slot map replaced, preserving all other fields.
// local
fn xaire_st_with_tc(st: XaaeState, ntc: XaaeMemMap) -> XaaeState {
    vec![
        st[0],
        st[1],
        st[2],
        st[3],
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        st[9],
        st[10],
        st[11],
        ntc,
        st[13],
        st[14],
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        st[20],
        st[21]
    ]
}

/// Scans a block's instruction vector for `l.clo.self` so `call.clo` distinguishes capture-loading lambdas from legacy arg-prepended ones.
pub fn xaire_insts_has_clo_self_p(insts: XaaeAnyVec, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if (nth(2, al_vec_ref(insts, i)) == "l.clo.self") {
        true
    } else {
        xaire_insts_has_clo_self_p(insts, al_wrap((i + 1)), n)
    }
}

/// Checks whether a parsed AIR function's entry block accesses its closure via `l.clo.self`.
pub fn xaire_fn_uses_clo_self_p(fn_: XaaeAnyList) -> bool {
    let eblk = (nth(4, fn_)).get(nth(5, fn_));
    if eblk.is_none() {
        None
    } else {
        let insts = nth(3, eblk);
        xaire_insts_has_clo_self_p(insts, 0, insts.len())
    }
}

/// Extracts the string error payload from a `(trap kind msg)` tuple for `xa-try`'s `#(err msg)` result.
pub fn xaire_trap_err_msg(trap_res: XaaeAnyList) -> String {
    let m = nth(2, trap_res);
    if stringp(m) {
        m
    } else {
        xaire_format_val(m)
    }
}

/// Walks the call stack to locate the nearest enclosing `'try-frame` and its outer remainder.
pub fn xaire_find_try_frame(cstk: XaaeAnyList) -> Val {
    if cstk.is_none() {
        (None, None)
    } else if al_eq(head(head(cstk)), sym("try-frame")) {
        (head(cstk), tail(cstk))
    } else {
        xaire_find_try_frame(tail(cstk))
    }
}

/// Restores saved caller state from a `'try-frame` while preserving live heap, TC, fuel, and cycle updates.
pub fn xaire_restore_try_st(tf: XaaeAnyList, outer_cstk: XaaeAnyList, nastk: XaaeArenaStack, ndgen: XaaeGenSet, st: XaaeState) -> XaaeState {
    vec![
        nth(1, tf),
        nth(2, tf),
        nth(3, tf),
        nth(4, tf),
        outer_cstk,
        nth(10, tf),
        nastk,
        xaire_st_ngen(st),
        ndgen,
        xaire_st_agen(st),
        xaire_st_mem(st),
        xaire_st_hp(st),
        xaire_st_tc(st),
        xaire_st_fuel(st),
        xaire_st_cyc(st),
        xaire_st_data(st),
        xaire_st_fmap(st),
        xaire_st_chkf(st),
        xaire_st_nfid(st),
        nth(5, tf),
        xaire_st_asize(st),
        nth(6, tf)
    ]
}

/// Unwinds arenas to a specific `'try-frame`'s saved depth and delivers `#(err msg)` to its continuation.
pub fn xaire_unwind_trap_frame(trap_res: XaaeAnyList, tf: XaaeAnyList, outer_cstk: XaaeAnyList, st: XaaeState) -> Val {
    let ua = xaire_unwind_arenas_to(xaire_st_astk(st), nth(11, tf), xaire_st_dgen(st));
    let nastk = head(ua);
    let ndgen = tail(ua);
    let st_out = xaire_restore_try_st(tf, outer_cstk, nastk, ndgen, st);
    let err_vec = xaire_wrap_arena(vec![sym("err"), xaire_trap_err_msg(trap_res)], nastk);
    xaire_return_rvals(vec![err_vec], nth(7, tf), nth(9, tf), st_out)
}

/// Catches non-fuel `'trap` outcomes into the nearest enclosing `'try-frame`; passes through `'done`, `'fact-fail`, `"fuel"`, and uncaught traps.
pub fn xaire_unwind_trap(res: XaaeAnyList, st: XaaeState) -> Val {
    if (pairp(res) && al_eq(head(res), sym("trap")) && (!(nth(1, res) == "fuel"))) {
        let (tf, outer_cstk) = xaire_find_try_frame(xaire_st_cstk(st));
        if tf.is_none() {
            (None, res)
        } else {
            xaire_unwind_trap_frame(res, tf, outer_cstk, st)
        }
    } else {
        (None, res)
    }
}

/// Delivers runtime/builtin return values to the current call's destinations, or directly
/// to the caller frame (popping stale catches and unwinding `'try-frame` boundaries) on tail calls.
pub fn xaire_return_rvals(rvals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    let fn_ = xaire_st_fn(st);
    let blk = xaire_st_blk(st);
    let pc = xaire_st_pc(st);
    let env = xaire_st_env(st);
    let dgen = xaire_st_dgen(st);
    let mem = xaire_st_mem(st);
    let chkf = xaire_st_chkf(st);
    if (!al_truthy(is_tail)) {
        let ins = al_vec_ref(nth(3, blk), pc);
        let facts = nth(4, ins);
        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, xaire_fit_mv_vals(rvals, xaire_list_len(dsts), None), xaire_save_call_result_count(dsts, rvals, env), facts, chkf, dgen, mem, nth(1, fn_));
        if ok2.is_none() {
            xaire_unwind_trap(nenv, st)
        } else {
            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
        }
    } else {
        let cstk = xaire_st_cstk(st);
        if cstk.is_none() {
            (None, cons(sym("done"), xaire_reify_mem_list(rvals, mem, dgen, None)))
        } else {
            let fr = head(cstk);
            let rgs = nth(8, fr);
            let (okrg, rvals1) = xaire_apply_frame_rgs(rgs, rvals, dgen, mem);
            if al_eq(head(fr), sym("try-frame")) {
                if okrg.is_none() {
                    xaire_unwind_trap_frame(rvals1, fr, tail(cstk), st)
                } else {
                    let ua = xaire_unwind_arenas_to(xaire_st_astk(st), nth(11, fr), dgen);
                    let nastk = head(ua);
                    let ndgen = tail(ua);
                    let st_out = xaire_restore_try_st(fr, tail(cstk), nastk, ndgen, st);
                    let v0 = (if pairp(rvals1) { head(rvals1) } else { None });
                    let ok_vec = xaire_wrap_arena(vec![sym("ok"), v0], nastk);
                    xaire_return_rvals(vec![ok_vec], nth(7, fr), nth(9, fr), st_out)
                }
            } else if okrg.is_none() {
                xaire_unwind_trap(rvals1, st)
            } else if al_eq(head(fr), sym("root-rg")) {
                (None, cons(sym("done"), xaire_reify_mem_list(rvals1, mem, dgen, None)))
            } else {
                let rfn = nth(0, fr);
                let rblk = nth(1, fr);
                let rpc = nth(2, fr);
                let renv = nth(3, fr);
                let rdsts = nth(4, fr);
                let rfid = nth(5, fr);
                let rclo = nth(6, fr);
                let nkstk = xaire_drop_catches_for_frame(xaire_st_kstk(st), rfid);
                let rins = al_vec_ref(nth(3, rblk), al_wrap((rpc - 1)));
                let rfacts = nth(4, rins);
                let (ok2, nenv) = if rdsts.is_none() {
    (true, renv)
} else {
    xaire_bind_dsts_loop(rdsts, if al_truthy(nth(7, fr)) {
        xaire_fit_mv_vals(rvals1, xaire_list_len(rdsts), None)
    } else {
        rvals1
    }, xaire_save_call_result_count(rdsts, rvals1, renv), rfacts, chkf, dgen, mem, nth(1, rfn))
};
                if ok2.is_none() {
                    xaire_unwind_trap(nenv, st)
                } else {
                    (true, vec![
                        rfn,
                        rblk,
                        rpc,
                        nenv,
                        tail(cstk),
                        nkstk,
                        xaire_st_astk(st),
                        xaire_st_ngen(st),
                        dgen,
                        xaire_st_agen(st),
                        mem,
                        xaire_st_hp(st),
                        xaire_st_tc(st),
                        (xaire_st_fuel(st) - 1),
                        (xaire_st_cyc(st) + 1),
                        xaire_st_data(st),
                        xaire_st_fmap(st),
                        chkf,
                        st[18],
                        rfid,
                        xaire_st_asize(st),
                        rclo
                    ])
                }
            }
        }
    }
}

/// Updates a raw-f64-struct (hk=120) or raw-i64-struct (hk=152) heap href per rt_vec_set_raw: preserves raw storage
/// in a fresh virtual-heap copy for representable field writes (idx > 0), or materializes a boxed vector otherwise.
pub fn xaire_raw_struct_set(addr: Val, hk: i64, idx_v: Val, rep_v: Val, opname: String, st: XaaeState) -> Val {
    let mem = xaire_st_mem(st);
    let dgen = xaire_st_dgen(st);
    let astk = xaire_st_astk(st);
    let totb = xaire_href_totb(addr, mem);
    let nfields = al_div((totb - 8), 8);
    if (totb < 16) {
        (None, vec![sym("trap"), "type", concat(opname, " expects vec or struct")], st)
    } else {
        let (oki, idx) = xaire_resolve_idx(idx_v, nfields, opname);
        if oki.is_none() {
            (None, idx, st)
        } else {
            let (okv, drep) = xaire_deref_mem(rep_v, dgen, mem);
            if okv.is_none() {
                (None, drep, st)
            } else {
                let is_f64 = (hk == 120);
                let raw_ok = if (idx > 0) {
                    if al_truthy(is_f64) {
                        f64p(drep)
                    } else {
                        (numberp(drep) && ((!f64p(drep)) && ((drep >= xaire_i64_min()) && (drep <= xaire_i64_max()))))
                    }
                } else {
                    None
                };
                if al_truthy(raw_ok) {
                    let base = xaire_st_hp(st);
                    let nhp = (base + totb);
                    let m1 = xaire_memcpy_words_loop(mem, base, addr, 0, totb);
                    let m2 = xaire_mem_store(m1, (base + 8 + (idx * 8)), (if al_truthy(is_f64) { "f64" } else { "i64" }), (if al_truthy(is_f64) { xaire_mk_f64(drep) } else { xaire_mk_i64(drep) }));
                    let agen0 = xaire_st_agen(st);
                    let agen1 = if astk.is_none() {
                        agen0
                    } else {
                        xaire_record_alloc_gen(agen0, base, 0, totb, head(head(astk)))
                    };
                    let asize1 = map_put(xaire_st_asize(st), base, totb);
                    let st1 = xaire_st_with_mem(st, xaire_st_pc(st), xaire_st_env(st), agen1, m2, nhp, xaire_st_tc(st), 0, asize1);
                    (true, xaire_mk_href(base, 5), st1)
                } else {
                    let tag_v = xaire_mem_load(mem, (addr + 8), "val");
                    let fs = cons(tag_v, xaire_href_raw_struct_fields(mem, addr, 16, totb, is_f64, None));
                    let nv = xaire_list_to_vec(xaire_list_set(fs, idx, rep_v));
                    (true, xaire_wrap_arena(nv, astk), st)
                }
            }
        }
    }
}

/// Executes rt_b_vec_set / rt_fbip_vec_set / rt_b_put with virtual-heap state updates for raw-struct hrefs,
/// delegating all other receivers to xaire-call-rt.
// !caps: !try
pub fn xaire_exec_vec_set_or_put(rname: String, vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    if (xaire_list_len(vals) == 3) {
        let (okd, dv) = xaire_deref_live_href(nth(0, vals), xaire_st_dgen(st), xaire_st_agen(st));
        if okd.is_none() {
            (None, dv)
        } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) &&
            (nth(2, dv) == 5) &&
            (!xaire_st_mem(st).is_none())) {
            let addr = nth(1, dv);
            let hk = xaire_href_hdr_kind(addr, xaire_st_mem(st));
            if ((hk == 120) || (hk == 152)) {
                let (oks, res, st1) = xaire_raw_struct_set(addr, hk, nth(1, vals), nth(2, vals), rname, st);
                if oks.is_none() {
                    (None, res)
                } else {
                    xaire_return_rvals(vec![res], dsts, is_tail, st1)
                }
            } else {
                let (okr, rvals) = xaire_call_rt(rname, vals, st);
                if okr.is_none() {
                    (None, rvals)
                } else {
                    xaire_return_rvals(rvals, dsts, is_tail, st)
                }
            }
        } else {
            let (okr, rvals) = xaire_call_rt(rname, vals, st);
            if okr.is_none() {
                (None, rvals)
            } else {
                xaire_return_rvals(rvals, dsts, is_tail, st)
            }
        }
    } else {
        let (okr, rvals) = xaire_call_rt(rname, vals, st);
        if okr.is_none() {
            (None, rvals)
        } else {
            xaire_return_rvals(rvals, dsts, is_tail, st)
        }
    }
}

/// Executes `rt_b_write_stdout` / `__xa_b_write-stdout`, emitting raw bytes to stdout (or capturing into TC slot -3 in self-tests) and returning `t`.
// !caps: !io
pub fn xaire_exec_write_stdout(vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    if (!(xaire_list_len(vals) == 1)) {
        (None, vec![sym("trap"), "arity", "rt_b_write_stdout expects 1 arg"])
    } else {
        let (okd, dv) = xaire_deref(nth(0, vals), xaire_st_dgen(st));
        if okd.is_none() {
            (None, dv)
        } else if (!stringp(dv)) {
            (None, vec![sym("trap"), "type", "rt_b_write_stdout expects string"])
        } else {
            let tc = xaire_st_tc(st);
            let cap = tc.get(-3);
            let st1 = if (pairp(cap) && al_eq(head(cap), sym("capture"))) {
                xaire_st_with_tc(st, map_put(tc, -3, cons(sym("capture"), cons(dv, tail(cap)))))
            } else {
                {
                    write_stdout(dv);
                    st
                }
            };
            let (okr, res) = xaire_return_rvals(vec![true], dsts, is_tail, st1);
            if (!okr.is_none()) {
                (true, res)
            } else {
                (None, vec![sym("xaire-halt"), res, xaire_st_tc(st1)])
            }
        }
    }
}

/// Executes `rt_b_xa_try` / `__xa_b_xa-try`: validates closure before installing a `'try-frame` catch barrier and invokes the 0-arg thunk.
// !caps: (!io !try)
pub fn xaire_exec_xa_try(vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    if (!(xaire_list_len(vals) == 1)) {
        (None, vec![sym("trap"), "arity", "rt_b_xa_try expects 1 arg"])
    } else {
        let clo_v = nth(0, vals);
        let (ok, dc) = xaire_deref(clo_v, xaire_st_dgen(st));
        if ok.is_none() {
            (None, dc)
        } else if (!(al_truthy(xaire_tag_head_p(dc, sym("xaire-clo"))))) {
            (None, vec![sym("trap"), "type", "xa-try expects a 0-arg function"])
        } else {
            let nfid = xaire_st_nfid(st);
            let try_fid = nfid;
            let astk = xaire_st_astk(st);
            let tf = vec![
                sym("try-frame"),
                xaire_st_fn(st),
                xaire_st_blk(st),
                xaire_st_pc(st),
                xaire_st_env(st),
                xaire_st_cfid(st),
                xaire_st_cur_clo(st),
                dsts,
                None,
                is_tail,
                xaire_st_kstk(st),
                xaire_list_len(astk)
            ];
            let st_try = vec![
                xaire_st_fn(st),
                xaire_st_blk(st),
                xaire_st_pc(st),
                xaire_st_env(st),
                cons(tf, xaire_st_cstk(st)),
                None,
                astk,
                xaire_st_ngen(st),
                xaire_st_dgen(st),
                xaire_st_agen(st),
                xaire_st_mem(st),
                xaire_st_hp(st),
                xaire_st_tc(st),
                xaire_st_fuel(st),
                xaire_st_cyc(st),
                xaire_st_data(st),
                xaire_st_fmap(st),
                xaire_st_chkf(st),
                (nfid + 1),
                try_fid,
                xaire_st_asize(st),
                xaire_st_cur_clo(st)
            ];
            let (okc, res) = xaire_exec_clo_call(clo_v, None, None, true, st_try);
            if (!okc.is_none()) {
                (true, res)
            } else {
                xaire_unwind_trap(res, st_try)
            }
        }
    }
}

/// Evaluates `rt_b_force` by invoking the future's wrapped closure thunk in either tail or non-tail position.
// !caps: (!io !try)
pub fn xaire_exec_force(vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    if (!(xaire_list_len(vals) == 1)) {
        (None, vec![sym("trap"), "arity", "rt_b_force expects 1 arg"])
    } else {
        let (okd, dv) = xaire_deref(nth(0, vals), xaire_st_dgen(st));
        if okd.is_none() {
            (None, dv)
        } else if (!(al_truthy(xaire_tag_head_p(dv, sym("xaire-fut"))))) {
            (None, vec![
                sym("trap"),
                "type",
                concat("rt_b_force: expected future, got ", xaire_format_val(nth(0, vals)))
            ])
        } else {
            let cstk0 = xaire_st_cstk(st);
            let fid0 = (if al_truthy(is_tail) { xaire_st_cfid(st) } else { xaire_st_nfid(st) });
            let (okc, nst) = xaire_exec_clo_call(nth(1, dv), None, dsts, is_tail, st);
            if okc.is_none() {
                (okc, nst)
            } else if al_truthy(is_tail) {
                (true, xaire_push_task_rec(nst, (if pairp(cstk0) { head(cstk0) } else { None }), fid0))
            } else if (pairp(xaire_st_cstk(nst)) &&
                (!(al_eq(xaire_st_cstk(nst), cstk0))) &&
                al_eq(tail(xaire_st_cstk(nst)), cstk0)) {
                (true, xaire_push_task_rec(nst, head(xaire_st_cstk(nst)), fid0))
            } else {
                (true, nst)
            }
        }
    }
}

/// True when frame record fr is still on the call stack (compared by identity), i.e. the task returning through it
/// has not returned or unwound yet; a nil record (a tail-forced task of the entry frame) stays live.
pub fn xaire_frame_live_p(fr: Val, cstk: XaaeAnyList) -> bool {
    if fr.is_none() {
        true
    } else if cstk.is_none() {
        None
    } else if al_eq(head(cstk), fr) {
        true
    } else {
        xaire_frame_live_p(fr, tail(cstk))
    }
}

/// Drops task records (innermost first) whose task already returned or unwound.
pub fn xaire_live_task_recs(recs: XaaeAnyList, cstk: XaaeAnyList) -> XaaeAnyList {
    if recs.is_none() {
        None
    } else if al_truthy(xaire_frame_live_p(head(head(recs)), cstk)) {
        recs
    } else {
        xaire_live_task_recs(tail(recs), cstk)
    }
}

/// Records a forced future body as a task in TC slot -4: (return-frame . first-frame-id), so arenas it opens get the
/// compiled runtime's fresh per-task with-arena budget (xaire-task-arena-depth).
pub fn xaire_push_task_rec(st: XaaeState, fr: Val, fid: i64) -> XaaeState {
    let tc = xaire_st_tc(st);
    let live = xaire_live_task_recs(al_map_get_or(tc, -4, None), xaire_st_cstk(st));
    xaire_st_with_tc(st, map_put(tc, -4, cons(cons(fr, fid), live)))
}

/// Counts arena entries opened by frames with id >= fid (the frames of the innermost live task).
pub fn xaire_count_arenas_from(astk: XaaeArenaStack, fid: i64, acc: i64) -> i64 {
    if astk.is_none() {
        acc
    } else if (tail(head(astk)) >= fid) {
        xaire_count_arenas_from(tail(astk), fid, al_wrap((acc + 1)))
    } else {
        xaire_count_arenas_from(tail(astk), fid, acc)
    }
}

/// Depth that counts toward the 64-level with-arena limit: all open arenas, or inside a forced future body only the
/// ones opened since that task began (the compiled runtime gives every task a fresh budget).
pub fn xaire_task_arena_depth(astk: XaaeArenaStack, cstk: XaaeAnyList, tc: XaaeMemMap) -> i64 {
    let n = xaire_list_len(astk);
    if (n < 64) {
        n
    } else {
        let recs = xaire_live_task_recs(al_map_get_or(tc, -4, None), cstk);
        if recs.is_none() {
            n
        } else {
            xaire_count_arenas_from(astk, tail(head(recs)), 0)
        }
    }
}

/// Dispatches closure calls to AIR module functions (matching explicit, captured, or self-passing
/// arity) or to `__xa_b_*` builtin routines.
// !caps: (!io !try)
pub fn xaire_exec_clo_call(clo_v: Val, call_args: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState) -> Val {
    let (ok, dc) = xaire_deref(clo_v, xaire_st_dgen(st));
    if ok.is_none() {
        (None, dc)
    } else if (!(al_truthy(xaire_tag_head_p(dc, sym("xaire-clo"))))) {
        (None, vec![sym("trap"), "type", concat("call.clo: expected closure, got ", xaire_format_val(clo_v))])
    } else {
        let cname = nth(1, dc);
        let caps = nth(2, dc);
        let is_bclo = (pairp(tail(tail(tail(dc)))) && al_eq(nth(3, dc), sym("builtin")));
        let callee = (if al_truthy(is_bclo) { None } else { xaire_st_fmap(st).get(cname) });
        if (!callee.is_none()) {
            let nparams = xaire_list_len(nth(2, callee));
            let ncaps = xaire_list_len(caps);
            let nargs = xaire_list_len(call_args);
            if (nparams == nargs) {
                xaire_exec_call_clo(callee, call_args, clo_v, dsts, is_tail, st)
            } else if ((ncaps > 0) && (!al_truthy(xaire_fn_uses_clo_self_p(callee))) && (nparams == (ncaps + nargs))) {
                xaire_exec_call_clo(callee, xaire_append(caps, call_args), clo_v, dsts, is_tail, st)
            } else if ((ncaps > 0) && (!al_truthy(xaire_fn_uses_clo_self_p(callee))) && (nparams == (1 + nargs))) {
                xaire_exec_call_clo(callee, cons(dc, call_args), clo_v, dsts, is_tail, st)
            } else {
                (None, vec![sym("trap"), "arity", concat("call.clo arity mismatch to ", cname)])
            }
        } else {
            let bargs = xaire_append(caps, call_args);
            if (cname == "write-stdout") {
                xaire_exec_write_stdout(bargs, dsts, is_tail, st)
            } else if (cname == "xa-try") {
                xaire_exec_xa_try(bargs, dsts, is_tail, st)
            } else if (cname == "force") {
                xaire_exec_force(bargs, dsts, is_tail, st)
            } else if (cname == "vec-set") {
                xaire_exec_vec_set_or_put("rt_b_vec_set", bargs, dsts, is_tail, st)
            } else if (cname == "put") {
                xaire_exec_vec_set_or_put("rt_b_put", bargs, dsts, is_tail, st)
            } else if (cname == "funcall") {
                if bargs.is_none() {
                    (None, vec![sym("trap"), "arity", "rt_b_funcall expects closure"])
                } else {
                    xaire_exec_clo_call(head(bargs), tail(bargs), dsts, is_tail, st)
                }
            } else if (cname == "apply") {
                if (bargs.is_none() || tail(bargs).is_none()) {
                    (None, vec![sym("trap"), "arity", "rt_b_apply expects closure and args"])
                } else {
                    let (oka, args) = xaire_flatten_apply_args(tail(bargs), xaire_st_dgen(st), xaire_st_mem(st), None);
                    if al_truthy(oka) {
                        xaire_exec_clo_call(head(bargs), args, dsts, is_tail, st)
                    } else {
                        (None, args)
                    }
                }
            } else {
                let (okb, rvals) = xaire_call_builtin_vals(cname, bargs, st);
                if al_eq(okb, sym("unknown")) {
                    (None, vec![sym("trap"), "user", concat("call.clo: unknown closure target ", cname)])
                } else if okb.is_none() {
                    (None, rvals)
                } else {
                    xaire_return_rvals(rvals, dsts, is_tail, st)
                }
            }
        }
    }
}

/// Dereferences and flattens the trailing proper-list argument of `rt_b_apply` into individual call arguments.
pub fn xaire_flatten_apply_tail(xs: Val, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeAnyList) -> Val {
    let (ok, dv) = xaire_deref_mem(xs, dgen, mem);
    if ok.is_none() {
        (None, dv)
    } else if dv.is_none() {
        (true, reverse(acc))
    } else if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) {
        let (ok1, el) = xaire_deref(head(dv), dgen);
        if ok1.is_none() {
            (None, el)
        } else {
            xaire_flatten_apply_tail(tail(dv), dgen, mem, cons(el, acc))
        }
    } else {
        (None, vec![sym("trap"), "type", "rt_b_apply expects proper list"])
    }
}

/// Collects leading positional arguments and appends the flattened final list argument for `rt_b_apply`.
pub fn xaire_flatten_apply_args(args: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeAnyList) -> Val {
    if args.is_none() {
        (None, vec![sym("trap"), "arity", "rt_b_apply expects closure and list"])
    } else if tail(args).is_none() {
        xaire_flatten_apply_tail(head(args), dgen, mem, acc)
    } else {
        xaire_flatten_apply_args(tail(args), dgen, mem, cons(head(args), acc))
    }
}

/// Main instruction dispatcher executing one AIR-H or AIR-L non-terminator instruction and returning updated state or a trap.
// local
// !caps: (!io !try)
fn xaire_exec_inst(inst: XaaeAnyList, st: XaaeState) -> Val {
    let dsts = nth(1, inst);
    let op = nth(2, inst);
    let args = nth(3, inst);
    let facts = nth(4, inst);
    let fn_ = xaire_st_fn(st);
    let blk = xaire_st_blk(st);
    let pc = xaire_st_pc(st);
    let env = xaire_st_env(st);
    let vt = nth(6, fn_);
    let astk = xaire_st_astk(st);
    let ngen = xaire_st_ngen(st);
    let dgen = xaire_st_dgen(st);
    let mem = xaire_st_mem(st);
    let chkf = xaire_st_chkf(st);
    let mdata = xaire_st_data(st);
    let fmap = xaire_st_fmap(st);
    let __xar_case_k = head(inst);
    if __xar_case_k == sym("h.const") {
        if args.is_none() {
            (None, vec![sym("trap"), "arity", "h.const expects 1 arg"])
        } else {
            let op0 = nth(0, args);
            let t0 = head(op0);
            if al_eq(t0, sym("imm-i")) {
                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![nth(1, op0)], env, facts, chkf, dgen, mem, nth(1, fn_));
                if ok2.is_none() {
                    (None, nenv)
                } else {
                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                }
            } else if al_eq(t0, sym("imm-f")) {
                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![nth(1, op0)], env, facts, chkf, dgen, mem, nth(1, fn_));
                if ok2.is_none() {
                    (None, nenv)
                } else {
                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                }
            } else {
                let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
                if ok.is_none() {
                    (None, vals)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.null?") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.null? expects 1 arg"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
                if okd.is_none() {
                    (None, dv)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_b1(dv.is_none())], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.is") {
        if ((xaire_list_len(args) < 2) || (!(al_eq(head(nth(0, args)), sym("imm-kind"))))) {
            (None, vec![sym("trap"), "arity", "h.is expects kind and val"])
        } else {
            let kname = nth(1, nth(0, args));
            let (ok, vals) = xaire_eval_ops(tail(args), env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okk, res) = xaire_val_is_kind_p(nth(0, vals), kname, dgen, mem);
                if okk.is_none() {
                    (None, res)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_b1(res)], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.check") {
        if ((xaire_list_len(args) < 2) || (!(al_eq(head(nth(0, args)), sym("imm-kind"))))) {
            (None, vec![sym("trap"), "arity", "h.check expects kind and val"])
        } else {
            let kname = nth(1, nth(0, args));
            let (ok, vals) = xaire_eval_ops(tail(args), env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okk, res) = xaire_val_is_kind_p(nth(0, vals), kname, dgen, mem);
                if okk.is_none() {
                    (None, res)
                } else if res.is_none() {
                    (None, vec![sym("trap"), "type", concat("h.check failed: expected ", kname)])
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.refine") {
        if ((xaire_list_len(args) < 2) || (!(al_eq(head(nth(1, args)), sym("imm-fact"))))) {
            (None, vec![sym("trap"), "arity", "h.refine expects val and fact"])
        } else {
            let rfact = nth(1, nth(1, args));
            let (ok, val0) = xaire_eval_op(nth(0, args), env, mdata, vt);
            if ok.is_none() {
                (None, val0)
            } else {
                let (okc, err) = if al_truthy(chkf) {
    xaire_check_fact(val0, rfact, env, dgen, mem, concat(nth(1, fn_), " h.refine"))
} else {
    (true, None)
};
                if okc.is_none() {
                    (None, err)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![val0], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.add") || __xar_case_k == sym("h.sub") || __xar_case_k == sym("h.mul") || __xar_case_k == sym("h.div") || __xar_case_k == sym("h.mod") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 2 args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, dv0) = xaire_deref_mem(nth(0, vals), dgen, mem);
                if ok1.is_none() {
                    (None, dv0)
                } else {
                    let (ok2, dv1) = xaire_deref_mem(nth(1, vals), dgen, mem);
                    if ok2.is_none() {
                        (None, dv1)
                    } else {
                        let (ok3, res) = xaire_eval_h_num_op(op, dv0, dv1, astk);
                        if ok3.is_none() {
                            (None, res)
                        } else {
                            let (ok4, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok4.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.fx.add") || __xar_case_k == sym("h.fx.sub") || __xar_case_k == sym("h.fx.mul") || __xar_case_k == sym("h.fx.div") || __xar_case_k == sym("h.fx.mod") || __xar_case_k == sym("h.fx.and") || __xar_case_k == sym("h.fx.or") || __xar_case_k == sym("h.fx.xor") || __xar_case_k == sym("h.fx.shl") || __xar_case_k == sym("h.fx.shr") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 2 args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dvals) = xaire_deref_list(vals, dgen, None);
                if okd.is_none() {
                    (None, dvals)
                } else {
                    let (ok3, res) = xaire_eval_h_fx_op(op, nth(0, dvals), nth(1, dvals));
                    if ok3.is_none() {
                        (None, res)
                    } else {
                        let (ok4, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok4.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.lt") || __xar_case_k == sym("h.le") || __xar_case_k == sym("h.gt") || __xar_case_k == sym("h.ge") || __xar_case_k == sym("h.num.eq") || __xar_case_k == sym("h.fx.eq") || __xar_case_k == sym("h.fx.lt") || __xar_case_k == sym("h.fx.le") || __xar_case_k == sym("h.fx.gt") || __xar_case_k == sym("h.fx.ge") || __xar_case_k == sym("h.eq") || __xar_case_k == sym("h.ne") || __xar_case_k == sym("h.equal") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 2 args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dvals) = xaire_deref_list(vals, dgen, None);
                if okd.is_none() {
                    (None, dvals)
                } else {
                    let (ok3, res) = xaire_eval_h_cmp(op, nth(0, dvals), nth(1, dvals), dgen, mem);
                    if ok3.is_none() {
                        (None, res)
                    } else {
                        let (ok4, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok4.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.f64.box") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.f64.box expects 1 arg"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let fv = xaire_unwrap_f64(nth(0, vals));
                if (!f64p(fv)) {
                    (None, vec![sym("trap"), "type", "h.f64.box expects f64"])
                } else {
                    let res = xaire_wrap_arena(fv, astk);
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.f64.unbox") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.f64.unbox expects 1 arg"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
                if okd.is_none() {
                    (None, dv)
                } else {
                    let fv = (if f64p(dv) { dv } else { (if numberp(dv) { f64(dv) } else { None }) });
                    if (!f64p(fv)) {
                        (None, vec![sym("trap"), "type", "h.f64.unbox expects boxed f64 or int"])
                    } else {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_f64(fv)], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.cons") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "h.cons expects 2 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let res = xaire_wrap_arena(cons(nth(0, vals), nth(1, vals)), astk);
                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                if ok2.is_none() {
                    (None, nenv)
                } else {
                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                }
            }
        }
    } else if __xar_case_k == sym("h.car") || __xar_case_k == sym("h.cdr") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 1 arg")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref_mem(nth(0, vals), dgen, mem);
                if okd.is_none() {
                    (None, dv)
                } else if dv.is_none() {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![None], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                } else if ((!pairp(dv)) || al_truthy(xaire_raw_p(dv)) || al_truthy(xaire_special_val_p(dv))) {
                    (None, vec![sym("trap"), "type", concat(op, ": expected pair")])
                } else {
                    let res = (if (op == "h.car") { head(dv) } else { tail(dv) });
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.vec.new") {
        let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
        if ok.is_none() {
            (None, vals)
        } else {
            let res = xaire_wrap_arena(xaire_list_to_vec(vals), astk);
            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
            if ok2.is_none() {
                (None, nenv)
            } else {
                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
            }
        }
    } else if __xar_case_k == sym("h.vec.len") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.vec.len expects 1 arg"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, dv)
                } else if vecp(dv) {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![dv.len()], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_list_len(nth(2, dv))], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 5)) {
                    let addr = nth(1, dv);
                    let hk = xaire_href_hdr_kind(addr, mem);
                    let vlen = (if (numberp(hk) && (hk == 104)) { xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64")) } else { (if (numberp(hk) && ((hk == 120) || (hk == 152))) { al_div((xaire_href_totb(addr, mem) - 8), 8) } else { None }) });
                    if vlen.is_none() {
                        (None, vec![sym("trap"), "type", "h.vec.len expects vec or struct"])
                    } else {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![vlen], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                } else {
                    (None, vec![sym("trap"), "type", "h.vec.len expects vec or struct"])
                }
            }
        }
    } else if __xar_case_k == sym("h.vec.ref") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "h.vec.ref expects 2 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, dv)
                } else if vecp(dv) {
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), dv.len(), "h.vec.ref");
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![al_vec_ref(dv, idx)], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
                    let fs = nth(2, dv);
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), "h.vec.ref");
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![nth(idx, fs)], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 5)) {
                    let addr = nth(1, dv);
                    let hk = xaire_href_hdr_kind(addr, mem);
                    if (numberp(hk) && (hk == 104)) {
                        let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
                        let (oki, idx) = xaire_resolve_idx(nth(1, vals), vlen, "h.vec.ref");
                        if oki.is_none() {
                            (None, idx)
                        } else {
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mem_load(mem, (addr + 16 + (idx * 8)), "val")], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    } else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
                        let nfields = al_div((xaire_href_totb(addr, mem) - 8), 8);
                        let (oki, idx) = xaire_resolve_idx(nth(1, vals), nfields, "h.vec.ref");
                        if oki.is_none() {
                            (None, idx)
                        } else {
                            let rv = (if (idx == 0) { xaire_mem_load(mem, (addr + 8), "val") } else { (if (hk == 120) { xaire_wrap_arena(xaire_unwrap_f64(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "f64")), astk) } else { {
                                let iv = xaire_unwrap_int(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "i64"));
                                if al_truthy(xaire_fixnum_p(iv)) {
                                    iv
                                } else {
                                    xaire_wrap_arena(iv, astk)
                                }
                            } }) });
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![rv], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    } else {
                        (None, vec![sym("trap"), "type", "h.vec.ref expects vec or struct"])
                    }
                } else {
                    (None, vec![sym("trap"), "type", "h.vec.ref expects vec or struct"])
                }
            }
        }
    } else if __xar_case_k == sym("h.vec.set") || __xar_case_k == sym("h.vec.set.reuse") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 3 args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref_live_href(nth(0, vals), dgen, xaire_st_agen(st));
                if okd.is_none() {
                    (None, dv)
                } else if vecp(dv) {
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), dv.len(), op);
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        let res = xaire_wrap_arena(vec_set(dv, idx, nth(2, vals)), astk);
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                } else if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) {
                    let fs = nth(2, dv);
                    let sk = nth(1, dv);
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), op);
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        let (okv, drep) = xaire_deref_mem(nth(2, vals), dgen, mem);
                        if okv.is_none() {
                            (None, drep)
                        } else {
                            let keep_raw = (if (sk == "raw-f64-struct") { ((idx > 0) && f64p(drep)) } else { (if (sk == "raw-i64-struct") { (
                                (idx > 0) &&
                                (numberp(drep) && ((!f64p(drep)) && ((drep >= xaire_i64_min()) && (drep <= xaire_i64_max()))))
                            ) } else { true }) });
                            let nfs = xaire_list_set(fs, idx, nth(2, vals));
                            let res = xaire_wrap_arena((if al_truthy(keep_raw) { xaire_mk_struct(sk, nfs) } else { xaire_list_to_vec(nfs) }), astk);
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    }
                } else if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) && (nth(2, dv) == 5) && (!mem.is_none())) {
                    let addr = nth(1, dv);
                    let hk = xaire_href_hdr_kind(addr, mem);
                    if (numberp(hk) && (hk == 104)) {
                        let vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"));
                        let (oki, idx) = xaire_resolve_idx(nth(1, vals), vlen, op);
                        if oki.is_none() {
                            (None, idx)
                        } else {
                            let nv = xaire_list_to_vec(xaire_href_vec_to_list(mem, addr, 0, vlen, None));
                            let res = xaire_wrap_arena(vec_set(nv, idx, nth(2, vals)), astk);
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    } else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
                        let (oks, res, st1) = xaire_raw_struct_set(addr, hk, nth(1, vals), nth(2, vals), op, st);
                        if oks.is_none() {
                            (None, res)
                        } else {
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, xaire_st_mem(st1), nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st1, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    } else {
                        (None, vec![sym("trap"), "type", concat(op, " expects vec or struct")])
                    }
                } else {
                    (None, vec![sym("trap"), "type", concat(op, " expects vec or struct")])
                }
            }
        }
    } else if __xar_case_k == sym("h.str.len") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.str.len expects 1 arg"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, dv)
                } else if (!stringp(dv)) {
                    (None, vec![sym("trap"), "type", "h.str.len expects string"])
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![dv.len()], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.str.byte") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "h.str.byte expects 2 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, dv)
                } else if (!stringp(dv)) {
                    (None, vec![sym("trap"), "type", "h.str.byte expects string"])
                } else {
                    let (oki, idx) = xaire_resolve_idx(nth(1, vals), dv.len(), "h.str.byte");
                    if oki.is_none() {
                        (None, idx)
                    } else {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![al_at(dv, idx)], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.str.cat") {
        let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
        if ok.is_none() {
            (None, vals)
        } else {
            let (okd, dvals) = xaire_deref_list(vals, dgen, None);
            if okd.is_none() {
                (None, dvals)
            } else if (!al_truthy(xaire_all_strs_p(dvals))) {
                (None, vec![sym("trap"), "type", "h.str.cat expects strings"])
            } else {
                let res = xaire_wrap_arena(bytes_concat(dvals), astk);
                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                if ok2.is_none() {
                    (None, nenv)
                } else {
                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                }
            }
        }
    } else if __xar_case_k == sym("h.map.get") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "h.map.get expects 2 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dm) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, dm)
                } else {
                    let (okc, err) = xaire_check_no_dead_wl(vec![nth(1, vals)], dgen, xaire_st_agen(st));
                    if okc.is_none() {
                        (None, err)
                    } else {
                        let (okd2, dk) = xaire_deref(nth(1, vals), dgen);
                        if okd2.is_none() {
                            (None, dk)
                        } else if (!mapp(dm)) {
                            (None, vec![sym("trap"), "type", "h.map.get expects map"])
                        } else {
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_map_get_key(dm, dk, mem)], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.map.put") || __xar_case_k == sym("h.map.put.reuse") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 3 args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dm) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, dm)
                } else {
                    let (okc, err) = xaire_check_no_dead_wl(vec![nth(1, vals)], dgen, xaire_st_agen(st));
                    if okc.is_none() {
                        (None, err)
                    } else {
                        let (okd2, dk) = xaire_deref(nth(1, vals), dgen);
                        if okd2.is_none() {
                            (None, dk)
                        } else if (!mapp(dm)) {
                            (None, vec![sym("trap"), "type", concat(op, " expects map")])
                        } else {
                            let res = xaire_wrap_arena(xaire_map_put_key(dm, dk, nth(2, vals), mem), astk);
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.rev.reuse") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.rev.reuse expects 1 or 2 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let tail_2 = (if (xaire_list_len(vals) >= 2) { nth(1, vals) } else { None });
                let (okr, revl) = xaire_rev_append_deref(nth(0, vals), tail_2, dgen, mem);
                if okr.is_none() {
                    (None, revl)
                } else {
                    let res = xaire_wrap_arena(revl, astk);
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.struct.new") {
        let has_k = (pairp(args) && al_eq(head(nth(0, args)), sym("imm-kind")));
        let kname = (if al_truthy(has_k) { nth(1, nth(0, args)) } else { "vec" });
        let fargs = (if al_truthy(has_k) { tail(args) } else { args });
        let (ok, vals) = xaire_eval_ops(fargs, env, mdata, vt);
        if ok.is_none() {
            (None, vals)
        } else {
            let res = xaire_wrap_arena(xaire_mk_struct(kname, vals), astk);
            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
            if ok2.is_none() {
                (None, nenv)
            } else {
                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
            }
        }
    } else if __xar_case_k == sym("h.struct.get") {
        let has_k = (pairp(args) && al_eq(head(nth(0, args)), sym("imm-kind")));
        let kname = (if al_truthy(has_k) { nth(1, nth(0, args)) } else { None });
        let rem = (if al_truthy(has_k) { tail(args) } else { args });
        if (xaire_list_len(rem) < 2) {
            (None, vec![sym("trap"), "arity", "h.struct.get expects struct and index"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, ds) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, ds)
                } else {
                    let idx = xaire_unwrap_strict_int(nth(1, vals));
                    if idx.is_none() {
                        (None, vec![sym("trap"), "type", "h.struct.get expects int index"])
                    } else if al_truthy(xaire_tag_head_p(ds, sym("xaire-struct"))) {
                        if ((!kname.is_none()) && (!(kname == nth(1, ds)))) {
                            (None, vec![sym("trap"), "type", concat("h.struct.get kind mismatch: expected ", kname)])
                        } else {
                            let fs = nth(2, ds);
                            if ((idx < 0) || (idx >= xaire_list_len(fs))) {
                                (None, vec![sym("trap"), "bounds", "h.struct.get index out of bounds"])
                            } else {
                                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![nth(idx, fs)], env, facts, chkf, dgen, mem, nth(1, fn_));
                                if ok2.is_none() {
                                    (None, nenv)
                                } else {
                                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                                }
                            }
                        }
                    } else if vecp(ds) {
                        if ((idx < 0) || (idx >= ds.len())) {
                            (None, vec![sym("trap"), "bounds", "h.struct.get index out of bounds"])
                        } else {
                            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![al_vec_ref(ds, idx)], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok2.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    } else {
                        (None, vec![sym("trap"), "type", "h.struct.get expects struct or vec"])
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.clo.new") {
        if ((xaire_list_len(args) < 1) || (nth(1, nth(0, args))).is_none()) {
            (None, vec![sym("trap"), "arity", "h.clo.new expects closure fn name"])
        } else {
            let cname = nth(1, nth(0, args));
            let (ok, caps) = xaire_eval_ops(tail(args), env, mdata, vt);
            if ok.is_none() {
                (None, caps)
            } else {
                let clo = if (stringp(cname) &&
                        (cname.len() > 7) &&
                        ((&cname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
                    vec![
                        sym("xaire-clo"),
                        (&cname[7..cname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        caps,
                        sym("builtin")
                    ]
                } else {
                    xaire_mk_clo(cname, caps)
                };
                let res = xaire_wrap_arena(clo, astk);
                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                if ok2.is_none() {
                    (None, nenv)
                } else {
                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                }
            }
        }
    } else if __xar_case_k == sym("h.catch.enter") {
        if ((xaire_list_len(args) < 1) || (!(al_eq(head(nth(0, args)), sym("blk-ref"))))) {
            (None, vec![sym("trap"), "arity", "h.catch.enter expects handler block"])
        } else {
            let bref = nth(0, args);
            let hname = nth(1, bref);
            let harg_ops = nth(2, bref);
            let (ok, hargs) = xaire_eval_ops(harg_ops, env, mdata, vt);
            if ok.is_none() {
                (None, hargs)
            } else {
                let nenv = xaire_save_result_count(env, sym("xaire-catch-results"), hname, None);
                let cf = vec![xaire_st_cfid(st), fn_, hname, nenv, xaire_list_len(astk), hargs, xaire_st_cur_clo(st)];
                let nkstk = cons(cf, xaire_st_kstk(st));
                (true, vec![
                    fn_,
                    blk,
                    al_wrap((pc + 1)),
                    nenv,
                    st[4],
                    nkstk,
                    astk,
                    ngen,
                    dgen,
                    st[9],
                    mem,
                    st[11],
                    st[12],
                    (st[13] - 1),
                    (st[14] + 1),
                    mdata,
                    fmap,
                    chkf,
                    st[18],
                    st[19],
                    st[20],
                    st[21]
                ])
            }
        }
    } else if __xar_case_k == sym("h.catch.exit") {
        let kstk = xaire_st_kstk(st);
        if (kstk.is_none() || (!(nth(0, head(kstk)) == xaire_st_cfid(st)))) {
            (None, vec![sym("trap"), "user", "h.catch.exit without active catch frame in current call"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok2, nenv) = if dsts.is_none() {
    (true, env)
} else {
    xaire_bind_dsts_loop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn_))
};
                if ok2.is_none() {
                    (None, nenv)
                } else {
                    (true, vec![
                        fn_,
                        blk,
                        al_wrap((pc + 1)),
                        xaire_save_result_count(nenv, sym("xaire-catch-results"), nth(2, head(kstk)), xaire_result_count_attr(nth(6, inst), args, env)),
                        st[4],
                        tail(kstk),
                        astk,
                        ngen,
                        dgen,
                        st[9],
                        mem,
                        st[11],
                        st[12],
                        (st[13] - 1),
                        (st[14] + 1),
                        mdata,
                        fmap,
                        chkf,
                        st[18],
                        st[19],
                        st[20],
                        st[21]
                    ])
                }
            }
        }
    } else if __xar_case_k == sym("h.arena.enter") {
        if (xaire_task_arena_depth(astk, st[4], st[12]) >= 64) {
            (None, vec![sym("trap"), "user", "with-arena nesting depth exceeded"])
        } else {
            let nastk = cons(cons(ngen, xaire_st_cfid(st)), astk);
            (true, vec![
                fn_,
                blk,
                al_wrap((pc + 1)),
                env,
                st[4],
                st[5],
                nastk,
                (ngen + 1),
                dgen,
                st[9],
                mem,
                st[11],
                st[12],
                (st[13] - 1),
                (st[14] + 1),
                mdata,
                fmap,
                chkf,
                st[18],
                st[19],
                st[20],
                st[21]
            ])
        }
    } else if __xar_case_k == sym("h.arena.exit") {
        if (astk.is_none() || (!(tail(head(astk)) == xaire_st_cfid(st)))) {
            (None, vec![sym("trap"), "user", "h.arena.exit without active arena in current frame"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let cur_gen = head(head(astk));
                let rest_astk = tail(astk);
                let outer_gen = (if rest_astk.is_none() { 0 } else { head(head(rest_astk)) });
                let evst = vec![mem, xaire_st_hp(st), xaire_st_agen(st), xaire_st_asize(st)];
                let (oke, eres) = xaire_evacuate_list(vals, dgen, outer_gen, evst, None);
                if oke.is_none() {
                    (None, eres)
                } else {
                    let evac_vals = head(eres);
                    let nev = tail(eres);
                    let nmem = nth(0, nev);
                    let nhp = nth(1, nev);
                    let nagen = nth(2, nev);
                    let nasize = nth(3, nev);
                    let ndgen = map_put(dgen, cur_gen, true);
                    let count = xaire_result_count_attr(nth(6, inst), args, env);
                    let renv = if (pairp(dsts) && pairp(tail(dsts))) {
                        xaire_save_result_count(env, sym("xaire-call-results"), nth(0, head(dsts)), count)
                    } else {
                        env
                    };
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, evac_vals, renv, facts, chkf, ndgen, nmem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, vec![
                            fn_,
                            blk,
                            al_wrap((pc + 1)),
                            nenv,
                            st[4],
                            st[5],
                            rest_astk,
                            ngen,
                            ndgen,
                            nagen,
                            nmem,
                            nhp,
                            st[12],
                            (st[13] - 1),
                            (st[14] + 1),
                            mdata,
                            fmap,
                            chkf,
                            st[18],
                            st[19],
                            nasize,
                            st[21]
                        ])
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.fuel") {
        let (ok1, amt) = if args.is_none() {
    (true, 1)
} else {
    {
        let (okv, fv) = xaire_eval_op(nth(0, args), env, mdata, vt);
        if okv.is_none() {
            (None, fv)
        } else {
            let iv = xaire_unwrap_strict_int(fv);
            if numberp(iv) {
                (true, iv)
            } else {
                (None, vec![sym("trap"), "type", "h.fuel expects integer amount"])
            }
        }
    }
};
        if ok1.is_none() {
            (None, amt)
        } else if (amt < 0) {
            (None, vec![sym("trap"), "bounds", "h.fuel negative amount"])
        } else {
            let cost = (if (amt > 0) { amt } else { 1 });
            let nf = (xaire_st_fuel(st) - cost);
            if (nf < 0) {
                (None, vec![sym("trap"), "fuel", "h.fuel exhausted"])
            } else {
                (true, vec![
                    fn_,
                    blk,
                    al_wrap((pc + 1)),
                    env,
                    st[4],
                    st[5],
                    astk,
                    ngen,
                    dgen,
                    st[9],
                    mem,
                    st[11],
                    st[12],
                    nf,
                    (st[14] + cost),
                    mdata,
                    fmap,
                    chkf,
                    st[18],
                    st[19],
                    st[20],
                    st[21]
                ])
            }
        }
    } else if __xar_case_k == sym("h.case") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.case expects scrutinee"])
        } else {
            let (ok, v0) = xaire_eval_op(nth(0, args), env, mdata, vt);
            if ok.is_none() {
                (None, v0)
            } else {
                let (okd, dv) = xaire_deref(v0, dgen);
                if okd.is_none() {
                    (None, dv)
                } else {
                    let bref = xaire_match_case_arms(dv, tail(args), dgen);
                    if bref.is_none() {
                        (None, vec![sym("trap"), "bounds", "h.case: no matching arm and no default"])
                    } else {
                        xaire_jump_to_blk(st, fn_, nth(1, bref), nth(2, bref))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("call") || __xar_case_k == sym("call.u") {
        if ((xaire_list_len(args) < 1) || (nth(1, nth(0, args))).is_none()) {
            (None, vec![sym("trap"), "arity", concat(op, " expects callee")])
        } else {
            let cname = nth(1, nth(0, args));
            let callee = fmap.get(cname);
            if callee.is_none() {
                (None, vec![sym("trap"), "user", concat("unknown function: ", cname)])
            } else {
                let (ok, vals) = xaire_eval_ops(tail(args), env, mdata, vt);
                if ok.is_none() {
                    (None, vals)
                } else {
                    xaire_exec_call(callee, vals, dsts, None, st)
                }
            }
        }
    } else if __xar_case_k == sym("call.clo") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "call.clo expects closure"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                xaire_exec_clo_call(head(vals), tail(vals), dsts, None, st)
            }
        }
    } else if __xar_case_k == sym("call.ext") || __xar_case_k == sym("call.ext.raw") {
        if ((xaire_list_len(args) < 2) ||
            (!(al_eq(head(nth(0, args)), sym("imm-sym")))) ||
            (!(al_eq(head(nth(1, args)), sym("imm-i")))) ||
            (nth(1, nth(1, args)) < 0)) {
            (None, vec![sym("trap"), "arity", concat(op, " expects (sym C_NAME) (i nfixed) metadata operands")])
        } else {
            let cname = nth(1, nth(0, args));
            (None, vec![sym("trap"), "cap", concat(op, " not supported in alien-air-eval interpreter: ", cname)])
        }
    } else if __xar_case_k == sym("call.rt") {
        if ((xaire_list_len(args) < 1) || (nth(1, nth(0, args))).is_none()) {
            (None, vec![sym("trap"), "arity", "call.rt expects runtime fn"])
        } else {
            let rname = nth(1, nth(0, args));
            let cfn = fmap.get(nth(1, nth(0, args)));
            let (ok, vals) = xaire_eval_ops(tail(args), env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else if (!cfn.is_none()) {
                xaire_exec_call(cfn, vals, dsts, None, st)
            } else if (rname == "rt_b_funcall") {
                if (xaire_list_len(vals) < 1) {
                    (None, vec![sym("trap"), "arity", "rt_b_funcall expects closure"])
                } else {
                    xaire_exec_clo_call(head(vals), tail(vals), dsts, None, st)
                }
            } else if (rname == "rt_b_apply") {
                if (xaire_list_len(vals) < 2) {
                    (None, vec![sym("trap"), "arity", "rt_b_apply expects closure and args"])
                } else {
                    let (oka, fargs) = xaire_flatten_apply_args(tail(vals), dgen, mem, None);
                    if oka.is_none() {
                        (None, fargs)
                    } else {
                        xaire_exec_clo_call(head(vals), fargs, dsts, None, st)
                    }
                }
            } else if (rname == "rt_b_write_stdout") {
                xaire_exec_write_stdout(vals, dsts, None, st)
            } else if (rname == "rt_b_xa_try") {
                xaire_exec_xa_try(vals, dsts, None, st)
            } else if (rname == "rt_b_force") {
                xaire_exec_force(vals, dsts, None, st)
            } else if ((rname == "rt_b_vec_set") || (rname == "rt_fbip_vec_set") || (rname == "rt_b_put")) {
                xaire_exec_vec_set_or_put(rname, vals, dsts, None, st)
            } else {
                let (okr, rvals) = xaire_call_rt(rname, vals, st);
                if okr.is_none() {
                    (None, rvals)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, rvals, env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.mv.call") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.mv.call expects target"])
        } else {
            let a0 = nth(0, args);
            if (al_eq(head(a0), sym("imm-sym")) || al_eq(head(a0), sym("imm-str"))) {
                let cname = nth(1, a0);
                let callee = fmap.get(cname);
                if callee.is_none() {
                    (None, vec![sym("trap"), "user", concat("h.mv.call unknown fn: ", cname)])
                } else {
                    let (ok, vals) = xaire_eval_ops(tail(args), env, mdata, vt);
                    if ok.is_none() {
                        (None, vals)
                    } else {
                        xaire_exec_call(callee, vals, dsts, None, st)
                    }
                }
            } else {
                let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
                if ok.is_none() {
                    (None, vals)
                } else {
                    xaire_exec_clo_call(head(vals), tail(vals), dsts, None, st)
                }
            }
        }
    } else if __xar_case_k == sym("l.add") || __xar_case_k == sym("l.sub") || __xar_case_k == sym("l.mul") || __xar_case_k == sym("l.and") || __xar_case_k == sym("l.or") || __xar_case_k == sym("l.xor") || __xar_case_k == sym("l.shl") || __xar_case_k == sym("l.shr") || __xar_case_k == sym("l.sar") || __xar_case_k == sym("l.sdiv") || __xar_case_k == sym("l.udiv") || __xar_case_k == sym("l.srem") || __xar_case_k == sym("l.urem") || __xar_case_k == sym("l.mulh") || __xar_case_k == sym("l.umulh") || __xar_case_k == sym("l.rotr32") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 2 args")])
        } else {
            let w = (if pairp(dsts) { xaire_type_bits(nth(1, head(dsts))) } else { 64 });
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, ia) = xaire_req_int(nth(0, vals), op);
                if ok1.is_none() {
                    (None, ia)
                } else {
                    let (ok2, ib) = xaire_req_int(nth(1, vals), op);
                    if ok2.is_none() {
                        (None, ib)
                    } else {
                        let (ok3, res) = xaire_eval_l_int2(op, ia, ib, w);
                        if ok3.is_none() {
                            (None, res)
                        } else {
                            let (ok4, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok4.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.add.ovf") || __xar_case_k == sym("l.sub.ovf") || __xar_case_k == sym("l.mul.ovf") || __xar_case_k == sym("l.add.c") || __xar_case_k == sym("l.sub.c") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 2 args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, ia) = xaire_req_int(nth(0, vals), op);
                if ok1.is_none() {
                    (None, ia)
                } else {
                    let (ok2, ib) = xaire_req_int(nth(1, vals), op);
                    if ok2.is_none() {
                        (None, ib)
                    } else {
                        let (ok3, res) = xaire_eval_l_ovf(op, ia, ib);
                        if ok3.is_none() {
                            (None, res)
                        } else {
                            let (ok4, nenv) = xaire_bind_dsts_loop(dsts, res, env, facts, chkf, dgen, mem, nth(1, fn_));
                            if ok4.is_none() {
                                (None, nenv)
                            } else {
                                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                            }
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.not") || __xar_case_k == sym("l.neg") || __xar_case_k == sym("l.popcnt") || __xar_case_k == sym("l.clz") || __xar_case_k == sym("l.ctz") || __xar_case_k == sym("l.bswap") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 1 arg")])
        } else {
            let w = (if pairp(dsts) { xaire_type_bits(nth(1, head(dsts))) } else { 64 });
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, a) = xaire_req_int(nth(0, vals), op);
                if ok1.is_none() {
                    (None, a)
                } else {
                    let rv = (if (op == "l.not") { xaire_int_wrap(xaire_u64_not(a, w), w) } else { (if (op == "l.neg") { xaire_int_wrap((0 - a), w) } else { (if (op == "l.popcnt") { xaire_popcnt(a, w) } else { (if (op == "l.clz") { xaire_clz64(a) } else { (if (op == "l.ctz") { xaire_ctz64(a) } else { xaire_bswap(a, w) }) }) }) }) });
                    let res = xaire_mk_int_typed(rv, (if pairp(dsts) { nth(1, head(dsts)) } else { "i64" }));
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.eq") || __xar_case_k == sym("l.ne") || __xar_case_k == sym("l.lt") || __xar_case_k == sym("l.le") || __xar_case_k == sym("l.gt") || __xar_case_k == sym("l.ge") || __xar_case_k == sym("l.ult") || __xar_case_k == sym("l.ule") || __xar_case_k == sym("l.ugt") || __xar_case_k == sym("l.uge") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 2 args")])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, ia) = xaire_req_int(nth(0, vals), op);
                if ok1.is_none() {
                    (None, ia)
                } else {
                    let (ok2, ib) = xaire_req_int(nth(1, vals), op);
                    if ok2.is_none() {
                        (None, ib)
                    } else {
                        let res = xaire_eval_l_cmp(op, ia, ib);
                        let (ok3, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok3.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.select") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", "l.select expects 3 args"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let res = (if al_truthy(xaire_b1_true_p(nth(0, vals))) { nth(1, vals) } else { nth(2, vals) });
                let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                if ok2.is_none() {
                    (None, nenv)
                } else {
                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                }
            }
        }
    } else if __xar_case_k == sym("l.zext") || __xar_case_k == sym("l.sext") || __xar_case_k == sym("l.trunc") {
        let dty = (if pairp(dsts) { nth(1, head(dsts)) } else { "i64" });
        let mr = xaire_extract_mty_and_rest(args, dty);
        let mty = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 1) {
            (None, vec![sym("trap"), "arity", concat(op, " expects 1 operand")])
        } else {
            let sty = xaire_op_val_type(head(rem), vt);
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, raw) = xaire_req_int(nth(0, vals), op);
                if ok1.is_none() {
                    (None, raw)
                } else {
                    let sw = xaire_type_bits(sty);
                    let dw = xaire_type_bits(mty);
                    let rv = (if (op == "l.zext") { xaire_int_wrap(xaire_uwrap(raw, sw), dw) } else { (if (op == "l.sext") { xaire_int_wrap(xaire_int_wrap(raw, sw), dw) } else { xaire_int_wrap(xaire_uwrap(raw, dw), dw) }) });
                    let res = xaire_mk_int_typed(rv, mty);
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.bitcast") {
        let dty = (if pairp(dsts) { nth(1, head(dsts)) } else { "i64" });
        let mr = xaire_extract_mty_and_rest(args, dty);
        let mty = head(mr);
        let rem = tail(mr);
        if (xaire_list_len(rem) < 1) {
            (None, vec![sym("trap"), "arity", "l.bitcast expects 1 operand"])
        } else {
            let sty = xaire_op_val_type(head(rem), vt);
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let v0 = nth(0, vals);
                let (okr, res) = (if ((mty == "f64") && ((sty == "i64") || al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))))) { {
    let (oki, iv) = xaire_req_int(v0, op);
    if oki.is_none() {
        (None, iv)
    } else {
        (true, xaire_mk_f64(xaire_bits_to_f64(iv)))
    }
} } else { (if ((mty == "i64") && ((sty == "f64") || al_truthy(xaire_tag_head_p(v0, sym("xaire-f64"))))) { {
    let (okf, fv) = xaire_req_f64(v0, op);
    if okf.is_none() {
        (None, fv)
    } else {
        (true, xaire_mk_i64(xaire_f64_to_bits(fv)))
    }
} } else { (if ((mty == "f32") && ((sty == "i32") || al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))))) { {
    let (oki, iv) = xaire_req_int(v0, op);
    if oki.is_none() {
        (None, iv)
    } else {
        (true, xaire_mk_f64(xaire_bits32_to_f64(iv)))
    }
} } else { (if ((mty == "i32") && ((sty == "f32") || al_truthy(xaire_tag_head_p(v0, sym("xaire-f64"))))) { {
    let (okf, fv) = xaire_req_f64(v0, op);
    if okf.is_none() {
        (None, fv)
    } else {
        (true, xaire_mk_int_typed(xaire_f64_to_bits32(fv), "i32"))
    }
} } else { (if ((mty == "ptr") && ((sty == "i64") || al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))))) { {
    let (oki, iv) = xaire_req_int(v0, op);
    if oki.is_none() {
        (None, iv)
    } else {
        (true, xaire_mk_ptr(iv))
    }
} } else { (if ((mty == "i64") && ((sty == "ptr") || al_truthy(xaire_tag_head_p(v0, sym("xaire-ptr"))))) { {
    let (oki, iv) = xaire_req_int(v0, op);
    if oki.is_none() {
        (None, iv)
    } else {
        (true, xaire_mk_i64(iv))
    }
} } else { (if ((mty == "i64") && ((sty == "val") || (!al_truthy(xaire_raw_p(v0))))) { {
    let (okd, dv) = xaire_deref(v0, dgen);
    if okd.is_none() {
        (None, dv)
    } else {
        (true, xaire_mk_i64(xaire_val_to_word64(dv)))
    }
} } else { (if ((mty == "val") &&
    ((sty == "i64") ||
        al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))) ||
        al_truthy(xaire_tag_head_p(v0, sym("xaire-ptr"))))) { {
    let (oki, iv) = xaire_req_int(v0, op);
    if oki.is_none() {
        (None, iv)
    } else {
        (true, xaire_word64_to_val(xaire_uwrap(iv, 64)))
    }
} } else { (true, v0) }) }) }) }) }) }) }) });
                if okr.is_none() {
                    (None, res)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.val.bits") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.val.bits expects 1 operand"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okd, dv) = xaire_deref(nth(0, vals), dgen);
                if okd.is_none() {
                    (None, dv)
                } else {
                    let w64 = (if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) ||
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-ptr"))) ||
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-i64"))) ||
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-f64"))) ||
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-b1"))) ||
                        dv.is_none() ||
                        al_eq(dv, true) ||
                        al_truthy(xaire_fixnum_p(dv))) { xaire_val_to_word64(dv) } else { (if numberp(dv) { ((xaire_str_hash56(concat("B:", dv.to_string())) * 8) + 6) } else { (if symbolp(dv) { ((xaire_str_hash56(concat("S:", symbol_to_string(dv))) * 8) + 3) } else { (if stringp(dv) { ((xaire_str_hash56(concat("T:", dv)) * 8) + 2) } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))) { ((xaire_str_hash56(concat("C:", format_sexp(dv))) * 8) + 4) } else { (if al_truthy(xaire_tag_head_p(dv, sym("xaire-hamt-fallback"))) { 341 } else { (if f64p(dv) { ((xaire_str_hash56(concat("F:", xaire_f64_to_bits(dv).to_string())) * 8) + 5) } else { (if (pairp(dv) && (!al_truthy(xaire_raw_p(dv))) && (!al_truthy(xaire_special_val_p(dv)))) { ((xaire_str_hash56(concat("P:", xaire_format_val(dv))) * 8) + 1) } else { {
                        let (okt, tg) = xaire_val_tag(dv, dgen, mem);
                        if (al_truthy(okt) && numberp(tg) && (tg >= 1) && (tg <= 6)) {
                            ((xaire_str_hash56(concat("V:", xaire_format_val(dv))) * 8) + tg)
                        } else {
                            0
                        }
                    } }) }) }) }) }) }) }) });
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(w64)], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.fix.word") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.fix.word expects 1 operand"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oki, w) = xaire_req_int(nth(0, vals), op);
                if oki.is_none() {
                    (None, w)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_fix_word_to_val(w)], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.fadd") || __xar_case_k == sym("l.fsub") || __xar_case_k == sym("l.fmul") || __xar_case_k == sym("l.fdiv") || __xar_case_k == sym("l.fsqrt") || __xar_case_k == sym("l.fma") || __xar_case_k == sym("l.cvt.i64.f64") || __xar_case_k == sym("l.cvt.f64.i64") || __xar_case_k == sym("l.cvt.f32.f64") || __xar_case_k == sym("l.cvt.f64.f32") {
        let d0ty = (if pairp(dsts) { nth(1, head(dsts)) } else { "f64" });
        let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
        if ok.is_none() {
            (None, vals)
        } else {
            let (ok3, res) = xaire_eval_l_float(op, vals, d0ty);
            if ok3.is_none() {
                (None, res)
            } else {
                let (ok4, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                if ok4.is_none() {
                    (None, nenv)
                } else {
                    (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                }
            }
        }
    } else if __xar_case_k == sym("l.fcmp") {
        let has_p = (pairp(args) && al_eq(head(head(args)), sym("imm-sym")));
        let pred = (if al_truthy(has_p) { nth(1, head(args)) } else { "eq" });
        let rem = (if al_truthy(has_p) { tail(args) } else { args });
        if (xaire_list_len(rem) < 2) {
            (None, vec![sym("trap"), "arity", "l.fcmp expects 2 float args"])
        } else {
            let (ok, vals) = xaire_eval_ops(rem, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok1, fa) = xaire_req_f64(nth(0, vals), op);
                if ok1.is_none() {
                    (None, fa)
                } else {
                    let (ok2, fb) = xaire_req_f64(nth(1, vals), op);
                    if ok2.is_none() {
                        (None, fb)
                    } else {
                        let res = xaire_mk_b1(xaire_fcmp(pred, fa, fb));
                        let (ok3, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok3.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.cycles") {
        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(xaire_st_cyc(st))], env, facts, chkf, dgen, mem, nth(1, fn_));
        if ok2.is_none() {
            (None, nenv)
        } else {
            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
        }
    } else if __xar_case_k == sym("l.clo.self") {
        let cclo = xaire_st_cur_clo(st);
        if cclo.is_none() {
            (None, vec![sym("trap"), "type", "l.clo.self called outside closure invocation"])
        } else {
            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![cclo], env, facts, chkf, dgen, mem, nth(1, fn_));
            if ok2.is_none() {
                (None, nenv)
            } else {
                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
            }
        }
    } else if __xar_case_k == sym("l.cpu.has") {
        if ((xaire_list_len(args) < 1) || (nth(1, nth(0, args))).is_none()) {
            (None, vec![sym("trap"), "arity", "l.cpu.has expects feature name"])
        } else {
            let feat = nth(1, nth(0, args));
            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_b1(xaire_cpu_has_p(feat))], env, facts, chkf, dgen, mem, nth(1, fn_));
            if ok2.is_none() {
                (None, nenv)
            } else {
                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
            }
        }
    } else if __xar_case_k == sym("l.ptr.to.i64") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.ptr.to.i64 expects 1 operand"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oki, iv) = xaire_req_int(nth(0, vals), op);
                if oki.is_none() {
                    (None, iv)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(iv)], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.i64.to.ptr") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.i64.to.ptr expects 1 operand"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oki, iv) = xaire_req_int(nth(0, vals), op);
                if oki.is_none() {
                    (None, iv)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_ptr(iv)], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.ptr.add") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "l.ptr.add expects 2 operands"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (okb, b) = xaire_req_int(nth(0, vals), op);
                if okb.is_none() {
                    (None, b)
                } else {
                    let (oko, off) = xaire_req_int(nth(1, vals), op);
                    if oko.is_none() {
                        (None, off)
                    } else {
                        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_ptr((b + off))], env, facts, chkf, dgen, mem, nth(1, fn_));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.val.from.i64") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.val.from.i64 expects 1 operand"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oki, w) = xaire_req_int(nth(0, vals), op);
                if oki.is_none() {
                    (None, w)
                } else {
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_word64_to_val(xaire_uwrap(w, 64))], env, facts, chkf, dgen, mem, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.hp.get") {
        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(xaire_st_hp(st))], env, facts, chkf, dgen, mem, nth(1, fn_));
        if ok2.is_none() {
            (None, nenv)
        } else {
            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
        }
    } else if __xar_case_k == sym("l.hp.set") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.hp.set expects 1 operand"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oki, nhp) = xaire_req_int(nth(0, vals), op);
                if oki.is_none() {
                    (None, nhp)
                } else {
                    (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, xaire_st_agen(st), mem, xaire_uwrap(nhp, 64), xaire_st_tc(st), 1, xaire_st_asize(st)))
                }
            }
        }
    } else if __xar_case_k == sym("l.hl.get") {
        let tc = xaire_st_tc(st);
        let hl0 = tc.get(-1);
        let hl = if numberp(hl0) {
            hl0
        } else {
            {
                let ne = tc.get(24);
                if numberp(ne) {
                    ne
                } else {
                    268500992
                }
            }
        };
        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(hl)], env, facts, chkf, dgen, mem, nth(1, fn_));
        if ok2.is_none() {
            (None, nenv)
        } else {
            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
        }
    } else if __xar_case_k == sym("l.hl.set") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.hl.set expects 1 operand"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (oki, nhl) = xaire_req_int(nth(0, vals), op);
                if oki.is_none() {
                    (None, nhl)
                } else {
                    let ntc = map_put(xaire_st_tc(st), -1, xaire_uwrap(nhl, 64));
                    (true, xaire_st_with_mem(st, al_wrap((pc + 1)), env, xaire_st_agen(st), mem, xaire_st_hp(st), ntc, 1, xaire_st_asize(st)))
                }
            }
        }
    } else if __xar_case_k == sym("l.fp.get") {
        let fp = (140737488355328 - ((1 + xaire_st_cfid(st)) * 64));
        let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(fp)], env, facts, chkf, dgen, mem, nth(1, fn_));
        if ok2.is_none() {
            (None, nenv)
        } else {
            (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
        }
    } else if __xar_case_k == sym("l.sym.addr") {
        if ((xaire_list_len(args) < 1) ||
            (!(al_eq(head(nth(0, args)), sym("imm-sym")))) ||
            (!(stringp(nth(1, nth(0, args)))))) {
            (None, vec![sym("trap"), "arity", "l.sym.addr expects (sym LABEL)"])
        } else {
            let sname = nth(1, nth(0, args));
            let addr = (4194304 + (xaire_str_hash56(concat("SYM:", sname)) * 8));
            let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![xaire_mk_i64(addr)], env, facts, chkf, dgen, mem, nth(1, fn_));
            if ok2.is_none() {
                (None, nenv)
            } else {
                (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), nenv))
            }
        }
    } else if __xar_case_k == sym("l.alloca") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "l.alloca expects 1 operand"])
        } else {
            let a0 = nth(0, args);
            if (!(al_eq(head(a0), sym("imm-i")))) {
                (None, vec![sym("trap"), "type", "l.alloca expects immediate integer size"])
            } else {
                let sz = nth(1, a0);
                if ((!numberp(sz)) || f64p(sz) || (sz < 1) || (sz > 65536)) {
                    (None, vec![sym("trap"), "bounds", "l.alloca size must be in 1..65536"])
                } else if ((xaire_st_fuel(st) - 1) < 0) {
                    (None, vec![sym("trap"), "fuel", "l.alloca fuel limit exhausted"])
                } else {
                    let asz = (al_div((sz + 15), 16) * 16);
                    let tc = xaire_st_tc(st);
                    let base = al_map_get_or(tc, -2, 536870912);
                    let nsp = (base + asz);
                    let m1 = xaire_zero_mem_loop(mem, base, 0, asz);
                    let ntc = map_put(tc, -2, nsp);
                    let res = xaire_mk_ptr(base);
                    let (ok2, nenv) = xaire_bind_dsts_loop(dsts, vec![res], env, facts, chkf, dgen, m1, nth(1, fn_));
                    if ok2.is_none() {
                        (None, nenv)
                    } else {
                        (true, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, xaire_st_agen(st), m1, xaire_st_hp(st), ntc, 1, xaire_st_asize(st)))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.icache.flush") {
        if (xaire_list_len(args) < 2) {
            (None, vec![sym("trap"), "arity", "l.icache.flush expects 2 operands"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let (ok0, _b) = xaire_req_int(nth(0, vals), op);
                if ok0.is_none() {
                    (None, _b)
                } else {
                    let (ok1, _l) = xaire_req_int(nth(1, vals), op);
                    if ok1.is_none() {
                        (None, _l)
                    } else {
                        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), env))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("l.fence") || __xar_case_k == sym("l.spin-hint") {
        (true, xaire_st_with_pc(st, fn_, blk, al_wrap((pc + 1)), env))
    } else if __xar_case_k == sym("l.sys") {
        let sname = (if (pairp(args) && stringp(nth(1, nth(0, args)))) { nth(1, nth(0, args)) } else { "" });
        (None, vec![sym("trap"), "cap", concat("l.sys syscall not permitted in interpreter: ", sname)])
    } else if __xar_case_k == sym("l.alloc") || __xar_case_k == sym("l.alloc.fill") || __xar_case_k == sym("l.tag") || __xar_case_k == sym("l.addr") || __xar_case_k == sym("l.load") || __xar_case_k == sym("l.load.imm") || __xar_case_k == sym("l.load.vol") || __xar_case_k == sym("l.store") || __xar_case_k == sym("l.loadx") || __xar_case_k == sym("l.storex") || __xar_case_k == sym("l.store.wb") || __xar_case_k == sym("l.memcpy") || __xar_case_k == sym("l.memset") || __xar_case_k == sym("l.tc.load") || __xar_case_k == sym("l.tc.store") || __xar_case_k == sym("l.load.acq") || __xar_case_k == sym("l.load.sc") || __xar_case_k == sym("l.store.rel") || __xar_case_k == sym("l.store.sc") || __xar_case_k == sym("l.cas") || __xar_case_k == sym("l.xchg") || __xar_case_k == sym("l.xadd") {
        xaire_eval_l_mem(inst, st)
    } else if __xar_case_k == sym("v.load") || __xar_case_k == sym("v.store") || __xar_case_k == sym("v.add") || __xar_case_k == sym("v.mul") || __xar_case_k == sym("v.fma") || __xar_case_k == sym("v.broadcast") || __xar_case_k == sym("v.cmpeq") || __xar_case_k == sym("v.movemask") || __xar_case_k == sym("v.reduce") || __xar_case_k == sym("v.or") || __xar_case_k == sym("v.widen") || __xar_case_k == sym("v.extract") || __xar_case_k == sym("v.zeroupper") {
        xaire_eval_simd(inst, st)
    } else {
        (None, vec![sym("trap"), "user", concat("unsupported instruction: ", op)])
    }
}

/// Truncates excess multi-value results or pads missing slots with `nil` to match an exact target arity.
pub fn xaire_fit_mv_vals(xs: XaaeAnyList, n: i64, acc: XaaeAnyList) -> XaaeAnyList {
    if (n <= 0) {
        reverse(acc)
    } else if xs.is_none() {
        xaire_fit_mv_vals(None, (n - 1), cons(None, acc))
    } else {
        xaire_fit_mv_vals(tail(xs), (n - 1), cons(head(xs), acc))
    }
}

/// Pops any arenas owned by a returning call frame and marks their generations dead in `dead-gens`.
pub fn xaire_drop_arenas_for_frame(astk: XaaeArenaStack, dgen: XaaeGenSet, cfid: i64) -> (XaaeArenaStack, XaaeGenSet) {
    if (pairp(astk) && (tail(head(astk)) == cfid)) {
        xaire_drop_arenas_for_frame(tail(astk), map_put(dgen, head(head(astk)), true), cfid)
    } else {
        cons(astk, dgen)
    }
}

/// Resolves a `catch-result-count` attribute (literal count, prior `call`, `handler`, or `join`) for exact MV propagation.
pub fn xaire_result_count_attr(attrs: XaaeAnyList, args: XaaeAnyList, env: XaaeEnvMap) -> Val {
    if attrs.is_none() {
        None
    } else {
        let a = head(attrs);
        if (head(a) == "catch-result-count") {
            let v = nth(1, a);
            if (numberp(v) && (!f64p(v)) && (v >= 0) && (v <= 8)) {
                v
            } else if ((v == "call") && pairp(args) && al_eq(head(head(args)), sym("var"))) {
                xaire_read_result_count(env, sym("xaire-call-results"), nth(1, head(args)))
            } else if (pairp(v) && pairp(tail(v)) && stringp(nth(1, v))) {
                if (head(v) == "handler") {
                    xaire_read_result_count(env, sym("xaire-catch-results"), nth(1, v))
                } else if (head(v) == "join") {
                    xaire_read_result_count(env, sym("xaire-join-results"), nth(1, v))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            xaire_result_count_attr(tail(attrs), args, env)
        }
    }
}

/// Slices a returned value list down to the dynamic result count when fewer values were produced than static slots.
pub fn xaire_take_result_count(vals: XaaeAnyList, count: Val) -> XaaeAnyList {
    let n = xaire_list_len(vals);
    if (count.is_none() || (count >= n)) {
        vals
    } else {
        xaire_fit_mv_vals(vals, count, None)
    }
}

/// Reads a `catch-result-handler` attribute on `ret` to forward the dynamic MV count delivered to that catch handler.
pub fn xaire_ret_result_count(attrs: XaaeAnyList, env: XaaeEnvMap) -> Val {
    if attrs.is_none() {
        None
    } else {
        let a = head(attrs);
        if (head(a) == "catch-result-handler") {
            let handler = nth(1, a);
            if stringp(handler) {
                xaire_read_result_count(env, sym("xaire-catch-results"), handler)
            } else {
                None
            }
        } else {
            xaire_ret_result_count(tail(attrs), env)
        }
    }
}

/// Main terminator dispatcher for `jump`, `br`, `switch`, `ret`, `tailcall*`, `trap`, `h.case`,
/// `unreachable`, and cross-function `h.catch-ret` with call-stack/arena unwinding and evacuation.
// local
// !caps: (!io !try)
fn xaire_exec_term(term: XaaeAnyList, st: XaaeState) -> Val {
    let op = nth(1, term);
    let args = nth(2, term);
    let fn_ = xaire_st_fn(st);
    let env = xaire_st_env(st);
    let vt = nth(6, fn_);
    let dgen = xaire_st_dgen(st);
    let mem = xaire_st_mem(st);
    let chkf = xaire_st_chkf(st);
    let mdata = xaire_st_data(st);
    let fmap = xaire_st_fmap(st);
    let __xar_case_k = head(term);
    if __xar_case_k == sym("jump") {
        if ((xaire_list_len(args) < 1) || (!(al_eq(head(nth(0, args)), sym("blk-ref"))))) {
            (None, vec![sym("trap"), "arity", "jump expects block ref"])
        } else {
            let bref = nth(0, args);
            let bname = nth(1, bref);
            let bargs = nth(2, bref);
            let attrs = nth(3, term);
            let count = (if attrs.is_none() { None } else { xaire_result_count_attr(attrs, bargs, env) });
            let nst = if (count.is_none() && (xaire_read_result_count(env, sym("xaire-join-results"), bname)).is_none()) {
                st
            } else {
                xaire_st_with_pc(st, fn_, xaire_st_blk(st), xaire_st_pc(st), xaire_save_result_count(env, sym("xaire-join-results"), bname, count))
            };
            xaire_jump_to_blk(nst, fn_, bname, bargs)
        }
    } else if __xar_case_k == sym("br") {
        if (xaire_list_len(args) < 3) {
            (None, vec![sym("trap"), "arity", "br expects cond and 2 targets"])
        } else {
            let (ok, cnd) = xaire_eval_op(nth(0, args), env, mdata, vt);
            if ok.is_none() {
                (None, cnd)
            } else {
                let bref = (if al_truthy(xaire_b1_true_p(cnd)) { nth(1, args) } else { nth(2, args) });
                xaire_jump_to_blk(st, fn_, nth(1, bref), nth(2, bref))
            }
        }
    } else if __xar_case_k == sym("switch") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "switch expects scrutinee"])
        } else {
            let (ok, v0) = xaire_eval_op(nth(0, args), env, mdata, vt);
            if ok.is_none() {
                (None, v0)
            } else {
                let (okd, dv) = xaire_deref(v0, dgen);
                if okd.is_none() {
                    (None, dv)
                } else {
                    let bref = xaire_match_case_arms(dv, tail(args), dgen);
                    if bref.is_none() {
                        (None, vec![sym("trap"), "bounds", "switch: no default block"])
                    } else {
                        xaire_jump_to_blk(st, fn_, nth(1, bref), nth(2, bref))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("ret") {
        let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
        if ok.is_none() {
            (None, vals)
        } else {
            let attrs = nth(3, term);
            let count = al_or(xaire_result_count_attr(attrs, args, env), || xaire_ret_result_count(attrs, env));
            let rvals = xaire_take_result_count(vals, count);
            let cstk = xaire_st_cstk(st);
            if cstk.is_none() {
                (None, cons(sym("done"), xaire_reify_mem_list(rvals, mem, dgen, None)))
            } else {
                let fr = head(cstk);
                let rgs = nth(8, fr);
                if al_eq(head(fr), sym("try-frame")) {
                    xaire_return_rvals(rvals, None, true, st)
                } else {
                    let (okrg, rvals1) = xaire_apply_frame_rgs(rgs, rvals, dgen, mem);
                    if okrg.is_none() {
                        (None, rvals1)
                    } else if al_eq(head(fr), sym("root-rg")) {
                        (None, cons(sym("done"), xaire_reify_mem_list(rvals1, mem, dgen, None)))
                    } else {
                        let rfn = nth(0, fr);
                        let rblk = nth(1, fr);
                        let rpc = nth(2, fr);
                        let renv = nth(3, fr);
                        let rdsts = nth(4, fr);
                        let rfid = nth(5, fr);
                        let rclo = nth(6, fr);
                        let nkstk = xaire_drop_catches_for_frame(xaire_st_kstk(st), rfid);
                        let ad = xaire_drop_arenas_for_frame(xaire_st_astk(st), dgen, xaire_st_cfid(st));
                        let nastk = head(ad);
                        let ndgen = tail(ad);
                        let rins = al_vec_ref(nth(3, rblk), al_wrap((rpc - 1)));
                        let rfacts = nth(4, rins);
                        let (ok2, nenv) = if rdsts.is_none() {
    (true, renv)
} else {
    xaire_bind_dsts_loop(rdsts, if al_truthy(nth(7, fr)) {
        xaire_fit_mv_vals(rvals1, xaire_list_len(rdsts), None)
    } else {
        rvals1
    }, xaire_save_call_result_count(rdsts, rvals1, renv), rfacts, chkf, ndgen, mem, nth(1, rfn))
};
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, vec![
                                rfn,
                                rblk,
                                rpc,
                                nenv,
                                tail(cstk),
                                nkstk,
                                nastk,
                                st[7],
                                ndgen,
                                st[9],
                                mem,
                                st[11],
                                st[12],
                                (st[13] - 1),
                                (st[14] + 1),
                                mdata,
                                fmap,
                                chkf,
                                st[18],
                                rfid,
                                st[20],
                                rclo
                            ])
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("tailcall") || __xar_case_k == sym("tailcall.u") {
        if ((xaire_list_len(args) < 1) || (nth(1, nth(0, args))).is_none()) {
            (None, vec![sym("trap"), "arity", concat(op, " expects callee")])
        } else {
            let cname = nth(1, nth(0, args));
            let callee = fmap.get(cname);
            let rg = xaire_term_retguard(nth(3, term));
            if callee.is_none() {
                (None, vec![sym("trap"), "user", concat("tailcall unknown fn: ", cname)])
            } else {
                let (ok, vals) = xaire_eval_ops(tail(args), env, mdata, vt);
                if ok.is_none() {
                    (None, vals)
                } else {
                    xaire_exec_call(callee, vals, None, true, xaire_push_tail_rg(rg, st))
                }
            }
        }
    } else if __xar_case_k == sym("tailcall.clo") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "tailcall.clo expects closure"])
        } else {
            let rg = xaire_term_retguard(nth(3, term));
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                xaire_exec_clo_call(head(vals), tail(vals), None, true, xaire_push_tail_rg(rg, st))
            }
        }
    } else if __xar_case_k == sym("tailcall.rt") {
        if ((xaire_list_len(args) < 1) || (nth(1, nth(0, args))).is_none()) {
            (None, vec![sym("trap"), "arity", "tailcall.rt expects runtime fn"])
        } else {
            let cfid = xaire_st_cfid(st);
            let kstk = xaire_st_kstk(st);
            let astk = xaire_st_astk(st);
            let rg = xaire_term_retguard(nth(3, term));
            if ((pairp(kstk) && (nth(0, head(kstk)) == cfid)) || (pairp(astk) && (tail(head(astk)) == cfid))) {
                (None, vec![sym("trap"), "user", "tailcall.rt illegal inside active catch or arena region"])
            } else {
                let rname = nth(1, nth(0, args));
                let cfn = fmap.get(nth(1, nth(0, args)));
                let st1 = xaire_push_tail_rg(rg, st);
                let (ok, vals) = xaire_eval_ops(tail(args), env, mdata, vt);
                if ok.is_none() {
                    (None, vals)
                } else if (!cfn.is_none()) {
                    xaire_exec_call(cfn, vals, None, true, st1)
                } else if (rname == "rt_b_funcall") {
                    if (xaire_list_len(vals) < 1) {
                        (None, vec![sym("trap"), "arity", "rt_b_funcall expects closure"])
                    } else {
                        xaire_exec_clo_call(head(vals), tail(vals), None, true, st1)
                    }
                } else if (rname == "rt_b_apply") {
                    if (xaire_list_len(vals) < 2) {
                        (None, vec![sym("trap"), "arity", "rt_b_apply expects closure and args"])
                    } else {
                        let (oka, fargs) = xaire_flatten_apply_args(tail(vals), dgen, mem, None);
                        if oka.is_none() {
                            (None, fargs)
                        } else {
                            xaire_exec_clo_call(head(vals), fargs, None, true, st1)
                        }
                    }
                } else if (rname == "rt_b_write_stdout") {
                    xaire_exec_write_stdout(vals, None, true, st1)
                } else if (rname == "rt_b_xa_try") {
                    xaire_exec_xa_try(vals, None, true, st1)
                } else if (rname == "rt_b_force") {
                    xaire_exec_force(vals, None, true, st1)
                } else if ((rname == "rt_b_vec_set") || (rname == "rt_fbip_vec_set") || (rname == "rt_b_put")) {
                    xaire_exec_vec_set_or_put(rname, vals, None, true, st1)
                } else {
                    let (okr, rvals) = xaire_call_rt(rname, vals, st1);
                    if okr.is_none() {
                        (None, rvals)
                    } else {
                        xaire_return_rvals(rvals, None, true, st1)
                    }
                }
            }
        }
    } else if __xar_case_k == sym("h.catch-ret") {
        if xaire_st_kstk(st).is_none() {
            (None, vec![sym("trap"), "user", "h.catch-ret with no active catch frame"])
        } else {
            let (ok, vals) = xaire_eval_ops(args, env, mdata, vt);
            if ok.is_none() {
                (None, vals)
            } else {
                let rvals = xaire_take_result_count(vals, xaire_result_count_attr(nth(3, term), args, env));
                let cf = head(xaire_st_kstk(st));
                let nkstk = tail(xaire_st_kstk(st));
                let target_fid = nth(0, cf);
                let target_fn = nth(1, cf);
                let hname = nth(2, cf);
                let senv = nth(3, cf);
                let sadepth = nth(4, cf);
                let extra = nth(5, cf);
                let sclo = nth(6, cf);
                let ncstk = xaire_unwind_cstk_to(xaire_st_cstk(st), target_fid);
                let outer_astk = xaire_unwind_arenas_to(xaire_st_astk(st), sadepth, dgen);
                let nastk = head(outer_astk);
                let ndgen = tail(outer_astk);
                let outer_gen = (if nastk.is_none() { 0 } else { head(head(nastk)) });
                let evst = vec![mem, xaire_st_hp(st), xaire_st_agen(st), xaire_st_asize(st)];
                let (oke, eres) = xaire_evacuate_list(rvals, dgen, outer_gen, evst, None);
                if oke.is_none() {
                    (None, eres)
                } else {
                    let evac_vals = head(eres);
                    let nev = tail(eres);
                    let nmem = nth(0, nev);
                    let nhp = nth(1, nev);
                    let nagen = nth(2, nev);
                    let nasize = nth(3, nev);
                    let hblk = (nth(4, target_fn)).get(hname);
                    if hblk.is_none() {
                        (None, vec![sym("trap"), "user", concat("catch handler block not found: ", hname)])
                    } else {
                        let hparams = nth(2, hblk);
                        let np = xaire_list_len(hparams);
                        let nv = xaire_list_len(evac_vals);
                        let ne = xaire_list_len(extra);
                        let cand = (if (np == 0) { None } else { (if ((ne > 0) && (np == nv)) { evac_vals } else { (if (ne > 0) { xaire_append(extra, evac_vals) } else { evac_vals }) }) });
                        let bind_vals = (if (np == 0) { None } else { xaire_fit_mv_vals(cand, np, None) });
                        let henv = xaire_save_result_count(senv, sym("xaire-catch-results"), hname, nv);
                        let (ok2, nenv) = xaire_bind_params_loop(hparams, bind_vals, henv, chkf, ndgen, nmem, concat(nth(1, target_fn), ":", hname));
                        if ok2.is_none() {
                            (None, nenv)
                        } else {
                            (true, vec![
                                target_fn,
                                hblk,
                                0,
                                nenv,
                                ncstk,
                                nkstk,
                                nastk,
                                st[7],
                                ndgen,
                                nagen,
                                nmem,
                                nhp,
                                st[12],
                                (st[13] - 1),
                                (st[14] + 1),
                                mdata,
                                fmap,
                                chkf,
                                st[18],
                                target_fid,
                                nasize,
                                sclo
                            ])
                        }
                    }
                }
            }
        }
    } else if __xar_case_k == sym("trap") {
        let kind = (if (pairp(args) && stringp(nth(1, nth(0, args)))) { nth(1, nth(0, args)) } else { "user" });
        let (ok, rvals) = (if pairp(args) { xaire_eval_ops(tail(args), env, mdata, vt) } else { (true, None) });
        if ok.is_none() {
            (None, rvals)
        } else if rvals.is_none() {
            (None, vec![sym("trap"), kind, kind])
        } else {
            let (okf, parts) = xaire_fmt_trap_vals(rvals, dgen, mem, None);
            if okf.is_none() {
                (None, parts)
            } else {
                (None, vec![sym("trap"), kind, xaire_join_sp(parts)])
            }
        }
    } else if __xar_case_k == sym("h.case") {
        if (xaire_list_len(args) < 1) {
            (None, vec![sym("trap"), "arity", "h.case expects scrutinee"])
        } else {
            let (ok, v0) = xaire_eval_op(nth(0, args), env, mdata, vt);
            if ok.is_none() {
                (None, v0)
            } else {
                let (okd, dv) = xaire_deref(v0, dgen);
                if okd.is_none() {
                    (None, dv)
                } else {
                    let bref = xaire_match_case_arms(dv, tail(args), dgen);
                    if bref.is_none() {
                        (None, vec![sym("trap"), "bounds", "h.case: no matching arm and no default"])
                    } else {
                        xaire_jump_to_blk(st, fn_, nth(1, bref), nth(2, bref))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("unreachable") {
        (None, vec![sym("trap"), "user", "reached unreachable"])
    } else {
        (None, vec![sym("trap"), "user", concat("unsupported terminator: ", op)])
    }
}

/// Unwinds the call stack down to the frame owning a `h.catch-ret` target handler, never crossing a `'try-frame`.
pub fn xaire_unwind_cstk_to(cstk: XaaeAnyList, target_fid: i64) -> XaaeAnyList {
    if cstk.is_none() {
        None
    } else {
        let fr = head(cstk);
        if (al_eq(head(fr), sym("root-rg")) ||
            al_eq(head(fr), sym("try-frame")) ||
            (nth(5, fr) < target_fid)) {
            cstk
        } else {
            xaire_unwind_cstk_to(tail(cstk), target_fid)
        }
    }
}

/// Formats a list of runtime values via `xaire-format-val` for multi-value output and trap messages.
pub fn xaire_fmt_vals_list(vals: XaaeAnyList, acc: XaaeStrList) -> XaaeStrList {
    xaire_list_map_loop(xaire_format_val, vals, acc)
}

/// Formats `(trap kind arg...)` operands with strings unquoted (matching `error` / `xa-try`) and arena/href deref.
pub fn xaire_fmt_trap_vals(vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeStrList) -> Val {
    if vals.is_none() {
        (true, reverse(acc))
    } else {
        let (ok, dv) = xaire_deref(head(vals), dgen);
        if ok.is_none() {
            (None, dv)
        } else {
            let s = (if stringp(dv) { dv } else { xaire_format_val(xaire_reify_mem_val(dv, mem)) });
            xaire_fmt_trap_vals(tail(vals), dgen, mem, cons(s, acc))
        }
    }
}

/// Syncs unpacked hot-loop registers `(fn, blk, pc, env, fuel, cyc)` back into the 22-slot engine state vector.
// local
fn xaire_sync_st(st: XaaeState, fn_: XaaeAnyList, blk: XaaeAnyList, pc: i64, env: XaaeEnvMap, fuel: i64, cyc: i64) -> XaaeState {
    vec![
        fn_,
        blk,
        pc,
        env,
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        st[9],
        st[10],
        st[11],
        st[12],
        fuel,
        cyc,
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        st[20],
        st[21]
    ]
}

/// Fast-path lookup for a `'var` operand (or `'imm-i`/`'imm-nil`/`'imm-t`) in `xaire-bind-call-fast`/`xaire-bind-edge-fast`.
// local
fn xaire_eval_edge_op(op: XaaeAnyList, src_env: XaaeEnvMap, mdata: XaaeStrMap, vt: XaaeStrMap) -> Val {
    if al_eq(head(op), sym("var")) {
        let v = al_map_get_or(src_env, head(tail(op)), xaire_missing_operand);
        if al_eq(v, xaire_missing_operand) {
            (None, None)
        } else {
            (true, v)
        }
    } else {
        xaire_eval_op(op, src_env, mdata, vt)
    }
}

/// Evaluates 0..3 edge/call operands against `src-env` and binds them in parallel into `dst-env` without an intermediate list.
// local
fn xaire_bind_edge_fast(params: XaaeAnyList, arg_ops: XaaeAnyList, src_env: XaaeEnvMap, dst_env: XaaeEnvMap, mdata: XaaeStrMap, vt: XaaeStrMap) -> Val {
    if (params.is_none() && arg_ops.is_none()) {
        (true, dst_env)
    } else if (pairp(params) && pairp(arg_ops)) {
        let p1 = tail(params);
        let a1 = tail(arg_ops);
        if (p1.is_none() && a1.is_none()) {
            let (ok0, v0) = xaire_eval_edge_op(head(arg_ops), src_env, mdata, vt);
            if ok0.is_none() {
                (None, None)
            } else {
                (true, map_put(dst_env, head(head(params)), v0))
            }
        } else if (pairp(p1) && pairp(a1)) {
            let p2 = tail(p1);
            let a2 = tail(a1);
            if (p2.is_none() && a2.is_none()) {
                let (ok0, v0) = xaire_eval_edge_op(head(arg_ops), src_env, mdata, vt);
                if ok0.is_none() {
                    (None, None)
                } else {
                    let (ok1, v1) = xaire_eval_edge_op(head(a1), src_env, mdata, vt);
                    if ok1.is_none() {
                        (None, None)
                    } else {
                        (true, map_put(map_put(dst_env, head(head(params)), v0), head(head(p1)), v1))
                    }
                }
            } else if (pairp(p2) && tail(p2).is_none() && pairp(a2) && tail(a2).is_none()) {
                let (ok0, v0) = xaire_eval_edge_op(head(arg_ops), src_env, mdata, vt);
                if ok0.is_none() {
                    (None, None)
                } else {
                    let (ok1, v1) = xaire_eval_edge_op(head(a1), src_env, mdata, vt);
                    if ok1.is_none() {
                        (None, None)
                    } else {
                        let (ok2, v2) = xaire_eval_edge_op(head(a2), src_env, mdata, vt);
                        if ok2.is_none() {
                            (None, None)
                        } else {
                            (true, map_put(map_put(map_put(dst_env, head(head(params)), v0), head(head(p1)), v1), head(head(p2)), v2))
                        }
                    }
                }
            } else {
                (None, None)
            }
        } else {
            (None, None)
        }
    } else {
        (None, None)
    }
}

/// Evaluates 0..3 call operands against `src-env` and binds both `fparams` and `eparams` into a fresh frame map in one pass.
// local
fn xaire_bind_call_fast(fparams: XaaeAnyList, eparams: XaaeAnyList, arg_ops: XaaeAnyList, src_env: XaaeEnvMap, mdata: XaaeStrMap, vt: XaaeStrMap) -> Val {
    if (fparams.is_none() && eparams.is_none() && arg_ops.is_none()) {
        (true, HashMap::new())
    } else if (pairp(fparams) && pairp(eparams) && pairp(arg_ops)) {
        let f1 = tail(fparams);
        let e1 = tail(eparams);
        let a1 = tail(arg_ops);
        let fn0 = head(head(fparams));
        let en0 = head(head(eparams));
        if (f1.is_none() && e1.is_none() && a1.is_none()) {
            let op0 = head(arg_ops);
            let v0 = if al_eq(head(op0), sym("var")) {
                al_map_get_or(src_env, head(tail(op0)), xaire_missing_operand)
            } else {
                xaire_missing_operand
            };
            if (!(al_eq(v0, xaire_missing_operand))) {
                let m0 = map_put(HashMap::new(), fn0, v0);
                (true, (if (fn0 == en0) { m0 } else { map_put(m0, en0, v0) }))
            } else {
                let (ok0, rv0) = xaire_eval_op(op0, src_env, mdata, vt);
                if ok0.is_none() {
                    (None, None)
                } else {
                    let m0 = map_put(HashMap::new(), fn0, rv0);
                    (true, (if (fn0 == en0) { m0 } else { map_put(m0, en0, rv0) }))
                }
            }
        } else if (pairp(f1) && pairp(e1) && pairp(a1)) {
            let f2 = tail(f1);
            let e2 = tail(e1);
            let a2 = tail(a1);
            let fn1 = head(head(f1));
            let en1 = head(head(e1));
            if (f2.is_none() && e2.is_none() && a2.is_none()) {
                let op0 = head(arg_ops);
                let op1 = head(a1);
                let v0 = if al_eq(head(op0), sym("var")) {
                    al_map_get_or(src_env, head(tail(op0)), xaire_missing_operand)
                } else {
                    xaire_missing_operand
                };
                let v1 = if al_eq(head(op1), sym("var")) {
                    al_map_get_or(src_env, head(tail(op1)), xaire_missing_operand)
                } else {
                    xaire_missing_operand
                };
                if ((!(al_eq(v0, xaire_missing_operand))) && (!(al_eq(v1, xaire_missing_operand)))) {
                    let m0 = map_put(map_put(HashMap::new(), fn0, v0), fn1, v1);
                    let m1 = (if (fn0 == en0) { m0 } else { map_put(m0, en0, v0) });
                    (true, (if (fn1 == en1) { m1 } else { map_put(m1, en1, v1) }))
                } else {
                    let (ok0, rv0) = xaire_eval_op(op0, src_env, mdata, vt);
                    if ok0.is_none() {
                        (None, None)
                    } else {
                        let (ok1, rv1) = xaire_eval_op(op1, src_env, mdata, vt);
                        if ok1.is_none() {
                            (None, None)
                        } else {
                            let m0 = map_put(map_put(HashMap::new(), fn0, rv0), fn1, rv1);
                            let m1 = (if (fn0 == en0) { m0 } else { map_put(m0, en0, rv0) });
                            (true, (if (fn1 == en1) { m1 } else { map_put(m1, en1, rv1) }))
                        }
                    }
                }
            } else if (pairp(f2) &&
                tail(f2).is_none() &&
                pairp(e2) &&
                tail(e2).is_none() &&
                pairp(a2) &&
                tail(a2).is_none()) {
                let fn2 = head(head(f2));
                let en2 = head(head(e2));
                let op0 = head(arg_ops);
                let op1 = head(a1);
                let op2 = head(a2);
                let v0 = if al_eq(head(op0), sym("var")) {
                    al_map_get_or(src_env, head(tail(op0)), xaire_missing_operand)
                } else {
                    xaire_missing_operand
                };
                let v1 = if al_eq(head(op1), sym("var")) {
                    al_map_get_or(src_env, head(tail(op1)), xaire_missing_operand)
                } else {
                    xaire_missing_operand
                };
                let v2 = if al_eq(head(op2), sym("var")) {
                    al_map_get_or(src_env, head(tail(op2)), xaire_missing_operand)
                } else {
                    xaire_missing_operand
                };
                if ((!(al_eq(v0, xaire_missing_operand))) &&
                    (!(al_eq(v1, xaire_missing_operand))) &&
                    (!(al_eq(v2, xaire_missing_operand)))) {
                    let m0 = map_put(map_put(map_put(HashMap::new(), fn0, v0), fn1, v1), fn2, v2);
                    let m1 = (if (fn0 == en0) { m0 } else { map_put(m0, en0, v0) });
                    let m2 = (if (fn1 == en1) { m1 } else { map_put(m1, en1, v1) });
                    (true, (if (fn2 == en2) { m2 } else { map_put(m2, en2, v2) }))
                } else {
                    let (ok0, rv0) = xaire_eval_op(op0, src_env, mdata, vt);
                    if ok0.is_none() {
                        (None, None)
                    } else {
                        let (ok1, rv1) = xaire_eval_op(op1, src_env, mdata, vt);
                        if ok1.is_none() {
                            (None, None)
                        } else {
                            let (ok2, rv2) = xaire_eval_op(op2, src_env, mdata, vt);
                            if ok2.is_none() {
                                (None, None)
                            } else {
                                let m0 = map_put(map_put(map_put(HashMap::new(), fn0, rv0), fn1, rv1), fn2, rv2);
                                let m1 = (if (fn0 == en0) { m0 } else { map_put(m0, en0, rv0) });
                                let m2 = (if (fn1 == en1) { m1 } else { map_put(m1, en1, rv1) });
                                (true, (if (fn2 == en2) { m2 } else { map_put(m2, en2, rv2) }))
                            }
                        }
                    }
                }
            } else {
                (None, None)
            }
        } else {
            (None, None)
        }
    } else {
        (None, None)
    }
}

/// Fast-path lookup macro for an SSA variable operand in `env`, returning `xaire-missing-operand` when non-var or unbound.
// macro
pub fn xaire_fast_var(op: Val, env: Val) -> Val {
    vec![sym("let"), vec![vec![sym("_xfv_op"), op]], vec![sym("if"), vec![sym("eq"), vec![sym("car"), sym("_xfv_op")], vec![sym("quote"), sym("var")]], vec![sym("get-or"), env, vec![sym("cadr"), sym("_xfv_op")], sym("xaire-missing-operand")], sym("xaire-missing-operand")]]
}

/// Cold fallback for instructions/terminators that mutate memory, stack, or take slow/trapping paths.
// local
// !caps: (!io !try)
fn xaire_step_slow_inst(inst: XaaeAnyList, fn_: XaaeAnyList, blk: XaaeAnyList, pc: i64, env: XaaeEnvMap, fuel: i64, cyc: i64, st: XaaeState) -> Val {
    let st1 = xaire_sync_st(st, fn_, blk, pc, env, fuel, cyc);
    let (ok, res) = xaire_exec_inst(inst, st1);
    if (!ok.is_none()) {
        let nfn = res[0];
        let nblk = res[1];
        let ninsts = nth(3, nblk);
        xaire_step_loop_fast(nfn, nblk, ninsts, ninsts.len(), res[2], res[3], res[13], res[14], res)
    } else {
        let (ok2, res2) = xaire_unwind_trap(res, st1);
        if (!ok2.is_none()) {
            let nfn = res2[0];
            let nblk = res2[1];
            let ninsts = nth(3, nblk);
            xaire_step_loop_fast(nfn, nblk, ninsts, ninsts.len(), res2[2], res2[3], res2[13], res2[14], res2)
        } else if (pairp(res2) && al_eq(head(res2), sym("xaire-halt"))) {
            (nth(1, res2), nth(2, res2))
        } else {
            (res2, xaire_st_tc(st1))
        }
    }
}

/// Cold fallback for terminators not handled inline by `xaire-step-loop-fast`.
// local
// !caps: (!io !try)
fn xaire_step_slow_term(term: XaaeAnyList, fn_: XaaeAnyList, blk: XaaeAnyList, pc: i64, env: XaaeEnvMap, fuel: i64, cyc: i64, st: XaaeState) -> Val {
    let st1 = xaire_sync_st(st, fn_, blk, pc, env, fuel, cyc);
    let (ok, res) = xaire_exec_term(term, st1);
    if (!ok.is_none()) {
        let nfn = res[0];
        let nblk = res[1];
        let ninsts = nth(3, nblk);
        xaire_step_loop_fast(nfn, nblk, ninsts, ninsts.len(), res[2], res[3], res[13], res[14], res)
    } else {
        let (ok2, res2) = xaire_unwind_trap(res, st1);
        if (!ok2.is_none()) {
            let nfn = res2[0];
            let nblk = res2[1];
            let ninsts = nth(3, nblk);
            xaire_step_loop_fast(nfn, nblk, ninsts, ninsts.len(), res2[2], res2[3], res2[13], res2[14], res2)
        } else if (pairp(res2) && al_eq(head(res2), sym("xaire-halt"))) {
            (nth(1, res2), nth(2, res2))
        } else {
            (res2, xaire_st_tc(st1))
        }
    }
}

/// Unpacked tail-recursive hot step loop keeping `(fn, blk, insts, ninsts, pc, env, fuel, cyc)` in registers
/// and executing pure AIR-H arithmetic, comparisons, constants, branches, jumps, and tailcalls with zero state-vector copies.
// local
// !caps: (!io !try)
fn xaire_step_loop_fast(fn_: XaaeAnyList, blk: XaaeAnyList, insts: Vec<Val>, ninsts: i64, pc: i64, env: XaaeEnvMap, fuel: i64, cyc: i64, st: XaaeState) -> Val {
    if (fuel <= 0) {
        (vec![sym("trap"), "fuel", "fuel limit exhausted"], xaire_st_tc(st))
    } else if (pc < ninsts) {
        let inst = al_vec_ref(insts, pc);
        let tag = head(inst);
        let dsts = head(tail(inst));
        let args = head(tail(tail(tail(inst))));
        let facts = head(tail(tail(tail(tail(inst)))));
        let chkf = xaire_st_chkf(st);
        if (pairp(dsts) && tail(dsts).is_none() && (chkf.is_none() || facts.is_none())) {
            let dnm = head(head(dsts));
            let __xar_case_k = tag;
            if __xar_case_k == sym("h.const") {
                if pairp(args) {
                    let op0 = head(args);
                    let t0 = head(op0);
                    if (al_eq(t0, sym("imm-i")) || al_eq(t0, sym("imm-f"))) {
                        xaire_step_loop_fast(fn_, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, head(tail(op0))), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    } else {
                        xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                    }
                } else {
                    xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("h.add") || __xar_case_k == sym("h.sub") || __xar_case_k == sym("h.mul") || __xar_case_k == sym("h.div") || __xar_case_k == sym("h.mod") {
                if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
                    let v0 = xaire_fast_var(head(args), env);
                    let v1 = xaire_fast_var(head(tail(args)), env);
                    if (numberp(v0) &&
                        numberp(v1) &&
                        (((!(al_eq(tag, sym("h.div")))) && (!(al_eq(tag, sym("h.mod"))))) || (!(v1 == 0)))) {
                        let r = {
                            let __xar_case_k_2 = tag;
                            if __xar_case_k_2 == sym("h.add") {
                                (v0 + v1)
                            } else if __xar_case_k_2 == sym("h.sub") {
                                (v0 - v1)
                            } else if __xar_case_k_2 == sym("h.mul") {
                                (v0 * v1)
                            } else if __xar_case_k_2 == sym("h.div") {
                                al_div(v0, v1)
                            } else {
                                al_mod(v0, v1)
                            }
                        };
                        if (xaire_st_astk(st).is_none() || al_truthy(xaire_fixnum_p(r))) {
                            xaire_step_loop_fast(fn_, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, r), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                        } else {
                            xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                        }
                    } else {
                        xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                    }
                } else {
                    xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("h.lt") || __xar_case_k == sym("h.le") || __xar_case_k == sym("h.gt") || __xar_case_k == sym("h.ge") || __xar_case_k == sym("h.num.eq") {
                if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
                    let v0 = xaire_fast_var(head(args), env);
                    let v1 = xaire_fast_var(head(tail(args)), env);
                    if (numberp(v0) && numberp(v1)) {
                        let b = {
                            let __xar_case_k_2 = tag;
                            if __xar_case_k_2 == sym("h.lt") {
                                (v0 < v1)
                            } else if __xar_case_k_2 == sym("h.le") {
                                (v0 <= v1)
                            } else if __xar_case_k_2 == sym("h.gt") {
                                (v0 > v1)
                            } else if __xar_case_k_2 == sym("h.ge") {
                                (v0 >= v1)
                            } else {
                                (v0 == v1)
                            }
                        };
                        xaire_step_loop_fast(fn_, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, (if al_truthy(b) { vec![sym("xaire-b1"), true] } else { vec![sym("xaire-b1"), None] })), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    } else {
                        xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                    }
                } else {
                    xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("h.fx.add") || __xar_case_k == sym("h.fx.sub") || __xar_case_k == sym("h.fx.mul") || __xar_case_k == sym("h.fx.and") || __xar_case_k == sym("h.fx.or") || __xar_case_k == sym("h.fx.xor") || __xar_case_k == sym("h.fx.shl") || __xar_case_k == sym("h.fx.shr") {
                if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
                    let v0 = xaire_fast_var(head(args), env);
                    let v1 = xaire_fast_var(head(tail(args)), env);
                    if (al_truthy(xaire_fixnum_p(v0)) && al_truthy(xaire_fixnum_p(v1))) {
                        let r = {
                            let __xar_case_k_2 = tag;
                            if __xar_case_k_2 == sym("h.fx.add") {
                                al_wrap((v0 + v1))
                            } else if __xar_case_k_2 == sym("h.fx.sub") {
                                al_wrap((v0 - v1))
                            } else if __xar_case_k_2 == sym("h.fx.mul") {
                                al_wrap((v0 * v1))
                            } else if __xar_case_k_2 == sym("h.fx.and") {
                                (v0 & v1)
                            } else if __xar_case_k_2 == sym("h.fx.or") {
                                (v0 | v1)
                            } else if __xar_case_k_2 == sym("h.fx.xor") {
                                (v0 ^ v1)
                            } else if __xar_case_k_2 == sym("h.fx.shl") {
                                al_wrap((v0 << ((v1 & 63) & 63)))
                            } else {
                                (v0 >> ((v1 & 63) & 63))
                            }
                        };
                        xaire_step_loop_fast(fn_, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, r), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    } else {
                        xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                    }
                } else {
                    xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("h.fx.eq") || __xar_case_k == sym("h.fx.lt") || __xar_case_k == sym("h.fx.le") || __xar_case_k == sym("h.fx.gt") || __xar_case_k == sym("h.fx.ge") {
                if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
                    let v0 = xaire_fast_var(head(args), env);
                    let v1 = xaire_fast_var(head(tail(args)), env);
                    if (al_truthy(xaire_fixnum_p(v0)) && al_truthy(xaire_fixnum_p(v1))) {
                        let b = {
                            let __xar_case_k_2 = tag;
                            if __xar_case_k_2 == sym("h.fx.eq") {
                                (v0 == v1)
                            } else if __xar_case_k_2 == sym("h.fx.lt") {
                                (v0 < v1)
                            } else if __xar_case_k_2 == sym("h.fx.le") {
                                (v0 <= v1)
                            } else if __xar_case_k_2 == sym("h.fx.gt") {
                                (v0 > v1)
                            } else {
                                (v0 >= v1)
                            }
                        };
                        xaire_step_loop_fast(fn_, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, (if al_truthy(b) { vec![sym("xaire-b1"), true] } else { vec![sym("xaire-b1"), None] })), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    } else {
                        xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                    }
                } else {
                    xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("h.eq") || __xar_case_k == sym("h.ne") {
                if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
                    let v0 = xaire_fast_var(head(args), env);
                    let v1 = xaire_fast_var(head(tail(args)), env);
                    if ((!(al_eq(v0, xaire_missing_operand))) &&
                        (!(al_eq(v1, xaire_missing_operand))) &&
                        (!pairp(v0)) &&
                        (!pairp(v1))) {
                        let b = (if al_eq(tag, sym("h.eq")) { al_eq(v0, v1) } else { (!(al_eq(v0, v1))) });
                        xaire_step_loop_fast(fn_, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, (if al_truthy(b) { vec![sym("xaire-b1"), true] } else { vec![sym("xaire-b1"), None] })), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    } else {
                        xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                    }
                } else {
                    xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("h.null?") {
                if (pairp(args) && tail(args).is_none()) {
                    let v0 = xaire_fast_var(head(args), env);
                    if ((!(al_eq(v0, xaire_missing_operand))) && (!pairp(v0))) {
                        xaire_step_loop_fast(fn_, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, (if v0.is_none() { vec![sym("xaire-b1"), true] } else { vec![sym("xaire-b1"), None] })), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    } else {
                        xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                    }
                } else {
                    xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else {
                xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
            }
        } else {
            xaire_step_slow_inst(inst, fn_, blk, pc, env, fuel, cyc, st)
        }
    } else {
        let term = nth(4, blk);
        let ttag = head(term);
        let targs = head(tail(tail(term)));
        let chkf = xaire_st_chkf(st);
        if (!chkf.is_none()) {
            xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
        } else {
            let __xar_case_k = ttag;
            if __xar_case_k == sym("br") {
                if (pairp(targs) && pairp(tail(targs)) && pairp(tail(tail(targs)))) {
                    let cnd = xaire_fast_var(head(targs), env);
                    if al_eq(cnd, xaire_missing_operand) {
                        xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                    } else {
                        let bref = (if al_truthy(xaire_b1_true_p(cnd)) { head(tail(targs)) } else { head(tail(tail(targs))) });
                        let tblk = (nth(4, fn_)).get(head(tail(bref)));
                        if tblk.is_none() {
                            xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                        } else {
                            let (ok, nenv) = xaire_bind_edge_fast(nth(2, tblk), head(tail(tail(bref))), env, env, xaire_st_data(st), nth(6, fn_));
                            if ok.is_none() {
                                xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                            } else {
                                let ni = nth(3, tblk);
                                xaire_step_loop_fast(fn_, tblk, ni, ni.len(), 0, nenv, al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                            }
                        }
                    }
                } else {
                    xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("jump") {
                if (head(tail(tail(tail(term)))).is_none() &&
                    pairp(targs) &&
                    al_eq(head(head(targs)), sym("blk-ref")) &&
                    (al_map_get_or(env, sym("xaire-join-results"), None)).is_none()) {
                    let bref = head(targs);
                    let tblk = (nth(4, fn_)).get(head(tail(bref)));
                    if tblk.is_none() {
                        xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                    } else {
                        let (ok, nenv) = xaire_bind_edge_fast(nth(2, tblk), head(tail(tail(bref))), env, env, xaire_st_data(st), nth(6, fn_));
                        if ok.is_none() {
                            xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                        } else {
                            let ni = nth(3, tblk);
                            xaire_step_loop_fast(fn_, tblk, ni, ni.len(), 0, nenv, al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                        }
                    }
                } else {
                    xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else if __xar_case_k == sym("tailcall") || __xar_case_k == sym("tailcall.u") {
                if (head(tail(tail(tail(term)))).is_none() &&
                    xaire_st_kstk(st).is_none() &&
                    xaire_st_astk(st).is_none() &&
                    pairp(targs) &&
                    (!head(tail(head(targs))).is_none())) {
                    let callee = xaire_st_fmap(st).get(head(tail(head(targs))));
                    if callee.is_none() {
                        xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                    } else {
                        let eblk = (nth(4, callee)).get(nth(5, callee));
                        if (!eblk.is_none()) {
                            let (ok, env2) = xaire_bind_call_fast(nth(2, callee), nth(2, eblk), tail(targs), env, xaire_st_data(st), nth(6, fn_));
                            if ok.is_none() {
                                xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                            } else {
                                let ni = nth(3, eblk);
                                let st2 = (if xaire_st_cur_clo(st).is_none() { st } else { map_put(st, 21, None) });
                                xaire_step_loop_fast(callee, eblk, ni, ni.len(), 0, env2, al_wrap((fuel - 1)), al_wrap((cyc + 1)), st2)
                            }
                        } else {
                            xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                        }
                    }
                } else {
                    xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
                }
            } else {
                xaire_step_slow_term(term, fn_, blk, pc, env, fuel, cyc, st)
            }
        }
    }
}

/// Main trampoline step loop (100% tail-recursive), returning (values outcome final-tc) with `xa-try` trap unwinding.
// local
// !caps: (!io !try)
fn xaire_step_loop(st: XaaeState) -> Val {
    let fn_ = xaire_st_fn(st);
    let blk = xaire_st_blk(st);
    let insts = nth(3, blk);
    xaire_step_loop_fast(fn_, blk, insts, insts.len(), xaire_st_pc(st), xaire_st_env(st), xaire_st_fuel(st), xaire_st_cyc(st), st)
}

/// Coerces a parsed CLI literal argument into the raw AIR-L wrapper expected by an entry parameter's declared type.
pub fn xaire_coerce_cli_arg(arg: Val, pty: Val) -> Val {
    if (pty == "i64") {
        xaire_mk_i64((if numberp(arg) { arg } else { 0 }))
    } else if (pty == "i32") {
        xaire_mk_int_typed((if numberp(arg) { arg } else { 0 }), "i32")
    } else if (pty == "i16") {
        xaire_mk_int_typed((if numberp(arg) { arg } else { 0 }), "i16")
    } else if (pty == "i8") {
        xaire_mk_int_typed((if numberp(arg) { arg } else { 0 }), "i8")
    } else if (pty == "f64") {
        xaire_mk_f64((if f64p(arg) { arg } else { (if numberp(arg) { f64(arg) } else { f64(0) }) }))
    } else if (pty == "f32") {
        xaire_mk_f64(xaire_round_f32((if f64p(arg) { arg } else { (if numberp(arg) { f64(arg) } else { f64(0) }) })))
    } else if (pty == "b1") {
        xaire_mk_b1((!arg.is_none()))
    } else if (pty == "ptr") {
        xaire_mk_ptr((if numberp(arg) { arg } else { 0 }))
    } else {
        arg
    }
}

/// Coerces CLI arguments pairwise against the entry function's parameter list.
pub fn xaire_coerce_cli_args(args: XaaeAnyList, params: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList {
    if args.is_none() {
        reverse(acc)
    } else if params.is_none() {
        xaire_append(reverse(acc), args)
    } else {
        xaire_coerce_cli_args(tail(args), tail(params), cons(xaire_coerce_cli_arg(head(args), nth(1, head(params))), acc))
    }
}

/// Writes a `raw` data section's byte sequence into virtual memory and yields the updated memory and byte length.
pub fn xaire_write_raw_bytes_loop(mem: XaaeMemMap, addr: Val, bs: XaaeIntList, i: i64) -> Val {
    if bs.is_none() {
        (mem, i)
    } else {
        xaire_write_raw_bytes_loop(xaire_write_byte(mem, (addr + i), head(bs)), addr, tail(bs), al_wrap((i + 1)))
    }
}

/// Allocates all `xaire-raw-bytes` module data buffers into virtual memory (8-byte aligned from
/// 0x08000000) and rebinds their data labels to raw pointers.
pub fn xaire_materialize_raw_data_loop(keys: XaaeStrList, mdata: XaaeStrMap, mem: XaaeMemMap, dptr: Val) -> Val {
    if keys.is_none() {
        (mdata, mem)
    } else {
        let k = head(keys);
        let v = mdata.get(k);
        if al_truthy(xaire_tag_head_p(v, sym("xaire-raw-bytes"))) {
            let (nmem, nbytes) = xaire_write_raw_bytes_loop(mem, dptr, nth(1, v), 0);
            let step = (if (nbytes <= 0) { 8 } else { (al_div((nbytes + 7), 8) * 8) });
            let nmdata = map_put(mdata, k, xaire_mk_ptr(dptr));
            xaire_materialize_raw_data_loop(tail(keys), nmdata, nmem, (dptr + step))
        } else {
            xaire_materialize_raw_data_loop(tail(keys), mdata, mem, dptr)
        }
    }
}

/// Extracts the concatenated stdout string recorded in TC slot -3 when running with I/O capture enabled.
pub fn xaire_tc_captured_stdout(tc: XaaeMemMap) -> String {
    let cap = tc.get(-3);
    if (pairp(cap) && al_eq(head(cap), sym("capture"))) {
        bytes_concat(reverse(tail(cap)))
    } else {
        ""
    }
}

/// Materializes raw data, selects the entry function, binds coerced CLI args, and runs the step loop
/// with optional stdout capture into TC slot -3 (returning `(values outcome captured-stdout)`).
// !caps: (!io !try)
pub fn xaire_eval_module_opts(mod_: XaaeAnyList, fn_name_opt: Option<String>, cli_args: XaaeAnyList, fuel: Val, check_facts: bool, capture_io: bool) -> (XaaeAnyList, String) {
    let mdata0 = nth(2, mod_);
    let fmap = nth(3, mod_);
    let forder = nth(4, mod_);
    let fname = (if (!fn_name_opt.is_none()) { fn_name_opt } else { (if fmap.contains_key("xa_main") { "xa_main" } else { (if fmap.contains_key("main") { "main" } else { al_list_head_or(forder, "xa_main") }) }) });
    let entry_fn = fmap.get(fname);
    if entry_fn.is_none() {
        (vec![sym("trap"), "user", concat("function not found: ", fname)], "")
    } else {
        let (mdata, mem) = xaire_materialize_raw_data_loop(map_keys(mdata0), mdata0, HashMap::new(), 134217728);
        let fparams = nth(2, entry_fn);
        let cargs = xaire_coerce_cli_args(cli_args, fparams, None);
        let bmap = nth(4, entry_fn);
        let eblk = bmap.get(nth(5, entry_fn));
        let tc0 = xaire_tc_init();
        let tc = (if al_truthy(capture_io) { map_put(tc0, -3, cons(sym("capture"), None)) } else { tc0 });
        let (ok, env1) = xaire_bind_params_loop(fparams, cargs, HashMap::new(), check_facts, HashMap::new(), mem, fname);
        if ok.is_none() {
            (env1, "")
        } else {
            let (ok2, env2) = xaire_bind_params_loop(nth(2, eblk), cargs, env1, check_facts, HashMap::new(), mem, concat(fname, ":entry"));
            if ok2.is_none() {
                (env2, "")
            } else {
                let (res, final_tc) = xaire_step_loop(vec![
    entry_fn,
    eblk,
    0,
    env2,
    None,
    None,
    None,
    1,
    HashMap::new(),
    HashMap::new(),
    mem,
    xaire_hp_init(),
    tc,
    fuel,
    0,
    mdata,
    fmap,
    check_facts,
    1,
    0,
    HashMap::new(),
    None
]);
                let erets = nth(3, entry_fn);
                let en = xaire_list_len(erets);
                let fres = if (pairp(res) &&
                        al_eq(head(res), sym("done")) &&
                        (!(al_truthy(xaire_var_results_p(nth(7, entry_fn))))) &&
                        (en >= 1) &&
                        (xaire_list_len(tail(res)) < en)) {
                    cons(sym("done"), xaire_fit_mv_vals(tail(res), en, None))
                } else {
                    res
                };
                (fres, xaire_tc_captured_stdout(final_tc))
            }
        }
    }
}

/// Materializes raw data, selects the entry function (`--call`, `xa_main`, `main`, or first func),
/// binds coerced CLI args, and starts the trampoline step loop.
// !caps: (!io !try)
pub fn xaire_eval_module(mod_: XaaeAnyList, fn_name_opt: Option<String>, cli_args: XaaeAnyList, fuel: Val, check_facts: bool) -> XaaeAnyList {
    let (res, _out): (XaaeAnyList, String) = xaire_eval_module_opts(mod_, fn_name_opt, cli_args, fuel, check_facts, None);
    res
}

/// Parses an AIR module source string and executes it, turning parse failures into `(trap "parse" ...)` results.
// !caps: (!io !try)
pub fn xaire_run_src(src: Val, fn_name: Option<String>, args: XaaeAnyList, fuel: Val, check_facts: bool) -> XaaeAnyList {
    let mr = xaire_parse_module(src);
    if al_truthy(xaire_err_p(mr)) {
        vec![sym("trap"), "parse", tail(mr)]
    } else {
        xaire_eval_module(tail(mr), fn_name, args, fuel, check_facts)
    }
}

/// Parses and runs an AIR module with stdout capture enabled, returning `(values outcome captured-stdout)`.
// !caps: (!io !try)
pub fn xaire_run_src_io(src: Val, fn_name: Option<String>, args: XaaeAnyList, fuel: Val, check_facts: bool) -> (XaaeAnyList, String) {
    let mr = xaire_parse_module(src);
    if al_truthy(xaire_err_p(mr)) {
        (vec![sym("trap"), "parse", tail(mr)], "")
    } else {
        xaire_eval_module_opts(tail(mr), fn_name, args, fuel, check_facts, true)
    }
}

/// Formats a terminal interpreter outcome (`done`, `trap`, or `fact-fail`) into its canonical CLI/test output line.
pub fn xaire_res_ok_str(res: XaaeAnyList) -> String {
    if al_eq(head(res), sym("done")) {
        let vs = tail(res);
        if vs.is_none() {
            "(values)"
        } else if tail(vs).is_none() {
            xaire_format_val(head(vs))
        } else {
            concat("(values ", concat(xaire_join_sp(xaire_fmt_vals_list(vs, None)), ")"))
        }
    } else if al_eq(head(res), sym("trap")) {
        concat("(trap ", concat(nth(1, res), concat(" ", concat(format_sexp(nth(2, res)), ")"))))
    } else {
        concat("(fact-fail ", concat(format_sexp(nth(1, res)), ")"))
    }
}

/// Executes one self-test AIR module against an expected result tag/value and records its pass/fail entry.
// local
// !caps: (!io !try)
fn xaire_st_check(name: String, src: String, fn_: Option<String>, args: XaaeAnyList, fuel: Val, chk: bool, exp_tag: Symbol, exp_val: String, acc: XaaeStList) -> XaaeStList {
    let (res, _out): (XaaeAnyList, String) = xaire_run_src_io(src, fn_, args, fuel, chk);
    let tag = head(res);
    let pass = (if (!(al_eq(tag, exp_tag))) { None } else { (if al_eq(exp_tag, sym("done")) { (xaire_res_ok_str(res) == exp_val) } else { (if al_eq(exp_tag, sym("trap")) { (nth(1, res) == exp_val) } else { (if al_eq(exp_tag, sym("fact-fail")) { true } else { None }) }) }) });
    cons(vec![name, pass, xaire_res_ok_str(res), exp_val], acc)
}

/// Executes one self-test AIR module with stdout capture and verifies both outcome and exact stdout bytes.
// local
// !caps: (!io !try)
fn xaire_st_check_io(name: String, src: String, fn_: Option<String>, args: XaaeAnyList, fuel: Val, chk: bool, exp_tag: Symbol, exp_val: String, exp_out: String, acc: XaaeStList) -> XaaeStList {
    let (res, out): (XaaeAnyList, String) = xaire_run_src_io(src, fn_, args, fuel, chk);
    let tag = head(res);
    let res_ok = (if (!(al_eq(tag, exp_tag))) { None } else { (if al_eq(exp_tag, sym("done")) { (xaire_res_ok_str(res) == exp_val) } else { (if al_eq(exp_tag, sym("trap")) { (nth(1, res) == exp_val) } else { (if al_eq(exp_tag, sym("fact-fail")) { true } else { None }) }) }) });
    let pass = (if al_truthy(res_ok) { (out == exp_out) } else { None });
    cons(
        vec![
            name,
            pass,
            concat(xaire_res_ok_str(res), concat(" stdout=", format_sexp(out))),
            concat(exp_val, concat(" stdout=", format_sexp(exp_out)))
        ],
        acc
    )
}

/// Runs the built-in AIR-H, AIR-L, TCO, arena, catch-ret, IEEE-754/FMA, SIMD, atomic,
/// fact-check, and privileged-op regression suite.
// !caps: (!io !try)
pub fn xaire_run_all_self_tests() -> XaaeStList {
    let acc = None;
    let m1 = "(air-module m1\n                (func sum-list ((xs val) (acc val)) -> (val)\n                  (block entry ((xs val) (acc val))\n                    (= (c b1) (h.null? xs))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= p (h.refine xs (kind pair)))\n                    (= tl (h.cdr p))\n                    (= hd (h.car p))\n                    (= s (h.add acc hd))\n                    (jump entry tl s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n0 (h.const nil))\n                    (= c4 (h.const 40)) (= l4 (h.cons c4 n0))\n                    (= c3 (h.const 30)) (= l3 (h.cons c3 l4))\n                    (= c2 (h.const 20)) (= l2 (h.cons c2 l3))\n                    (= c1 (h.const 10)) (= l1 (h.cons c1 l2))\n                    (= z (h.const 0))\n                    (= r (call sum-list l1 z))\n                    (ret r))))";
    let acc_2 = xaire_st_check("1.airh_sum_list", m1, "xa_main", None, 100000, true, sym("done"), "100", acc);
    let m2 = "(air-module m2\n                (func fact ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= one (h.const 1))\n                    (= done? (h.le n one))\n                    (br done? bdone bstep))\n                  (block bdone () (ret acc))\n                  (block bstep ()\n                    (= one2 (h.const 1))\n                    (= n1 (h.sub n one2))\n                    (= acc1 (h.mul acc n))\n                    (tailcall fact n1 acc1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 25))\n                    (= a (h.const 1))\n                    (= r (call fact n a))\n                    (ret r))))";
    let acc_3 = xaire_st_check("2.airh_fact25_bigint", m2, "xa_main", None, 100000, true, sym("done"), "15511210043330985984000000", acc_2);
    let m3 = "(air-module m3\n                (func ping ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall pong n1 a1)))\n                (func pong ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall ping n1 a1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 50000))\n                    (= z (h.const 0))\n                    (tailcall ping n z))))";
    let acc_4 = xaire_st_check("3.mutual_tco_50000", m3, "xa_main", None, 2000000, None, sym("done"), "50000", acc_3);
    let m4 = "(air-module m4\n                (func xa_main () -> (val val)\n                  (block entry ()\n                    (= m (h.const -1152921504606846976))\n                    (= neg1 (h.const -1))\n                    (= big (h.div m neg1))\n                    (= fxw (h.fx.div m neg1))\n                    (ret big fxw))))";
    let acc_5 = xaire_st_check("4.hdiv_vs_hfxdiv", m4, "xa_main", None, 10000, None, sym("done"), "(values 1152921504606846976 -1152921504606846976)", acc_4);
    let m5 = "(air-module m5\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 10)) (= b (h.const 0))\n                    (= r (h.div a b)) (ret r))))";
    let acc_6 = xaire_st_check("5.hdiv_div0_trap", m5, "xa_main", None, 1000, None, sym("trap"), "div0", acc_5);
    let m6 = "(air-module m6\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 1152921504606846975))\n                    (= one (h.const 1))\n                    (= w (h.fx.add a one))\n                    (= s65 (h.const 65))\n                    (= sh (h.fx.shl one s65))\n                    (= xr (h.fx.xor sh one))\n                    (= res (h.fx.add w xr))\n                    (ret res))))";
    let acc_7 = xaire_st_check("6.hfx_wrap_shift64", m6, "xa_main", None, 1000, None, sym("done"), "-1152921504606846973", acc_6);
    let m7 = "(air-module m7\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= c1 (h.const 10)) (= c2 (h.const 20)) (= c3 (h.const 30))\n                    (= v (h.vec.new c1 c2 c3))\n                    (= neg1 (h.const -1))\n                    (= last (h.vec.ref v neg1))\n                    (= i1 (h.const 1)) (= c99 (h.const 99))\n                    (= v2 (h.vec.set.reuse v i1 c99))\n                    (= mid (h.vec.ref v2 i1))\n                    (= ln (h.vec.len v2))\n                    (= s1 (h.add last mid))\n                    (= s2 (h.add s1 ln))\n                    (ret s2))))";
    let acc_8 = xaire_st_check("7.hvec_ops_neg_reuse", m7, "xa_main", None, 1000, None, sym("done"), "132", acc_7);
    let m7b = "(air-module m7b\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1))\n                     (= v (h.vec.new c1))\n                     (= i5 (h.const 5))\n                     (= r (h.vec.ref v i5))\n                     (ret r))))";
    let acc_9 = xaire_st_check("8.hvec_bounds_trap", m7b, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_8);
    let m9 = "(air-module m9\n                (func add-k ((k val) (x val)) -> (val)\n                  (block entry ((k val) (x val))\n                    (= s (h.add k x)) (ret s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= k (h.const 7))\n                    (= clo (h.clo.new add-k k))\n                    (= arg (h.const 35))\n                    (= cv (call.clo clo arg))\n                    (= s1 (h.const (str \"ab\"))) (= s2 (h.const (str \"cd\")))\n                    (= sc (h.str.cat s1 s2))\n                    (= sl (h.str.len sc))\n                    (= i2 (h.const 2))\n                    (= ch (h.str.byte sc i2))\n                    (= mp0 (h.const (quote nil)))\n                    (= r1 (h.add cv sl))\n                    (= r2 (h.add r1 ch))\n                    (ret r2))))";
    let acc_10 = xaire_st_check("9.hclo_and_hstr", m9, "xa_main", None, 1000, None, sym("done"), "145", acc_9);
    let m9b = "(air-module m9b\n                 (func xa_main ((m val)) -> (val)\n                   (block entry ((m val))\n                     (= k1 (h.const (sym a))) (= v1 (h.const 11))\n                     (= k2 (h.const (sym b))) (= v2 (h.const 31))\n                     (= m1 (h.map.put m k1 v1))\n                     (= m2 (h.map.put.reuse m1 k2 v2))\n                     (= g1 (h.map.get m2 k1))\n                     (= g2 (h.map.get m2 k2))\n                     (= s (h.add g1 g2))\n                     (ret s))))";
    let acc_11 = xaire_st_check("10.hmap_put_get", m9b, "xa_main", vec![HashMap::new()], 1000, None, sym("done"), "42", acc_10);
    let m11 = "(air-module m11\n                 (func thrower ((x val) (y val)) -> (val)\n                   (block entry ((x val) (y val))\n                     (h.arena.enter)\n                     (= p (h.cons x y))\n                     (h.catch-ret x y p)))\n                 (func mid ((a val) (b val)) -> (val val val)\n                   (block entry ((a val) (b val))\n                     (= r (call thrower a b))\n                     (ret r r r)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= a (h.const 10)) (= b (h.const 20))\n                     (h.catch.enter (blk caught))\n                     (= (r1 r2 r3) (call mid a b))\n                     (h.catch.exit)\n                     (ret r1 r2 r3))\n                   (block caught ((v0 val) (v1 val) (vp val))\n                     (= hd (h.car vp))\n                     (= tl (h.cdr vp))\n                     (= s (h.add hd tl))\n                     (ret v0 v1 s))))";
    let acc_12 = xaire_st_check("11.catch_ret_mv_unwind", m11, "xa_main", None, 1000, None, sym("done"), "(values 10 20 30)", acc_11);
    let m12 = "(air-module m12\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (h.arena.enter)\n                     (= a (h.const 11)) (= b (h.const 22))\n                     (= p (h.cons a b))\n                     (= p2 (h.arena.exit p))\n                     (= x (h.car p2))\n                     (= y (h.cdr p2))\n                     (= s (h.add x y))\n                     (ret s))))";
    let acc_13 = xaire_st_check("12.arena_evac_ok", m12, "xa_main", None, 1000, None, sym("done"), "33", acc_12);
    let m12b = "(air-module m12b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 11)) (= b (h.const 22))\n                      (= dead (h.cons a b))\n                      (= keep (h.const 7))\n                      (= _k (h.arena.exit keep))\n                      (= boom (h.car dead))\n                      (ret boom))))";
    let acc_14 = xaire_st_check("13.arena_uaf_trap", m12b, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_13);
    let m14 = "(air-module m14\n                 (func xa_main () -> (val val)\n                   (block entry ()\n                     (= a (h.const 1)) (= b (h.const 2))\n                     (jump swapped b a))\n                   (block swapped ((x val) (y val))\n                     (ret x y))))";
    let acc_15 = xaire_st_check("14.block_param_swap", m14, "xa_main", None, 1000, None, sym("done"), "(values 2 1)", acc_14);
    let m14b = "(air-module m14b\n                  (func xa_main () -> (val)\n                    (block entry () (jump loop))\n                    (block loop () (h.fuel) (jump loop))))";
    let acc_16 = xaire_st_check("15.fuel_trap", m14b, "xa_main", None, 200, None, sym("trap"), "fuel", acc_15);
    let m16 = "(air-module m16\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 24) (i 2056)))\n                     (l.store i64 p (i 8) (i 111))\n                     (l.store i64 p (i 16) (i 222))\n                     (= (v val) (l.tag p (i 1)))\n                     (= (c0 i64) (l.load i64 v (i 7)))\n                     (= (c1 i64) (l.load i64 v (i 15)))\n                     (= (hdr i64) (l.load i64 v (i -1)))\n                     (ret c0 c1 hdr))))";
    let acc_17 = xaire_st_check("16.airl_tag_folded_mem", m16, "xa_main", None, 1000, None, sym("done"), "(values 111 222 2056)", acc_16);
    let m17 = "(air-module m17\n                 (func xa_main () -> (i64 b1 i64 b1 i64 b1)\n                   (block entry ()\n                     (= ((s1 i64) (ov1 b1)) (l.add.ovf (i 9223372036854775807) (i 1)))\n                     (= ((p1 i64) (ov2 b1)) (l.mul.ovf (i 4294967296) (i 4294967296)))\n                     (= ((d1 i64) (bw b1)) (l.sub.c (i 1) (i 2)))\n                     (ret s1 ov1 p1 ov2 d1 bw))))";
    let acc_18 = xaire_st_check("17.airl_ovf_carry", m17, "xa_main", None, 1000, None, sym("done"), "(values -9223372036854775808 t 0 t -1 t)", acc_17);
    let m18 = "(air-module m18\n                 (func xa_main () -> (i64 i64 val val val val)\n                   (block entry ()\n                     (= (q i64) (l.sdiv (i -9223372036854775808) (i -1)))\n                     (= (r i64) (l.srem (i -9223372036854775808) (i -1)))\n                     (= lo (l.fix.word q) (facts fix))\n                     (= hi (l.fix.word (i 9223372036854775807)) (facts fix))\n                     (= neg (l.fix.word (i -7)) (facts fix))\n                     (= small (l.fix.word (i 15)) (facts fix))\n                     (ret q r lo hi neg small))))";
    let acc_19 = xaire_st_check("18.airl_sdiv_min_neg1", m18, "xa_main", None, 1000, true, sym("done"), "(values -9223372036854775808 0 -1152921504606846976 1152921504606846975 -1 1)", acc_18);
    let m18b = "(air-module m18b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (q i64) (l.sdiv (i 7) (i 0)))\n                      (ret q))))";
    let acc_20 = xaire_st_check("19.airl_sdiv_div0", m18b, "xa_main", None, 1000, None, sym("trap"), "div0", acc_19);
    let m20 = "(air-module m20\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (z1 i64) (l.clz (i 0)))\n                     (= (z2 i64) (l.ctz (i 0)))\n                     (= (rr i64) (l.rotr32 (i 1) (i 1)))\n                     (= (pc i64) (l.popcnt (i 255)))\n                     (ret z1 z2 rr pc))))";
    let acc_21 = xaire_st_check("20.airl_clz_ctz_rotr32", m20, "xa_main", None, 1000, None, sym("done"), "(values 64 64 2147483648 8)", acc_20);
    let m21 = "(air-module m21\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (i1 i64) (l.cvt.i64.f64 (f nan)))\n                     (= (i2 i64) (l.cvt.i64.f64 (f 1e30)))\n                     (= (a f64) (l.fadd (f 1.0) (f #x3cb0000000000000)))\n                     (= (b f64) (l.fsub (f 1.0) (f #x3cb0000000000000)))\n                     (= (fm f64) (l.fma a b (f -1.0)))\n                     (= (fb i64) (l.bitcast i64 fm))\n                     (ret i1 i2 fb))))";
    let acc_22 = xaire_st_check("21.airl_f64_sentinel_fma", m21, "xa_main", None, 1000, None, sym("done"), "(values -9223372036854775808 -9223372036854775808 -5084563979301289984)", acc_21);
    let m22 = "(air-module m22\n                 (func xa_main () -> (i64 b1 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i64 p (i 8) (i 10))\n                     (= ((old1 i64) (ok1 b1)) (l.cas i64 p (i 8) (i 10) (i 25)) (ord acqrel))\n                     (= (old2 i64) (l.xadd i64 p (i 8) (i 5)) (ord acqrel))\n                     (= (fin i64) (l.load.acq i64 p (i 8)) (ord acq))\n                     (ret old1 ok1 old2 fin))))";
    let acc_23 = xaire_st_check("22.airl_atomics", m22, "xa_main", None, 1000, None, sym("done"), "(values 10 t 25 30)", acc_22);
    let m22b = "(air-module m22b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 8)))\n                      (= (r i64) (l.xadd i64 p (i 3) (i 1)) (ord acqrel))\n                      (ret r))))";
    let acc_24 = xaire_st_check("23.airl_atomic_misaligned", m22b, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_23);
    let m24 = "(air-module m24\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (va (v f64 4)) (v.broadcast (type (v f64 4)) (f 2.0)))\n                     (= (vb (v f64 4)) (v.broadcast (type (v f64 4)) (f 3.0)))\n                     (= (vc (v f64 4)) (v.broadcast (type (v f64 4)) (f 1.5)))\n                     (= (vd (v f64 4)) (v.fma va vb vc))\n                     (= (sum f64) (v.reduce add vd))\n                     (= (res i64) (l.cvt.i64.f64 sum))\n                     (ret res))))";
    let acc_25 = xaire_st_check("24.airl_simd_vfma_reduce", m24, "xa_main", None, 1000, None, sym("done"), "30", acc_24);
    let m25 = "(air-module m25\n                 (func xa_main ((xs val (kind pair)) (n val (fix (range 1 10) nonzero))) -> (val)\n                   (block entry ((xs val (kind pair)) (n val (fix (range 1 10) nonzero)))\n                     (= p (h.refine xs (tag 1)))\n                     (= hd (h.car p))\n                     (= s (h.add hd n))\n                     (ret s))))";
    let acc_26 = xaire_st_check("25.check_facts_pass", m25, "xa_main", vec![cons(32, None), 10], 1000, true, sym("done"), "42", acc_25);
    let m25b = "(air-module m25b\n                  (func xa_main ((xs val)) -> (val)\n                    (block entry ((xs val))\n                      (= p (h.refine xs (kind pair)))\n                      (ret p))))";
    let acc_27 = xaire_st_check("26.check_facts_bad_kind", m25b, "xa_main", vec![99], 1000, true, sym("fact-fail"), "", acc_26);
    let m25c = "(air-module m25c\n                  (func xa_main ((n val nonzero)) -> (val)\n                    (block entry ((n val nonzero)) (ret n))))";
    let acc_28 = xaire_st_check("27.check_facts_bad_nonzero", m25c, "xa_main", vec![0], 1000, true, sym("fact-fail"), "", acc_27);
    let m25d = "(air-module m25d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 15) (facts (range 0 10)))\n                      (ret x))))";
    let acc_29 = xaire_st_check("28.check_facts_bad_range", m25d, "xa_main", None, 1000, true, sym("fact-fail"), "", acc_28);
    let m26 = "(air-module m26\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3))\n                     (= v (h.vec.new c1 c2 c3))\n                     (= n (h.vec.len v) (facts (len-of v)))\n                     (ret n))))";
    let acc_30 = xaire_st_check("29.check_facts_len_of", m26, "xa_main", None, 1000, true, sym("done"), "3", acc_29);
    let m30 = "(air-module m30\n                 (func xa_main () -> (i64 val)\n                   (block entry ()\n                     (= k (h.const (sym beta)))\n                     (h.case k ((alpha (b_a)) (beta (b_b))) (default (b_def))))\n                   (block b_a () (= r0 (h.const 1)) (ret (i 0) r0))\n                   (block b_b ()\n                     (= f1 (h.f64.box (f 3.5)))\n                     (= (f2 f64) (h.f64.unbox f1))\n                     (= (f7 f64) (l.fmul f2 (f 2.0)))\n                     (= (i2 i64) (l.cvt.i64.f64 f7))\n                     (= st (h.struct.new raw-i64-struct i2 (i 35)))\n                     (= (v1 i64) (h.struct.get raw-i64-struct st (i 0)))\n                     (= (v2 i64) (h.struct.get raw-i64-struct st (i 1)))\n                     (= (sum i64) (l.add v1 v2))\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                     (= xs1 (h.cons c2 cnil))\n                     (= xs (h.cons c1 xs1))\n                     (= rev (h.rev.reuse xs))\n                     (= h2 (h.car rev))\n                     (= c40 (h.const 40))\n                     (= res (h.add c40 h2))\n                     (ret sum res))\n                   (block b_def () (= r9 (h.const 0)) (ret (i 0) r9))))";
    let acc_31 = xaire_st_check("30.hcase_struct_f64_rev", m30, "xa_main", None, 1000, None, sym("done"), "(values 42 42)", acc_30);
    let m31 = "(air-module m31\n                 (func thrower ((x val)) -> (val)\n                   (block entry ((x val))\n                     (h.catch-ret x)))\n                 (func mid ((x val)) -> (val val val)\n                   (block entry ((x val))\n                     (h.catch.enter (blk caught))\n                     (= z (call thrower x))\n                     (h.catch.exit)\n                     (ret z z z))\n                   (block caught ((a val) (b val) (c val))\n                     (ret a b c)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= v (h.const 42))\n                     (= (r1 r2 r3) (call mid v))\n                     (ret r1 r2 r3))))";
    let acc_32 = xaire_st_check("31.catch_ret_nonroot_mv_pad", m31, "xa_main", None, 1000, None, sym("done"), "(values 42 nil nil)", acc_31);
    let m31b = "(air-module m31b\n                  (func thrower () -> (val)\n                    (block entry ()\n                      (= a (h.const 1)) (= b (h.const 2)) (= c (h.const 3))\n                      (h.catch-ret a b c)))\n                  (func xa_main () -> (val val)\n                    (block entry ()\n                      (= ex (h.const 99))\n                      (h.catch.enter (blk caught ex))\n                      (= _r (call thrower))\n                      (h.catch.exit)\n                      (ret ex ex))\n                    (block caught ((k val) (v0 val))\n                      (ret k v0))))";
    let acc_33 = xaire_st_check("31b.catch_ret_extra_trunc", m31b, "xa_main", None, 1000, None, sym("done"), "(values 99 1)", acc_32);
    let m32 = "(air-module m32\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (a f64) (l.fadd (f 1.25) (f 0.0)))\n                     (= (b f64) (l.fadd (f #x3ff0000000000002) (f 0.0)))\n                     (= (f_neg f64) (l.fma a b (f #xb370000000000000)))\n                     (= (b_neg i64) (l.bitcast i64 f_neg))\n                     (= (sub32 i32) (l.bitcast i32 (f #x3800000000000000)))\n                     (= (sub64 i64) (l.zext i64 sub32))\n                     (= (c32 f64) (l.fsub (f #x3e70000000000000) (f #x3ca0000000000000)))\n                     (= (r32 f32) (l.fma (f #x3ff0000020000000) (f 1.0) c32))\n                     (= (rb32 i32) (l.bitcast i32 r32))\n                     (= (rb64 i64) (l.zext i64 rb32))\n                     (= (vf (v f32 2)) (v.broadcast (type (v f32 2)) (f #x3ff0000020000000)))\n                     (= (vone (v f32 2)) (v.broadcast (type (v f32 2)) (f 1.0)))\n                     (= (vc32 (v f32 2)) (v.broadcast (type (v f32 2)) c32))\n                     (= (vsum_v (v f32 2)) (v.fma vf vone vc32))\n                     (= (vsum f32) (v.reduce add vsum_v))\n                     (= (vsb i32) (l.bitcast i32 vsum))\n                     (= (vs64 i64) (l.zext i64 vsb))\n                     (ret b_neg sub64 rb64 vs64))))";
    let acc_34 = xaire_st_check("32.fma_sticky_f32subnorm_directf32", m32, "xa_main", None, 1000, None, sym("done"), "(values 4608308318706860034 4194304 1065353217 1073741826)", acc_33);
    let m33 = "(air-module m33\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (va (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vb (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vc (v f64 2)) (v.cmpeq va vb))\n                     (= (m64 i64) (v.movemask vc))\n                     (= (fa (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fb (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fc (v f32 4)) (v.cmpeq fa fb))\n                     (= (m32 i64) (v.movemask (type (v f32 4)) fc))\n                     (= (rmin f64) (v.reduce (sym min) (type (v f64 2)) va))\n                     (= (ri i64) (l.cvt.i64.f64 rmin))\n                     (ret m64 m32 ri))))";
    let acc_35 = xaire_st_check("33.simd_float_cmpeq_movemask", m33, "xa_main", None, 1000, None, sym("done"), "(values 3 15 2)", acc_34);
    let m33a = "(air-module m33a\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 34359738363))\n                      (l.store i64 p (i 8) (i 47244640265))\n                      (= (a (v i32 4)) (v.load (type (v i32 4)) p (i 0)))\n                      (= (b (v i32 4)) (v.broadcast (type (v i32 4)) (i 16)))\n                      (= (o (v i32 4)) (v.or a b))\n                      (= (o0 i32) (v.extract (type i32) o (i 0)))\n                      (= (o1 i32) (v.extract (type i32) o (i 1)))\n                      (= (w (v i64 2)) (v.widen (type (v i64 2)) o))\n                      (= (w0 i64) (v.extract (type i64) w (i 0)))\n                      (= (fv (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                      (= (fw (v f64 2)) (v.widen (type (v f64 2)) fv))\n                      (= (fr f64) (v.reduce add fw))\n                      (= (fri i64) (l.cvt.i64.f64 fr))\n                      (v.zeroupper)\n                      (= (o0w i64) (l.sext i64 o0))\n                      (= (o1w i64) (l.sext i64 o1))\n                      (ret o0w o1w w0 fri))))";
    let acc_36 = xaire_st_check("33a.simd_or_widen_extract", m33a, "xa_main", None, 1000, None, sym("done"), "(values -5 23 -5 3)", acc_35);
    let m33b = "(air-module m33b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 10))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (v (v i64 2)) (v.load (type (v i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))";
    let acc_37 = xaire_st_check("33b.vreduce_upper_min", m33b, "xa_main", None, 1000, None, sym("done"), "3", acc_36);
    let m33c = "(air-module m33c\n                  (func xa_main () -> (f64)\n                    (block entry ()\n                      (= (vf (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))";
    let acc_38 = xaire_st_check("33c.vreduce_float_and_trap", m33c, "xa_main", None, 1000, None, sym("trap"), "type", acc_37);
    let m33d = "(air-module m33d\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))";
    let acc_39 = xaire_st_check("33d.vreduce_bogus_op_trap", m33d, "xa_main", None, 1000, None, sym("trap"), "type", acc_38);
    let m33e = "(air-module m33e\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))";
    let acc_40 = xaire_st_check("33e.vmovemask_extra_arg_trap", m33e, "xa_main", None, 1000, None, sym("trap"), "arity", acc_39);
    let m33f = "(air-module m33f\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask (type (v i32 4)) v))\n                      (ret m))))";
    let acc_41 = xaire_st_check("33f.vmovemask_bad_mty_trap", m33f, "xa_main", None, 1000, None, sym("trap"), "type", acc_40);
    let m33g = "(air-module m33g\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym min) (type (v i32 4)) v))\n                      (ret r))))";
    let acc_42 = xaire_st_check("33g.vreduce_bad_mty_trap", m33g, "xa_main", None, 1000, None, sym("trap"), "type", acc_41);
    let m34a = "(air-module m34a (func xa_main () -> (val) (block entry () (h.fuel -1) (= r (h.const 0)) (ret r))))";
    let acc_43 = xaire_st_check("34a.hfuel_neg_bounds", m34a, "xa_main", None, 100, None, sym("trap"), "bounds", acc_42);
    let m34b = "(air-module m34b (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc.fill (i 8000) (i 8) (i 0))) (= r (h.const 1)) (ret r))))";
    let acc_44 = xaire_st_check("34b.alloc_fill_fuel", m34b, "xa_main", None, 50, None, sym("trap"), "fuel", acc_43);
    let m34c = "(air-module m34c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memset p (i 0) (i 1000)) (= r (h.const 1)) (ret r))))";
    let acc_45 = xaire_st_check("34c.memset_fuel", m34c, "xa_main", None, 50, None, sym("trap"), "fuel", acc_44);
    let m34d = "(air-module m34d (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memcpy p p (i 1000)) (= r (h.const 1)) (ret r))))";
    let acc_46 = xaire_st_check("34d.memcpy_fuel", m34d, "xa_main", None, 50, None, sym("trap"), "fuel", acc_45);
    let m35a = "(air-module m35a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= x (h.cons c1 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= w1 (h.cons x c2))\n                      (= w2 (h.cons x c2))\n                      (= (eq? b1) (h.equal w1 w2))\n                      (ret eq?))))";
    let acc_47 = xaire_st_check("35a.nested_dead_hequal", m35a, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_46);
    let m35b = "(air-module m35b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= tl (h.cons c2 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= lst (h.cons c1 tl))\n                      (= r (h.rev.reuse lst))\n                      (ret r))))";
    let acc_48 = xaire_st_check("35b.nested_dead_rev_reuse", m35b, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_47);
    let m35c = "(air-module m35c\n                  (func f ((a val) (b val)) -> (val) (block entry ((a val) (b val)) (= s (h.add a b)) (ret s)))\n                  (func xa_main () -> (b1 b1)\n                    (block entry ()\n                      (= c1k (h.const 1))\n                      (= c1 (h.clo.new f c1k))\n                      (= c2 (h.clo.new f c1k))\n                      (= (same b1) (h.equal c1 c1))\n                      (= (diff b1) (h.equal c1 c2))\n                      (ret same diff))))";
    let acc_49 = xaire_st_check("35c.closure_hequal_eq", m35c, "xa_main", None, 1000, None, sym("done"), "(values t nil)", acc_48);
    let m36a = "(air-module m36a (func xa_main () -> (i64) (block entry () (= (x i64) (l.add (i 1) (i 2))) (= r (h.refine x (tag 1))) (ret r))))";
    let acc_50 = xaire_st_check("36a.facts_raw_not_tag1", m36a, "xa_main", None, 1000, true, sym("fact-fail"), "", acc_49);
    let m36b = "(air-module m36b (func xa_main () -> (val) (block entry () (= s (h.struct.new raw-i64-struct (i 1))) (= r (h.refine s (kind raw-f64-struct))) (ret r))))";
    let acc_51 = xaire_st_check("36b.facts_struct_kind", m36b, "xa_main", None, 1000, true, sym("fact-fail"), "", acc_50);
    let m36c = "(air-module m36c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 24) (i 0))) (= (v val) (l.tag p (i 1))) (= r (h.refine v (kind pair))) (ret r))))";
    let acc_52 = xaire_st_check("36c.facts_uninit_href", m36c, "xa_main", None, 1000, true, sym("fact-fail"), "", acc_51);
    let m36d = "(air-module m36d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2))\n                      (= v0 (h.vec.new c1 c2))\n                      (= n0 (h.const 2))\n                      (jump lp n0 v0))\n                    (block lp ((n val (len-of v)) (v val))\n                      (= k2 (h.const 2))\n                      (= (c b1) (h.fx.eq n k2))\n                      (br c step done))\n                    (block step ()\n                      (= c9 (h.const 9))\n                      (= v1 (h.vec.new c9))\n                      (= n1 (h.const 1))\n                      (jump lp n1 v1))\n                    (block done () (ret n))))";
    let acc_53 = xaire_st_check("36d.facts_backedge_len_of", m36d, "xa_main", None, 1000, true, sym("done"), "1", acc_52);
    let m36e = "(air-module m36e (func xa_main () -> (val) (block entry () (= c1 (h.const 1)) (= (b b1) (h.eq c1 c1)) (= r (h.refine b (range 0 10))) (ret r))))";
    let acc_54 = xaire_st_check("36e.facts_reject_b1_range", m36e, "xa_main", None, 1000, true, sym("fact-fail"), "", acc_53);
    let m36f = "(air-module m36f\n                  (func xa_main () -> (i64 b1)\n                    (block entry ()\n                      (= ((s i64) (ov b1)) (l.add.ovf (i 5) (i 6)) (facts (range 0 100)))\n                      (ret s ov))))";
    let acc_55 = xaire_st_check("36f.facts_dst0_only_ovf", m36f, "xa_main", None, 1000, true, sym("done"), "(values 11 nil)", acc_54);
    let acc_56 = xaire_st_check("37a.parse_dangling_quote", "(air-module m '", "xa_main", None, 100, None, sym("trap"), "parse", acc_55);
    let acc_57 = xaire_st_check("37b.parse_bad_float", "(air-module m (func xa_main () -> (f64) (block entry () (ret (f \"not_a_float\")))))", "xa_main", None, 100, None, sym("trap"), "parse", acc_56);
    let m37c = "(air-module m37c (func xa_main () -> (i32) (block entry () (= (r i32) (l.sdiv (i 7) (i 4294967296))) (ret r))))";
    let acc_58 = xaire_st_check("37c.sdiv_i32_wrap_div0", m37c, "xa_main", None, 1000, None, sym("trap"), "div0", acc_57);
    let m38 = "(air-module m38\n                 (func xa_main () -> (i32 b1 val i64 val)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i32 p (i 8) (i 5))\n                     (= ((old i32) (ok b1)) (l.cas i32 p (i 8) (i 4294967301) (i 99)))\n                     (= (p1 ptr) (l.alloc (i 16) (i 8)))\n                     (= s_ok (h.const (str \"ok\")))\n                     (l.store val p1 (i 8) s_ok)\n                     (= (p2 ptr) (l.alloc (i 16) (i 8)))\n                     (l.memcpy p2 p1 (i 16))\n                     (= copied (l.load val p2 (i 8)))\n                     (= ct (h.const t))\n                     (= (tw i64) (l.bitcast i64 ct))\n                     (= tv (l.bitcast val (i 19)))\n                     (ret old ok copied tw tv))))";
    let acc_59 = xaire_st_check("38.cas_memcpy_wval_t_tag3", m38, "xa_main", None, 1000, None, sym("done"), "(values 5 t \"ok\" 19 t)", acc_58);
    let m39a = "(air-module m39a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (= c123 (h.const 123))\n                      (l.store val p (i 8) c123)\n                      (= (v val) (l.tag p (i 1)))\n                      (= v2 (h.arena.exit v))\n                      (= out (l.load val v2 (i 7)))\n                      (ret out))))";
    let acc_60 = xaire_st_check("39a.arena_evac_href", m39a, "xa_main", None, 1000, None, sym("done"), "123", acc_59);
    let m39b = "(air-module m39b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 8) (i 123))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= (boom i64) (l.load i64 p (i 8)))\n                      (ret boom))))";
    let acc_61 = xaire_st_check("39b.arena_interior_uaf", m39b, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_60);
    let m39c = "(air-module m39c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 1152921504606846976))\n                      (= big (h.mul a a))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= c1 (h.const 1))\n                      (= boom (h.add big c1))\n                      (ret boom))))";
    let acc_62 = xaire_st_check("39c.arena_bigint_uaf", m39c, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_61);
    let m40 = "(air-module m40\n                 (data dstr string \"frozen\")\n                 (func xa_main ((m val)) -> (val b1 b1 b1 val b1 b1 val)\n                   (block entry ((m val))\n                     (= knil (h.const nil))\n                     (h.case knil ((nil bnil)) (default bdef)))\n                   (block bdef ()\n                     (= z0 (h.const 0))\n                     (= b0 (l.eq (i 0) (i 1)))\n                     (ret z0 b0 b0 b0 z0 b0 b0 z0))\n                   (block bnil ()\n                     (= big1 (h.const 1152921504606846976))\n                     (= big2 (h.const 1152921504606846976))\n                     (= (neq b1) (h.num.eq big1 big2))\n                     (= c3 (h.const 3)) (= c5 (h.const 5))\n                     (= (flt b1) (h.fx.lt c3 c5))\n                     (= c7 (h.const 7))\n                     (= (isf b1) (h.is fix c7))\n                     (= c55 (h.const 55))\n                     (= m1 (call.rt rt_b_put m (sym k) c55))\n                     (= mv (h.map.get m1 (sym k)))\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (= (pi i64) (l.bitcast i64 p))\n                     (= (p_ok b1) (l.gt pi (i 0)))\n                     (= s1 (h.const (data dstr)))\n                     (= s2 (h.const (data dstr)))\n                     (= (deq b1) (h.eq s1 s2))\n                     (= stv (h.struct.new raw-i64-struct (i 7)))\n                     (ret mv neq flt isf m1 p_ok deq stv))))";
    let acc_63 = xaire_st_check("40.hcase_nil_newops_rtbput_fmt", m40, "xa_main", vec![HashMap::new()], 1000, None, sym("done"), "(values 55 t t t #{k:55} t t #<struct raw-i64-struct 7>)", acc_62);
    let m40b = "(air-module m40b\n                  (func helper () -> (val) (block entry () (= r1 (h.const 1)) (ret r1)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (tailcall helper))\n                    (block h () (= r2 (h.const 2)) (ret r2))))";
    let acc_64 = xaire_st_check("40b.tailcall_inside_catch_trap", m40b, "xa_main", None, 1000, None, sym("trap"), "user", acc_63);
    let m41 = "(air-module m41\n                 (func vec ((x val)) -> (val) (block entry ((x val)) (= r (h.add x x)) (ret r)))\n                 (func xa_main () -> (val val b1 b1 b1 b1 val val i64 i64 val val b1 val)\n                   (block entry ()\n                     (= cnil (h.const nil))\n                     (= nc (h.car cnil))\n                     (= nd (h.cdr cnil))\n                     (= sa (h.const (sym a)))\n                     (= sb (h.const (sym b)))\n                     (= (wa i64) (l.val.bits sa))\n                     (= (wb i64) (l.val.bits sb))\n                     (= (sym-diff b1) (l.ne wa wb))\n                     (= (sym-same b1) (l.eq wa wa))\n                     (= (lnil b1) (h.is list cnil))\n                     (= c1 (h.const 1))\n                     (= p (h.cons c1 cnil))\n                     (= (lpair b1) (h.is list p))\n                     (= hd (l.load val p (i 7)))\n                     (= tl (l.load val p (i 15)))\n                     (= v (call.rt rt_b_vec c1 c1))\n                     (= (vh i64) (l.load i64 v (i -5)))\n                     (= (vh_k i64) (l.and vh (i 248)))\n                     (= fv (h.f64.box (f 1.5)))\n                     (= (fh i64) (l.load i64 fv (i -5)))\n                     (= (fh_k i64) (l.and fh (i 248)))\n                     (= fnp (call.rt rt_b_numberp fv))\n                     (= inp (call.rt rt_b_numberp c1))\n                     (= (fnum b1) (h.is number fv))\n                     (= bclo (h.clo.new __xa_b_vec))\n                     (= bv (call.clo bclo c1 c1))\n                     (ret nc nd sym-diff sym-same lnil lpair hd tl vh_k fh_k fnp inp fnum bv))))";
    let acc_65 = xaire_st_check("41.m2_neon_eval_fixes", m41, "xa_main", None, 1000, None, sym("done"), "(values nil nil t t t t 1 nil 104 216 nil t t #(1 1))", acc_64);
    let m41b = "(air-module m41b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c42 (h.const 42))\n                      (= r (h.car c42))\n                      (ret r))))";
    let acc_66 = xaire_st_check("41b.hcar_int_trap", m41b, "xa_main", None, 1000, None, sym("trap"), "type", acc_65);
    let m42 = "(air-module m42\n                 (func add_caps ((x val)) -> (val)\n                   (block entry ((x val))\n                     (= sc (l.clo.self))\n                     (= c0 (l.load val sc (i 36)))\n                     (= c1 (l.load val sc (i 44)))\n                     (= s0 (h.add c0 c1))\n                     (= s1 (h.add s0 x))\n                     (ret s1)))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= a (h.const 10))\n                     (= b (h.const 20))\n                     (= x (h.const 12))\n                     (= clo (h.clo.new add_caps a b))\n                     (= r (call.clo clo x))\n                     (ret r))))";
    let acc_67 = xaire_st_check("42.l_clo_self", m42, "xa_main", None, 1000, None, sym("done"), "42", acc_66);
    let m43 = "(air-module m43\n                 (attrs privileged)\n                 (data d_bytes bytes \"abc\")\n                 (data d_raw raw (1 2 3))\n                 (func xa_main () -> (val val val i64 b1 b1 b1 b1 b1 i64)\n                   (block entry ()\n                     (= (hp0 i64) (l.hp.get))\n                     (= (hl0 i64) (l.hl.get))\n                     (= (fp0 i64) (l.fp.get))\n                     (= (fp_ok b1) (l.ne fp0 (i 0)))\n                     (= (sa1 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa2 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa3 i64) (l.sym.addr (sym rt_other)))\n                     (= (sa_eq b1) (l.eq sa1 sa2))\n                     (= (sa_ne b1) (l.ne sa1 sa3))\n                     (= (p0 ptr) (l.i64.to.ptr hp0))\n                     (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                     (= (p2 ptr) (l.ptr.add p0 (i 16)))\n                     (= (i1 i64) (l.ptr.to.i64 p1))\n                     (= (delta i64) (l.sub i1 hp0))\n                     (l.store i64 p0 (i 0) (i 6152))\n                     (= c10 (h.const 10))\n                     (= c20 (h.const 20))\n                     (l.store val p1 (i 0) c10)\n                     (l.store val p2 (i 0) c20)\n                     (= (nhp i64) (l.add hp0 (i 24)))\n                     (l.hp.set nhp)\n                     (= (hp1 i64) (l.hp.get))\n                     (= (hp_ok b1) (l.eq hp1 nhp))\n                     (= (nhl i64) (l.add hl0 (i 4096)))\n                     (l.hl.set nhl)\n                     (= (hl1 i64) (l.hl.get))\n                     (= (hl_ok b1) (l.eq hl1 nhl))\n                     (= (tagw i64) (l.add hp0 (i 1)))\n                     (= (pv val) (l.val.from.i64 tagw))\n                     (= (v7 val) (l.val.from.i64 (i 56)))\n                     (= (vnil val) (l.val.from.i64 (i 7)))\n                     (l.tc.store i64 (sym gc-minor-cnt) (i 42))\n                     (= (mc i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                     (ret pv v7 vnil delta fp_ok hp_ok sa_eq sa_ne hl_ok mc))))";
    let acc_68 = xaire_st_check("43.m4a_priv_ops_and_tc", m43, "xa_main", None, 1000, None, sym("done"), "(values (10 . 20) 7 nil 8 t t t t t 42)", acc_67);
    let m44 = "(air-module m44\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= (v val) (l.tc.load extra-args (i -1)))\n                     (ret v))))";
    let acc_69 = xaire_st_check("44.tc_oob_trap", m44, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_68);
    let m45 = "(air-module m45\n                 (data db bytes (65 66 67))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= b (h.const (data db)))\n                     (ret b))))";
    let acc_70 = xaire_st_check("45.data_bytes_list", m45, "xa_main", None, 1000, None, sym("done"), "\"ABC\"", acc_69);
    let m46 = "(air-module m46\n                 (data dr raw (10 20 30 40))\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (b0 i8) (l.load i8 (data dr) (i 0)))\n                     (= (b2 i8) (l.load i8 (data dr) (i 2)))\n                     (= (w0 i64) (l.zext i64 b0))\n                     (= (w2 i64) (l.zext i64 b2))\n                     (= (s i64) (l.add w0 w2))\n                     (ret s))))";
    let acc_71 = xaire_st_check("46.data_raw_bytes", m46, "xa_main", None, 1000, None, sym("done"), "40", acc_70);
    let m47 = "(air-module m47\n                 (attrs privileged)\n                 (func xa_main () -> (i64 i64 i64 i64 b1)\n                   (attrs (effects read write sync) (caps))\n                   (block entry ()\n                     (= (buf ptr) (l.alloca (i 24)))\n                     (= (z0 i64) (l.load i64 buf (i 0)))\n                     (= (z1 i64) (l.load i64 buf (i 16)))\n                     (l.store i64 buf (i 0) (i 12345))\n                     (l.store i64 buf (i 8) (i 67890))\n                     (= (v0 i64) (l.load i64 buf (i 0)))\n                     (= (v1 i64) (l.load i64 buf (i 8)))\n                     (= (addr i64) (l.ptr.to.i64 buf))\n                     (= (rem i64) (l.urem addr (i 16)))\n                     (= (aligned b1) (l.eq rem (i 0)))\n                     (l.icache.flush addr (i 32))\n                     (ret z0 z1 v0 v1 aligned))))";
    let acc_72 = xaire_st_check("47.m4b_alloca_icache", m47, "xa_main", None, 1000, None, sym("done"), "(values 0 0 12345 67890 t)", acc_71);
    let m48 = "(air-module m48\n                 (data s1 string \"abcdefghij\")\n                 (func xa_main () -> (i64 i64 b1)\n                   (block entry ()\n                     (= x (h.const (data s1)))\n                     (= (w0 i64) (l.load i64 x (i 14)))\n                     (= (w1 i64) (l.load i64 x (i 22)))\n                     (= (m1 i64) (l.and w1 (i 65535)))\n                     (= (e b1) (l.eq m1 (i 27241)))\n                     (ret w0 w1 e))))";
    let acc_73 = xaire_st_check("48.str_word_load", m48, "xa_main", None, 1000, None, sym("done"), "(values 7523094288207667809 27241 t)", acc_72);
    let m48a = "(air-module m48a\n                  (func xa_main () -> (val val val)\n                    (block entry ()\n                      (= s1 (h.const (str \"hi\\n\")))\n                      (= s2 (h.const (str \"\")))\n                      (= s3 (h.const (str \"!\")))\n                      (= r1 (call.rt (sym rt_b_write_stdout) s1))\n                      (= r2 (call.rt (sym rt_b_write_stdout) s2))\n                      (= wclo (h.clo.new __xa_b_write-stdout))\n                      (= r3 (call.clo wclo s3))\n                      (ret r1 r2 r3))))";
    let acc_74 = xaire_st_check_io("48a.rt_write_stdout_ok", m48a, "xa_main", None, 1000, None, sym("done"), "(values t t t)", "hi\n!", acc_73);
    let m48b = "(air-module m48b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"tail\")))\n                      (tailcall.rt (sym rt_b_write_stdout) s))))";
    let acc_75 = xaire_st_check_io("48b.rt_write_stdout_tail", m48b, "xa_main", None, 1000, None, sym("done"), "t", "tail", acc_74);
    let m48c = "(air-module m48c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 123))\n                      (= r (call.rt (sym rt_b_write_stdout) x))\n                      (ret r))))";
    let acc_76 = xaire_st_check("48c.rt_write_stdout_type_trap", m48c, "xa_main", None, 1000, None, sym("trap"), "type", acc_75);
    let m49a = "(air-module m49a\n                  (func xa_main () -> (val val val val val val val val val val val)\n                    (block entry ()\n                      (= s (h.const (str \"AbC\")))\n                      (= i0 (h.const 0)) (= ineg1 (h.const -1)) (= i1 (h.const 1)) (= i2 (h.const 2))\n                      (= c0 (call.rt (sym rt_b_string_ref) s i0))\n                      (= cm1 (call.rt (sym rt_b_string_ref) s ineg1))\n                      (= cc (call.rt (sym rt_b_char_code) c0))\n                      (= sub1 (call.rt (sym rt_b_substring) s i1 ineg1))\n                      (= low (call.rt (sym rt_b_string_downcase) s))\n                      (= numstr (h.const (str \"-42\")))\n                      (= nval (call.rt (sym rt_b_string_to_number) numstr))\n                      (= sym1 (call.rt (sym rt_b_string_to_symbol) low))\n                      (= sym2 (call.rt (sym rt_b_sym) (str \"Hi\")))\n                      (= iv (call.rt (sym rt_b_int) numstr))\n                      (= fv (call.rt (sym rt_b_f64) (str \"1.5\")))\n                      (= cn (h.const nil)) (= p2 (h.cons i2 cn)) (= p1 (h.cons i1 p2))\n                      (= rev (call.rt (sym rt_b_reverse) p1))\n                      (= nth0 (call.rt (sym rt_b_nth) i0 rev))\n                      (ret c0 cm1 cc sub1 low nval sym1 sym2 iv fv nth0))))";
    let acc_77 = xaire_st_check("49a.rt_string_ref_and_helpers", m49a, "xa_main", None, 1000, None, sym("done"), "(values \"A\" \"C\" 65 \"b\" \"abc\" -42 abc hi -42 1.5 2)", acc_76);
    let m49b = "(air-module m49b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= i3 (h.const 3))\n                      (= r (call.rt (sym rt_b_string_ref) s i3))\n                      (ret r))))";
    let acc_78 = xaire_st_check("49b.rt_string_ref_oob_hi", m49b, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_77);
    let m49c = "(air-module m49c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= im4 (h.const -4))\n                      (= r (call.rt (sym rt_b_string_ref) s im4))\n                      (ret r))))";
    let acc_79 = xaire_st_check("49c.rt_string_ref_oob_lo", m49c, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_78);
    let m49d = "(air-module m49d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 99))\n                      (= i0 (h.const 0))\n                      (= r (call.rt (sym rt_b_string_ref) x i0))\n                      (ret r))))";
    let acc_80 = xaire_st_check("49d.rt_string_ref_non_str", m49d, "xa_main", None, 1000, None, sym("trap"), "type", acc_79);
    let m49e = "(air-module m49e\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= big (h.const 18446744073709551616))\n                      (= r (call.rt (sym rt_b_string_ref) s big))\n                      (ret r))))";
    let acc_81 = xaire_st_check("49e.rt_string_ref_bigint_idx", m49e, "xa_main", None, 1000, None, sym("trap"), "type", acc_80);
    let m50a = "(air-module m50a\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= m0 (call.rt (sym rt_b_make_map)))\n                      (= ka (h.const (str \"a\"))) (= v1 (h.const 1))\n                      (= kb (h.const (str \"b\"))) (= vnil (h.const nil))\n                      (= kc (h.const (sym c))) (= v0 (h.const 0))\n                      (= kz (h.const (str \"z\")))\n                      (= m1 (h.map.put m0 ka v1))\n                      (= m2 (h.map.put m1 kb vnil))\n                      (= m3 (h.map.put m2 kc v0))\n                      (= h1 (call.rt (sym rt_b_map_has) m3 ka))\n                      (= h2 (call.rt (sym rt_b_map_has) m3 kb))\n                      (= h3 (call.rt (sym rt_b_map_has) m3 kz))\n                      (= h4 (call.rt (sym rt_b_map_has_raw) m3 kb))\n                      (= h5 (call.rt (sym rt_b_map_has_sym_raw) m3 kc))\n                      (= hclo (h.clo.new __xa_b_map-has))\n                      (= h6 (call.clo hclo m3 kb))\n                      (= h7 (call.clo hclo m3 kz))\n                      (ret h1 h2 h3 h4 h5 h6 h7))))";
    let acc_82 = xaire_st_check("50a.rt_map_has_present_nil_absent", m50a, "xa_main", None, 1000, None, sym("done"), "(values t t nil t t t nil)", acc_81);
    let m50b = "(air-module m50b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= k (h.const (str \"a\")))\n                      (= r (call.rt (sym rt_b_map_has) x k))\n                      (ret r))))";
    let acc_83 = xaire_st_check("50b.rt_map_has_type_trap", m50b, "xa_main", None, 1000, None, sym("trap"), "type", acc_82);
    let m51a = "(air-module m51a\n                  (func th_ok () -> (val) (block entry () (= a (h.const 1)) (= b (h.const 2)) (= s (h.add a b)) (ret s)))\n                  (func th_div0 () -> (val) (block entry () (= a (h.const 1)) (= z (h.const 0)) (= q (h.div a z)) (ret q)))\n                  (func th_err () -> (val) (block entry () (= m (h.const (str \"boom\"))) (trap (sym user) m)))\n                  (func th_oob () -> (val) (block entry () (= s (h.const (str \"a\"))) (= i5 (h.const 5)) (= r (call.rt (sym rt_b_string_ref) s i5)) (ret r)))\n                  (func th_arity ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func th_tail () -> (val) (block entry () (= c77 (h.const 77)) (ret c77)))\n                  (func xa_main () -> (val val val val val val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok))\n                      (= r1 (call.rt (sym rt_b_xa_try) c1))\n                      (= c2 (h.clo.new th_div0))\n                      (= r2 (call.rt (sym rt_b_xa_try) c2))\n                      (= i0 (h.const 0)) (= t2 (h.vec.ref r2 i0))\n                      (= c3 (h.clo.new th_err))\n                      (= r3 (call.rt (sym rt_b_xa_try) c3))\n                      (= c4 (h.clo.new th_oob))\n                      (= r4 (call.rt (sym rt_b_xa_try) c4))\n                      (= t4 (h.vec.ref r4 i0))\n                      (= c5 (h.clo.new th_arity))\n                      (= r5 (call.rt (sym rt_b_xa_try) c5))\n                      (= t5 (h.vec.ref r5 i0))\n                      (= c6 (h.clo.new th_tail))\n                      (= tclo (h.clo.new __xa_b_xa-try))\n                      (= r6 (call.clo tclo c6))\n                      (ret r1 t2 r3 t4 t5 r6))))";
    let acc_84 = xaire_st_check("51a.rt_xa_try_ok_and_traps", m51a, "xa_main", None, 2000, None, sym("done"), "(values #(ok 3) err #(err \"boom\") err err #(ok 77))", acc_83);
    let m51b = "(air-module m51b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= r (call.rt (sym rt_b_xa_try) x))\n                      (ret r))))";
    let acc_85 = xaire_st_check("51b.rt_xa_try_nonfn_trap", m51b, "xa_main", None, 1000, None, sym("trap"), "type", acc_84);
    let m51c = "(air-module m51c\n                  (func th_inner_err () -> (val) (block entry () (= m (h.const (str \"inner\"))) (trap (sym user) m)))\n                  (func th_nested1 () -> (val) (block entry () (= ci (h.clo.new th_inner_err)) (tailcall.rt (sym rt_b_xa_try) ci)))\n                  (func th_ok1 () -> (val) (block entry () (= c1 (h.const 1)) (ret c1)))\n                  (func th_after () -> (val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok1))\n                      (= _r (call.rt (sym rt_b_xa_try) c1))\n                      (= m (h.const (str \"after-inner\")))\n                      (trap (sym user) m)))\n                  (func th_nonfn () -> (val) (block entry () (= x (h.const 42)) (= r (call.rt (sym rt_b_xa_try) x)) (ret r)))\n                  (func th_ret_escape () -> (val) (block entry () (= c99 (h.const 99)) (h.catch-ret c99)))\n                  (func th_inner_catch () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (= c99 (h.const 99))\n                      (h.catch-ret c99))\n                    (block h ((v val)) (ret v)))\n                  (func th_arena_err () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= s (h.const (str \"side\")))\n                      (= _w (call.rt (sym rt_b_write_stdout) s))\n                      (= m (h.const (str \"arena-boom\")))\n                      (trap (sym user) m)))\n                  (func th_bad_rg_helper () -> (val) (block entry () (= s (h.const (str \"not-fix\"))) (ret s)))\n                  (func th_bad_rg () -> (val) (block entry () (tailcall th_bad_rg_helper (attr ret-guard fix))))\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= i0 (h.const 0))\n                      (= cn1 (h.clo.new th_nested1))\n                      (= r1 (call.rt (sym rt_b_xa_try) cn1))\n                      (= ca (h.clo.new th_after))\n                      (= r2 (call.rt (sym rt_b_xa_try) ca))\n                      (= cnf (h.clo.new th_nonfn))\n                      (= r3 (call.rt (sym rt_b_xa_try) cnf))\n                      (= t3 (h.vec.ref r3 i0))\n                      (h.catch.enter (blk ch))\n                      (= cre (h.clo.new th_ret_escape))\n                      (= r4 (call.rt (sym rt_b_xa_try) cre))\n                      (h.catch.exit)\n                      (jump cj r4))\n                    (block ch ((cv val)) (jump cj cv))\n                    (block cj ((cr val))\n                      (= i0b (h.const 0))\n                      (= t4 (h.vec.ref cr i0b))\n                      (= cic (h.clo.new th_inner_catch))\n                      (= r5 (call.rt (sym rt_b_xa_try) cic))\n                      (h.arena.enter)\n                      (= c10 (h.const 10)) (= c20 (h.const 20))\n                      (= outer_p (h.cons c10 c20))\n                      (= cae (h.clo.new th_arena_err))\n                      (= r6 (call.rt (sym rt_b_xa_try) cae))\n                      (= oh (h.car outer_p))\n                      (= _ev (h.arena.exit oh))\n                      (= crg (h.clo.new th_bad_rg))\n                      (= r7 (call.rt (sym rt_b_xa_try) crg))\n                      (= t7 (h.vec.ref r7 i0b))\n                      (ret r1 r2 t3 t4 r5 r6 t7))))";
    let acc_86 = xaire_st_check_io("51c.rt_xa_try_nested_barrier_arena_rg", m51c, "xa_main", None, 5000, None, sym("done"), "(values #(ok #(err \"inner\")) #(err \"after-inner\") err err #(ok 99) #(err \"arena-boom\") err)", "side", acc_85);
    let m51d = "(air-module m51d\n                  (func spin () -> (val) (block entry () (jump lp)) (block lp () (h.fuel) (jump lp)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= cs (h.clo.new spin))\n                      (= r (call.rt (sym rt_b_xa_try) cs))\n                      (ret r))))";
    let acc_87 = xaire_st_check("51d.rt_xa_try_fuel_propagates", m51d, "xa_main", None, 200, None, sym("trap"), "fuel", acc_86);
    let m52 = "(air-module m52\n                 (func xa_main () -> (i64 i64 i64 i64 i64)\n                   (block entry ()\n                     (= s (h.const (sym FooBar)))\n                     (= nm (l.load val s (i 5)))\n                     (= (ln i64) (l.load i64 nm (i 6)))\n                     (= (b0 i8) (l.load i8 nm (i 14)))\n                     (= (b0z i64) (l.zext i64 b0))\n                     (= (i5 i64) (l.sub ln (i 1)))\n                     (= (bl i8) (l.loadx i8 nm i5 (i 1) (i 14)))\n                     (= (blz i64) (l.zext i64 bl))\n                     (= tv (h.const t))\n                     (= tnm (l.load val tv (i 5)))\n                     (= (tln i64) (l.load i64 tnm (i 6)))\n                     (= (tb i8) (l.load i8 tnm (i 14)))\n                     (= (tbz i64) (l.zext i64 tb))\n                     (ret ln b0z blz tln tbz))))";
    let acc_88 = xaire_st_check("52.sym_name_load", m52, "xa_main", None, 1000, None, sym("done"), "(values 6 102 114 1 116)", acc_87);
    let m52b = "(air-module m52b\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (eln i64) (l.load i64 enm (i 6)))\n                      (= (eb0 i8) (l.load i8 enm (i 14)))\n                      (= (eb0z i64) (l.zext i64 eb0))\n                      (= s (h.const (sym ab)))\n                      (= snm (l.load val s (i 5)))\n                      (= (snul i8) (l.load i8 snm (i 16)))\n                      (= (snulz i64) (l.zext i64 snul))\n                      (= (i2 i64) (l.add eln (i 2)))\n                      (= (sxnul i8) (l.loadx i8 snm i2 (i 1) (i 14)))\n                      (= (sxnulz i64) (l.zext i64 sxnul))\n                      (ret eln eb0z snulz sxnulz))))";
    let acc_89 = xaire_st_check("52b.empty_sym_name_nul", m52b, "xa_main", None, 1000, None, sym("done"), "(values 0 0 0 0)", acc_88);
    let m52c = "(air-module m52c\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (oob i8) (l.load i8 enm (i 15)))\n                      (= (oobz i64) (l.zext i64 oob))\n                      (ret oobz))))";
    let acc_90 = xaire_st_check("52c.str_load_past_nul_traps", m52c, "xa_main", None, 1000, None, sym("trap"), "type", acc_89);
    let m52d = "(air-module m52d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= (v1 val) (h.const (i 1)))\n                      (= (v2 val) (h.const (i 2)))\n                      (= (vn val) (h.const nil))\n                      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p1 (i 8) v2)\n                      (l.store val p1 (i 16) vn)\n                      (= (c1 val) (l.tag p1 (i 1)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p2 (i 8) v1)\n                      (l.store val p2 (i 16) c1)\n                      (= (c2 val) (l.tag p2 (i 1)))\n                      (= (rev val) (call.rt (sym rt_fbip_reverse) c2))\n                      (ret rev))))";
    let acc_91 = xaire_st_check("52d.fbip_reverse_href_pair", m52d, "xa_main", None, 1000, None, sym("done"), "(2 1)", acc_90);
    let m53 = "(air-module m53\n                  (func heap_count () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n)))\n                  (func dead_count () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p (i 8) (i 2))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n))))";
    let m54 = "(air-module m54\n                  (func check_ok () -> (b1 b1 b1 val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= v0 (h.const 0))\n                      (= vt (h.const t))\n                      (= (b_nil b1) (h.is (kind |nil|) vnil))\n                      (= (b_zero b1) (h.is (kind |nil|) v0))\n                      (= (b_true b1) (h.is (kind |nil|) vt))\n                      (= checked (h.check (kind |nil|) vnil))\n                      (ret b_nil b_zero b_true checked)))\n                  (func check_trap () -> (val)\n                    (block entry ()\n                      (= v42 (h.const 42))\n                      (= bad (h.check (kind |nil|) v42))\n                      (ret bad))))";
    let m55 = "(air-module m55\n                  (func f64_href_flagged () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4313)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func f64_href_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func bigint_hrefs () -> (val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 32) (i 8240)))\n                      (l.store i64 p1 (i 8) (i 1))\n                      (l.store i64 p1 (i 16) (i 1))\n                      (l.store i32 p1 (i 24) (i 42))\n                      (= (v1 val) (l.tag p1 (i 6)))\n                      (= (s1 val) (call.rt (sym rt_b_f64_to_str) v1))\n                      (= (p2 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p2 (i 8) (i -1))\n                      (l.store i64 p2 (i 16) (i 2))\n                      (l.store i32 p2 (i 24) (i 4294967295))\n                      (l.store i32 p2 (i 28) (i 1))\n                      (= (v2 val) (l.tag p2 (i 6)))\n                      (= (s2 val) (call.rt (sym rt_b_f64_to_str) v2))\n                      (= (p3 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p3 (i 8) (i 1))\n                      (l.store i64 p3 (i 16) (i 1))\n                      (l.store i32 p3 (i 24) (i 7))\n                      (= (v3 val) (l.tag p3 (i 6)))\n                      (= (s3 val) (call.rt (sym rt_b_f64_to_str) v3))\n                      (ret s1 s2 s3))))";
    let m56 = "(air-module m56\n                  (func id ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (= f (h.clo.new id))\n                      (= c1 (h.const 1))\n                      (= vnil (h.const nil))\n                      (= tail (h.cons c1 vnil))\n                      (= lst (h.cons f tail))\n                      (= s1 (call.rt (sym rt_b_str) lst))\n                      (= v (h.vec.new f))\n                      (= s2 (call.rt (sym rt_b_format_sexp) v))\n                      (= (pf ptr) (l.alloc (i 32) (i 8313)))\n                      (= tf (h.const (sym __struct_v2)))\n                      (l.store val pf (i 8) tf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (vf val) (l.tag pf (i 5)))\n                      (= s3 (call.rt (sym rt_b_str) vf))\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= ti (h.const (sym __struct_p2)))\n                      (l.store val pi (i 8) ti)\n                      (l.store i64 pi (i 16) (i 7))\n                      (l.store i64 pi (i 24) (i -9))\n                      (= (vi val) (l.tag pi (i 5)))\n                      (= s4 (call.rt (sym rt_b_format_sexp) vi))\n                      (ret s1 s2 s3 s4))))";
    let m57 = "(air-module m57\n                  (func id1 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func id2 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func wrap_h ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= vnil (h.const nil))\n                      (= nx (h.cons cur vnil))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func wrap_l ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (= vnil (h.const nil))\n                      (l.store val p (i 8) cur)\n                      (l.store val p (i 16) vnil)\n                      (= (nx val) (l.tag p (i 1)))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func deep_clo () -> (val val val val val)\n                    (block entry ()\n                      (= f1 (h.clo.new id1))\n                      (= f2 (h.clo.new id2))\n                      (= a200 (call wrap_h (i 200) f1))\n                      (= b200 (call wrap_l (i 200) f2))\n                      (= sa (call.rt (sym rt_b_str) a200))\n                      (= sb (call.rt (sym rt_b_str) b200))\n                      (= eq200 (call.rt (sym rt_b_equal) sa sb))\n                      (= a500 (call wrap_l (i 500) f1))\n                      (= b500 (call wrap_h (i 500) f2))\n                      (= sc (call.rt (sym rt_b_str) a500))\n                      (= sd (call.rt (sym rt_b_str) b500))\n                      (= eq500 (call.rt (sym rt_b_equal) sc sd))\n                      (= len500 (call.rt (sym rt_b_len) sc))\n                      (= c500 (h.const 500))\n                      (= c505 (h.const 505))\n                      (= c1004 (h.const 1004))\n                      (= c1005 (h.const 1005))\n                      (= mid (call.rt (sym rt_b_substring) sc c500 c505))\n                      (= endc (call.rt (sym rt_b_substring) sc c1004 c1005))\n                      (ret eq200 eq500 len500 mid endc)))\n                  (func deep_data_dotted () -> (val val val val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= d500 (call wrap_l (i 500) c7))\n                      (= sdata (call.rt (sym rt_b_str) d500))\n                      (= dlen (call.rt (sym rt_b_len) sdata))\n                      (= c500 (h.const 500))\n                      (= c501 (h.const 501))\n                      (= dmid (call.rt (sym rt_b_substring) sdata c500 c501))\n                      (= f1 (h.clo.new id1))\n                      (= c9 (h.const 9))\n                      (= (pd ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val pd (i 8) f1)\n                      (l.store val pd (i 16) c9)\n                      (= (dp val) (l.tag pd (i 1)))\n                      (= dd500 (call wrap_l (i 500) dp))\n                      (= sdot (call.rt (sym rt_b_format_sexp) dd500))\n                      (= dotlen (call.rt (sym rt_b_len) sdot))\n                      (= c511 (h.const 511))\n                      (= dotmid (call.rt (sym rt_b_substring) sdot c500 c511))\n                      (ret dlen dmid dotlen dotmid)))\n                  (func deep_top_ret () -> (val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= r (call wrap_l (i 200) c7))\n                      (ret r)))\n                  (func deep_dead_uaf () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 1.25))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= w (call wrap_l (i 200) v))\n                      (= s (call.rt (sym rt_b_str) w))\n                      (ret s))))";
    let m58 = "(air-module m58\n                  (func big_maps () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p2 (i 8) (i 1000000))\n                      (= (m2 val) (l.tag p2 (i 5)))\n                      (= n1 (call.rt (sym rt_b_map_len) m1))\n                      (= n2 (call.rt (sym rt_b_len) m1))\n                      (= s1 (call.rt (sym rt_b_str) m1))\n                      (= s2 (call.rt (sym rt_b_format_sexp) m2))\n                      (ret n1 n2 s1 s2)))\n                  (func big_map_nested () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= vnil (h.const nil))\n                      (= c1 (h.const 1))\n                      (= lst (h.cons m1 vnil))\n                      (= dot (h.cons c1 m1))\n                      (= v (h.vec.new m1))\n                      (= s_lst (call.rt (sym rt_b_str) lst))\n                      (= s_dot (call.rt (sym rt_b_format_sexp) dot))\n                      (= s_vec (call.rt (sym rt_b_str) v))\n                      (= s_prg (call.rt (sym rt_b_format_program) lst))\n                      (ret s_lst s_dot s_vec s_prg)))\n                  (func big_map_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p1 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= s (call.rt (sym rt_b_str) m1))\n                      (ret s))))";
    let m59 = "(air-module m59\n                  (func xa_main () -> (val val val val val val val val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= c10 (h.const 10))\n                      (= c20 (h.const 20))\n                      (= cm1 (h.const -1))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c4 (h.const 4))\n                      (= c305 (h.const 305419896))\n                      (= t1 (h.cons c20 vnil))\n                      (= xs (h.cons c10 t1))\n                      (= iv (call.rt (sym rt_b_i64_vec_from_list) xs))\n                      (= iv_len (call.rt (sym rt_b_len) iv))\n                      (= iv_last (call.rt (sym rt_b_at) iv cm1))\n                      (= s0 (h.const (str \"xabc\")))\n                      (= sl (call.rt (sym rt_b_slice) s0 c1 c4))\n                      (= sl_len (call.rt (sym rt_b_len) sl))\n                      (= sl_last (call.rt (sym rt_b_at) sl cm1))\n                      (= el_last (call.rt (sym rt_b_elt) s0 cm1))\n                      (= b4 (call.rt (sym rt_b_bytes_u32) c305))\n                      (= u32v (call.rt (sym rt_b_bytes_u32_at) b4 c0))\n                      (= w1 (h.const (str \"ab\")))\n                      (= w2 (h.const (str \"cd\")))\n                      (= sep (h.const (str \"-\")))\n                      (= wt (h.cons w2 vnil))\n                      (= ws (h.cons w1 wt))\n                      (= bc (call.rt (sym rt_b_bytes_concat) ws))\n                      (= sj (call.rt (sym rt_b_string_join) ws sep))\n                      (ret iv_len iv_last sl_len sl_last el_last u32v bc sj))))";
    let m60 = "(air-module m60\n                  (func thunk_add () -> (val)\n                    (block entry ()\n                      (= sclo (l.clo.self))\n                      (= c0 (l.load val sclo (i 36)))\n                      (= c1 (h.const 10))\n                      (= r (h.fx.add c0 c1))\n                      (ret r)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= x (h.const 32))\n                      (= clo (h.clo.new thunk_add x))\n                      (= f0 (call.rt (sym rt_b_future) clo))\n                      (= f (h.arena.exit f0))\n                      (= fc (h.check (kind future) f))\n                      (= p1 (call.rt (sym rt_b_futurep) fc))\n                      (= p2 (call.rt (sym rt_b_futurep) x))\n                      (= v (call.rt (sym rt_b_force) fc))\n                      (= fs (call.rt (sym rt_b_str) fc))\n                      (ret p1 p2 v fs)))\n                  (func bad_force () -> (val)\n                    (block entry ()\n                      (= x (h.const 7))\n                      (= v (call.rt (sym rt_b_force) x))\n                      (ret v))))";
    let m61 = "(air-module m61\n                  (func raw_nan_eq () -> (val val val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6264)))\n                      (= tg (h.const (sym __struct_fp)))\n                      (l.store val p (i 8) tg)\n                      (= (nan f64) (l.fdiv (f 0.0) (f 0.0)))\n                      (l.store f64 p (i 16) nan)\n                      (= (fp val) (l.tag p (i 5)))\n                      (= (eq1 b1) (h.equal fp fp))\n                      (= eq2 (call.rt (sym rt_b_equal) fp fp))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6264)))\n                      (l.store val p2 (i 8) tg)\n                      (l.store f64 p2 (i 16) (f 1.0))\n                      (= (fp2 val) (l.tag p2 (i 5)))\n                      (= eq3 (call.rt (sym rt_b_equal) fp2 fp2))\n                      (= vt (h.const t))\n                      (= vf (h.const nil))\n                      (= b1v (l.select eq1 vt vf))\n                      (ret b1v eq2 eq3)))\n                  (func raw_vec_set () -> (val val val val val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 10))\n                      (l.store i64 pi (i 24) (i 20))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c2 (h.const 2))\n                      (= c99 (h.const 99))\n                      (= c88 (h.const 88))\n                      (= sbad (h.const (str \"hi\")))\n                      (= oth (h.const (sym other)))\n                      (= pt1 (h.vec.set pt c1 c99))\n                      (= pt2 (call.rt (sym rt_b_put) pt c2 c88))\n                      (= pt3 (call.rt (sym rt_b_vec_set) pt c1 sbad))\n                      (= pt4 (call.rt (sym rt_b_vec_set) pt c0 oth))\n                      (= (pf ptr) (l.alloc (i 32) (i 8312)))\n                      (= tgf (h.const (sym __struct_fp)))\n                      (l.store val pf (i 8) tgf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (fp val) (l.tag pf (i 5)))\n                      (= f9 (h.f64.box (f 9.5)))\n                      (= fp1 (call.rt (sym rt_b_vec_set) fp c1 f9))\n                      (= fp2 (call.rt (sym rt_b_put) fp c2 c99))\n                      (ret pt1 pt2 pt3 pt4 fp1 fp2)))\n                  (func href_len_fact () -> (val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 1))\n                      (l.store i64 pi (i 24) (i 2))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= n (h.const 3) (facts (len-of pt)))\n                      (= (pv ptr) (l.alloc (i 32) (i 8296)))\n                      (l.store i64 pv (i 8) (i 2))\n                      (l.store val pv (i 16) tgi)\n                      (l.store val pv (i 24) n)\n                      (= (v val) (l.tag pv (i 5)))\n                      (= nv (h.const 2) (facts (len-of v)))\n                      (ret n nv))))";
    let m62 = "(air-module m62\n                  (func nest ((n val)) -> (val)\n                    (block entry ((n val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base () (ret n))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call nest m))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func depth_ok () -> (val)\n                    (block entry () (= n (h.const 64)) (= r (call nest n)) (ret r)))\n                  (func depth_bad () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func thunk10 () -> (val)\n                    (block entry () (= n (h.const 10)) (= r (call nest n)) (ret r)))\n                  (func thunk65 () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func fut_nest ((n val) (th val)) -> (val)\n                    (block entry ((n val) (th val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base ()\n                      (= f (call.rt (sym rt_b_future) th))\n                      (= v (call.rt (sym rt_b_force) f))\n                      (ret v))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call fut_nest m th))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func fut_ok () -> (val)\n                    (block entry ()\n                      (= n (h.const 60))\n                      (= th (h.clo.new thunk10))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func fut_bad () -> (val)\n                    (block entry ()\n                      (= n (h.const 2))\n                      (= th (h.clo.new thunk65))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func map_clo () -> (val val val val)\n                    (block entry ()\n                      (= mc (h.clo.new map))\n                      (= ka (h.const (sym a))) (= kb (h.const (sym b)))\n                      (= v1 (h.const 1)) (= v2 (h.const 2)) (= v3 (h.const 3))\n                      (= m (call.clo mc ka v1 kb v2 ka v3))\n                      (= n (call.rt (sym rt_b_map_len) m))\n                      (= ga (h.map.get m ka))\n                      (= gb (h.map.get m kb))\n                      (= e (call.clo mc))\n                      (= ne (call.rt (sym rt_b_map_len) e))\n                      (ret n ga gb ne)))\n                  (func map_odd_thunk () -> (val)\n                    (block entry () (= mc (h.clo.new map)) (= ka (h.const (sym a))) (= r (call.clo mc ka)) (ret r)))\n                  (func err_thunk () -> (val)\n                    (block entry ()\n                      (= ec (h.clo.new error))\n                      (= s (h.const (str \"bad\")))\n                      (= v2 (h.const 2))\n                      (= y (h.const (sym y)))\n                      (= r (call.clo ec s v2 y))\n                      (ret r)))\n                  (func err0_thunk () -> (val)\n                    (block entry () (= ec (h.clo.new error)) (= r (call.clo ec)) (ret r)))\n                  (func clo_errs () -> (val val val)\n                    (block entry ()\n                      (= t1 (h.clo.new map_odd_thunk))\n                      (= r1 (call.rt (sym rt_b_xa_try) t1))\n                      (= t2 (h.clo.new err_thunk))\n                      (= r2 (call.rt (sym rt_b_xa_try) t2))\n                      (= t3 (h.clo.new err0_thunk))\n                      (= r3 (call.rt (sym rt_b_xa_try) t3))\n                      (ret r1 r2 r3))))";
    let exp200 = xaire_repeat_wrap(200, "7");
    let __th_1 = acc_91;
    let __th_2 = xaire_st_check("53a.rt_map_len_href", m53, "heap_count", None, 1000, None, sym("done"), "3", __th_1);
    let __th_3 = xaire_st_check("53b.rt_map_len_dead_href", m53, "dead_count", None, 1000, None, sym("trap"), "arena-use-after-free", __th_2);
    let __th_4 = xaire_st_check("54a.kind_nil_is_check", m54, "check_ok", None, 1000, None, sym("done"), "(values t nil nil nil)", __th_3);
    let __th_5 = xaire_st_check("54b.kind_nil_check_trap", m54, "check_trap", None, 1000, None, sym("trap"), "type", __th_4);
    let __th_6 = xaire_st_check("55a.rt_f64_to_str_flagged_href", m55, "f64_href_flagged", None, 1000, None, sym("done"), "\"3.5\"", __th_5);
    let __th_7 = xaire_st_check("55b.rt_f64_to_str_dead_href", m55, "f64_href_dead", None, 1000, None, sym("trap"), "arena-use-after-free", __th_6);
    let __th_8 = xaire_st_check("55c.rt_f64_to_str_bigint_href", m55, "bigint_hrefs", None, 1000, None, sym("done"), "(values \"42.0\" \"-8589934591.0\" \"7.0\")", __th_7);
    let __th_9 = xaire_st_check("56.rt_str_nested_clo_and_raw_structs", m56, "xa_main", None, 1000, None, sym("done"), "(values \"(#<fn> 1)\" \"#(#<fn>)\" \"#(__struct_v2 1.5 2.5)\" \"#(__struct_p2 7 -9)\")", __th_8);
    let __th_10 = xaire_st_check("57a.deep_reify_clo_200_500", m57, "deep_clo", None, 100000, None, sym("done"), "(values t t 1005 \"#<fn>\" \")\")", __th_9);
    let __th_11 = xaire_st_check("57b.deep_reify_data_and_dotted_500", m57, "deep_data_dotted", None, 100000, None, sym("done"), "(values 1001 \"7\" 1011 \"(#<fn> . 9)\")", __th_10);
    let __th_12 = xaire_st_check("57c.deep_reify_top_ret_200", m57, "deep_top_ret", None, 100000, None, sym("done"), exp200, __th_11);
    let __th_13 = xaire_st_check("57d.deep_reify_dead_arena_200", m57, "deep_dead_uaf", None, 100000, None, sym("trap"), "arena-use-after-free", __th_12);
    let __th_14 = xaire_st_check("58a.map_168_2000_str_and_len", m58, "big_maps", None, 1000, None, sym("done"), "(values 2000 2000 \"#<map:2000>\" \"#<map:1000000>\")", __th_13);
    let __th_15 = xaire_st_check("58b.map_168_2000_nested_and_dotted", m58, "big_map_nested", None, 1000, None, sym("done"), "(values \"(#<map:2000>)\" \"(1 . #<map:2000>)\" \"#(#<map:2000>)\" \"#<map:2000>\\n\")", __th_14);
    let __th_16 = xaire_st_check("58c.map_168_2000_dead_uaf", m58, "big_map_dead", None, 1000, None, sym("trap"), "arena-use-after-free", __th_15);
    let __th_17 = xaire_st_check("59.seq_packed_slice_byte_compose", m59, "xa_main", None, 2000, None, sym("done"), "(values 2 20 3 99 \"c\" 305419896 \"abcd\" \"ab-cd\")", __th_16);
    let __th_18 = xaire_st_check("60a.future_force_futurep", m60, "xa_main", None, 2000, None, sym("done"), "(values t nil 42 \"#<future>\")", __th_17);
    let __th_19 = xaire_st_check("60b.force_non_future_trap", m60, "bad_force", None, 2000, None, sym("trap"), "type", __th_18);
    let __th_20 = xaire_st_check("61a.raw_f64_struct_same_addr_nan_eq", m61, "raw_nan_eq", None, 1000, None, sym("done"), "(values nil nil t)", __th_19);
    let __th_21 = xaire_st_check("61b.raw_struct_vec_set_and_put", m61, "raw_vec_set", None, 1000, None, sym("done"), "(values #(__struct_pt 99 20) #(__struct_pt 10 88) #(__struct_pt \"hi\" 20) #(other 10 20) #(__struct_fp 9.5 2.5) #(__struct_fp 1.5 99))", __th_20);
    let __th_22 = xaire_st_check("61c.href_len_of_fact_check", m61, "href_len_fact", None, 1000, true, sym("done"), "(values 3 2)", __th_21);
    let __th_23 = xaire_st_check("62a.arena_depth_64_ok", m62, "depth_ok", None, 100000, None, sym("done"), "0", __th_22);
    let __th_24 = xaire_st_check("62b.arena_depth_65_trap", m62, "depth_bad", None, 100000, None, sym("trap"), "user", __th_23);
    let __th_25 = xaire_st_check("62c.forced_future_fresh_arena_budget", m62, "fut_ok", None, 100000, None, sym("done"), "0", __th_24);
    let __th_26 = xaire_st_check("62d.forced_future_own_65_trap", m62, "fut_bad", None, 100000, None, sym("trap"), "user", __th_25);
    let __th_27 = xaire_st_check("62e.first_class_map_clo", m62, "map_clo", None, 10000, None, sym("done"), "(values 2 3 2 0)", __th_26);
    let __th_28 = xaire_st_check("62f.first_class_map_error_clo_msgs", m62, "clo_errs", None, 10000, None, sym("done"), "(values #(err \"map expects even number of key/value arguments\\n\") #(err \"bad 2 y\") #(err \"error\"))", __th_27);
    reverse(__th_28)
}

/// Wraps `inner` in `n` nested parenthesis pairs for deep-reification self-test expectations.
pub fn xaire_repeat_wrap(n: i64, inner: String) -> String {
    xaire_repeat_wrap_loop(n, None, vec![inner])
}

/// Tail-recursively prepends `n` opening parens and appends `n` closing parens around the initial element of `closes`.
pub fn xaire_repeat_wrap_loop(n: i64, opens: XaaeStrList, closes: XaaeStrList) -> String {
    if (n <= 0) {
        bytes_concat(xaire_append(opens, reverse(closes)))
    } else {
        xaire_repeat_wrap_loop(al_wrap((n - 1)), cons("(", opens), cons(")", closes))
    }
}

/// Little-endian 8-byte word of a host string's data from byte `idx` (bytes past the end read as the NUL terminator and
/// zero padding of the 8-byte-rounded data area), modelling an i64 `l.load` at `14 + idx` on a string.
pub fn xaire_str_word(s: String, idx: i64, k: i64, mul: Val, acc: Val) -> Val {
    if (k >= 8) {
        acc
    } else {
        xaire_str_word(s, idx, al_wrap((k + 1)), (mul * 256), (if ((idx + k) < s.len()) { (acc + (al_at(s, (idx + k)) * mul)) } else { acc }))
    }
}

/// Prints failing self-test diagnostics to stderr, prints the pass/total summary, and returns exit code 0 or 1.
// !caps: !io
pub fn xaire_report_self_tests(results: XaaeStList, pass_cnt: i64, fail_cnt: i64) -> i64 {
    if results.is_none() {
        print(concat("AIR-EVAL SELF-TEST: ", concat(pass_cnt.to_string(), concat("/", concat((pass_cnt + fail_cnt).to_string(), " passed")))));
        if (fail_cnt == 0) {
            0
        } else {
            1
        }
    } else {
        let r = head(results);
        let nm = al_at(r, 0);
        let ok = al_at(r, 1);
        let got = al_at(r, 2);
        let exp = al_at(r, 3);
        if al_truthy(ok) {
            xaire_report_self_tests(tail(results), al_wrap((pass_cnt + 1)), fail_cnt)
        } else {
            print_err(concat("FAIL ", concat(nm, concat(": got=", concat(got, concat(" expected=", exp))))));
            xaire_report_self_tests(tail(results), pass_cnt, al_wrap((fail_cnt + 1)))
        }
    }
}

/// Prints `alien-air-eval` CLI usage and supported flags to stdout and returns exit code 0.
// !caps: !io
pub fn xaire_print_help() -> i64 {
    print("Usage: alien-air-eval [OPTIONS]");
    print("  --self-test           Run built-in AIR-H + AIR-L + fact-check self-test suite");
    print("  --file <path>         Load AIR module from file");
    print("  --eval '<air-mod>'    Load AIR module from string");
    print("  --call <fn>           Entry function (default: xa_main or main)");
    print("  --args '(<arg> ...)'  Optional ALIEN literal args");
    print("  --check-facts         Assert dynamic facts (§4.2) at defs, h.refine & params");
    print("  --fuel <N>            Execution fuel limit (default: 10000000)");
    print("  --expect-trap <KIND>  Exit 0 when execution traps with KIND");
    print("  --help, -h            Show this help message");
    0
}

/// Constructs the default CLI option map (including the default 10,000,000 fuel limit).
pub fn xaire_default_cfg() -> XaaeStrMap {
    let m = HashMap::new();
    let m_2 = map_put(m, "self-test", None);
    let m_3 = map_put(m_2, "file", None);
    let m_4 = map_put(m_3, "eval", None);
    let m_5 = map_put(m_4, "call", None);
    let m_6 = map_put(m_5, "args", None);
    let m_7 = map_put(m_6, "check-facts", None);
    let m_8 = map_put(m_7, "fuel", 10000000);
    let m_9 = map_put(m_8, "expect-trap", None);
    let m_10 = map_put(m_9, "help", None);
    m_10
}

/// Tail-recursively parses CLI flags (`--self-test`, `--file`, `--eval`, `--call`, `--args`,
/// `--check-facts`, `--fuel`, `--expect-trap`, `--help`).
pub fn xaire_parse_cli(args: XaaeStrList, cfg: XaaeStrMap) -> XaaeParseRes {
    if args.is_none() {
        cons(true, cfg)
    } else {
        let a = head(args);
        let rem = tail(args);
        if ((a == "--help") || (a == "-h")) {
            xaire_parse_cli(rem, map_put(cfg, "help", true))
        } else if (a == "--self-test") {
            xaire_parse_cli(rem, map_put(cfg, "self-test", true))
        } else if (a == "--check-facts") {
            xaire_parse_cli(rem, map_put(cfg, "check-facts", true))
        } else if (a == "--file") {
            if rem.is_none() {
                cons(None, "missing value for --file")
            } else {
                xaire_parse_cli(tail(rem), map_put(cfg, "file", head(rem)))
            }
        } else if (a == "--eval") {
            if rem.is_none() {
                cons(None, "missing value for --eval")
            } else {
                xaire_parse_cli(tail(rem), map_put(cfg, "eval", head(rem)))
            }
        } else if (a == "--call") {
            if rem.is_none() {
                cons(None, "missing value for --call")
            } else {
                xaire_parse_cli(tail(rem), map_put(cfg, "call", head(rem)))
            }
        } else if (a == "--args") {
            if rem.is_none() {
                cons(None, "missing value for --args")
            } else {
                xaire_parse_cli(tail(rem), map_put(cfg, "args", head(rem)))
            }
        } else if (a == "--fuel") {
            if rem.is_none() {
                cons(None, "missing value for --fuel")
            } else {
                let fv = xaire_parse_int_str(head(rem));
                if (fv.is_none() || (fv < 0)) {
                    cons(None, concat("invalid --fuel value: ", head(rem)))
                } else {
                    xaire_parse_cli(tail(rem), map_put(cfg, "fuel", fv))
                }
            }
        } else if (a == "--expect-trap") {
            if rem.is_none() {
                cons(None, "missing value for --expect-trap")
            } else {
                xaire_parse_cli(tail(rem), map_put(cfg, "expect-trap", head(rem)))
            }
        } else {
            cons(None, concat("unknown option: ", a))
        }
    }
}

/// Parses the `--args` S-expression string into a proper list of entry arguments, rejecting malformed or dotted lists.
pub fn xaire_parse_cli_args_str(s: Option<String>) -> XaaeParseRes {
    if s.is_none() {
        xaire_ok(None)
    } else {
        let pr = xaire_safe_parse_lisp(s);
        if al_truthy(xaire_err_p(pr)) {
            pr
        } else {
            let fs = tail(pr);
            if fs.is_none() {
                xaire_ok(None)
            } else if (tail(fs).is_none() && al_truthy(xaire_proper_list_p(head(fs)))) {
                xaire_ok(head(fs))
            } else {
                xaire_err("invalid --args: expected exactly one proper list")
            }
        }
    }
}

/// Prints a CLI usage error to stderr and returns exit code 2.
// !caps: !io
pub fn xaire_usage_err(msg: String) -> i64 {
    print_err(concat("alien-air-eval: error: ", msg));
    2
}

/// Read an AIR module from a regular file, mapping stat/read failures to a CLI diagnostic.
// !caps: (!fs-ro !try)
pub fn xaire_read_cli_file(fp: String) -> XaaeParseRes {
    let r = xa_try(
        (|| {
            let st = sys_stat(fp);
            if st.is_none() {
                xaire_err(concat("file not found: ", fp))
            } else if (!((nth(2, st) & 61440) == 32768)) {
                xaire_err(concat("not a regular file: ", fp))
            } else {
                xaire_ok(read_file(fp))
            }
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        xaire_err(concat("could not read file: ", fp, ": ", (al_at(r, 1)).to_string()))
    }
}

/// Exported CLI entrypoint dispatching --help, --self-test, or a module run with --expect-trap.
// !caps: (!io !fs-ro !try)
pub fn xa_cli_main() -> i64 {
    let pres = xaire_parse_cli(tail(sys_argv()), xaire_default_cfg());
    if head(pres).is_none() {
        xaire_usage_err(tail(pres))
    } else {
        let cfg = tail(pres);
        if al_truthy(cfg.get("help")) {
            xaire_print_help()
        } else if al_truthy(cfg.get("self-test")) {
            xaire_report_self_tests(xaire_run_all_self_tests(), 0, 0)
        } else if (cfg.get("file").is_none() && cfg.get("eval").is_none()) {
            xaire_usage_err("must specify --self-test, --file <path>, or --eval '<air-module>'")
        } else if ((!cfg.get("file").is_none()) && (!cfg.get("eval").is_none())) {
            xaire_usage_err("cannot specify both --file and --eval")
        } else {
            let src_res = if (!cfg.get("eval").is_none()) {
                xaire_ok(cfg.get("eval"))
            } else {
                xaire_read_cli_file(cfg.get("file"))
            };
            if al_truthy(xaire_err_p(src_res)) {
                print_err(concat("alien-air-eval: error: ", tail(src_res)));
                1
            } else {
                let ar = xaire_parse_cli_args_str(cfg.get("args"));
                if al_truthy(xaire_err_p(ar)) {
                    xaire_usage_err(tail(ar))
                } else {
                    let res = xaire_run_src(tail(src_res), cfg.get("call"), tail(ar), cfg.get("fuel"), cfg.get("check-facts"));
                    let out = xaire_res_ok_str(res);
                    let exp_trap = cfg.get("expect-trap");
                    print(out);
                    if al_eq(head(res), sym("done")) {
                        if exp_trap.is_none() {
                            0
                        } else {
                            1
                        }
                    } else if al_eq(head(res), sym("trap")) {
                        if ((!exp_trap.is_none()) && (nth(1, res) == exp_trap)) {
                            0
                        } else {
                            1
                        }
                    } else if al_eq(head(res), sym("fact-fail")) {
                        if ((!exp_trap.is_none()) && (exp_trap == "fact-fail")) {
                            0
                        } else {
                            1
                        }
                    } else {
                        1
                    }
                }
            }
        }
    }
}

