// [Alien pure view (cpp) | 30 fns, 0 structs | 0 effectful]

#include <any>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <tuple>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <variant>
#include <vector>

// Alien C++20 lightweight runtime declarations
struct AlVal {
  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;
  int64_t iv = 0;
  double fv = 0.0;
  std::string sv{};
  std::any ov{};
  AlVal() = default;
  AlVal(std::nullptr_t) : kind(Kind::Nil) {}
  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}
  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>
  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}
  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>
  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}
  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}
  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : "") {}
  AlVal(const AlVal&) = default;
  AlVal(AlVal&&) = default;
  AlVal& operator=(const AlVal&) = default;
  AlVal& operator=(AlVal&&) = default;
  template <typename T, std::enable_if_t<
    !std::is_same_v<std::decay_t<T>, AlVal> &&
    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&
    !std::is_same_v<std::decay_t<T>, bool> &&
    !std::is_integral_v<std::decay_t<T>> &&
    !std::is_floating_point_v<std::decay_t<T>> &&
    !std::is_same_v<std::decay_t<T>, std::string> &&
    !std::is_same_v<std::decay_t<T>, const char*> &&
    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>
  AlVal(T&& x) : kind(Kind::Other) {
    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {
      kind = Kind::Sym; sv = x.name;
    } else if constexpr (requires { x.has_value(); *x; }) {
      if (x.has_value()) *this = AlVal(*x);
      else kind = Kind::Nil;
    } else if constexpr (std::is_copy_constructible_v<std::decay_t<T>>) { ov = std::forward<T>(x); }
    else { (void)x; }
  }
  bool is_null() const { return kind == Kind::Nil; }
  bool is_int() const { return kind == Kind::Int; }
  bool is_f64() const { return kind == Kind::F64; }
  bool is_str() const { return kind == Kind::Str; }
  bool is_sym() const { return kind == Kind::Sym; }
  explicit operator bool() const { return !is_null(); }
  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }
  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }
  operator std::string() const { return sv; }
  template <typename T> operator std::vector<T>() const { if (const auto* p = std::any_cast<std::vector<T>>(&ov)) return *p; return {}; }
  template <typename K, typename V> operator std::unordered_map<K, V>() const { if (const auto* p = std::any_cast<std::unordered_map<K, V>>(&ov)) return *p; return {}; }
  template <typename A, typename B> operator std::pair<A, B>() const { if (const auto* p = std::any_cast<std::pair<A, B>>(&ov)) return *p; return {}; }
  template <typename... Ts> operator std::tuple<Ts...>() const { if (const auto* p = std::any_cast<std::tuple<Ts...>>(&ov)) return *p; return {}; }
  template <typename T> const T* try_as() const { return std::any_cast<T>(&ov); }
  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }
  AlVal operator-() const {
    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));
    if (kind == Kind::F64) return AlVal(-fv);
    return {};
  }
  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }
  bool operator!() const { return is_null(); }
  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;
  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);
  friend AlVal operator+(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator-(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator*(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator/(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);
    return {};
  }
  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }
  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }
  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }
  friend bool operator==(const AlVal& a, const AlVal& b) {
    if (a.kind != b.kind) return false;
    switch (a.kind) {
      case Kind::Nil: return true;
      case Kind::Bool:
      case Kind::Int: return a.iv == b.iv;
      case Kind::F64: return a.fv == b.fv;
      case Kind::Str:
      case Kind::Sym: return a.sv == b.sv;
      default: return false;
    }
  }
  friend bool operator<(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;
    return false;
  }
  friend bool operator<=(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;
    return false;
  }
  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }
  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }
  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }
};
template <> struct std::hash<AlVal> {
  std::size_t operator()(const AlVal& v) const noexcept {
    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);
  }
};

struct AlPair {
  AlVal head;
  AlVal tail;
  template <typename A, typename B>
  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }
};

template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }
template <typename T> using al_list_decay_t = std::conditional_t<std::is_same_v<std::decay_t<T>, const char*>, std::string, std::decay_t<T>>;
template <typename... Args> struct al_list_elem { using type = void; };
template <typename T, typename... Rest> struct al_list_elem<T, Rest...> { using type = std::conditional_t<(std::is_same_v<al_list_decay_t<T>, al_list_decay_t<Rest>> && ...), al_list_decay_t<T>, void>; };
template <typename... Args> inline auto al_list(Args&&... xs) {  // same-typed elements build a real vector
  using E = typename al_list_elem<Args...>::type;
  if constexpr (std::is_void_v<E>) { ((void)xs, ...); return AlVal{}; }
  else return std::vector<E>{E(std::forward<Args>(xs))...};
}
template <typename T> inline bool al_is_null(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }
  else if constexpr (std::is_same_v<D, bool>) return !x;
  else if constexpr (requires { x.is_null(); }) return x.is_null();
  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);
  else if constexpr (requires { x.has_value(); }) return !x.has_value();
  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;
  else { (void)x; return false; }
}
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) - AlVal(b); }
}
template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) * AlVal(b); }
}
template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }
  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {
    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }
    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }
    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }
    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }
    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }
    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }
    else { (void)a; (void)b; return false; }
  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;
  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {
    const double x = static_cast<double>(a), y = static_cast<double>(b);
    return ((x != x) && (y != y)) || x == y;
  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {
    return std::string_view(a) == std::string_view(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);
  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;
  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);
  else { (void)a; (void)b; return false; }
}
template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {
  using DT = std::decay_t<T>;
  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {
    using E = typename DT::value_type;
    if constexpr (std::is_constructible_v<E, H>) {
      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;
    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {
      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;
    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }
  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }
}

/// Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg.
// local
[[nodiscard]] AlVal xa_r4w_vmem(auto sub, auto align, auto off, auto acc) {
  return xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, xa_obj_wasm_simd(sub, acc)));
}

