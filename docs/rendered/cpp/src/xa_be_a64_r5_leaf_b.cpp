// [Alien pure view (cpp) | 52 fns, 0 structs | 0 effectful]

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
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) {
    if (c.is_str()) return static_cast<int64_t>(c.sv.size());
    if (const auto* vp = c.template try_as<std::vector<D>>()) return static_cast<int64_t>(vp->size());
    if (const auto* mp = c.template try_as<std::unordered_map<D, D>>()) return static_cast<int64_t>(mp->size());
    return 0;
  }
  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};
  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }
  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;
  else { (void)c; return 0; }
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}

/// Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
/// Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
// local
[[nodiscard]] AlVal xa_r5a_ycc4_half(auto is_hi, auto a) {
  const auto uop = (al_truthy(is_hi) ? int64_t{1863361536} : int64_t{789619712});
  const auto nop = (al_truthy(is_hi) ? int64_t{1314998272} : int64_t{241256448});
  [[maybe_unused]] const auto _x_th_1 = a;
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(uop, int64_t{16}, int64_t{3}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(uop, int64_t{17}, int64_t{4}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(uop, int64_t{18}, int64_t{5}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_sba_s(
    "v-mov 19 24;r3 1319146496 19 16 20;r3 1319146496 19 17 21;r3 1319146496 19 18 22;r2 1328546816 19 19",
    _x_th_4
  );
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(nop, int64_t{28}, int64_t{19}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s(
    "v-mov 19 25;r3 1319146496 19 16 26;r3 1319146496 19 17 27;r3 1319146496 19 18 24;r2 1328546816 19 19",
    _x_th_6
  );
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r2(nop, int64_t{29}, int64_t{19}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_sba_s(
    "v-mov 19 25;r3 1319146496 19 16 24;r3 1319146496 19 17 23;r3 1319146496 19 18 31;r2 1328546816 19 19",
    _x_th_8
  );
  return al_cons(xa_r4a_r2(nop, int64_t{30}, int64_t{19}), _x_th_9);
}

/// Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b).
// local
[[nodiscard]] AlVal xa_r5a_ycc_row8(auto is_hi, auto cr_off, auto a) {
  const auto uop = (al_truthy(is_hi) ? int64_t{1862837248} : int64_t{789095424});
  const auto qop = (al_truthy(is_hi) ? int64_t{1847666688} : int64_t{773924864});
  [[maybe_unused]] const auto _x_th_1 = xa_r5a_ycc4_half(
    true,
    xa_r5a_ycc4_half(
      nullptr,
      [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = a;
        [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(uop, int64_t{3}, int64_t{0}), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(uop, int64_t{4}, int64_t{1}), _x_th_2);
        return al_cons(xa_r4a_r2(uop, int64_t{5}, int64_t{2}), _x_th_3);
      }()
    )
  );
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(qop, int64_t{6}, int64_t{28}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(qop, int64_t{7}, int64_t{29}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("r2 773924864 3 30", _x_th_3);
  return al_cons(al_list(
    al_sym("str-d"),
    int64_t{3},
    int64_t{31},
    al_if(al_truthy(is_hi), [&]() { return (cr_off + int64_t{8}); }, [&]() { return cr_off; })
  ), _x_th_4);
}

/// Hoist BT.601 RGB->YCbCr constants into v20..v27, v31.
// local
[[nodiscard]] AlVal xa_r5a_hoist_rgb_ycc(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{19595}, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{38470}, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{7471}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{-27439}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_r5a_dup_s4_full(int64_t{25}, int64_t{8421375}, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_dup_s4_full(int64_t{26}, int64_t{-11059}, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_r5a_dup_s4_full(int64_t{27}, int64_t{-21709}, _x_th_8);
  return xa_r5a_dup_s4_full(int64_t{31}, int64_t{-5329}, _x_th_9);
}

/// Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
/// flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
/// Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
// local
[[nodiscard]] AlVal xa_r5a_color_row_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "ci 0 9;bc eq .Lr5a_c9;ci 0 11;bc eq .Lr5a_c11;ci 0 10;bc ne .Lr5a_col_z;ci 5 13;bc eq .Lr5a_nv12;ci 5 3;bc eq .Lr5a_c10r;ci 5 4;bc ne .Lr5a_color;l .Lr5a_c10r;ai 8 4 1;ub 8 8 1 63;ci 8 10;bc lo .Lr5a_col_z;ci 4 20;bc lo .Lr5a_col_z;si 6 8 2;ub 6 6 3 63;ub 6 6 60 59;si 7 4 4;ub 7 7 4 63;ub 7 7 60 59;cr 7 6;bc hs .Lr5a_c10m;mr 6 7;l .Lr5a_c10m;cbz 6 .Lr5a_col_z;ar 9 3 8;ar 10 9 8;ar 11 10 8;ai 2 2 2;mr 12 6;ci 5 3;bc eq .Lr5a_c10a3;ai 1 1 8;b .Lr5a_c10h;l .Lr5a_c10a3;ai 1 1 6;l .Lr5a_c10h",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{91881}, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{-22554}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{-46802}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{116130}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_sba_s(
    "mz 14 128 0;r2 1308756992 26 14;mz 14 8 0;r2 1308756992 27 14;movn 13 0 0;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c10lp",
    _x_th_7
  );
  [[maybe_unused]] const auto _x_th_9 = xa_r5a_fancy_ch(int64_t{3}, int64_t{9}, int64_t{4}, int64_t{5}, true, _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_r5a_fancy_ch(int64_t{10}, int64_t{11}, int64_t{6}, int64_t{7}, true, _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_sba_s("r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0", _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_r5a_jpeg_ycc8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_sba_s("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_r5a_jpeg_ycc8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_sba_s(
    "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c10s4;ru 1285505072;b .Lr5a_c10nx;l .Lr5a_c10s4;ru 1285488688;l .Lr5a_c10nx;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c10lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_c9;ci 5 3;bc eq .Lr5a_c9ok;ci 5 4;bc ne .Lr5a_col_z;l .Lr5a_c9ok;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ar 9 3 4;mr 12 6",
    _x_th_14
  );
  [[maybe_unused]] const auto _x_th_16 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{91881}, _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{-22554}, _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{-46802}, _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{116130}, _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = xa_sba_s(
    "mz 14 128 0;r2 1308756992 26 14;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c9lp;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0;r2 1019282432 4 3;r2 1862837248 5 4;r2 789095424 4 4;v-sub h8 4 4 26;v-sub h8 5 5 26;r2 1019282432 6 9;r2 1862837248 7 6;r2 789095424 6 6;v-sub h8 6 6 26;v-sub h8 7 7 26",
    _x_th_20
  );
  [[maybe_unused]] const auto _x_th_22 = xa_r5a_jpeg_ycc8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = xa_sba_s("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = xa_r5a_jpeg_ycc8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_23);
  return xa_sba_s(
    "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c9s4;ru 1285505072;b .Lr5a_c9nx;l .Lr5a_c9s4;ru 1285488688;l .Lr5a_c9nx;si 12 12 16;cbnz 12 .Lr5a_c9lp;mr 0 6;b .Lr5a_col_r",
    _x_th_24
  );
}

/// Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
/// Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
// local
[[nodiscard]] AlVal xa_r5a_color_rgb420_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lr5a_c11;ci 5 11;bc ne .Lr5a_col_z;ub 17 4 4 63;ub 17 17 60 59;cbz 17 .Lr5a_col_z;si 31 31 64;ub 7 15 0 3;ub 8 15 4 27;ar 9 1 8;mul 10 7 8;sr 10 1 10;mul 11 7 8;sr 10 10 11;al 10 10 8 4;ub 11 8 1 63;mul 11 7 11;ar 10 10 11;al 11 10 8 2",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_hoist_rgb_ycc(_x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("mr 12 17;l .Lr5a_c11lp;mr 6 2;ru 1279279296", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_ycc_row8(nullptr, int64_t{16}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_ycc_row8(true, int64_t{16}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s("str-q 6 1 0;str-q 7 31 0;mr 6 3;ru 1279279296", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_ycc_row8(nullptr, int64_t{48}, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_r5a_ycc_row8(true, int64_t{48}, _x_th_8);
  return xa_sba_s(
    "str-q 6 9 0;str-q 7 31 32;mz 13 0 0;l .Lr5a_c11c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 15 14 1;ar 0 0 15;lb 15 14 32;ar 0 0 15;lb 15 14 33;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 15 14 17;ar 0 0 15;lb 15 14 48;ar 0 0 15;lb 15 14 49;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_c11c;ai 1 1 16;ai 9 9 16;ai 2 2 48;ai 3 3 48;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c11lp;ai 31 31 64;mr 0 17;b .Lr5a_col_r",
    _x_th_9
  );
}

/// Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8).
// local
[[nodiscard]] AlVal xa_r5a_jdec_blk_addr(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lr5a_jdb_lp;lx 1 31 512;lx 7 31 616;lx 9 31 744;ci 9 4;bc hs .Lr5a_jdb_ext;ci 7 4;bc hs .Lr5a_jdb_c;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;si 10 10 1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ub 2 7 0 0;lslv 2 2 10;ar 6 6 2;ci 7 2;bc lo .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;l .Lr5a_jdb_y0;sx 6 31 632;sx 1 31 640;mz 2 0 0;sx 2 31 624;add-i12 2 21 4;sx 2 31 648;sx 21 31 656;add-i12 2 21 4;ai 2 2 512;sx 2 31 664;b .Lr5a_jdb_go;l .Lr5a_jdb_ext;ci 9 5;bc eq .Lr5a_jdb_m5;mz 10 3 0;ci 9 7;bc lo .Lr5a_jdb_m4;mz 10 9 0;sr 10 10 9;l .Lr5a_jdb_m4;mz 2 1 0;lslv 2 2 10;sx 2 31 752;lslv 0 26 10;ar 6 19 0;cbz 7 .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;ci 7 1;bc eq .Lr5a_jdb_m41;ar 6 6 1;l .Lr5a_jdb_m41;ar 1 1 1;ai 7 7 3;b .Lr5a_jdb_c2;l .Lr5a_jdb_m5;mz 2 8 0;sx 2 31 752;ci 7 2;bc hs .Lr5a_jdb_m5c;al 6 19 26 4;al 6 6 7 3;b .Lr5a_jdb_y0;l .Lr5a_jdb_m5c;al 6 19 26 3;al 6 6 1 3;ci 7 2;bc eq .Lr5a_jdb_m51;al 6 6 1 2",
    _x_th_1
  );
  return xa_sba_s(
    "l .Lr5a_jdb_m51;ub 1 1 1 63;ai 7 7 2;b .Lr5a_jdb_c2;l .Lr5a_jdb_c;cbnz 9 .Lr5a_jdb_cs;al 6 19 26 3;al 6 6 1 4;ci 7 4;bc eq .Lr5a_jdb_cb;al 6 6 1 2;l .Lr5a_jdb_cb;ub 1 1 1 63;mz 2 8 0;sx 2 31 752;b .Lr5a_jdb_c2;l .Lr5a_jdb_cs;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;lslv 2 1 10;ar 6 6 2;ci 7 4;bc eq .Lr5a_jdb_cs1;ar 6 6 1;l .Lr5a_jdb_cs1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ar 1 1 1;l .Lr5a_jdb_c2;sx 6 31 632;sx 1 31 640;si 7 7 3;sx 7 31 624;add-i12 2 21 4;ai 2 2 256;sx 2 31 648;add-i12 2 21 2;sx 2 31 656;add-i12 2 21 4;ai 2 2 1536;sx 2 31 664;l .Lr5a_jdb_go",
    _x_th_2
  );
}

/// In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3).
// local
[[nodiscard]] AlVal xa_r5a_trn4x4(auto acc, auto a, auto b, auto c, auto d, auto t0, auto t1, auto t2, auto t3) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r3(int64_t{1317021696}, t0, a, b), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r3(int64_t{1317038080}, t1, a, b), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r3(int64_t{1317021696}, t2, c, d), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r3(int64_t{1317038080}, t3, c, d), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r3(int64_t{1321216000}, a, t0, t2), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r3(int64_t{1321216000}, b, t1, t3), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r3(int64_t{1321232384}, c, t0, t2), _x_th_7);
  return al_cons(xa_r4a_r3(int64_t{1321232384}, d, t1, t3), _x_th_8);
}

/// Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96].
// local
[[nodiscard]] AlVal xa_r5a_trn_quad(auto acc, auto src, auto dst) {
  [[maybe_unused]] const auto _x_th_1 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-q"), int64_t{0}, int64_t{31}, src), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("ldr-q"), int64_t{1}, int64_t{31}, (src + int64_t{32})), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("ldr-q"), int64_t{2}, int64_t{31}, (src + int64_t{64})), _x_th_3);
      return al_cons(al_list(al_sym("ldr-q"), int64_t{3}, int64_t{31}, (src + int64_t{96})), _x_th_4);
    }(),
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("str-q"), int64_t{0}, int64_t{31}, dst), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("str-q"), int64_t{1}, int64_t{31}, (dst + int64_t{32})), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("str-q"), int64_t{2}, int64_t{31}, (dst + int64_t{64})), _x_th_3);
  return al_cons(al_list(al_sym("str-q"), int64_t{3}, int64_t{31}, (dst + int64_t{96})), _x_th_4);
}

/// Emit NEON 4-row clamp-and-store for 8x8 IDCT (rows from [sp+off] cols 0..3 & [sp+off+128] cols 4..7 -> [x0], stride x1).
// local
[[nodiscard]] AlVal xa_r5a_idct_st8_half(auto acc, auto off) {
  const auto a0 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-q"), int64_t{0}, int64_t{31}, off), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("ldr-q"), int64_t{1}, int64_t{31}, (off + int64_t{32})), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("ldr-q"), int64_t{2}, int64_t{31}, (off + int64_t{64})), _x_th_3);
      return al_cons(al_list(al_sym("ldr-q"), int64_t{3}, int64_t{31}, (off + int64_t{96})), _x_th_4);
    }(),
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  const auto a1 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = a0;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-q"), int64_t{16}, int64_t{31}, (off + int64_t{128})), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("ldr-q"), int64_t{17}, int64_t{31}, (off + int64_t{160})), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("ldr-q"), int64_t{18}, int64_t{31}, (off + int64_t{192})), _x_th_3);
      return al_cons(al_list(al_sym("ldr-q"), int64_t{19}, int64_t{31}, (off + int64_t{224})), _x_th_4);
    }(),
    int64_t{16},
    int64_t{17},
    int64_t{18},
    int64_t{19},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  const auto row = [=](auto a, auto lo, auto hi) -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("v-add"), al_sym("s4"), lo, lo, int64_t{27}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("v-add"), al_sym("s4"), hi, hi, int64_t{27}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{20}, lo), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r2(int64_t{1314998272}, int64_t{20}, hi), _x_th_4);
    return xa_sba_s("r2 773924864 20 20;str-d 20 0 0;ar 0 0 1", _x_th_5);
  };
  return row(row(row(row(a1, int64_t{0}, int64_t{16}), int64_t{1}, int64_t{17}), int64_t{2}, int64_t{18}), int64_t{3}, int64_t{19});
}

/// Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
// local
[[nodiscard]] AlVal xa_r5a_idct_st4(auto acc) {
  const auto b0 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      return xa_sba_s("ldr-q 0 31 0;ldr-q 1 31 32;ldr-q 2 31 64;ldr-q 3 31 96", _x_th_1);
    }(),
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  const auto r4 = [=](auto a, auto vr) -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("v-add"), al_sym("s4"), vr, vr, int64_t{27}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{20}, vr), _x_th_2);
    return xa_sba_s("r2 773924864 20 20;ru 3170893844;ar 0 0 1", _x_th_3);
  };
  return r4(r4(r4(r4(b0, int64_t{0}), int64_t{1}), int64_t{2}), int64_t{3});
}

/// Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
// local
[[nodiscard]] AlVal xa_r5a_jenc_ld8x8_neon(auto acc) {
  const auto half = [=](auto a, auto dst0, auto dst4) -> AlVal {
    const auto a0 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = a;
      return xa_sba_s(
        "ldr-d 0 6 0;ar 6 6 8;ldr-d 1 6 0;ar 6 6 8;ldr-d 2 6 0;ar 6 6 8;ldr-d 3 6 0;ar 6 6 8;r2 789095424 0 0;r2 789095424 1 1;r2 789095424 2 2;r2 789095424 3 3;v-sub h8 0 0 26;v-sub h8 1 1 26;v-sub h8 2 2 26;v-sub h8 3 3 26;r2 1326490624 16 0;r2 1326490624 17 1;r2 1326490624 18 2;r2 1326490624 19 3;r2 252748800 0 0;r2 252748800 1 1;r2 252748800 2 2;r2 252748800 3 3",
        _x_th_1
      );
    }();
    const auto a1 = xa_r5a_trn4x4(
      a0,
      int64_t{0},
      int64_t{1},
      int64_t{2},
      int64_t{3},
      int64_t{4},
      int64_t{5},
      int64_t{6},
      int64_t{7}
    );
    const auto a2 = xa_r5a_trn4x4(
      a1,
      int64_t{16},
      int64_t{17},
      int64_t{18},
      int64_t{19},
      int64_t{4},
      int64_t{5},
      int64_t{6},
      int64_t{7}
    );
    [[maybe_unused]] const auto _x_th_1 = a2;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("str-q"), int64_t{0}, int64_t{31}, dst0), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("str-q"), int64_t{1}, int64_t{31}, (dst0 + int64_t{32})), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("str-q"), int64_t{2}, int64_t{31}, (dst0 + int64_t{64})), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("str-q"), int64_t{3}, int64_t{31}, (dst0 + int64_t{96})), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("str-q"), int64_t{16}, int64_t{31}, dst4), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("str-q"), int64_t{17}, int64_t{31}, (dst4 + int64_t{32})), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("str-q"), int64_t{18}, int64_t{31}, (dst4 + int64_t{64})), _x_th_7);
    return al_cons(al_list(al_sym("str-q"), int64_t{19}, int64_t{31}, (dst4 + int64_t{96})), _x_th_8);
  };
  return half(half([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    return xa_sba_s("mz 10 128 0;r2 1308756992 26 10", _x_th_1);
  }(), int64_t{256}, int64_t{384}), int64_t{272}, int64_t{400});
}

/// Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
// local
[[nodiscard]] AlVal xa_r5a_jdec_row_onto(auto acc) {
  const auto a0 = xa_r5a_jdec_blk_addr(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      return xa_sba_s(
        "l .Lr5a_jdec_row;si 31 31 768;sx 19 31 680;sx 20 31 688;sx 21 31 696;sx 22 31 704;sx 23 31 712;sx 24 31 720;sx 25 31 728;sx 26 31 736;mr 19 1;mr 20 2;mr 21 3;ub 0 15 0 3;sx 0 31 744;ub 0 15 4 27;sx 0 31 512;ub 0 15 28 51;sx 0 31 520;ar 8 19 4;sx 8 31 528;lx 22 8 0;ar 22 20 22;lx 24 8 8;lx 25 8 16;cbnz 25 .Lr5a_jdi_sh;mz 24 0 0;b .Lr5a_jdi_dn;l .Lr5a_jdi_sh;mz 1 64 0;sr 1 1 25;lslv 24 24 1;l .Lr5a_jdi_dn;lx 0 8 24;sx 0 31 592;lx 0 8 32;sx 0 31 600;lx 0 8 40;sx 0 31 608;lx 0 8 56;ar 0 20 0;sx 0 31 536;si 23 0 4;mz 26 0 0;l .Lr5a_jdm_lp;lx 1 31 520;cr 26 1;bc hs .Lr5a_jd_ok;sx 22 31 544;sx 24 31 552;sx 25 31 560;lx 0 31 592;sx 0 31 568;lx 0 31 600;sx 0 31 576;lx 0 31 608;sx 0 31 584;mz 0 0 0;sx 0 31 616",
        _x_th_1
      );
    }()
  );
  const auto a1 = xa_r5a_jdec_huff(a0);
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    return xa_sba_s(
      "cbnz 17 .Lr5a_jdi_fl;lx 0 31 672;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jdc_lo;mz 0 0 0;l .Lr5a_jdc_lo;ci 0 255;bc le .Lr5a_jdc_hi;mz 0 255 0;l .Lr5a_jdc_hi;r2 1308691456 0 0;lx 6 31 632;lx 1 31 640;lx 7 31 752;ci 7 1;bc ne .Lr5a_jdc_s2;str-b 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s2;ci 7 8;bc eq .Lr5a_jdc_st;orr-r-lsl 0 0 0 8;ci 7 2;bc ne .Lr5a_jdc_s4;str-h 0 6 0;ar 6 6 1;str-h 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s4;orr-r-lsl 0 0 0 16;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_st;str-d 0 6 0;ar 6 6 1;si 7 7 1;cbnz 7 .Lr5a_jdc_st;b .Lr5a_jdb_nx;l .Lr5a_jdi_fl;lx 0 31 672;ai 11 0 1024;ci 11 2047;bc hi .Lr5a_jd_rb;lx 7 31 752;ci 7 4;bc eq .Lr5a_jdi_4;ci 7 2;bc eq .Lr5a_jdi_2",
      _x_th_1
    );
  }();
  const auto a3 = xa_r5a_idct2_pass_onto(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct4_pass_onto(
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_pass_onto(
            a2,
            ".Lr5a_jip1",
            int64_t{256},
            int64_t{0},
            int64_t{1024},
            int64_t{11}
          );
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("b"), ".Lr5a_jitr0"), _x_th_1);
          return al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_4"), _x_th_2);
        }(),
        ".Lr5a_j4p1",
        int64_t{32},
        int64_t{2048},
        int64_t{12}
      );
      return xa_sba_s("b .Lr5a_jitr0;l .Lr5a_jdi_2", _x_th_1);
    }(),
    ".Lr5a_j2p1",
    int64_t{32},
    int64_t{4096},
    int64_t{13}
  );
  const auto a4 = xa_r5a_trn_quad(
    xa_r5a_trn_quad(
      [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = xa_r5a_trn_quad(
          xa_r5a_trn_quad(
            [&]() -> AlVal {
              [[maybe_unused]] const auto _x_th_1 = a3;
              [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jitr0"), _x_th_1);
              return al_cons(sexp(al_sym("ldr-x"), int64_t{14}, int64_t{31}, int64_t{752}), _x_th_2);
            }(),
            int64_t{0},
            int64_t{256}
          ),
          int64_t{16},
          int64_t{384}
        );
        [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{4}), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdi_4b"), _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{2}), _x_th_3);
        return al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdi_2b"), _x_th_4);
      }(),
      int64_t{128},
      int64_t{272}
    ),
    int64_t{144},
    int64_t{400}
  );
  const auto a5 = xa_r5a_idct2_pass_onto(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct4_pass_onto(
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_pass_onto(
            a4,
            ".Lr5a_jip2",
            int64_t{256},
            int64_t{0},
            int64_t{131072},
            int64_t{18}
          );
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("b"), ".Lr5a_jist0"), _x_th_1);
          return al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_4b"), _x_th_2);
        }(),
        ".Lr5a_j4p2",
        int64_t{16},
        int64_t{262144},
        int64_t{19}
      );
      return xa_sba_s("b .Lr5a_jist0;l .Lr5a_jdi_2b", _x_th_1);
    }(),
    ".Lr5a_j2p2",
    int64_t{16},
    int64_t{524288},
    int64_t{20}
  );
  [[maybe_unused]] const auto _x_th_1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_st8_half(
      xa_r5a_idct_st8_half(
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = a5;
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jist0"), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_r5a_dup_s4(int64_t{27}, int64_t{128}, _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{632}), _x_th_3);
          [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-x"), int64_t{1}, int64_t{31}, int64_t{640}), _x_th_4);
          [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-x"), int64_t{14}, int64_t{31}, int64_t{752}), _x_th_5);
          [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{4}), _x_th_6);
          [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jist4"), _x_th_7);
          [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{2}), _x_th_8);
          return al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jist2"), _x_th_9);
        }(),
        int64_t{0}
      ),
      int64_t{16}
    );
    return xa_sba_s("b .Lr5a_jdb_nx;l .Lr5a_jist4", _x_th_1);
  }();
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_idct_st4(_x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_nx"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jist2"), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{31}, int64_t{0}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{31}, int64_t{32}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r3(int64_t{1317021696}, int64_t{2}, int64_t{0}, int64_t{1}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r3(int64_t{1317038080}, int64_t{3}, int64_t{0}, int64_t{1}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{2}, int64_t{2}, int64_t{27}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{3}, int64_t{3}, int64_t{27}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{20}, int64_t{2}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(int64_t{1314998272}, int64_t{20}, int64_t{3}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{20}, int64_t{20}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("str-d"), int64_t{20}, int64_t{31}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("ldr-h"), int64_t{10}, int64_t{31}, int64_t{0}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("str-h"), int64_t{10}, int64_t{0}, int64_t{0}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("ldr-h"), int64_t{10}, int64_t{31}, int64_t{4}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("str-h"), int64_t{10}, int64_t{0}, int64_t{0}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_nx"), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("ldr-x"), int64_t{9}, int64_t{31}, int64_t{744}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{4}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jdb_n2"), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{3}, int64_t{0}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{5}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jdb_n1"), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_n2"), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_n1"), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{6}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jdb_n2"), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_n2"), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{31}, int64_t{616}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("str-x"), int64_t{7}, int64_t{31}, int64_t{616}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("cmp-r"), int64_t{7}, int64_t{0}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jdb_lp"), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("add-i"), int64_t{26}, int64_t{26}, int64_t{1}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("b"), ".Lr5a_jdm_lp"), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_rb"), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("ldr-x"), int64_t{22}, int64_t{31}, int64_t{544}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("ldr-x"), int64_t{24}, int64_t{31}, int64_t{552}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("ldr-x"), int64_t{25}, int64_t{31}, int64_t{560}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{568}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{592}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{576}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{600}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{584}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{608}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{1}, int64_t{0}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("b"), ".Lr5a_jd_fn"), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_ok"), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{0}, int64_t{0}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_fn"), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("cbnz"), int64_t{25}, ".Lr5a_jdo_sh"), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("movz"), int64_t{24}, int64_t{0}, int64_t{0}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("b"), ".Lr5a_jdo_dn"), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdo_sh"), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("movz"), int64_t{1}, int64_t{64}, int64_t{0}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("sub-r"), int64_t{1}, int64_t{1}, int64_t{25}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("lsrv"), int64_t{24}, int64_t{24}, int64_t{1}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdo_dn"), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{31}, int64_t{528}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("sub-r"), int64_t{22}, int64_t{22}, int64_t{20}), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("str-x"), int64_t{22}, int64_t{8}, int64_t{0}), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("str-x"), int64_t{24}, int64_t{8}, int64_t{8}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("str-x"), int64_t{25}, int64_t{8}, int64_t{16}), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{592}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{8}, int64_t{24}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{600}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{8}, int64_t{32}), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{608}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{8}, int64_t{40}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("str-x"), int64_t{26}, int64_t{8}, int64_t{48}), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("str-x"), int64_t{7}, int64_t{8}, int64_t{56}), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("ldr-x"), int64_t{19}, int64_t{31}, int64_t{680}), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("ldr-x"), int64_t{20}, int64_t{31}, int64_t{688}), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("ldr-x"), int64_t{21}, int64_t{31}, int64_t{696}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("ldr-x"), int64_t{22}, int64_t{31}, int64_t{704}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("ldr-x"), int64_t{23}, int64_t{31}, int64_t{712}), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("ldr-x"), int64_t{24}, int64_t{31}, int64_t{720}), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("ldr-x"), int64_t{25}, int64_t{31}, int64_t{728}), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("ldr-x"), int64_t{26}, int64_t{31}, int64_t{736}), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{768}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_86);
  return al_cons(sexp(al_sym("b"), ".Lr5a_jd_r"), _x_th_87);
}

/// Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
// local
[[nodiscard]] AlVal xa_r5a_jenc_rgb16(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_hoist_rgb_ycc(_x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_sba_s(
    "al 6 26 26 1;al 6 20 6 4;lx 8 31 1032;ai 9 31 640;ai 10 31 896;ai 11 31 960;mz 12 8 0;l .Lr5a_r16lp;ru 1279279296",
    _x_th_2
  );
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_ycc_row8(nullptr, int64_t{16}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_ycc_row8(true, int64_t{16}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s("str-q 6 9 0;str-q 7 31 0;ar 6 6 8;ru 1279279296", _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_r5a_ycc_row8(nullptr, int64_t{48}, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_ycc_row8(true, int64_t{48}, _x_th_7);
  return xa_sba_s(
    "str-q 6 9 16;str-q 7 31 32;ar 6 6 8;ai 9 9 32;mz 13 0 0;l .Lr5a_r16c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 1 14 1;ar 0 0 1;lb 1 14 32;ar 0 0 1;lb 1 14 33;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 1 14 17;ar 0 0 1;lb 1 14 48;ar 0 0 1;lb 1 14 49;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_r16c;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r16lp;b .Lr5a_je_nrgb",
    _x_th_8
  );
}

/// Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
// local
[[nodiscard]] AlVal xa_r5a_jenc_rgb8(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("l .Lr5a_je_rgb8", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_hoist_rgb_ycc(_x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
    "al 6 26 26 1;al 6 20 6 3;lx 8 31 1032;ai 9 31 640;ai 10 31 704;ai 11 31 768;mz 12 8 0;l .Lr5a_r8lp;ru 205537472;r2 789095424 3 0;r2 789095424 4 1;r2 789095424 5 2",
    _x_th_3
  );
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_ycc4_half(nullptr, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_ycc4_half(true, _x_th_5);
  return xa_sba_s(
    "r2 773924864 6 28;str-d 6 9 0;r2 773924864 7 29;str-d 7 10 0;r2 773924864 3 30;str-d 3 11 0;ar 6 6 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r8lp;b .Lr5a_je_nrgb",
    _x_th_6
  );
}

/// Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
// local
[[nodiscard]] AlVal xa_r5a_jenc_quant_neon(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  return xa_sba_s(
    "lx 0 31 1064;mr 10 21;cbz 0 .Lr5a_jeq_y;ai 10 10 384;l .Lr5a_jeq_y;ai 8 21 1600;ai 9 31 512;ai 7 31 0;mz 15 1 0;mz 27 0 0;mz 6 0 0;l .Lr5a_jeq_lp;ldr-q 0 7 0;al 11 10 6 1;ldr-d 2 11 0;ldr-d 3 11 128;ldr-d 4 11 256;r2 789619712 2 2;r2 789619712 3 3;r2 789619712 4 4;v-sshr s4 5 0 31;e 1 0 5;s 1 1 5;a 1 1 2;u 1 1 1;m 1 1 3;u 1 1 16;m 1 1 4;u 1 1 16;e 1 1 5;s 1 1 5;r2 241248256 1 1;fmov-xd 0 1;cbz 0 .Lr5a_jeq_nx;mr 11 6;l .Lr5a_jeq_sc;ub 1 0 0 15;cbz 1 .Lr5a_jeq_sn;ldr-rb 12 8 11 0;str-rh 1 9 12 1;lslv 14 15 12;orr-r 27 27 14;l .Lr5a_jeq_sn;ub 0 0 16 63;ai 11 11 1;cbnz 0 .Lr5a_jeq_sc;l .Lr5a_jeq_nx;ai 7 7 16;ai 6 6 4;ci 6 64;bc lo .Lr5a_jeq_lp",
    _x_th_1
  );
}

/// Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
// local
[[nodiscard]] AlVal xa_r5a_jenc_tok(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lr5a_je_tok;ai 12 19 64;mz 0 0 0;ub 11 27 0 0;cbz 11 .Lr5a_jt_dcz;ldr-h 0 31 512;sb 0 0 0 15;l .Lr5a_jt_dcz;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 2047;ci 6 4094;bc hi .Lr5a_je_err;mz 1 0 0;mz 2 0 0;cbz 0 .Lr5a_jt_dem;sb 6 0 63 63;eor-r 2 0 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 0 6;lslv 2 2 3;lsrv 2 2 3;l .Lr5a_jt_dem;mz 11 0 0;cbz 7 .Lr5a_jt_db0;mz 11 256 0;l .Lr5a_jt_db0;ar 11 11 1;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;mz 10 512 0;cbz 7 .Lr5a_jt_ab0;mz 10 768 0;l .Lr5a_jt_ab0;ub 27 27 1 63;mz 13 0 0;cbz 27 .Lr5a_jt_aend;l .Lr5a_jt_alp;rbit 8 27;clz 8 8;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;ai 6 14 1023;ci 6 2046;bc hi .Lr5a_je_err;l .Lr5a_jt_zrl;ci 9 16;bc lo .Lr5a_jt_asym;si 9 9 16;ai 11 10 240;ldr-rw 0 12 11 1",
    _x_th_1
  );
  return xa_sba_s(
    "ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 31 11 16;sw 2 22 0;ai 22 22 4;b .Lr5a_jt_zrl;l .Lr5a_jt_asym;sb 6 14 63 63;eor-r 2 14 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 14 6;lslv 2 2 3;lsrv 2 2 3;orr-r-lsl 11 1 9 4;ar 11 11 10;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;cbnz 27 .Lr5a_jt_alp;l .Lr5a_jt_aend;ci 13 63;bc ge .Lr5a_je_bdn;ldr-rw 0 12 10 1;ai 0 0 1;str-rw 0 12 10 1;orr-r-lsl 2 31 10 16;sw 2 22 0;ai 22 22 4",
    _x_th_2
  );
}

/// Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
// local
[[nodiscard]] AlVal xa_r5a_jenc_row_onto(auto acc) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    return xa_sba_s(
      "l .Lr5a_jenc_row;si 31 31 1216;sx 19 31 1120;sx 20 31 1128;sx 21 31 1136;sx 22 31 1144;sx 23 31 1152;sx 24 31 1160;sx 25 31 1168;sx 26 31 1176;sx 27 31 1184;mr 19 1;mr 20 2;mr 21 3;sx 5 31 1024;ub 0 15 4 27;sx 0 31 1032;sx 4 31 1040;lw 22 19 0;ar 22 19 22;lw 23 19 4;ar 23 19 23;mz 0 0 0;ci 5 4;bc eq .Lr5a_je_io;ci 5 5;bc eq .Lr5a_je_io;ci 5 15;bc ne .Lr5a_je_nf;l .Lr5a_je_io;mz 0 1 0;si 23 23 1600;b .Lr5a_je_rs;l .Lr5a_je_nf;si 23 23 3072;l .Lr5a_je_rs;sx 0 31 1048;ldur-x 24 19 12;lw 25 19 20;lw 0 19 28;si 0 0 2048;sx 0 31 1072;lw 0 19 32;si 0 0 2048;sx 0 31 1080;lw 0 19 36;si 0 0 2048;sx 0 31 1088;mz 26 0 0;l .Lr5a_jem_lp;lx 0 31 1040;cr 26 0;bc hs .Lr5a_je_dn;cr 22 23;bc hi .Lr5a_je_dn;lx 0 31 1024;ci 0 13;bc eq .Lr5a_je_rgb8;ci 0 11;bc eq .Lr5a_je_r16g;ci 0 15;bc ne .Lr5a_je_nrgb;l .Lr5a_je_r16g",
      _x_th_1
    );
  }();
  const auto a1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(a0));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "l .Lr5a_je_nrgb;mz 0 0 0;sx 0 31 1056;l .Lr5a_jeb_lp;lx 5 31 1024;lx 7 31 1056;cbz 5 .Lr5a_jeb_g;ci 5 4;bc ne .Lr5a_jeb_y4;l .Lr5a_jeb_g;al 6 20 26 3;lx 8 31 1032;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_y4;ci 5 12;bc eq .Lr5a_jeb_s2;ci 5 13;bc eq .Lr5a_jeb_r8;ci 5 11;bc eq .Lr5a_jeb_r16;ci 5 15;bc eq .Lr5a_jeb_r16;lx 8 31 1032;ci 7 4;bc hs .Lr5a_jeb_s1c;al 6 20 26 4;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_s1y;al 6 6 8 3;l .Lr5a_jeb_s1y;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s1c;al 6 20 26 3;al 6 6 8 4;ci 7 4;bc eq .Lr5a_jeb_s1cb;al 6 6 8 2;l .Lr5a_jeb_s1cb;ub 8 8 1 63;si 0 7 3;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s2;lx 8 31 1032;al 6 20 26 3;cbz 7 .Lr5a_jeb_s2g;al 6 6 8 3;ci 7 1;bc eq .Lr5a_jeb_s2g;al 6 6 8 3;l .Lr5a_jeb_s2g;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r8;ai 6 31 640;al 6 6 7 6;mz 8 8 0;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16;ci 7 4",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_sba_s(
      "bc hs .Lr5a_jeb_r16c;ai 6 31 640;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_r16y;ai 6 6 128;l .Lr5a_jeb_r16y;mz 8 16 0;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16c;ai 6 31 896;ci 7 4;bc eq .Lr5a_jeb_r16cb;ai 6 6 64;l .Lr5a_jeb_r16cb;mz 8 8 0;si 0 7 3;sx 0 31 1064;l .Lr5a_jeb_ld",
      _x_th_2
    );
    return xa_r5a_jenc_ld8x8_neon(_x_th_3);
  }();
  const auto a2 = xa_r5a_fdct_pass_onto(a1, ".Lr5a_jfp1", int64_t{256}, int64_t{0}, nullptr);
  const auto a3 = xa_r5a_trn_quad(
    xa_r5a_trn_quad(
      xa_r5a_trn_quad(
        xa_r5a_trn_quad(a2, int64_t{0}, int64_t{256}),
        int64_t{16},
        int64_t{384}
      ),
      int64_t{128},
      int64_t{272}
    ),
    int64_t{144},
    int64_t{400}
  );
  const auto a4 = xa_r5a_fdct_pass_onto(a3, ".Lr5a_jfp2", int64_t{256}, int64_t{0}, true);
  [[maybe_unused]] const auto _x_th_1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_r5a_jenc_quant_neon(a4);
    return xa_sba_s("lx 0 31 1048;cbnz 0 .Lr5a_je_tok", _x_th_1);
  }();
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_jenc_huff(_x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("b"), ".Lr5a_je_bdn"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_jenc_tok(_x_th_3);
  return xa_r5a_jenc_row_epilogue(_x_th_4);
}

/// Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
// local
[[nodiscard]] AlVal xa_r5a_nv12_ld(auto pfx, auto acc) {
  const auto lsw = al_cat(pfx, "_sw");
  const auto ldn = al_cat(pfx, "_dn");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ru 215973988", _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("tbnz"), int64_t{7}, int64_t{1}, lsw), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_sba_s("ru 1308899460;ru 1308965030", _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("b"), ldn), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("lbl"), lsw), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s("ru 1308899462;ru 1308965028", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("lbl"), ldn), _x_th_7);
  return xa_sba_s(
    "r2 1862837248 5 4;r2 789095424 4 4;r2 1862837248 7 6;r2 789095424 6 6;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0",
    _x_th_8
  );
}

/// Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
/// Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
// local
[[nodiscard]] AlVal xa_r5a_nv12_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lr5a_nv12;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ub 7 15 0 3;mr 12 6;ru 1325918195;tbnz 7 0 .Lr5a_nvf",
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{19077}, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{26149}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{6419}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{13320}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{33050}, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_dup_s4_full(int64_t{25}, int64_t{-14234}, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_r5a_dup_s4_full(int64_t{26}, int64_t{8708}, _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_sba_s("l .Lr5a_nvs_lp", _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_r5a_nv12_ld(".Lr5a_nvs", _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_r5a_dup_s4_full(int64_t{18}, int64_t{-17685}, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_r5a_vp8_yuv8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_sba_s("v-mov 0 28;v-mov 4 29;v-mov 6 30", _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_r5a_vp8_yuv8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_sba_s(
    "r2 773924864 16 0;r2 773924864 17 4;r2 773924864 18 6;r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvs_lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_nvf",
    _x_th_15
  );
  [[maybe_unused]] const auto _x_th_17 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{91881}, _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{-22554}, _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{-46802}, _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{116130}, _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = xa_sba_s("mz 14 128 0;r2 1308756992 26 14;l .Lr5a_nvf_lp", _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = xa_r5a_nv12_ld(".Lr5a_nvf", _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = xa_sba_s("v-sub h8 4 4 26;v-sub h8 5 5 26;v-sub h8 6 6 26;v-sub h8 7 7 26", _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = xa_r5a_jpeg_ycc8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = xa_sba_s("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = xa_r5a_jpeg_ycc8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_26);
  return xa_sba_s(
    "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvf_lp;mr 0 6;b .Lr5a_col_r",
    _x_th_27
  );
}

/// Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
// local
[[nodiscard]] AlVal xa_r5a_color_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_color_row_onto(_x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_r5a_color_rgb420_onto(_x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_r5a_color_onto(_x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_r5a_nv12_onto(_x_th_5);
    return xa_sba_s("l .Lr5a_col_z;mz 0 0 0;l .Lr5a_col_r;sx 31 28 224;ret", _x_th_6);
  }());
}

/// Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
// local
[[nodiscard]] AlVal xa_r5a_jprog_idct_onto(auto acc) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "l .Lr5a_jprog_idct;si 31 31 640;sx 19 31 512;sx 20 31 520;sx 21 31 528;sx 22 31 536;sx 23 31 544;sx 24 31 552;sx 25 31 560;sx 26 31 568;sx 27 31 576;mr 19 1;mr 20 2;mr 21 3;mr 22 15;mr 23 4;ub 24 15 61 60;mz 25 0 0;l .Lr5a_jpi_by;cr 25 23;bc hs .Lr5a_jpi_dn;mz 26 0 0;l .Lr5a_jpi_bx;cr 26 22;bc hs .Lr5a_jpi_byn;mul 6 25 22;ar 6 6 26;al 6 20 6 7;ub 0 25 61 60;mul 27 0 24;al 27 27 26 3;ar 27 27 19;lx 0 6 0;ub 0 0 16 63;mz 7 8 0;l .Lr5a_jpi_dck;ar 1 6 7;lx 1 1 0;orr-r 0 0 1;ai 7 7 8;ci 7 128;bc lo .Lr5a_jpi_dck;cbnz 0 .Lr5a_jpi_fl;ldr-h 0 6 0;sb 0 0 0 15;ldr-h 1 21 0;sb 1 1 0 15;mul 0 0 1;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jpi_dc1;mz 0 0 0;l .Lr5a_jpi_dc1;ci 0 255;bc le .Lr5a_jpi_dc2;mz 0 255 0;l .Lr5a_jpi_dc2;r2 1308691456 0 0;mr 1 27;mz 2 8 0;l .Lr5a_jpi_dcl;str-d 0 1 0;ar 1 1 24;si 2 2 1;cbnz 2 .Lr5a_jpi_dcl;b .Lr5a_jpi_bxn;l .Lr5a_jpi_fl;mz 7 0 0;ai 8 21 128",
      _x_th_1
    );
    return xa_sba_s(
      "l .Lr5a_jpi_sc;al 9 6 7 1;ldr-h 0 9 0;sb 0 0 0 15;al 10 21 7 1;ldr-h 1 10 0;sb 1 1 0 15;mul 0 0 1;ar 11 8 7;lb 2 11 0;ai 12 31 0;al 12 12 2 2;sw 0 12 0;ai 7 7 1;ci 7 64;bc lo .Lr5a_jpi_sc",
      _x_th_2
    );
  }();
  const auto a1 = xa_r5a_idct_pass_onto(
    a0,
    ".Lr5a_jpip1",
    int64_t{0},
    int64_t{0},
    int64_t{1024},
    int64_t{11}
  );
  const auto a2 = xa_r5a_trn_quad(
    xa_r5a_trn_quad(
      xa_r5a_trn_quad(
        xa_r5a_trn_quad(a1, int64_t{0}, int64_t{256}),
        int64_t{16},
        int64_t{384}
      ),
      int64_t{128},
      int64_t{272}
    ),
    int64_t{144},
    int64_t{400}
  );
  const auto a3 = xa_r5a_idct_pass_onto(
    a2,
    ".Lr5a_jpip2",
    int64_t{256},
    int64_t{0},
    int64_t{131072},
    int64_t{18}
  );
  [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_st8_half(
    xa_r5a_idct_st8_half(
      [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = a3;
        [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{27}, int64_t{128}, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{27}), _x_th_2);
        return al_cons(sexp(al_sym("mov-rr"), int64_t{1}, int64_t{24}), _x_th_3);
      }(),
      int64_t{0}
    ),
    int64_t{16}
  );
  return xa_sba_s(
    "l .Lr5a_jpi_bxn;ai 26 26 1;b .Lr5a_jpi_bx;l .Lr5a_jpi_byn;ai 25 25 1;b .Lr5a_jpi_by;l .Lr5a_jpi_dn;lx 19 31 512;lx 20 31 520;lx 21 31 528;lx 22 31 536;lx 23 31 544;lx 24 31 552;lx 25 31 560;lx 26 31 568;lx 27 31 576;ai 31 31 640;mz 0 1 0;b .Lr5a_jd_r",
    _x_th_1
  );
}

/// Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT).
// local
[[nodiscard]] AlVal xa_r5a_jdec_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 5 8;bc eq .Lr5a_jprog_idct;ci 5 2;bc ne .Lr5a_jd_z",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_jdec_row_onto(_x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_r5a_jprog_idct_onto(_x_th_3);
    return xa_sba_s("l .Lr5a_jd_z;mz 0 0 0;l .Lr5a_jd_r;sx 31 28 224;ret", _x_th_4);
  }());
}

/// Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
// local
[[nodiscard]] AlVal xa_r5a_jenc_emit_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    "l .Lr5a_jtok_emit;cbnz 5 .Lr5a_je_z;lw 5 1 0;ar 5 1 5;lw 8 1 4;si 8 8 16;ar 8 1 8;ldur-x 12 1 12;lw 13 1 20;mz 9 0 0;mz 14 257 0;movk 14 257 1;mz 15 32896 0;movk 15 32896 1;l .Lr5a_je14_lp;cr 9 4;bc hs .Lr5a_je14_dr;cr 5 8;bc hi .Lr5a_je14_dr;ldr-rw 7 2 9 1;ub 6 7 26 31;cbnz 6 .Lr5a_je14_dr;ub 11 7 16 25;ldr-rw 0 3 11 1;ub 6 0 16 31;ub 0 0 0 15;ub 11 7 12 15;ar 10 6 11;ci 10 32;bc hi .Lr5a_je14_dr;lslv 0 0 11;ub 7 7 0 11;orr-r 0 0 7;lslv 12 12 10;orr-r 12 12 0;ar 13 13 10;ci 13 32;bc lo .Lr5a_je14_nx;si 13 13 32;lsrv 0 12 13;ub 0 0 0 31;mvn-r 6 0;sr 6 6 14;and-r 6 6 0;and-r 6 6 15;cbnz 6 .Lr5a_je14_ff;rev32 0 0;sw 0 5 0;ai 5 5 4;b .Lr5a_je14_nx;l .Lr5a_je14_ff;rev32 0 0;mz 6 4 0;l .Lr5a_je14_fl;ub 7 0 0 7;str-b 7 5 0;ai 5 5 1;ci 7 255;bc ne .Lr5a_je14_fn;str-b 31 5 0;ai 5 5 1;l .Lr5a_je14_fn;ub 0 0 8 63;si 6 6 1;cbnz 6 .Lr5a_je14_fl;l .Lr5a_je14_nx;ai 9 9 1;b .Lr5a_je14_lp",
    _x_th_1
  );
  return xa_sba_s(
    "l .Lr5a_je14_dr;ci 13 8;bc lo .Lr5a_je14_ms;si 13 13 8;lsrv 6 12 13;ub 6 6 0 7;str-b 6 5 0;ai 5 5 1;ci 6 255;bc ne .Lr5a_je14_dr;str-b 31 5 0;ai 5 5 1;b .Lr5a_je14_dr;l .Lr5a_je14_ms;mz 6 1 0;lslv 6 6 13;si 6 6 1;and-r 12 12 6;sr 5 5 1;sw 5 1 0;stur-x 12 1 12;sw 13 1 20;sw 9 1 56;mz 0 1 0;b .Lr5a_je_r",
    _x_th_2
  );
}

/// Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
// local
[[nodiscard]] AlVal xa_r5a_jenc_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 14;bc eq .Lr5a_jtok_emit;ci 0 15;bc ne .Lr5a_je_z;ci 5 0;bc eq .Lr5a_jenc_row;ci 5 1;bc eq .Lr5a_jenc_row;ci 5 4;bc eq .Lr5a_jenc_row;ci 5 5;bc eq .Lr5a_jenc_row;ci 5 11;bc eq .Lr5a_jenc_row;ci 5 12;bc eq .Lr5a_jenc_row;ci 5 13;bc eq .Lr5a_jenc_row;ci 5 15;bc ne .Lr5a_je_z",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_r5a_jenc_row_onto(_x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_r5a_jenc_emit_onto(_x_th_3);
    return xa_sba_s("l .Lr5a_je_z;mz 0 0 0;l .Lr5a_je_r;sx 31 28 224;ret", _x_th_4);
  }());
}

