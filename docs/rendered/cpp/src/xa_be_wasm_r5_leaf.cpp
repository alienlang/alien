// [Alien pure view (cpp) | 44 fns, 0 structs | 0 effectful]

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
template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("modulo by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};
    const int64_t m = x % y;
    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
}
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
    return static_cast<double>(a) == static_cast<double>(b);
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

/// Emit a 0xFD-prefixed SIMD128 memory instruction with (align, offset) memarg.
// local
[[nodiscard]] AlVal xa_r5w_vmem(auto sub, auto align, auto off, auto acc) {
  return xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, xa_obj_wasm_simd(sub, acc)));
}

/// Emit v128.load align=0 offset=off.
// local
[[nodiscard]] AlVal xa_r5w_vld(auto off, auto acc) {
  return xa_r5w_vmem(int64_t{0}, int64_t{0}, off, acc);
}

/// Emit v128.store align=0 offset=off.
// local
[[nodiscard]] AlVal xa_r5w_vst(auto off, auto acc) {
  return xa_r5w_vmem(int64_t{11}, int64_t{0}, off, acc);
}

/// Emit v128.load32_zero align=0 offset=off (sub=92).
// local
[[nodiscard]] AlVal xa_r5w_vld32z(auto off, auto acc) {
  return xa_r5w_vmem(int64_t{92}, int64_t{0}, off, acc);
}

/// Emit v128.load64_zero align=0 offset=off (sub=93).
// local
[[nodiscard]] AlVal xa_r5w_vld64z(auto off, auto acc) {
  return xa_r5w_vmem(int64_t{93}, int64_t{0}, off, acc);
}

/// Emit v128.store16/32/64_lane (sub=89/90/91) align=0 offset=off lane=lane.
// local
[[nodiscard]] AlVal xa_r5w_vst_lane(auto sub, auto off, auto lane, auto acc) {
  return al_cons(lane, xa_r5w_vmem(sub, int64_t{0}, off, acc));
}

/// Emit i8x16.shuffle (sub=13) with 16 lane bytes.
// local
[[nodiscard]] AlVal xa_r5w_shuf(auto lanes, auto acc) {
  return xa_obj_wasm_simd_bytes(int64_t{13}, lanes, acc);
}

/// Emit v128.const with 16 raw immediate bytes.
// local
[[nodiscard]] AlVal xa_r5w_vconst(auto bs, auto acc) {
  return xa_obj_wasm_simd_bytes(int64_t{12}, bs, acc);
}

/// Emit local.set dst (i32.wrap_i64 (local.get src)).
// local
[[nodiscard]] AlVal xa_r5w_wrap(auto src, auto dst, auto acc) {
  return xa_be_wasm_asm(acc, lget(src), op(int64_t{167}), lset(dst));
}

/// Emit local.set loc (i32.add (local.get loc) (i32.const imm)).
// local
[[nodiscard]] AlVal xa_r5w_add32(auto loc, auto imm, auto acc) {
  return xa_be_wasm_asm(acc, lget(loc), i32(imm), op(int64_t{106}), lset(loc));
}

/// Emit a list of n repeated valtype bytes onto acc.
// local
[[nodiscard]] AlVal xa_r5w_rep(auto n, auto vt, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xa_r5w_rep(al_fx_sub(n, int64_t{1}), vt, al_cons(vt, acc));
  }
}

/// Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of i32 local `vloc` to [dp=local 6].
/// Params/locals: 6=dp, 7=rp, 8=pp, 9=rb, 10=bpp, 11=done, vloc=pixel i32.
// local
[[nodiscard]] AlVal xa_r5w_png_st_px(auto vloc, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{10}),
    i32(int64_t{4}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{6}),
    lget(vloc),
    op(int64_t{54}),
    xa_obj_wasm_uleb(int64_t{0}),
    xa_obj_wasm_uleb(int64_t{0}),
    else_(),
    lget(int64_t{6}),
    lget(vloc),
    op(int64_t{59}),
    xa_obj_wasm_uleb(int64_t{0}),
    xa_obj_wasm_uleb(int64_t{0}),
    lget(int64_t{10}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{6}),
    lget(vloc),
    i32(int64_t{16}),
    op(int64_t{118}),
    op(int64_t{58}),
    xa_obj_wasm_uleb(int64_t{0}),
    xa_obj_wasm_uleb(int64_t{2}),
    end(),
    end(),
    lget(int64_t{6}),
    lget(int64_t{10}),
    op(int64_t{106}),
    lset(int64_t{6}),
    lget(int64_t{7}),
    lget(int64_t{10}),
    op(int64_t{106}),
    lset(int64_t{7}),
    lget(int64_t{8}),
    lget(int64_t{10}),
    op(int64_t{106}),
    lset(int64_t{8}),
    lget(int64_t{11}),
    lget(int64_t{10}),
    op(int64_t{106}),
    ltee(int64_t{11}),
    i32(int64_t{4}),
    op(int64_t{106}),
    lget(int64_t{9}),
    op(int64_t{77}),
    xa_obj_wasm_br_if(int64_t{0})
  );
}