/// Emit `v128.load align=0 offset=off`.
// local
[[nodiscard]] AlVal xa_r4w_vld(auto off, auto acc) {
  return xa_r4w_vmem(int64_t{0}, int64_t{0}, off, acc);
}

/// Emit `v128.store align=0 offset=off`.
// local
[[nodiscard]] AlVal xa_r4w_vst(auto off, auto acc) {
  return xa_r4w_vmem(int64_t{11}, int64_t{0}, off, acc);
}

/// Emit `i8x16.shuffle` with 16 lane-index immediate bytes.
// local
[[nodiscard]] AlVal xa_r4w_shuf(auto lanes, auto acc) {
  return xa_obj_wasm_simd_bytes(int64_t{13}, lanes, acc);
}

/// Emit `v128.const` with 16 raw immediate bytes.
// local
[[nodiscard]] AlVal xa_r4w_vconst(auto bs, auto acc) {
  return xa_obj_wasm_simd_bytes(int64_t{12}, bs, acc);
}

/// Emit `v128.const` all-zero vector.
// local
[[nodiscard]] AlVal xa_r4w_vzero(auto acc) {
  return xa_r4w_vconst(
    sexp(
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0},
      int64_t{0}
    ),
    acc
  );
}

/// Emit `local.set dst (i32.wrap_i64 (local.get src))`.
// local
[[nodiscard]] AlVal xa_r4w_wrap(auto src, auto dst, auto acc) {
  return xa_be_wasm_asm(acc, lget(src), op(int64_t{167}), lset(dst));
}

/// Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`.
// local
[[nodiscard]] AlVal xa_r4w_add32(auto loc, auto imm, auto acc) {
  return xa_be_wasm_asm(acc, lget(loc), i32(imm), op(int64_t{106}), lset(loc));
}

/// Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`.
// local
[[nodiscard]] AlVal xa_r4w_loop_dec(auto loc, auto step, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(loc),
    i32(step),
    op(int64_t{107}),
    ltee(loc),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0})
  );
}

/// Emit a list of `n` repeated valtype bytes onto `acc`.
// local
[[nodiscard]] AlVal xa_r4w_rep(auto n, auto vt, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xa_r4w_rep(al_fx_sub(n, int64_t{1}), vt, al_cons(vt, acc));
  }
}

/// Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone).
// local
[[nodiscard]] AlVal xa_r4w_byte_op_loop(auto kind, auto acc) {
  const auto a0 = xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{6}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0})
  );
  const auto a1 = [&]() -> AlVal {
    if (kind == int64_t{0}) {
      return xa_obj_wasm_simd(int64_t{110}, a0);
    } else if (kind == int64_t{1}) {
      return xa_obj_wasm_simd(int64_t{113}, a0);
    } else if (kind == int64_t{2}) {
      return xa_be_wasm_asm(
        a0,
        lset(int64_t{12}),
        lset(int64_t{11}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{123}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{81}),
        lget(int64_t{13}),
        xa_obj_wasm_simd(int64_t{78}),
        xa_obj_wasm_simd(int64_t{113})
      );
    } else if (kind == int64_t{3}) {
      return xa_be_wasm_asm(
        a0,
        lset(int64_t{12}),
        lset(int64_t{11}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{121}),
        lget(int64_t{11}),
        lget(int64_t{12}),
        xa_obj_wasm_simd(int64_t{119}),
        xa_obj_wasm_simd(int64_t{113})
      );
    } else if (kind == int64_t{4}) {
      return xa_obj_wasm_simd(int64_t{119}, a0);
    } else {
      return xa_obj_wasm_simd(int64_t{121}, a0);
    }
  }();
  return xa_be_wasm_asm(
    a1,
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{9}, int64_t{16}),
    end()
  );
}

/// Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5.
// local
[[nodiscard]] AlVal xa_r4w_byte_op_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{1}, int64_t{6}),
    xa_r4w_wrap(int64_t{2}, int64_t{7}),
    xa_r4w_wrap(int64_t{3}, int64_t{8}),
    xa_r4w_wrap(int64_t{4}, int64_t{9}),
    xa_r4w_wrap(int64_t{0}, int64_t{10}),
    lget(int64_t{10}),
    op(int64_t{69}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{0}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{1}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{13}),
    xa_r4w_byte_op_loop(int64_t{2}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{3}),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{4}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_byte_op_loop(int64_t{4}),
    else_(),
    xa_r4w_byte_op_loop(int64_t{5}),
    end(),
    end(),
    end(),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_byte_op_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    al_list(
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{123},
      int64_t{123},
      int64_t{123}
    ),
    body
  );
}

/// Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`).
// local
[[nodiscard]] AlVal xa_r4w_swizzle_lane(auto k, auto acc) {
  const auto sh = al_fx_mul(k, int64_t{3});
  const auto bsh = al_fx_mul(k, int64_t{8});
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{7}),
    i32(sh),
    op(int64_t{118}),
    i32(int64_t{7}),
    op(int64_t{113}),
    ltee(int64_t{11}),
    i32(int64_t{4}),
    op(int64_t{72}),
    if_(int64_t{127}),
    lget(int64_t{11}),
    else_(),
    i32(int64_t{255}),
    end(),
    i32(bsh),
    op(int64_t{116}),
    lget(int64_t{9}),
    op(int64_t{114}),
    lset(int64_t{9}),
    lget(int64_t{11}),
    i32(int64_t{5}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{10}),
    i32(int64_t{255}),
    i32(bsh),
    op(int64_t{116}),
    op(int64_t{114}),
    lset(int64_t{10}),
    end()
  );
}

/// Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter.
// local
[[nodiscard]] AlVal xa_r4w_swizzle4_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{5}),
    xa_r4w_wrap(int64_t{1}, int64_t{6}),
    xa_r4w_wrap(int64_t{2}, int64_t{7}),
    xa_r4w_wrap(int64_t{3}, int64_t{8}),
    xa_r4w_swizzle_lane(int64_t{0}),
    xa_r4w_swizzle_lane(int64_t{1}),
    xa_r4w_swizzle_lane(int64_t{2}),
    xa_r4w_swizzle_lane(int64_t{3}),
    lget(int64_t{9}),
    xa_obj_wasm_simd(int64_t{17}),
    xa_r4w_vconst(
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{4},
        int64_t{4},
        int64_t{4},
        int64_t{4},
        int64_t{8},
        int64_t{8},
        int64_t{8},
        int64_t{8},
        int64_t{12},
        int64_t{12},
        int64_t{12},
        int64_t{12}
      )
    ),
    xa_obj_wasm_simd(int64_t{112}),
    lset(int64_t{12}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{13}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{6}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_obj_wasm_simd(int64_t{14}),
    lget(int64_t{13}),
    xa_obj_wasm_simd(int64_t{80}),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{5}, int64_t{16}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{8}, int64_t{4}),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_swizzle4_hw",
    xa_r4w_rep(int64_t{5}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    al_list(
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{127},
      int64_t{123},
      int64_t{123}
    ),
    body
  );
}

/// Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1).
// local
[[nodiscard]] AlVal xa_r4w_deint2_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{16}),
    lset(int64_t{15}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{2},
        int64_t{4},
        int64_t{6},
        int64_t{8},
        int64_t{10},
        int64_t{12},
        int64_t{14},
        int64_t{16},
        int64_t{18},
        int64_t{20},
        int64_t{22},
        int64_t{24},
        int64_t{26},
        int64_t{28},
        int64_t{30}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{7}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{1},
        int64_t{3},
        int64_t{5},
        int64_t{7},
        int64_t{9},
        int64_t{11},
        int64_t{13},
        int64_t{15},
        int64_t{17},
        int64_t{19},
        int64_t{21},
        int64_t{23},
        int64_t{25},
        int64_t{27},
        int64_t{29},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{32}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2).
// local
[[nodiscard]] AlVal xa_r4w_deint3_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{16}),
    lset(int64_t{15}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{32}),
    lset(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{3},
        int64_t{6},
        int64_t{9},
        int64_t{12},
        int64_t{15},
        int64_t{18},
        int64_t{21},
        int64_t{24},
        int64_t{27},
        int64_t{30},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{17},
        int64_t{20},
        int64_t{23},
        int64_t{26},
        int64_t{29}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{7}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{1},
        int64_t{4},
        int64_t{7},
        int64_t{10},
        int64_t{13},
        int64_t{16},
        int64_t{19},
        int64_t{22},
        int64_t{25},
        int64_t{28},
        int64_t{31},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{18},
        int64_t{21},
        int64_t{24},
        int64_t{27},
        int64_t{30}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{8}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{2},
        int64_t{5},
        int64_t{8},
        int64_t{11},
        int64_t{14},
        int64_t{17},
        int64_t{20},
        int64_t{23},
        int64_t{26},
        int64_t{29},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{16},
        int64_t{19},
        int64_t{22},
        int64_t{25},
        int64_t{28},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{48}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3).