/// --- Hand-assembled AArch64 ARMv8.0 NEON SIMD Batch Leaf (`rt_simd_batch_hw`) ---
/// Materialize 32-bit unsigned constant `v` into AArch64 GPR `r`.
// local
[[nodiscard]] AlVal xa_sba_li32(auto r, auto v, auto acc) {
  const auto lo = (v & int64_t{65535});
  const auto hi = (al_shr(v, int64_t{16}) & int64_t{65535});
  if (hi == int64_t{0}) {
    return al_cons(al_list(al_sym("movz"), r, lo, int64_t{0}), acc);
  } else {
    return al_cons(al_list(al_sym("movk"), r, hi, int64_t{1}), al_cons(al_list(al_sym("movz"), r, lo, int64_t{0}), acc));
  }
}

/// Broadcast 32-bit constant `v` into NEON `s4` vector register `vd` via `x14`.
// local
[[nodiscard]] AlVal xa_sba_dup(auto vd, auto v, auto acc) {
  return al_cons(al_list(al_sym("v-dup-gpr"), al_sym("s4"), vd, int64_t{14}), xa_sba_li32(int64_t{14}, v, acc));
}

/// Broadcast space-separated `vd val` pairs from string `s[i..n)`.
// local
[[nodiscard]] AlVal xa_sba_dups_lp(auto s, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto s1 = al_string_find(s, " ", i);
    const auto s2 = al_string_find(s, " ", al_fx_add(s1, int64_t{1}));
    const auto e = al_if((s2 < int64_t{0}), [&]() { return n; }, [&]() { return s2; });
    return xa_sba_dups_lp(
      s,
      al_fx_add(e, int64_t{1}),
      n,
      xa_sba_dup(
        xa_sba_du(s, i, s1, int64_t{0}),
        xa_sba_du(s, al_fx_add(s1, int64_t{1}), e, int64_t{0}),
        acc
      )
    );
  }
}

/// Broadcast space-separated `vd val` pairs from string `s` onto `acc`.
// local
[[nodiscard]] AlVal xa_sba_dups(auto s, auto acc) {
  if (al_equal(s, "")) {
    return acc;
  } else {
    return xa_sba_dups_lp(s, int64_t{0}, al_len(s), acc);
  }
}

/// Emit NEON `shl.4s vd, vn, #s`.
// local
[[nodiscard]] AlVal xa_sba_shl(auto vd, auto vn, auto s, auto acc) {
  return al_cons(xa_r4a_r2((int64_t{1327518720} | al_shl(s, int64_t{16})), vd, vn), acc);
}

/// Emit NEON `sshr.4s vd, vn, #s`.
// local
[[nodiscard]] AlVal xa_sba_sshr(auto vd, auto vn, auto s, auto acc) {
  return al_cons(xa_r4a_r2(
    (int64_t{1327498240} | al_shl(al_fx_sub(int64_t{32}, s), int64_t{16})),
    vd,
    vn
  ), acc);
}

/// Emit NEON unsigned 32x32->64 high-multiply `(vn * vm) >> sh` into `vd` using scratch `t0, t1`.
// local
[[nodiscard]] AlVal xa_sba_mulhi(auto vd, auto vn, auto vm, auto sh, auto t0, auto t1, auto acc) {
  const auto a0 = al_cons(xa_r4a_r3(int64_t{1856028672}, t1, vn, vm), al_cons(xa_r4a_r3(int64_t{782286848}, t0, vn, vm), acc));
  if (sh == int64_t{32}) {
    return al_cons(xa_r4a_r3(int64_t{1317033984}, vd, t0, t1), a0);
  } else {
    const auto shw = (int64_t{1866466304} | al_shl(al_fx_sub(int64_t{64}, sh), int64_t{16}));
    return al_cons(xa_r4a_r3(int64_t{1317017600}, vd, t0, t1), al_cons(xa_r4a_r2(shw, t1, t1), al_cons(xa_r4a_r2(shw, t0, t0), a0)));
  }
}

/// Emit branchless lane-wise `vx == 0 ? 1 : 0` into `vd` (`vz = 0`, `v1 = 1`).
// local
[[nodiscard]] AlVal xa_sba_isz(auto vd, auto vx, auto vz, auto v1, auto vt, auto acc) {
  return al_cons(al_list(al_sym("v-eor"), al_sym("b16"), vd, vd, v1), al_cons(al_list(al_sym("v-ushr"), al_sym("s4"), vd, vd, int64_t{31}), al_cons(al_list(al_sym("v-orr"), al_sym("b16"), vd, vx, vt), al_cons(al_list(al_sym("v-sub"), al_sym("s4"), vt, vz, vx), acc))));
}

/// Emit 4-key scalar `fmix64` spilling lo32 / (hi32 | 1) to `[sp + 0..31]`.
// local
[[nodiscard]] AlVal xa_sba_fmix4(auto k, auto acc) {
  if (k >= int64_t{4}) {
    return acc;
  } else {
    return xa_sba_fmix4(
      (k + int64_t{1}),
      al_cons(al_list(al_sym("str-w"), int64_t{6}, int64_t{31}, (int64_t{16} + (k * int64_t{4}))), xa_sba_s(
        "ubfm 6 6 32 63;movz 7 1 0;orr-r 6 6 7",
        al_cons(al_list(al_sym("str-w"), int64_t{6}, int64_t{31}, (k * int64_t{4})), xa_sba_s(
          "eor-r 6 6 14;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 12;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 13;ubfm 7 6 33 63;eor-r 6 6 7",
          al_cons(al_list(al_sym("ldr-x"), int64_t{6}, int64_t{2}, (k * int64_t{8})), acc)
        ))
      ))
    );
  }
}

/// Emit 4-lane NEON Murmur3 finalizer + Lemire fast-range column index into `vd`.
// local
[[nodiscard]] AlVal xa_sba_col4(auto vd, auto vn, auto acc) {
  return xa_sba_mulhi(
    vd,
    vd,
    int64_t{22},
    int64_t{32},
    int64_t{4},
    int64_t{5},
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("v-ushr"), al_sym("s4"), int64_t{4}, vn, int64_t{16}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("v-eor"), al_sym("b16"), vd, vn, int64_t{4}), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("v-mul"), al_sym("s4"), vd, vd, int64_t{20}), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("v-ushr"), al_sym("s4"), int64_t{4}, vd, int64_t{13}), _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("v-eor"), al_sym("b16"), vd, vd, int64_t{4}), _x_th_5);
      [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("v-mul"), al_sym("s4"), vd, vd, int64_t{21}), _x_th_6);
      [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("v-ushr"), al_sym("s4"), int64_t{4}, vd, int64_t{16}), _x_th_7);
      return al_cons(al_list(al_sym("v-eor"), al_sym("b16"), vd, vd, int64_t{4}), _x_th_8);
    }()
  );
}