/// Emit tight Wasm32 bpp=1 PNG unfilter loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, no pp load), Paeth (4).
/// Uses i32 locals: 5=flt, 6=dp, 7=rp, 8=pp, 9=rb, 11=done, 12=cnt, 22=a, 23=c, 24=b, 25=pa/min, 26=pb, 27=pc, 28=pr.
// local
[[nodiscard]] AlVal xa_r5w_png_bpp1(auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    if_(int64_t{64}),
    lget(int64_t{5}),
    i32(int64_t{1}),
    op(int64_t{70}),
    lget(int64_t{5}),
    i32(int64_t{6}),
    op(int64_t{70}),
    op(int64_t{114}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    lset(int64_t{22}),
    lget(int64_t{9}),
    ltee(int64_t{11}),
    lset(int64_t{12}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{6}),
    lget(int64_t{22}),
    lget(int64_t{7}),
    mem(int64_t{45}, int64_t{0}, int64_t{0}),
    op(int64_t{106}),
    i32(int64_t{255}),
    op(int64_t{113}),
    ltee(int64_t{22}),
    mem(int64_t{58}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{6}, int64_t{1}),
    xa_r5w_add32(int64_t{7}, int64_t{1}),
    lget(int64_t{12}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{12}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    else_(),
    lget(int64_t{5}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    lset(int64_t{22}),
    lget(int64_t{9}),
    ltee(int64_t{11}),
    lset(int64_t{12}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{6}),
    lget(int64_t{22}),
    lget(int64_t{8}),
    mem(int64_t{45}, int64_t{0}, int64_t{0}),
    op(int64_t{106}),
    i32(int64_t{1}),
    op(int64_t{118}),
    lget(int64_t{7}),
    mem(int64_t{45}, int64_t{0}, int64_t{0}),
    op(int64_t{106}),
    i32(int64_t{255}),
    op(int64_t{113}),
    ltee(int64_t{22}),
    mem(int64_t{58}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{6}, int64_t{1}),
    xa_r5w_add32(int64_t{7}, int64_t{1}),
    xa_r5w_add32(int64_t{8}, int64_t{1}),
    lget(int64_t{12}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{12}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    else_(),
    lget(int64_t{5}),
    i32(int64_t{5}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    lset(int64_t{22}),
    lget(int64_t{9}),
    ltee(int64_t{11}),
    lset(int64_t{12}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{6}),
    lget(int64_t{22}),
    i32(int64_t{1}),
    op(int64_t{118}),
    lget(int64_t{7}),
    mem(int64_t{45}, int64_t{0}, int64_t{0}),
    op(int64_t{106}),
    i32(int64_t{255}),
    op(int64_t{113}),
    ltee(int64_t{22}),
    mem(int64_t{58}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{6}, int64_t{1}),
    xa_r5w_add32(int64_t{7}, int64_t{1}),
    lget(int64_t{12}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{12}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    else_(),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    lset(int64_t{22}),
    i32(int64_t{0}),
    lset(int64_t{23}),
    lget(int64_t{9}),
    ltee(int64_t{11}),
    lset(int64_t{12}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{8}),
    mem(int64_t{45}, int64_t{0}, int64_t{0}),
    ltee(int64_t{24}),
    lget(int64_t{23}),
    op(int64_t{107}),
    ltee(int64_t{25}),
    lget(int64_t{22}),
    lget(int64_t{23}),
    op(int64_t{107}),
    ltee(int64_t{26}),
    op(int64_t{106}),
    lset(int64_t{27}),
    lget(int64_t{25}),
    i32(int64_t{0}),
    op(int64_t{72}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    lget(int64_t{25}),
    op(int64_t{107}),
    lset(int64_t{25}),
    end(),
    lget(int64_t{26}),
    i32(int64_t{0}),
    op(int64_t{72}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    lget(int64_t{26}),
    op(int64_t{107}),
    lset(int64_t{26}),
    end(),
    lget(int64_t{27}),
    i32(int64_t{0}),
    op(int64_t{72}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    lget(int64_t{27}),
    op(int64_t{107}),
    lset(int64_t{27}),
    end(),
    lget(int64_t{22}),
    lset(int64_t{28}),
    lget(int64_t{26}),
    lget(int64_t{25}),
    op(int64_t{72}),
    if_(int64_t{64}),
    lget(int64_t{26}),
    lset(int64_t{25}),
    lget(int64_t{24}),
    lset(int64_t{28}),
    end(),
    lget(int64_t{27}),
    lget(int64_t{25}),
    op(int64_t{72}),
    if_(int64_t{64}),
    lget(int64_t{23}),
    lset(int64_t{28}),
    end(),
    lget(int64_t{6}),
    lget(int64_t{28}),
    lget(int64_t{7}),
    mem(int64_t{45}, int64_t{0}, int64_t{0}),
    op(int64_t{106}),
    i32(int64_t{255}),
    op(int64_t{113}),
    ltee(int64_t{22}),
    mem(int64_t{58}, int64_t{0}, int64_t{0}),
    lget(int64_t{24}),
    lset(int64_t{23}),
    xa_r5w_add32(int64_t{6}, int64_t{1}),
    xa_r5w_add32(int64_t{7}, int64_t{1}),
    xa_r5w_add32(int64_t{8}, int64_t{1}),
    lget(int64_t{12}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{12}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    end(),
    end(),
    end(),
    end(),
    end()
  );
}

/// Emit SIMD128 `rt_r5_png_unfilter_hw(fbm, dp, rp, pp, rb) -> done`.
/// Accelerates Up (16B/iter across all bpp), bpp=1 tight loops, and bpp in {2, 3, 4} SIMD loops.
// local
[[nodiscard]] AlVal xa_r5w_png_unfilter_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r5w_wrap(int64_t{0}, int64_t{5}),
    xa_r5w_wrap(int64_t{1}, int64_t{6}),
    xa_r5w_wrap(int64_t{2}, int64_t{7}),
    xa_r5w_wrap(int64_t{3}, int64_t{8}),
    xa_r5w_wrap(int64_t{4}, int64_t{9}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{118}),
    i32(int64_t{15}),
    op(int64_t{113}),
    lset(int64_t{10}),
    lget(int64_t{5}),
    i32(int64_t{15}),
    op(int64_t{113}),
    lset(int64_t{5}),
    i32(int64_t{0}),
    lset(int64_t{11}),
    lget(int64_t{5}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{9}),
    i32(int64_t{16}),
    op(int64_t{79}),
    if_(int64_t{64}),
    lget(int64_t{9}),
    i32(int64_t{-16}),
    op(int64_t{113}),
    ltee(int64_t{11}),
    lset(int64_t{12}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{6}),
    lget(int64_t{7}),
    xa_r5w_vld(int64_t{0}),
    lget(int64_t{8}),
    xa_r5w_vld(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    xa_r5w_vst(int64_t{0}),
    xa_r5w_add32(int64_t{6}, int64_t{16}),
    xa_r5w_add32(int64_t{7}, int64_t{16}),
    xa_r5w_add32(int64_t{8}, int64_t{16}),
    lget(int64_t{12}),
    i32(int64_t{16}),
    op(int64_t{107}),
    ltee(int64_t{12}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    end(),
    else_(),
    lget(int64_t{10}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r5w_png_bpp1(),
    else_(),
    lget(int64_t{9}),
    i32(int64_t{4}),
    op(int64_t{79}),
    lget(int64_t{10}),
    i32(int64_t{2}),
    op(int64_t{70}),
    lget(int64_t{10}),
    i32(int64_t{3}),
    op(int64_t{70}),
    op(int64_t{114}),
    lget(int64_t{10}),
    i32(int64_t{4}),
    op(int64_t{70}),
    op(int64_t{114}),
    op(int64_t{113}),
    if_(int64_t{64}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    ltee(int64_t{13}),
    lset(int64_t{14}),
    i32(int64_t{255}),
    xa_obj_wasm_simd(int64_t{16}),
    lset(int64_t{21}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{7}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{137}),
    lset(int64_t{15}),
    lget(int64_t{8}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{137}),
    lset(int64_t{16}),
    lget(int64_t{16}),
    lget(int64_t{14}),
    xa_obj_wasm_simd(int64_t{145}),
    ltee(int64_t{17}),
    lget(int64_t{13}),
    lget(int64_t{14}),
    xa_obj_wasm_simd(int64_t{145}),
    ltee(int64_t{18}),
    xa_obj_wasm_simd(int64_t{142}),
    xa_obj_wasm_simd(int64_t{128}),
    lset(int64_t{19}),
    lget(int64_t{17}),
    xa_obj_wasm_simd(int64_t{128}),
    lset(int64_t{17}),
    lget(int64_t{18}),
    xa_obj_wasm_simd(int64_t{128}),
    lset(int64_t{18}),
    lget(int64_t{17}),
    lget(int64_t{18}),
    xa_obj_wasm_simd(int64_t{150}),
    lget(int64_t{19}),
    xa_obj_wasm_simd(int64_t{150}),
    lset(int64_t{20}),
    lget(int64_t{13}),
    lget(int64_t{16}),
    lget(int64_t{14}),
    lget(int64_t{18}),
    lget(int64_t{20}),
    xa_obj_wasm_simd(int64_t{45}),
    xa_obj_wasm_simd(int64_t{82}),
    lget(int64_t{17}),
    lget(int64_t{20}),
    xa_obj_wasm_simd(int64_t{45}),
    xa_obj_wasm_simd(int64_t{82}),
    lget(int64_t{15}),
    xa_obj_wasm_simd(int64_t{142}),
    lget(int64_t{21}),
    xa_obj_wasm_simd(int64_t{78}),
    ltee(int64_t{13}),
    lget(int64_t{13}),
    xa_obj_wasm_simd(int64_t{102}),
    xa_obj_wasm_simd_bytes(int64_t{27}, sexp(int64_t{0})),
    lset(int64_t{12}),
    lget(int64_t{16}),
    lset(int64_t{14}),
    xa_r5w_png_st_px(int64_t{12}),
    end(),
    else_(),
    lget(int64_t{5}),
    i32(int64_t{1}),
    op(int64_t{70}),
    lget(int64_t{5}),
    i32(int64_t{6}),
    op(int64_t{70}),
    op(int64_t{114}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{13}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{13}),
    lget(int64_t{7}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    ltee(int64_t{13}),
    xa_obj_wasm_simd_bytes(int64_t{27}, sexp(int64_t{0})),
    lset(int64_t{12}),
    xa_r5w_png_st_px(int64_t{12}),
    end(),
    else_(),
    lget(int64_t{5}),
    i32(int64_t{3}),
    op(int64_t{70}),
    lget(int64_t{5}),
    i32(int64_t{5}),
    op(int64_t{70}),
    op(int64_t{114}),
    if_(int64_t{64}),
    i32(int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    ltee(int64_t{13}),
    lset(int64_t{16}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{21}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{8}),
    xa_r5w_vld32z(int64_t{0}),
    lset(int64_t{16}),
    end(),
    lget(int64_t{13}),
    lget(int64_t{16}),
    xa_obj_wasm_simd(int64_t{123}),
    lget(int64_t{13}),
    lget(int64_t{16}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{21}),
    xa_obj_wasm_simd(int64_t{78}),
    xa_obj_wasm_simd(int64_t{113}),
    lget(int64_t{7}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    ltee(int64_t{13}),
    xa_obj_wasm_simd_bytes(int64_t{27}, sexp(int64_t{0})),
    lset(int64_t{12}),
    xa_r5w_png_st_px(int64_t{12}),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    lget(int64_t{11}),
    op(int64_t{173})
  );
  return al_list(
    "rt_r5_png_unfilter_hw",
    xa_r5w_rep(int64_t{5}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r5w_rep(
      int64_t{8},
      int64_t{127},
      xa_r5w_rep(int64_t{9}, int64_t{123}, xa_r5w_rep(int64_t{7}, int64_t{127}, nullptr))
    ),
    body
  );
}

/// Emit SIMD128 VP8L serial modes 5, 6, 10 (exact floor ~avgr_u(~a,~b)) and 12, 13 (exact ClampAddSubtract Full/Half).
/// Locals: 4=op, 5=dp, 6=pp, 7=px, 8=done, 9=cnt, 10=v_ff/v_L, 11=v_L/v_TL, 12=v_T, 13=v_TR/v_df, 14=v_tmp.
// local
[[nodiscard]] AlVal xa_r5w_vp8l_ext(auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{4}),
    i32(int64_t{5}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{-1}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{10}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{107}),
    xa_r5w_vld32z(int64_t{0}),
    lset(int64_t{11}),
    lget(int64_t{7}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{11}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{8}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    xa_obj_wasm_simd(int64_t{123}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{4}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    xa_obj_wasm_simd(int64_t{123}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{5}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    ltee(int64_t{11}),
    xa_r5w_vst_lane(int64_t{90}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{4}),
    xa_r5w_add32(int64_t{6}, int64_t{4}),
    lget(int64_t{9}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    else_(),
    lget(int64_t{4}),
    i32(int64_t{6}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{-1}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{10}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{107}),
    xa_r5w_vld32z(int64_t{0}),
    lset(int64_t{11}),
    lget(int64_t{7}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{11}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{0}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    xa_obj_wasm_simd(int64_t{123}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{5}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    ltee(int64_t{11}),
    xa_r5w_vst_lane(int64_t{90}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{4}),
    xa_r5w_add32(int64_t{6}, int64_t{4}),
    lget(int64_t{9}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    else_(),
    lget(int64_t{4}),
    i32(int64_t{10}),
    op(int64_t{70}),
    if_(int64_t{64}),
    i32(int64_t{-1}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{10}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{107}),
    xa_r5w_vld32z(int64_t{0}),
    lset(int64_t{11}),
    lget(int64_t{7}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{11}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{0}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    xa_obj_wasm_simd(int64_t{123}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{4}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{8}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    xa_obj_wasm_simd(int64_t{123}),
    xa_obj_wasm_simd(int64_t{123}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{5}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    ltee(int64_t{11}),
    xa_r5w_vst_lane(int64_t{90}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{4}),
    xa_r5w_add32(int64_t{6}, int64_t{4}),
    lget(int64_t{9}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    else_(),
    lget(int64_t{4}),
    i32(int64_t{12}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{107}),
    xa_r5w_vld32z(int64_t{0}),
    lset(int64_t{11}),
    lget(int64_t{7}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{11}),
    xa_obj_wasm_simd(int64_t{137}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{4}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{142}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{145}),
    ltee(int64_t{12}),
    lget(int64_t{12}),
    xa_obj_wasm_simd(int64_t{102}),
    lget(int64_t{5}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    ltee(int64_t{11}),
    xa_r5w_vst_lane(int64_t{90}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{4}),
    xa_r5w_add32(int64_t{6}, int64_t{4}),
    lget(int64_t{9}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    else_(),
    lget(int64_t{4}),
    i32(int64_t{13}),
    op(int64_t{70}),
    if_(int64_t{64}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{107}),
    xa_r5w_vld32z(int64_t{0}),
    lset(int64_t{11}),
    lget(int64_t{7}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{11}),
    xa_obj_wasm_simd(int64_t{137}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{4}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{142}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{141}),
    ltee(int64_t{12}),
    lget(int64_t{6}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{145}),
    ltee(int64_t{13}),
    lget(int64_t{13}),
    i32(int64_t{15}),
    xa_obj_wasm_simd(int64_t{141}),
    xa_obj_wasm_simd(int64_t{142}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{140}),
    lget(int64_t{12}),
    xa_obj_wasm_simd(int64_t{142}),
    lset(int64_t{14}),
    lget(int64_t{5}),
    lget(int64_t{14}),
    lget(int64_t{14}),
    xa_obj_wasm_simd(int64_t{102}),
    lget(int64_t{5}),
    xa_r5w_vld32z(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    ltee(int64_t{11}),
    xa_r5w_vst_lane(int64_t{90}, int64_t{0}, int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{4}),
    xa_r5w_add32(int64_t{6}, int64_t{4}),
    lget(int64_t{9}),
    i32(int64_t{1}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    end(),
    end(),
    end(),
    end(),
    end()
  );
}

/// Emit SIMD128 `rt_r5_vp8l_xform_hw(opm, dp, pp, px) -> done`.
/// Accelerates op 0, parallel ops 2/3/4/8/9 (4px/iter), and serial ops 5/6/10/12/13.
// local
[[nodiscard]] AlVal xa_r5w_vp8l_xform_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r5w_wrap(int64_t{0}, int64_t{4}),
    xa_r5w_wrap(int64_t{1}, int64_t{5}),
    xa_r5w_wrap(int64_t{2}, int64_t{6}),
    xa_r5w_wrap(int64_t{3}, int64_t{7}),
    lget(int64_t{4}),
    i32(int64_t{255}),
    op(int64_t{113}),
    lset(int64_t{4}),
    i32(int64_t{0}),
    lset(int64_t{8}),
    lget(int64_t{4}),
    op(int64_t{69}),
    if_(int64_t{64}),
    lget(int64_t{7}),
    i32(int64_t{4}),
    op(int64_t{79}),
    if_(int64_t{64}),
    xa_r5w_vconst(
      sexp(
        int64_t{1},
        int64_t{255},
        int64_t{1},
        int64_t{255},
        int64_t{5},
        int64_t{255},
        int64_t{5},
        int64_t{255},
        int64_t{9},
        int64_t{255},
        int64_t{9},
        int64_t{255},
        int64_t{13},
        int64_t{255},
        int64_t{13},
        int64_t{255}
      )
    ),
    lset(int64_t{10}),
    lget(int64_t{7}),
    i32(int64_t{-4}),
    op(int64_t{113}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{5}),
    xa_r5w_vld(int64_t{0}),
    ltee(int64_t{11}),
    lget(int64_t{11}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{14}),
    xa_obj_wasm_simd(int64_t{110}),
    xa_r5w_vst(int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{16}),
    lget(int64_t{9}),
    i32(int64_t{4}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    end(),
    else_(),
    lget(int64_t{4}),
    i32(int64_t{2}),
    op(int64_t{70}),
    lget(int64_t{4}),
    i32(int64_t{3}),
    op(int64_t{70}),
    op(int64_t{114}),
    lget(int64_t{4}),
    i32(int64_t{4}),
    op(int64_t{70}),
    op(int64_t{114}),
    if_(int64_t{64}),
    lget(int64_t{7}),
    i32(int64_t{4}),
    op(int64_t{79}),
    if_(int64_t{64}),
    lget(int64_t{4}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r5w_add32(int64_t{6}, int64_t{4}),
    else_(),
    lget(int64_t{4}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r5w_add32(int64_t{6}, int64_t{8}),
    end(),
    end(),
    lget(int64_t{7}),
    i32(int64_t{-4}),
    op(int64_t{113}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{5}),
    xa_r5w_vld(int64_t{0}),
    lget(int64_t{6}),
    xa_r5w_vld(int64_t{0}),
    xa_obj_wasm_simd(int64_t{110}),
    xa_r5w_vst(int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{16}),
    xa_r5w_add32(int64_t{6}, int64_t{16}),
    lget(int64_t{9}),
    i32(int64_t{4}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    end(),
    else_(),
    lget(int64_t{4}),
    i32(int64_t{8}),
    op(int64_t{70}),
    lget(int64_t{4}),
    i32(int64_t{9}),
    op(int64_t{70}),
    op(int64_t{114}),
    if_(int64_t{64}),
    lget(int64_t{7}),
    i32(int64_t{4}),
    op(int64_t{79}),
    if_(int64_t{64}),
    lget(int64_t{4}),
    i32(int64_t{9}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r5w_add32(int64_t{6}, int64_t{4}),
    end(),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{10}),
    lget(int64_t{7}),
    i32(int64_t{-4}),
    op(int64_t{113}),
    ltee(int64_t{8}),
    lset(int64_t{9}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{6}),
    xa_r5w_vld(int64_t{0}),
    lset(int64_t{11}),
    lget(int64_t{6}),
    xa_r5w_vld(int64_t{4}),
    lset(int64_t{12}),
    lget(int64_t{5}),
    lget(int64_t{5}),
    xa_r5w_vld(int64_t{0}),
    lget(int64_t{11}),
    lget(int64_t{12}),
    xa_obj_wasm_simd(int64_t{123}),
    lget(int64_t{11}),
    lget(int64_t{12}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{78}),
    xa_obj_wasm_simd(int64_t{113}),
    xa_obj_wasm_simd(int64_t{110}),
    xa_r5w_vst(int64_t{0}),
    xa_r5w_add32(int64_t{5}, int64_t{16}),
    xa_r5w_add32(int64_t{6}, int64_t{16}),
    lget(int64_t{9}),
    i32(int64_t{4}),
    op(int64_t{107}),
    ltee(int64_t{9}),
    i32(int64_t{0}),
    op(int64_t{74}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    end(),
    else_(),
    xa_r5w_vp8l_ext(),
    end(),
    end(),
    end(),
    lget(int64_t{8}),
    op(int64_t{173})
  );
  return al_list(
    "rt_r5_vp8l_xform_hw",
    xa_r5w_rep(int64_t{4}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r5w_rep(int64_t{6}, int64_t{127}, xa_r5w_rep(int64_t{5}, int64_t{123}, nullptr)),
    body
  );
}

/// Pack two signed 16-bit constants into one 32-bit word for i32x4.splat.
// local
[[nodiscard]] AlVal xa_r5w_p16(auto a, auto b) {
  return (al_mod((a + int64_t{65536}), int64_t{65536}) + (al_mod((b + int64_t{65536}), int64_t{65536}) * int64_t{65536}));
}

/// Emit 8x8 i16 in-register transpose on v128 locals [base..base+7] using scratch [tmp..tmp+7].
// local
[[nodiscard]] AlVal xa_r5w_tr8x8_i16(auto base, auto tmp, auto acc) {
  const auto lo16 = sexp(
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
  const auto hi16 = sexp(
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
  const auto lo32 = sexp(
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{16},
    int64_t{17},
    int64_t{18},
    int64_t{19},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7},
    int64_t{20},
    int64_t{21},
    int64_t{22},
    int64_t{23}
  );
  const auto hi32 = sexp(
    int64_t{8},
    int64_t{9},
    int64_t{10},
    int64_t{11},
    int64_t{24},
    int64_t{25},
    int64_t{26},
    int64_t{27},
    int64_t{12},
    int64_t{13},
    int64_t{14},
    int64_t{15},
    int64_t{28},
    int64_t{29},
    int64_t{30},
    int64_t{31}
  );
  const auto lo64 = sexp(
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
  const auto hi64 = sexp(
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
  const auto r0 = base;
  const auto r1 = (base + int64_t{1});
  const auto r2 = (base + int64_t{2});
  const auto r3 = (base + int64_t{3});
  const auto r4 = (base + int64_t{4});
  const auto r5 = (base + int64_t{5});
  const auto r6 = (base + int64_t{6});
  const auto r7 = (base + int64_t{7});
  const auto t0 = tmp;
  const auto t1 = (tmp + int64_t{1});
  const auto t2 = (tmp + int64_t{2});
  const auto t3 = (tmp + int64_t{3});
  const auto t4 = (tmp + int64_t{4});
  const auto t5 = (tmp + int64_t{5});
  const auto t6 = (tmp + int64_t{6});
  const auto t7 = (tmp + int64_t{7});
  return xa_be_wasm_asm(
    acc,
    lget(r0),
    lget(r1),
    xa_r5w_shuf(lo16),
    lset(t0),
    lget(r0),
    lget(r1),
    xa_r5w_shuf(hi16),
    lset(t1),
    lget(r2),
    lget(r3),
    xa_r5w_shuf(lo16),
    lset(t2),
    lget(r2),
    lget(r3),
    xa_r5w_shuf(hi16),
    lset(t3),
    lget(r4),
    lget(r5),
    xa_r5w_shuf(lo16),
    lset(t4),
    lget(r4),
    lget(r5),
    xa_r5w_shuf(hi16),
    lset(t5),
    lget(r6),
    lget(r7),
    xa_r5w_shuf(lo16),
    lset(t6),
    lget(r6),
    lget(r7),
    xa_r5w_shuf(hi16),
    lset(t7),
    lget(t0),
    lget(t2),
    xa_r5w_shuf(lo32),
    lset(r0),
    lget(t0),
    lget(t2),
    xa_r5w_shuf(hi32),
    lset(r1),
    lget(t1),
    lget(t3),
    xa_r5w_shuf(lo32),
    lset(r2),
    lget(t1),
    lget(t3),
    xa_r5w_shuf(hi32),
    lset(r3),
    lget(t4),
    lget(t6),
    xa_r5w_shuf(lo32),
    lset(r4),
    lget(t4),
    lget(t6),
    xa_r5w_shuf(hi32),
    lset(r5),
    lget(t5),
    lget(t7),
    xa_r5w_shuf(lo32),
    lset(r6),
    lget(t5),
    lget(t7),
    xa_r5w_shuf(hi32),
    lset(r7),
    lget(r0),
    lget(r4),
    xa_r5w_shuf(lo64),
    lset(t0),
    lget(r0),
    lget(r4),
    xa_r5w_shuf(hi64),
    lset(t1),
    lget(r1),
    lget(r5),
    xa_r5w_shuf(lo64),
    lset(t2),
    lget(r1),
    lget(r5),
    xa_r5w_shuf(hi64),
    lset(t3),
    lget(r2),
    lget(r6),
    xa_r5w_shuf(lo64),
    lset(t4),
    lget(r2),
    lget(r6),
    xa_r5w_shuf(hi64),
    lset(t5),
    lget(r3),
    lget(r7),
    xa_r5w_shuf(lo64),
    lset(t6),
    lget(r3),
    lget(r7),
    xa_r5w_shuf(hi64),
    lset(t7),
    lget(t0),
    lset(r0),
    lget(t1),
    lset(r1),
    lget(t2),
    lset(r2),
    lget(t3),
    lset(r3),
    lget(t4),
    lset(r4),
    lget(t5),
    lset(r5),
    lget(t6),
    lset(r6),
    lget(t7),
    lset(r7)
  );
}

/// Push i32x4.dot_i16x8_s(pA, splat(cA)) + i32x4.dot_i16x8_s(pB, splat(cB)) onto Wasm stack.
// local
[[nodiscard]] AlVal xa_r5w_dot4(auto pa, auto ca, auto pb, auto cb, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(pa),
    i32(ca),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{186}),
    lget(pb),
    i32(cb),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{186}),
    xa_obj_wasm_simd(int64_t{174})
  );
}

/// Store one IDCT 4-col half output lane k: hi-p=nil stores to t_k (18+k), hi-p=t narrows (t_k, hi_k) to r_k (10+k).
// local
[[nodiscard]] AlVal xa_r5w_idct_st(auto hi_p, auto shift, auto k, auto tloc, auto op_sign, auto sloc, auto a) {
  if (al_truthy(hi_p)) {
    return xa_be_wasm_asm(
      a,
      lget((int64_t{18} + k)),
      lget(tloc),
      lget(sloc),
      xa_obj_wasm_simd(op_sign),
      i32(shift),
      xa_obj_wasm_simd(int64_t{172}),
      xa_obj_wasm_simd(int64_t{133}),
      lset((int64_t{10} + k))
    );
  } else {
    return xa_be_wasm_asm(
      a,
      lget(tloc),
      lget(sloc),
      xa_obj_wasm_simd(op_sign),
      i32(shift),
      xa_obj_wasm_simd(int64_t{172}),
      lset((int64_t{18} + k))
    );
  }
}

/// Emit one 4-col IDCT half (hi-p=nil stores 8 i32x4 into t0..t7; hi-p=t narrows (t_k, hi_k) into r0..r7).
/// Locals: r0..r7 at base (10..17), t0..t7 at tmp (18..25), e0..e7 at 26..33, p0..p3 at 34..37.
// local
[[nodiscard]] AlVal xa_r5w_idct_half(auto hi_p, auto bias, auto shift, auto acc) {
  const auto shf = [&]() -> AlVal {
    if (al_truthy(hi_p)) {
      return sexp(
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
    } else {
      return sexp(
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
    }
  }();
  const auto a0 = xa_be_wasm_asm(
    acc,
    lget(int64_t{10}),
    lget(int64_t{14}),
    xa_r5w_shuf(shf),
    lset(int64_t{34}),
    lget(int64_t{12}),
    lget(int64_t{16}),
    xa_r5w_shuf(shf),
    lset(int64_t{35}),
    lget(int64_t{17}),
    lget(int64_t{15}),
    xa_r5w_shuf(shf),
    lset(int64_t{36}),
    lget(int64_t{13}),
    lget(int64_t{11}),
    xa_r5w_shuf(shf),
    lset(int64_t{37}),
    lget(int64_t{34}),
    i32(xa_r5w_p16(int64_t{8192}, int64_t{8192})),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{186}),
    lset(int64_t{30}),
    lget(int64_t{34}),
    i32(xa_r5w_p16(int64_t{8192}, int64_t{-8192})),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{186}),
    lset(int64_t{31}),
    lget(int64_t{35}),
    i32(xa_r5w_p16(int64_t{4433}, int64_t{-10704})),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{186}),
    lset(int64_t{32}),
    lget(int64_t{35}),
    i32(xa_r5w_p16(int64_t{10703}, int64_t{4433})),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{186}),
    lset(int64_t{33}),
    lget(int64_t{30}),
    lget(int64_t{33}),
    xa_obj_wasm_simd(int64_t{174}),
    i32(bias),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{174}),
    lset(int64_t{26}),
    lget(int64_t{30}),
    lget(int64_t{33}),
    xa_obj_wasm_simd(int64_t{177}),
    i32(bias),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{174}),
    lset(int64_t{27}),
    lget(int64_t{31}),
    lget(int64_t{32}),
    xa_obj_wasm_simd(int64_t{174}),
    i32(bias),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{174}),
    lset(int64_t{28}),
    lget(int64_t{31}),
    lget(int64_t{32}),
    xa_obj_wasm_simd(int64_t{177}),
    i32(bias),
    xa_obj_wasm_simd(int64_t{17}),
    xa_obj_wasm_simd(int64_t{174}),
    lset(int64_t{29}),
    xa_r5w_dot4(
      int64_t{36},
      xa_r5w_p16(int64_t{-11363}, int64_t{9633}),
      int64_t{37},
      xa_r5w_p16(int64_t{-6436}, int64_t{2260})
    ),
    lset(int64_t{30}),
    xa_r5w_dot4(
      int64_t{36},
      xa_r5w_p16(int64_t{9633}, int64_t{2261}),
      int64_t{37},
      xa_r5w_p16(int64_t{-11362}, int64_t{6437})
    ),
    lset(int64_t{31}),
    xa_r5w_dot4(
      int64_t{36},
      xa_r5w_p16(int64_t{-6436}, int64_t{-11362}),
      int64_t{37},
      xa_r5w_p16(int64_t{-2259}, int64_t{9633})
    ),
    lset(int64_t{32}),
    xa_r5w_dot4(
      int64_t{36},
      xa_r5w_p16(int64_t{2260}, int64_t{6437}),
      int64_t{37},
      xa_r5w_p16(int64_t{9633}, int64_t{11363})
    ),
    lset(int64_t{33})
  );
  return xa_r5w_idct_st(
    hi_p,
    shift,
    int64_t{7},
    int64_t{26},
    int64_t{177},
    int64_t{33},
    xa_r5w_idct_st(
      hi_p,
      shift,
      int64_t{6},
      int64_t{28},
      int64_t{177},
      int64_t{32},
      xa_r5w_idct_st(
        hi_p,
        shift,
        int64_t{5},
        int64_t{29},
        int64_t{177},
        int64_t{31},
        xa_r5w_idct_st(
          hi_p,
          shift,
          int64_t{4},
          int64_t{27},
          int64_t{177},
          int64_t{30},
          xa_r5w_idct_st(
            hi_p,
            shift,
            int64_t{3},
            int64_t{27},
            int64_t{174},
            int64_t{30},
            xa_r5w_idct_st(
              hi_p,
              shift,
              int64_t{2},
              int64_t{29},
              int64_t{174},
              int64_t{31},
              xa_r5w_idct_st(
                hi_p,
                shift,
                int64_t{1},
                int64_t{28},
                int64_t{174},
                int64_t{32},
                xa_r5w_idct_st(hi_p, shift, int64_t{0}, int64_t{26}, int64_t{174}, int64_t{33}, a0)
              )
            )
          )
        )
      )
    )
  );
}

/// Load 8 i64 coefficients of row `r` from `[cp + r*64]`, OR (cv+1024) into local 8, pack 8 i16s into local (10+r).
// local
[[nodiscard]] AlVal xa_r5w_idct_ld_row(auto r, auto c, auto acc) {
  if (c >= int64_t{8}) {
    return acc;
  } else {
    return xa_r5w_idct_ld_row(
      r,
      al_fx_add(c, int64_t{1}),
      xa_be_wasm_asm(
        acc,
        lget(int64_t{6}),
        mem(
          int64_t{41},
          int64_t{3},
          al_fx_mul(al_fx_add(al_fx_mul(r, int64_t{8}), c), int64_t{8})
        ),
        ltee(int64_t{9}),
        i64(int64_t{1024}),
        op(int64_t{124}),
        lget(int64_t{8}),
        op(int64_t{132}),
        lset(int64_t{8}),
        lget(int64_t{9}),
        op(int64_t{167}),
        xa_obj_wasm_simd_bytes(int64_t{26}, al_list(c))
      )
    );
  }
}

/// Load all 8 rows of i64 coefficients into v128 locals 10..17 with single-pass [-1024, 1023] range accumulator.
// local
[[nodiscard]] AlVal xa_r5w_idct_ld_all(auto r, auto acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    return xa_r5w_idct_ld_all(
      al_fx_add(r, int64_t{1}),
      xa_be_wasm_asm(
        xa_r5w_idct_ld_row(
          r,
          int64_t{0},
          xa_be_wasm_asm(acc, i32(int64_t{0}), xa_obj_wasm_simd(int64_t{17}))
        ),
        lset((int64_t{10} + r))
      )
    );
  }
}

/// Store 8 rows of 8 clamped u8 pixels from v128 locals 10..17 into [dp + r * stride_b].
// local
[[nodiscard]] AlVal xa_r5w_idct_st_all(auto r, auto acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    return xa_r5w_idct_st_all(
      al_fx_add(r, int64_t{1}),
      xa_be_wasm_asm(
        acc,
        lget(int64_t{4}),
        lget((int64_t{10} + r)),
        i32(int64_t{128}),
        xa_obj_wasm_simd(int64_t{16}),
        xa_obj_wasm_simd(int64_t{142}),
        ltee(int64_t{18}),
        lget(int64_t{18}),
        xa_obj_wasm_simd(int64_t{102}),
        xa_r5w_vst_lane(int64_t{91}, int64_t{0}, int64_t{0}),
        lget(int64_t{4}),
        lget(int64_t{5}),
        op(int64_t{106}),
        lset(int64_t{4})
      )
    );
  }
}

/// Emit SIMD128 `rt_r5_idct8x8_hw(dp, stride4, cp, mode) -> 1` (returns 0 if any |c| > 1023).
// local
[[nodiscard]] AlVal xa_r5w_idct8x8_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r5w_wrap(int64_t{0}, int64_t{4}),
    xa_r5w_wrap(int64_t{1}, int64_t{5}),
    xa_r5w_wrap(int64_t{2}, int64_t{6}),
    lget(int64_t{5}),
    i32(int64_t{2}),
    op(int64_t{116}),
    lset(int64_t{5}),
    i64(int64_t{0}),
    lset(int64_t{8}),
    xa_r5w_idct_ld_all(int64_t{0}),
    lget(int64_t{8}),
    i64(int64_t{-2048}),
    op(int64_t{131}),
    op(int64_t{80}),
    if_(int64_t{126}),
    xa_r5w_idct_half(nullptr, int64_t{1024}, int64_t{11}),
    xa_r5w_idct_half(true, int64_t{1024}, int64_t{11}),
    xa_r5w_tr8x8_i16(int64_t{10}, int64_t{18}),
    xa_r5w_idct_half(nullptr, int64_t{131072}, int64_t{18}),
    xa_r5w_idct_half(true, int64_t{131072}, int64_t{18}),
    xa_r5w_tr8x8_i16(int64_t{10}, int64_t{18}),
    xa_r5w_idct_st_all(int64_t{0}),
    i64(int64_t{1}),
    else_(),
    i64(int64_t{0}),
    end()
  );
  return al_list(
    "rt_r5_idct8x8_hw",
    xa_r5w_rep(int64_t{4}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r5w_rep(
      int64_t{4},
      int64_t{127},
      xa_r5w_rep(int64_t{2}, int64_t{126}, xa_r5w_rep(int64_t{28}, int64_t{123}, nullptr))
    ),
    body
  );
}

/// Store one FDCT 4-col half output lane k: hi-p=nil stores to t_k (26+k), hi-p=t narrows (t_k, hi_k) to r_k (18+k).
// local
[[nodiscard]] AlVal xa_r5w_fdct_st(auto hi_p, auto k, auto a) {
  if (al_truthy(hi_p)) {
    return xa_be_wasm_asm(
      a,
      lset(int64_t{42}),
      lget((int64_t{26} + k)),
      lget(int64_t{42}),
      xa_obj_wasm_simd(int64_t{133}),
      lset((int64_t{18} + k))
    );
  } else {
    return xa_be_wasm_asm(a, lset((int64_t{26} + k)));
  }
}

/// Emit one 4-col FDCT half on v128 locals 18..25 (hi-p=nil -> t0..t7 at 26..33; hi-p=t -> narrow into 18..25).
/// Scratch: b0..b3 at 34..37 (t10,t13,t11,t12 / t4..t7), p0..p3 at 38..41.
// local
[[nodiscard]] AlVal xa_r5w_fdct_half(auto hi_p, auto p2, auto acc) {
  const auto shf = [&]() -> AlVal {
    if (al_truthy(hi_p)) {
      return sexp(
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
    } else {
      return sexp(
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
    }
  }();
  const auto bias = (al_truthy(p2) ? int64_t{16384} : int64_t{1024});
  const auto sh = (al_truthy(p2) ? int64_t{15} : int64_t{11});
  const auto a0 = xa_be_wasm_asm(
    acc,
    lget(int64_t{18}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{142}),
    lset(int64_t{34}),
    lget(int64_t{19}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{142}),
    lset(int64_t{35}),
    lget(int64_t{20}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{142}),
    lset(int64_t{36}),
    lget(int64_t{21}),
    lget(int64_t{22}),
    xa_obj_wasm_simd(int64_t{142}),
    lset(int64_t{37}),
    lget(int64_t{18}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{145}),
    lset(int64_t{38}),
    lget(int64_t{19}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{145}),
    lset(int64_t{39}),
    lget(int64_t{20}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{145}),
    lset(int64_t{40}),
    lget(int64_t{21}),
    lget(int64_t{22}),
    xa_obj_wasm_simd(int64_t{145}),
    lset(int64_t{41}),
    lget(int64_t{41}),
    lget(int64_t{40}),
    xa_r5w_shuf(shf),
    lset(int64_t{42}),
    lget(int64_t{39}),
    lget(int64_t{38}),
    xa_r5w_shuf(shf),
    lset(int64_t{39}),
    lget(int64_t{42}),
    lset(int64_t{38}),
    lget(int64_t{34}),
    lget(int64_t{37}),
    xa_obj_wasm_simd(int64_t{142}),
    lget(int64_t{35}),
    lget(int64_t{36}),
    xa_obj_wasm_simd(int64_t{142}),
    xa_r5w_shuf(shf),
    lset(int64_t{40}),
    lget(int64_t{35}),
    lget(int64_t{36}),
    xa_obj_wasm_simd(int64_t{145}),
    lget(int64_t{34}),
    lget(int64_t{37}),
    xa_obj_wasm_simd(int64_t{145}),
    xa_r5w_shuf(shf),
    lset(int64_t{41})
  );
  const auto a1 = xa_r5w_fdct_st(
    hi_p,
    int64_t{0},
    [&]() -> AlVal {
      if (al_truthy(p2)) {
        return xa_be_wasm_asm(
          a0,
          lget(int64_t{40}),
          i32(xa_r5w_p16(int64_t{1}, int64_t{1})),
          xa_obj_wasm_simd(int64_t{17}),
          xa_obj_wasm_simd(int64_t{186}),
          i32(int64_t{2}),
          xa_obj_wasm_simd(int64_t{17}),
          xa_obj_wasm_simd(int64_t{174}),
          i32(int64_t{2}),
          xa_obj_wasm_simd(int64_t{172})
        );
      } else {
        return xa_be_wasm_asm(
          a0,
          lget(int64_t{40}),
          i32(xa_r5w_p16(int64_t{1}, int64_t{1})),
          xa_obj_wasm_simd(int64_t{17}),
          xa_obj_wasm_simd(int64_t{186}),
          i32(int64_t{2}),
          xa_obj_wasm_simd(int64_t{171})
        );
      }
    }()
  );
  const auto a2 = xa_r5w_fdct_st(
    hi_p,
    int64_t{4},
    [&]() -> AlVal {
      if (al_truthy(p2)) {
        return xa_be_wasm_asm(
          a1,
          lget(int64_t{40}),
          i32(xa_r5w_p16(int64_t{1}, int64_t{-1})),
          xa_obj_wasm_simd(int64_t{17}),
          xa_obj_wasm_simd(int64_t{186}),
          i32(int64_t{2}),
          xa_obj_wasm_simd(int64_t{17}),
          xa_obj_wasm_simd(int64_t{174}),
          i32(int64_t{2}),
          xa_obj_wasm_simd(int64_t{172})
        );
      } else {
        return xa_be_wasm_asm(
          a1,
          lget(int64_t{40}),
          i32(xa_r5w_p16(int64_t{1}, int64_t{-1})),
          xa_obj_wasm_simd(int64_t{17}),
          xa_obj_wasm_simd(int64_t{186}),
          i32(int64_t{2}),
          xa_obj_wasm_simd(int64_t{171})
        );
      }
    }()
  );
  const auto a3 = xa_r5w_fdct_st(
    hi_p,
    int64_t{2},
    xa_be_wasm_asm(
      a2,
      lget(int64_t{41}),
      i32(xa_r5w_p16(int64_t{4433}, int64_t{10703})),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{186}),
      i32(bias),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{174}),
      i32(sh),
      xa_obj_wasm_simd(int64_t{172})
    )
  );
  const auto a4 = xa_r5w_fdct_st(
    hi_p,
    int64_t{6},
    xa_be_wasm_asm(
      a3,
      lget(int64_t{41}),
      i32(xa_r5w_p16(int64_t{-10704}, int64_t{4433})),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{186}),
      i32(bias),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{174}),
      i32(sh),
      xa_obj_wasm_simd(int64_t{172})
    )
  );
  const auto a5 = xa_r5w_fdct_st(
    hi_p,
    int64_t{7},
    xa_be_wasm_asm(
      a4,
      xa_r5w_dot4(
        int64_t{38},
        xa_r5w_p16(int64_t{-11363}, int64_t{9633}),
        int64_t{39},
        xa_r5w_p16(int64_t{-6436}, int64_t{2260})
      ),
      i32(bias),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{174}),
      i32(sh),
      xa_obj_wasm_simd(int64_t{172})
    )
  );
  const auto a6 = xa_r5w_fdct_st(
    hi_p,
    int64_t{5},
    xa_be_wasm_asm(
      a5,
      xa_r5w_dot4(
        int64_t{38},
        xa_r5w_p16(int64_t{9633}, int64_t{2261}),
        int64_t{39},
        xa_r5w_p16(int64_t{-11362}, int64_t{6437})
      ),
      i32(bias),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{174}),
      i32(sh),
      xa_obj_wasm_simd(int64_t{172})
    )
  );
  const auto a7 = xa_r5w_fdct_st(
    hi_p,
    int64_t{3},
    xa_be_wasm_asm(
      a6,
      xa_r5w_dot4(
        int64_t{38},
        xa_r5w_p16(int64_t{-6436}, int64_t{-11362}),
        int64_t{39},
        xa_r5w_p16(int64_t{-2259}, int64_t{9633})
      ),
      i32(bias),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{174}),
      i32(sh),
      xa_obj_wasm_simd(int64_t{172})
    )
  );
  return xa_r5w_fdct_st(
    hi_p,
    int64_t{1},
    xa_be_wasm_asm(
      a7,
      xa_r5w_dot4(
        int64_t{38},
        xa_r5w_p16(int64_t{2260}, int64_t{6437}),
        int64_t{39},
        xa_r5w_p16(int64_t{9633}, int64_t{11363})
      ),
      i32(bias),
      xa_obj_wasm_simd(int64_t{17}),
      xa_obj_wasm_simd(int64_t{174}),
      i32(sh),
      xa_obj_wasm_simd(int64_t{172})
    )
  );
}

/// Load 8 rows of 8 u8s - 128 from [sp + r*stride] into v128 locals 18..25.
// local
[[nodiscard]] AlVal xa_r5w_fdct_ld_all(auto r, auto acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    return xa_r5w_fdct_ld_all(
      al_fx_add(r, int64_t{1}),
      xa_be_wasm_asm(
        acc,
        lget(int64_t{8}),
        xa_r5w_vld64z(int64_t{0}),
        xa_obj_wasm_simd(int64_t{137}),
        i32(int64_t{128}),
        xa_obj_wasm_simd(int64_t{16}),
        xa_obj_wasm_simd(int64_t{145}),
        lset((int64_t{18} + r)),
        lget(int64_t{8}),
        lget(int64_t{9}),
        op(int64_t{106}),
        lset(int64_t{8})
      )
    );
  }
}

/// Quantize + zigzag scatter 8 lanes (c=0..7) of current row `v42` at row index `local 12`.
/// Uses divide-free 24-bit reciprocal table at `local 11` (`rtab`); updates `local 13` (`lnz`).
// local
[[nodiscard]] AlVal xa_r5w_fdct_quant_cols(auto c, auto acc) {
  if (c >= int64_t{8}) {
    return acc;
  } else {
    return xa_r5w_fdct_quant_cols(
      al_fx_add(c, int64_t{1}),
      xa_be_wasm_asm(
        acc,
        lget(int64_t{42}),
        xa_obj_wasm_simd_bytes(int64_t{24}, al_list(c)),
        ltee(int64_t{14}),
        i32(int64_t{31}),
        op(int64_t{117}),
        ltee(int64_t{16}),
        lget(int64_t{14}),
        op(int64_t{115}),
        lget(int64_t{16}),
        op(int64_t{107}),
        lset(int64_t{14}),
        lget(int64_t{10}),
        lget(int64_t{12}),
        i32(int64_t{3}),
        op(int64_t{116}),
        i32(c),
        op(int64_t{106}),
        i32(int64_t{3}),
        op(int64_t{116}),
        op(int64_t{106}),
        mem(int64_t{40}, int64_t{2}, int64_t{0}),
        lset(int64_t{15}),
        lget(int64_t{14}),
        lget(int64_t{15}),
        i32(int64_t{2}),
        op(int64_t{116}),
        op(int64_t{106}),
        i32(int64_t{3}),
        op(int64_t{118}),
        op(int64_t{173}),
        lget(int64_t{11}),
        lget(int64_t{15}),
        i32(int64_t{2}),
        op(int64_t{116}),
        op(int64_t{106}),
        mem(int64_t{53}, int64_t{2}, int64_t{0}),
        op(int64_t{126}),
        i64(int64_t{24}),
        op(int64_t{136}),
        lset(int64_t{17}),
        lget(int64_t{16}),
        if_(int64_t{64}),
        i64(int64_t{0}),
        lget(int64_t{17}),
        op(int64_t{125}),
        lset(int64_t{17}),
        end(),
        lget(int64_t{12}),
        i32(c),
        op(int64_t{106}),
        ltee(int64_t{15}),
        i32(int64_t{7}),
        op(int64_t{76}),
        if_(int64_t{127}),
        lget(int64_t{15}),
        lget(int64_t{15}),
        i32(int64_t{1}),
        op(int64_t{106}),
        op(int64_t{108}),
        i32(int64_t{1}),
        op(int64_t{118}),
        lget(int64_t{15}),
        i32(int64_t{1}),
        op(int64_t{113}),
        if_(int64_t{127}),
        lget(int64_t{12}),
        else_(),
        i32(c),
        end(),
        op(int64_t{106}),
        else_(),
        i32(int64_t{14}),
        lget(int64_t{15}),
        op(int64_t{107}),
        lset(int64_t{14}),
        i32(int64_t{64}),
        lget(int64_t{14}),
        i32(int64_t{1}),
        op(int64_t{106}),
        lget(int64_t{14}),
        i32(int64_t{2}),
        op(int64_t{106}),
        op(int64_t{108}),
        i32(int64_t{1}),
        op(int64_t{118}),
        op(int64_t{107}),
        lget(int64_t{15}),
        i32(int64_t{1}),
        op(int64_t{113}),
        if_(int64_t{127}),
        lget(int64_t{12}),
        else_(),
        i32(c),
        end(),
        lget(int64_t{15}),
        i32(int64_t{7}),
        op(int64_t{107}),
        op(int64_t{107}),
        op(int64_t{106}),
        end(),
        lset(int64_t{14}),
        lget(int64_t{7}),
        lget(int64_t{14}),
        i32(int64_t{3}),
        op(int64_t{116}),
        op(int64_t{106}),
        lget(int64_t{17}),
        mem(int64_t{55}, int64_t{3}, int64_t{0}),
        lget(int64_t{17}),
        i64(int64_t{0}),
        op(int64_t{82}),
        lget(int64_t{14}),
        lget(int64_t{13}),
        op(int64_t{74}),
        op(int64_t{113}),
        if_(int64_t{64}),
        lget(int64_t{14}),
        lset(int64_t{13}),
        end()
      )
    );
  }
}

/// Emit SIMD128 `rt_r5_fdct8x8_hw(wsp, coff, sp, stride, qp, rtab) -> 1`.
// local
[[nodiscard]] AlVal xa_r5w_fdct8x8_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r5w_wrap(int64_t{0}, int64_t{6}),
    xa_r5w_wrap(int64_t{1}, int64_t{7}),
    xa_r5w_wrap(int64_t{2}, int64_t{8}),
    xa_r5w_wrap(int64_t{3}, int64_t{9}),
    xa_r5w_wrap(int64_t{4}, int64_t{10}),
    xa_r5w_wrap(int64_t{5}, int64_t{11}),
    lget(int64_t{6}),
    lget(int64_t{7}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    lset(int64_t{7}),
    xa_r5w_fdct_ld_all(int64_t{0}),
    xa_r5w_tr8x8_i16(int64_t{18}, int64_t{26}),
    xa_r5w_fdct_half(nullptr, nullptr),
    xa_r5w_fdct_half(true, nullptr),
    xa_r5w_tr8x8_i16(int64_t{18}, int64_t{26}),
    xa_r5w_fdct_half(nullptr, true),
    xa_r5w_fdct_half(true, true),
    i32(int64_t{0}),
    lset(int64_t{12}),
    i32(int64_t{0}),
    lset(int64_t{13}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{12}),
    op(int64_t{69}),
    if_(int64_t{123}),
    lget(int64_t{18}),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{1}),
    op(int64_t{70}),
    if_(int64_t{123}),
    lget(int64_t{19}),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{2}),
    op(int64_t{70}),
    if_(int64_t{123}),
    lget(int64_t{20}),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{3}),
    op(int64_t{70}),
    if_(int64_t{123}),
    lget(int64_t{21}),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{4}),
    op(int64_t{70}),
    if_(int64_t{123}),
    lget(int64_t{22}),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{5}),
    op(int64_t{70}),
    if_(int64_t{123}),
    lget(int64_t{23}),
    else_(),
    lget(int64_t{12}),
    i32(int64_t{6}),
    op(int64_t{70}),
    if_(int64_t{123}),
    lget(int64_t{24}),
    else_(),
    lget(int64_t{25}),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    lset(int64_t{42}),
    xa_r5w_fdct_quant_cols(int64_t{0}),
    lget(int64_t{12}),
    i32(int64_t{1}),
    op(int64_t{106}),
    ltee(int64_t{12}),
    i32(int64_t{8}),
    op(int64_t{72}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    lget(int64_t{6}),
    lget(int64_t{13}),
    op(int64_t{173}),
    mem(int64_t{55}, int64_t{3}, int64_t{0}),
    i64(int64_t{1})
  );
  return al_list(
    "rt_r5_fdct8x8_hw",
    xa_r5w_rep(int64_t{6}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r5w_rep(
      int64_t{11},
      int64_t{127},
      xa_r5w_rep(int64_t{1}, int64_t{126}, xa_r5w_rep(int64_t{25}, int64_t{123}, nullptr))
    ),
    body
  );
}

/// Push unsigned byte |a - b| of two v128 locals onto Wasm stack.
// local
[[nodiscard]] AlVal xa_r5w_lpf_adiff(auto a, auto b, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(a),
    lget(b),
    xa_obj_wasm_simd(int64_t{115}),
    lget(b),
    lget(a),
    xa_obj_wasm_simd(int64_t{115}),
    xa_obj_wasm_simd(int64_t{80})
  );
}

/// Apply signed saturating delta dloc to u8 v128 local rloc via XOR 0x80 (local 29): add-p -> add_sat_s else sub_sat_s.
// local
[[nodiscard]] AlVal xa_r5w_lpf_apply(auto rloc, auto dloc, auto add_p, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(rloc),
    lget(int64_t{29}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(dloc),
    xa_obj_wasm_simd((al_truthy(add_p) ? int64_t{111} : int64_t{114})),
    lget(int64_t{29}),
    xa_obj_wasm_simd(int64_t{81}),
    lset(rloc)
  );
}

/// Compute MB delta (a_nh_lo/hi in 30/31, 63 in 32) * fac + 63 >> 7 -> narrow_s into local 27.
// local
[[nodiscard]] AlVal xa_r5w_lpf_mb_delta(auto fac, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{30}),
    i32(fac),
    xa_obj_wasm_simd(int64_t{16}),
    xa_obj_wasm_simd(int64_t{149}),
    lget(int64_t{32}),
    xa_obj_wasm_simd(int64_t{142}),
    i32(int64_t{7}),
    xa_obj_wasm_simd(int64_t{140}),
    lget(int64_t{31}),
    i32(fac),
    xa_obj_wasm_simd(int64_t{16}),
    xa_obj_wasm_simd(int64_t{149}),
    lget(int64_t{32}),
    xa_obj_wasm_simd(int64_t{142}),
    i32(int64_t{7}),
    xa_obj_wasm_simd(int64_t{140}),
    xa_obj_wasm_simd(int64_t{101}),
    lset(int64_t{27})
  );
}

/// Emit 8x8 u8 in-register transpose on v128 locals 14..21 (p3..q3) using scratch 22..25.
// local
[[nodiscard]] AlVal xa_r5w_lpf_tr8x8(auto acc) {
  const auto lo8 = sexp(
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
  const auto lo16 = sexp(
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
  const auto hi16 = sexp(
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
  const auto lo32 = sexp(
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{16},
    int64_t{17},
    int64_t{18},
    int64_t{19},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7},
    int64_t{20},
    int64_t{21},
    int64_t{22},
    int64_t{23}
  );
  const auto hi32 = sexp(
    int64_t{8},
    int64_t{9},
    int64_t{10},
    int64_t{11},
    int64_t{24},
    int64_t{25},
    int64_t{26},
    int64_t{27},
    int64_t{12},
    int64_t{13},
    int64_t{14},
    int64_t{15},
    int64_t{28},
    int64_t{29},
    int64_t{30},
    int64_t{31}
  );
  const auto hi64 = sexp(
    int64_t{8},
    int64_t{9},
    int64_t{10},
    int64_t{11},
    int64_t{12},
    int64_t{13},
    int64_t{14},
    int64_t{15},
    int64_t{8},
    int64_t{9},
    int64_t{10},
    int64_t{11},
    int64_t{12},
    int64_t{13},
    int64_t{14},
    int64_t{15}
  );
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{14}),
    lget(int64_t{15}),
    xa_r5w_shuf(lo8),
    lset(int64_t{22}),
    lget(int64_t{16}),
    lget(int64_t{17}),
    xa_r5w_shuf(lo8),
    lset(int64_t{23}),
    lget(int64_t{18}),
    lget(int64_t{19}),
    xa_r5w_shuf(lo8),
    lset(int64_t{24}),
    lget(int64_t{20}),
    lget(int64_t{21}),
    xa_r5w_shuf(lo8),
    lset(int64_t{25}),
    lget(int64_t{22}),
    lget(int64_t{23}),
    xa_r5w_shuf(lo16),
    lset(int64_t{14}),
    lget(int64_t{22}),
    lget(int64_t{23}),
    xa_r5w_shuf(hi16),
    lset(int64_t{15}),
    lget(int64_t{24}),
    lget(int64_t{25}),
    xa_r5w_shuf(lo16),
    lset(int64_t{16}),
    lget(int64_t{24}),
    lget(int64_t{25}),
    xa_r5w_shuf(hi16),
    lset(int64_t{17}),
    lget(int64_t{14}),
    lget(int64_t{16}),
    xa_r5w_shuf(lo32),
    lset(int64_t{22}),
    lget(int64_t{14}),
    lget(int64_t{16}),
    xa_r5w_shuf(hi32),
    lset(int64_t{23}),
    lget(int64_t{15}),
    lget(int64_t{17}),
    xa_r5w_shuf(lo32),
    lset(int64_t{24}),
    lget(int64_t{15}),
    lget(int64_t{17}),
    xa_r5w_shuf(hi32),
    lset(int64_t{25}),
    lget(int64_t{22}),
    lset(int64_t{14}),
    lget(int64_t{22}),
    lget(int64_t{22}),
    xa_r5w_shuf(hi64),
    lset(int64_t{15}),
    lget(int64_t{23}),
    lset(int64_t{16}),
    lget(int64_t{23}),
    lget(int64_t{23}),
    xa_r5w_shuf(hi64),
    lset(int64_t{17}),
    lget(int64_t{24}),
    lset(int64_t{18}),
    lget(int64_t{24}),
    lget(int64_t{24}),
    xa_r5w_shuf(hi64),
    lset(int64_t{19}),
    lget(int64_t{25}),
    lset(int64_t{20}),
    lget(int64_t{25}),
    lget(int64_t{25}),
    xa_r5w_shuf(hi64),
    lset(int64_t{21})
  );
}

/// Mask upper 8 bytes of v128 local 25 (fmask) when eight-only or when local 7 == 8.
// local
[[nodiscard]] AlVal xa_r5w_lpf_mask8(auto eight_only, auto acc) {
  if (al_truthy(eight_only)) {
    return xa_be_wasm_asm(
      acc,
      lget(int64_t{25}),
      xa_r5w_vconst(
        sexp(
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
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
      xa_obj_wasm_simd(int64_t{78}),
      lset(int64_t{25})
    );
  } else {
    return xa_be_wasm_asm(
      acc,
      lget(int64_t{7}),
      i32(int64_t{8}),
      op(int64_t{70}),
      if_(int64_t{64}),
      lget(int64_t{25}),
      xa_r5w_vconst(
        sexp(
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
          int64_t{255},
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
      xa_obj_wasm_simd(int64_t{78}),
      lset(int64_t{25}),
      end()
    );
  }
}

/// Emit v128.load64_zero when ld64-p else v128.load.
// local
[[nodiscard]] AlVal xa_r5w_vld_sel(auto ld64_p, auto acc) {
  if (al_truthy(ld64_p)) {
    return xa_r5w_vld64z(int64_t{0}, acc);
  } else {
    return xa_r5w_vld(int64_t{0}, acc);
  }
}

/// Emit v128.store64_lane 0 when st64-p else v128.store.
// local
[[nodiscard]] AlVal xa_r5w_vst_sel(auto st64_p, auto acc) {
  if (al_truthy(st64_p)) {
    return xa_r5w_vst_lane(int64_t{91}, int64_t{0}, int64_t{0}, acc);
  } else {
    return xa_r5w_vst(int64_t{0}, acc);
  }
}

/// Core SIMD128 VP8 normal filter on v128 locals 14..21 (p3..q3).
/// Inputs: i32 locals 7=cnt, 8=thresh2, 9=lim, 10=hev, 11=is_mb.
/// Sets i32 local 12 = any_filtered (0/1), local 13 = nonhev_any (0/1).
// local
[[nodiscard]] AlVal xa_r5w_lpf_core(auto eight_only, auto acc) {
  return xa_be_wasm_asm(
    acc,
    i32(int64_t{0}),
    xa_obj_wasm_simd(int64_t{17}),
    lset(int64_t{28}),
    i32(int64_t{128}),
    xa_obj_wasm_simd(int64_t{15}),
    lset(int64_t{29}),
    xa_r5w_lpf_adiff(int64_t{16}, int64_t{17}),
    xa_r5w_lpf_adiff(int64_t{18}, int64_t{19}),
    xa_obj_wasm_simd(int64_t{121}),
    ltee(int64_t{22}),
    lget(int64_t{10}),
    xa_obj_wasm_simd(int64_t{15}),
    xa_obj_wasm_simd(int64_t{115}),
    lget(int64_t{28}),
    xa_obj_wasm_simd(int64_t{35}),
    xa_obj_wasm_simd(int64_t{77}),
    lset(int64_t{24}),
    lget(int64_t{22}),
    xa_r5w_lpf_adiff(int64_t{15}, int64_t{16}),
    xa_obj_wasm_simd(int64_t{121}),
    xa_r5w_lpf_adiff(int64_t{19}, int64_t{20}),
    xa_obj_wasm_simd(int64_t{121}),
    xa_r5w_lpf_adiff(int64_t{14}, int64_t{15}),
    xa_obj_wasm_simd(int64_t{121}),
    xa_r5w_lpf_adiff(int64_t{20}, int64_t{21}),
    xa_obj_wasm_simd(int64_t{121}),
    lget(int64_t{9}),
    xa_obj_wasm_simd(int64_t{15}),
    xa_obj_wasm_simd(int64_t{115}),
    lget(int64_t{28}),
    xa_obj_wasm_simd(int64_t{35}),
    lset(int64_t{25}),
    xa_r5w_lpf_adiff(int64_t{17}, int64_t{18}),
    lset(int64_t{22}),
    xa_r5w_lpf_adiff(int64_t{16}, int64_t{19}),
    lset(int64_t{23}),
    lget(int64_t{8}),
    i32(int64_t{1}),
    op(int64_t{106}),
    xa_obj_wasm_simd(int64_t{16}),
    ltee(int64_t{26}),
    lget(int64_t{22}),
    xa_obj_wasm_simd(int64_t{137}),
    i32(int64_t{2}),
    xa_obj_wasm_simd(int64_t{139}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{142}),
    xa_obj_wasm_simd(int64_t{49}),
    lget(int64_t{26}),
    lget(int64_t{22}),
    xa_obj_wasm_simd(int64_t{138}),
    i32(int64_t{2}),
    xa_obj_wasm_simd(int64_t{139}),
    lget(int64_t{23}),
    xa_obj_wasm_simd(int64_t{138}),
    xa_obj_wasm_simd(int64_t{142}),
    xa_obj_wasm_simd(int64_t{49}),
    xa_obj_wasm_simd(int64_t{101}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{78}),
    lset(int64_t{25}),
    xa_r5w_lpf_mask8(eight_only),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{83}),
    ltee(int64_t{12}),
    if_(int64_t{64}),
    lget(int64_t{25}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{79}),
    ltee(int64_t{26}),
    xa_obj_wasm_simd(int64_t{83}),
    lset(int64_t{13}),
    lget(int64_t{18}),
    xa_obj_wasm_simd(int64_t{137}),
    lget(int64_t{17}),
    xa_obj_wasm_simd(int64_t{137}),
    xa_obj_wasm_simd(int64_t{145}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{16}),
    xa_obj_wasm_simd(int64_t{149}),
    lset(int64_t{30}),
    lget(int64_t{18}),
    xa_obj_wasm_simd(int64_t{138}),
    lget(int64_t{17}),
    xa_obj_wasm_simd(int64_t{138}),
    xa_obj_wasm_simd(int64_t{145}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{16}),
    xa_obj_wasm_simd(int64_t{149}),
    lset(int64_t{31}),
    lget(int64_t{16}),
    lget(int64_t{29}),
    xa_obj_wasm_simd(int64_t{81}),
    lget(int64_t{19}),
    lget(int64_t{29}),
    xa_obj_wasm_simd(int64_t{81}),
    xa_obj_wasm_simd(int64_t{114}),
    lset(int64_t{27}),
    lget(int64_t{30}),
    lget(int64_t{27}),
    xa_obj_wasm_simd(int64_t{135}),
    xa_obj_wasm_simd(int64_t{142}),
    lget(int64_t{31}),
    lget(int64_t{27}),
    xa_obj_wasm_simd(int64_t{136}),
    xa_obj_wasm_simd(int64_t{142}),
    xa_obj_wasm_simd(int64_t{101}),
    lget(int64_t{25}),
    xa_obj_wasm_simd(int64_t{78}),
    ltee(int64_t{27}),
    i32(int64_t{4}),
    xa_obj_wasm_simd(int64_t{15}),
    xa_obj_wasm_simd(int64_t{111}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{108}),
    lset(int64_t{22}),
    lget(int64_t{27}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{15}),
    xa_obj_wasm_simd(int64_t{111}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{108}),
    lset(int64_t{23}),
    lget(int64_t{11}),
    if_(int64_t{64}),
    lget(int64_t{27}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{79}),
    ltee(int64_t{27}),
    xa_obj_wasm_simd(int64_t{135}),
    lset(int64_t{30}),
    lget(int64_t{27}),
    xa_obj_wasm_simd(int64_t{136}),
    lset(int64_t{31}),
    i32(int64_t{63}),
    xa_obj_wasm_simd(int64_t{16}),
    lset(int64_t{32}),
    xa_r5w_lpf_mb_delta(int64_t{27}),
    lget(int64_t{23}),
    lget(int64_t{27}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{82}),
    lset(int64_t{33}),
    xa_r5w_lpf_apply(int64_t{17}, int64_t{33}, true),
    lget(int64_t{22}),
    lget(int64_t{27}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{82}),
    lset(int64_t{33}),
    xa_r5w_lpf_apply(int64_t{18}, int64_t{33}, nullptr),
    lget(int64_t{13}),
    if_(int64_t{64}),
    xa_r5w_lpf_mb_delta(int64_t{18}),
    xa_r5w_lpf_apply(int64_t{16}, int64_t{27}, true),
    xa_r5w_lpf_apply(int64_t{19}, int64_t{27}, nullptr),
    xa_r5w_lpf_mb_delta(int64_t{9}),
    xa_r5w_lpf_apply(int64_t{15}, int64_t{27}, true),
    xa_r5w_lpf_apply(int64_t{20}, int64_t{27}, nullptr),
    end(),
    else_(),
    lget(int64_t{30}),
    lget(int64_t{31}),
    xa_obj_wasm_simd(int64_t{101}),
    lget(int64_t{26}),
    xa_obj_wasm_simd(int64_t{78}),
    ltee(int64_t{27}),
    i32(int64_t{4}),
    xa_obj_wasm_simd(int64_t{15}),
    xa_obj_wasm_simd(int64_t{111}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{108}),
    lset(int64_t{32}),
    lget(int64_t{27}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{15}),
    xa_obj_wasm_simd(int64_t{111}),
    i32(int64_t{3}),
    xa_obj_wasm_simd(int64_t{108}),
    lset(int64_t{33}),
    lget(int64_t{23}),
    lget(int64_t{33}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{82}),
    lset(int64_t{27}),
    xa_r5w_lpf_apply(int64_t{17}, int64_t{27}, true),
    lget(int64_t{22}),
    lget(int64_t{32}),
    lget(int64_t{24}),
    xa_obj_wasm_simd(int64_t{82}),
    lset(int64_t{27}),
    xa_r5w_lpf_apply(int64_t{18}, int64_t{27}, nullptr),
    lget(int64_t{13}),
    if_(int64_t{64}),
    lget(int64_t{32}),
    xa_obj_wasm_simd(int64_t{135}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{16}),
    xa_obj_wasm_simd(int64_t{142}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{140}),
    lget(int64_t{32}),
    xa_obj_wasm_simd(int64_t{136}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{16}),
    xa_obj_wasm_simd(int64_t{142}),
    i32(int64_t{1}),
    xa_obj_wasm_simd(int64_t{140}),
    xa_obj_wasm_simd(int64_t{101}),
    lset(int64_t{27}),
    xa_r5w_lpf_apply(int64_t{16}, int64_t{27}, true),
    xa_r5w_lpf_apply(int64_t{19}, int64_t{27}, nullptr),
    end(),
    end(),
    end()
  );
}

/// Load 8 rows of 16B (or 8B when ld64-p) at [ptr=local 4] advancing by stride (local 6) into v128 locals 14..21.
// local
[[nodiscard]] AlVal xa_r5w_lpf_ld8(auto r, auto ld64_p, auto acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    return xa_r5w_lpf_ld8(
      al_fx_add(r, int64_t{1}),
      ld64_p,
      xa_be_wasm_asm(
        acc,
        lget(int64_t{4}),
        xa_r5w_vld_sel(ld64_p),
        lset((int64_t{14} + r)),
        lget(int64_t{4}),
        lget(int64_t{6}),
        op(int64_t{106}),
        lset(int64_t{4})
      )
    );
  }
}

/// Store 8 transposed V-chunk rows from v128 locals 14..21 into [local 4 + r*stride]: kind 0=2B, 1=4B, 2=6B.
// local
[[nodiscard]] AlVal xa_r5w_lpf_vst8(auto r, auto kind, auto acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    return xa_r5w_lpf_vst8(
      al_fx_add(r, int64_t{1}),
      kind,
      [&]() -> AlVal {
        if (kind == int64_t{0}) {
          return xa_be_wasm_asm(
            acc,
            lget(int64_t{4}),
            i32(int64_t{1}),
            op(int64_t{107}),
            lget((int64_t{14} + r)),
            xa_obj_wasm_simd_bytes(int64_t{29}, sexp(int64_t{0})),
            i64(int64_t{24}),
            op(int64_t{136}),
            op(int64_t{167}),
            mem(int64_t{59}, int64_t{0}, int64_t{0}),
            lget(int64_t{4}),
            lget(int64_t{6}),
            op(int64_t{106}),
            lset(int64_t{4})
          );
        } else if (kind == int64_t{1}) {
          return xa_be_wasm_asm(
            acc,
            lget(int64_t{4}),
            i32(int64_t{2}),
            op(int64_t{107}),
            lget((int64_t{14} + r)),
            xa_obj_wasm_simd_bytes(int64_t{29}, sexp(int64_t{0})),
            i64(int64_t{16}),
            op(int64_t{136}),
            op(int64_t{167}),
            mem(int64_t{54}, int64_t{0}, int64_t{0}),
            lget(int64_t{4}),
            lget(int64_t{6}),
            op(int64_t{106}),
            lset(int64_t{4})
          );
        } else {
          return xa_be_wasm_asm(
            acc,
            lget(int64_t{4}),
            i32(int64_t{3}),
            op(int64_t{107}),
            lget((int64_t{14} + r)),
            xa_obj_wasm_simd_bytes(int64_t{29}, sexp(int64_t{0})),
            i64(int64_t{8}),
            op(int64_t{136}),
            op(int64_t{167}),
            mem(int64_t{54}, int64_t{0}, int64_t{0}),
            lget(int64_t{4}),
            i32(int64_t{1}),
            op(int64_t{106}),
            lget((int64_t{14} + r)),
            xa_obj_wasm_simd_bytes(int64_t{29}, sexp(int64_t{0})),
            i64(int64_t{40}),
            op(int64_t{136}),
            op(int64_t{167}),
            mem(int64_t{59}, int64_t{0}, int64_t{0}),
            lget(int64_t{4}),
            lget(int64_t{6}),
            op(int64_t{106}),
            lset(int64_t{4})
          );
        }
      }()
    );
  }
}

/// Store one H-16 or H-8 LPF row v into [local 4].
// local
[[nodiscard]] AlVal xa_r5w_lpf_hst1(auto st64_p, auto v, auto acc) {
  return xa_be_wasm_asm(acc, lget(int64_t{4}), lget(v), xa_r5w_vst_sel(st64_p));
}

/// Emit H-16 or H-8 store (st64-p=nil -> v128.store; st64-p=t -> v128.store64_lane 0) for p2..q2 respecting HEV/inner.
// local
[[nodiscard]] AlVal xa_r5w_lpf_hst(auto st64_p, auto acc) {
  return xa_be_wasm_asm(
    acc,
    lget(int64_t{5}),
    lget(int64_t{6}),
    i32(int64_t{3}),
    op(int64_t{108}),
    op(int64_t{107}),
    lset(int64_t{4}),
    lget(int64_t{13}),
    if_(int64_t{64}),
    lget(int64_t{11}),
    if_(int64_t{64}),
    xa_r5w_lpf_hst1(st64_p, int64_t{15}),
    end(),
    lget(int64_t{4}),
    lget(int64_t{6}),
    op(int64_t{106}),
    lset(int64_t{4}),
    xa_r5w_lpf_hst1(st64_p, int64_t{16}),
    lget(int64_t{4}),
    lget(int64_t{6}),
    op(int64_t{106}),
    lset(int64_t{4}),
    xa_r5w_lpf_hst1(st64_p, int64_t{17}),
    lget(int64_t{4}),
    lget(int64_t{6}),
    op(int64_t{106}),
    lset(int64_t{4}),
    xa_r5w_lpf_hst1(st64_p, int64_t{18}),
    lget(int64_t{4}),
    lget(int64_t{6}),
    op(int64_t{106}),
    lset(int64_t{4}),
    xa_r5w_lpf_hst1(st64_p, int64_t{19}),
    lget(int64_t{4}),
    lget(int64_t{6}),
    op(int64_t{106}),
    lset(int64_t{4}),
    lget(int64_t{11}),
    if_(int64_t{64}),
    xa_r5w_lpf_hst1(st64_p, int64_t{20}),
    end(),
    else_(),
    lget(int64_t{4}),
    lget(int64_t{6}),
    i32(int64_t{2}),
    op(int64_t{108}),
    op(int64_t{106}),
    lset(int64_t{4}),
    xa_r5w_lpf_hst1(st64_p, int64_t{17}),
    lget(int64_t{4}),
    lget(int64_t{6}),
    op(int64_t{106}),
    lset(int64_t{4}),
    xa_r5w_lpf_hst1(st64_p, int64_t{18}),
    end()
  );
}

/// Emit SIMD128 `rt_r5_vp8_lpf_hw(mcm, dp, stride, blh) -> cnt` (full H-16/H-8/V-16/V-8 MB & inner).
// local
[[nodiscard]] AlVal xa_r5w_vp8_lpf_rec() {
  const auto body = xa_be_wasm_asm(
    nullptr,
    xa_r5w_wrap(int64_t{0}, int64_t{4}),
    xa_r5w_wrap(int64_t{1}, int64_t{5}),
    xa_r5w_wrap(int64_t{2}, int64_t{6}),
    xa_r5w_wrap(int64_t{3}, int64_t{8}),
    lget(int64_t{4}),
    i32(int64_t{4}),
    op(int64_t{118}),
    i32(int64_t{255}),
    op(int64_t{113}),
    lset(int64_t{7}),
    lget(int64_t{4}),
    i32(int64_t{15}),
    op(int64_t{113}),
    ltee(int64_t{4}),
    i32(int64_t{2}),
    op(int64_t{72}),
    lset(int64_t{11}),
    lget(int64_t{8}),
    i32(int64_t{255}),
    op(int64_t{113}),
    lset(int64_t{10}),
    lget(int64_t{8}),
    i32(int64_t{8}),
    op(int64_t{118}),
    i32(int64_t{255}),
    op(int64_t{113}),
    lset(int64_t{9}),
    lget(int64_t{8}),
    i32(int64_t{16}),
    op(int64_t{118}),
    i32(int64_t{255}),
    op(int64_t{113}),
    i32(int64_t{1}),
    op(int64_t{116}),
    i32(int64_t{1}),
    op(int64_t{106}),
    lset(int64_t{8}),
    lget(int64_t{4}),
    i32(int64_t{1}),
    op(int64_t{113}),
    op(int64_t{69}),
    if_(int64_t{64}),
    lget(int64_t{5}),
    lget(int64_t{6}),
    i32(int64_t{2}),
    op(int64_t{116}),
    op(int64_t{107}),
    lset(int64_t{4}),
    lget(int64_t{7}),
    i32(int64_t{16}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r5w_lpf_ld8(int64_t{0}, nullptr),
    else_(),
    xa_r5w_lpf_ld8(int64_t{0}, true),
    end(),
    xa_r5w_lpf_core(nullptr),
    lget(int64_t{12}),
    if_(int64_t{64}),
    lget(int64_t{7}),
    i32(int64_t{16}),
    op(int64_t{70}),
    if_(int64_t{64}),
    xa_r5w_lpf_hst(nullptr),
    else_(),
    xa_r5w_lpf_hst(true),
    end(),
    end(),
    else_(),
    lget(int64_t{7}),
    i32(int64_t{3}),
    op(int64_t{118}),
    op(int64_t{173}),
    lset(int64_t{0}),
    xa_obj_wasm_loop(int64_t{64}),
    lget(int64_t{5}),
    i32(int64_t{4}),
    op(int64_t{107}),
    lset(int64_t{4}),
    xa_r5w_lpf_ld8(int64_t{0}, true),
    xa_r5w_lpf_tr8x8(),
    xa_r5w_lpf_core(true),
    lget(int64_t{12}),
    if_(int64_t{64}),
    xa_r5w_lpf_tr8x8(),
    lget(int64_t{5}),
    lset(int64_t{4}),
    lget(int64_t{13}),
    if_(int64_t{64}),
    lget(int64_t{11}),
    if_(int64_t{64}),
    xa_r5w_lpf_vst8(int64_t{0}, int64_t{2}),
    else_(),
    xa_r5w_lpf_vst8(int64_t{0}, int64_t{1}),
    end(),
    else_(),
    xa_r5w_lpf_vst8(int64_t{0}, int64_t{0}),
    end(),
    end(),
    lget(int64_t{5}),
    lget(int64_t{6}),
    i32(int64_t{3}),
    op(int64_t{116}),
    op(int64_t{106}),
    lset(int64_t{5}),
    lget(int64_t{0}),
    i64(int64_t{1}),
    op(int64_t{125}),
    ltee(int64_t{0}),
    i64(int64_t{0}),
    op(int64_t{82}),
    xa_obj_wasm_br_if(int64_t{0}),
    end(),
    end(),
    lget(int64_t{7}),
    op(int64_t{173})
  );
  return al_list(
    "rt_r5_vp8_lpf_hw",
    xa_r5w_rep(int64_t{4}, int64_t{126}, nullptr),
    al_list(int64_t{126}),
    xa_r5w_rep(int64_t{10}, int64_t{127}, xa_r5w_rep(int64_t{20}, int64_t{123}, nullptr)),
    body
  );
}

/// Dispatch Wasm32 SIMD128 R5 media leaf routines by name (never called when --wasm-no-simd is active).
[[nodiscard]] AlVal xa_be_wasm_r5_media_leaf_rec(auto nm) {
  if (al_equal(nm, "rt_r5_png_unfilter_hw")) {
    return xa_r5w_png_unfilter_rec();
  } else if (al_equal(nm, "rt_r5_vp8l_xform_hw")) {
    return xa_r5w_vp8l_xform_rec();
  } else if (al_equal(nm, "rt_r5_idct8x8_hw")) {
    return xa_r5w_idct8x8_rec();
  } else if (al_equal(nm, "rt_r5_fdct8x8_hw")) {
    return xa_r5w_fdct8x8_rec();
  } else if (al_equal(nm, "rt_r5_vp8_lpf_hw")) {
    return xa_r5w_vp8_lpf_rec();
  } else {
    return nullptr;
  }
}

