// [Alien pure view (cpp) | 21 fns, 0 structs | 0 effectful]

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
struct AlSym {
  std::string name;
  bool operator==(const AlSym&) const = default;
};
template <> struct std::hash<AlSym> {
  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }
};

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
  operator AlSym() const { return AlSym{sv}; }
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

inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }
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
template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {
  using R1 = std::decay_t<std::invoke_result_t<F1>>;
  using R2 = std::decay_t<std::invoke_result_t<F2>>;
  if constexpr (std::is_same_v<R1, R2>) {
    return c ? a() : b();
  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||
                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {
    return c ? std::string(a()) : std::string(b());
  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&
                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {
    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());
  } else {
    return c ? AlVal(a()) : AlVal(b());
  }
}
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) - AlVal(b); }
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
template <typename T> inline std::string al_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string>) return x;
  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};
  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);
  else if constexpr (std::is_same_v<D, bool>) return x ? "t" : "nil";
  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));
  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_int() ? std::to_string(x.iv) : (x.is_f64() ? std::to_string(x.fv) : (x.kind == AlVal::Kind::Bool ? std::string("t") : (x.is_null() ? std::string("nil") : x.sv)));
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string("nil");
  else { (void)x; return {}; }
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

[[nodiscard]] AlVal xa_r5a_idct_pass_onto(auto acc, auto pfx, auto in_off, auto out_off, auto bias, auto shift);

/// Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
// local
[[nodiscard]] AlVal xa_r5a_r3(auto base, auto rd, auto rn, auto rm) {
  return al_list(
    al_sym("raw-u32"),
    (base | (al_shl(rm, int64_t{16}) | (al_shl(rn, int64_t{5}) | rd)))
  );
}

/// Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
// local
[[nodiscard]] AlVal xa_r5a_r2(auto base, auto rd, auto rn) {
  return al_list(al_sym("raw-u32"), (base | (al_shl(rn, int64_t{5}) | rd)));
}

/// Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp).
// local
[[nodiscard]] AlVal xa_r5a_png_st_px(auto l23, auto lnext, auto lloop, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "ne", l23), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-w"), int64_t{12}, int64_t{1}, int64_t{0}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("b"), lnext), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("lbl"), l23), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("str-h"), int64_t{12}, int64_t{1}, int64_t{0}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{2}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(al_list(al_sym("bcond"), "eq", lnext), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ubfm"), int64_t{13}, int64_t{12}, int64_t{16}, int64_t{23}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("str-b"), int64_t{13}, int64_t{1}, int64_t{2}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(al_list(al_sym("lbl"), lnext), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{5}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("add-r"), int64_t{2}, int64_t{2}, int64_t{5}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("add-r"), int64_t{3}, int64_t{3}, int64_t{5}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{5}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{6}, int64_t{4}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("cmp-r"), int64_t{7}, int64_t{4}), _x_th_17);
  return al_cons(al_list(al_sym("bcond"), "ls", lloop), _x_th_18);
}

/// Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4).
// local
[[nodiscard]] AlVal xa_r5a_png_bpp1_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("cbz"), int64_t{4}, ".Lr5p_zero"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{1}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_b1sub"), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{6}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_b1sub"), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_b1avg"), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{5}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_b1favg"), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{4}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5p_zero"), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{0}, int64_t{0}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("mov-rr"), int64_t{8}, int64_t{4}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1plp"), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("ldr-b"), int64_t{9}, int64_t{3}, int64_t{0}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("sub-r"), int64_t{10}, int64_t{9}, int64_t{7}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("sub-r"), int64_t{11}, int64_t{6}, int64_t{7}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("add-r"), int64_t{12}, int64_t{10}, int64_t{11}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{0}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5p_b1pa"), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("sub-r"), int64_t{10}, int64_t{31}, int64_t{10}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1pa"), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("cmp-i"), int64_t{11}, int64_t{0}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5p_b1pb"), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("sub-r"), int64_t{11}, int64_t{31}, int64_t{11}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1pb"), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("cmp-i"), int64_t{12}, int64_t{0}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5p_b1pc"), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("sub-r"), int64_t{12}, int64_t{31}, int64_t{12}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1pc"), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("mov-rr"), int64_t{13}, int64_t{6}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("cmp-r"), int64_t{11}, int64_t{10}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5p_b1nb"), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("mov-rr"), int64_t{10}, int64_t{11}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("mov-rr"), int64_t{13}, int64_t{9}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1nb"), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("cmp-r"), int64_t{12}, int64_t{10}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5p_b1nc"), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("mov-rr"), int64_t{13}, int64_t{7}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1nc"), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("ldr-b"), int64_t{14}, int64_t{2}, int64_t{0}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("add-r"), int64_t{13}, int64_t{13}, int64_t{14}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{13}, int64_t{0}, int64_t{7}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("str-b"), int64_t{6}, int64_t{1}, int64_t{0}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("mov-rr"), int64_t{7}, int64_t{9}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{1}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{8}, int64_t{1}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("cbnz"), int64_t{8}, ".Lr5p_b1plp"), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{4}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1sub"), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("mov-rr"), int64_t{7}, int64_t{4}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1slp"), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("ldr-b"), int64_t{8}, int64_t{2}, int64_t{0}), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{0}, int64_t{7}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("str-b"), int64_t{6}, int64_t{1}, int64_t{0}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{1}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5p_b1slp"), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{4}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1avg"), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("mov-rr"), int64_t{7}, int64_t{4}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1alp"), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("ldr-b"), int64_t{8}, int64_t{2}, int64_t{0}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("ldr-b"), int64_t{9}, int64_t{3}, int64_t{0}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{9}), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{1}, int64_t{63}), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{0}, int64_t{7}), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("str-b"), int64_t{6}, int64_t{1}, int64_t{0}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{1}), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5p_b1alp"), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{4}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_86);
  [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1favg"), _x_th_87);
  [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_88);
  [[maybe_unused]] const auto _x_th_90 = al_cons(sexp(al_sym("mov-rr"), int64_t{7}, int64_t{4}), _x_th_89);
  [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("lbl"), ".Lr5p_b1flp"), _x_th_90);
  [[maybe_unused]] const auto _x_th_92 = al_cons(sexp(al_sym("ldr-b"), int64_t{8}, int64_t{2}, int64_t{0}), _x_th_91);
  [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{1}, int64_t{63}), _x_th_92);
  [[maybe_unused]] const auto _x_th_94 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_93);
  [[maybe_unused]] const auto _x_th_95 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{0}, int64_t{7}), _x_th_94);
  [[maybe_unused]] const auto _x_th_96 = al_cons(sexp(al_sym("str-b"), int64_t{6}, int64_t{1}, int64_t{0}), _x_th_95);
  [[maybe_unused]] const auto _x_th_97 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_96);
  [[maybe_unused]] const auto _x_th_98 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{1}), _x_th_97);
  [[maybe_unused]] const auto _x_th_99 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_98);
  [[maybe_unused]] const auto _x_th_100 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5p_b1flp"), _x_th_99);
  [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{4}), _x_th_100);
  return al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_101);
}

/// Emit `rt_r5_png_unfilter_hw(x0=fbm, x1=dp, x2=rp, x3=pp, x4=rb) -> x0=done`.
/// NEON Up (16B/iter across all bpp), bpp=1 tight loops, and bpp in {2, 3, 4} Sub/Avg/FirstAvg/Paeth.
// local
[[nodiscard]] AlVal xa_r5a_png_unfilter_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{0}, int64_t{4}, int64_t{7}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{3}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{2}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_up"), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{1}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_b1"), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cmp-i"), int64_t{4}, int64_t{4}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5p_zero"), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{2}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_ok"), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{3}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_ok"), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5p_zero"), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("lbl"), ".Lr5p_ok"), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{4}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_paeth"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{1}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_sub"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{6}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_sub"), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_avg"), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{5}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5p_favg"), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("b"), ".Lr5p_zero"), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("lbl"), ".Lr5p_up"), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("cmp-i"), int64_t{4}, int64_t{16}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5p_zero"), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{4}, int64_t{4}, int64_t{63}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{60}, int64_t{59}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("lbl"), ".Lr5p_uplp"), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(xa_r5a_r2(int64_t{1019282432}, int64_t{0}, int64_t{2}), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(xa_r5a_r2(int64_t{1019282432}, int64_t{1}, int64_t{3}), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(xa_r5a_r2(int64_t{1015088128}, int64_t{0}, int64_t{1}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("sub-i"), int64_t{6}, int64_t{6}, int64_t{16}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("cbnz"), int64_t{6}, ".Lr5p_uplp"), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("lbl"), ".Lr5p_sub"), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("v-movi0"), int64_t{0}), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("lbl"), ".Lr5p_sublp"), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("v-umov-s"), int64_t{12}, int64_t{0}, int64_t{0}), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = xa_r5a_png_st_px(".Lr5p_sub4", ".Lr5p_subn", ".Lr5p_sublp", _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("lbl"), ".Lr5p_avg"), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("v-movi0"), int64_t{0}), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("lbl"), ".Lr5p_avglp"), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{3}), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{2}), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("v-umov-s"), int64_t{12}, int64_t{0}, int64_t{0}), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = xa_r5a_png_st_px(".Lr5p_avg4", ".Lr5p_avgn", ".Lr5p_avglp", _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("lbl"), ".Lr5p_favg"), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("v-movi0"), int64_t{0}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("v-movi0"), int64_t{2}), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("lbl"), ".Lr5p_favglp"), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{2}), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("v-umov-s"), int64_t{12}, int64_t{0}, int64_t{0}), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = xa_r5a_png_st_px(".Lr5p_favg4", ".Lr5p_favgn", ".Lr5p_favglp", _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_74);
    [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("lbl"), ".Lr5p_paeth"), _x_th_75);
    [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("v-movi0"), int64_t{0}), _x_th_76);
    [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("v-movi0"), int64_t{1}), _x_th_77);
    [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_78);
    [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("lbl"), ".Lr5p_plp"), _x_th_79);
    [[maybe_unused]] const auto _x_th_81 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{2}), _x_th_80);
    [[maybe_unused]] const auto _x_th_82 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{3}, int64_t{3}), _x_th_81);
    [[maybe_unused]] const auto _x_th_83 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{16}, int64_t{2}), _x_th_82);
    [[maybe_unused]] const auto _x_th_84 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{17}, int64_t{3}), _x_th_83);
    [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{4}, int64_t{17}, int64_t{1}), _x_th_84);
    [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{5}, int64_t{0}, int64_t{1}), _x_th_85);
    [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{6}, int64_t{4}, int64_t{5}), _x_th_86);
    [[maybe_unused]] const auto _x_th_88 = al_cons(xa_r5a_r2(int64_t{1314961408}, int64_t{4}, int64_t{4}), _x_th_87);
    [[maybe_unused]] const auto _x_th_89 = al_cons(xa_r5a_r2(int64_t{1314961408}, int64_t{5}, int64_t{5}), _x_th_88);
    [[maybe_unused]] const auto _x_th_90 = al_cons(xa_r5a_r2(int64_t{1314961408}, int64_t{6}, int64_t{6}), _x_th_89);
    [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("v-smin"), al_sym("h8"), int64_t{7}, int64_t{4}, int64_t{5}), _x_th_90);
    [[maybe_unused]] const auto _x_th_92 = al_cons(sexp(al_sym("v-smin"), al_sym("h8"), int64_t{7}, int64_t{7}, int64_t{6}), _x_th_91);
    [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("v-cmeq"), al_sym("h8"), int64_t{18}, int64_t{4}, int64_t{7}), _x_th_92);
    [[maybe_unused]] const auto _x_th_94 = al_cons(sexp(al_sym("v-cmeq"), al_sym("h8"), int64_t{19}, int64_t{5}, int64_t{7}), _x_th_93);
    [[maybe_unused]] const auto _x_th_95 = al_cons(sexp(al_sym("v-bsl"), al_sym("b16"), int64_t{19}, int64_t{17}, int64_t{1}), _x_th_94);
    [[maybe_unused]] const auto _x_th_96 = al_cons(sexp(al_sym("v-bsl"), al_sym("b16"), int64_t{18}, int64_t{0}, int64_t{19}), _x_th_95);
    [[maybe_unused]] const auto _x_th_97 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{18}, int64_t{16}, int64_t{18}), _x_th_96);
    [[maybe_unused]] const auto _x_th_98 = al_cons(xa_r5a_r2(int64_t{237053952}, int64_t{20}, int64_t{18}), _x_th_97);
    [[maybe_unused]] const auto _x_th_99 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{0}, int64_t{20}), _x_th_98);
    [[maybe_unused]] const auto _x_th_100 = al_cons(sexp(al_sym("v-mov"), int64_t{1}, int64_t{17}), _x_th_99);
    [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("v-umov-s"), int64_t{12}, int64_t{20}, int64_t{0}), _x_th_100);
    [[maybe_unused]] const auto _x_th_102 = xa_r5a_png_st_px(".Lr5p_p4", ".Lr5p_pn", ".Lr5p_plp", _x_th_101);
    [[maybe_unused]] const auto _x_th_103 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_102);
    [[maybe_unused]] const auto _x_th_104 = al_cons(sexp(al_sym("b"), ".Lr5p_ret"), _x_th_103);
    [[maybe_unused]] const auto _x_th_105 = xa_r5a_png_bpp1_onto(_x_th_104);
    [[maybe_unused]] const auto _x_th_106 = al_cons(sexp(al_sym("lbl"), ".Lr5p_zero"), _x_th_105);
    [[maybe_unused]] const auto _x_th_107 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_106);
    [[maybe_unused]] const auto _x_th_108 = al_cons(sexp(al_sym("lbl"), ".Lr5p_ret"), _x_th_107);
    [[maybe_unused]] const auto _x_th_109 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_108);
    return al_cons(sexp(al_sym("ret")), _x_th_109);
  }());
}

/// Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_ext_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m5"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m5lp"), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{8}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{8}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{4}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{8}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{3}, int64_t{1}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{1}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{2}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{3}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m5lp"), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m6"), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m6lp"), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{3}, int64_t{1}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{1}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{3}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m6lp"), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m10"), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m10lp"), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{4}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{8}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{8}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{4}, int64_t{8}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{3}, int64_t{1}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{1}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{2}, int64_t{2}, int64_t{4}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{2}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{3}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m10lp"), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m12"), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m12lp"), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{4}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{8}), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{3}, int64_t{1}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{0}, int64_t{0}), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{1}, int64_t{1}), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{2}, int64_t{2}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{0}, int64_t{0}, int64_t{2}), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(xa_r5a_r2(int64_t{773924864}, int64_t{0}, int64_t{0}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{3}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m12lp"), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m13"), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m13lp"), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{4}), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{8}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{3}, int64_t{1}), _x_th_86);
  [[maybe_unused]] const auto _x_th_88 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{2}), _x_th_87);
  [[maybe_unused]] const auto _x_th_89 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{0}, int64_t{0}), _x_th_88);
  [[maybe_unused]] const auto _x_th_90 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{1}, int64_t{1}), _x_th_89);
  [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{4}, int64_t{0}, int64_t{1}), _x_th_90);
  [[maybe_unused]] const auto _x_th_92 = al_cons(sexp(al_sym("v-ushr"), al_sym("h8"), int64_t{5}, int64_t{4}, int64_t{15}), _x_th_91);
  [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{4}, int64_t{4}, int64_t{5}), _x_th_92);
  [[maybe_unused]] const auto _x_th_94 = al_cons(sexp(al_sym("v-sshr"), al_sym("h8"), int64_t{4}, int64_t{4}, int64_t{1}), _x_th_93);
  [[maybe_unused]] const auto _x_th_95 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{0}, int64_t{0}, int64_t{4}), _x_th_94);
  [[maybe_unused]] const auto _x_th_96 = al_cons(xa_r5a_r2(int64_t{773924864}, int64_t{0}, int64_t{0}), _x_th_95);
  [[maybe_unused]] const auto _x_th_97 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{3}), _x_th_96);
  [[maybe_unused]] const auto _x_th_98 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_97);
  [[maybe_unused]] const auto _x_th_99 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_98);
  [[maybe_unused]] const auto _x_th_100 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_99);
  [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_100);
  [[maybe_unused]] const auto _x_th_102 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m13lp"), _x_th_101);
  return al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_102);
}

/// Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
/// NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_xform_ir(auto lbl) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    return al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}), _x_th_1);
  }();
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a0;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{7}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_g"), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{14}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_cc"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{11}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m11"), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{1}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m1"), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{7}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m7"), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{5}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m5"), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{6}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m6"), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{10}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m10"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{12}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m12"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{13}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m13"), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{2}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m2"), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m3"), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{4}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_vec"), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{8}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_avg"), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{9}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5v_m9"), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("b"), ".Lr5v_zero"), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m2"), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("b"), ".Lr5v_vec"), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m3"), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{8}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("b"), ".Lr5v_vec"), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m9"), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("b"), ".Lr5v_avg"), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("lbl"), ".Lr5v_g"), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{4}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5v_zero"), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("movz"), int64_t{5}, int64_t{65281}, int64_t{0}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("movk"), int64_t{5}, int64_t{65281}, int64_t{1}), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("movk"), int64_t{5}, int64_t{65285}, int64_t{2}), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("movk"), int64_t{5}, int64_t{65285}, int64_t{3}), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{65289}, int64_t{0}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("movk"), int64_t{6}, int64_t{65289}, int64_t{1}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("movk"), int64_t{6}, int64_t{65293}, int64_t{2}), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("movk"), int64_t{6}, int64_t{65293}, int64_t{3}), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{0}), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("str-x"), int64_t{6}, int64_t{31}, int64_t{8}), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("ldr-q"), int64_t{2}, int64_t{31}, int64_t{0}), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{3}, int64_t{2}, int64_t{63}), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{62}, int64_t{61}), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{7}), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("lbl"), ".Lr5v_glp"), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(xa_r5a_r3(int64_t{1308622848}, int64_t{1}, int64_t{0}, int64_t{2}), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(xa_r5a_r2(int64_t{1015088128}, int64_t{0}, int64_t{1}), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{4}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5v_glp"), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("lbl"), ".Lr5v_cc"), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{4}), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5v_zero"), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("ldr-b"), int64_t{5}, int64_t{2}, int64_t{0}), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("sbfm"), int64_t{5}, int64_t{5}, int64_t{0}, int64_t{7}), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{5}, int64_t{0}, int64_t{15}), _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(xa_r5a_r2(int64_t{1308888064}, int64_t{3}, int64_t{5}), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("ldr-b"), int64_t{5}, int64_t{2}, int64_t{1}), _x_th_74);
    [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("sbfm"), int64_t{5}, int64_t{5}, int64_t{0}, int64_t{7}), _x_th_75);
    [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{5}, int64_t{0}, int64_t{15}), _x_th_76);
    [[maybe_unused]] const auto _x_th_78 = al_cons(xa_r5a_r2(int64_t{1308888064}, int64_t{4}, int64_t{5}), _x_th_77);
    [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("ldr-b"), int64_t{5}, int64_t{2}, int64_t{2}), _x_th_78);
    [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("sbfm"), int64_t{5}, int64_t{5}, int64_t{0}, int64_t{7}), _x_th_79);
    [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{5}, int64_t{0}, int64_t{15}), _x_th_80);
    [[maybe_unused]] const auto _x_th_82 = al_cons(xa_r5a_r2(int64_t{1308888064}, int64_t{5}, int64_t{5}), _x_th_81);
    [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("movz"), int64_t{5}, int64_t{255}, int64_t{1}), _x_th_82);
    [[maybe_unused]] const auto _x_th_84 = al_cons(xa_r5a_r2(int64_t{1308888064}, int64_t{6}, int64_t{5}), _x_th_83);
    [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("movz"), int64_t{5}, int64_t{255}, int64_t{0}), _x_th_84);
    [[maybe_unused]] const auto _x_th_86 = al_cons(xa_r5a_r2(int64_t{1308888064}, int64_t{7}, int64_t{5}), _x_th_85);
    [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{3}, int64_t{2}, int64_t{63}), _x_th_86);
    [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{62}, int64_t{61}), _x_th_87);
    [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{7}), _x_th_88);
    [[maybe_unused]] const auto _x_th_90 = al_cons(sexp(al_sym("lbl"), ".Lr5v_cclp"), _x_th_89);
    [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_90);
    [[maybe_unused]] const auto _x_th_92 = al_cons(xa_r5a_r2(int64_t{1326973952}, int64_t{1}, int64_t{0}), _x_th_91);
    [[maybe_unused]] const auto _x_th_93 = al_cons(xa_r5a_r3(int64_t{1314954240}, int64_t{2}, int64_t{1}, int64_t{3}), _x_th_92);
    [[maybe_unused]] const auto _x_th_94 = al_cons(xa_r5a_r2(int64_t{1327170560}, int64_t{2}, int64_t{2}), _x_th_93);
    [[maybe_unused]] const auto _x_th_95 = al_cons(xa_r5a_r2(int64_t{1328567296}, int64_t{2}, int64_t{2}), _x_th_94);
    [[maybe_unused]] const auto _x_th_96 = al_cons(xa_r5a_r3(int64_t{1310727168}, int64_t{2}, int64_t{2}, int64_t{6}), _x_th_95);
    [[maybe_unused]] const auto _x_th_97 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{2}), _x_th_96);
    [[maybe_unused]] const auto _x_th_98 = al_cons(xa_r5a_r3(int64_t{1314954240}, int64_t{1}, int64_t{1}, int64_t{4}), _x_th_97);
    [[maybe_unused]] const auto _x_th_99 = al_cons(xa_r5a_r2(int64_t{1327170560}, int64_t{1}, int64_t{1}), _x_th_98);
    [[maybe_unused]] const auto _x_th_100 = al_cons(xa_r5a_r2(int64_t{1326994432}, int64_t{2}, int64_t{0}), _x_th_99);
    [[maybe_unused]] const auto _x_th_101 = al_cons(xa_r5a_r2(int64_t{1326973952}, int64_t{2}, int64_t{2}), _x_th_100);
    [[maybe_unused]] const auto _x_th_102 = al_cons(xa_r5a_r2(int64_t{1865417728}, int64_t{2}, int64_t{2}), _x_th_101);
    [[maybe_unused]] const auto _x_th_103 = al_cons(xa_r5a_r3(int64_t{1314954240}, int64_t{2}, int64_t{2}, int64_t{5}), _x_th_102);
    [[maybe_unused]] const auto _x_th_104 = al_cons(xa_r5a_r2(int64_t{1327170560}, int64_t{2}, int64_t{2}), _x_th_103);
    [[maybe_unused]] const auto _x_th_105 = al_cons(xa_r5a_r3(int64_t{1314948096}, int64_t{1}, int64_t{1}, int64_t{2}), _x_th_104);
    [[maybe_unused]] const auto _x_th_106 = al_cons(xa_r5a_r3(int64_t{1310727168}, int64_t{1}, int64_t{1}, int64_t{7}), _x_th_105);
    [[maybe_unused]] const auto _x_th_107 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_106);
    [[maybe_unused]] const auto _x_th_108 = al_cons(xa_r5a_r2(int64_t{1015088128}, int64_t{0}, int64_t{1}), _x_th_107);
    [[maybe_unused]] const auto _x_th_109 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{4}), _x_th_108);
    [[maybe_unused]] const auto _x_th_110 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5v_cclp"), _x_th_109);
    [[maybe_unused]] const auto _x_th_111 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_110);
    [[maybe_unused]] const auto _x_th_112 = al_cons(sexp(al_sym("lbl"), ".Lr5v_vec"), _x_th_111);
    [[maybe_unused]] const auto _x_th_113 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{4}), _x_th_112);
    [[maybe_unused]] const auto _x_th_114 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5v_zero"), _x_th_113);
    [[maybe_unused]] const auto _x_th_115 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{3}, int64_t{2}, int64_t{63}), _x_th_114);
    [[maybe_unused]] const auto _x_th_116 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{62}, int64_t{61}), _x_th_115);
    [[maybe_unused]] const auto _x_th_117 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{7}), _x_th_116);
    [[maybe_unused]] const auto _x_th_118 = al_cons(sexp(al_sym("lbl"), ".Lr5v_veclp"), _x_th_117);
    [[maybe_unused]] const auto _x_th_119 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_118);
    [[maybe_unused]] const auto _x_th_120 = al_cons(xa_r5a_r2(int64_t{1019282432}, int64_t{1}, int64_t{2}), _x_th_119);
    [[maybe_unused]] const auto _x_th_121 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_120);
    [[maybe_unused]] const auto _x_th_122 = al_cons(xa_r5a_r2(int64_t{1015088128}, int64_t{0}, int64_t{1}), _x_th_121);
    [[maybe_unused]] const auto _x_th_123 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{4}), _x_th_122);
    [[maybe_unused]] const auto _x_th_124 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5v_veclp"), _x_th_123);
    [[maybe_unused]] const auto _x_th_125 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_124);
    [[maybe_unused]] const auto _x_th_126 = al_cons(sexp(al_sym("lbl"), ".Lr5v_avg"), _x_th_125);
    [[maybe_unused]] const auto _x_th_127 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{4}), _x_th_126);
    [[maybe_unused]] const auto _x_th_128 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5v_zero"), _x_th_127);
    [[maybe_unused]] const auto _x_th_129 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{3}, int64_t{2}, int64_t{63}), _x_th_128);
    [[maybe_unused]] const auto _x_th_130 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{62}, int64_t{61}), _x_th_129);
    [[maybe_unused]] const auto _x_th_131 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{7}), _x_th_130);
    [[maybe_unused]] const auto _x_th_132 = al_cons(sexp(al_sym("lbl"), ".Lr5v_avglp"), _x_th_131);
    [[maybe_unused]] const auto _x_th_133 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_132);
    [[maybe_unused]] const auto _x_th_134 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{2}, int64_t{0}), _x_th_133);
    [[maybe_unused]] const auto _x_th_135 = al_cons(sexp(al_sym("ldur-q"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_134);
    [[maybe_unused]] const auto _x_th_136 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{1}, int64_t{1}, int64_t{2}), _x_th_135);
    [[maybe_unused]] const auto _x_th_137 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_136);
    [[maybe_unused]] const auto _x_th_138 = al_cons(xa_r5a_r2(int64_t{1015088128}, int64_t{0}, int64_t{1}), _x_th_137);
    [[maybe_unused]] const auto _x_th_139 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{16}), _x_th_138);
    [[maybe_unused]] const auto _x_th_140 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{4}), _x_th_139);
    [[maybe_unused]] const auto _x_th_141 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5v_avglp"), _x_th_140);
    [[maybe_unused]] const auto _x_th_142 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_141);
    [[maybe_unused]] const auto _x_th_143 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m11"), _x_th_142);
    [[maybe_unused]] const auto _x_th_144 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_143);
    [[maybe_unused]] const auto _x_th_145 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_144);
    [[maybe_unused]] const auto _x_th_146 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_145);
    [[maybe_unused]] const auto _x_th_147 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m11lp"), _x_th_146);
    [[maybe_unused]] const auto _x_th_148 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{2}), _x_th_147);
    [[maybe_unused]] const auto _x_th_149 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{4}), _x_th_148);
    [[maybe_unused]] const auto _x_th_150 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{8}), _x_th_149);
    [[maybe_unused]] const auto _x_th_151 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{3}, int64_t{1}), _x_th_150);
    [[maybe_unused]] const auto _x_th_152 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{4}, int64_t{2}, int64_t{1}), _x_th_151);
    [[maybe_unused]] const auto _x_th_153 = al_cons(xa_r5a_r2(int64_t{774912000}, int64_t{4}, int64_t{4}), _x_th_152);
    [[maybe_unused]] const auto _x_th_154 = al_cons(sexp(al_sym("v-umov-s"), int64_t{9}, int64_t{4}, int64_t{0}), _x_th_153);
    [[maybe_unused]] const auto _x_th_155 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{5}, int64_t{0}, int64_t{1}), _x_th_154);
    [[maybe_unused]] const auto _x_th_156 = al_cons(xa_r5a_r2(int64_t{774912000}, int64_t{5}, int64_t{5}), _x_th_155);
    [[maybe_unused]] const auto _x_th_157 = al_cons(sexp(al_sym("v-umov-s"), int64_t{10}, int64_t{5}, int64_t{0}), _x_th_156);
    [[maybe_unused]] const auto _x_th_158 = al_cons(sexp(al_sym("cmp-r"), int64_t{9}, int64_t{10}), _x_th_157);
    [[maybe_unused]] const auto _x_th_159 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5v_m11l"), _x_th_158);
    [[maybe_unused]] const auto _x_th_160 = al_cons(sexp(al_sym("v-mov"), int64_t{0}, int64_t{2}), _x_th_159);
    [[maybe_unused]] const auto _x_th_161 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m11l"), _x_th_160);
    [[maybe_unused]] const auto _x_th_162 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{3}), _x_th_161);
    [[maybe_unused]] const auto _x_th_163 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_162);
    [[maybe_unused]] const auto _x_th_164 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_163);
    [[maybe_unused]] const auto _x_th_165 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_164);
    [[maybe_unused]] const auto _x_th_166 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_165);
    [[maybe_unused]] const auto _x_th_167 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m11lp"), _x_th_166);
    [[maybe_unused]] const auto _x_th_168 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_167);
    [[maybe_unused]] const auto _x_th_169 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m1"), _x_th_168);
    [[maybe_unused]] const auto _x_th_170 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_169);
    [[maybe_unused]] const auto _x_th_171 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_170);
    [[maybe_unused]] const auto _x_th_172 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_171);
    [[maybe_unused]] const auto _x_th_173 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m1lp"), _x_th_172);
    [[maybe_unused]] const auto _x_th_174 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{1}), _x_th_173);
    [[maybe_unused]] const auto _x_th_175 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_174);
    [[maybe_unused]] const auto _x_th_176 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_175);
    [[maybe_unused]] const auto _x_th_177 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_176);
    [[maybe_unused]] const auto _x_th_178 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_177);
    [[maybe_unused]] const auto _x_th_179 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m1lp"), _x_th_178);
    [[maybe_unused]] const auto _x_th_180 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_179);
    [[maybe_unused]] const auto _x_th_181 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m7"), _x_th_180);
    [[maybe_unused]] const auto _x_th_182 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{3}), _x_th_181);
    [[maybe_unused]] const auto _x_th_183 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_182);
    [[maybe_unused]] const auto _x_th_184 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{0}, int64_t{8}), _x_th_183);
    [[maybe_unused]] const auto _x_th_185 = al_cons(sexp(al_sym("lbl"), ".Lr5v_m7lp"), _x_th_184);
    [[maybe_unused]] const auto _x_th_186 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{2}, int64_t{4}), _x_th_185);
    [[maybe_unused]] const auto _x_th_187 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{1}, int64_t{8}), _x_th_186);
    [[maybe_unused]] const auto _x_th_188 = al_cons(xa_r5a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{1}), _x_th_187);
    [[maybe_unused]] const auto _x_th_189 = al_cons(xa_r5a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{1}), _x_th_188);
    [[maybe_unused]] const auto _x_th_190 = al_cons(sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{2}), _x_th_189);
    [[maybe_unused]] const auto _x_th_191 = al_cons(xa_r5a_r2(int64_t{3170893824LL}, int64_t{0}, int64_t{1}), _x_th_190);
    [[maybe_unused]] const auto _x_th_192 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_191);
    [[maybe_unused]] const auto _x_th_193 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{4}), _x_th_192);
    [[maybe_unused]] const auto _x_th_194 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{1}), _x_th_193);
    [[maybe_unused]] const auto _x_th_195 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr5v_m7lp"), _x_th_194);
    [[maybe_unused]] const auto _x_th_196 = al_cons(sexp(al_sym("b"), ".Lr5v_ret"), _x_th_195);
    [[maybe_unused]] const auto _x_th_197 = xa_r5a_vp8l_ext_onto(_x_th_196);
    [[maybe_unused]] const auto _x_th_198 = al_cons(sexp(al_sym("lbl"), ".Lr5v_zero"), _x_th_197);
    [[maybe_unused]] const auto _x_th_199 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_198);
    [[maybe_unused]] const auto _x_th_200 = al_cons(sexp(al_sym("lbl"), ".Lr5v_ret"), _x_th_199);
    [[maybe_unused]] const auto _x_th_201 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{16}), _x_th_200);
    [[maybe_unused]] const auto _x_th_202 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_201);
    return al_cons(sexp(al_sym("ret")), _x_th_202);
  }());
}

/// Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
/// Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
// local
[[nodiscard]] AlVal xa_r5a_idct8x8_ir(auto lbl) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{512}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-i"), int64_t{4}, int64_t{31}, int64_t{256}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("mov-rr"), int64_t{5}, int64_t{2}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{64}, int64_t{0}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("movz"), int64_t{8}, int64_t{0}, int64_t{0}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("lbl"), ".Lr5i_ld"), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{5}, int64_t{0}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{7}, int64_t{1024}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("orr-r"), int64_t{8}, int64_t{8}, int64_t{9}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("str-w"), int64_t{7}, int64_t{4}, int64_t{0}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("add-i"), int64_t{5}, int64_t{5}, int64_t{8}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{4}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("sub-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("cbnz"), int64_t{6}, ".Lr5i_ld"), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{11}, int64_t{63}), _x_th_15);
    return al_cons(sexp(al_sym("cbnz"), int64_t{8}, ".Lr5i_fail"), _x_th_16);
  }();
  const auto a1 = xa_r5a_idct_pass_onto(
    a0,
    ".Lr5i_p1",
    int64_t{256},
    int64_t{0},
    int64_t{1024},
    int64_t{11}
  );
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("lbl"), ".Lr5i_tr"), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{6}, int64_t{3}, int64_t{5}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{6}, int64_t{0}, int64_t{2}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ubfm"), int64_t{9}, int64_t{6}, int64_t{62}, int64_t{61}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{31}, int64_t{0}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{10}, int64_t{9}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ldr-w"), int64_t{11}, int64_t{10}, int64_t{0}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ubfm"), int64_t{12}, int64_t{8}, int64_t{61}, int64_t{60}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("add-r"), int64_t{12}, int64_t{12}, int64_t{7}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ubfm"), int64_t{12}, int64_t{12}, int64_t{62}, int64_t{61}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{31}, int64_t{256}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{10}, int64_t{12}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("str-w"), int64_t{11}, int64_t{10}, int64_t{0}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{64}), _x_th_16);
    return al_cons(sexp(al_sym("bcond"), "lo", ".Lr5i_tr"), _x_th_17);
  }();
  const auto a3 = xa_r5a_idct_pass_onto(
    a2,
    ".Lr5i_p2",
    int64_t{256},
    int64_t{0},
    int64_t{131072},
    int64_t{18}
  );
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a3;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{1}, int64_t{1}, int64_t{62}, int64_t{61}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("lbl"), ".Lr5i_st"), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{0}, int64_t{0}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("lbl"), ".Lr5i_stc"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{7}, int64_t{61}, int64_t{60}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{8}, int64_t{6}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{62}, int64_t{61}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{31}, int64_t{0}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("add-r"), int64_t{9}, int64_t{9}, int64_t{8}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ldr-w"), int64_t{10}, int64_t{9}, int64_t{0}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("sbfm"), int64_t{10}, int64_t{10}, int64_t{0}, int64_t{31}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{128}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{0}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5i_hi"), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{0}, int64_t{0}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("lbl"), ".Lr5i_hi"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{255}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "le", ".Lr5i_ok"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{255}, int64_t{0}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("lbl"), ".Lr5i_ok"), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("add-r"), int64_t{11}, int64_t{0}, int64_t{7}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("str-b"), int64_t{10}, int64_t{11}, int64_t{0}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{8}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5i_stc"), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{8}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5i_st"), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("b"), ".Lr5i_ret"), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("lbl"), ".Lr5i_fail"), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("lbl"), ".Lr5i_ret"), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{512}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_37);
    return al_cons(sexp(al_sym("ret")), _x_th_38);
  }());
}

/// Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s.
// local
[[nodiscard]] AlVal xa_r5a_dup_s4(auto vreg, auto c, auto acc) {
  const auto a0 = al_if((c >= int64_t{0}), [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, c, int64_t{0}), acc); }, [&]() { return al_cons(al_list(al_sym("movn"), int64_t{14}, ((int64_t{0} - c) - int64_t{1}), int64_t{0}), acc); });
  return al_cons(xa_r5a_r2(int64_t{1308888064}, vreg, int64_t{14}), a0);
}

/// Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14).
// local
[[nodiscard]] AlVal xa_r5a_s4_dot4(auto acc, auto dst, auto r0, auto c0, auto r1, auto c1, auto r2, auto c2, auto r3, auto c3) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{28}, c0, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("v-mul"), al_sym("s4"), dst, r0, int64_t{28}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_dup_s4(int64_t{28}, c1, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("v-mla"), al_sym("s4"), dst, r1, int64_t{28}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_dup_s4(int64_t{28}, c2, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("v-mla"), al_sym("s4"), dst, r2, int64_t{28}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_dup_s4(int64_t{28}, c3, _x_th_7);
  return al_cons(al_list(al_sym("v-mla"), al_sym("s4"), dst, r3, int64_t{28}), _x_th_8);
}

/// Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
/// Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
// local
[[nodiscard]] AlVal xa_r5a_idct_pass_onto(auto acc, auto pfx, auto in_off, auto out_off, auto bias, auto shift) {
  const auto sshr_base = (int64_t{1327498240} | al_shl(al_fx_sub(int64_t{32}, shift), int64_t{16}));
  const auto lhead = al_cat(pfx, "_h");
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("lbl"), lhead), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, in_off), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{6}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{7}, int64_t{0}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{7}, int64_t{32}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ldr-q"), int64_t{2}, int64_t{7}, int64_t{64}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ldr-q"), int64_t{3}, int64_t{7}, int64_t{96}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ldr-q"), int64_t{4}, int64_t{7}, int64_t{128}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("ldr-q"), int64_t{5}, int64_t{7}, int64_t{160}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ldr-q"), int64_t{6}, int64_t{7}, int64_t{192}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("ldr-q"), int64_t{7}, int64_t{7}, int64_t{224}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{16}, int64_t{0}, int64_t{4}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{17}, int64_t{0}, int64_t{4}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = xa_r5a_dup_s4(int64_t{28}, int64_t{8192}, _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{16}, int64_t{16}, int64_t{28}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{17}, int64_t{17}, int64_t{28}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = xa_r5a_dup_s4(int64_t{28}, int64_t{4433}, _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{18}, int64_t{2}, int64_t{28}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{19}, int64_t{6}, int64_t{28}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = xa_r5a_dup_s4(int64_t{28}, int64_t{-10704}, _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{18}, int64_t{6}, int64_t{28}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = xa_r5a_dup_s4(int64_t{28}, int64_t{10703}, _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{19}, int64_t{2}, int64_t{28}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{20}, int64_t{16}, int64_t{19}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{21}, int64_t{16}, int64_t{19}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{22}, int64_t{17}, int64_t{18}), _x_th_27);
    return al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{23}, int64_t{17}, int64_t{18}), _x_th_28);
  }();
  const auto a1 = xa_r5a_s4_dot4(
    a0,
    int64_t{24},
    int64_t{7},
    int64_t{-11363},
    int64_t{5},
    int64_t{9633},
    int64_t{3},
    int64_t{-6436},
    int64_t{1},
    int64_t{2260}
  );
  const auto a2 = xa_r5a_s4_dot4(
    a1,
    int64_t{25},
    int64_t{7},
    int64_t{9633},
    int64_t{5},
    int64_t{2261},
    int64_t{3},
    int64_t{-11362},
    int64_t{1},
    int64_t{6437}
  );
  const auto a3 = xa_r5a_s4_dot4(
    a2,
    int64_t{26},
    int64_t{7},
    int64_t{-6436},
    int64_t{5},
    int64_t{-11362},
    int64_t{3},
    int64_t{-2259},
    int64_t{1},
    int64_t{9633}
  );
  const auto a4 = xa_r5a_s4_dot4(
    a3,
    int64_t{27},
    int64_t{7},
    int64_t{2260},
    int64_t{5},
    int64_t{6437},
    int64_t{3},
    int64_t{9633},
    int64_t{1},
    int64_t{11363}
  );
  const auto a5 = [&]() -> AlVal {
    const auto b0 = al_if((bias <= int64_t{65535}), [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, bias, int64_t{0}), a4); }, [&]() { return al_cons(al_list(al_sym("movz"), int64_t{14}, al_shr(bias, int64_t{16}), int64_t{1}), a4); });
    [[maybe_unused]] const auto _x_th_1 = b0;
    [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r5a_r2(int64_t{1308888064}, int64_t{28}, int64_t{14}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{20}, int64_t{20}, int64_t{28}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{21}, int64_t{21}, int64_t{28}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{22}, int64_t{22}, int64_t{28}), _x_th_4);
    return al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{23}, int64_t{23}, int64_t{28}), _x_th_5);
  }();
  [[maybe_unused]] const auto _x_th_1 = a5;
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, out_off), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{6}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{0}, int64_t{20}, int64_t{27}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{0}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{0}, int64_t{20}, int64_t{27}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{224}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{0}, int64_t{22}, int64_t{26}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{32}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{0}, int64_t{22}, int64_t{26}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{192}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{0}, int64_t{23}, int64_t{25}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{64}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{0}, int64_t{23}, int64_t{25}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{160}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{0}, int64_t{21}, int64_t{24}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{96}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{0}, int64_t{21}, int64_t{24}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(xa_r5a_r2(sshr_base, int64_t{0}, int64_t{0}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{7}, int64_t{128}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{16}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{32}), _x_th_28);
  return al_cons(al_list(al_sym("bcond"), "lo", lhead), _x_th_29);
}