/// Emit one CMS3 row saturating-add (`add-p`) or running-min lookup for lane offset `o`.
// local
[[nodiscard]] AlVal xa_sba_cms_row(auto r, auto o, auto base, auto add_p, auto acc) {
  return xa_sba_s(
    [&]() -> AlVal {
      if (al_truthy(add_p)) {
        return "ldr-w 7 6 0;sbfm 7 7 0 31;add-r 7 7 15;cmp-r 7 16;csel 7 16 7 \"gt\";str-w 7 6 0";
      } else if (r == int64_t{0}) {
        return "ldr-w 7 6 0;sbfm 7 7 0 31";
      } else {
        return "ldr-w 8 6 0;sbfm 8 8 0 31;cmp-r 8 7;csel 7 8 7 \"lt\"";
      }
    }(),
    al_cons(al_list(al_sym("add-r"), int64_t{6}, base, int64_t{6}), al_cons(al_list(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{62}, int64_t{61}), al_cons(al_list(al_sym("ldr-w"), int64_t{6}, int64_t{31}, ((r * int64_t{16}) + o)), acc)))
  );
}

/// Apply 4-key CMS3 row updates or unbiased min-sum accumulation across all 3 rows.
// local
[[nodiscard]] AlVal xa_sba_cms_apply4(auto j, auto add_p, auto acc) {
  if (j >= int64_t{4}) {
    return acc;
  } else {
    const auto o = (j * int64_t{4});
    const auto a1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = xa_sba_cms_row(int64_t{0}, o, int64_t{1}, add_p, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_sba_cms_row(int64_t{1}, o, int64_t{10}, add_p, _x_th_2);
      return xa_sba_cms_row(int64_t{2}, o, int64_t{11}, add_p, _x_th_3);
    }();
    return xa_sba_cms_apply4(
      (j + int64_t{1}),
      add_p,
      al_if(al_truthy(add_p), [&]() { return a1; }, [&]() { return xa_sba_s("add-r 7 7 16;add-r 15 15 7", a1); })
    );
  }
}