// local
[[nodiscard]] AlVal xa_r4w_deint4_loop(auto acc) {
  const auto lo8 = sexp(
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7},
    int64_t{16},
    int64_t{17},
    int64_t{18},
    int64_t{19},
    int64_t{20},
    int64_t{21},
    int64_t{22},
    int64_t{23}
  );
  const auto hi8 = sexp(
    int64_t{8},
    int64_t{9},
    int64_t{10},
    int64_t{11},
    int64_t{12},
    int64_t{13},
    int64_t{14},
    int64_t{15},
    int64_t{24},
    int64_t{25},
    int64_t{26},
    int64_t{27},
    int64_t{28},
    int64_t{29},
    int64_t{30},
    int64_t{31}
  );
  const auto g01 = sexp(
    int64_t{0},
    int64_t{4},
    int64_t{8},
    int64_t{12},
    int64_t{16},
    int64_t{20},
    int64_t{24},
    int64_t{28},
    int64_t{1},
    int64_t{5},
    int64_t{9},
    int64_t{13},
    int64_t{17},
    int64_t{21},
    int64_t{25},
    int64_t{29}
  );
  const auto g23 = sexp(
    int64_t{2},
    int64_t{6},
    int64_t{10},
    int64_t{14},
    int64_t{18},
    int64_t{22},
    int64_t{26},
    int64_t{30},
    int64_t{3},
    int64_t{7},
    int64_t{11},
    int64_t{15},
    int64_t{19},
    int64_t{23},
    int64_t{27},
    int64_t{31}
  );
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{16}),
    lset(int64_t{15}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{32}),
    lset(int64_t{16}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{48}),
    lset(int64_t{17}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(g01),
    lset(int64_t{18}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(g01),
    lset(int64_t{19}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(g23),
    lset(int64_t{20}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(g23),
    lset(int64_t{21}),
    lget(int64_t{6}),
    lget(int64_t{18}),
    lget(int64_t{19}),
    xa_r4w_shuf(lo8),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{7}),
    lget(int64_t{18}),
    lget(int64_t{19}),
    xa_r4w_shuf(hi8),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{8}),
    lget(int64_t{20}),
    lget(int64_t{21}),
    xa_r4w_shuf(lo8),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{9}),
    lget(int64_t{20}),
    lget(int64_t{21}),
    xa_r4w_shuf(hi8),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{9}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{64}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
[[nodiscard]] AlVal xa_r4w_deinterleave_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{13}),
    xa_r4w_wrap(int64_t{2}, int64_t{10}),
    xa_r4w_wrap(int64_t{3}, int64_t{12}),
    xa_r4w_wrap(int64_t{4}, int64_t{11}),
    lget(int64_t{6}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{7}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{8}),
    lget(int64_t{13}),
    op(int64_t{106}),
    lset(int64_t{9}),
    lget(int64_t{12}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_deint2_loop(),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_deint3_loop(),
    else_(),
    xa_r4w_deint4_loop(),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_deinterleave_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(int64_t{8}, int64_t{127}, xa_r4w_rep(int64_t{8}, int64_t{123}, nullptr)),
    body
  );
}

/// Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1).
// local
[[nodiscard]] AlVal xa_r4w_int2_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{16},
        int64_t{1},
        int64_t{17},
        int64_t{2},
        int64_t{18},
        int64_t{3},
        int64_t{19},
        int64_t{4},
        int64_t{20},
        int64_t{5},
        int64_t{21},
        int64_t{6},
        int64_t{22},
        int64_t{7},
        int64_t{23}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{8},
        int64_t{24},
        int64_t{9},
        int64_t{25},
        int64_t{10},
        int64_t{26},
        int64_t{11},
        int64_t{27},
        int64_t{12},
        int64_t{28},
        int64_t{13},
        int64_t{29},
        int64_t{14},
        int64_t{30},
        int64_t{15},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{16}),
    xa_r4w_add32(int64_t{6}, int64_t{32}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2).
// local
[[nodiscard]] AlVal xa_r4w_int3_loop(auto acc) {
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{9}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{16},
        int64_t{0},
        int64_t{1},
        int64_t{17},
        int64_t{0},
        int64_t{2},
        int64_t{18},
        int64_t{0},
        int64_t{3},
        int64_t{19},
        int64_t{0},
        int64_t{4},
        int64_t{20},
        int64_t{0},
        int64_t{5}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{16},
        int64_t{3},
        int64_t{4},
        int64_t{17},
        int64_t{6},
        int64_t{7},
        int64_t{18},
        int64_t{9},
        int64_t{10},
        int64_t{19},
        int64_t{12},
        int64_t{13},
        int64_t{20},
        int64_t{15}
      )
    ),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{21},
        int64_t{0},
        int64_t{6},
        int64_t{22},
        int64_t{0},
        int64_t{7},
        int64_t{23},
        int64_t{0},
        int64_t{8},
        int64_t{24},
        int64_t{0},
        int64_t{9},
        int64_t{25},
        int64_t{0},
        int64_t{10},
        int64_t{26}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{21},
        int64_t{2},
        int64_t{3},
        int64_t{22},
        int64_t{5},
        int64_t{6},
        int64_t{23},
        int64_t{8},
        int64_t{9},
        int64_t{24},
        int64_t{11},
        int64_t{12},
        int64_t{25},
        int64_t{14},
        int64_t{15}
      )
    ),
    xa_r4w_vst(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{11},
        int64_t{27},
        int64_t{0},
        int64_t{12},
        int64_t{28},
        int64_t{0},
        int64_t{13},
        int64_t{29},
        int64_t{0},
        int64_t{14},
        int64_t{30},
        int64_t{0},
        int64_t{15},
        int64_t{31},
        int64_t{0}
      )
    ),
    lget(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{26},
        int64_t{1},
        int64_t{2},
        int64_t{27},
        int64_t{4},
        int64_t{5},
        int64_t{28},
        int64_t{7},
        int64_t{8},
        int64_t{29},
        int64_t{10},
        int64_t{11},
        int64_t{30},
        int64_t{13},
        int64_t{14},
        int64_t{31}
      )
    ),
    xa_r4w_vst(int64_t{32}),
    xa_r4w_add32(int64_t{6}, int64_t{48}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{9}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3).