/// Emit one NEON 8-col (2 x 4-col) exact s4 FDCT pass from [sp+in-off] to [sp+out-off] (Pass 1 when p2=nil, Pass 2 when p2=t).
// local
[[nodiscard]] AlVal xa_r5a_fdct_pass_onto(auto acc, auto pfx, auto in_off, auto out_off, auto p2) {
  const auto bias = (al_truthy(p2) ? int64_t{16384} : int64_t{1024});
  const auto sh = (al_truthy(p2) ? int64_t{15} : int64_t{11});
  const auto sshr_ac = (int64_t{1327498240} | al_shl(al_fx_sub(int64_t{32}, sh), int64_t{16}));
  const auto sshr_2 = (int64_t{1327498240} | al_shl(int64_t{30}, int64_t{16}));
  const auto shl_2 = (int64_t{1327518720} | al_shl(int64_t{2}, int64_t{16}));
  const auto lhead = al_cat(pfx, "_h");
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("lbl"), lhead), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, in_off), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{6}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{7}, int64_t{0}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{7}, int64_t{32}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ldr-q"), int64_t{2}, int64_t{7}, int64_t{64}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ldr-q"), int64_t{3}, int64_t{7}, int64_t{96}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ldr-q"), int64_t{4}, int64_t{7}, int64_t{128}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("ldr-q"), int64_t{5}, int64_t{7}, int64_t{160}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ldr-q"), int64_t{6}, int64_t{7}, int64_t{192}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("ldr-q"), int64_t{7}, int64_t{7}, int64_t{224}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{16}, int64_t{0}, int64_t{7}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{20}, int64_t{0}, int64_t{7}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{17}, int64_t{1}, int64_t{6}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{21}, int64_t{1}, int64_t{6}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{18}, int64_t{2}, int64_t{5}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{22}, int64_t{2}, int64_t{5}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{19}, int64_t{3}, int64_t{4}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{23}, int64_t{3}, int64_t{4}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{0}, int64_t{16}, int64_t{19}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{1}, int64_t{16}, int64_t{19}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{2}, int64_t{17}, int64_t{18}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{3}, int64_t{17}, int64_t{18}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(al_list(al_sym("add-i"), int64_t{7}, int64_t{31}, out_off), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{6}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{4}, int64_t{0}, int64_t{2}), _x_th_27);
    return al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{5}, int64_t{0}, int64_t{2}), _x_th_28);
  }();
  const auto a1 = [&]() -> AlVal {
    if (al_truthy(p2)) {
      [[maybe_unused]] const auto _x_th_1 = a0;
      [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{28}, int64_t{2}, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{4}, int64_t{4}, int64_t{28}), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{5}, int64_t{5}, int64_t{28}), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r5a_r2(sshr_2, int64_t{4}, int64_t{4}), _x_th_4);
      return al_cons(xa_r5a_r2(sshr_2, int64_t{5}, int64_t{5}), _x_th_5);
    } else {
      [[maybe_unused]] const auto _x_th_1 = a0;
      [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r5a_r2(shl_2, int64_t{4}, int64_t{4}), _x_th_1);
      return al_cons(xa_r5a_r2(shl_2, int64_t{5}, int64_t{5}), _x_th_2);
    }
  }();
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("str-q"), int64_t{4}, int64_t{7}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("str-q"), int64_t{5}, int64_t{7}, int64_t{128}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_r5a_dup_s4(int64_t{28}, int64_t{4433}, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{4}, int64_t{3}, int64_t{28}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{5}, int64_t{1}, int64_t{28}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_r5a_dup_s4(int64_t{28}, int64_t{10703}, _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{4}, int64_t{1}, int64_t{28}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_r5a_dup_s4(int64_t{28}, int64_t{-10704}, _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{5}, int64_t{3}, int64_t{28}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_r5a_dup_s4(int64_t{28}, bias, _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{4}, int64_t{4}, int64_t{28}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{5}, int64_t{5}, int64_t{28}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r5a_r2(sshr_ac, int64_t{4}, int64_t{4}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r5a_r2(sshr_ac, int64_t{5}, int64_t{5}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("str-q"), int64_t{4}, int64_t{7}, int64_t{64}), _x_th_15);
    return al_cons(sexp(al_sym("str-q"), int64_t{5}, int64_t{7}, int64_t{192}), _x_th_16);
  }();
  const auto a3 = xa_r5a_s4_dot4(
    a2,
    int64_t{24},
    int64_t{23},
    int64_t{-11363},
    int64_t{22},
    int64_t{9633},
    int64_t{21},
    int64_t{-6436},
    int64_t{20},
    int64_t{2260}
  );
  const auto a4 = xa_r5a_s4_dot4(
    a3,
    int64_t{25},
    int64_t{23},
    int64_t{9633},
    int64_t{22},
    int64_t{2261},
    int64_t{21},
    int64_t{-11362},
    int64_t{20},
    int64_t{6437}
  );
  const auto a5 = xa_r5a_s4_dot4(
    a4,
    int64_t{26},
    int64_t{23},
    int64_t{-6436},
    int64_t{22},
    int64_t{-11362},
    int64_t{21},
    int64_t{-2259},
    int64_t{20},
    int64_t{9633}
  );
  const auto a6 = xa_r5a_s4_dot4(
    a5,
    int64_t{27},
    int64_t{23},
    int64_t{2260},
    int64_t{22},
    int64_t{6437},
    int64_t{21},
    int64_t{9633},
    int64_t{20},
    int64_t{11363}
  );
  [[maybe_unused]] const auto _x_th_1 = a6;
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{28}, bias, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{24}, int64_t{24}, int64_t{28}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r5a_r2(sshr_ac, int64_t{24}, int64_t{24}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("str-q"), int64_t{24}, int64_t{7}, int64_t{224}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{25}, int64_t{25}, int64_t{28}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r5a_r2(sshr_ac, int64_t{25}, int64_t{25}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("str-q"), int64_t{25}, int64_t{7}, int64_t{160}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{26}, int64_t{26}, int64_t{28}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r5a_r2(sshr_ac, int64_t{26}, int64_t{26}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("str-q"), int64_t{26}, int64_t{7}, int64_t{96}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{27}, int64_t{27}, int64_t{28}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r5a_r2(sshr_ac, int64_t{27}, int64_t{27}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("str-q"), int64_t{27}, int64_t{7}, int64_t{32}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{16}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{32}), _x_th_15);
  return al_cons(al_list(al_sym("bcond"), "lo", lhead), _x_th_16);
}

/// Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (zero divides, zero x16).
// local
[[nodiscard]] AlVal xa_r5a_fdct8x8_ir(auto lbl) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{512}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("lbl"), ".Lr5f_ldr"), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{0}, int64_t{0}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("lbl"), ".Lr5f_ldc"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{2}, int64_t{7}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ldr-b"), int64_t{9}, int64_t{8}, int64_t{0}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("sub-i"), int64_t{9}, int64_t{9}, int64_t{128}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ubfm"), int64_t{10}, int64_t{7}, int64_t{61}, int64_t{60}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{10}, int64_t{6}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ubfm"), int64_t{10}, int64_t{10}, int64_t{62}, int64_t{61}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{31}, int64_t{256}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("add-r"), int64_t{11}, int64_t{11}, int64_t{10}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("str-w"), int64_t{9}, int64_t{11}, int64_t{0}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{8}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5f_ldc"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("add-r"), int64_t{2}, int64_t{2}, int64_t{3}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{8}), _x_th_20);
    return al_cons(sexp(al_sym("bcond"), "lo", ".Lr5f_ldr"), _x_th_21);
  }();
  const auto a1 = xa_r5a_fdct_pass_onto(a0, ".Lr5f_p1", int64_t{256}, int64_t{0}, nullptr);
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("lbl"), ".Lr5f_tr"), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{6}, int64_t{3}, int64_t{5}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{6}, int64_t{0}, int64_t{2}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ubfm"), int64_t{9}, int64_t{6}, int64_t{62}, int64_t{61}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{31}, int64_t{0}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{10}, int64_t{9}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ldr-w"), int64_t{11}, int64_t{10}, int64_t{0}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ubfm"), int64_t{12}, int64_t{8}, int64_t{61}, int64_t{60}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("add-r"), int64_t{12}, int64_t{12}, int64_t{7}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ubfm"), int64_t{12}, int64_t{12}, int64_t{62}, int64_t{61}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{31}, int64_t{256}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{10}, int64_t{12}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("str-w"), int64_t{11}, int64_t{10}, int64_t{0}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{64}), _x_th_16);
    return al_cons(sexp(al_sym("bcond"), "lo", ".Lr5f_tr"), _x_th_17);
  }();
  const auto a3 = xa_r5a_fdct_pass_onto(a2, ".Lr5f_p2", int64_t{256}, int64_t{0}, true);
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a3;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{1}, int64_t{1}, int64_t{61}, int64_t{60}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-r"), int64_t{1}, int64_t{0}, int64_t{1}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("movz"), int64_t{15}, int64_t{0}, int64_t{0}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("lbl"), ".Lr5f_q"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{6}, int64_t{62}, int64_t{61}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{31}, int64_t{0}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{8}, int64_t{7}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ldr-w"), int64_t{9}, int64_t{8}, int64_t{0}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("sbfm"), int64_t{9}, int64_t{9}, int64_t{0}, int64_t{31}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{6}, int64_t{61}, int64_t{60}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{4}, int64_t{7}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("ldr-x"), int64_t{10}, int64_t{8}, int64_t{0}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{0}, int64_t{0}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{0}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5f_pos"), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("sub-r"), int64_t{9}, int64_t{31}, int64_t{9}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{1}, int64_t{0}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("lbl"), ".Lr5f_pos"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("ubfm"), int64_t{12}, int64_t{10}, int64_t{62}, int64_t{61}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("add-r"), int64_t{9}, int64_t{9}, int64_t{12}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("ubfm"), int64_t{9}, int64_t{9}, int64_t{3}, int64_t{63}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("add-r"), int64_t{12}, int64_t{5}, int64_t{12}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("ldr-w"), int64_t{12}, int64_t{12}, int64_t{0}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("mul"), int64_t{9}, int64_t{9}, int64_t{12}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("ubfm"), int64_t{9}, int64_t{9}, int64_t{24}, int64_t{63}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("cbz"), int64_t{11}, ".Lr5f_sgn"), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("sub-r"), int64_t{9}, int64_t{31}, int64_t{9}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("lbl"), ".Lr5f_sgn"), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("ubfm"), int64_t{12}, int64_t{6}, int64_t{3}, int64_t{5}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("ubfm"), int64_t{13}, int64_t{6}, int64_t{0}, int64_t{2}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{12}, int64_t{13}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{7}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("bcond"), "gt", ".Lr5f_hi"), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{14}, int64_t{1}), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("mul"), int64_t{7}, int64_t{14}, int64_t{7}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{1}, int64_t{63}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("ubfm"), int64_t{10}, int64_t{14}, int64_t{0}, int64_t{0}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("cbnz"), int64_t{10}, ".Lr5f_lo1"), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{13}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("b"), ".Lr5f_zok"), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("lbl"), ".Lr5f_lo1"), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{12}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("b"), ".Lr5f_zok"), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("lbl"), ".Lr5f_hi"), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{14}, int64_t{0}), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{7}, int64_t{14}), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{7}, int64_t{1}), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{7}, int64_t{2}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("mul"), int64_t{8}, int64_t{8}, int64_t{10}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{1}, int64_t{63}), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{64}, int64_t{0}), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{7}, int64_t{8}), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("sub-i"), int64_t{10}, int64_t{14}, int64_t{7}), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{14}, int64_t{0}, int64_t{0}), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("cbnz"), int64_t{8}, ".Lr5f_hi1"), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("sub-r"), int64_t{13}, int64_t{13}, int64_t{10}), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{13}), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("b"), ".Lr5f_zok"), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("lbl"), ".Lr5f_hi1"), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("sub-r"), int64_t{12}, int64_t{12}, int64_t{10}), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{12}), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("lbl"), ".Lr5f_zok"), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{7}, int64_t{61}, int64_t{60}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{1}, int64_t{8}), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("str-x"), int64_t{9}, int64_t{8}, int64_t{0}), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("cbz"), int64_t{9}, ".Lr5f_nq"), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("cmp-r"), int64_t{7}, int64_t{15}), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("bcond"), "le", ".Lr5f_nq"), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("mov-rr"), int64_t{15}, int64_t{7}), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("lbl"), ".Lr5f_nq"), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{64}), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5f_q"), _x_th_74);
    [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("str-x"), int64_t{15}, int64_t{0}, int64_t{0}), _x_th_75);
    [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{512}), _x_th_76);
    [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_77);
    [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_78);
    return al_cons(sexp(al_sym("ret")), _x_th_79);
  }());
}

/// Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub.
// local
[[nodiscard]] AlVal xa_r5a_lpf_apply(auto r, auto d, auto add_p, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("v-eor"), al_sym("b16"), r, r, int64_t{29}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r5a_r3((al_truthy(add_p) ? int64_t{1310723072} : int64_t{1310731264}), r, r, d), _x_th_2);
  return al_cons(al_list(al_sym("v-eor"), al_sym("b16"), r, r, int64_t{29}), _x_th_3);
}

/// Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
// local
[[nodiscard]] AlVal xa_r5a_lpf_mb_delta(auto fac, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("movz"), int64_t{14}, fac, int64_t{0}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r5a_r2(int64_t{1308756992}, int64_t{28}, int64_t{14}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r5a_r3(int64_t{1314954240}, int64_t{20}, int64_t{18}, int64_t{28}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r5a_r3(int64_t{1314954240}, int64_t{28}, int64_t{19}, int64_t{28}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{20}, int64_t{20}, int64_t{21}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{28}, int64_t{28}, int64_t{21}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r5a_r2(int64_t{1327039488}, int64_t{20}, int64_t{20}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r5a_r2(int64_t{1327039488}, int64_t{28}, int64_t{28}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r5a_r2(int64_t{237062144}, int64_t{20}, int64_t{20}), _x_th_9);
  return al_cons(xa_r5a_r2(int64_t{1310803968}, int64_t{20}, int64_t{28}), _x_th_10);
}

/// Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits).
// local
[[nodiscard]] AlVal xa_r5a_lpf_tr8x8(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r5a_r3(int64_t{1308633088}, int64_t{16}, int64_t{0}, int64_t{1}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r5a_r3(int64_t{1308649472}, int64_t{17}, int64_t{0}, int64_t{1}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r5a_r3(int64_t{1308633088}, int64_t{18}, int64_t{2}, int64_t{3}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r5a_r3(int64_t{1308649472}, int64_t{19}, int64_t{2}, int64_t{3}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r5a_r3(int64_t{1308633088}, int64_t{20}, int64_t{4}, int64_t{5}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r5a_r3(int64_t{1308649472}, int64_t{21}, int64_t{4}, int64_t{5}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r5a_r3(int64_t{1308633088}, int64_t{22}, int64_t{6}, int64_t{7}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r5a_r3(int64_t{1308649472}, int64_t{23}, int64_t{6}, int64_t{7}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r5a_r3(int64_t{1312827392}, int64_t{0}, int64_t{16}, int64_t{18}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r5a_r3(int64_t{1312843776}, int64_t{2}, int64_t{16}, int64_t{18}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r5a_r3(int64_t{1312827392}, int64_t{1}, int64_t{17}, int64_t{19}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r5a_r3(int64_t{1312843776}, int64_t{3}, int64_t{17}, int64_t{19}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r5a_r3(int64_t{1312827392}, int64_t{4}, int64_t{20}, int64_t{22}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r5a_r3(int64_t{1312843776}, int64_t{6}, int64_t{20}, int64_t{22}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(xa_r5a_r3(int64_t{1312827392}, int64_t{5}, int64_t{21}, int64_t{23}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(xa_r5a_r3(int64_t{1312843776}, int64_t{7}, int64_t{21}, int64_t{23}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r5a_r3(int64_t{1317021696}, int64_t{16}, int64_t{0}, int64_t{4}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r5a_r3(int64_t{1317038080}, int64_t{20}, int64_t{0}, int64_t{4}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r5a_r3(int64_t{1317021696}, int64_t{17}, int64_t{1}, int64_t{5}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r5a_r3(int64_t{1317038080}, int64_t{21}, int64_t{1}, int64_t{5}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(xa_r5a_r3(int64_t{1317021696}, int64_t{18}, int64_t{2}, int64_t{6}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(xa_r5a_r3(int64_t{1317038080}, int64_t{22}, int64_t{2}, int64_t{6}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(xa_r5a_r3(int64_t{1317021696}, int64_t{19}, int64_t{3}, int64_t{7}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(xa_r5a_r3(int64_t{1317038080}, int64_t{23}, int64_t{3}, int64_t{7}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("v-mov"), int64_t{0}, int64_t{16}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("v-mov"), int64_t{1}, int64_t{17}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("v-mov"), int64_t{2}, int64_t{18}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("v-mov"), int64_t{3}, int64_t{19}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("v-mov"), int64_t{4}, int64_t{20}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("v-mov"), int64_t{5}, int64_t{21}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("v-mov"), int64_t{6}, int64_t{22}), _x_th_31);
  return al_cons(sexp(al_sym("v-mov"), int64_t{7}, int64_t{23}), _x_th_32);
}

/// Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16.
// local
[[nodiscard]] AlVal xa_r5a_lpf_mask8(auto eight_only, auto l8, auto acc) {
  if (al_truthy(eight_only)) {
    return al_cons(xa_r5a_r3(int64_t{1321216000}, int64_t{25}, int64_t{25}, int64_t{30}), acc);
  } else {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cmp-i"), int64_t{4}, int64_t{16}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("bcond"), "eq", l8), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r5a_r3(int64_t{1321216000}, int64_t{25}, int64_t{25}, int64_t{30}), _x_th_3);
    return al_cons(al_list(al_sym("lbl"), l8), _x_th_4);
  }
}

/// Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
/// Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
// local
[[nodiscard]] AlVal xa_r5a_lpf_core(auto pfx, auto lskip, auto eight_only, auto acc) {
  const auto l8 = al_cat(pfx, "_8");
  const auto lin = al_cat(pfx, "_in");
  const auto ldone = al_cat(pfx, "_dn");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("v-movi0"), int64_t{30}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{128}, int64_t{0}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r5a_r2(int64_t{1308691456}, int64_t{29}, int64_t{14}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{16}, int64_t{2}, int64_t{3}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{17}, int64_t{4}, int64_t{5}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r5a_r3(int64_t{1847616512}, int64_t{18}, int64_t{16}, int64_t{17}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r5a_r2(int64_t{1308691456}, int64_t{28}, int64_t{8}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r5a_r3(int64_t{1847602176}, int64_t{24}, int64_t{18}, int64_t{28}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("v-cmeq"), al_sym("b16"), int64_t{24}, int64_t{24}, int64_t{30}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("v-cmeq"), al_sym("b16"), int64_t{28}, int64_t{30}, int64_t{30}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("v-eor"), al_sym("b16"), int64_t{24}, int64_t{24}, int64_t{28}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{16}, int64_t{1}, int64_t{2}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r5a_r3(int64_t{1847616512}, int64_t{18}, int64_t{18}, int64_t{16}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{16}, int64_t{5}, int64_t{6}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(xa_r5a_r3(int64_t{1847616512}, int64_t{18}, int64_t{18}, int64_t{16}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{16}, int64_t{0}, int64_t{1}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r5a_r3(int64_t{1847616512}, int64_t{18}, int64_t{18}, int64_t{16}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{16}, int64_t{6}, int64_t{7}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r5a_r3(int64_t{1847616512}, int64_t{18}, int64_t{18}, int64_t{16}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r5a_r2(int64_t{1308691456}, int64_t{28}, int64_t{5}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(xa_r5a_r3(int64_t{1847602176}, int64_t{25}, int64_t{18}, int64_t{28}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("v-cmeq"), al_sym("b16"), int64_t{25}, int64_t{25}, int64_t{30}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{16}, int64_t{3}, int64_t{4}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(xa_r5a_r3(int64_t{1847620608}, int64_t{17}, int64_t{2}, int64_t{5}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("add-i"), int64_t{14}, int64_t{6}, int64_t{1}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(xa_r5a_r2(int64_t{1308756992}, int64_t{28}, int64_t{14}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{18}, int64_t{16}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{19}, int64_t{17}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(xa_r5a_r2(int64_t{1326601216}, int64_t{18}, int64_t{18}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{18}, int64_t{18}, int64_t{19}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(xa_r5a_r3(int64_t{1314927616}, int64_t{20}, int64_t{28}, int64_t{18}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(xa_r5a_r2(int64_t{1862837248}, int64_t{18}, int64_t{16}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(xa_r5a_r2(int64_t{1862837248}, int64_t{19}, int64_t{17}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(xa_r5a_r2(int64_t{1326601216}, int64_t{18}, int64_t{18}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{18}, int64_t{18}, int64_t{19}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(xa_r5a_r3(int64_t{1314927616}, int64_t{21}, int64_t{28}, int64_t{18}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(xa_r5a_r2(int64_t{237062144}, int64_t{26}, int64_t{20}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(xa_r5a_r2(int64_t{1310803968}, int64_t{26}, int64_t{21}), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("v-and"), al_sym("b16"), int64_t{25}, int64_t{25}, int64_t{26}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = xa_r5a_lpf_mask8(eight_only, l8, _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(xa_r5a_r2(int64_t{1848682496}, int64_t{28}, int64_t{25}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("v-umov-s"), int64_t{14}, int64_t{28}, int64_t{0}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(al_list(al_sym("cbz"), int64_t{14}, lskip), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(xa_r5a_r3(int64_t{1314921472}, int64_t{26}, int64_t{25}, int64_t{24}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(xa_r5a_r2(int64_t{1848682496}, int64_t{28}, int64_t{26}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("v-umov-s"), int64_t{12}, int64_t{28}, int64_t{0}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("v-eor"), al_sym("b16"), int64_t{18}, int64_t{2}, int64_t{29}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("v-eor"), al_sym("b16"), int64_t{19}, int64_t{5}, int64_t{29}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(xa_r5a_r3(int64_t{1310731264}, int64_t{20}, int64_t{18}, int64_t{19}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(xa_r5a_r2(int64_t{252224512}, int64_t{18}, int64_t{20}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(xa_r5a_r2(int64_t{1325966336}, int64_t{19}, int64_t{20}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{3}, int64_t{0}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(xa_r5a_r2(int64_t{1308756992}, int64_t{28}, int64_t{14}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{16}, int64_t{4}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(xa_r5a_r2(int64_t{789095424}, int64_t{20}, int64_t{3}), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{16}, int64_t{16}, int64_t{20}), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(xa_r5a_r3(int64_t{1314954240}, int64_t{16}, int64_t{16}, int64_t{28}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(xa_r5a_r2(int64_t{1862837248}, int64_t{17}, int64_t{4}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(xa_r5a_r2(int64_t{1862837248}, int64_t{20}, int64_t{3}), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{17}, int64_t{17}, int64_t{20}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(xa_r5a_r3(int64_t{1314954240}, int64_t{17}, int64_t{17}, int64_t{28}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{18}, int64_t{18}, int64_t{16}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{19}, int64_t{19}, int64_t{17}), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(xa_r5a_r2(int64_t{237062144}, int64_t{27}, int64_t{18}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(xa_r5a_r2(int64_t{1310803968}, int64_t{27}, int64_t{19}), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("v-and"), al_sym("b16"), int64_t{27}, int64_t{27}, int64_t{25}), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{4}, int64_t{0}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(xa_r5a_r2(int64_t{1308691456}, int64_t{28}, int64_t{14}), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(xa_r5a_r3(int64_t{1310723072}, int64_t{22}, int64_t{27}, int64_t{28}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(xa_r5a_r2(int64_t{1326253056}, int64_t{22}, int64_t{22}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{3}, int64_t{0}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(xa_r5a_r2(int64_t{1308691456}, int64_t{28}, int64_t{14}), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(xa_r5a_r3(int64_t{1310723072}, int64_t{23}, int64_t{27}, int64_t{28}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(xa_r5a_r2(int64_t{1326253056}, int64_t{23}, int64_t{23}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(al_list(al_sym("cbz"), int64_t{10}, lin), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(xa_r5a_r3(int64_t{1314921472}, int64_t{26}, int64_t{27}, int64_t{24}), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(xa_r5a_r2(int64_t{252224512}, int64_t{18}, int64_t{26}), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(xa_r5a_r2(int64_t{1325966336}, int64_t{19}, int64_t{26}), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{63}, int64_t{0}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(xa_r5a_r2(int64_t{1308756992}, int64_t{21}, int64_t{14}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = xa_r5a_lpf_mb_delta(int64_t{27}, _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("v-mov"), int64_t{28}, int64_t{24}), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("v-bsl"), al_sym("b16"), int64_t{28}, int64_t{23}, int64_t{20}), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = xa_r5a_lpf_apply(int64_t{3}, int64_t{28}, true, _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("v-mov"), int64_t{28}, int64_t{24}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("v-bsl"), al_sym("b16"), int64_t{28}, int64_t{22}, int64_t{20}), _x_th_86);
  [[maybe_unused]] const auto _x_th_88 = xa_r5a_lpf_apply(int64_t{4}, int64_t{28}, nullptr, _x_th_87);
  [[maybe_unused]] const auto _x_th_89 = al_cons(al_list(al_sym("cbz"), int64_t{12}, ldone), _x_th_88);
  [[maybe_unused]] const auto _x_th_90 = xa_r5a_lpf_mb_delta(int64_t{18}, _x_th_89);
  [[maybe_unused]] const auto _x_th_91 = xa_r5a_lpf_apply(int64_t{2}, int64_t{20}, true, _x_th_90);
  [[maybe_unused]] const auto _x_th_92 = xa_r5a_lpf_apply(int64_t{5}, int64_t{20}, nullptr, _x_th_91);
  [[maybe_unused]] const auto _x_th_93 = xa_r5a_lpf_mb_delta(int64_t{9}, _x_th_92);
  [[maybe_unused]] const auto _x_th_94 = xa_r5a_lpf_apply(int64_t{1}, int64_t{20}, true, _x_th_93);
  [[maybe_unused]] const auto _x_th_95 = xa_r5a_lpf_apply(int64_t{6}, int64_t{20}, nullptr, _x_th_94);
  [[maybe_unused]] const auto _x_th_96 = al_cons(al_list(al_sym("b"), ldone), _x_th_95);
  [[maybe_unused]] const auto _x_th_97 = al_cons(al_list(al_sym("lbl"), lin), _x_th_96);
  [[maybe_unused]] const auto _x_th_98 = al_cons(xa_r5a_r2(int64_t{237062144}, int64_t{27}, int64_t{16}), _x_th_97);
  [[maybe_unused]] const auto _x_th_99 = al_cons(xa_r5a_r2(int64_t{1310803968}, int64_t{27}, int64_t{17}), _x_th_98);
  [[maybe_unused]] const auto _x_th_100 = al_cons(sexp(al_sym("v-and"), al_sym("b16"), int64_t{27}, int64_t{27}, int64_t{26}), _x_th_99);
  [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{4}, int64_t{0}), _x_th_100);
  [[maybe_unused]] const auto _x_th_102 = al_cons(xa_r5a_r2(int64_t{1308691456}, int64_t{28}, int64_t{14}), _x_th_101);
  [[maybe_unused]] const auto _x_th_103 = al_cons(xa_r5a_r3(int64_t{1310723072}, int64_t{20}, int64_t{27}, int64_t{28}), _x_th_102);
  [[maybe_unused]] const auto _x_th_104 = al_cons(xa_r5a_r2(int64_t{1326253056}, int64_t{20}, int64_t{20}), _x_th_103);
  [[maybe_unused]] const auto _x_th_105 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{3}, int64_t{0}), _x_th_104);
  [[maybe_unused]] const auto _x_th_106 = al_cons(xa_r5a_r2(int64_t{1308691456}, int64_t{28}, int64_t{14}), _x_th_105);
  [[maybe_unused]] const auto _x_th_107 = al_cons(xa_r5a_r3(int64_t{1310723072}, int64_t{21}, int64_t{27}, int64_t{28}), _x_th_106);
  [[maybe_unused]] const auto _x_th_108 = al_cons(xa_r5a_r2(int64_t{1326253056}, int64_t{21}, int64_t{21}), _x_th_107);
  [[maybe_unused]] const auto _x_th_109 = al_cons(sexp(al_sym("v-mov"), int64_t{28}, int64_t{24}), _x_th_108);
  [[maybe_unused]] const auto _x_th_110 = al_cons(sexp(al_sym("v-bsl"), al_sym("b16"), int64_t{28}, int64_t{23}, int64_t{21}), _x_th_109);
  [[maybe_unused]] const auto _x_th_111 = xa_r5a_lpf_apply(int64_t{3}, int64_t{28}, true, _x_th_110);
  [[maybe_unused]] const auto _x_th_112 = al_cons(sexp(al_sym("v-mov"), int64_t{28}, int64_t{24}), _x_th_111);
  [[maybe_unused]] const auto _x_th_113 = al_cons(sexp(al_sym("v-bsl"), al_sym("b16"), int64_t{28}, int64_t{22}, int64_t{20}), _x_th_112);
  [[maybe_unused]] const auto _x_th_114 = xa_r5a_lpf_apply(int64_t{4}, int64_t{28}, nullptr, _x_th_113);
  [[maybe_unused]] const auto _x_th_115 = al_cons(al_list(al_sym("cbz"), int64_t{12}, ldone), _x_th_114);
  [[maybe_unused]] const auto _x_th_116 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{1}, int64_t{0}), _x_th_115);
  [[maybe_unused]] const auto _x_th_117 = al_cons(xa_r5a_r2(int64_t{1308756992}, int64_t{28}, int64_t{14}), _x_th_116);
  [[maybe_unused]] const auto _x_th_118 = al_cons(xa_r5a_r2(int64_t{252224512}, int64_t{18}, int64_t{20}), _x_th_117);
  [[maybe_unused]] const auto _x_th_119 = al_cons(xa_r5a_r2(int64_t{1325966336}, int64_t{19}, int64_t{20}), _x_th_118);
  [[maybe_unused]] const auto _x_th_120 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{18}, int64_t{18}, int64_t{28}), _x_th_119);
  [[maybe_unused]] const auto _x_th_121 = al_cons(sexp(al_sym("v-add"), al_sym("h8"), int64_t{19}, int64_t{19}, int64_t{28}), _x_th_120);
  [[maybe_unused]] const auto _x_th_122 = al_cons(xa_r5a_r2(int64_t{1327432704}, int64_t{18}, int64_t{18}), _x_th_121);
  [[maybe_unused]] const auto _x_th_123 = al_cons(xa_r5a_r2(int64_t{1327432704}, int64_t{19}, int64_t{19}), _x_th_122);
  [[maybe_unused]] const auto _x_th_124 = al_cons(xa_r5a_r2(int64_t{237062144}, int64_t{20}, int64_t{18}), _x_th_123);
  [[maybe_unused]] const auto _x_th_125 = al_cons(xa_r5a_r2(int64_t{1310803968}, int64_t{20}, int64_t{19}), _x_th_124);
  [[maybe_unused]] const auto _x_th_126 = xa_r5a_lpf_apply(int64_t{2}, int64_t{20}, true, _x_th_125);
  [[maybe_unused]] const auto _x_th_127 = xa_r5a_lpf_apply(int64_t{5}, int64_t{20}, nullptr, _x_th_126);
  return al_cons(al_list(al_sym("lbl"), ldone), _x_th_127);
}

/// Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B).
// local
[[nodiscard]] AlVal xa_r5a_lpf_vst_loop(auto r, auto kind, auto acc) {
  if (r >= int64_t{8}) {
    return acc;
  } else {
    const auto a0 = al_cons(xa_r5a_r2(int64_t{1309162496}, int64_t{14}, r), acc);
    return xa_r5a_lpf_vst_loop(
      (r + int64_t{1}),
      kind,
      [&]() -> AlVal {
        if (kind == int64_t{0}) {
          [[maybe_unused]] const auto _x_th_1 = a0;
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{14}, int64_t{24}, int64_t{63}), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("sub-i"), int64_t{13}, int64_t{7}, int64_t{1}), _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-h"), int64_t{14}, int64_t{13}, int64_t{0}), _x_th_3);
          return al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_4);
        } else if (kind == int64_t{1}) {
          [[maybe_unused]] const auto _x_th_1 = a0;
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{14}, int64_t{16}, int64_t{63}), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("sub-i"), int64_t{13}, int64_t{7}, int64_t{2}), _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-w"), int64_t{14}, int64_t{13}, int64_t{0}), _x_th_3);
          return al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_4);
        } else {
          [[maybe_unused]] const auto _x_th_1 = a0;
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{14}, int64_t{8}, int64_t{63}), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("sub-i"), int64_t{13}, int64_t{7}, int64_t{3}), _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-w"), int64_t{14}, int64_t{13}, int64_t{0}), _x_th_3);
          [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{14}, int64_t{32}, int64_t{63}), _x_th_4);
          [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("add-i"), int64_t{13}, int64_t{7}, int64_t{1}), _x_th_5);
          [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("str-h"), int64_t{14}, int64_t{13}, int64_t{0}), _x_th_6);
          return al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_7);
        }
      }()
    );
  }
}

/// Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (full NEON H-16/H-8/V-16/V-8, zero x16).
// local
[[nodiscard]] AlVal xa_r5a_vp8_lpf_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{4}, int64_t{0}, int64_t{4}, int64_t{11}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{3}, int64_t{8}, int64_t{15}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{3}, int64_t{16}, int64_t{23}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{63}, int64_t{62}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{3}, int64_t{0}, int64_t{7}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{3}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{0}, int64_t{0}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{2}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5l_m0"), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{1}, int64_t{0}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("lbl"), ".Lr5l_m0"), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("ubfm"), int64_t{9}, int64_t{0}, int64_t{0}, int64_t{0}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("cbnz"), int64_t{9}, ".Lr5l_v"), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{1}, int64_t{2}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("cmp-i"), int64_t{4}, int64_t{16}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5l_h8ld"), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{7}, int64_t{0}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{7}, int64_t{0}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("ldr-q"), int64_t{2}, int64_t{7}, int64_t{0}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("ldr-q"), int64_t{3}, int64_t{7}, int64_t{0}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("ldr-q"), int64_t{4}, int64_t{7}, int64_t{0}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("ldr-q"), int64_t{5}, int64_t{7}, int64_t{0}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("ldr-q"), int64_t{6}, int64_t{7}, int64_t{0}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("ldr-q"), int64_t{7}, int64_t{7}, int64_t{0}), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("b"), ".Lr5l_hcore"), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("lbl"), ".Lr5l_h8ld"), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{0}, int64_t{7}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{1}, int64_t{7}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{2}, int64_t{7}), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{3}, int64_t{7}), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{4}, int64_t{7}), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{5}, int64_t{7}), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{6}, int64_t{7}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{7}, int64_t{7}), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("lbl"), ".Lr5l_hcore"), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = xa_r5a_lpf_core(".Lr5l_h", ".Lr5l_ret", nullptr, _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{1}, int64_t{2}), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("sub-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("cmp-i"), int64_t{4}, int64_t{16}), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5l_h8st"), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("cbz"), int64_t{12}, ".Lr5l_h16hev"), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("cbz"), int64_t{10}, ".Lr5l_h16in"), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("str-q"), int64_t{1}, int64_t{7}, int64_t{0}), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("lbl"), ".Lr5l_h16in"), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("str-q"), int64_t{2}, int64_t{7}, int64_t{0}), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("str-q"), int64_t{3}, int64_t{7}, int64_t{0}), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("str-q"), int64_t{4}, int64_t{7}, int64_t{0}), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("str-q"), int64_t{5}, int64_t{7}, int64_t{0}), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("cbz"), int64_t{10}, ".Lr5l_ret"), _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("str-q"), int64_t{6}, int64_t{7}, int64_t{0}), _x_th_74);
    [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("b"), ".Lr5l_ret"), _x_th_75);
    [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("lbl"), ".Lr5l_h16hev"), _x_th_76);
    [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_77);
    [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_78);
    [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("str-q"), int64_t{3}, int64_t{7}, int64_t{0}), _x_th_79);
    [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_80);
    [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("str-q"), int64_t{4}, int64_t{7}, int64_t{0}), _x_th_81);
    [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("b"), ".Lr5l_ret"), _x_th_82);
    [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("lbl"), ".Lr5l_h8st"), _x_th_83);
    [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("cbz"), int64_t{12}, ".Lr5l_h8hev"), _x_th_84);
    [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("cbz"), int64_t{10}, ".Lr5l_h8in"), _x_th_85);
    [[maybe_unused]] const auto _x_th_87 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{1}, int64_t{7}), _x_th_86);
    [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("lbl"), ".Lr5l_h8in"), _x_th_87);
    [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_88);
    [[maybe_unused]] const auto _x_th_90 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{2}, int64_t{7}), _x_th_89);
    [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_90);
    [[maybe_unused]] const auto _x_th_92 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{3}, int64_t{7}), _x_th_91);
    [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_92);
    [[maybe_unused]] const auto _x_th_94 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{4}, int64_t{7}), _x_th_93);
    [[maybe_unused]] const auto _x_th_95 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_94);
    [[maybe_unused]] const auto _x_th_96 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{5}, int64_t{7}), _x_th_95);
    [[maybe_unused]] const auto _x_th_97 = al_cons(sexp(al_sym("cbz"), int64_t{10}, ".Lr5l_ret"), _x_th_96);
    [[maybe_unused]] const auto _x_th_98 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_97);
    [[maybe_unused]] const auto _x_th_99 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{6}, int64_t{7}), _x_th_98);
    [[maybe_unused]] const auto _x_th_100 = al_cons(sexp(al_sym("b"), ".Lr5l_ret"), _x_th_99);
    [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("lbl"), ".Lr5l_h8hev"), _x_th_100);
    [[maybe_unused]] const auto _x_th_102 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_101);
    [[maybe_unused]] const auto _x_th_103 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_102);
    [[maybe_unused]] const auto _x_th_104 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{3}, int64_t{7}), _x_th_103);
    [[maybe_unused]] const auto _x_th_105 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_104);
    [[maybe_unused]] const auto _x_th_106 = al_cons(xa_r5a_r2(int64_t{4244635648LL}, int64_t{4}, int64_t{7}), _x_th_105);
    [[maybe_unused]] const auto _x_th_107 = al_cons(sexp(al_sym("b"), ".Lr5l_ret"), _x_th_106);
    [[maybe_unused]] const auto _x_th_108 = al_cons(sexp(al_sym("lbl"), ".Lr5l_v"), _x_th_107);
    [[maybe_unused]] const auto _x_th_109 = al_cons(sexp(al_sym("ubfm"), int64_t{11}, int64_t{4}, int64_t{3}, int64_t{63}), _x_th_108);
    [[maybe_unused]] const auto _x_th_110 = al_cons(sexp(al_sym("lbl"), ".Lr5l_vlp"), _x_th_109);
    [[maybe_unused]] const auto _x_th_111 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{1}, int64_t{4}), _x_th_110);
    [[maybe_unused]] const auto _x_th_112 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{0}, int64_t{7}), _x_th_111);
    [[maybe_unused]] const auto _x_th_113 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_112);
    [[maybe_unused]] const auto _x_th_114 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{1}, int64_t{7}), _x_th_113);
    [[maybe_unused]] const auto _x_th_115 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_114);
    [[maybe_unused]] const auto _x_th_116 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{2}, int64_t{7}), _x_th_115);
    [[maybe_unused]] const auto _x_th_117 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_116);
    [[maybe_unused]] const auto _x_th_118 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{3}, int64_t{7}), _x_th_117);
    [[maybe_unused]] const auto _x_th_119 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_118);
    [[maybe_unused]] const auto _x_th_120 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{4}, int64_t{7}), _x_th_119);
    [[maybe_unused]] const auto _x_th_121 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_120);
    [[maybe_unused]] const auto _x_th_122 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{5}, int64_t{7}), _x_th_121);
    [[maybe_unused]] const auto _x_th_123 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_122);
    [[maybe_unused]] const auto _x_th_124 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{6}, int64_t{7}), _x_th_123);
    [[maybe_unused]] const auto _x_th_125 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_124);
    [[maybe_unused]] const auto _x_th_126 = al_cons(xa_r5a_r2(int64_t{4248829952LL}, int64_t{7}, int64_t{7}), _x_th_125);
    [[maybe_unused]] const auto _x_th_127 = xa_r5a_lpf_tr8x8(_x_th_126);
    [[maybe_unused]] const auto _x_th_128 = xa_r5a_lpf_core(".Lr5l_v", ".Lr5l_vnxt", true, _x_th_127);
    [[maybe_unused]] const auto _x_th_129 = xa_r5a_lpf_tr8x8(_x_th_128);
    [[maybe_unused]] const auto _x_th_130 = al_cons(sexp(al_sym("mov-rr"), int64_t{7}, int64_t{1}), _x_th_129);
    [[maybe_unused]] const auto _x_th_131 = al_cons(sexp(al_sym("cbz"), int64_t{12}, ".Lr5l_vhev"), _x_th_130);
    [[maybe_unused]] const auto _x_th_132 = al_cons(sexp(al_sym("cbz"), int64_t{10}, ".Lr5l_vin"), _x_th_131);
    [[maybe_unused]] const auto _x_th_133 = xa_r5a_lpf_vst_loop(int64_t{0}, int64_t{2}, _x_th_132);
    [[maybe_unused]] const auto _x_th_134 = al_cons(sexp(al_sym("b"), ".Lr5l_vnxt"), _x_th_133);
    [[maybe_unused]] const auto _x_th_135 = al_cons(sexp(al_sym("lbl"), ".Lr5l_vin"), _x_th_134);
    [[maybe_unused]] const auto _x_th_136 = xa_r5a_lpf_vst_loop(int64_t{0}, int64_t{1}, _x_th_135);
    [[maybe_unused]] const auto _x_th_137 = al_cons(sexp(al_sym("b"), ".Lr5l_vnxt"), _x_th_136);
    [[maybe_unused]] const auto _x_th_138 = al_cons(sexp(al_sym("lbl"), ".Lr5l_vhev"), _x_th_137);
    [[maybe_unused]] const auto _x_th_139 = xa_r5a_lpf_vst_loop(int64_t{0}, int64_t{0}, _x_th_138);
    [[maybe_unused]] const auto _x_th_140 = al_cons(sexp(al_sym("lbl"), ".Lr5l_vnxt"), _x_th_139);
    [[maybe_unused]] const auto _x_th_141 = al_cons(sexp(al_sym("sub-i"), int64_t{11}, int64_t{11}, int64_t{1}), _x_th_140);
    [[maybe_unused]] const auto _x_th_142 = al_cons(sexp(al_sym("cbz"), int64_t{11}, ".Lr5l_ret"), _x_th_141);
    [[maybe_unused]] const auto _x_th_143 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{2}, int64_t{61}, int64_t{60}), _x_th_142);
    [[maybe_unused]] const auto _x_th_144 = al_cons(sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{14}), _x_th_143);
    [[maybe_unused]] const auto _x_th_145 = al_cons(sexp(al_sym("b"), ".Lr5l_vlp"), _x_th_144);
    [[maybe_unused]] const auto _x_th_146 = al_cons(sexp(al_sym("lbl"), ".Lr5l_ret"), _x_th_145);
    [[maybe_unused]] const auto _x_th_147 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{4}), _x_th_146);
    [[maybe_unused]] const auto _x_th_148 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_147);
    return al_cons(sexp(al_sym("ret")), _x_th_148);
  }());
}

/// Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
[[nodiscard]] AlVal xa_a64_r5_media_leaf_ir(auto fname, auto lbl) {
  if (al_equal(fname, "rt_r5_png_unfilter_hw")) {
    return xa_r5a_png_unfilter_ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8l_xform_hw")) {
    return xa_r5a_vp8l_xform_ir(lbl);
  } else if (al_equal(fname, "rt_r5_idct8x8_hw")) {
    return xa_r5a_idct8x8_ir(lbl);
  } else if (al_equal(fname, "rt_r5_fdct8x8_hw")) {
    return xa_r5a_fdct8x8_ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8_lpf_hw")) {
    return xa_r5a_vp8_lpf_ir(lbl);
  } else {
    return nullptr;
  }
}