/// Emit 4-key NEON CMS3 add (`add-p = t`) or query-sum (`add-p = nil`) loop body.
// local
[[nodiscard]] AlVal xa_sba_cms_loop(auto lbl_l, auto add_p, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = al_cons(al_list(al_sym("lbl"), lbl_l), acc);
  [[maybe_unused]] const auto _x_th_2 = xa_sba_fmix4(int64_t{0}, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_sba_s(
    "add-i 2 2 32;ldr-q 0 31 0;ldr-q 1 31 16;v-add s4 2 0 1;v-add s4 3 2 1",
    _x_th_2
  );
  [[maybe_unused]] const auto _x_th_4 = xa_sba_col4(int64_t{0}, int64_t{0}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_sba_col4(int64_t{2}, int64_t{2}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_col4(int64_t{3}, int64_t{3}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s("str-q 0 31 0;str-q 2 31 16;str-q 3 31 32", _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_sba_cms_apply4(int64_t{0}, add_p, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(al_list(al_sym("sub-i"), int64_t{17}, int64_t{17}, int64_t{4}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(al_list(al_sym("cbnz"), int64_t{17}, lbl_l), _x_th_9);
  return xa_sba_s(
    (al_truthy(add_p) ? "add-i 31 31 64;mov-rr 0 4;b .Lsba_ret" : "add-i 31 31 64;mov-rr 0 15;b .Lsba_ret"),
    _x_th_10
  );
}

/// Emit one unary or binary 4-lane NEON vector loop arm (`op` in `2..6`).
// local
[[nodiscard]] AlVal xa_sba_op_loop(auto le, auto ll, auto two_p, auto pre, auto body, auto acc) {
  [[maybe_unused]] const auto _x_th_1 = al_cons(al_list(al_sym("lbl"), le), acc);
  [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
    (al_truthy(two_p) ? "mov-rr 6 2;mov-rr 7 3;mov-rr 8 1;mov-rr 9 4" : "mov-rr 6 2;mov-rr 7 1;mov-rr 8 4"),
    _x_th_1
  );
  [[maybe_unused]] const auto _x_th_3 = xa_sba_dups(pre, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("lbl"), ll), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_sba_s((al_truthy(two_p) ? "ldr-q 0 6 0;ldr-q 1 7 0" : "ldr-q 0 6 0"), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_sba_s(body, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_sba_s(
    (al_truthy(two_p) ? "str-q 0 8 0;add-i 6 6 16;add-i 7 7 16;add-i 8 8 16;sub-i 9 9 4" : "str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4"),
    _x_th_6
  );
  [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("cbnz"), (al_truthy(two_p) ? int64_t{9} : int64_t{8}), ll), _x_th_7);
  return xa_sba_s("mov-rr 0 4;b .Lsba_ret", _x_th_8);
}

/// Emit AArch64 NEON `rt_simd_batch_hw(x0=opm, x1=p0, x2=p1, x3=p2, x4=p3, x5=p4) -> x0`.
// local
[[nodiscard]] AlVal xa_a64_simd_batch_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = xa_sba_s(
      "ubfm 0 0 0 7;cmp-i 0 0;bcond \"eq\" .Lsba_0;cmp-i 0 1;bcond \"eq\" .Lsba_1;cmp-i 0 2;bcond \"eq\" .Lsba_2;cmp-i 0 3;bcond \"eq\" .Lsba_3;cmp-i 0 4;bcond \"eq\" .Lsba_4;cmp-i 0 5;bcond \"eq\" .Lsba_5;cmp-i 0 6;bcond \"eq\" .Lsba_6;cmp-i 0 7;bcond \"eq\" .Lsba_7;cmp-i 0 8;bcond \"eq\" .Lsba_8;movz 0 0 0;b .Lsba_ret;lbl .Lsba_0;mov-rr 6 2;mov-rr 7 4",
      _x_th_1
    );
    [[maybe_unused]] const auto _x_th_3 = xa_sba_dups("16 1887938 17 0", _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_sba_s(
      "lbl .Lsba_0c;ldr-q 0 6 0;a 0 0 16;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_0c;r2 1857071104 0 17;r2 505806848 8 0",
      _x_th_3
    );
    [[maybe_unused]] const auto _x_th_5 = xa_sba_li32(int64_t{9}, int64_t{74217275}, _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_sba_s("cmp-r 8 9;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4", _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_sba_dups(
      "16 1888244 17 30103606 18 146097 19 2939745 20 1461 21 2141 22 197913 23 31345 24 3 25 100 26 3200 27 12 28 1",
      _x_th_6
    );
    [[maybe_unused]] const auto _x_th_8 = xa_sba_s("lbl .Lsba_0l;ldr-q 0 6 0;a 0 0 16", _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_sba_shl(int64_t{0}, int64_t{0}, int64_t{2}, _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_sba_s("a 0 0 24", _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = xa_sba_mulhi(
      int64_t{1},
      int64_t{0},
      int64_t{17},
      int64_t{42},
      int64_t{2},
      int64_t{3},
      _x_th_10
    );
    [[maybe_unused]] const auto _x_th_12 = xa_sba_s("m 2 1 18;s 0 0 2;u 0 0 2", _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = xa_sba_shl(int64_t{0}, int64_t{0}, int64_t{2}, _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = xa_sba_s("a 0 0 24", _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = xa_sba_mulhi(
      int64_t{2},
      int64_t{0},
      int64_t{19},
      int64_t{32},
      int64_t{3},
      int64_t{4},
      _x_th_14
    );
    [[maybe_unused]] const auto _x_th_16 = xa_sba_s("m 3 2 20;s 0 0 3;u 0 0 2;m 0 0 21;a 0 0 22;u 3 0 16", _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = xa_sba_shl(int64_t{0}, int64_t{0}, int64_t{16}, _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = xa_sba_s(
      "u 0 0 16;m 0 0 23;u 0 0 26;a 0 0 28;a 4 3 24;u 4 4 4;m 5 1 25;a 5 5 2;a 5 5 4;s 5 5 26;m 1 4 27;s 3 3 1",
      _x_th_17
    );
    [[maybe_unused]] const auto _x_th_19 = xa_sba_shl(int64_t{5}, int64_t{5}, int64_t{9}, _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = xa_sba_shl(int64_t{3}, int64_t{3}, int64_t{5}, _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = xa_sba_s(
      "o 5 5 3;o 0 5 0;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_0l;mov-rr 0 4;b .Lsba_ret;lbl .Lsba_1;mov-rr 6 2;mov-rr 7 4",
      _x_th_20
    );
    [[maybe_unused]] const auto _x_th_22 = xa_sba_dups("16 0 17 0 18 3199 19 83887 20 100 21 3 22 1 23 0 24 2 25 14", _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = xa_sba_s("lbl .Lsba_1c;ldr-q 0 6 0", _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = xa_sba_sshr(int64_t{1}, int64_t{0}, int64_t{9}, _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = xa_sba_shl(int64_t{2}, int64_t{0}, int64_t{23}, _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = xa_sba_s("u 2 2 28", _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = xa_sba_shl(int64_t{0}, int64_t{0}, int64_t{27}, _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = xa_sba_s("u 0 0 27;a 3 1 18;r3 1856005120 16 16 3;s 4 2 22", _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = xa_sba_shl(int64_t{4}, int64_t{4}, int64_t{2}, _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = xa_sba_s(
      "r3 1856005120 17 17 4;s 4 0 22;r3 1856005120 17 17 4;a 3 3 22;u 4 3 2;m 5 4 19;u 5 5 21;n 1 3 21",
      _x_th_29
    );
    [[maybe_unused]] const auto _x_th_31 = xa_sba_isz(int64_t{1}, int64_t{1}, int64_t{23}, int64_t{22}, int64_t{4}, _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = xa_sba_s("m 4 5 20;s 3 3 4;s 4 23 3;o 3 3 4;u 3 3 31;n 5 5 21", _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = xa_sba_isz(int64_t{5}, int64_t{5}, int64_t{23}, int64_t{22}, int64_t{4}, _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = xa_sba_s("o 3 3 5;n 1 1 3;s 3 2 24", _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = xa_sba_isz(int64_t{3}, int64_t{3}, int64_t{23}, int64_t{22}, int64_t{4}, _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = xa_sba_s("u 4 2 3;a 4 2 4;n 4 4 22;a 0 0 25;s 0 0 4", _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = xa_sba_shl(int64_t{5}, int64_t{3}, int64_t{1}, _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = xa_sba_s(
      "n 3 3 1;s 5 5 3;a 0 0 5;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_1c;r2 1857071104 0 16;r2 505806848 8 0",
      _x_th_37
    );
    [[maybe_unused]] const auto _x_th_39 = xa_sba_li32(int64_t{9}, int64_t{203199}, _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = xa_sba_s(
      "cmp-r 8 9;bcond \"hi\" .Lsba_err;r2 1857071104 0 17;r2 505806848 8 0;cmp-i 8 44;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4",
      _x_th_39
    );
    [[maybe_unused]] const auto _x_th_41 = xa_sba_dups("16 3200 20 153 22 13108 23 365 25 1888245 26 12", _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = xa_sba_s("lbl .Lsba_1l;ldr-q 0 6 0", _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = xa_sba_sshr(int64_t{1}, int64_t{0}, int64_t{9}, _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = xa_sba_shl(int64_t{2}, int64_t{0}, int64_t{23}, _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = xa_sba_s("u 2 2 28", _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = xa_sba_shl(int64_t{0}, int64_t{0}, int64_t{27}, _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = xa_sba_s(
      "u 0 0 27;s 3 2 21;u 3 3 31;s 1 1 3;a 1 1 16;u 4 1 2;m 5 4 19;u 5 5 21;s 4 4 5;u 5 5 2;a 4 4 5;s 2 2 21;m 5 3 26;a 2 2 5;m 2 2 20;a 2 2 24;m 2 2 22;u 2 2 16;m 1 1 23;a 1 1 4;a 2 2 0;a 0 1 2;s 0 0 25;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_1l;mov-rr 0 4;b .Lsba_ret",
      _x_th_46
    );
    [[maybe_unused]] const auto _x_th_48 = xa_sba_op_loop(
      ".Lsba_2",
      ".Lsba_2l",
      true,
      "16 2147483648",
      "e 0 0 16;e 1 1 16;r3 1855982592 0 0 1;e 0 0 16",
      _x_th_47
    );
    [[maybe_unused]] const auto _x_th_49 = xa_sba_op_loop(".Lsba_3", ".Lsba_3l", true, "", "v-smin s4 0 0 1", _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = xa_sba_op_loop(".Lsba_4", ".Lsba_4l", nullptr, "", "r2 1329005568 0 0", _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = xa_sba_op_loop(
      ".Lsba_5",
      ".Lsba_5l",
      nullptr,
      "",
      "r2 1329026048 0 0;u 0 0 28",
      _x_th_50
    );
    [[maybe_unused]] const auto _x_th_52 = xa_sba_op_loop(
      ".Lsba_6",
      ".Lsba_6l",
      nullptr,
      "",
      "r2 1329288192 0 0;u 0 0 27",
      _x_th_51
    );
    [[maybe_unused]] const auto _x_th_53 = xa_sba_s(
      "lbl .Lsba_7;b .Lsba_cms;lbl .Lsba_8;lbl .Lsba_cms;sub-i 31 31 64;ubfm 10 3 62 61;add-r 10 1 10;ubfm 11 3 61 60;add-r 11 1 11;movz 12 36045 0;movk 12 60757 1;movk 12 45015 2;movk 12 65361 3;movz 13 60499 0;movk 13 6789 1;movk 13 47614 2;movk 13 50382 3;mov-rr 17 4",
      _x_th_52
    );
    [[maybe_unused]] const auto _x_th_54 = xa_sba_dups("20 2246822507 21 3266489909", _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = xa_sba_s(
      "v-dup-gpr s4 22 3;cmp-i 0 8;bcond \"eq\" .Lsba_8p;ldr-x 14 5 0;ldr-x 15 5 8",
      _x_th_54
    );
    [[maybe_unused]] const auto _x_th_56 = xa_sba_li32(int64_t{16}, int64_t{2147483647}, _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = xa_sba_cms_loop(".Lsba_7l", true, _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = xa_sba_s("lbl .Lsba_8p;mov-rr 14 5;movz 15 0 0", _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = xa_sba_li32(int64_t{16}, int64_t{2147483648LL}, _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = xa_sba_cms_loop(".Lsba_8l", nullptr, _x_th_59);
    return xa_sba_s("lbl .Lsba_err;movn 0 0 0;lbl .Lsba_ret;str-x 31 28 224;ret", _x_th_60);
  }());
}

/// Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
[[nodiscard]] AlVal xa_a64_r5_media_leaf_ir(auto fname, auto lbl) {
  if (al_equal(fname, "rt_r5_png_unfilter_hw")) {
    return xa_r5a_png_unfilter_ir(lbl);
  } else if (al_equal(fname, "rt_r5_media_ext_hw")) {
    return xa_r5a_media_ext_ir(lbl);
  } else if (al_equal(fname, "rt_r5_inflate_hw")) {
    return xa_r5a_inflate_ir(lbl);
  } else if (al_equal(fname, "rt_r5_color_hw")) {
    return xa_r5a_color_ir(lbl);
  } else if (al_equal(fname, "rt_r5_jdec_hw")) {
    return xa_r5a_jdec_ir(lbl);
  } else if (al_equal(fname, "rt_r5_jenc_hw")) {
    return xa_r5a_jenc_ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8l_xform_hw")) {
    return xa_r5a_vp8l_xform_ir(lbl);
  } else if (al_equal(fname, "rt_r5_idct8x8_hw")) {
    return xa_r5a_idct8x8_ir(lbl);
  } else if (al_equal(fname, "rt_r5_fdct8x8_hw")) {
    return xa_r5a_fdct8x8_ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8_lpf_hw")) {
    return xa_r5a_vp8_lpf_ir(lbl);
  } else if (al_equal(fname, "rt_simd_batch_hw")) {
    return xa_a64_simd_batch_ir(lbl);
  } else {
    return nullptr;
  }
}

/// AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
/// Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_reload() {
  return sexp(
    al_sym("set!"),
    al_sym("bw"),
    sexp(
      al_sym("shr"),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("rp")),
        sexp(al_sym("shr"), al_sym("q"), int64_t{3})
      ),
      sexp(al_sym("and"), al_sym("q"), int64_t{7})
    )
  );
}

/// Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_look(auto off, auto is_b) {
  return al_quasiquote(sexp(
    al_sym("progn"),
    sexp(
      al_sym("set!"),
      al_sym("e"),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(
          al_sym("load"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("vt")),
          sexp(
            al_sym("+"),
            al_unquote(off),
            sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("bw"), int64_t{1023}), int64_t{2})
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("=="),
        sexp(
          al_sym("and"),
          al_unquote(al_if(al_truthy(is_b), [&]() { return sexp(al_sym("shr"), al_sym("e"), int64_t{8}); }, [&]() { return al_sym("e"); })),
          int64_t{15}
        ),
        int64_t{15}
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("sb"),
            al_sym("i64"),
            al_unquote(al_if(al_truthy(is_b), [&]() { return sexp(al_sym("and"), al_sym("e"), int64_t{7}); }, [&]() { return sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{7}); }))
          ),
          sexp(
            al_sym("ix"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("shr"),
                  al_sym("e"),
                  al_unquote((al_truthy(is_b) ? int64_t{12} : int64_t{8}))
                ),
                int64_t{65535}
              ),
              sexp(
                al_sym("and"),
                sexp(al_sym("shr"), al_sym("bw"), int64_t{10}),
                sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("sb")), int64_t{1})
              )
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("sb"), int64_t{1}),
            sexp(al_sym(">"), al_sym("sb"), int64_t{5}),
            sexp(al_sym("u>="), al_sym("ix"), al_sym("sec_len"))
          ),
          sexp(al_sym("set!"), al_sym("e"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("e"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("secp")),
                sexp(al_sym("shl"), al_sym("ix"), int64_t{2})
              )
            )
          )
        )
      )
    )
  ));
}

/// Consumes the low `ln` bits of bw (advancing q by ln).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_eat(auto ln) {
  return al_quasiquote(sexp(
    al_sym("let"),
    sexp(sexp(al_sym("k"), al_sym("i64"), al_unquote(ln))),
    sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("+"), al_sym("q"), al_sym("k"))),
    sexp(al_sym("set!"), al_sym("bw"), sexp(al_sym("shr"), al_sym("bw"), al_sym("k")))
  ));
}

/// Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_prefix(auto code, auto v, auto rl) {
  return al_quasiquote(sexp(
    al_sym("if"),
    sexp(al_sym("u<"), al_unquote(code), int64_t{4}),
    sexp(al_sym("set!"), al_unquote(v), sexp(al_sym("+"), al_unquote(code), int64_t{1})),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("eb"),
          al_sym("i64"),
          sexp(al_sym("shr"), sexp(al_sym("-"), al_unquote(code), int64_t{2}), int64_t{1})
        )
      ),
      al_unquote(al_if(al_truthy(rl), [&]() { return xa_r5a_vp8l_reload(); }, [&]() { return sexp(al_sym("progn")); })),
      sexp(
        al_sym("set!"),
        al_unquote(v),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("shl"),
              sexp(al_sym("+"), int64_t{2}, sexp(al_sym("and"), al_unquote(code), int64_t{1})),
              al_sym("eb")
            ),
            sexp(
              al_sym("and"),
              al_sym("bw"),
              sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("eb")), int64_t{1})
            )
          ),
          int64_t{1}
        )
      ),
      al_unquote(xa_r5a_vp8l_eat(al_sym("eb")))
    )
  ));
}

/// Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_emit() {
  return sexp(
    al_sym("progn"),
    sexp(
      al_sym("store"),
      al_sym("i32"),
      sexp(al_sym("i64->ptr"), al_sym("dp")),
      sexp(al_sym("shl"), al_sym("i"), int64_t{2}),
      sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym(">"), al_sym("cb"), int64_t{0}),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        sexp(al_sym("i64->ptr"), al_sym("ccp")),
        sexp(
          al_sym("shl"),
          sexp(
            al_sym("shr"),
            sexp(
              al_sym("and"),
              sexp(al_sym("*"), al_sym("px"), int64_t{506832829}),
              int64_t{4294967295LL}
            ),
            al_sym("ccsh")
          ),
          int64_t{2}
        ),
        sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
      )
    ),
    sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
    sexp(al_sym("set!"), al_sym("p"), al_sym("q"))
  );
}

/// Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_lz77() {
  return sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("u>"), al_sym("dist"), al_sym("i")),
      sexp(al_sym("u>"), al_sym("ml"), sexp(al_sym("-"), al_sym("n"), al_sym("i")))
    ),
    sexp(al_sym("set!"), al_sym("st"), int64_t{-10}),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{0})),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("k"), al_sym("ml")),
        sexp(
          al_sym("set!"),
          al_sym("px"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("dp")),
              sexp(
                al_sym("shl"),
                sexp(al_sym("-"), sexp(al_sym("+"), al_sym("i"), al_sym("k")), al_sym("dist")),
                int64_t{2}
              )
            )
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("dp")),
          sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("i"), al_sym("k")), int64_t{2}),
          sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("cb"), int64_t{0}),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            sexp(al_sym("i64->ptr"), al_sym("ccp")),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("shr"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("*"), al_sym("px"), int64_t{506832829}),
                  int64_t{4294967295LL}
                ),
                al_sym("ccsh")
              ),
              int64_t{2}
            ),
            sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
          )
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
      ),
      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("ml"))),
      sexp(al_sym("set!"), al_sym("p"), al_sym("q"))
    )
  );
}

/// Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_copy() {
  return al_quasiquote(sexp(
    al_sym("if"),
    sexp(al_sym("u>="), al_sym("sym"), int64_t{280}),
    sexp(
      al_sym("if"),
      sexp(al_sym("u>="), sexp(al_sym("-"), al_sym("sym"), int64_t{280}), al_sym("cc_sz")),
      sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("set!"),
          al_sym("px"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("ccp")),
              sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("sym"), int64_t{280}), int64_t{2})
            )
          )
        ),
        al_unquote(xa_r5a_vp8l_emit())
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("lc"), al_sym("i64"), sexp(al_sym("-"), al_sym("sym"), int64_t{256})),
        sexp(al_sym("ml"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("dc"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("dv"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("dist"), al_sym("i64"), int64_t{0})
      ),
      al_unquote(xa_r5a_vp8l_prefix(al_sym("lc"), al_sym("ml"), nullptr)),
      al_unquote(xa_r5a_vp8l_look(int64_t{16384}, nullptr)),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("e"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("set!"),
            al_sym("dc"),
            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{63})
          ),
          al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>="), al_sym("dc"), int64_t{40}),
            sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
            sexp(
              al_sym("progn"),
              al_unquote(xa_r5a_vp8l_prefix(al_sym("dc"), al_sym("dv"), true)),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("dv"), int64_t{120}),
                sexp(al_sym("set!"), al_sym("dist"), sexp(al_sym("-"), al_sym("dv"), int64_t{120})),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("b"),
                      al_sym("i64"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(al_sym("i64->ptr"), al_sym("pp")),
                          sexp(al_sym("-"), al_sym("dv"), int64_t{1})
                        )
                      )
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("dist"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("*"), sexp(al_sym("shr"), al_sym("b"), int64_t{4}), al_sym("w")),
                      sexp(al_sym("-"), int64_t{8}, sexp(al_sym("and"), al_sym("b"), int64_t{15}))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("dist"), int64_t{1}),
                    sexp(al_sym("set!"), al_sym("dist"), int64_t{1})
                  )
                )
              ),
              al_unquote(xa_r5a_vp8l_lz77())
            )
          )
        )
      )
    )
  ));
}

/// Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_rba() {
  return al_quasiquote(sexp(
    al_sym("progn"),
    al_unquote(xa_r5a_vp8l_look(int64_t{4096}, nullptr)),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("e"), int64_t{0}),
      sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("r"),
            al_sym("i64"),
            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{16}), int64_t{255})
          )
        ),
        al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
        al_unquote(xa_r5a_vp8l_look(int64_t{8192}, true)),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("e"), int64_t{0}),
          sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("b"), al_sym("i64"), sexp(al_sym("and"), al_sym("e"), int64_t{255}))),
            sexp(
              al_sym("set!"),
              al_sym("q"),
              sexp(
                al_sym("+"),
                al_sym("q"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{15})
              )
            ),
            al_unquote(xa_r5a_vp8l_reload()),
            al_unquote(xa_r5a_vp8l_look(int64_t{12288}, nullptr)),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("e"), int64_t{0}),
              sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("set!"),
                  al_sym("q"),
                  sexp(al_sym("+"), al_sym("q"), sexp(al_sym("and"), al_sym("e"), int64_t{15}))
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("px"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("and"), al_sym("e"), int64_t{4278190080LL}),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("shl"), al_sym("r"), int64_t{16}),
                      sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("g"), int64_t{8}), al_sym("b"))
                    )
                  )
                ),
                al_unquote(xa_r5a_vp8l_emit())
              )
            )
          )
        )
      )
    )
  ));
}

/// Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_m12() {
  return al_quasiquote(sexp(
    al_sym("progn"),
    al_unquote(xa_r5a_vp8l_look(int64_t{0}, nullptr)),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("e"), int64_t{0}),
      sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("set!"),
          al_sym("sym"),
          sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{4095})
        ),
        al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>="), al_sym("sym"), int64_t{256}),
          al_unquote(xa_r5a_vp8l_copy()),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("g"), al_sym("i64"), al_sym("sym"))),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("mode"), int64_t{1}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("set!"),
                  al_sym("px"),
                  sexp(al_sym("or"), al_sym("cpx"), sexp(al_sym("shl"), al_sym("g"), int64_t{8}))
                ),
                al_unquote(xa_r5a_vp8l_emit())
              ),
              al_unquote(xa_r5a_vp8l_rba())
            )
          )
        )
      )
    )
  ));
}

/// Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_m0() {
  return al_quasiquote(sexp(
    al_sym("progn"),
    sexp(
      al_sym("set!"),
      al_sym("e"),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(
          al_sym("load"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("vt")),
          sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("bw"), int64_t{1023}), int64_t{2})
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("g"), al_sym("i64"), int64_t{-1}),
        sexp(al_sym("r"), al_sym("i64"), int64_t{-1}),
        sexp(al_sym("sec"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("u<"), al_sym("e"), int64_t{16777216}),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("e"), int64_t{15}), int64_t{15})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("sb"),
              al_sym("i64"),
              sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{7})
            ),
            sexp(
              al_sym("ix"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{65535}),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("shr"), al_sym("bw"), int64_t{10}),
                  sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("sb")), int64_t{1})
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("sec"), int64_t{1}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("sb"), int64_t{1}),
              sexp(al_sym(">"), al_sym("sb"), int64_t{5}),
              sexp(al_sym("u>="), al_sym("ix"), al_sym("sec_len"))
            ),
            sexp(al_sym("set!"), al_sym("e"), int64_t{0}),
            sexp(
              al_sym("set!"),
              al_sym("e"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i32"),
                  sexp(al_sym("i64->ptr"), al_sym("secp")),
                  sexp(al_sym("shl"), al_sym("ix"), int64_t{2})
                )
              )
            )
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("e"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e"), int64_t{2147483648LL}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("set!"),
              al_sym("sym"),
              sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{4095})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("sym"), int64_t{256}),
              sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
              sexp(
                al_sym("progn"),
                al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
                al_unquote(xa_r5a_vp8l_copy())
              )
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("set!"),
              al_sym("g"),
              sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{255})
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("sec"), int64_t{0}),
                sexp(al_sym("u>="), al_sym("e"), int64_t{16777216})
              ),
              sexp(
                al_sym("set!"),
                al_sym("r"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{16}), int64_t{255})
              )
            ),
            al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("r"), int64_t{0}),
              sexp(
                al_sym("progn"),
                al_unquote(xa_r5a_vp8l_look(int64_t{4096}, nullptr)),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("e"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("set!"),
                      al_sym("r"),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{16}), int64_t{255})
                    ),
                    al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15})))
                  )
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("r"), int64_t{0}),
              sexp(
                al_sym("progn"),
                al_unquote(xa_r5a_vp8l_look(int64_t{8192}, true)),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("e"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("set!"),
                      al_sym("q"),
                      sexp(
                        al_sym("+"),
                        al_sym("q"),
                        sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{15})
                      )
                    ),
                    sexp(
                      al_sym("set!"),
                      al_sym("px"),
                      sexp(
                        al_sym("or"),
                        sexp(al_sym("and"), al_sym("e"), int64_t{4278190335LL}),
                        sexp(
                          al_sym("or"),
                          sexp(al_sym("shl"), al_sym("r"), int64_t{16}),
                          sexp(al_sym("shl"), al_sym("g"), int64_t{8})
                        )
                      )
                    ),
                    al_unquote(xa_r5a_vp8l_emit())
                  )
                )
              )
            )
          )
        )
      )
    )
  ));
}

/// Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_tile() {
  return sexp(
    al_sym("if"),
    sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
    sexp(al_sym("set!"), al_sym("st"), int64_t{1}),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("y"), al_sym("i64"), sexp(al_sym("udiv"), al_sym("i"), al_sym("w"))),
        sexp(
          al_sym("x"),
          al_sym("i64"),
          sexp(al_sym("-"), al_sym("i"), sexp(al_sym("*"), al_sym("y"), al_sym("w")))
        ),
        sexp(al_sym("gid"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("sh"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("tend"), al_sym("n")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("xe"),
              al_sym("i64"),
              sexp(
                al_sym("shl"),
                sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("x"), al_sym("sh")), int64_t{1}),
                al_sym("sh")
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("gid"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("pp")),
                sexp(
                  al_sym("+"),
                  al_sym("moff"),
                  sexp(
                    al_sym("shl"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("*"), sexp(al_sym("shr"), al_sym("y"), al_sym("sh")), al_sym("stride")),
                      sexp(al_sym("shr"), al_sym("x"), al_sym("sh"))
                    ),
                    int64_t{2}
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("tend"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), al_sym("i"), al_sym("x")),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("xe"), al_sym("w")),
                al_sym("xe"),
                al_sym("w")
              )
            )
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>="), al_sym("gid"), al_sym("cnt")),
        sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("set!"),
            al_sym("mode"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("pp")),
                sexp(al_sym("+"), int64_t{128}, sexp(al_sym("shl"), al_sym("gid"), int64_t{3}))
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("cpx"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("pp")),
                sexp(al_sym("+"), int64_t{132}, sexp(al_sym("shl"), al_sym("gid"), int64_t{3}))
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("vt"),
            sexp(
              al_sym("+"),
              al_sym("pp"),
              sexp(al_sym("+"), al_sym("vtabs_off"), sexp(al_sym("*"), al_sym("gid"), int64_t{20480}))
            )
          )
        )
      )
    )
  );
}

/// Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub).
[[nodiscard]] AlVal xa_r5a_vp8l_port_body() {
  return al_quasiquote(sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("stp"), al_sym("i64"), sexp(al_sym("+"), al_sym("dp"), al_sym("st_off"))),
      sexp(al_sym("p"), al_sym("i64"), al_sym("p0")),
      sexp(al_sym("i"), al_sym("i64"), al_sym("i0")),
      sexp(al_sym("n"), al_sym("i64"), al_sym("n0")),
      sexp(al_sym("cb"), al_sym("i64"), al_sym("cb0")),
      sexp(al_sym("w"), al_sym("i64"), al_sym("w0")),
      sexp(al_sym("sh"), al_sym("i64"), al_sym("sh0")),
      sexp(al_sym("stride"), al_sym("i64"), al_sym("str0")),
      sexp(
        al_sym("sec_len"),
        al_sym("i64"),
        sexp(
          al_sym("shr"),
          sexp(
            al_sym("-"),
            al_sym("plen"),
            sexp(al_sym("+"), al_sym("vtabs_off"), sexp(al_sym("*"), al_sym("cnt"), int64_t{20480}))
          ),
          int64_t{2}
        )
      ),
      sexp(
        al_sym("secp"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          al_sym("pp"),
          sexp(al_sym("+"), al_sym("vtabs_off"), sexp(al_sym("*"), al_sym("cnt"), int64_t{20480}))
        )
      ),
      sexp(
        al_sym("ccp"),
        al_sym("i64"),
        sexp(al_sym("+"), al_sym("dp"), sexp(al_sym("shl"), al_sym("n"), int64_t{2}))
      ),
      sexp(al_sym("ccsh"), al_sym("i64"), sexp(al_sym("-"), int64_t{32}, al_sym("cb"))),
      sexp(
        al_sym("safe"),
        al_sym("i64"),
        sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("send"), int64_t{16}), int64_t{3})
      ),
      sexp(al_sym("st"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("tend"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("mode"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("cpx"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("vt"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("q"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("bw"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("e"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("sym"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("px"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), al_sym("st"), int64_t{0}),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>="), al_sym("i"), al_sym("tend")),
        al_unquote(xa_r5a_vp8l_tile()),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>"), al_sym("p"), al_sym("safe")),
          sexp(al_sym("set!"), al_sym("st"), int64_t{1}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("set!"), al_sym("q"), al_sym("p")),
            al_unquote(xa_r5a_vp8l_reload()),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("mode"), int64_t{0}),
              al_unquote(xa_r5a_vp8l_m0()),
              al_unquote(xa_r5a_vp8l_m12())
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("y"), al_sym("i64"), sexp(al_sym("udiv"), al_sym("i"), al_sym("w")))),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{0},
        al_sym("p")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{8},
        al_sym("i")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{16},
        sexp(al_sym("-"), al_sym("i"), sexp(al_sym("*"), al_sym("y"), al_sym("w")))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{24},
        al_sym("y")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{72},
        al_sym("st")
      )
    )
  ));
}