// local
[[nodiscard]] AlVal xa_r4w_int4_loop(auto acc) {
  const auto z0 = sexp(
    int64_t{0},
    int64_t{16},
    int64_t{1},
    int64_t{17},
    int64_t{2},
    int64_t{18},
    int64_t{3},
    int64_t{19},
    int64_t{4},
    int64_t{20},
    int64_t{5},
    int64_t{21},
    int64_t{6},
    int64_t{22},
    int64_t{7},
    int64_t{23}
  );
  const auto z1 = sexp(
    int64_t{8},
    int64_t{24},
    int64_t{9},
    int64_t{25},
    int64_t{10},
    int64_t{26},
    int64_t{11},
    int64_t{27},
    int64_t{12},
    int64_t{28},
    int64_t{13},
    int64_t{29},
    int64_t{14},
    int64_t{30},
    int64_t{15},
    int64_t{31}
  );
  const auto w0 = sexp(
    int64_t{0},
    int64_t{1},
    int64_t{16},
    int64_t{17},
    int64_t{2},
    int64_t{3},
    int64_t{18},
    int64_t{19},
    int64_t{4},
    int64_t{5},
    int64_t{20},
    int64_t{21},
    int64_t{6},
    int64_t{7},
    int64_t{22},
    int64_t{23}
  );
  const auto w1 = sexp(
    int64_t{8},
    int64_t{9},
    int64_t{24},
    int64_t{25},
    int64_t{10},
    int64_t{11},
    int64_t{26},
    int64_t{27},
    int64_t{12},
    int64_t{13},
    int64_t{28},
    int64_t{29},
    int64_t{14},
    int64_t{15},
    int64_t{30},
    int64_t{31}
  );
  return xa_be_wasm_asm(
    acc,
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{7}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{8}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{9}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{16}),
    lget(int64_t{10}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{17}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(z0),
    lset(int64_t{18}),
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r4w_shuf(z1),
    lset(int64_t{19}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(z0),
    lset(int64_t{20}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r4w_shuf(z1),
    lset(int64_t{21}),
    lget(int64_t{6}),
    lget(int64_t{18}),
    lget(int64_t{20}),
    xa_r4w_shuf(w0),
    xa_r4w_vst(int64_t{0}),
    lget(int64_t{6}),
    lget(int64_t{18}),
    lget(int64_t{20}),
    xa_r4w_shuf(w1),
    xa_r4w_vst(int64_t{16}),
    lget(int64_t{6}),
    lget(int64_t{19}),
    lget(int64_t{21}),
    xa_r4w_shuf(w0),
    xa_r4w_vst(int64_t{32}),
    lget(int64_t{6}),
    lget(int64_t{19}),
    lget(int64_t{21}),
    xa_r4w_shuf(w1),
    xa_r4w_vst(int64_t{48}),
    xa_r4w_add32(int64_t{6}, int64_t{64}),
    xa_r4w_add32(int64_t{7}, int64_t{16}),
    xa_r4w_add32(int64_t{8}, int64_t{16}),
    xa_r4w_add32(int64_t{9}, int64_t{16}),
    xa_r4w_add32(int64_t{10}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{11}, int64_t{16}),
    end()
  );
}

/// Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
[[nodiscard]] AlVal xa_r4w_interleave_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{7}),
    xa_r4w_wrap(int64_t{2}, int64_t{13}),
    xa_r4w_wrap(int64_t{3}, int64_t{12}),
    xa_r4w_wrap(int64_t{4}, int64_t{11}),
    lget(int64_t{7}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{8}),
    lget(int64_t{13}),
    op(int64_t{106}),
    ltee(int64_t{9}),
    lget(int64_t{13}),
    op(int64_t{106}),
    lset(int64_t{10}),
    lget(int64_t{12}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_int2_loop(),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r4w_int3_loop(),
    else_(),
    xa_r4w_int4_loop(),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_interleave_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(int64_t{8}, int64_t{127}, xa_r4w_rep(int64_t{8}, int64_t{123}, nullptr)),
    body
  );
}

/// Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1).
// local
[[nodiscard]] AlVal xa_r4w_macc_load(auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{13}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{16}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{-4}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    ltee(int64_t{27}),
    lget(int64_t{27}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{2},
        int64_t{2},
        int64_t{4},
        int64_t{4},
        int64_t{6},
        int64_t{6},
        int64_t{8},
        int64_t{8},
        int64_t{10},
        int64_t{10},
        int64_t{12},
        int64_t{12},
        int64_t{14},
        int64_t{14}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{16}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{-2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vmem(int64_t{93}, int64_t{0}, int64_t{0}),
    ltee(int64_t{27}),
    lget(int64_t{27}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{1},
        int64_t{1},
        int64_t{2},
        int64_t{2},
        int64_t{3},
        int64_t{3},
        int64_t{4},
        int64_t{4},
        int64_t{5},
        int64_t{5},
        int64_t{6},
        int64_t{6},
        int64_t{7},
        int64_t{7}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{8}),
    else_(),
    lget(int64_t{13}),
    op(int64_t{69}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vmem(int64_t{7}, int64_t{0}, int64_t{0}),
    lset(int64_t{23}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{2},
        int64_t{4},
        int64_t{6},
        int64_t{8},
        int64_t{10},
        int64_t{12},
        int64_t{14},
        int64_t{16},
        int64_t{18},
        int64_t{20},
        int64_t{22},
        int64_t{24},
        int64_t{26},
        int64_t{28},
        int64_t{30}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{32}),
    else_(),
    lget(int64_t{13}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{3},
        int64_t{6},
        int64_t{9},
        int64_t{12},
        int64_t{15},
        int64_t{18},
        int64_t{21},
        int64_t{24},
        int64_t{27},
        int64_t{30},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{32}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{8},
        int64_t{9},
        int64_t{10},
        int64_t{17},
        int64_t{20},
        int64_t{23},
        int64_t{26},
        int64_t{29}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{48}),
    else_(),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{0}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{16}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{4},
        int64_t{8},
        int64_t{12},
        int64_t{16},
        int64_t{20},
        int64_t{24},
        int64_t{28},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lset(int64_t{27}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{32}),
    lget(int64_t{12}),
    xa_r4w_vld(int64_t{48}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{4},
        int64_t{8},
        int64_t{12},
        int64_t{16},
        int64_t{20},
        int64_t{24},
        int64_t{28},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    lset(int64_t{28}),
    lget(int64_t{27}),
    lget(int64_t{28}),
    xa_r4w_shuf(
      sexp(
        int64_t{0},
        int64_t{1},
        int64_t{2},
        int64_t{3},
        int64_t{4},
        int64_t{5},
        int64_t{6},
        int64_t{7},
        int64_t{16},
        int64_t{17},
        int64_t{18},
        int64_t{19},
        int64_t{20},
        int64_t{21},
        int64_t{22},
        int64_t{23}
      )
    ),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{12}, int64_t{64}),
    end(),
    end(),
    end(),
    end(),
    end(),
    end()
  );
}

/// Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes.
// local
[[nodiscard]] AlVal xa_r4w_macc_q(auto acc_loc, auto src_loc, auto ext_op, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(acc_loc),
    lget(src_loc),
    xa_obj_wasm_simd(ext_op),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{181}),
    xa_obj_wasm_simd(int64_t{174}),
    lset(acc_loc)
  );
}

/// Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter.
// local
[[nodiscard]] AlVal xa_r4w_macc_u8_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{5}),
    xa_r4w_wrap(int64_t{1}, int64_t{6}),
    xa_r4w_wrap(int64_t{2}, int64_t{7}),
    xa_r4w_wrap(int64_t{3}, int64_t{8}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{14}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{8}),
    lset(int64_t{15}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    lset(int64_t{16}),
    lget(int64_t{6}),
    mem(int64_t{40}, int64_t{2}, int64_t{24}),
    lset(int64_t{17}),
    lget(int64_t{7}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{9}),
    lget(int64_t{7}),
    mem(int64_t{40}, int64_t{2}, int64_t{80}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{18}),
    lget(int64_t{7}),
    mem(int64_t{40}, int64_t{2}, int64_t{88}),
    lset(int64_t{10}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{18}),
    lset(int64_t{19}),
    lget(int64_t{18}),
    lset(int64_t{20}),
    lget(int64_t{18}),
    lset(int64_t{21}),
    lget(int64_t{18}),
    lset(int64_t{22}),
    i32(int64_t{0}),
    lset(int64_t{11}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{11}),
    op(int64_t{69}),
    if_(int64_t{127}),
    lget(int64_t{14}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{127}),
    lget(int64_t{15}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{127}),
    lget(int64_t{16}),
    else_(),
    lget(int64_t{17}),
    end(),
    end(),
    end(),
    lset(int64_t{12}),
    lget(int64_t{7}),
    lget(int64_t{11}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{48}),
    lset(int64_t{13}),
    xa_r4w_macc_load(),
    lget(int64_t{11}),
    op(int64_t{69}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    lset(int64_t{14}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    lset(int64_t{15}),
    else_(),
    lget(int64_t{11}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{12}),
    lset(int64_t{16}),
    else_(),
    lget(int64_t{12}),
    lset(int64_t{17}),
    end(),
    end(),
    end(),
    lget(int64_t{7}),
    lget(int64_t{11}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{24}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{137}),
    lset(int64_t{25}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{138}),
    lset(int64_t{26}),
    xa_r4w_macc_q(int64_t{19}, int64_t{25}, int64_t{169}),
    xa_r4w_macc_q(int64_t{20}, int64_t{25}, int64_t{170}),
    xa_r4w_macc_q(int64_t{21}, int64_t{26}, int64_t{169}),
    xa_r4w_macc_q(int64_t{22}, int64_t{26}, int64_t{170}),
    lget(int64_t{11}),
    i32(int64_t{1}),
    op(int64_t{106}),
    ltee(int64_t{11}),
    lget(int64_t{9}),
    op(int64_t{72}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    lget(int64_t{5}),
    lget(int64_t{19}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    lget(int64_t{20}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    xa_obj_wasm_simd(int64_t{133}),
    lget(int64_t{21}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    lget(int64_t{22}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{172}),
    xa_obj_wasm_simd(int64_t{133}),
    xa_obj_wasm_simd(int64_t{102}),
    xa_r4w_vst(int64_t{0}),
    xa_r4w_add32(int64_t{5}, int64_t{16}),
    xa_r4w_loop_dec(int64_t{8}, int64_t{16}),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_macc_u8_hw",
    xa_r4w_rep(int64_t{5}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(int64_t{13}, int64_t{127}, xa_r4w_rep(int64_t{11}, int64_t{123}, nullptr)),
    body
  );
}

/// Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`.
// local
[[nodiscard]] AlVal xa_r4w_rh_store_lane(auto vloc, auto lane, auto off, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{6}),
    lget(vloc),
    xa_obj_wasm_simd_lane(int64_t{29}, lane),
    lset(int64_t{19}),
    lget(int64_t{13}),
    if_(int64_t{126}),
    lget(int64_t{19}),
    i64(int64_t{8}),
    op(int64_t{134}),
    lget(int64_t{17}),
    op(int64_t{124}),
    lget(int64_t{18}),
    op(int64_t{128}),
    else_(),
    lget(int64_t{19}),
    lget(int64_t{17}),
    op(int64_t{124}),
    lget(int64_t{18}),
    op(int64_t{135}),
    end(),
    ltee(int64_t{19}),
    i64(int64_t{-2147483648}),
    op(int64_t{83}),
    if_(int64_t{126}),
    i64(int64_t{-2147483648}),
    else_(),
    lget(int64_t{19}),
    i64(int64_t{2147483647}),
    op(int64_t{85}),
    if_(int64_t{126}),
    i64(int64_t{2147483647}),
    else_(),
    lget(int64_t{19}),
    end(),
    end(),
    op(int64_t{167}),
    mem(int64_t{54}, int64_t{2}, off)
  );
}

/// Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4).
// local
[[nodiscard]] AlVal xa_r4w_resample_h_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{7}),
    xa_r4w_wrap(int64_t{2}, int64_t{8}),
    xa_r4w_wrap(int64_t{3}, int64_t{9}),
    xa_r4w_wrap(int64_t{4}, int64_t{10}),
    xa_r4w_wrap(int64_t{5}, int64_t{11}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{12}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    lset(int64_t{13}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{24}),
    lset(int64_t{17}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{32}),
    lset(int64_t{18}),
    i32(int64_t{0}),
    lset(int64_t{14}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{14}),
    lget(int64_t{12}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{10}),
    lget(int64_t{14}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lset(int64_t{15}),
    lget(int64_t{10}),
    lget(int64_t{14}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{8}),
    lset(int64_t{16}),
    xa_r4w_vzero(),
    lset(int64_t{20}),
    xa_r4w_vzero(),
    lset(int64_t{21}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{15}),
    lget(int64_t{16}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{7}),
    lget(int64_t{8}),
    lget(int64_t{15}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    i32(int64_t{2}),
    op(int64_t{116}),
    op(int64_t{106}),
    xa_r4w_vmem(int64_t{92}, int64_t{0}, int64_t{0}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{169}),
    lset(int64_t{22}),
    lget(int64_t{9}),
    lget(int64_t{15}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{23}),
    lget(int64_t{20}),
    lget(int64_t{22}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{220}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{20}),
    lget(int64_t{21}),
    lget(int64_t{22}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{221}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{21}),
    xa_r4w_add32(int64_t{15}, int64_t{1}),
    br(int64_t{0}),
    end(),
    end(),
    xa_r4w_rh_store_lane(int64_t{20}, int64_t{0}, int64_t{0}),
    xa_r4w_rh_store_lane(int64_t{20}, int64_t{1}, int64_t{4}),
    xa_r4w_rh_store_lane(int64_t{21}, int64_t{0}, int64_t{8}),
    xa_r4w_rh_store_lane(int64_t{21}, int64_t{1}, int64_t{12}),
    xa_r4w_add32(int64_t{6}, int64_t{16}),
    xa_r4w_add32(int64_t{14}, int64_t{1}),
    br(int64_t{0}),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_resample_h_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(
      int64_t{11},
      int64_t{127},
      xa_r4w_rep(int64_t{3}, int64_t{126}, xa_r4w_rep(int64_t{4}, int64_t{123}, nullptr))
    ),
    body
  );
}

/// Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`.
// local
[[nodiscard]] AlVal xa_r4w_rv_store_lane(auto vloc, auto lane, auto off, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{6}),
    lget(vloc),
    xa_obj_wasm_simd_lane(int64_t{29}, lane),
    lget(int64_t{19}),
    op(int64_t{124}),
    lset(int64_t{21}),
    lget(int64_t{14}),
    if_(int64_t{126}),
    lget(int64_t{21}),
    i64(int64_t{0}),
    op(int64_t{87}),
    if_(int64_t{126}),
    i64(int64_t{0}),
    else_(),
    lget(int64_t{21}),
    lget(int64_t{20}),
    op(int64_t{128}),
    end(),
    else_(),
    lget(int64_t{21}),
    lget(int64_t{20}),
    op(int64_t{135}),
    end(),
    ltee(int64_t{21}),
    i64(int64_t{0}),
    op(int64_t{83}),
    if_(int64_t{126}),
    i64(int64_t{0}),
    else_(),
    lget(int64_t{21}),
    i64(int64_t{255}),
    op(int64_t{85}),
    if_(int64_t{126}),
    i64(int64_t{255}),
    else_(),
    lget(int64_t{21}),
    end(),
    end(),
    op(int64_t{167}),
    mem(int64_t{58}, int64_t{0}, off)
  );
}

/// Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter.
// local
[[nodiscard]] AlVal xa_r4w_resample_v16_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r4w_wrap(int64_t{0}, int64_t{6}),
    xa_r4w_wrap(int64_t{1}, int64_t{7}),
    xa_r4w_wrap(int64_t{2}, int64_t{8}),
    xa_r4w_wrap(int64_t{3}, int64_t{9}),
    xa_r4w_wrap(int64_t{4}, int64_t{10}),
    xa_r4w_wrap(int64_t{5}, int64_t{11}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{8}),
    lset(int64_t{12}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{16}),
    lset(int64_t{18}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{24}),
    lset(int64_t{17}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{32}),
    lset(int64_t{13}),
    lget(int64_t{11}),
    mem(int64_t{40}, int64_t{2}, int64_t{40}),
    lset(int64_t{14}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{48}),
    lset(int64_t{19}),
    lget(int64_t{11}),
    mem(int64_t{41}, int64_t{3}, int64_t{56}),
    lset(int64_t{20}),
    i32(int64_t{0}),
    lset(int64_t{15}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{15}),
    lget(int64_t{12}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{18}),
    lset(int64_t{16}),
    xa_r4w_vzero(),
    lset(int64_t{22}),
    xa_r4w_vzero(),
    lset(int64_t{23}),
    xa_obj_wasm_block(int64_t{64}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    op(int64_t{78}),
    xa_obj_wasm_br_if(int64_t{1}),
    lget(int64_t{7}),
    lget(int64_t{9}),
    lget(int64_t{16}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    lget(int64_t{13}),
    op(int64_t{107}),
    lget(int64_t{8}),
    op(int64_t{108}),
    lget(int64_t{15}),
    op(int64_t{106}),
    i32(int64_t{2}),
    op(int64_t{116}),
    op(int64_t{106}),
    xa_r4w_vld(int64_t{0}),
    lset(int64_t{24}),
    lget(int64_t{10}),
    lget(int64_t{16}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    mem(int64_t{40}, int64_t{2}, int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{25}),
    lget(int64_t{22}),
    lget(int64_t{24}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{220}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{22}),
    lget(int64_t{23}),
    lget(int64_t{24}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{221}),
    xa_obj_wasm_simd(int64_t{206}),
    lset(int64_t{23}),
    xa_r4w_add32(int64_t{16}, int64_t{1}),
    br(int64_t{0}),
    end(),
    end(),
    xa_r4w_rv_store_lane(int64_t{22}, int64_t{0}, int64_t{0}),
    xa_r4w_rv_store_lane(int64_t{22}, int64_t{1}, int64_t{1}),
    xa_r4w_rv_store_lane(int64_t{23}, int64_t{0}, int64_t{2}),
    xa_r4w_rv_store_lane(int64_t{23}, int64_t{1}, int64_t{3}),
    xa_r4w_add32(int64_t{6}, int64_t{4}),
    xa_r4w_add32(int64_t{15}, int64_t{4}),
    br(int64_t{0}),
    end(),
    end(),
    i64(int64_t{0})
  );
  return al_list(
    "rt_r4_resample_v16_hw",
    xa_r4w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r4w_rep(
      int64_t{13},
      int64_t{127},
      xa_r4w_rep(int64_t{3}, int64_t{126}, xa_r4w_rep(int64_t{4}, int64_t{123}, nullptr))
    ),
    body
  );
}

/// Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden.
[[nodiscard]] AlVal xa_be_wasm_media_leaf_rec(auto nm, auto ns) {
  if (al_equal(nm, "rt_media_hw_probe")) {
    return al_list(
      nm,
      al_list(int64_t{126}),
      al_list(int64_t{126}),
      nullptr,
      xa_obj_wasm_i64_const((al_truthy(ns) ? int64_t{0} : int64_t{1}), nullptr)
    );
  } else if (al_truthy(ns)) {
    return nullptr;
  } else if (al_equal(nm, "rt_r4_byte_op_hw")) {
    return xa_r4w_byte_op_rec();
  } else if (al_equal(nm, "rt_r4_swizzle4_hw")) {
    return xa_r4w_swizzle4_rec();
  } else if (al_equal(nm, "rt_r4_deinterleave_hw")) {
    return xa_r4w_deinterleave_rec();
  } else if (al_equal(nm, "rt_r4_interleave_hw")) {
    return xa_r4w_interleave_rec();
  } else if (al_equal(nm, "rt_r4_macc_u8_hw")) {
    return xa_r4w_macc_u8_rec();
  } else if (al_equal(nm, "rt_r4_resample_h_hw")) {
    return xa_r4w_resample_h_rec();
  } else if (al_equal(nm, "rt_r4_resample_v16_hw")) {
    return xa_r4w_resample_v16_rec();
  } else {
    return nullptr;
  }
}

