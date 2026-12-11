// [Alien pure view (cpp) | 163 fns, 0 structs | 0 effectful]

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

using AlMap = std::unordered_map<AlVal, AlVal>;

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
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }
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
template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) * AlVal(b); }
}
template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {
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
  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);
  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);
  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);
  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;
  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);
  else { (void)a; (void)b; return false; }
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
template <typename C> inline auto al_head(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.first;
  else if constexpr (requires { xs.head; }) return xs.head;
  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());
  else { (void)xs; return AlVal{}; }
}
template <typename C> inline auto al_tail(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.second;
  else if constexpr (requires { xs.tail; }) return xs.tail;
  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {
    if (xs.empty()) return D{};
    auto it = xs.begin(); ++it;
    return D(it, xs.end());
  } else { (void)xs; return AlVal{}; }
}
template <typename T> inline bool al_is_pair(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }
  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
  else { (void)x; return false; }
}
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_same_v<D, std::string>) return x.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x));
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? (x.sv.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x.sv))) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
}
template <typename T> inline double al_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);
  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;
  else { (void)x; return 0.0; }
}
template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {
  using D = std::decay_t<C>;
  const int64_t raw = al_int(idx);
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t k = raw < 0 ? raw + n : raw;
    if (k < 0 || k >= n) throw std::out_of_range("al_at");
    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));
  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t k = raw < 0 ? raw + n : raw;
    if (k < 0 || k >= n) throw std::out_of_range("al_at");
    return c[static_cast<std::size_t>(k)];
  } else { (void)c; (void)raw; return AlVal{}; }
}
template <std::size_t I, typename C> inline auto al_at_c(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { std::tuple_size<D>::value; }) {
    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);
    else return AlVal{};
  } else { return al_at(c, static_cast<int64_t>(I)); }
}
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }
template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {
  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {
    using E = typename C::value_type;
    const int64_t k = al_int(idx);
    if (k >= 0 && k < static_cast<int64_t>(c.size())) {
      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));
      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));
      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);
    }
  } else { (void)idx; (void)v; }
  return c;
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
template <typename M, typename K> inline auto al_get(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    auto it = m.find(static_cast<typename DM::key_type>(k));
    return it != m.end() ? it->second : typename DM::mapped_type{};
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_get(*mp, k);
    return AlVal{};
  } else { (void)m; (void)k; return AlVal{}; }
}
template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_put(*mp, k, v);
    return AlMap{{AlVal(k), AlVal(v)}};
  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {
    DM r = m; const int64_t idx = al_int(k);
    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);
    return r;
  } else { (void)m; (void)k; (void)v; return AlMap{}; }
}
template <typename M, typename K> inline bool al_has(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {
    return m.find(static_cast<typename DM::key_type>(k)) != m.end();
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_has(*mp, k);
    return false;
  } else { (void)m; (void)k; return false; }
}
template <typename M, typename K> inline auto al_del(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_del(*mp, k);
    return AlMap{};
  } else { (void)m; (void)k; return AlMap{}; }
}
template <typename M> inline auto al_map_keys(const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; }) {
    std::vector<typename DM::key_type> out; out.reserve(m.size());
    for (const auto& kv : m) out.push_back(kv.first);
    return out;
  } else { (void)m; return std::vector<AlVal>{}; }
}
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
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_be_x64_lv_sweep(auto blks, auto i, auto nb, std::vector<int64_t> live_in, auto iter, auto chg);
[[nodiscard]] AlVal xa_be_x64_lv_fold_lea_idx(auto r, auto base, auto disp, auto ins1);
[[nodiscard]] AlVal xa_be_x64_lv_straight_rw_mask(auto ins);
[[nodiscard]] AlVal xa_be_x64_lv_rw_setcc(auto ins, auto rem, auto o0, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask);
[[nodiscard]] AlVal xa_be_x64_lv_rw_mov(auto ins, auto rem, auto o0, auto o0_op, auto l0, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask);
[[nodiscard]] AlVal xa_be_x64_lv_rw_mov_subst(auto o0, auto o0_op, auto r, auto s, auto r_dead_p);
[[nodiscard]] AlVal xa_be_x64_ddb_bfs(auto blks, auto nb, auto l2b, auto work, AlMap reach);
[[nodiscard]] AlVal xa_be_x64_ddb_bfs_ins(auto rev_ins, auto ft_p, auto ft_id, auto blks, auto nb, auto l2b, auto work, AlMap reach);
[[nodiscard]] AlVal xa_be_x64_dss_any_dead_p(auto xs, auto gc_floor, auto safe_slot_min, auto used_m);
[[nodiscard]] AlVal xa_be_x64_invertible_cc_p(auto cc);
[[nodiscard]] AlVal xa_be_x64_list_longer_p(auto xs, auto n);
[[nodiscard]] AlVal xa_be_x64_ret_body(auto xs, auto k, auto acc);
[[nodiscard]] AlVal xa_be_x64_fcs_match_saves(auto xs, auto seen, auto saves, auto acc);
[[nodiscard]] AlVal xa_be_x64_fcs_find_cs(auto ks, auto cs_m, auto orig);
[[nodiscard]] AlVal xa_be_x64_fcs_prune_dup(auto ks, auto dup_m, auto wmask, auto acc);
[[nodiscard]] AlVal xa_be_x64_fcs_push_until(auto xs, auto stop, auto acc);
[[nodiscard]] AlVal xa_be_x64_pp_const_ret_p(auto r, auto xs, int64_t fuel, auto single_ret_p);
[[nodiscard]] AlVal xa_be_x64_pp_first_ow_p(auto a, auto xs, int64_t fuel);

/// Map a known fixed call arity `k` (0..5) to the SysV GPR argument mask plus `r10`, `rsp`, `rbp`, `r12`, `r13`.
[[nodiscard]] AlVal xa_be_x64_lv_arity_use_mask(auto k) {
  const auto xar_case_k = k;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      {
        return int64_t{13360};
      }
      case int64_t{1}:
      {
        return int64_t{13488};
      }
      case int64_t{2}:
      {
        return int64_t{13552};
      }
      case int64_t{3}:
      {
        return int64_t{13556};
      }
      case int64_t{4}:
      {
        return int64_t{13558};
      }
      case int64_t{5}:
      {
        return int64_t{13814};
      }
      default: break;
    }
  }
  return int64_t{14326};
}

/// Return the exact conservative GPR use mask read by a direct call to `tgt` (using `call-arity-m` and known RT ABIs).
[[nodiscard]] AlVal xa_be_x64_lv_call_use_mask(auto tgt, auto call_arity_m) {
  const auto arity = al_if(al_is_null(call_arity_m), [&]() { return nullptr; }, [&]() { return al_get(call_arity_m, tgt); });
  if (al_equal(tgt, "rt_tail_guard_chk") || al_equal(tgt, "rt_tail_guard")) {
    return int64_t{65535};
  } else if (!al_is_null(arity)) {
    return xa_be_x64_lv_arity_use_mask(arity);
  } else if (al_is_str(tgt) && (al_len(tgt) >= int64_t{4}) && al_string_eq_at(tgt, int64_t{0}, "rt_")) {
    if (al_equal(tgt, "rt_prim_oob") ||
      al_equal(tgt, "rt_prim_oob_val") ||
      al_equal(tgt, "rt_gc_oom") ||
      al_equal(tgt, "rt_sandbox_fuel_err") ||
      al_equal(tgt, "rt_sb_stack_err") ||
      al_equal(tgt, "rt_err_catch_depth")) {
      return int64_t{13360};
    } else if (al_equal(tgt, "rt_fatal_str")) {
      return int64_t{13488};
    } else if (al_truthy(xa_be_x64_rt_variadic_p(tgt))) {
      return int64_t{13552};
    } else if (al_equal(tgt, "rt_err_type") ||
      al_equal(tgt, "rt_err_pair") ||
      al_equal(tgt, "rt_err_not_num") ||
      al_equal(tgt, "rt_err_i64_val") ||
      al_equal(tgt, "rt_err_arity") ||
      al_equal(tgt, "rt_err_i64raw_ovf") ||
      al_equal(tgt, "rt_err_not_str") ||
      al_equal(tgt, "rt_err_not_vec") ||
      al_equal(tgt, "rt_err_not_map") ||
      al_equal(tgt, "rt_err_not_slice") ||
      al_equal(tgt, "rt_err_notfn") ||
      al_equal(tgt, "rt_err_expects")) {
      return int64_t{13552};
    } else {
      const auto rk = xa_be_x64_rt_fixed_arity_1(tgt);
      if (rk >= int64_t{0}) {
        return xa_be_x64_lv_arity_use_mask(rk);
      } else {
        return int64_t{14326};
      }
    }
  } else if (al_is_str(tgt) && (al_len(tgt) >= int64_t{4}) && al_string_eq_at(tgt, int64_t{0}, "xfn_")) {
    return int64_t{14326};
  } else {
    return int64_t{14327};
  }
}

/// A lane of -1 was never written. Some cold-call root checks distinguish an absent lane from an explicit zero.
[[nodiscard]] AlVal xa_be_x64_lv_get(auto live_in, auto bid) {
  const auto v = al_vec_ref(live_in, bid);
  if (v < int64_t{0}) {
    return nullptr;
  } else {
    return v;
  }
}

/// Compute the 17-bit liveness mask (bits 0..15 = GPRs, bit 16 = RFLAGS) immediately BEFORE `ins` given `live` after.
/// Conservatively over-approximates reads and under-approximates defs for every x86-64 IR opcode 0..176. A call also
/// reads the GC root registers rbx/r14/r15 (49160): a callee saves them into GC-scanned slots, so the nil scrub of a
/// dead arena pointer before `rt_arena_exit` (xa-be-x64-emit-arena-exit) must never be deleted as a dead def.
[[nodiscard]] AlVal xa_be_x64_lv_step(auto ins, auto live, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      case int64_t{51}:
      case int64_t{191}:
      case int64_t{75}:
      case int64_t{186}:
      {
        return live;
      }
      case int64_t{5}:
      case int64_t{6}:
      {
        const auto tgt = al_nth(int64_t{2}, ins);
        const auto tbid = al_get(lbl_to_bid, tgt);
        const auto t_raw = al_if(al_is_null(tbid), [&]() { return nullptr; }, [&]() { return xa_be_x64_lv_get(live_in_m, tbid); });
        const auto t_in = [&]() -> AlVal {
          if (!al_is_null(tbid)) {
            if (al_is_null(t_raw)) {
              return int64_t{0};
            } else {
              return t_raw;
            }
          } else if (al_equal(tgt, "rt_sb_stack_err")) {
            return int64_t{13360};
          } else {
            return int64_t{65535};
          }
        }();
        return (live | (int64_t{65536} | t_in));
      }
      case int64_t{7}:
      case int64_t{8}:
      {
        const auto tgt = al_head(al_tail(ins));
        const auto tbid = al_get(lbl_to_bid, tgt);
        if (!al_is_null(tbid)) {
          const auto tr = xa_be_x64_lv_get(live_in_m, tbid);
          if (al_is_null(tr)) {
            return int64_t{0};
          } else {
            return tr;
          }
        } else {
          return ((ret_mask & int64_t{49160}) | xa_be_x64_lv_call_use_mask(tgt, call_arity_m));
        }
      }
      case int64_t{21}:
      {
        return ret_mask;
      }
      case int64_t{60}:
      {
        return int64_t{65535};
      }
      case int64_t{9}:
      {
        const auto tgt = al_head(al_tail(ins));
        if (al_equal(tgt, "rt_tail_guard_chk")) {
          return int64_t{65535};
        } else {
          return ((live & int64_t{61496}) | (int64_t{49160} | xa_be_x64_lv_call_use_mask(tgt, call_arity_m)));
        }
      }
      case int64_t{59}:
      {
        return ((live & int64_t{61496}) | (int64_t{63486} | al_shl(int64_t{1}, al_head(al_tail(ins)))));
      }
      case int64_t{1}:
      {
        return ((live & (int64_t{131071} ^ al_shl(int64_t{1}, al_head(al_tail(ins))))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        return ((live & (int64_t{131071} ^ al_shl(int64_t{1}, al_head(al_tail(ins))))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{3}:
      case int64_t{39}:
      case int64_t{136}:
      case int64_t{144}:
      {
        return (live | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
      }
      case int64_t{4}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{70}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{132}:
      {
        return (live & (int64_t{131071} ^ al_shl(int64_t{1}, al_head(al_tail(ins)))));
      }
      case int64_t{10}:
      case int64_t{13}:
      {
        return ((live & int64_t{65535}) | al_shl(int64_t{1}, al_head(al_tail(ins))));
      }
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      {
        const auto db = al_shl(int64_t{1}, al_head(al_tail(ins)));
        if (al_truthy(xa_peep_nop_p(ins))) {
          return (live | db);
        } else {
          return ((live & int64_t{65535}) | db);
        }
      }
      case int64_t{17}:
      case int64_t{71}:
      case int64_t{79}:
      case int64_t{92}:
      {
        return (live | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{18}:
      {
        return (live | (int64_t{16} | al_shl(int64_t{1}, al_head(al_tail(ins)))));
      }
      case int64_t{19}:
      {
        return ((live & (int64_t{131071} ^ al_shl(int64_t{1}, al_head(al_tail(ins))))) | int64_t{16});
      }
      case int64_t{20}:
      {
        return (live | int64_t{16});
      }
      case int64_t{22}:
      case int64_t{28}:
      {
        return ((live & int64_t{65535}) | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))));
      }
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      {
        return ((live & int64_t{65535}) | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))));
      }
      case int64_t{27}:
      case int64_t{163}:
      {
        const auto d = al_head(al_tail(ins));
        const auto s = al_nth(int64_t{2}, ins);
        if (d == s) {
          return (live & (int64_t{131071} ^ (int64_t{65536} | al_shl(int64_t{1}, d))));
        } else {
          return ((live & int64_t{65535}) | (al_shl(int64_t{1}, d) | al_shl(int64_t{1}, s)));
        }
      }
      case int64_t{29}:
      case int64_t{30}:
      {
        return (live | (int64_t{65536} | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)))));
      }
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{137}:
      case int64_t{183}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{141}:
      {
        return (live | al_shl(int64_t{1}, al_head(al_tail(ins))));
      }
      case int64_t{37}:
      {
        return (live | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))));
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{187}:
      case int64_t{120}:
      case int64_t{148}:
      case int64_t{246}:
      case int64_t{247}:
      {
        return ((live & (int64_t{131071} ^ al_shl(int64_t{1}, al_head(al_tail(ins))))) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
      }
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{248}:
      {
        return (live | (al_shl(int64_t{1}, al_head(al_tail(ins))) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)))));
      }
      case int64_t{196}:
      case int64_t{197}:
      case int64_t{210}:
      {
        return (live | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
      }
      case int64_t{211}:
      {
        return (live | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))));
      }
      case int64_t{52}:
      {
        return ((live & (int64_t{131071} ^ int64_t{4})) | int64_t{1});
      }
      case int64_t{54}:
      case int64_t{55}:
      {
        return (live | int64_t{194});
      }
      case int64_t{243}:
      case int64_t{244}:
      {
        return (live | int64_t{131});
      }
      case int64_t{56}:
      case int64_t{77}:
      case int64_t{78}:
      case int64_t{189}:
      case int64_t{139}:
      {
        return ((live & (int64_t{131071} ^ al_shl(int64_t{1}, al_head(al_tail(ins))))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{57}:
      case int64_t{58}:
      case int64_t{67}:
      {
        return (live | (int64_t{2} | al_shl(int64_t{1}, al_head(al_tail(ins)))));
      }
      case int64_t{63}:
      case int64_t{64}:
      {
        return ((live & (int64_t{131071} ^ int64_t{5})) | (int64_t{1} | al_shl(int64_t{1}, al_head(al_tail(ins)))));
      }
      case int64_t{65}:
      case int64_t{66}:
      case int64_t{238}:
      {
        return (live | (int64_t{5} | al_shl(int64_t{1}, al_head(al_tail(ins)))));
      }
      case int64_t{68}:
      {
        return (live & (int64_t{131071} ^ int64_t{5}));
      }
      case int64_t{69}:
      {
        return ((live & (int64_t{131071} ^ (int64_t{65536} | al_shl(int64_t{1}, al_head(al_tail(ins)))))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{72}:
      case int64_t{73}:
      {
        return (live | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
      }
      case int64_t{74}:
      {
        return ((live & int64_t{65535}) | (int64_t{1} | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)))));
      }
      case int64_t{76}:
      {
        return (live | (int64_t{65536} | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)))));
      }
      case int64_t{140}:
      {
        return (live | (int64_t{65536} | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))));
      }
      case int64_t{142}:
      {
        return (live | al_shl(int64_t{1}, al_head(al_tail(ins))));
      }
      case int64_t{145}:
      {
        return ((live & (int64_t{131071} ^ al_shl(int64_t{1}, al_nth(int64_t{2}, ins)))) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      case int64_t{150}:
      {
        return live;
      }
      case int64_t{91}:
      {
        return (live & int64_t{65535});
      }
      case int64_t{81}:
      case int64_t{95}:
      case int64_t{97}:
      case int64_t{106}:
      case int64_t{111}:
      case int64_t{114}:
      case int64_t{121}:
      case int64_t{126}:
      case int64_t{127}:
      case int64_t{134}:
      case int64_t{171}:
      {
        return (live | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{96}:
      case int64_t{98}:
      case int64_t{107}:
      case int64_t{115}:
      case int64_t{122}:
      case int64_t{128}:
      case int64_t{151}:
      {
        return (live | al_shl(int64_t{1}, al_head(al_tail(ins))));
      }
      case int64_t{82}:
      case int64_t{83}:
      case int64_t{85}:
      case int64_t{86}:
      case int64_t{87}:
      case int64_t{88}:
      case int64_t{89}:
      case int64_t{90}:
      case int64_t{94}:
      case int64_t{99}:
      case int64_t{100}:
      case int64_t{101}:
      case int64_t{102}:
      case int64_t{105}:
      case int64_t{108}:
      case int64_t{109}:
      case int64_t{110}:
      case int64_t{112}:
      case int64_t{113}:
      case int64_t{116}:
      case int64_t{117}:
      case int64_t{118}:
      case int64_t{119}:
      case int64_t{123}:
      case int64_t{124}:
      case int64_t{125}:
      case int64_t{129}:
      case int64_t{130}:
      case int64_t{131}:
      case int64_t{133}:
      case int64_t{152}:
      case int64_t{153}:
      case int64_t{154}:
      case int64_t{155}:
      case int64_t{156}:
      case int64_t{157}:
      case int64_t{158}:
      case int64_t{159}:
      case int64_t{160}:
      case int64_t{161}:
      case int64_t{162}:
      case int64_t{164}:
      case int64_t{165}:
      case int64_t{166}:
      case int64_t{167}:
      case int64_t{168}:
      case int64_t{169}:
      case int64_t{170}:
      case int64_t{172}:
      case int64_t{173}:
      case int64_t{174}:
      case int64_t{175}:
      case int64_t{176}:
      case int64_t{179}:
      case int64_t{180}:
      case int64_t{181}:
      case int64_t{184}:
      case int64_t{185}:
      case int64_t{192}:
      case int64_t{193}:
      case int64_t{194}:
      case int64_t{195}:
      case int64_t{198}:
      case int64_t{199}:
      case int64_t{200}:
      case int64_t{201}:
      case int64_t{202}:
      case int64_t{203}:
      case int64_t{204}:
      case int64_t{205}:
      case int64_t{206}:
      case int64_t{208}:
      case int64_t{209}:
      case int64_t{212}:
      case int64_t{213}:
      case int64_t{214}:
      case int64_t{215}:
      case int64_t{216}:
      case int64_t{217}:
      case int64_t{218}:
      case int64_t{219}:
      case int64_t{220}:
      case int64_t{221}:
      case int64_t{222}:
      case int64_t{223}:
      case int64_t{224}:
      case int64_t{225}:
      case int64_t{226}:
      {
        return live;
      }
      default: break;
    }
  }
  return int64_t{131071};
}

/// Summarize reversed straight-line IR (calls read the GC roots just as in `lv-step`).
/// Return packed `(use | kill << 17)`, or pair it with the unconsumed tail at the first conditional branch.
[[nodiscard]] AlVal xa_be_x64_lv_body_ud(auto rev_body, auto u, auto k, auto call_arity_m) {
  if (al_is_null(rev_body)) {
    return (u | al_shl(k, int64_t{17}));
  } else {
    const auto ins = al_head(rev_body);
    const auto op = al_head(ins);
    const auto rem = al_tail(rev_body);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{5}:
        case int64_t{6}:
        {
          return al_cons((u | al_shl(k, int64_t{17})), rev_body);
        }
        case int64_t{0}:
        case int64_t{51}:
        case int64_t{191}:
        case int64_t{75}:
        case int64_t{186}:
        case int64_t{150}:
        case int64_t{82}:
        case int64_t{83}:
        case int64_t{85}:
        case int64_t{86}:
        case int64_t{87}:
        case int64_t{88}:
        case int64_t{89}:
        case int64_t{90}:
        case int64_t{94}:
        case int64_t{99}:
        case int64_t{100}:
        case int64_t{101}:
        case int64_t{102}:
        case int64_t{105}:
        case int64_t{108}:
        case int64_t{109}:
        case int64_t{110}:
        case int64_t{112}:
        case int64_t{113}:
        case int64_t{116}:
        case int64_t{117}:
        case int64_t{118}:
        case int64_t{119}:
        case int64_t{123}:
        case int64_t{124}:
        case int64_t{125}:
        case int64_t{129}:
        case int64_t{130}:
        case int64_t{131}:
        case int64_t{133}:
        case int64_t{152}:
        case int64_t{153}:
        case int64_t{154}:
        case int64_t{155}:
        case int64_t{156}:
        case int64_t{157}:
        case int64_t{158}:
        case int64_t{159}:
        case int64_t{160}:
        case int64_t{161}:
        case int64_t{162}:
        case int64_t{164}:
        case int64_t{165}:
        case int64_t{166}:
        case int64_t{167}:
        case int64_t{168}:
        case int64_t{169}:
        case int64_t{170}:
        case int64_t{172}:
        case int64_t{173}:
        case int64_t{174}:
        case int64_t{175}:
        case int64_t{176}:
        case int64_t{179}:
        case int64_t{180}:
        case int64_t{181}:
        case int64_t{184}:
        case int64_t{185}:
        case int64_t{192}:
        case int64_t{193}:
        case int64_t{194}:
        case int64_t{195}:
        case int64_t{198}:
        case int64_t{199}:
        case int64_t{200}:
        case int64_t{201}:
        case int64_t{202}:
        case int64_t{203}:
        case int64_t{204}:
        case int64_t{205}:
        case int64_t{206}:
        case int64_t{208}:
        case int64_t{209}:
        case int64_t{212}:
        case int64_t{213}:
        case int64_t{214}:
        case int64_t{215}:
        case int64_t{216}:
        case int64_t{217}:
        case int64_t{218}:
        case int64_t{219}:
        case int64_t{220}:
        case int64_t{221}:
        case int64_t{222}:
        case int64_t{223}:
        case int64_t{224}:
        case int64_t{225}:
        case int64_t{226}:
        {
          return xa_be_x64_lv_body_ud(rem, u, k, call_arity_m);
        }
        case int64_t{9}:
        {
          const auto tgt = al_head(al_tail(ins));
          if (al_equal(tgt, "rt_tail_guard_chk")) {
            return xa_be_x64_lv_body_ud(rem, int64_t{65535}, (k | int64_t{65536}), call_arity_m);
          } else {
            return xa_be_x64_lv_body_ud(
              rem,
              ((u & int64_t{61496}) | (int64_t{49160} | xa_be_x64_lv_call_use_mask(tgt, call_arity_m))),
              (k | int64_t{69575}),
              call_arity_m
            );
          }
        }
        case int64_t{59}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & int64_t{61496}) | (int64_t{63486} | al_shl(int64_t{1}, al_head(al_tail(ins))))),
            (k | int64_t{69575}),
            call_arity_m
          );
        }
        case int64_t{1}:
        case int64_t{2}:
        case int64_t{14}:
        case int64_t{38}:
        case int64_t{56}:
        case int64_t{77}:
        case int64_t{78}:
        case int64_t{189}:
        case int64_t{135}:
        case int64_t{139}:
        case int64_t{143}:
        case int64_t{245}:
        {
          const auto db = al_shl(int64_t{1}, al_head(al_tail(ins)));
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & (int64_t{131071} ^ db)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))),
            (k | db),
            call_arity_m
          );
        }
        case int64_t{3}:
        case int64_t{39}:
        case int64_t{136}:
        case int64_t{144}:
        case int64_t{72}:
        case int64_t{73}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)))),
            k,
            call_arity_m
          );
        }
        case int64_t{4}:
        case int64_t{15}:
        case int64_t{16}:
        case int64_t{70}:
        case int64_t{80}:
        case int64_t{84}:
        case int64_t{93}:
        case int64_t{132}:
        {
          const auto db = al_shl(int64_t{1}, al_head(al_tail(ins)));
          return xa_be_x64_lv_body_ud(rem, (u & (int64_t{131071} ^ db)), (k | db), call_arity_m);
        }
        case int64_t{10}:
        case int64_t{13}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & int64_t{65535}) | al_shl(int64_t{1}, al_head(al_tail(ins)))),
            (k | int64_t{65536}),
            call_arity_m
          );
        }
        case int64_t{11}:
        case int64_t{12}:
        case int64_t{31}:
        case int64_t{32}:
        case int64_t{33}:
        {
          const auto db = al_shl(int64_t{1}, al_head(al_tail(ins)));
          if (al_truthy(xa_peep_nop_p(ins))) {
            return xa_be_x64_lv_body_ud(rem, (u | db), k, call_arity_m);
          } else {
            return xa_be_x64_lv_body_ud(
              rem,
              ((u & int64_t{65535}) | db),
              (k | int64_t{65536}),
              call_arity_m
            );
          }
        }
        case int64_t{17}:
        case int64_t{71}:
        case int64_t{79}:
        case int64_t{92}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))),
            k,
            call_arity_m
          );
        }
        case int64_t{18}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (int64_t{16} | al_shl(int64_t{1}, al_head(al_tail(ins))))),
            k,
            call_arity_m
          );
        }
        case int64_t{19}:
        {
          const auto db = al_shl(int64_t{1}, al_head(al_tail(ins)));
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & (int64_t{131071} ^ db)) | int64_t{16}),
            (k | db),
            call_arity_m
          );
        }
        case int64_t{20}:
        {
          return xa_be_x64_lv_body_ud(rem, (u | int64_t{16}), k, call_arity_m);
        }
        case int64_t{22}:
        case int64_t{23}:
        case int64_t{24}:
        case int64_t{25}:
        case int64_t{26}:
        case int64_t{28}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & int64_t{65535}) | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)))),
            (k | int64_t{65536}),
            call_arity_m
          );
        }
        case int64_t{27}:
        case int64_t{163}:
        {
          const auto d = al_head(al_tail(ins));
          const auto s = al_nth(int64_t{2}, ins);
          if (d == s) {
            const auto db = (int64_t{65536} | al_shl(int64_t{1}, d));
            return xa_be_x64_lv_body_ud(rem, (u & (int64_t{131071} ^ db)), (k | db), call_arity_m);
          } else {
            return xa_be_x64_lv_body_ud(
              rem,
              ((u & int64_t{65535}) | (al_shl(int64_t{1}, d) | al_shl(int64_t{1}, s))),
              (k | int64_t{65536}),
              call_arity_m
            );
          }
        }
        case int64_t{29}:
        case int64_t{30}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (int64_t{65536} | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))))),
            k,
            call_arity_m
          );
        }
        case int64_t{34}:
        case int64_t{35}:
        case int64_t{36}:
        case int64_t{61}:
        case int64_t{62}:
        case int64_t{137}:
        case int64_t{183}:
        case int64_t{138}:
        case int64_t{207}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | al_shl(int64_t{1}, al_head(al_tail(ins)))),
            k,
            call_arity_m
          );
        }
        case int64_t{141}:
        {
          const auto d = al_head(al_tail(ins));
          if (al_is_pair(rem) &&
            (al_head(al_head(rem)) == int64_t{140}) &&
            (al_nth(int64_t{2}, al_head(rem)) == d)) {
            const auto db = al_shl(int64_t{1}, d);
            return xa_be_x64_lv_body_ud(
              al_tail(rem),
              ((u & (int64_t{131071} ^ db)) | int64_t{65536}),
              (k | db),
              call_arity_m
            );
          } else {
            return xa_be_x64_lv_body_ud(rem, (u | al_shl(int64_t{1}, d)), k, call_arity_m);
          }
        }
        case int64_t{142}:
        case int64_t{96}:
        case int64_t{98}:
        case int64_t{107}:
        case int64_t{115}:
        case int64_t{122}:
        case int64_t{128}:
        case int64_t{151}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | al_shl(int64_t{1}, al_head(al_tail(ins)))),
            k,
            call_arity_m
          );
        }
        case int64_t{37}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)))),
            k,
            call_arity_m
          );
        }
        case int64_t{40}:
        case int64_t{42}:
        case int64_t{44}:
        case int64_t{187}:
        case int64_t{120}:
        case int64_t{148}:
        case int64_t{246}:
        case int64_t{247}:
        {
          const auto db = al_shl(int64_t{1}, al_head(al_tail(ins)));
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & (int64_t{131071} ^ db)) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)))),
            (k | db),
            call_arity_m
          );
        }
        case int64_t{41}:
        case int64_t{43}:
        case int64_t{45}:
        case int64_t{188}:
        case int64_t{190}:
        case int64_t{248}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (al_shl(int64_t{1}, al_head(al_tail(ins))) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))))),
            k,
            call_arity_m
          );
        }
        case int64_t{52}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & (int64_t{131071} ^ int64_t{4})) | int64_t{1}),
            (k | int64_t{4}),
            call_arity_m
          );
        }
        case int64_t{54}:
        case int64_t{55}:
        {
          return xa_be_x64_lv_body_ud(rem, (u | int64_t{194}), k, call_arity_m);
        }
        case int64_t{243}:
        case int64_t{244}:
        {
          return xa_be_x64_lv_body_ud(rem, (u | int64_t{131}), k, call_arity_m);
        }
        case int64_t{57}:
        case int64_t{58}:
        case int64_t{67}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (int64_t{2} | al_shl(int64_t{1}, al_head(al_tail(ins))))),
            k,
            call_arity_m
          );
        }
        case int64_t{63}:
        case int64_t{64}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & (int64_t{131071} ^ int64_t{5})) | (int64_t{1} | al_shl(int64_t{1}, al_head(al_tail(ins))))),
            (k | int64_t{5}),
            call_arity_m
          );
        }
        case int64_t{65}:
        case int64_t{66}:
        case int64_t{238}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (int64_t{5} | al_shl(int64_t{1}, al_head(al_tail(ins))))),
            k,
            call_arity_m
          );
        }
        case int64_t{68}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u & (int64_t{131071} ^ int64_t{5})),
            (k | int64_t{5}),
            call_arity_m
          );
        }
        case int64_t{69}:
        {
          const auto db = (int64_t{65536} | al_shl(int64_t{1}, al_head(al_tail(ins))));
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & (int64_t{131071} ^ db)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))),
            (k | db),
            call_arity_m
          );
        }
        case int64_t{74}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & int64_t{65535}) | (int64_t{1} | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))))),
            (k | int64_t{65536}),
            call_arity_m
          );
        }
        case int64_t{76}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (int64_t{65536} | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))))),
            k,
            call_arity_m
          );
        }
        case int64_t{140}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (int64_t{65536} | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)))),
            k,
            call_arity_m
          );
        }
        case int64_t{145}:
        {
          const auto db = al_shl(int64_t{1}, al_nth(int64_t{2}, ins));
          return xa_be_x64_lv_body_ud(
            rem,
            ((u & (int64_t{131071} ^ db)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))),
            (k | db),
            call_arity_m
          );
        }
        case int64_t{91}:
        {
          return xa_be_x64_lv_body_ud(rem, (u & int64_t{65535}), (k | int64_t{65536}), call_arity_m);
        }
        case int64_t{81}:
        case int64_t{95}:
        case int64_t{97}:
        case int64_t{106}:
        case int64_t{111}:
        case int64_t{114}:
        case int64_t{121}:
        case int64_t{126}:
        case int64_t{127}:
        case int64_t{134}:
        case int64_t{171}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | al_shl(int64_t{1}, al_nth(int64_t{2}, ins))),
            k,
            call_arity_m
          );
        }
        case int64_t{196}:
        case int64_t{197}:
        case int64_t{210}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)))),
            k,
            call_arity_m
          );
        }
        case int64_t{211}:
        {
          return xa_be_x64_lv_body_ud(
            rem,
            (u | (al_shl(int64_t{1}, al_head(al_tail(ins))) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)))),
            k,
            call_arity_m
          );
        }
        default: break;
      }
    }
    return xa_be_x64_lv_body_ud(rem, int64_t{131071}, k, call_arity_m);
  }
}

/// Split a flat x86-64 IR list into basic blocks at labels and unconditional terminators (keeping mid-block jccs
/// inside their block to keep block counts small), dropping unreferenced local labels inline (preserving `cold-first`),
/// tracking per-block `has-jcc-p` and whole-function `mv-ret-p` in a single pass.
// !unique: lbl_map: !map
[[nodiscard]] AlVal xa_be_x64_lv_split(auto xs, auto ref_m, auto cold_first, auto bid, auto cur_lbls, auto cur_rev, auto cur_jcc, auto mv_p, auto blks_acc, AlMap lbl_map) {
  if (al_is_null(xs)) {
    const auto b_final = al_if((al_is_null(cur_lbls) && al_is_null(cur_rev)), [&]() { return blks_acc; }, [&]() { return al_cons(std::vector<AlVal>{bid, al_reverse(cur_lbls), cur_rev, nullptr, cur_jcc}, blks_acc); });
    return al_list(al_reverse(b_final), lbl_map, mv_p);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{0}) {
      const auto lbl = al_nth(int64_t{1}, ins);
      if ((!al_is_null(ref_m)) &&
        al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) &&
        (!(al_has(ref_m, lbl))) &&
        (!(al_equal(ins, cold_first)))) {
        return xa_be_x64_lv_split(
          al_tail(xs),
          ref_m,
          cold_first,
          bid,
          cur_lbls,
          cur_rev,
          cur_jcc,
          mv_p,
          blks_acc,
          lbl_map
        );
      } else if (al_is_null(cur_rev)) {
        return xa_be_x64_lv_split(
          al_tail(xs),
          ref_m,
          cold_first,
          bid,
          al_cons(ins, cur_lbls),
          nullptr,
          nullptr,
          mv_p,
          blks_acc,
          al_put(lbl_map, lbl, bid)
        );
      } else {
        const auto nbid = al_fx_add(bid, int64_t{1});
        return xa_be_x64_lv_split(
          al_tail(xs),
          ref_m,
          cold_first,
          nbid,
          al_list(ins),
          nullptr,
          nullptr,
          mv_p,
          al_cons(std::vector<AlVal>{bid, al_reverse(cur_lbls), cur_rev, true, cur_jcc}, blks_acc),
          al_put(lbl_map, lbl, nbid)
        );
      }
    } else if ((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{21}) || (op == int64_t{60})) {
      const auto nbid = al_fx_add(bid, int64_t{1});
      return xa_be_x64_lv_split(
        al_tail(xs),
        ref_m,
        cold_first,
        nbid,
        nullptr,
        nullptr,
        nullptr,
        mv_p,
        al_cons(std::vector<AlVal>{bid, al_reverse(cur_lbls), al_cons(ins, cur_rev), nullptr, cur_jcc}, blks_acc),
        lbl_map
      );
    } else if ((op == int64_t{5}) || (op == int64_t{6})) {
      return xa_be_x64_lv_split(
        al_tail(xs),
        ref_m,
        cold_first,
        bid,
        cur_lbls,
        al_cons(ins, cur_rev),
        true,
        mv_p,
        blks_acc,
        lbl_map
      );
    } else {
      const auto mv1 = al_or(
        mv_p,
        [&]() -> AlVal {
          return (((op == int64_t{71}) &&
              ((al_nth(int64_t{1}, ins) == int64_t{216}) || (al_nth(int64_t{1}, ins) == int64_t{224}))) ||
            ((op == int64_t{70}) && (al_nth(int64_t{2}, ins) == int64_t{224})));
        }
      );
      return xa_be_x64_lv_split(
        al_tail(xs),
        ref_m,
        cold_first,
        bid,
        cur_lbls,
        al_cons(ins, cur_rev),
        cur_jcc,
        mv1,
        blks_acc,
        lbl_map
      );
    }
  }
}

/// Pre-resolve each mid-block conditional branch and summarize the straight-line segment after it.
/// The segments are consumed backwards, in the same order as the original instruction transfers.
// local
[[nodiscard]] AlVal xa_be_x64_lv_jcc_segments(auto rev_body, auto lbl_to_bid, auto call_arity_m, auto acc) {
  const auto uk = xa_be_x64_lv_body_ud(rev_body, int64_t{0}, int64_t{0}, call_arity_m);
  if (!al_is_pair(uk)) {
    return al_cons(uk, al_reverse(acc));
  } else {
    const auto rest = al_tail(uk);
    const auto tgt = al_nth(int64_t{2}, al_head(rest));
    const auto bid = al_get(lbl_to_bid, tgt);
    const auto edge = [&]() -> AlVal {
      if (al_is_null(bid)) {
        if (al_equal(tgt, "rt_sb_stack_err")) {
          return int64_t{-13361};
        } else {
          return int64_t{-65536};
        }
      } else {
        return bid;
      }
    }();
    return xa_be_x64_lv_jcc_segments(
      al_tail(rest),
      lbl_to_bid,
      call_arity_m,
      al_cons(al_cons(al_head(uk), edge), acc)
    );
  }
}

/// Prepare the terminal transfer and the ordered straight-line summaries of a block with internal branches.
// local
[[nodiscard]] AlVal xa_be_x64_lv_prep_jcc(auto rev_insts, auto lbl_to_bid, auto call_arity_m, auto ret_mask) {
  const auto ins = al_head(rev_insts);
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{7}:
      case int64_t{8}:
      {
        const auto tgt = al_head(al_tail(ins));
        const auto bid = al_get(lbl_to_bid, tgt);
        const auto segs = xa_be_x64_lv_jcc_segments(al_tail(rev_insts), lbl_to_bid, call_arity_m, nullptr);
        if (al_is_null(bid)) {
          return al_list(
            al_head(segs),
            int64_t{3},
            ((ret_mask & int64_t{49160}) | xa_be_x64_lv_call_use_mask(tgt, call_arity_m)),
            al_tail(segs)
          );
        } else {
          return al_list(al_head(segs), int64_t{2}, bid, al_tail(segs));
        }
      }
      case int64_t{21}:
      case int64_t{60}:
      {
        const auto segs = xa_be_x64_lv_jcc_segments(al_tail(rev_insts), lbl_to_bid, call_arity_m, nullptr);
        return al_list(
          al_head(segs),
          int64_t{3},
          al_if((op == int64_t{21}), [&]() { return ret_mask; }, [&]() { return int64_t{65535}; }),
          al_tail(segs)
        );
      }
      default: break;
    }
  }
  const auto segs = xa_be_x64_lv_jcc_segments(rev_insts, lbl_to_bid, call_arity_m, nullptr);
  return al_list(al_head(segs), int64_t{0}, int64_t{0}, al_tail(segs));
}

/// Precompute body and terminal transfers once so the sweeps visit only blocks and conditional edges.
[[nodiscard]] AlVal xa_be_x64_lv_prep_blks(auto blks_list, auto lbl_to_bid, auto call_arity_m, auto ret_mask, auto acc) {
  if (al_is_null(blks_list)) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b = al_head(blks_list);
    const auto rev_insts = al_at_c<2>(b);
    const auto ft_p = al_at_c<3>(b);
    const auto has_jcc = al_at_c<4>(b);
    if (al_truthy(has_jcc)) {
      const auto summary = xa_be_x64_lv_prep_jcc(rev_insts, lbl_to_bid, call_arity_m, ret_mask);
      const auto uk = al_head(summary);
      return xa_be_x64_lv_prep_blks(
        al_tail(blks_list),
        lbl_to_bid,
        call_arity_m,
        ret_mask,
        al_cons(std::vector<AlVal>{
          al_at_c<0>(b),
          al_at_c<1>(b),
          rev_insts,
          ft_p,
          (uk & int64_t{131071}),
          al_shr(uk, int64_t{17}),
          int64_t{4},
          al_tail(summary),
        }, acc)
      );
    } else {
      const auto last_ins = al_if(al_is_pair(rev_insts), [&]() { return al_head(rev_insts); }, [&]() { return nullptr; });
      const auto lop = al_if(al_is_null(last_ins), [&]() { return int64_t{-1}; }, [&]() { return al_head(last_ins); });
      if ((lop == int64_t{7}) || (lop == int64_t{8})) {
        const auto tgt = al_nth(int64_t{1}, last_ins);
        const auto tbid = al_get(lbl_to_bid, tgt);
        const auto uk = xa_be_x64_lv_body_ud(al_tail(rev_insts), int64_t{0}, int64_t{0}, call_arity_m);
        if (!al_is_null(tbid)) {
          return xa_be_x64_lv_prep_blks(
            al_tail(blks_list),
            lbl_to_bid,
            call_arity_m,
            ret_mask,
            al_cons(std::vector<AlVal>{
              al_at_c<0>(b),
              al_at_c<1>(b),
              rev_insts,
              nullptr,
              (uk & int64_t{131071}),
              al_shr(uk, int64_t{17}),
              int64_t{2},
              tbid,
            }, acc)
          );
        } else {
          return xa_be_x64_lv_prep_blks(
            al_tail(blks_list),
            lbl_to_bid,
            call_arity_m,
            ret_mask,
            al_cons(std::vector<AlVal>{
              al_at_c<0>(b),
              al_at_c<1>(b),
              rev_insts,
              nullptr,
              (uk & int64_t{131071}),
              al_shr(uk, int64_t{17}),
              int64_t{3},
              ((ret_mask & int64_t{49160}) | xa_be_x64_lv_call_use_mask(tgt, call_arity_m)),
            }, acc)
          );
        }
      } else if (lop == int64_t{21}) {
        const auto uk = xa_be_x64_lv_body_ud(al_tail(rev_insts), int64_t{0}, int64_t{0}, call_arity_m);
        return xa_be_x64_lv_prep_blks(
          al_tail(blks_list),
          lbl_to_bid,
          call_arity_m,
          ret_mask,
          al_cons(std::vector<AlVal>{
            al_at_c<0>(b),
            al_at_c<1>(b),
            rev_insts,
            nullptr,
            (uk & int64_t{131071}),
            al_shr(uk, int64_t{17}),
            int64_t{3},
            ret_mask,
          }, acc)
        );
      } else if (lop == int64_t{60}) {
        const auto uk = xa_be_x64_lv_body_ud(al_tail(rev_insts), int64_t{0}, int64_t{0}, call_arity_m);
        return xa_be_x64_lv_prep_blks(
          al_tail(blks_list),
          lbl_to_bid,
          call_arity_m,
          ret_mask,
          al_cons(std::vector<AlVal>{
            al_at_c<0>(b),
            al_at_c<1>(b),
            rev_insts,
            nullptr,
            (uk & int64_t{131071}),
            al_shr(uk, int64_t{17}),
            int64_t{3},
            int64_t{65535},
          }, acc)
        );
      } else {
        const auto uk = xa_be_x64_lv_body_ud(rev_insts, int64_t{0}, int64_t{0}, call_arity_m);
        return xa_be_x64_lv_prep_blks(
          al_tail(blks_list),
          lbl_to_bid,
          call_arity_m,
          ret_mask,
          al_cons(std::vector<AlVal>{
            al_at_c<0>(b),
            al_at_c<1>(b),
            rev_insts,
            ft_p,
            (uk & int64_t{131071}),
            al_shr(uk, int64_t{17}),
            int64_t{0},
            int64_t{0},
          }, acc)
        );
      }
    }
  }
}

/// Apply the precomputed straight-line transfer after the terminator or the last internal edge.
// local
[[nodiscard]] AlVal xa_be_x64_lv_block_in(auto blk, auto tail_in) {
  return (al_at_c<4>(blk) | (tail_in & (int64_t{131071} ^ al_at_c<5>(blk))));
}

/// Apply each cached conditional edge, threading ownership back to the descending block sweep.
// local
// !unique: live_in: !i64-vec
[[nodiscard]] AlVal xa_be_x64_lv_sweep_jcc(auto blks, auto i, auto nb, std::vector<int64_t> live_in, auto iter, auto chg, auto segs, auto live) {
  if (al_is_null(segs)) {
    const auto old = al_vec_ref(live_in, i);
    const auto new_in = xa_be_x64_lv_block_in(al_vec_ref(blks, i), live);
    if (new_in == al_if((old < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return old; })) {
      return xa_be_x64_lv_sweep(blks, al_fx_sub(i, int64_t{1}), nb, live_in, iter, chg);
    } else {
      return xa_be_x64_lv_sweep(
        blks,
        al_fx_sub(i, int64_t{1}),
        nb,
        al_vec_set(live_in, i, new_in),
        iter,
        true
      );
    }
  } else {
    const auto seg = al_head(segs);
    const auto uk = al_head(seg);
    const auto edge = al_tail(seg);
    const auto edge_in = al_if((edge < int64_t{0}), [&]() { return al_fx_sub(int64_t{-1}, edge); }, [&]() { return al_vec_ref(live_in, edge); });
    const auto v = ((uk & int64_t{131071}) | (live & (int64_t{131071} ^ al_shr(uk, int64_t{17}))));
    return xa_be_x64_lv_sweep_jcc(
      blks,
      i,
      nb,
      live_in,
      iter,
      chg,
      al_tail(segs),
      (int64_t{65536} | (v | al_if((edge_in < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return edge_in; })))
    );
  }
}

/// Sweep backwards using dense live-in masks. Keep the original update order and 24-sweep fail-closed bound.
// local
// !unique: live_in: !i64-vec
[[nodiscard]] AlVal xa_be_x64_lv_sweep(auto blks, auto i, auto nb, std::vector<int64_t> live_in, auto iter, auto chg) {
  if (i < int64_t{0}) {
    if (!al_truthy(chg)) {
      return live_in;
    } else if (iter >= int64_t{23}) {
      return nullptr;
    } else {
      return xa_be_x64_lv_sweep(
        blks,
        al_fx_sub(nb, int64_t{1}),
        nb,
        live_in,
        al_fx_add(iter, int64_t{1}),
        nullptr
      );
    }
  } else {
    const auto blk = al_vec_ref(blks, i);
    const auto tk0 = al_at_c<6>(blk);
    const auto ta0 = al_at_c<7>(blk);
    const auto mixed_p = (tk0 == int64_t{4});
    const auto tk = al_if(al_truthy(mixed_p), [&]() { return al_head(ta0); }, [&]() { return tk0; });
    const auto ta = al_if(al_truthy(mixed_p), [&]() { return al_nth(int64_t{1}, ta0); }, [&]() { return ta0; });
    const auto next = al_fx_add(i, int64_t{1});
    const auto raw = [&]() -> AlVal {
      const auto xar_case_k = tk;
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{0}:
          {
            if (al_truthy(al_at_c<3>(blk)) && (next < nb)) {
              return al_vec_ref(live_in, next);
            } else {
              return int64_t{0};
            }
          }
          case int64_t{2}:
          {
            return al_vec_ref(live_in, ta);
          }
          default: break;
        }
      }
      return ta;
    }();
    const auto tail_in = al_if((raw < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return raw; });
    if (al_truthy(mixed_p)) {
      return xa_be_x64_lv_sweep_jcc(
        blks,
        i,
        nb,
        live_in,
        iter,
        chg,
        al_nth(int64_t{2}, ta0),
        tail_in
      );
    } else {
      const auto old = al_vec_ref(live_in, i);
      const auto new_in = xa_be_x64_lv_block_in(blk, tail_in);
      if (new_in == al_if((old < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return old; })) {
        return xa_be_x64_lv_sweep(blks, al_fx_sub(i, int64_t{1}), nb, live_in, iter, chg);
      } else {
        return xa_be_x64_lv_sweep(
          blks,
          al_fx_sub(i, int64_t{1}),
          nb,
          al_vec_set(live_in, i, new_in),
          iter,
          true
        );
      }
    }
  }
}

/// Solve from an untouched live-in table; retain unwritten lanes for the cold-call root analysis.
[[nodiscard]] AlVal xa_be_x64_lv_solve(auto blks, auto nb) {
  return xa_be_x64_lv_sweep(
    blks,
    al_fx_sub(nb, int64_t{1}),
    nb,
    al_i64_vec_make(nb, int64_t{-1}),
    int64_t{0},
    nullptr
  );
}

/// Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination is dead
/// (respecting stack-only loads for non-faulting safety and requiring flags dead for flag-setting ops).
[[nodiscard]] AlVal xa_be_x64_lv_dead_def_p(auto ins, auto live) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      case int64_t{4}:
      case int64_t{14}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{56}:
      case int64_t{70}:
      case int64_t{141}:
      case int64_t{148}:
      {
        const auto d = al_nth(int64_t{1}, ins);
        return ((!(d == int64_t{4})) &&
          (!(d == int64_t{5})) &&
          ((live & al_shl(int64_t{1}, d)) == int64_t{0}));
      }
      case int64_t{76}:
      case int64_t{140}:
      case int64_t{145}:
      {
        const auto d = al_nth(int64_t{2}, ins);
        return ((!(d == int64_t{4})) &&
          (!(d == int64_t{5})) &&
          ((live & al_shl(int64_t{1}, d)) == int64_t{0}));
      }
      case int64_t{2}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        const auto d = al_nth(int64_t{1}, ins);
        return ((al_nth(int64_t{2}, ins) == int64_t{5}) &&
          (!(d == int64_t{4})) &&
          (!(d == int64_t{5})) &&
          ((live & al_shl(int64_t{1}, d)) == int64_t{0}));
      }
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{37}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{69}:
      case int64_t{77}:
      case int64_t{137}:
      case int64_t{183}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{163}:
      {
        const auto d = al_nth(int64_t{1}, ins);
        return ((!(d == int64_t{4})) &&
          (!(d == int64_t{5})) &&
          ((live & al_shl(int64_t{1}, d)) == int64_t{0}) &&
          ((live & int64_t{65536}) == int64_t{0}));
      }
      default: break;
    }
  }
  return nullptr;
}

/// Retarget a single-def producer instruction's destination GPR from `r` to `dst`, returning the rewritten
/// instruction (or `'drop` if `(1 dst dst)`), or nil when `ins` is not a retargetable producer of `r`.
[[nodiscard]] AlVal xa_be_x64_lv_retarget_prod(auto ins, auto r, auto dst, auto flag_free_only_p) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      {
        if (al_nth(int64_t{1}, ins) == r) {
          if (dst == al_nth(int64_t{2}, ins)) {
            return al_sym("drop");
          } else {
            return al_list(int64_t{1}, dst, al_nth(int64_t{2}, ins));
          }
        } else {
          return nullptr;
        }
      }
      case int64_t{4}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{56}:
      case int64_t{70}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{132}:
      {
        if (al_nth(int64_t{1}, ins) == r) {
          return al_list(op, dst, al_nth(int64_t{2}, ins));
        } else {
          return nullptr;
        }
      }
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        if (al_nth(int64_t{1}, ins) == r) {
          return al_list(op, dst, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins));
        } else {
          return nullptr;
        }
      }
      case int64_t{145}:
      {
        if (al_nth(int64_t{2}, ins) == r) {
          return al_list(int64_t{145}, al_nth(int64_t{1}, ins), dst, al_nth(int64_t{3}, ins));
        } else {
          return nullptr;
        }
      }
      case int64_t{148}:
      {
        if (al_nth(int64_t{1}, ins) == r) {
          return al_list(
            int64_t{148},
            dst,
            al_nth(int64_t{2}, ins),
            al_nth(int64_t{3}, ins),
            al_nth(int64_t{4}, ins),
            al_nth(int64_t{5}, ins)
          );
        } else {
          return nullptr;
        }
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{187}:
      case int64_t{120}:
      case int64_t{246}:
      case int64_t{247}:
      {
        if (al_nth(int64_t{1}, ins) == r) {
          const auto t4 = al_tail(al_tail(al_tail(al_tail(ins))));
          if (al_is_pair(t4)) {
            return al_list(op, dst, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins), al_head(t4));
          } else {
            return al_list(op, dst, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins));
          }
        } else {
          return nullptr;
        }
      }
      case int64_t{163}:
      {
        if ((!al_truthy(flag_free_only_p)) &&
          (al_nth(int64_t{1}, ins) == r) &&
          (al_nth(int64_t{2}, ins) == r)) {
          return al_list(int64_t{163}, dst, dst);
        } else {
          return nullptr;
        }
      }
      case int64_t{69}:
      case int64_t{78}:
      case int64_t{189}:
      case int64_t{139}:
      {
        if ((!al_truthy(flag_free_only_p)) && (al_nth(int64_t{1}, ins) == r)) {
          return al_list(op, dst, al_nth(int64_t{2}, ins));
        } else {
          return nullptr;
        }
      }
      case int64_t{77}:
      {
        if ((!al_truthy(flag_free_only_p)) && (al_nth(int64_t{1}, ins) == r)) {
          return al_list(int64_t{77}, dst, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins));
        } else {
          return nullptr;
        }
      }
      default: break;
    }
  }
  return nullptr;
}

/// Retarget a 2-op read-modify-write ALU instruction on `r` to operate on `dst` (when `dst` is not its rhs).
[[nodiscard]] AlVal xa_be_x64_lv_retarget_rmw(auto ins, auto r, auto dst) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      {
        if (al_nth(int64_t{1}, ins) == r) {
          return al_list(op, dst, al_nth(int64_t{2}, ins));
        } else {
          return nullptr;
        }
      }
      case int64_t{61}:
      case int64_t{62}:
      {
        if (al_nth(int64_t{1}, ins) == r) {
          return al_list(op, dst);
        } else {
          return nullptr;
        }
      }
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{37}:
      {
        if ((al_nth(int64_t{1}, ins) == r) && (!(al_nth(int64_t{2}, ins) == dst))) {
          return al_list(
            op,
            dst,
            al_if((al_nth(int64_t{2}, ins) == r), [&]() { return dst; }, [&]() { return al_nth(int64_t{2}, ins); })
          );
        } else {
          return nullptr;
        }
      }
      default: break;
    }
  }
  return nullptr;
}

/// Extract the read GPR bitmask of a flag-free producer instruction (for 1-instruction commute hazard check).
[[nodiscard]] AlVal xa_be_x64_lv_prod_use_mask(auto ins) {
  const auto xar_case_k = al_head(ins);
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{56}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{2}, ins));
      }
      case int64_t{145}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{3}, ins));
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{187}:
      case int64_t{120}:
      case int64_t{148}:
      case int64_t{246}:
      case int64_t{247}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      default: break;
    }
  }
  return int64_t{0};
}

/// Fold `(14 r base disp)` into a directly following memory op `ins1` whose base is `r` (when `r` is dead after `ins1`,
/// even when `dst != r`), returning the folded memory op or nil.
[[nodiscard]] AlVal xa_be_x64_lv_fold_lea_mem(auto r, auto base, auto disp, auto ins1) {
  const auto op1 = al_head(ins1);
  if (((op1 == int64_t{2}) ||
      (op1 == int64_t{38}) ||
      (op1 == int64_t{135}) ||
      (op1 == int64_t{143}) ||
      (op1 == int64_t{245})) &&
    (al_nth(int64_t{2}, ins1) == r)) {
    const auto sum = (disp + al_nth(int64_t{3}, ins1));
    if (al_truthy(xa_be_x64_i32_fits(sum)) && (!((base == int64_t{5}) && (sum < int64_t{0})))) {
      return al_list(op1, al_nth(int64_t{1}, ins1), base, sum);
    } else {
      return nullptr;
    }
  } else if (((op1 == int64_t{3}) ||
      (op1 == int64_t{39}) ||
      (op1 == int64_t{136}) ||
      (op1 == int64_t{144})) &&
    (al_nth(int64_t{1}, ins1) == r) &&
    (!(al_nth(int64_t{3}, ins1) == r))) {
    const auto sum = (disp + al_nth(int64_t{2}, ins1));
    if (al_truthy(xa_be_x64_i32_fits(sum)) && (!((base == int64_t{5}) && (sum < int64_t{0})))) {
      return al_list(op1, base, sum, al_nth(int64_t{3}, ins1));
    } else {
      return nullptr;
    }
  } else if (((op1 == int64_t{40}) ||
      (op1 == int64_t{42}) ||
      (op1 == int64_t{44}) ||
      (op1 == int64_t{187}) ||
      (op1 == int64_t{120}) ||
      (op1 == int64_t{246}) ||
      (op1 == int64_t{247})) &&
    (al_nth(int64_t{2}, ins1) == r) &&
    (!(al_nth(int64_t{3}, ins1) == r)) &&
    al_truthy(xa_be_x64_sib_regs_ok_p(base, al_nth(int64_t{3}, ins1)))) {
    const auto t4 = al_tail(al_tail(al_tail(al_tail(ins1))));
    const auto disp2 = al_if(al_is_pair(t4), [&]() { return al_head(t4); }, [&]() { return int64_t{0}; });
    const auto sum = (disp + disp2);
    if (al_truthy(xa_be_x64_i32_fits(sum)) && (!((base == int64_t{5}) && (sum < int64_t{0})))) {
      if (sum == int64_t{0}) {
        return al_list(op1, al_nth(int64_t{1}, ins1), base, al_nth(int64_t{3}, ins1));
      } else {
        return al_list(op1, al_nth(int64_t{1}, ins1), base, al_nth(int64_t{3}, ins1), sum);
      }
    } else {
      return nullptr;
    }
  } else if (((op1 == int64_t{41}) ||
      (op1 == int64_t{43}) ||
      (op1 == int64_t{45}) ||
      (op1 == int64_t{188}) ||
      (op1 == int64_t{248})) &&
    (al_nth(int64_t{1}, ins1) == r) &&
    (!(al_nth(int64_t{2}, ins1) == r)) &&
    (!(al_nth(int64_t{3}, ins1) == r)) &&
    al_truthy(xa_be_x64_sib_regs_ok_p(base, al_nth(int64_t{2}, ins1)))) {
    const auto t4 = al_tail(al_tail(al_tail(al_tail(ins1))));
    const auto disp2 = al_if(al_is_pair(t4), [&]() { return al_head(t4); }, [&]() { return int64_t{0}; });
    const auto sum = (disp + disp2);
    if (al_truthy(xa_be_x64_i32_fits(sum)) && (!((base == int64_t{5}) && (sum < int64_t{0})))) {
      if (sum == int64_t{0}) {
        return al_list(op1, base, al_nth(int64_t{2}, ins1), al_nth(int64_t{3}, ins1));
      } else {
        return al_list(op1, base, al_nth(int64_t{2}, ins1), al_nth(int64_t{3}, ins1), sum);
      }
    } else {
      return nullptr;
    }
  } else if ((op1 == int64_t{148}) &&
    (al_nth(int64_t{2}, ins1) == r) &&
    (!(al_nth(int64_t{3}, ins1) == r)) &&
    al_truthy(xa_be_x64_sib_regs_ok_p(base, al_nth(int64_t{3}, ins1)))) {
    const auto sum = (disp + al_nth(int64_t{5}, ins1));
    if (al_truthy(xa_be_x64_i32_fits(sum)) && (!((base == int64_t{5}) && (sum < int64_t{0})))) {
      return al_list(
        int64_t{148},
        al_nth(int64_t{1}, ins1),
        base,
        al_nth(int64_t{3}, ins1),
        al_nth(int64_t{4}, ins1),
        sum
      );
    } else {
      return nullptr;
    }
  } else {
    return xa_be_x64_lv_fold_lea_idx(r, base, disp, ins1);
  }
}

/// True when the value a `lea r, ...` leaves in `r` is dead after memory op `o0` (`l0` = live after `o0`): `r` is not
/// live there, or `o0` is a load or `lea-sib` overwriting `r` after forming its address from it.
[[nodiscard]] AlVal xa_be_x64_lv_lea_dies_p(auto r, auto o0, auto l0) {
  return al_or(
    ((l0 & al_shl(int64_t{1}, r)) == int64_t{0}),
    [&]() -> AlVal {
      return al_and(
        al_is_pair(o0),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto xar_case_k = al_head(o0);
            if (al_is_int(xar_case_k)) {
              switch (al_int(xar_case_k)) {
                case int64_t{2}:
                case int64_t{38}:
                case int64_t{135}:
                case int64_t{143}:
                case int64_t{245}:
                case int64_t{40}:
                case int64_t{42}:
                case int64_t{44}:
                case int64_t{187}:
                case int64_t{120}:
                case int64_t{148}:
                case int64_t{246}:
                case int64_t{247}:
                {
                  return (al_nth(int64_t{1}, o0) == r);
                }
                default: break;
              }
            }
            return nullptr;
          }();
        }
      );
    }
  );
}

/// Index scale (1, 4 or 8) of indexed load or store opcode `op`, or 0 for any other opcode.
// local
[[nodiscard]] AlVal xa_be_x64_lv_idx_scale(auto op) {
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{40}:
      case int64_t{41}:
      case int64_t{187}:
      case int64_t{188}:
      case int64_t{246}:
      case int64_t{247}:
      case int64_t{248}:
      {
        return int64_t{1};
      }
      case int64_t{42}:
      case int64_t{43}:
      case int64_t{120}:
      {
        return int64_t{4};
      }
      case int64_t{44}:
      case int64_t{45}:
      {
        return int64_t{8};
      }
      default: break;
    }
  }
  return int64_t{0};
}

/// Fold `(14 r base disp)` into a directly following indexed load, store or `lea-sib` `ins1` that uses `r` only as its
/// index (the caller proves `r` dead after `ins1`): `[b + (base + disp) * sc + d2]` is `[b + base * sc + (d2 + disp * sc)]`
/// in wrapping 64-bit address arithmetic. The new index is never rsp, rbp or r11 and the memory base is never rbp, so no
/// frame-slot access shape changes. Returns the folded instruction or nil.
// local
[[nodiscard]] AlVal xa_be_x64_lv_fold_lea_idx(auto r, auto base, auto disp, auto ins1) {
  const auto op1 = al_head(ins1);
  const auto sc = al_if((op1 == int64_t{148}), [&]() { return al_shl(int64_t{1}, al_nth(int64_t{4}, ins1)); }, [&]() { return xa_be_x64_lv_idx_scale(op1); });
  if ((sc == int64_t{0}) ||
    (base == int64_t{4}) ||
    (base == int64_t{5}) ||
    (base == int64_t{11}) ||
    (!al_is_int(disp))) {
    return nullptr;
  } else if (((op1 == int64_t{40}) ||
      (op1 == int64_t{42}) ||
      (op1 == int64_t{44}) ||
      (op1 == int64_t{187}) ||
      (op1 == int64_t{120}) ||
      (op1 == int64_t{246}) ||
      (op1 == int64_t{247})) &&
    (al_nth(int64_t{3}, ins1) == r) &&
    (!(al_nth(int64_t{2}, ins1) == r)) &&
    (!(al_nth(int64_t{2}, ins1) == int64_t{5})) &&
    al_truthy(xa_be_x64_sib_regs_ok_p(al_nth(int64_t{2}, ins1), base))) {
    const auto sum = (xa_idx_disp(ins1) + (disp * sc));
    if (!al_truthy(xa_be_x64_i32_fits(sum))) {
      return nullptr;
    } else if (sum == int64_t{0}) {
      return al_list(op1, al_nth(int64_t{1}, ins1), al_nth(int64_t{2}, ins1), base);
    } else {
      return al_list(op1, al_nth(int64_t{1}, ins1), al_nth(int64_t{2}, ins1), base, sum);
    }
  } else if (((op1 == int64_t{41}) ||
      (op1 == int64_t{43}) ||
      (op1 == int64_t{45}) ||
      (op1 == int64_t{188}) ||
      (op1 == int64_t{248})) &&
    (al_nth(int64_t{2}, ins1) == r) &&
    (!(al_nth(int64_t{1}, ins1) == r)) &&
    (!(al_nth(int64_t{3}, ins1) == r)) &&
    (!(al_nth(int64_t{1}, ins1) == int64_t{5})) &&
    al_truthy(xa_be_x64_sib_regs_ok_p(al_nth(int64_t{1}, ins1), base))) {
    const auto sum = (xa_idx_disp(ins1) + (disp * sc));
    if (!al_truthy(xa_be_x64_i32_fits(sum))) {
      return nullptr;
    } else if (sum == int64_t{0}) {
      return al_list(op1, al_nth(int64_t{1}, ins1), base, al_nth(int64_t{3}, ins1));
    } else {
      return al_list(op1, al_nth(int64_t{1}, ins1), base, al_nth(int64_t{3}, ins1), sum);
    }
  } else if ((op1 == int64_t{148}) &&
    (al_nth(int64_t{3}, ins1) == r) &&
    (!(al_nth(int64_t{2}, ins1) == r)) &&
    (!(al_nth(int64_t{2}, ins1) == int64_t{5})) &&
    al_truthy(xa_be_x64_sib_regs_ok_p(al_nth(int64_t{2}, ins1), base))) {
    const auto sum = (al_nth(int64_t{5}, ins1) + (disp * sc));
    if (al_truthy(xa_be_x64_i32_fits(sum))) {
      return al_list(
        int64_t{148},
        al_nth(int64_t{1}, ins1),
        al_nth(int64_t{2}, ins1),
        base,
        al_nth(int64_t{4}, ins1),
        sum
      );
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Check whether a flag-free instruction `ins` touches (reads or writes) register `r` (for `setcc+cmovcc` collapse).
[[nodiscard]] AlVal xa_be_x64_lv_transp_touches_p(auto ins, auto r) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{4}:
      case int64_t{15}:
      case int64_t{16}:
      {
        return (al_nth(int64_t{1}, ins) == r);
      }
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        return ((al_nth(int64_t{1}, ins) == r) || (al_nth(int64_t{2}, ins) == r));
      }
      case int64_t{148}:
      {
        return ((al_nth(int64_t{1}, ins) == r) ||
          (al_nth(int64_t{2}, ins) == r) ||
          (al_nth(int64_t{3}, ins) == r));
      }
      default: break;
    }
  }
  return true;
}

/// Check whether `ins` is a pure flag-free GPR/load op safe to keep across `setcc+movzx+test+cmovcc` collapse.
[[nodiscard]] AlVal xa_be_x64_lv_cmov_transp_p(auto ins) {
  const auto xar_case_k = al_head(ins);
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{4}:
      case int64_t{14}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      case int64_t{148}:
      {
        return true;
      }
      default: break;
    }
  }
  return nullptr;
}

/// Scan up to `rem` flag-transparent instructions after `test r, r` to find a `(76 "e"|"ne" dst src)` with flags dead.
[[nodiscard]] AlVal xa_be_x64_lv_find_cmov_post(auto xs, auto ls, auto rem, auto post_acc) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto x = al_head(xs);
    const auto lx = al_head(ls);
    const auto op = al_head(x);
    if ((op == int64_t{76}) &&
      (al_equal(al_nth(int64_t{1}, x), "e") || al_equal(al_nth(int64_t{1}, x), "ne")) &&
      ((lx & int64_t{65536}) == int64_t{0})) {
      return al_list(al_reverse(post_acc), x, lx, al_tail(xs), al_tail(ls));
    } else if ((rem > int64_t{0}) && al_truthy(xa_be_x64_lv_cmov_transp_p(x))) {
      return xa_be_x64_lv_find_cmov_post(
        al_tail(xs),
        al_tail(ls),
        al_fx_sub(rem, int64_t{1}),
        al_cons(x, post_acc)
      );
    } else {
      return nullptr;
    }
  }
}

/// Scan up to `rem` flag-transparent instructions (not touching `r`) after `movzx-rb r` to find `(28 r r)` + `cmovcc`.
[[nodiscard]] AlVal xa_be_x64_lv_find_cmov_pre(auto r, auto xs, auto ls, auto rem, auto pre_acc) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto x = al_head(xs);
    const auto lx = al_head(ls);
    const auto op = al_head(x);
    if ((op == int64_t{28}) &&
      (al_nth(int64_t{1}, x) == r) &&
      (al_nth(int64_t{2}, x) == r) &&
      ((lx & al_shl(int64_t{1}, r)) == int64_t{0})) {
      const auto post = xa_be_x64_lv_find_cmov_post(al_tail(xs), al_tail(ls), int64_t{2}, nullptr);
      if (al_is_null(post)) {
        return nullptr;
      } else {
        return al_cons(al_reverse(pre_acc), post);
      }
    } else if ((rem > int64_t{0}) &&
      al_truthy(xa_be_x64_lv_cmov_transp_p(x)) &&
      (!(al_truthy(xa_be_x64_lv_transp_touches_p(x, r))))) {
      return xa_be_x64_lv_find_cmov_pre(
        r,
        al_tail(xs),
        al_tail(ls),
        al_fx_sub(rem, int64_t{1}),
        al_cons(x, pre_acc)
      );
    } else {
      return nullptr;
    }
  }
}

/// Prepend a reversed list of rewritten instructions onto `(out . out-lives)` recomputing exact live-after masks.
[[nodiscard]] AlVal xa_be_x64_lv_prepend_rewritten(auto rev_xs, auto live, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  if (al_is_null(rev_xs)) {
    return al_list(live, out, out_lives);
  } else {
    const auto x = al_head(rev_xs);
    const auto nl = xa_be_x64_lv_step(x, live, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
    return xa_be_x64_lv_prepend_rewritten(
      al_tail(rev_xs),
      nl,
      al_cons(x, out),
      al_cons(live, out_lives),
      lbl_to_bid,
      live_in_m,
      call_arity_m,
      ret_mask
    );
  }
}

/// Return the bitmask of GPRs read or written by a straight-line instruction allowed inside spill-cache promotion, or -1 if disallowed.
[[nodiscard]] AlVal xa_be_x64_lv_sc_rw_mask(auto ins, auto off) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      case int64_t{22}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{28}:
      case int64_t{37}:
      case int64_t{56}:
      case int64_t{77}:
      case int64_t{163}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{4}:
      case int64_t{10}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{13}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{70}:
      case int64_t{141}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{1}, ins));
      }
      case int64_t{71}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{2}, ins));
      }
      case int64_t{150}:
      {
        return int64_t{0};
      }
      case int64_t{2}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{14}:
      {
        if ((al_nth(int64_t{2}, ins) == int64_t{5}) && (al_nth(int64_t{3}, ins) < int64_t{0})) {
          return int64_t{-1};
        } else {
          return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
        }
      }
      case int64_t{3}:
      case int64_t{39}:
      case int64_t{136}:
      case int64_t{144}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{5}) &&
          (al_nth(int64_t{2}, ins) <= al_fx_add(off, int64_t{7})) &&
          (al_nth(int64_t{2}, ins) >= al_fx_sub(off, int64_t{7}))) {
          return int64_t{-1};
        } else {
          return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
        }
      }
      case int64_t{142}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{5}) &&
          (al_nth(int64_t{2}, ins) <= al_fx_add(off, int64_t{7})) &&
          (al_nth(int64_t{2}, ins) >= al_fx_sub(off, int64_t{7}))) {
          return int64_t{-1};
        } else {
          return al_shl(int64_t{1}, al_nth(int64_t{1}, ins));
        }
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{187}:
      case int64_t{120}:
      case int64_t{246}:
      case int64_t{247}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
      }
      case int64_t{196}:
      case int64_t{197}:
      case int64_t{210}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      case int64_t{211}:
      {
        if ((al_nth(int64_t{1}, ins) == int64_t{5}) || (al_nth(int64_t{2}, ins) == int64_t{5})) {
          return int64_t{-1};
        } else {
          return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
        }
      }
      case int64_t{148}:
      {
        if ((al_nth(int64_t{2}, ins) == int64_t{5}) && (al_nth(int64_t{5}, ins) < int64_t{0})) {
          return int64_t{-1};
        } else {
          return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
        }
      }
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{248}:
      {
        if (al_nth(int64_t{1}, ins) == int64_t{5}) {
          return int64_t{-1};
        } else {
          return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
        }
      }
      case int64_t{76}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      case int64_t{140}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{2}, ins));
      }
      case int64_t{145}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      default: break;
    }
  }
  return int64_t{-1};
}

/// Pick a free caller-saved GPR from `(10 0 1 2 6 7 8 9)` not set in `busy-m`, preferring `pref` when eligible.
[[nodiscard]] AlVal xa_be_x64_lv_pick_free_sc(auto pref, auto busy_m, auto cands) {
  if ((pref >= int64_t{0}) &&
    ((pref == int64_t{0}) ||
      (pref == int64_t{1}) ||
      (pref == int64_t{2}) ||
      (pref == int64_t{6}) ||
      (pref == int64_t{7}) ||
      (pref == int64_t{8}) ||
      (pref == int64_t{9}) ||
      (pref == int64_t{10})) &&
    ((busy_m & al_shl(int64_t{1}, pref)) == int64_t{0})) {
    return pref;
  } else if (al_is_null(cands)) {
    return int64_t{-1};
  } else if ((busy_m & al_shl(int64_t{1}, al_head(cands))) == int64_t{0}) {
    return al_head(cands);
  } else {
    return xa_be_x64_lv_pick_free_sc(int64_t{-1}, busy_m, al_tail(cands));
  }
}

/// Scan up to `steps` straight-line instructions after `(3 5 off 11)` for a reload `(2 r_use 5 off)` where a free
/// caller-saved GPR can cache `[rbp+off]` in place of `r11`, avoiding the store-to-load reload stall.
[[nodiscard]] AlVal xa_be_x64_lv_sc_find(auto xs, auto ls, auto off, auto steps, auto busy_m, auto mid_rev) {
  if (al_is_null(xs) || (steps <= int64_t{0})) {
    return nullptr;
  } else {
    const auto x = al_head(xs);
    const auto lx = al_head(ls);
    const auto xop = al_head(x);
    if ((xop == int64_t{2}) &&
      (al_nth(int64_t{2}, x) == int64_t{5}) &&
      (al_nth(int64_t{3}, x) == off) &&
      (!(al_nth(int64_t{1}, x) == int64_t{4})) &&
      (!(al_nth(int64_t{1}, x) == int64_t{5}))) {
      const auto r_use = al_nth(int64_t{1}, x);
      const auto rf = xa_be_x64_lv_pick_free_sc(
        r_use,
        busy_m,
        sexp(
          int64_t{10},
          int64_t{0},
          int64_t{1},
          int64_t{2},
          int64_t{6},
          int64_t{7},
          int64_t{8},
          int64_t{9}
        )
      );
      if (rf < int64_t{0}) {
        return nullptr;
      } else {
        return al_list(rf, r_use, mid_rev, lx, al_tail(xs), al_tail(ls));
      }
    } else {
      const auto rw = xa_be_x64_lv_sc_rw_mask(x, off);
      if (rw < int64_t{0}) {
        return nullptr;
      } else {
        return xa_be_x64_lv_sc_find(
          al_tail(xs),
          al_tail(ls),
          off,
          al_fx_sub(steps, int64_t{1}),
          (busy_m | (lx | rw)),
          al_cons(x, mid_rev)
        );
      }
    }
  }
}

/// Try Rule 5/5b/5c/6 when the next emitted instruction `o0` is a register move `(1 dst r)` with `r` dead in `l0`,
/// returning `(list next-rem nlive new-out new-lives)` or nil.
[[nodiscard]] AlVal xa_be_x64_lv_try_mov_next(auto ins, auto op, auto rem, auto o0, auto l0, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  const auto dst = al_nth(int64_t{1}, o0);
  const auto r = al_nth(int64_t{2}, o0);
  if ((dst == r) ||
    (dst == int64_t{4}) ||
    (dst == int64_t{5}) ||
    (r == int64_t{4}) ||
    (r == int64_t{5}) ||
    (!((l0 & al_shl(int64_t{1}, r)) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto rw1 = xa_be_x64_lv_retarget_prod(ins, r, dst, nullptr);
    if (!al_is_null(rw1)) {
      if (al_eq(rw1, al_sym("drop"))) {
        return al_list(rem, l0, al_tail(out), al_tail(out_lives));
      } else {
        const auto nlive = xa_be_x64_lv_step(rw1, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
        return al_list(rem, nlive, al_cons(rw1, al_tail(out)), al_cons(l0, al_tail(out_lives)));
      }
    } else if (((op == int64_t{23}) ||
        (op == int64_t{25}) ||
        (op == int64_t{26}) ||
        (op == int64_t{27}) ||
        (op == int64_t{37})) &&
      (al_nth(int64_t{1}, ins) == r) &&
      (al_nth(int64_t{2}, ins) == dst)) {
      const auto nins = al_list(op, dst, r);
      const auto nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(rem, nlive, al_cons(nins, al_tail(out)), al_cons(l0, al_tail(out_lives)));
    } else if (((op == int64_t{11}) || (op == int64_t{12})) &&
      (al_nth(int64_t{1}, ins) == r) &&
      ((l0 & int64_t{65536}) == int64_t{0}) &&
      al_truthy([&]() -> AlVal {
        const auto disp = al_if((op == int64_t{11}), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, ins)); });
        return xa_be_x64_i32_fits(disp);
      }())) {
      const auto disp = al_if((op == int64_t{11}), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, ins)); });
      const auto nins = al_if((disp == int64_t{0}), [&]() { return al_list(int64_t{1}, dst, r); }, [&]() { return al_list(int64_t{14}, dst, r, disp); });
      const auto nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(rem, nlive, al_cons(nins, al_tail(out)), al_cons(l0, al_tail(out_lives)));
    } else if ((op == int64_t{23}) &&
      (al_nth(int64_t{1}, ins) == r) &&
      ((l0 & int64_t{65536}) == int64_t{0}) &&
      al_truthy([&]() -> AlVal {
        const auto s = al_nth(int64_t{2}, ins);
        return ((!(s == int64_t{4})) &&
          (!(s == int64_t{5})) &&
          ((!((r & int64_t{7}) == int64_t{4})) || (!((s & int64_t{7}) == int64_t{4}))));
      }())) {
      const auto s = al_nth(int64_t{2}, ins);
      const auto swp = ((s & int64_t{7}) == int64_t{4});
      const auto nins = al_list(
        int64_t{148},
        dst,
        al_if(al_truthy(swp), [&]() { return s; }, [&]() { return r; }),
        al_if(al_truthy(swp), [&]() { return r; }, [&]() { return s; }),
        int64_t{0},
        int64_t{0}
      );
      const auto nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(rem, nlive, al_cons(nins, al_tail(out)), al_cons(l0, al_tail(out_lives)));
    } else if ((op == int64_t{4}) || (op == int64_t{15}) || (op == int64_t{16})) {
      return xa_be_x64_lv_fold_const_swap(
        ins,
        op,
        rem,
        o0,
        out,
        out_lives,
        lbl_to_bid,
        live_in_m,
        call_arity_m,
        ret_mask
      );
    } else if (al_is_pair(rem)) {
      const auto alu_rw = xa_be_x64_lv_retarget_rmw(ins, r, dst);
      if (al_is_null(alu_rw)) {
        return nullptr;
      } else {
        const auto prod_rw = xa_be_x64_lv_retarget_prod(al_head(rem), r, dst, nullptr);
        if (al_is_null(prod_rw)) {
          return nullptr;
        } else {
          const auto l_mid = xa_be_x64_lv_step(alu_rw, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
          if (al_eq(prod_rw, al_sym("drop"))) {
            return al_list(
              al_tail(rem),
              l_mid,
              al_cons(alu_rw, al_tail(out)),
              al_cons(l0, al_tail(out_lives))
            );
          } else {
            const auto l_pre = xa_be_x64_lv_step(prod_rw, l_mid, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
            return al_list(
              al_tail(rem),
              l_pre,
              al_cons(prod_rw, al_cons(alu_rw, al_tail(out))),
              al_cons(l_mid, al_cons(l0, al_tail(out_lives)))
            );
          }
        }
      }
    } else {
      return nullptr;
    }
  }
}

/// Destination GPR written by a retargetable single-def producer instruction, or -1 otherwise.
// local
[[nodiscard]] AlVal xa_be_x64_lv_prod_dst(auto ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{4}:
      case int64_t{14}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{38}:
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{56}:
      case int64_t{69}:
      case int64_t{70}:
      case int64_t{77}:
      case int64_t{78}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{120}:
      case int64_t{132}:
      case int64_t{135}:
      case int64_t{139}:
      case int64_t{143}:
      case int64_t{148}:
      case int64_t{187}:
      case int64_t{189}:
      case int64_t{245}:
      case int64_t{246}:
      case int64_t{247}:
      {
        return al_nth(int64_t{1}, ins);
      }
      case int64_t{163}:
      {
        if (al_nth(int64_t{1}, ins) == al_nth(int64_t{2}, ins)) {
          return al_nth(int64_t{1}, ins);
        } else {
          return int64_t{-1};
        }
      }
      case int64_t{145}:
      {
        return al_nth(int64_t{2}, ins);
      }
      default: break;
    }
  }
  return int64_t{-1};
}

/// Scan up to 3 independent straight-line ops past `ins` (producing `r`) for a terminal `(1 dst r)` with `r` dead,
/// retargeting `ins` in place without reordering loads/stores. Returns `(list nlive new-out new-lives)` or nil.
// local
[[nodiscard]] AlVal xa_be_x64_lv_retarget_scan(auto ins, auto r, auto xs, auto ls, auto touched, auto steps, auto mid_rev, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto x = al_head(xs);
    const auto lx = al_head(ls);
    if (al_is_pair(mid_rev) &&
      (al_head(x) == int64_t{1}) &&
      (al_nth(int64_t{2}, x) == r) &&
      al_truthy([&]() -> AlVal {
        const auto dst = al_nth(int64_t{1}, x);
        return ((!(dst == r)) &&
          (!(dst == int64_t{4})) &&
          (!(dst == int64_t{5})) &&
          ((lx & al_shl(int64_t{1}, r)) == int64_t{0}) &&
          ((touched & (al_shl(int64_t{1}, r) | al_shl(int64_t{1}, dst))) == int64_t{0}));
      }())) {
      const auto rw = xa_be_x64_lv_retarget_prod(ins, r, al_nth(int64_t{1}, x), nullptr);
      if (al_is_null(rw)) {
        return nullptr;
      } else {
        const auto all_rev = al_if(al_eq(rw, al_sym("drop")), [&]() { return mid_rev; }, [&]() { return xa_append_fast(mid_rev, al_list(rw)); });
        return xa_be_x64_lv_prepend_rewritten(
          all_rev,
          lx,
          al_tail(xs),
          al_tail(ls),
          lbl_to_bid,
          live_in_m,
          call_arity_m,
          ret_mask
        );
      }
    } else if (steps <= int64_t{0}) {
      return nullptr;
    } else {
      const auto mw = xa_be_x64_lv_straight_rw_mask(x);
      if ((mw < int64_t{0}) || (!((mw & al_shl(int64_t{1}, r)) == int64_t{0}))) {
        return nullptr;
      } else {
        return xa_be_x64_lv_retarget_scan(
          ins,
          r,
          al_tail(xs),
          al_tail(ls),
          (touched | mw),
          al_fx_sub(steps, int64_t{1}),
          al_cons(x, mid_rev),
          lbl_to_bid,
          live_in_m,
          call_arity_m,
          ret_mask
        );
      }
    }
  }
}

/// Try Rule 5d/7 (1-op add/sub->lea commute past `o0`, or in-place producer retarget across 1..3 independent ops),
/// returning `(list nlive new-out new-lives)` or nil.
[[nodiscard]] AlVal xa_be_x64_lv_try_mov_next2(auto ins, auto op, auto o0, auto o1, auto l1, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  const auto op0 = al_head(o0);
  const auto dst = al_if(al_is_pair(o1), [&]() { return al_nth(int64_t{1}, o1); }, [&]() { return int64_t{-1}; });
  const auto r = al_if(al_is_pair(o1), [&]() { return al_nth(int64_t{2}, o1); }, [&]() { return int64_t{-1}; });
  if (al_is_pair(o1) &&
    (al_head(o1) == int64_t{1}) &&
    (!(dst == r)) &&
    (!(dst == int64_t{4})) &&
    (!(dst == int64_t{5})) &&
    (!(r == int64_t{4})) &&
    (!(r == int64_t{5})) &&
    ((l1 & al_shl(int64_t{1}, r)) == int64_t{0}) &&
    ((op == int64_t{11}) || (op == int64_t{12})) &&
    (al_nth(int64_t{1}, ins) == r) &&
    ((l1 & int64_t{65536}) == int64_t{0}) &&
    ((op0 == int64_t{1}) || (op0 == int64_t{2}) || (op0 == int64_t{4}) || (op0 == int64_t{14})) &&
    (!(al_nth(int64_t{1}, o0) == r)) &&
    (!(al_nth(int64_t{1}, o0) == dst)) &&
    ((op0 == int64_t{4}) || (!(al_nth(int64_t{2}, o0) == r))) &&
    al_truthy(xa_be_x64_i32_fits(al_if((op == int64_t{11}), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, ins)); })))) {
    const auto disp = al_if((op == int64_t{11}), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, ins)); });
    const auto nins = al_if((disp == int64_t{0}), [&]() { return al_list(int64_t{1}, dst, r); }, [&]() { return al_list(int64_t{14}, dst, r, disp); });
    const auto l_mid = xa_be_x64_lv_step(nins, l1, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
    const auto nlive = xa_be_x64_lv_step(o0, l_mid, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
    return al_list(
      nlive,
      al_cons(o0, al_cons(nins, al_tail(al_tail(out)))),
      al_cons(l_mid, al_cons(l1, al_tail(al_tail(out_lives))))
    );
  } else {
    const auto pr = xa_be_x64_lv_prod_dst(ins);
    if ((pr < int64_t{0}) || (pr == int64_t{4}) || (pr == int64_t{5})) {
      return nullptr;
    } else {
      return xa_be_x64_lv_retarget_scan(
        ins,
        pr,
        out,
        out_lives,
        int64_t{0},
        int64_t{3},
        nullptr,
        lbl_to_bid,
        live_in_m,
        call_arity_m,
        ret_mask
      );
    }
  }
}

/// Return the 16-bit GPR read/write mask for a straight-line instruction with no implicit GPRs, or -1 otherwise.
[[nodiscard]] AlVal xa_be_x64_lv_straight_rw_mask(auto ins) {
  const auto xar_case_k = al_head(ins);
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{22}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{28}:
      case int64_t{37}:
      case int64_t{38}:
      case int64_t{56}:
      case int64_t{69}:
      case int64_t{77}:
      case int64_t{78}:
      case int64_t{189}:
      case int64_t{135}:
      case int64_t{139}:
      case int64_t{143}:
      case int64_t{245}:
      case int64_t{163}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{4}:
      case int64_t{10}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{13}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{70}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{96}:
      case int64_t{98}:
      case int64_t{107}:
      case int64_t{115}:
      case int64_t{122}:
      case int64_t{128}:
      case int64_t{132}:
      case int64_t{137}:
      case int64_t{183}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{141}:
      case int64_t{142}:
      case int64_t{151}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{1}, ins));
      }
      case int64_t{71}:
      case int64_t{79}:
      case int64_t{81}:
      case int64_t{92}:
      case int64_t{95}:
      case int64_t{97}:
      case int64_t{106}:
      case int64_t{111}:
      case int64_t{114}:
      case int64_t{121}:
      case int64_t{126}:
      case int64_t{127}:
      case int64_t{134}:
      case int64_t{140}:
      case int64_t{171}:
      {
        return al_shl(int64_t{1}, al_nth(int64_t{2}, ins));
      }
      case int64_t{3}:
      case int64_t{39}:
      case int64_t{136}:
      case int64_t{144}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      case int64_t{40}:
      case int64_t{41}:
      case int64_t{42}:
      case int64_t{43}:
      case int64_t{44}:
      case int64_t{187}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{120}:
      case int64_t{148}:
      case int64_t{246}:
      case int64_t{247}:
      case int64_t{248}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins))));
      }
      case int64_t{196}:
      case int64_t{197}:
      case int64_t{210}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      case int64_t{211}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{1}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{2}, ins)));
      }
      case int64_t{76}:
      case int64_t{145}:
      {
        return (al_shl(int64_t{1}, al_nth(int64_t{2}, ins)) | al_shl(int64_t{1}, al_nth(int64_t{3}, ins)));
      }
      case int64_t{150}:
      {
        return int64_t{0};
      }
      default: break;
    }
  }
  return int64_t{-1};
}

/// True when `(145 w r r)` is followed within `steps` straight-line instructions not touching `r` by an equal-or-narrower
/// store of `r` (not using `r` as base or index) after which `r` is dead in `ls`.
// local
[[nodiscard]] AlVal xa_be_x64_lv_dead_sext_p(auto w, auto r, auto xs, auto ls, auto steps) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto x = al_head(xs);
    const auto lx = al_head(ls);
    const auto xop = al_head(x);
    const auto rbit = al_shl(int64_t{1}, r);
    if (((xop == int64_t{39}) ||
        ((xop == int64_t{144}) && (w >= int64_t{16})) ||
        ((xop == int64_t{136}) && (w >= int64_t{32}))) &&
      (al_nth(int64_t{3}, x) == r) &&
      (!(al_nth(int64_t{1}, x) == r))) {
      return ((lx & rbit) == int64_t{0});
    } else if (((xop == int64_t{41}) || ((xop == int64_t{43}) && (w >= int64_t{32}))) &&
      (al_nth(int64_t{3}, x) == r) &&
      (!(al_nth(int64_t{1}, x) == r)) &&
      (!(al_nth(int64_t{2}, x) == r))) {
      return ((lx & rbit) == int64_t{0});
    } else if (steps <= int64_t{0}) {
      return nullptr;
    } else {
      const auto rw = xa_be_x64_lv_straight_rw_mask(x);
      if ((rw >= int64_t{0}) && ((rw & rbit) == int64_t{0})) {
        return xa_be_x64_lv_dead_sext_p(w, r, al_tail(xs), al_tail(ls), al_fx_sub(steps, int64_t{1}));
      } else {
        return nullptr;
      }
    }
  }
}

/// Return the GPR tested against zero by `(28 r r)` or `(10 r 0)`, or -1 otherwise.
// local
[[nodiscard]] AlVal xa_be_x64_lv_nz_test_reg(auto ins) {
  const auto op = al_head(ins);
  if ((op == int64_t{28}) && (al_nth(int64_t{1}, ins) == al_nth(int64_t{2}, ins))) {
    return al_nth(int64_t{1}, ins);
  } else if ((op == int64_t{10}) &&
    al_is_int(al_nth(int64_t{2}, ins)) &&
    (al_nth(int64_t{2}, ins) == int64_t{0})) {
    return al_nth(int64_t{1}, ins);
  } else {
    return int64_t{-1};
  }
}

/// True when `(xs, ls)` begins with `mov $imm, r11; bsf/bsr dst, src; cmove dst, r11` with `src/dst != r11` and `r11` dead after `cmove`.
// local
[[nodiscard]] AlVal xa_be_x64_lv_ctz_guard_match_p(auto src, auto xs, auto ls) {
  if ((src >= int64_t{0}) &&
    (!(src == int64_t{11})) &&
    al_is_pair(xs) &&
    al_is_pair(al_tail(xs)) &&
    al_is_pair(al_tail(al_tail(xs)))) {
    const auto x0 = al_nth(int64_t{0}, xs);
    const auto x1 = al_nth(int64_t{1}, xs);
    const auto x2 = al_nth(int64_t{2}, xs);
    const auto l2 = al_nth(int64_t{2}, ls);
    return al_and(
      (al_head(x0) == int64_t{4}),
      [&]() -> AlVal {
        return al_and(
          (al_nth(int64_t{1}, x0) == int64_t{11}),
          [&]() -> AlVal {
            return al_and(
              ((al_head(x1) == int64_t{78}) || (al_head(x1) == int64_t{139})),
              [&]() -> AlVal {
                return al_and(
                  (al_nth(int64_t{2}, x1) == src),
                  [&]() -> AlVal {
                    return [&]() -> AlVal {
                      const auto dst = al_nth(int64_t{1}, x1);
                      return ((!(dst == int64_t{11})) &&
                        (al_head(x2) == int64_t{76}) &&
                        al_equal(al_nth(int64_t{1}, x2), "e") &&
                        (al_nth(int64_t{2}, x2) == dst) &&
                        (al_nth(int64_t{3}, x2) == int64_t{11}) &&
                        ((l2 & int64_t{2048}) == int64_t{0}));
                    }();
                  }
                );
              }
            );
          }
        );
      }
    );
  } else {
    return nullptr;
  }
}

/// Drop redundant `mov $imm, r11; ...; cmove dst, r11` around `bsf`/`bsr` immediately after `test/cmp src, 0; je lbl`.
// local
[[nodiscard]] AlVal xa_be_x64_lv_rw_nz_ctz(auto ins, auto rem, auto o0, auto o0_op, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  const auto src = xa_be_x64_lv_nz_test_reg(ins);
  if ((src >= int64_t{0}) &&
    ((o0_op == int64_t{5}) || (o0_op == int64_t{6})) &&
    al_equal(al_nth(int64_t{1}, o0), "e") &&
    al_truthy(xa_be_x64_lv_ctz_guard_match_p(src, al_tail(out), al_tail(out_lives)))) {
    const auto o2 = al_nth(int64_t{2}, out);
    const auto l3 = al_nth(int64_t{3}, out_lives);
    const auto tail_o = al_tail(al_tail(al_tail(al_tail(out))));
    const auto tail_l = al_tail(al_tail(al_tail(al_tail(out_lives))));
    const auto l0_new = xa_be_x64_lv_step(o2, l3, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
    const auto l_ins = xa_be_x64_lv_step(o0, l0_new, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
    const auto nlive = xa_be_x64_lv_step(ins, l_ins, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
    return al_list(
      rem,
      nlive,
      al_cons(ins, al_cons(o0, al_cons(o2, tail_o))),
      al_cons(l_ins, al_cons(l0_new, al_cons(l3, tail_l)))
    );
  } else {
    return nullptr;
  }
}

/// Finalize a rewritten block, stripping a leading `mov $imm, r11; ...; cmove dst, r11` when `nz-r` is proven non-zero on entry.
// local
[[nodiscard]] AlVal xa_be_x64_lv_finish_blk(auto nz_r, auto out, auto out_lives) {
  if (al_truthy(xa_be_x64_lv_ctz_guard_match_p(nz_r, out, out_lives))) {
    return al_cons(al_nth(int64_t{1}, out), al_tail(al_tail(al_tail(out))));
  } else {
    return out;
  }
}

/// Live-in mask of local jump target `lbl`, or -1 when it is not a block of this function or liveness is unsolved.
[[nodiscard]] AlVal xa_be_x64_lv_tgt_in(auto lbl, auto lbl_to_bid, auto live_in_m) {
  const auto tbid = al_if((al_is_null(live_in_m) || al_is_null(lbl_to_bid)), [&]() { return nullptr; }, [&]() { return al_get(lbl_to_bid, lbl); });
  if (al_is_null(tbid)) {
    return int64_t{-1};
  } else {
    const auto v = xa_be_x64_lv_get(live_in_m, tbid);
    if (al_is_null(v)) {
      return int64_t{0};
    } else {
      return v;
    }
  }
}

/// True when RFLAGS (bit 65536) is dead at jump target `lbl` (local block or external non-local ABI/trap label).
// local
[[nodiscard]] AlVal xa_be_x64_lv_tgt_fl_dead_p(auto lbl, auto lbl_to_bid, auto live_in_m) {
  const auto tin = xa_be_x64_lv_tgt_in(lbl, lbl_to_bid, live_in_m);
  if (tin >= int64_t{0}) {
    return ((tin & int64_t{65536}) == int64_t{0});
  } else {
    return (!al_truthy(xa_be_x64_peep_local_lbl_p(lbl)));
  }
}

/// True when flags consumer `o0` (jcc, setcc or cmovcc) reads only ZF or SF (`e`, `ne`, `s`, `ns`) and RFLAGS is dead
/// after it on every path (`l0` = live after `o0`; a jcc needs a local or external target whose live-in lacks RFLAGS).
// local
[[nodiscard]] AlVal xa_be_x64_lv_zs_use_p(auto o0, auto l0, auto lbl_to_bid, auto live_in_m) {
  return al_and(
    ((l0 & int64_t{65536}) == int64_t{0}),
    [&]() -> AlVal {
      return al_and(
        [&]() -> AlVal {
          const auto cc = al_nth(int64_t{1}, o0);
          return (al_equal(cc, "e") || al_equal(cc, "ne") || al_equal(cc, "s") || al_equal(cc, "ns"));
        }(),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto xar_case_k = al_head(o0);
            if (al_is_int(xar_case_k)) {
              switch (al_int(xar_case_k)) {
                case int64_t{5}:
                case int64_t{6}:
                {
                  return xa_be_x64_lv_tgt_fl_dead_p(al_nth(int64_t{2}, o0), lbl_to_bid, live_in_m);
                }
                case int64_t{76}:
                case int64_t{140}:
                {
                  return true;
                }
                default: break;
              }
            }
            return nullptr;
          }();
        }
      );
    }
  );
}

/// True when `p` leaves ZF and SF exactly as `test r, r` on its 64-bit result in `r` would: add, sub, and, or, xor, neg,
/// or a shift by a count that is nonzero mod 64 (a zero count leaves RFLAGS untouched). Immediate forms with a zero
/// operand are excluded because the assembler peepholes may delete them; `imul` leaves ZF and SF undefined.
// local
[[nodiscard]] AlVal xa_be_x64_lv_zs_src_p(auto p, auto r) {
  return al_and(
    al_is_pair(p),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto xar_case_k = al_head(p);
        if (al_is_int(xar_case_k)) {
          switch (al_int(xar_case_k)) {
            case int64_t{23}:
            case int64_t{24}:
            case int64_t{25}:
            case int64_t{26}:
            case int64_t{27}:
            case int64_t{61}:
            {
              return (al_nth(int64_t{1}, p) == r);
            }
            case int64_t{11}:
            case int64_t{12}:
            case int64_t{31}:
            case int64_t{32}:
            case int64_t{33}:
            {
              return ((al_nth(int64_t{1}, p) == r) &&
                al_is_int(al_nth(int64_t{2}, p)) &&
                (!(al_equal(al_nth(int64_t{2}, p), int64_t{0}))));
            }
            case int64_t{34}:
            case int64_t{35}:
            case int64_t{36}:
            {
              return ((al_nth(int64_t{1}, p) == r) &&
                al_is_int(al_nth(int64_t{2}, p)) &&
                (!((al_nth(int64_t{2}, p) & int64_t{63}) == int64_t{0})));
            }
            default: break;
          }
        }
        return nullptr;
      }();
    }
  );
}

/// `shr t, 63` (after an optional `mov t, r`) right before `test t, t` whose jcc `o0` reads ZF only: when `t` is dead
/// after the jcc on both paths, returns `(cons src rest)` (the register whose sign bit the jcc can test directly and the
/// instructions before the idiom), else nil.
// local
[[nodiscard]] AlVal xa_be_x64_lv_sign_src(auto tr, auto rem, auto o0, auto l0, auto lbl_to_bid, auto live_in_m) {
  const auto p = al_head(rem);
  if (((al_head(o0) == int64_t{5}) || (al_head(o0) == int64_t{6})) &&
    (al_equal(al_nth(int64_t{1}, o0), "e") || al_equal(al_nth(int64_t{1}, o0), "ne")) &&
    (al_head(p) == int64_t{35}) &&
    (al_nth(int64_t{1}, p) == tr) &&
    al_equal(al_nth(int64_t{2}, p), int64_t{63}) &&
    ((l0 & al_shl(int64_t{1}, tr)) == int64_t{0}) &&
    ((xa_be_x64_lv_tgt_in(al_nth(int64_t{2}, o0), lbl_to_bid, live_in_m) & al_shl(int64_t{1}, tr)) == int64_t{0})) {
    const auto q = al_if(al_is_pair(al_tail(rem)), [&]() { return al_nth(int64_t{1}, rem); }, [&]() { return nullptr; });
    if (al_is_pair(q) &&
      (al_head(q) == int64_t{1}) &&
      (al_nth(int64_t{1}, q) == tr) &&
      (!(al_nth(int64_t{2}, q) == tr)) &&
      (!(al_nth(int64_t{2}, q) == int64_t{4})) &&
      (!(al_nth(int64_t{2}, q) == int64_t{5}))) {
      return al_cons(al_nth(int64_t{2}, q), al_tail(al_tail(rem)));
    } else {
      return al_cons(tr, al_tail(rem));
    }
  } else {
    return nullptr;
  }
}

/// Zero-test elision at `ins` = `test r, r` / `cmp r, 0` feeding only the ZF/SF consumer `o0`: the test vanishes when
/// the instruction before it already set ZF and SF from `r`, and `mov t, r; shr t, 63; test t, t; jne/je L` with `t`
/// dead becomes `test r, r; js/jns L`. Returns the rewrite continuation `(rem live out out-lives)` or nil.
// local
[[nodiscard]] AlVal xa_be_x64_lv_rw_test_elide(auto ins, auto rem, auto live, auto o0, auto l0, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  const auto r = xa_be_x64_lv_nz_test_reg(ins);
  if ((r < int64_t{0}) ||
    (r == int64_t{4}) ||
    (r == int64_t{5}) ||
    (!al_is_pair(rem)) ||
    (!(al_truthy(xa_be_x64_lv_zs_use_p(o0, l0, lbl_to_bid, live_in_m))))) {
    return nullptr;
  } else {
    const auto sg = xa_be_x64_lv_sign_src(r, rem, o0, l0, lbl_to_bid, live_in_m);
    if (!al_is_null(sg)) {
      const auto nt = al_list(int64_t{28}, al_head(sg), al_head(sg));
      const auto nj = al_list(
        al_head(o0),
        (al_equal(al_nth(int64_t{1}, o0), "ne") ? "s" : "ns"),
        al_nth(int64_t{2}, o0)
      );
      const auto lj = xa_be_x64_lv_step(nj, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(
        al_tail(sg),
        xa_be_x64_lv_step(nt, lj, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
        al_cons(nt, al_cons(nj, al_tail(out))),
        al_cons(lj, al_cons(l0, al_tail(out_lives)))
      );
    } else if (al_truthy(xa_be_x64_lv_zs_src_p(al_head(rem), r))) {
      return al_list(rem, live, out, out_lives);
    } else {
      return nullptr;
    }
  }
}

/// Zero-test rewrites at `ins` = `test r, r` / `cmp r, 0`: the guarded `bsf`/`bsr` cleanup, else zero-test elision.
// local
[[nodiscard]] AlVal xa_be_x64_lv_rw_test(auto ins, auto rem, auto live, auto o0, auto l0, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  const auto h = xa_be_x64_lv_rw_nz_ctz(
    ins,
    rem,
    o0,
    al_head(o0),
    out,
    out_lives,
    lbl_to_bid,
    live_in_m,
    call_arity_m,
    ret_mask
  );
  if (al_is_null(h)) {
    return xa_be_x64_lv_rw_test_elide(
      ins,
      rem,
      live,
      o0,
      l0,
      out,
      out_lives,
      lbl_to_bid,
      live_in_m,
      call_arity_m,
      ret_mask
    );
  } else {
    return h;
  }
}

/// Merge label `lbl`'s incoming non-zero register provenance (`r >= 0` or `-1` for mixed/poisoned) into `m`.
// local
[[nodiscard]] AlVal xa_be_x64_lv_nz_lbl_merge(auto m, auto lbl, auto r) {
  const auto cur = al_get(m, lbl);
  if (al_is_null(cur)) {
    return al_put(m, lbl, r);
  } else if (cur == r) {
    return m;
  } else {
    return al_put(m, lbl, int64_t{-1});
  }
}

/// Scan one block's reversed instructions for `test/cmp r, 0; jne lbl` provenance, poisoning all other label uses;
/// returns `nil` if an indirect `jmp-r` (op 60) is present.
// local
[[nodiscard]] AlVal xa_be_x64_lv_nz_scan_rev(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto rest = al_tail(xs);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{60}:
        {
          return nullptr;
        }
        case int64_t{5}:
        case int64_t{6}:
        {
          const auto r = al_if((al_equal(al_nth(int64_t{1}, ins), "ne") && al_is_pair(rest)), [&]() { return xa_be_x64_lv_nz_test_reg(al_head(rest)); }, [&]() { return int64_t{-1}; });
          return xa_be_x64_lv_nz_scan_rev(rest, xa_be_x64_lv_nz_lbl_merge(m, al_nth(int64_t{2}, ins), r));
        }
        case int64_t{7}:
        case int64_t{8}:
        case int64_t{9}:
        case int64_t{17}:
        case int64_t{47}:
        {
          return xa_be_x64_lv_nz_scan_rev(rest, al_put(m, al_nth(int64_t{1}, ins), int64_t{-1}));
        }
        case int64_t{15}:
        case int64_t{16}:
        case int64_t{180}:
        {
          return xa_be_x64_lv_nz_scan_rev(rest, al_put(m, al_nth(int64_t{2}, ins), int64_t{-1}));
        }
        default: break;
      }
    }
    return xa_be_x64_lv_nz_scan_rev(rest, m);
  }
}

/// Build a map from local labels to a GPR guaranteed non-zero on every incoming edge, or `nil` if indirect jumps exist.
// local
[[nodiscard]] AlVal xa_be_x64_lv_nz_lbls(auto blks, auto i, auto nb, auto m) {
  if (i >= nb) {
    return m;
  } else {
    const auto m1 = xa_be_x64_lv_nz_scan_rev(al_at_c<2>(al_vec_ref(blks, i)), m);
    if (al_is_null(m1)) {
      return nullptr;
    } else {
      return xa_be_x64_lv_nz_lbls(blks, al_fx_add(i, int64_t{1}), nb, m1);
    }
  }
}

/// Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
/// live-after mask of each instruction in `out`): dead-def deletion, zero-idiom `xor32`, dead-dst `and->test`,
/// `setcc+movzx+test+jcc/cmovcc` collapse, zero-test elision, `lea`/`add`/`shl`/`lea-sib` SIB folding, multi-cmp
/// `movzx/movl+shl+cmp` elision, spill-cache promotion, and producer-to-copy retargeting.
[[nodiscard]] AlVal xa_be_x64_lv_rewrite_blk(auto rev_insts, auto live, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask, auto safe_slot_min, auto nz_r) {
  if (al_is_null(rev_insts)) {
    return xa_be_x64_lv_finish_blk(nz_r, out, out_lives);
  } else {
    const auto ins0 = al_head(rev_insts);
    const auto rem = al_tail(rev_insts);
    const auto op0_in = al_head(ins0);
    const auto ins = [&]() -> AlVal {
      if ((op0_in == int64_t{4}) &&
        al_equal(al_nth(int64_t{2}, ins0), int64_t{0}) &&
        ((live & int64_t{65536}) == int64_t{0})) {
        return al_list(int64_t{163}, al_nth(int64_t{1}, ins0), al_nth(int64_t{1}, ins0));
      } else if ((op0_in == int64_t{31}) &&
        al_truthy([&]() -> AlVal {
          const auto r = al_nth(int64_t{1}, ins0);
          const auto imm = al_nth(int64_t{2}, ins0);
          return al_and(
            (!(r == int64_t{4})),
            [&]() -> AlVal {
              return al_and(
                (!(r == int64_t{5})),
                [&]() -> AlVal {
                  return al_and(
                    al_or(
                      ((imm >= int64_t{0}) && (imm <= int64_t{127})),
                      [&]() -> AlVal {
                        return al_and((!(r == int64_t{0})), [&]() -> AlVal { return xa_be_x64_i32_fits(imm); });
                      }
                    ),
                    [&]() -> AlVal {
                      return (((live & al_shl(int64_t{1}, r)) == int64_t{0}) &&
                        (!((live & int64_t{65536}) == int64_t{0})));
                    }
                  );
                }
              );
            }
          );
        }())) {
        return al_list(int64_t{13}, al_nth(int64_t{1}, ins0), al_nth(int64_t{2}, ins0));
      } else if ((op0_in == int64_t{26}) &&
        (!(al_nth(int64_t{1}, ins0) == int64_t{4})) &&
        (!(al_nth(int64_t{1}, ins0) == int64_t{5})) &&
        ((live & al_shl(int64_t{1}, al_nth(int64_t{1}, ins0))) == int64_t{0}) &&
        (!((live & int64_t{65536}) == int64_t{0}))) {
        return al_list(int64_t{28}, al_nth(int64_t{1}, ins0), al_nth(int64_t{2}, ins0));
      } else if ((op0_in == int64_t{77}) &&
        ((live & int64_t{65536}) == int64_t{0}) &&
        al_truthy([&]() -> AlVal {
          const auto d = al_nth(int64_t{1}, ins0);
          const auto s = al_nth(int64_t{2}, ins0);
          return ((!(d == int64_t{4})) &&
            (!(d == int64_t{5})) &&
            (!(s == int64_t{4})) &&
            (!(s == int64_t{5})) &&
            (!((s & int64_t{7}) == int64_t{4})) &&
            (xa_be_x64_mul_lea_sc(al_nth(int64_t{3}, ins0)) > int64_t{0}));
        }())) {
        return al_list(
          int64_t{148},
          al_nth(int64_t{1}, ins0),
          al_nth(int64_t{2}, ins0),
          al_nth(int64_t{2}, ins0),
          xa_be_x64_mul_lea_sc(al_nth(int64_t{3}, ins0)),
          int64_t{0}
        );
      } else {
        return ins0;
      }
    }();
    const auto op = al_head(ins);
    if (al_truthy(xa_be_x64_lv_dead_def_p(ins, live)) ||
      ((op == int64_t{145}) &&
        (al_nth(int64_t{2}, ins) == al_nth(int64_t{3}, ins)) &&
        al_truthy([&]() -> AlVal {
          const auto w = al_nth(int64_t{1}, ins);
          return al_and(
            ((w == int64_t{8}) || (w == int64_t{16}) || (w == int64_t{32})),
            [&]() -> AlVal {
              return xa_be_x64_lv_dead_sext_p(w, al_nth(int64_t{2}, ins), out, out_lives, int64_t{8});
            }
          );
        }()))) {
      return xa_be_x64_lv_rewrite_blk(
        rem,
        live,
        out,
        out_lives,
        lbl_to_bid,
        live_in_m,
        call_arity_m,
        ret_mask,
        safe_slot_min,
        nz_r
      );
    } else if (al_is_null(out)) {
      const auto nlive = xa_be_x64_lv_step(ins, live, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return xa_be_x64_lv_rewrite_blk(
        rem,
        nlive,
        al_cons(ins, out),
        al_cons(live, out_lives),
        lbl_to_bid,
        live_in_m,
        call_arity_m,
        ret_mask,
        safe_slot_min,
        nz_r
      );
    } else {
      const auto o0 = al_head(out);
      const auto o0_op = al_head(o0);
      const auto l0 = al_head(out_lives);
      const auto res_sp = [&]() -> AlVal {
        if ((o0_op == int64_t{3}) &&
          (!al_is_null(safe_slot_min)) &&
          (al_nth(int64_t{1}, o0) == int64_t{5}) &&
          (al_nth(int64_t{3}, o0) == int64_t{11}) &&
          (al_nth(int64_t{2}, o0) < int64_t{0}) &&
          (al_nth(int64_t{2}, o0) >= safe_slot_min) &&
          ((l0 & int64_t{2048}) == int64_t{0}) &&
          (!(al_is_null(xa_be_x64_lv_retarget_prod(ins, int64_t{11}, int64_t{10}, true))))) {
          return xa_be_x64_lv_sc_find(
            al_tail(out),
            al_tail(out_lives),
            al_nth(int64_t{2}, o0),
            int64_t{6},
            l0,
            nullptr
          );
        } else {
          return nullptr;
        }
      }();
      if (!al_is_null(res_sp)) {
        const auto off = al_nth(int64_t{2}, o0);
        const auto rf = al_nth(int64_t{0}, res_sp);
        const auto r_use = al_nth(int64_t{1}, res_sp);
        const auto mid_rev = al_nth(int64_t{2}, res_sp);
        const auto l_ld = al_nth(int64_t{3}, res_sp);
        const auto tail_o = al_nth(int64_t{4}, res_sp);
        const auto tail_l = al_nth(int64_t{5}, res_sp);
        const auto ins_rw = xa_be_x64_lv_retarget_prod(ins, int64_t{11}, rf, true);
        const auto o0_rw = al_list(int64_t{3}, int64_t{5}, off, rf);
        const auto pre_rev = al_if((rf == r_use), [&]() { return mid_rev; }, [&]() { return al_cons(al_list(int64_t{1}, r_use, rf), mid_rev); });
        const auto all_rev = [&]() -> AlVal {
          const auto w0 = xa_append_fast(pre_rev, al_list(o0_rw));
          if (al_eq(ins_rw, al_sym("drop"))) {
            return w0;
          } else {
            return xa_append_fast(w0, al_list(ins_rw));
          }
        }();
        const auto res = xa_be_x64_lv_prepend_rewritten(
          all_rev,
          l_ld,
          tail_o,
          tail_l,
          lbl_to_bid,
          live_in_m,
          call_arity_m,
          ret_mask
        );
        return xa_be_x64_lv_rewrite_blk(
          rem,
          al_nth(int64_t{0}, res),
          al_nth(int64_t{1}, res),
          al_nth(int64_t{2}, res),
          lbl_to_bid,
          live_in_m,
          call_arity_m,
          ret_mask,
          safe_slot_min,
          nz_r
        );
      } else {
        const auto op_hit = [&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_is_int(xar_case_k)) {
            switch (al_int(xar_case_k)) {
              case int64_t{10}:
              case int64_t{28}:
              {
                return xa_be_x64_lv_rw_test(
                  ins,
                  rem,
                  live,
                  o0,
                  l0,
                  out,
                  out_lives,
                  lbl_to_bid,
                  live_in_m,
                  call_arity_m,
                  ret_mask
                );
              }
              case int64_t{140}:
              {
                return xa_be_x64_lv_rw_setcc(
                  ins,
                  rem,
                  o0,
                  out,
                  out_lives,
                  lbl_to_bid,
                  live_in_m,
                  call_arity_m,
                  ret_mask
                );
              }
              case int64_t{38}:
              case int64_t{40}:
              case int64_t{135}:
              case int64_t{42}:
              {
                const auto r = al_nth(int64_t{1}, ins);
                if ((op == int64_t{42}) &&
                  (o0_op == int64_t{145}) &&
                  (al_nth(int64_t{1}, o0) == int64_t{32}) &&
                  (al_nth(int64_t{3}, o0) == r) &&
                  ((al_nth(int64_t{2}, o0) == r) || ((l0 & al_shl(int64_t{1}, r)) == int64_t{0}))) {
                  const auto nd = al_nth(int64_t{2}, o0);
                  const auto nins = [&]() -> AlVal {
                    if (al_is_pair(al_tail(al_tail(al_tail(al_tail(ins)))))) {
                      return al_list(
                        int64_t{120},
                        nd,
                        al_nth(int64_t{2}, ins),
                        al_nth(int64_t{3}, ins),
                        al_nth(int64_t{4}, ins)
                      );
                    } else {
                      return al_list(int64_t{120}, nd, al_nth(int64_t{2}, ins), al_nth(int64_t{3}, ins));
                    }
                  }();
                  return al_list(
                    rem,
                    xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                    al_cons(nins, al_tail(out)),
                    al_cons(l0, al_tail(out_lives))
                  );
                } else if ((o0_op == int64_t{34}) &&
                  (al_nth(int64_t{1}, o0) == r) &&
                  (!(r == int64_t{4})) &&
                  (!(r == int64_t{5})) &&
                  al_is_int(al_nth(int64_t{2}, o0)) &&
                  (al_nth(int64_t{2}, o0) >= int64_t{1}) &&
                  (al_nth(int64_t{2}, o0) <= int64_t{3})) {
                  const auto k = al_nth(int64_t{2}, o0);
                  const auto ch = xa_be_x64_lv_shl_cmp_chain(
                    r,
                    k,
                    al_fx_sub(al_shl(int64_t{1}, k), int64_t{1}),
                    al_tail(out),
                    al_tail(out_lives),
                    lbl_to_bid,
                    live_in_m,
                    int64_t{8},
                    nullptr
                  );
                  if (al_is_null(ch)) {
                    return nullptr;
                  } else {
                    const auto res = xa_be_x64_lv_prepend_rewritten(
                      xa_append_fast(al_nth(int64_t{0}, ch), al_list(ins)),
                      al_nth(int64_t{1}, ch),
                      al_nth(int64_t{2}, ch),
                      al_nth(int64_t{3}, ch),
                      lbl_to_bid,
                      live_in_m,
                      call_arity_m,
                      ret_mask
                    );
                    return al_list(rem, al_nth(int64_t{0}, res), al_nth(int64_t{1}, res), al_nth(int64_t{2}, res));
                  }
                } else {
                  return nullptr;
                }
              }
              case int64_t{15}:
              {
                const auto r = al_nth(int64_t{1}, ins);
                if (((l0 & al_shl(int64_t{1}, r)) == int64_t{0}) &&
                  (((o0_op == int64_t{2}) &&
                      (al_nth(int64_t{2}, o0) == r) &&
                      (al_nth(int64_t{3}, o0) == int64_t{0})) ||
                    ((o0_op == int64_t{3}) &&
                      (al_nth(int64_t{1}, o0) == r) &&
                      (al_nth(int64_t{2}, o0) == int64_t{0}) &&
                      (!(al_nth(int64_t{3}, o0) == r)) &&
                      (!(al_nth(int64_t{3}, o0) == int64_t{11})) &&
                      ((l0 & int64_t{2048}) == int64_t{0})))) {
                  const auto lbl = al_nth(int64_t{2}, ins);
                  const auto nins = al_if((o0_op == int64_t{2}), [&]() { return al_list(int64_t{16}, al_nth(int64_t{1}, o0), lbl); }, [&]() { return al_list(int64_t{17}, lbl, al_nth(int64_t{3}, o0)); });
                  const auto nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
                  return al_list(rem, nlive, al_cons(nins, al_tail(out)), al_cons(l0, al_tail(out_lives)));
                } else {
                  return nullptr;
                }
              }
              case int64_t{11}:
              case int64_t{12}:
              {
                const auto d = al_nth(int64_t{1}, ins);
                const auto dp = al_if((op == int64_t{11}), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_fx_sub(int64_t{0}, al_nth(int64_t{2}, ins)); });
                if ((o0_op == int64_t{23}) &&
                  (al_nth(int64_t{1}, o0) == d) &&
                  (!(d == int64_t{4})) &&
                  (!(d == int64_t{5})) &&
                  al_truthy([&]() -> AlVal {
                    const auto s = al_nth(int64_t{2}, o0);
                    return ((!(s == d)) && (!(s == int64_t{4})) && (!(s == int64_t{5})));
                  }()) &&
                  ((l0 & int64_t{65536}) == int64_t{0}) &&
                  al_truthy(xa_be_x64_i32_fits(dp))) {
                  const auto f = al_list(int64_t{148}, d, d, al_nth(int64_t{2}, o0), int64_t{0}, dp);
                  return al_list(
                    rem,
                    xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                    al_cons(f, al_tail(out)),
                    al_cons(l0, al_tail(out_lives))
                  );
                } else {
                  return nullptr;
                }
              }
              case int64_t{14}:
              {
                return xa_be_x64_lv_rw_lea(
                  ins,
                  rem,
                  o0,
                  o0_op,
                  l0,
                  out,
                  out_lives,
                  lbl_to_bid,
                  live_in_m,
                  call_arity_m,
                  ret_mask
                );
              }
              case int64_t{23}:
              {
                const auto f = xa_be_x64_lv_fold_add_sib(al_nth(int64_t{1}, ins), al_nth(int64_t{2}, ins), o0, l0);
                if (al_is_null(f)) {
                  return nullptr;
                } else {
                  return al_list(
                    rem,
                    xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                    al_cons(f, al_tail(out)),
                    al_cons(l0, al_tail(out_lives))
                  );
                }
              }
              case int64_t{34}:
              {
                const auto f = xa_be_x64_lv_fold_shl_add(al_nth(int64_t{1}, ins), al_nth(int64_t{2}, ins), o0, l0);
                if (al_is_null(f)) {
                  return nullptr;
                } else {
                  return al_list(
                    rem,
                    xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                    al_cons(f, al_tail(out)),
                    al_cons(l0, al_tail(out_lives))
                  );
                }
              }
              case int64_t{148}:
              {
                const auto f = xa_be_x64_lv_fold_leasib(ins, o0, l0);
                if (al_is_null(f)) {
                  return nullptr;
                } else {
                  return al_list(
                    rem,
                    xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                    al_cons(f, al_tail(out)),
                    al_cons(l0, al_tail(out_lives))
                  );
                }
              }
              case int64_t{1}:
              {
                return xa_be_x64_lv_rw_mov(
                  ins,
                  rem,
                  o0,
                  o0_op,
                  l0,
                  out,
                  out_lives,
                  lbl_to_bid,
                  live_in_m,
                  call_arity_m,
                  ret_mask
                );
              }
              default: break;
            }
          }
          return nullptr;
        }();
        if (!al_is_null(op_hit)) {
          return xa_be_x64_lv_rewrite_blk(
            al_nth(int64_t{0}, op_hit),
            al_nth(int64_t{1}, op_hit),
            al_nth(int64_t{2}, op_hit),
            al_nth(int64_t{3}, op_hit),
            lbl_to_bid,
            live_in_m,
            call_arity_m,
            ret_mask,
            safe_slot_min,
            nz_r
          );
        } else {
          const auto mv1 = [&]() -> AlVal {
            if (o0_op == int64_t{1}) {
              return xa_be_x64_lv_try_mov_next(
                ins,
                op,
                rem,
                o0,
                l0,
                out,
                out_lives,
                lbl_to_bid,
                live_in_m,
                call_arity_m,
                ret_mask
              );
            } else {
              return nullptr;
            }
          }();
          if (!al_is_null(mv1)) {
            return xa_be_x64_lv_rewrite_blk(
              al_nth(int64_t{0}, mv1),
              al_nth(int64_t{1}, mv1),
              al_nth(int64_t{2}, mv1),
              al_nth(int64_t{3}, mv1),
              lbl_to_bid,
              live_in_m,
              call_arity_m,
              ret_mask,
              safe_slot_min,
              nz_r
            );
          } else {
            const auto mv2 = [&]() -> AlVal {
              if (al_is_pair(al_tail(out))) {
                return xa_be_x64_lv_try_mov_next2(
                  ins,
                  op,
                  o0,
                  al_nth(int64_t{1}, out),
                  al_nth(int64_t{1}, out_lives),
                  out,
                  out_lives,
                  lbl_to_bid,
                  live_in_m,
                  call_arity_m,
                  ret_mask
                );
              } else {
                return nullptr;
              }
            }();
            if (!al_is_null(mv2)) {
              return xa_be_x64_lv_rewrite_blk(
                rem,
                al_nth(int64_t{0}, mv2),
                al_nth(int64_t{1}, mv2),
                al_nth(int64_t{2}, mv2),
                lbl_to_bid,
                live_in_m,
                call_arity_m,
                ret_mask,
                safe_slot_min,
                nz_r
              );
            } else {
              const auto nlive = [&]() -> AlVal {
                if ((op == int64_t{140}) &&
                  (o0_op == int64_t{141}) &&
                  (al_nth(int64_t{1}, o0) == al_nth(int64_t{2}, ins))) {
                  return ((l0 & (int64_t{131071} ^ al_shl(int64_t{1}, al_nth(int64_t{2}, ins)))) | int64_t{65536});
                } else {
                  return xa_be_x64_lv_step(ins, live, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
                }
              }();
              return xa_be_x64_lv_rewrite_blk(
                rem,
                nlive,
                al_cons(ins, out),
                al_cons(live, out_lives),
                lbl_to_bid,
                live_in_m,
                call_arity_m,
                ret_mask,
                safe_slot_min,
                nz_r
              );
            }
          }
        }
      }
    }
  }
}

/// Setcc-after-movzx-rb peephole: when the current `setcc r` is followed by a `movzx r, r` and a test/jcc on r,
/// collapse into a direct `jcc` (materializing fallthrough constant 0/1 after `jcc` when `r` is dead at target for
/// macro-fusion, or propagating through a subsequent `cmov`).
[[nodiscard]] AlVal xa_be_x64_lv_rw_setcc(auto ins, auto rem, auto o0, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  if ((al_head(o0) == int64_t{141}) && (al_nth(int64_t{1}, o0) == al_nth(int64_t{2}, ins))) {
    const auto r = al_nth(int64_t{2}, ins);
    if (al_is_pair(al_tail(out)) &&
      al_is_pair(al_tail(al_tail(out))) &&
      al_truthy([&]() -> AlVal {
        const auto o1 = al_nth(int64_t{1}, out);
        const auto o2 = al_nth(int64_t{2}, out);
        const auto l2 = al_nth(int64_t{2}, out_lives);
        return al_and(
          (((al_head(o1) == int64_t{28}) &&
              (al_nth(int64_t{1}, o1) == r) &&
              (al_nth(int64_t{2}, o1) == r)) ||
            ((al_head(o1) == int64_t{10}) &&
              (al_nth(int64_t{1}, o1) == r) &&
              al_equal(al_nth(int64_t{2}, o1), int64_t{0}))),
          [&]() -> AlVal {
            return al_and(
              ((al_head(o2) == int64_t{5}) || (al_head(o2) == int64_t{6})),
              [&]() -> AlVal {
                return al_and(
                  (al_equal(al_nth(int64_t{1}, o2), "e") || al_equal(al_nth(int64_t{1}, o2), "ne")),
                  [&]() -> AlVal {
                    return al_and(
                      al_or(
                        al_equal(al_nth(int64_t{1}, o2), "ne"),
                        [&]() -> AlVal {
                          return xa_be_x64_invertible_cc_p(al_nth(int64_t{1}, ins));
                        }
                      ),
                      [&]() -> AlVal {
                        return al_and(
                          ((l2 & int64_t{65536}) == int64_t{0}),
                          [&]() -> AlVal {
                            return xa_be_x64_lv_tgt_fl_dead_p(al_nth(int64_t{2}, o2), lbl_to_bid, live_in_m);
                          }
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
      }())) {
      const auto o2 = al_nth(int64_t{2}, out);
      const auto l1 = al_nth(int64_t{1}, out_lives);
      const auto l2 = al_nth(int64_t{2}, out_lives);
      const auto cc = al_nth(int64_t{1}, ins);
      const auto eff_cc = al_if(al_equal(al_nth(int64_t{1}, o2), "e"), [&]() { return xa_be_x64_invert_cc(cc); }, [&]() { return cc; });
      const auto njcc = al_list(al_head(o2), eff_cc, al_nth(int64_t{2}, o2));
      const auto tail_o = al_tail(al_tail(al_tail(out)));
      const auto tail_l = al_tail(al_tail(al_tail(out_lives)));
      const auto tin = xa_be_x64_lv_tgt_in(al_nth(int64_t{2}, o2), lbl_to_bid, live_in_m);
      if ((l1 & al_shl(int64_t{1}, r)) == int64_t{0}) {
        const auto nlive = xa_be_x64_lv_step(njcc, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
        return al_list(rem, nlive, al_cons(njcc, tail_o), al_cons(l2, tail_l));
      } else if ((tin >= int64_t{0}) &&
        ((tin & al_shl(int64_t{1}, r)) == int64_t{0}) &&
        (!(r == int64_t{4})) &&
        (!(r == int64_t{5}))) {
        const auto fv = (al_equal(al_nth(int64_t{1}, o2), "e") ? int64_t{1} : int64_t{0});
        const auto mi = al_if(((fv == int64_t{0}) && ((l2 & int64_t{65536}) == int64_t{0})), [&]() { return al_list(int64_t{163}, r, r); }, [&]() { return al_list(int64_t{4}, r, fv); });
        const auto lm = xa_be_x64_lv_step(mi, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
        const auto nlive = xa_be_x64_lv_step(njcc, lm, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
        return al_list(
          rem,
          nlive,
          al_cons(njcc, al_cons(mi, tail_o)),
          al_cons(lm, al_cons(l2, tail_l))
        );
      } else {
        const auto lj = xa_be_x64_lv_step(njcc, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
        const auto lzx = xa_be_x64_lv_step(o0, lj, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
        const auto nlive = ((lj & (int64_t{131071} ^ al_shl(int64_t{1}, r))) | int64_t{65536});
        return al_list(
          rem,
          nlive,
          al_cons(ins, al_cons(o0, al_cons(njcc, tail_o))),
          al_cons(lzx, al_cons(lj, al_cons(l2, tail_l)))
        );
      }
    } else {
      const auto m = xa_be_x64_lv_find_cmov_pre(r, al_tail(out), al_tail(out_lives), int64_t{2}, nullptr);
      if (al_is_null(m)) {
        return nullptr;
      } else {
        const auto pre_ts = al_nth(int64_t{0}, m);
        const auto post_ts = al_nth(int64_t{1}, m);
        const auto cmov = al_nth(int64_t{2}, m);
        const auto l_cmov = al_nth(int64_t{3}, m);
        const auto tail_o = al_nth(int64_t{4}, m);
        const auto tail_l = al_nth(int64_t{5}, m);
        const auto eff_cc = al_if(al_equal(al_nth(int64_t{1}, cmov), "e"), [&]() { return xa_be_x64_invert_cc(al_nth(int64_t{1}, ins)); }, [&]() { return al_nth(int64_t{1}, ins); });
        const auto cmov_rw = al_list(int64_t{76}, eff_cc, al_nth(int64_t{2}, cmov), al_nth(int64_t{3}, cmov));
        const auto rev_seq = al_cons(cmov_rw, xa_append_fast(al_reverse(post_ts), al_reverse(pre_ts)));
        const auto res = xa_be_x64_lv_prepend_rewritten(
          rev_seq,
          l_cmov,
          tail_o,
          tail_l,
          lbl_to_bid,
          live_in_m,
          call_arity_m,
          ret_mask
        );
        return al_list(rem, al_nth(int64_t{0}, res), al_nth(int64_t{1}, res), al_nth(int64_t{2}, res));
      }
    }
  } else {
    return nullptr;
  }
}

/// True when `o0` unconditionally overwrites `r` after reading it (so `mov r, s` can substitute `s` even if `r` is live).
// local
[[nodiscard]] AlVal xa_be_x64_lv_mov_ovw_p(auto o0, auto o0_op, auto r) {
  const auto xar_case_k = o0_op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{120}:
      case int64_t{148}:
      case int64_t{187}:
      case int64_t{246}:
      case int64_t{247}:
      case int64_t{56}:
      case int64_t{69}:
      case int64_t{77}:
      case int64_t{189}:
      {
        return (al_nth(int64_t{1}, o0) == r);
      }
      case int64_t{145}:
      {
        return (al_nth(int64_t{2}, o0) == r);
      }
      default: break;
    }
  }
  return nullptr;
}

/// `mov r, s` peephole: fold `and r,m; cmp r,k; jcc` into `test s,m; jcc` (for k=0 or single-bit k=m) or
/// `lea r,[s-k]; test r,m; jcc`, and substitute source `s` into `o0` when `r` dies or `o0` overwrites `r`.
[[nodiscard]] AlVal xa_be_x64_lv_rw_mov(auto ins, auto rem, auto o0, auto o0_op, auto l0, auto out, auto out_lives, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask) {
  const auto r = al_nth(int64_t{1}, ins);
  const auto s = al_nth(int64_t{2}, ins);
  if ((!(r == s)) &&
    (!(r == int64_t{4})) &&
    (!(r == int64_t{5})) &&
    (!(s == int64_t{4})) &&
    (!(s == int64_t{5})) &&
    (o0_op == int64_t{31}) &&
    (al_nth(int64_t{1}, o0) == r) &&
    al_is_int(al_nth(int64_t{2}, o0)) &&
    al_is_pair(al_tail(out)) &&
    al_is_pair(al_tail(al_tail(out))) &&
    al_truthy([&]() -> AlVal {
      const auto o1 = al_nth(int64_t{1}, out);
      const auto o2 = al_nth(int64_t{2}, out);
      const auto l1 = al_nth(int64_t{1}, out_lives);
      const auto l2 = al_nth(int64_t{2}, out_lives);
      return al_and(
        (al_head(o1) == int64_t{10}),
        [&]() -> AlVal {
          return al_and(
            (al_nth(int64_t{1}, o1) == r),
            [&]() -> AlVal {
              return al_and(
                al_is_int(al_nth(int64_t{2}, o1)),
                [&]() -> AlVal {
                  return al_and(
                    ((l1 & al_shl(int64_t{1}, r)) == int64_t{0}),
                    [&]() -> AlVal {
                      return al_and(
                        ((al_head(o2) == int64_t{5}) || (al_head(o2) == int64_t{6})),
                        [&]() -> AlVal {
                          return al_and(
                            (al_equal(al_nth(int64_t{1}, o2), "e") || al_equal(al_nth(int64_t{1}, o2), "ne")),
                            [&]() -> AlVal {
                              return al_and(
                                ((l2 & int64_t{65536}) == int64_t{0}),
                                [&]() -> AlVal {
                                  return xa_be_x64_lv_tgt_fl_dead_p(al_nth(int64_t{2}, o2), lbl_to_bid, live_in_m);
                                }
                              );
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }())) {
    const auto m = al_nth(int64_t{2}, o0);
    const auto k = al_nth(int64_t{2}, al_nth(int64_t{1}, out));
    const auto o2 = al_nth(int64_t{2}, out);
    const auto l2 = al_nth(int64_t{2}, out_lives);
    const auto tail_o = al_tail(al_tail(al_tail(out)));
    const auto tail_l = al_tail(al_tail(al_tail(out_lives)));
    const auto tok = al_or(
      ((m >= int64_t{0}) && (m <= int64_t{127})),
      [&]() -> AlVal {
        return al_and((!(s == int64_t{0})), [&]() -> AlVal { return xa_be_x64_i32_fits(m); });
      }
    );
    if (al_truthy(tok) && (k == int64_t{0})) {
      const auto nt = al_list(int64_t{13}, s, m);
      const auto lo2 = xa_be_x64_lv_step(o2, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      const auto nlive = xa_be_x64_lv_step(nt, lo2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(rem, nlive, al_cons(nt, al_cons(o2, tail_o)), al_cons(lo2, al_cons(l2, tail_l)));
    } else if (al_truthy(tok) &&
      (m > int64_t{0}) &&
      al_equal(k, m) &&
      ((m & al_fx_sub(m, int64_t{1})) == int64_t{0})) {
      const auto nt = al_list(int64_t{13}, s, m);
      const auto nj = al_list(
        al_head(o2),
        xa_be_x64_invert_cc(al_nth(int64_t{1}, o2)),
        al_nth(int64_t{2}, o2)
      );
      const auto lo2 = xa_be_x64_lv_step(nj, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      const auto nlive = xa_be_x64_lv_step(nt, lo2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(rem, nlive, al_cons(nt, al_cons(nj, tail_o)), al_cons(lo2, al_cons(l2, tail_l)));
    } else if ((m > int64_t{0}) &&
      (m <= int64_t{127}) &&
      ((m & al_fx_add(m, int64_t{1})) == int64_t{0}) &&
      (k > int64_t{0}) &&
      (k <= m)) {
      const auto nlea = al_list(int64_t{14}, r, s, al_fx_sub(int64_t{0}, k));
      const auto ntst = al_list(int64_t{13}, r, m);
      const auto lo2 = xa_be_x64_lv_step(o2, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      const auto ltst = xa_be_x64_lv_step(ntst, lo2, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      const auto nlive = xa_be_x64_lv_step(nlea, ltst, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(
        rem,
        nlive,
        al_cons(nlea, al_cons(ntst, al_cons(o2, tail_o))),
        al_cons(ltst, al_cons(lo2, al_cons(l2, tail_l)))
      );
    } else {
      return nullptr;
    }
  } else if ((!(r == s)) &&
    (!(r == int64_t{4})) &&
    (!(r == int64_t{5})) &&
    (!(s == int64_t{4})) &&
    (!(s == int64_t{5})) &&
    (((l0 & al_shl(int64_t{1}, r)) == int64_t{0}) ||
      al_truthy(xa_be_x64_lv_mov_ovw_p(o0, o0_op, r)))) {
    const auto nins = xa_be_x64_lv_rw_mov_subst(o0, o0_op, r, s, ((l0 & al_shl(int64_t{1}, r)) == int64_t{0}));
    if (al_is_null(nins)) {
      return nullptr;
    } else {
      const auto nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask);
      return al_list(rem, nlive, al_cons(nins, al_tail(out)), al_cons(l0, al_tail(out_lives)));
    }
  } else {
    return nullptr;
  }
}

/// Attempt to rewrite `o0` by substituting source `s` for `r` (when `r` is dead in `l0`, or `o0` overwrites `r`).
[[nodiscard]] AlVal xa_be_x64_lv_rw_mov_subst(auto o0, auto o0_op, auto r, auto s, auto r_dead_p) {
  const auto xar_case_k = o0_op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{10}:
      case int64_t{13}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{1}, o0) == r)) {
          return al_list(o0_op, s, al_nth(int64_t{2}, o0));
        } else {
          return nullptr;
        }
      }
      case int64_t{31}:
      {
        if (al_truthy(r_dead_p) &&
          (al_nth(int64_t{1}, o0) == r) &&
          (((al_nth(int64_t{2}, o0) >= int64_t{0}) && (al_nth(int64_t{2}, o0) <= int64_t{127})) ||
            ((!(s == int64_t{0})) && al_truthy(xa_be_x64_i32_fits(al_nth(int64_t{2}, o0)))))) {
          return al_list(int64_t{13}, s, al_nth(int64_t{2}, o0));
        } else {
          return nullptr;
        }
      }
      case int64_t{22}:
      case int64_t{28}:
      {
        if (al_truthy(r_dead_p) && ((al_nth(int64_t{1}, o0) == r) || (al_nth(int64_t{2}, o0) == r))) {
          return al_list(
            o0_op,
            al_if((al_nth(int64_t{1}, o0) == r), [&]() { return s; }, [&]() { return al_nth(int64_t{1}, o0); }),
            al_if((al_nth(int64_t{2}, o0) == r), [&]() { return s; }, [&]() { return al_nth(int64_t{2}, o0); })
          );
        } else {
          return nullptr;
        }
      }
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        if ((al_nth(int64_t{2}, o0) == r) && (al_truthy(r_dead_p) || (al_nth(int64_t{1}, o0) == r))) {
          return al_list(o0_op, al_nth(int64_t{1}, o0), s, al_nth(int64_t{3}, o0));
        } else {
          return nullptr;
        }
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{120}:
      case int64_t{187}:
      case int64_t{246}:
      case int64_t{247}:
      {
        const auto b = al_nth(int64_t{2}, o0);
        const auto ix = al_nth(int64_t{3}, o0);
        if (((b == r) || (ix == r)) && (al_truthy(r_dead_p) || (al_nth(int64_t{1}, o0) == r))) {
          const auto nb = al_if((b == r), [&]() { return s; }, [&]() { return b; });
          const auto nix = al_if((ix == r), [&]() { return s; }, [&]() { return ix; });
          const auto t4 = al_tail(al_tail(al_tail(al_tail(o0))));
          if (al_is_pair(t4)) {
            return al_list(o0_op, al_nth(int64_t{1}, o0), nb, nix, al_head(t4));
          } else {
            return al_list(o0_op, al_nth(int64_t{1}, o0), nb, nix);
          }
        } else {
          return nullptr;
        }
      }
      case int64_t{148}:
      {
        const auto b = al_nth(int64_t{2}, o0);
        const auto ix = al_nth(int64_t{3}, o0);
        if (((b == r) || (ix == r)) && (al_truthy(r_dead_p) || (al_nth(int64_t{1}, o0) == r))) {
          return al_list(
            int64_t{148},
            al_nth(int64_t{1}, o0),
            al_if((b == r), [&]() { return s; }, [&]() { return b; }),
            al_if((ix == r), [&]() { return s; }, [&]() { return ix; }),
            al_nth(int64_t{4}, o0),
            al_nth(int64_t{5}, o0)
          );
        } else {
          return nullptr;
        }
      }
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{248}:
      {
        const auto b = al_nth(int64_t{1}, o0);
        const auto ix = al_nth(int64_t{2}, o0);
        const auto v = al_nth(int64_t{3}, o0);
        if (al_truthy(r_dead_p) && ((b == r) || (ix == r) || (v == r))) {
          const auto nb = al_if((b == r), [&]() { return s; }, [&]() { return b; });
          const auto nix = al_if((ix == r), [&]() { return s; }, [&]() { return ix; });
          const auto nv = al_if((v == r), [&]() { return s; }, [&]() { return v; });
          const auto t4 = al_tail(al_tail(al_tail(al_tail(o0))));
          if (al_is_pair(t4)) {
            return al_list(o0_op, nb, nix, nv, al_head(t4));
          } else {
            return al_list(o0_op, nb, nix, nv);
          }
        } else {
          return nullptr;
        }
      }
      case int64_t{3}:
      case int64_t{39}:
      case int64_t{136}:
      case int64_t{144}:
      {
        if (al_truthy(r_dead_p) && ((al_nth(int64_t{1}, o0) == r) || (al_nth(int64_t{3}, o0) == r))) {
          return al_list(
            o0_op,
            al_if((al_nth(int64_t{1}, o0) == r), [&]() { return s; }, [&]() { return al_nth(int64_t{1}, o0); }),
            al_nth(int64_t{2}, o0),
            al_if((al_nth(int64_t{3}, o0) == r), [&]() { return s; }, [&]() { return al_nth(int64_t{3}, o0); })
          );
        } else {
          return nullptr;
        }
      }
      case int64_t{142}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{1}, o0) == r)) {
          return al_list(int64_t{142}, s, al_nth(int64_t{2}, o0), al_nth(int64_t{3}, o0));
        } else {
          return nullptr;
        }
      }
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{37}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{2}, o0) == r) && (!(al_nth(int64_t{1}, o0) == r))) {
          return al_list(o0_op, al_nth(int64_t{1}, o0), s);
        } else {
          return nullptr;
        }
      }
      case int64_t{56}:
      case int64_t{69}:
      case int64_t{189}:
      {
        if ((al_nth(int64_t{2}, o0) == r) && (al_truthy(r_dead_p) || (al_nth(int64_t{1}, o0) == r))) {
          return al_list(o0_op, al_nth(int64_t{1}, o0), s);
        } else {
          return nullptr;
        }
      }
      case int64_t{78}:
      case int64_t{139}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{2}, o0) == r) && (!(al_nth(int64_t{1}, o0) == r))) {
          return al_list(o0_op, al_nth(int64_t{1}, o0), s);
        } else {
          return nullptr;
        }
      }
      case int64_t{77}:
      {
        if ((al_nth(int64_t{2}, o0) == r) && (al_truthy(r_dead_p) || (al_nth(int64_t{1}, o0) == r))) {
          return al_list(int64_t{77}, al_nth(int64_t{1}, o0), s, al_nth(int64_t{3}, o0));
        } else {
          return nullptr;
        }
      }
      case int64_t{76}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{3}, o0) == r) && (!(al_nth(int64_t{2}, o0) == r))) {
          return al_list(int64_t{76}, al_nth(int64_t{1}, o0), al_nth(int64_t{2}, o0), s);
        } else {
          return nullptr;
        }
      }
      case int64_t{145}:
      {
        if ((al_nth(int64_t{3}, o0) == r) && (al_truthy(r_dead_p) || (al_nth(int64_t{2}, o0) == r))) {
          return al_list(int64_t{145}, al_nth(int64_t{1}, o0), al_nth(int64_t{2}, o0), s);
        } else {
          return nullptr;
        }
      }
      case int64_t{17}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{2}, o0) == r) && (!(s == int64_t{11}))) {
          return al_list(int64_t{17}, al_nth(int64_t{1}, o0), s);
        } else {
          return nullptr;
        }
      }
      case int64_t{71}:
      case int64_t{79}:
      case int64_t{92}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{2}, o0) == r)) {
          return al_list(o0_op, al_nth(int64_t{1}, o0), s);
        } else {
          return nullptr;
        }
      }
      case int64_t{81}:
      case int64_t{95}:
      case int64_t{97}:
      case int64_t{106}:
      case int64_t{111}:
      case int64_t{114}:
      case int64_t{121}:
      case int64_t{126}:
      case int64_t{127}:
      case int64_t{134}:
      case int64_t{171}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{2}, o0) == r)) {
          return al_list(o0_op, al_nth(int64_t{1}, o0), s, al_nth(int64_t{3}, o0));
        } else {
          return nullptr;
        }
      }
      case int64_t{96}:
      case int64_t{98}:
      case int64_t{107}:
      case int64_t{115}:
      case int64_t{122}:
      case int64_t{128}:
      case int64_t{151}:
      {
        if (al_truthy(r_dead_p) && (al_nth(int64_t{1}, o0) == r)) {
          return al_list(o0_op, s, al_nth(int64_t{2}, o0), al_nth(int64_t{3}, o0));
        } else {
          return nullptr;
        }
      }
      default: break;
    }
  }
  return nullptr;
}

/// Rewrite from the last block to the first, prepending each rewritten body once.
/// Keep the accumulated suffix out of the block rewriter so its local folds cannot cross labels.
// local
[[nodiscard]] AlVal xa_be_x64_lv_emit_blks(auto blks, auto i, auto nb, auto lbl_to_bid, auto live_in_m, auto call_arity_m, auto ret_mask, auto safe_slot_min, auto nz_m, auto acc) {
  if (i < int64_t{0}) {
    return acc;
  } else {
    const auto blk = al_vec_ref(blks, i);
    const auto next = al_fx_add(i, int64_t{1});
    const auto ft_raw = al_if((al_truthy(al_at_c<3>(blk)) && (next < nb)), [&]() { return xa_be_x64_lv_get(live_in_m, next); }, [&]() { return nullptr; });
    const auto live_out = al_if(al_is_null(ft_raw), [&]() { return int64_t{0}; }, [&]() { return ft_raw; });
    const auto lbls = al_at_c<1>(blk);
    const auto nz_r = [&]() -> AlVal {
      if ((!al_is_null(nz_m)) &&
        (i > int64_t{0}) &&
        (!(al_truthy(al_at_c<3>(al_vec_ref(blks, al_fx_sub(i, int64_t{1})))))) &&
        al_is_pair(lbls) &&
        al_is_null(al_tail(lbls)) &&
        al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, al_head(lbls))))) {
        const auto v = al_get(nz_m, al_nth(int64_t{1}, al_head(lbls)));
        if (al_is_null(v)) {
          return int64_t{-1};
        } else {
          return v;
        }
      } else {
        return int64_t{-1};
      }
    }();
    const auto rw_insts = xa_be_x64_lv_rewrite_blk(
      al_at_c<2>(blk),
      live_out,
      nullptr,
      nullptr,
      lbl_to_bid,
      live_in_m,
      call_arity_m,
      ret_mask,
      safe_slot_min,
      nz_r
    );
    return xa_be_x64_lv_emit_blks(
      blks,
      al_fx_sub(i, int64_t{1}),
      nb,
      lbl_to_bid,
      live_in_m,
      call_arity_m,
      ret_mask,
      safe_slot_min,
      nz_m,
      xa_append_fast(lbls, xa_append_fast(rw_insts, acc))
    );
  }
}

/// Exact 17-bit (16 GPR + RFLAGS) backward liveness and dead-def/copy-retarget optimization over one function's IR,
/// stripping unreferenced local labels inline (preserving `cold-first`), fast-pathing single-block leaf functions,
/// seeding `mv-ret-p` so `raw-mv` and multi-return `no-tc` functions keep `rdx`/`rcx`/`r8` live at `ret`,
/// and using pre-summarized O(1) block fixpoint sweeps for multi-block functions.
[[nodiscard]] AlVal xa_be_x64_liveness_opt_r3(auto ir_list, auto ref_m, auto cold_first, auto call_arity_m, auto safe_slot_min, auto mv_ret_p) {
  if (al_is_null(ir_list)) {
    return ir_list;
  } else {
    const auto sp = xa_be_x64_lv_split(
      ir_list,
      ref_m,
      cold_first,
      int64_t{0},
      nullptr,
      nullptr,
      nullptr,
      mv_ret_p,
      nullptr,
      {}
    );
    const auto blks_raw = al_nth(int64_t{0}, sp);
    const auto lbl_to_bid = al_nth(int64_t{1}, sp);
    const auto ret_mask = (al_truthy(al_nth(int64_t{2}, sp)) ? int64_t{61759} : int64_t{61497});
    if (al_is_null(blks_raw)) {
      return ir_list;
    } else if (al_is_null(al_tail(blks_raw)) && (!al_truthy(al_at_c<4>(al_head(blks_raw))))) {
      const auto b0 = al_head(blks_raw);
      const auto rev0 = al_at_c<2>(b0);
      const auto lop = al_if(al_is_pair(rev0), [&]() { return al_head(al_head(rev0)); }, [&]() { return int64_t{-1}; });
      const auto self_jmp = (((lop == int64_t{7}) || (lop == int64_t{8})) &&
        al_has(lbl_to_bid, al_nth(int64_t{1}, al_head(rev0))));
      if (!al_truthy(self_jmp)) {
        const auto rw0 = xa_be_x64_lv_rewrite_blk(
          rev0,
          int64_t{0},
          nullptr,
          nullptr,
          lbl_to_bid,
          nullptr,
          call_arity_m,
          ret_mask,
          safe_slot_min,
          int64_t{-1}
        );
        return xa_append_fast(al_at_c<1>(b0), rw0);
      } else {
        const auto blks = xa_be_x64_lv_prep_blks(blks_raw, lbl_to_bid, call_arity_m, ret_mask, nullptr);
        const auto live_in_m = xa_be_x64_lv_solve(blks, int64_t{1});
        if (al_is_null(live_in_m)) {
          return ir_list;
        } else {
          return xa_be_x64_lv_emit_blks(
            blks,
            int64_t{0},
            int64_t{1},
            lbl_to_bid,
            live_in_m,
            call_arity_m,
            ret_mask,
            safe_slot_min,
            nullptr,
            nullptr
          );
        }
      }
    } else {
      const auto blks = xa_be_x64_lv_prep_blks(blks_raw, lbl_to_bid, call_arity_m, ret_mask, nullptr);
      const auto nb = al_len(blks);
      const auto live_in_m = xa_be_x64_lv_solve(blks, nb);
      if (al_is_null(live_in_m)) {
        return ir_list;
      } else {
        const auto nz_m = al_if((nb > int64_t{1}), [&]() { return xa_be_x64_lv_nz_lbls(blks, int64_t{0}, nb, AlMap{}); }, [&]() { return nullptr; });
        return xa_be_x64_lv_emit_blks(
          blks,
          al_fx_sub(nb, int64_t{1}),
          nb,
          lbl_to_bid,
          live_in_m,
          call_arity_m,
          ret_mask,
          safe_slot_min,
          nz_m,
          nullptr
        );
      }
    }
  }
}

/// Backwards-compatible 5-argument liveness pass entry point (`mv-ret-p` inferred from TC ops only).
[[nodiscard]] AlVal xa_be_x64_liveness_opt_r2(auto ir_list, auto ref_m, auto cold_first, auto call_arity_m, auto safe_slot_min) {
  return xa_be_x64_liveness_opt_r3(
    ir_list,
    ref_m,
    cold_first,
    call_arity_m,
    safe_slot_min,
    nullptr
  );
}

/// Backwards-compatible 4-argument liveness pass entry point (spill-cache promotion disabled).
[[nodiscard]] AlVal xa_be_x64_liveness_opt_ex(auto ir_list, auto ref_m, auto cold_first, auto call_arity_m) {
  return xa_be_x64_liveness_opt_r2(ir_list, ref_m, cold_first, call_arity_m, nullptr);
}

/// Backwards-compatible 1-argument liveness pass entry point.
[[nodiscard]] AlVal xa_be_x64_liveness_opt(auto ir_list) {
  return xa_be_x64_liveness_opt_ex(ir_list, nullptr, nullptr, nullptr);
}

/// Copy the unchanged run up to `stop` onto the reversed edited prefix, only when an edit needs it.
// local
[[nodiscard]] AlVal xa_be_x64_br_flush(auto xs, auto stop, auto acc) {
  if (al_eq(xs, stop)) {
    return acc;
  } else {
    return xa_be_x64_br_flush(al_tail(xs), stop, al_cons(al_head(xs), acc));
  }
}

/// Trim exposed fallthrough branches, sharing the untouched suffix. `prev` is the last emitted instruction,
/// whether it lives in the pending original run or the already edited prefix.
// local
[[nodiscard]] AlVal xa_be_x64_br_clean_loop(auto xs, auto pending, auto prev, auto has_lj, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(xa_rev_prepend(acc, pending), has_lj);
  } else {
    const auto ins = al_head(xs);
    const auto r1 = al_tail(xs);
    const auto xar_case_k = al_head(ins);
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{5}:
        {
          const auto dst = al_nth(int64_t{2}, ins);
          if (al_truthy(xa_be_x64_peep_leading_lbl_p(r1, dst))) {
            return xa_be_x64_br_clean_loop(r1, r1, prev, has_lj, xa_be_x64_br_flush(pending, xs, acc));
          } else if (al_is_pair(r1) &&
            (al_head(al_head(r1)) == int64_t{7}) &&
            al_truthy(xa_be_x64_peep_local_lbl_p(al_head(al_tail(al_head(r1))))) &&
            al_truthy(xa_be_x64_peep_leading_lbl_p(al_tail(r1), dst))) {
            const auto dst2 = al_head(al_tail(al_head(r1)));
            const auto rest = al_tail(r1);
            const auto pre = xa_be_x64_br_flush(pending, xs, acc);
            if (al_truthy(xa_be_x64_peep_leading_lbl_p(rest, dst2))) {
              return xa_be_x64_br_clean_loop(rest, rest, prev, has_lj, pre);
            } else {
              const auto j = al_list(int64_t{5}, xa_be_x64_invert_cc(al_head(al_tail(ins))), dst2);
              return xa_be_x64_br_clean_loop(rest, rest, j, has_lj, al_cons(j, pre));
            }
          } else {
            return xa_be_x64_br_clean_loop(r1, pending, ins, has_lj, acc);
          }
        }
        case int64_t{7}:
        {
          const auto dst = al_head(al_tail(ins));
          if (al_truthy(xa_be_x64_peep_leading_lbl_p(r1, dst))) {
            return xa_be_x64_br_clean_loop(r1, r1, prev, has_lj, xa_be_x64_br_flush(pending, xs, acc));
          } else if (al_is_pair(prev) &&
            (al_head(prev) == int64_t{5}) &&
            al_truthy(xa_be_x64_peep_local_lbl_p(dst)) &&
            al_truthy(xa_be_x64_peep_leading_lbl_p(r1, al_nth(int64_t{2}, prev)))) {
            const auto j = al_list(int64_t{5}, xa_be_x64_invert_cc(al_head(al_tail(prev))), dst);
            const auto pre = xa_be_x64_br_flush(pending, xs, acc);
            return xa_be_x64_br_clean_loop(r1, r1, j, has_lj, al_cons(j, al_tail(pre)));
          } else {
            return xa_be_x64_br_clean_loop(
              r1,
              pending,
              ins,
              al_or(has_lj, [&]() -> AlVal { return xa_be_x64_peep_local_lbl_p(dst); }),
              acc
            );
          }
        }
        default: break;
      }
    }
    return xa_be_x64_br_clean_loop(r1, pending, ins, has_lj, acc);
  }
}

/// Return `(cleaned-ir . has-local-jmp)` to let the caller skip stub analysis on straight-line code.
// local
[[nodiscard]] AlVal xa_be_x64_br_clean(auto ir) {
  return xa_be_x64_br_clean_loop(ir, ir, nullptr, nullptr, nullptr);
}

/// Scan IR to count direct branch refs to local labels, detect fallthrough/aliased labels, and mark indirect targets.
[[nodiscard]] AlVal xa_be_x64_stub_scan(auto xs, auto prev_term_p, auto ref_cnt, auto fall_m, auto bad_m) {
  if (al_is_null(xs)) {
    return al_list(ref_cnt, fall_m, bad_m);
  } else {
    const auto ins = al_head(xs);
    const auto r1 = al_tail(xs);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        {
          const auto l = al_nth(int64_t{1}, ins);
          const auto next_lbl = (al_is_pair(r1) && (al_head(al_head(r1)) == int64_t{0}));
          const auto fm1 = al_if(((!al_truthy(prev_term_p)) || al_truthy(next_lbl)), [&]() { return al_put(fall_m, l, true); }, [&]() { return fall_m; });
          return xa_be_x64_stub_scan(r1, nullptr, ref_cnt, fm1, bad_m);
        }
        case int64_t{5}:
        case int64_t{6}:
        {
          const auto l = al_nth(int64_t{2}, ins);
          const auto c = al_get(ref_cnt, l);
          return xa_be_x64_stub_scan(
            r1,
            nullptr,
            al_put(ref_cnt, l, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); })),
            fall_m,
            bad_m
          );
        }
        case int64_t{7}:
        case int64_t{8}:
        {
          const auto l = al_nth(int64_t{1}, ins);
          const auto c = al_get(ref_cnt, l);
          return xa_be_x64_stub_scan(
            r1,
            true,
            al_put(ref_cnt, l, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); })),
            fall_m,
            bad_m
          );
        }
        case int64_t{21}:
        case int64_t{60}:
        {
          return xa_be_x64_stub_scan(r1, true, ref_cnt, fall_m, bad_m);
        }
        case int64_t{15}:
        case int64_t{16}:
        {
          return xa_be_x64_stub_scan(
            r1,
            nullptr,
            ref_cnt,
            fall_m,
            al_put(bad_m, al_nth(int64_t{2}, ins), true)
          );
        }
        case int64_t{17}:
        case int64_t{47}:
        {
          return xa_be_x64_stub_scan(
            r1,
            nullptr,
            ref_cnt,
            fall_m,
            al_put(bad_m, al_nth(int64_t{1}, ins), true)
          );
        }
        default: break;
      }
    }
    return xa_be_x64_stub_scan(r1, nullptr, ref_cnt, fall_m, bad_m);
  }
}

/// Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil.
[[nodiscard]] AlVal xa_be_x64_stub_body(auto xs, auto k, auto acc) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{7}) && (k > int64_t{0})) {
      return al_cons(al_reverse(acc), al_nth(int64_t{1}, ins));
    } else if ((k >= int64_t{4}) ||
      (op == int64_t{0}) ||
      (op == int64_t{5}) ||
      (op == int64_t{6}) ||
      (op == int64_t{7}) ||
      (op == int64_t{8}) ||
      (op == int64_t{9}) ||
      (op == int64_t{21}) ||
      (op == int64_t{51}) ||
      (op == int64_t{191}) ||
      (op == int64_t{59}) ||
      (op == int64_t{60}) ||
      (op == int64_t{75}) ||
      (op == int64_t{186})) {
      return nullptr;
    } else {
      return xa_be_x64_stub_body(al_tail(xs), al_fx_add(k, int64_t{1}), al_cons(ins, acc));
    }
  }
}

/// Find possible hoistable stubs before allocating the full reference and fallthrough tables.
/// A stub must follow a terminator, cannot alias the next label, and ends in a local direct jump.
// local
[[nodiscard]] AlVal xa_be_x64_stub_candidates(auto xs, auto prev_term, auto keep_lbl, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto rest = al_tail(xs);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        {
          const auto l = al_head(al_tail(ins));
          const auto sb = [&]() -> AlVal {
            if (al_truthy(prev_term) &&
              al_truthy(xa_be_x64_peep_local_lbl_p(l)) &&
              (!(al_equal(l, keep_lbl)))) {
              return xa_be_x64_stub_body(rest, int64_t{0}, nullptr);
            } else {
              return nullptr;
            }
          }();
          const auto dst = al_if(al_truthy(sb), [&]() { return al_tail(sb); }, [&]() { return nullptr; });
          return xa_be_x64_stub_candidates(
            rest,
            nullptr,
            keep_lbl,
            [&]() -> AlVal {
              if (al_truthy(sb) &&
                al_truthy(xa_be_x64_peep_local_lbl_p(dst)) &&
                (!(al_equal(l, dst))) &&
                (!(al_equal(dst, keep_lbl)))) {
                return al_cons(al_cons(l, sb), acc);
              } else {
                return acc;
              }
            }()
          );
        }
        case int64_t{7}:
        case int64_t{8}:
        case int64_t{21}:
        case int64_t{60}:
        {
          return xa_be_x64_stub_candidates(rest, true, keep_lbl, acc);
        }
        default: break;
      }
    }
    return xa_be_x64_stub_candidates(rest, nullptr, keep_lbl, acc);
  }
}

/// Select stubs with one destination predecessor and neither fallthrough nor address-taken aliases.
/// Process them in source order so conflicting candidates keep the original winner.
// local
[[nodiscard]] AlVal xa_be_x64_stub_collect(auto cands, auto ref_cnt, auto fall_m, auto bad_m, auto drop_m, auto redir_m, auto splice_m, auto used_m) {
  if (al_is_null(cands)) {
    return al_list(drop_m, redir_m, splice_m);
  } else {
    const auto entry = al_head(cands);
    const auto ls = al_head(entry);
    const auto sb = al_tail(entry);
    const auto lt = al_tail(sb);
    const auto sc = al_get(ref_cnt, ls);
    if ((!al_is_null(sc)) &&
      (sc >= int64_t{1}) &&
      al_equal(al_get(ref_cnt, lt), int64_t{1}) &&
      (!(al_has(fall_m, ls))) &&
      (!(al_has(bad_m, ls))) &&
      (!(al_has(used_m, ls))) &&
      (!(al_has(fall_m, lt))) &&
      (!(al_has(bad_m, lt))) &&
      (!(al_has(used_m, lt)))) {
      return xa_be_x64_stub_collect(
        al_tail(cands),
        ref_cnt,
        fall_m,
        bad_m,
        al_put(drop_m, ls, true),
        al_put(redir_m, ls, lt),
        al_put(splice_m, lt, al_head(sb)),
        al_put(al_put(used_m, ls, true), lt, true)
      );
    } else {
      return xa_be_x64_stub_collect(
        al_tail(cands),
        ref_cnt,
        fall_m,
        bad_m,
        drop_m,
        redir_m,
        splice_m,
        used_m
      );
    }
  }
}

/// Skip a dropped stub's instructions up through its terminating `(7 tgt)`.
[[nodiscard]] AlVal xa_be_x64_stub_skip(auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(al_head(xs)) == int64_t{7}) {
    return al_tail(xs);
  } else {
    return xa_be_x64_stub_skip(al_tail(xs));
  }
}

/// Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`.
[[nodiscard]] AlVal xa_be_x64_stub_rewrite(auto xs, auto drop_m, auto redir_m, auto splice_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{0}) && al_has(drop_m, al_nth(int64_t{1}, ins))) {
      return xa_be_x64_stub_rewrite(xa_be_x64_stub_skip(al_tail(xs)), drop_m, redir_m, splice_m, acc);
    } else if ((op == int64_t{0}) && al_has(splice_m, al_nth(int64_t{1}, ins))) {
      return xa_be_x64_stub_rewrite(
        al_tail(xs),
        drop_m,
        redir_m,
        splice_m,
        xa_rev_prepend(al_get(splice_m, al_nth(int64_t{1}, ins)), al_cons(ins, acc))
      );
    } else if (((op == int64_t{5}) || (op == int64_t{6})) && al_has(redir_m, al_nth(int64_t{2}, ins))) {
      return xa_be_x64_stub_rewrite(
        al_tail(xs),
        drop_m,
        redir_m,
        splice_m,
        al_cons(al_list(op, al_nth(int64_t{1}, ins), al_get(redir_m, al_nth(int64_t{2}, ins))), acc)
      );
    } else if (((op == int64_t{7}) || (op == int64_t{8})) && al_has(redir_m, al_nth(int64_t{1}, ins))) {
      return xa_be_x64_stub_rewrite(
        al_tail(xs),
        drop_m,
        redir_m,
        splice_m,
        al_cons(al_list(op, al_get(redir_m, al_nth(int64_t{1}, ins))), acc)
      );
    } else {
      return xa_be_x64_stub_rewrite(al_tail(xs), drop_m, redir_m, splice_m, al_cons(ins, acc));
    }
  }
}

/// Collect branch/address references and the only label shapes that may need CFG cleanup.
/// Keep candidate trampolines until all RIP-relative references are known, including forward ones.
// local
[[nodiscard]] AlVal xa_be_x64_ddb_index(auto xs, auto after_term, auto all_m, auto addr_m, auto dead, auto tramps) {
  if (al_is_null(xs)) {
    return al_list(all_m, addr_m, dead, tramps);
  } else {
    const auto ins = al_head(xs);
    const auto rest = al_tail(xs);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        {
          const auto l = al_nth(int64_t{1}, ins);
          if (al_truthy(xa_be_x64_peep_local_lbl_p(l))) {
            const auto next = al_if(al_is_null(rest), [&]() { return nullptr; }, [&]() { return al_head(rest); });
            const auto dst = al_if((al_is_pair(next) && (al_head(next) == int64_t{7})), [&]() { return al_nth(int64_t{1}, next); }, [&]() { return nullptr; });
            return xa_be_x64_ddb_index(
              rest,
              after_term,
              all_m,
              addr_m,
              al_if((al_truthy(after_term) && (!(al_has(all_m, l)))), [&]() { return al_cons(l, dead); }, [&]() { return dead; }),
              al_if(((!al_is_null(dst)) && al_truthy(xa_be_x64_peep_local_lbl_p(dst)) && (!(al_equal(l, dst)))), [&]() { return al_put(tramps, l, dst); }, [&]() { return tramps; })
            );
          } else {
            return xa_be_x64_ddb_index(rest, nullptr, all_m, addr_m, dead, tramps);
          }
        }
        case int64_t{5}:
        case int64_t{6}:
        case int64_t{7}:
        case int64_t{8}:
        case int64_t{15}:
        case int64_t{16}:
        case int64_t{17}:
        case int64_t{47}:
        {
          const auto l = al_if(((op == int64_t{5}) || (op == int64_t{6}) || (op == int64_t{15}) || (op == int64_t{16})), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_nth(int64_t{1}, ins); });
          const auto loc_p = xa_be_x64_peep_local_lbl_p(l);
          const auto all1 = al_if((al_truthy(loc_p) && (!(al_has(all_m, l)))), [&]() { return al_put(all_m, l, true); }, [&]() { return all_m; });
          const auto addr1 = [&]() -> AlVal {
            if (al_truthy(loc_p) &&
              ((op == int64_t{15}) || (op == int64_t{16}) || (op == int64_t{17}) || (op == int64_t{47})) &&
              (!(al_has(addr_m, l)))) {
              return al_put(addr_m, l, true);
            } else {
              return addr_m;
            }
          }();
          const auto dead1 = [&]() -> AlVal {
            if (al_truthy(after_term) &&
              (al_is_null(dead) || (!(al_eq(al_head(dead), al_sym("unlabeled-dead")))))) {
              return al_cons(al_sym("unlabeled-dead"), dead);
            } else {
              return dead;
            }
          }();
          return xa_be_x64_ddb_index(
            rest,
            ((op == int64_t{7}) || (op == int64_t{8})),
            all1,
            addr1,
            dead1,
            tramps
          );
        }
        case int64_t{21}:
        case int64_t{60}:
        case int64_t{75}:
        {
          return xa_be_x64_ddb_index(
            rest,
            true,
            all_m,
            addr_m,
            [&]() -> AlVal {
              if (al_truthy(after_term) &&
                (al_is_null(dead) || (!(al_eq(al_head(dead), al_sym("unlabeled-dead")))))) {
                return al_cons(al_sym("unlabeled-dead"), dead);
              } else {
                return dead;
              }
            }(),
            tramps
          );
        }
        case int64_t{51}:
        case int64_t{191}:
        {
          return xa_be_x64_ddb_index(rest, after_term, all_m, addr_m, dead, tramps);
        }
        default: break;
      }
    }
    return xa_be_x64_ddb_index(
      rest,
      nullptr,
      all_m,
      addr_m,
      [&]() -> AlVal {
        if (al_truthy(after_term) &&
          (al_is_null(dead) || (!(al_eq(al_head(dead), al_sym("unlabeled-dead")))))) {
          return al_cons(al_sym("unlabeled-dead"), dead);
        } else {
          return dead;
        }
      }(),
      tramps
    );
  }
}

/// xa-be-x64-ddb-index with each referenced fixnum label of `lo..hi` marked in slot `l - lo` of `sb` (filled in place)
/// instead of `all-m`, which keeps every other referenced label; returns `(list all-m addr-m dead tramps sb)`.
// local
// !unique: sb: !i64-vec
[[nodiscard]] AlVal xa_be_x64_ddb_index_bs(auto xs, auto after_term, auto all_m, std::vector<int64_t> sb, int64_t lo, int64_t hi, auto addr_m, auto dead, auto tramps) {
  if (al_is_null(xs)) {
    return al_list(all_m, addr_m, dead, tramps, sb);
  } else {
    const auto ins = al_head(xs);
    const auto rest = al_tail(xs);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        {
          const auto l = al_nth(int64_t{1}, ins);
          if (al_truthy(xa_be_x64_peep_local_lbl_p(l))) {
            const auto next = al_if(al_is_null(rest), [&]() { return nullptr; }, [&]() { return al_head(rest); });
            const auto dst = al_if((al_is_pair(next) && (al_head(next) == int64_t{7})), [&]() { return al_nth(int64_t{1}, next); }, [&]() { return nullptr; });
            const auto dead1 = [&]() -> AlVal {
              if (al_truthy(after_term) &&
                (!(al_truthy(((al_is_int(l) && (l >= lo) && (l <= hi)) ? (al_vec_ref(sb, al_fx_sub(l, lo)) == int64_t{1}) : al_has(all_m, l)))))) {
                return al_cons(l, dead);
              } else {
                return dead;
              }
            }();
            return xa_be_x64_ddb_index_bs(
              rest,
              after_term,
              all_m,
              sb,
              lo,
              hi,
              addr_m,
              dead1,
              al_if(((!al_is_null(dst)) && al_truthy(xa_be_x64_peep_local_lbl_p(dst)) && (!(al_equal(l, dst)))), [&]() { return al_put(tramps, l, dst); }, [&]() { return tramps; })
            );
          } else {
            return xa_be_x64_ddb_index_bs(rest, nullptr, all_m, sb, lo, hi, addr_m, dead, tramps);
          }
        }
        case int64_t{5}:
        case int64_t{6}:
        case int64_t{7}:
        case int64_t{8}:
        case int64_t{15}:
        case int64_t{16}:
        case int64_t{17}:
        case int64_t{47}:
        {
          const auto l = al_if(((op == int64_t{5}) || (op == int64_t{6}) || (op == int64_t{15}) || (op == int64_t{16})), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return al_nth(int64_t{1}, ins); });
          const auto term_p = ((op == int64_t{7}) || (op == int64_t{8}));
          const auto dead1 = [&]() -> AlVal {
            if (al_truthy(after_term) &&
              (al_is_null(dead) || (!(al_eq(al_head(dead), al_sym("unlabeled-dead")))))) {
              return al_cons(al_sym("unlabeled-dead"), dead);
            } else {
              return dead;
            }
          }();
          const auto addr_m1 = [&]() -> AlVal {
            if ((op == int64_t{15}) || (op == int64_t{16}) || (op == int64_t{17}) || (op == int64_t{47})) {
              if (al_truthy(xa_be_x64_peep_local_lbl_p(l)) && (!(al_has(addr_m, l)))) {
                return al_put(addr_m, l, true);
              } else {
                return addr_m;
              }
            } else {
              return addr_m;
            }
          }();
          if (al_is_int(l) && (l >= lo) && (l <= hi)) {
            return xa_be_x64_ddb_index_bs(
              rest,
              term_p,
              all_m,
              al_vec_set(sb, al_fx_sub(l, lo), int64_t{1}),
              lo,
              hi,
              addr_m1,
              dead1,
              tramps
            );
          } else {
            return xa_be_x64_ddb_index_bs(
              rest,
              term_p,
              al_if((al_truthy(xa_be_x64_peep_local_lbl_p(l)) && (!(al_has(all_m, l)))), [&]() { return al_put(all_m, l, true); }, [&]() { return all_m; }),
              sb,
              lo,
              hi,
              addr_m1,
              dead1,
              tramps
            );
          }
        }
        case int64_t{21}:
        case int64_t{60}:
        case int64_t{75}:
        {
          return xa_be_x64_ddb_index_bs(
            rest,
            true,
            all_m,
            sb,
            lo,
            hi,
            addr_m,
            [&]() -> AlVal {
              if (al_truthy(after_term) &&
                (al_is_null(dead) || (!(al_eq(al_head(dead), al_sym("unlabeled-dead")))))) {
                return al_cons(al_sym("unlabeled-dead"), dead);
              } else {
                return dead;
              }
            }(),
            tramps
          );
        }
        case int64_t{51}:
        case int64_t{191}:
        {
          return xa_be_x64_ddb_index_bs(rest, after_term, all_m, sb, lo, hi, addr_m, dead, tramps);
        }
        default: break;
      }
    }
    return xa_be_x64_ddb_index_bs(
      rest,
      nullptr,
      all_m,
      sb,
      lo,
      hi,
      addr_m,
      [&]() -> AlVal {
        if (al_truthy(after_term) &&
          (al_is_null(dead) || (!(al_eq(al_head(dead), al_sym("unlabeled-dead")))))) {
          return al_cons(al_sym("unlabeled-dead"), dead);
        } else {
          return dead;
        }
      }(),
      tramps
    );
  }
}

/// Marks the fixnum labels of `ks` within `lo..hi` in `sb` (the jump-table seed labels of xa-be-x64-ddb-index-bs).
// local
// !unique: sb: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_be_x64_ddb_seed_bits(auto ks, std::vector<int64_t> sb, int64_t lo, int64_t hi) {
  if (al_is_null(ks)) {
    return sb;
  } else if (al_truthy([&]() -> AlVal {
    const auto k = al_head(ks);
    return (al_is_int(k) && (k >= lo) && (k <= hi));
  }())) {
    return xa_be_x64_ddb_seed_bits(
      al_tail(ks),
      al_vec_set(sb, al_fx_sub(al_head(ks), lo), int64_t{1}),
      lo,
      hi
    );
  } else {
    return xa_be_x64_ddb_seed_bits(al_tail(ks), sb, lo, hi);
  }
}

/// xa-be-x64-ddb-unreferenced-p over the referenced set of xa-be-x64-ddb-index-bs (`sb` for `lo..hi`, else `refs`).
[[nodiscard]] AlVal xa_be_x64_ddb_unreferenced_bs_p(auto candidates, auto refs, auto sb, auto lo, auto hi) {
  if (al_is_null(candidates)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto c = al_head(candidates);
    return (!(al_truthy(((al_is_int(c) && (c >= lo) && (c <= hi)) ? (al_vec_ref(sb, al_fx_sub(c, lo)) == int64_t{1}) : al_has(refs, c)))));
  }())) {
    return true;
  } else {
    return xa_be_x64_ddb_unreferenced_bs_p(al_tail(candidates), refs, sb, lo, hi);
  }
}

/// If every candidate is referenced, no local block can trigger dead-block reachability.
// local
[[nodiscard]] AlVal xa_be_x64_ddb_unreferenced_p(auto candidates, auto refs) {
  if (al_is_null(candidates)) {
    return nullptr;
  } else if (!(al_has(refs, al_head(candidates)))) {
    return true;
  } else {
    return xa_be_x64_ddb_unreferenced_p(al_tail(candidates), refs);
  }
}

/// True if any label in `lbls` is non-local or present in `root-m` (jump-table target or address-taken handler).
[[nodiscard]] AlVal xa_be_x64_ddb_root_lbls_p(auto lbls, auto root_m) {
  if (al_is_null(lbls)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto l = al_nth(int64_t{1}, al_head(lbls));
    return ((!al_truthy(xa_be_x64_peep_local_lbl_p(l))) || al_has(root_m, l));
  }())) {
    return true;
  } else {
    return xa_be_x64_ddb_root_lbls_p(al_tail(lbls), root_m);
  }
}

/// Seed BFS worklist and reachable `!map` with entry block 0 plus all non-local/data-ref/address-taken root blocks,
/// then run `xa-be-x64-ddb-bfs` directly to keep `reach` uniquely owned (`!map`).
// !unique: reach: !map
[[nodiscard]] AlVal xa_be_x64_ddb_seed(auto blks, auto i, auto nb, auto root_m, auto l2b, auto work, AlMap reach) {
  if (i >= nb) {
    return xa_be_x64_ddb_bfs(blks, nb, l2b, work, reach);
  } else if ((i == int64_t{0}) ||
    al_truthy(xa_be_x64_ddb_root_lbls_p(al_at_c<1>(al_vec_ref(blks, i)), root_m))) {
    return xa_be_x64_ddb_seed(
      blks,
      al_fx_add(i, int64_t{1}),
      nb,
      root_m,
      l2b,
      al_cons(i, work),
      al_put(reach, i, true)
    );
  } else {
    return xa_be_x64_ddb_seed(blks, al_fx_add(i, int64_t{1}), nb, root_m, l2b, work, reach);
  }
}

/// Iterative BFS over local CFG edges computing the exact `!map` of reachable block ids.
// !unique: reach: !map
[[nodiscard]] AlVal xa_be_x64_ddb_bfs(auto blks, auto nb, auto l2b, auto work, AlMap reach) {
  if (al_is_null(work)) {
    return reach;
  } else {
    const auto bid = al_head(work);
    const auto b = al_vec_ref(blks, bid);
    return xa_be_x64_ddb_bfs_ins(
      al_at_c<2>(b),
      al_at_c<3>(b),
      al_fx_add(bid, int64_t{1}),
      blks,
      nb,
      l2b,
      al_tail(work),
      reach
    );
  }
}

/// Walks one block's reversed instructions pushing unseen local branch/jump targets onto BFS `work` and `!map` `reach`.
// local
// !unique: reach: !map
[[nodiscard]] AlVal xa_be_x64_ddb_bfs_ins(auto rev_ins, auto ft_p, auto ft_id, auto blks, auto nb, auto l2b, auto work, AlMap reach) {
  if (al_is_null(rev_ins)) {
    if (al_truthy(ft_p) && (ft_id < nb) && (!(al_has(reach, ft_id)))) {
      return xa_be_x64_ddb_bfs(blks, nb, l2b, al_cons(ft_id, work), al_put(reach, ft_id, true));
    } else {
      return xa_be_x64_ddb_bfs(blks, nb, l2b, work, reach);
    }
  } else {
    const auto ins = al_head(rev_ins);
    const auto op = al_head(ins);
    const auto tgt = [&]() -> AlVal {
      if ((op == int64_t{5}) || (op == int64_t{6})) {
        return al_nth(int64_t{2}, ins);
      } else if ((op == int64_t{7}) || (op == int64_t{8})) {
        return al_nth(int64_t{1}, ins);
      } else {
        return nullptr;
      }
    }();
    const auto tbid = al_if(al_is_null(tgt), [&]() { return nullptr; }, [&]() { return al_get(l2b, tgt); });
    if ((!al_is_null(tbid)) && (!(al_has(reach, tbid)))) {
      return xa_be_x64_ddb_bfs_ins(
        al_tail(rev_ins),
        ft_p,
        ft_id,
        blks,
        nb,
        l2b,
        al_cons(tbid, work),
        al_put(reach, tbid, true)
      );
    } else {
      return xa_be_x64_ddb_bfs_ins(al_tail(rev_ins), ft_p, ft_id, blks, nb, l2b, work, reach);
    }
  }
}

/// Emit reachable blocks back into a flat x86-64 IR list, keeping any bare `(51)` alignment directive
/// that `lv-split` separated immediately before a reachable block header.
[[nodiscard]] AlVal xa_be_x64_ddb_emit(auto blks, auto i, auto nb, auto reach, auto acc) {
  if (i >= nb) {
    return al_reverse(acc);
  } else if (al_has(reach, i)) {
    const auto b = al_vec_ref(blks, i);
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = xa_rev_prepend(al_at_c<1>(b), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_rev_prepend(al_reverse(al_at_c<2>(b)), _x_th_2);
    return xa_be_x64_ddb_emit(blks, al_fx_add(i, int64_t{1}), nb, reach, _x_th_3);
  } else if ((al_fx_add(i, int64_t{1}) < nb) &&
    al_has(reach, al_fx_add(i, int64_t{1})) &&
    al_truthy([&]() -> AlVal {
      const auto b = al_vec_ref(blks, i);
      return (al_is_null(al_at_c<1>(b)) &&
        (al_equal(al_at_c<2>(b), sexp(sexp(int64_t{51}))) ||
          al_equal(al_at_c<2>(b), sexp(sexp(int64_t{191})))));
    }())) {
    return xa_be_x64_ddb_emit(
      blks,
      al_fx_add(i, int64_t{1}),
      nb,
      reach,
      al_cons(al_head(al_at_c<2>(al_vec_ref(blks, i))), acc)
    );
  } else {
    return xa_be_x64_ddb_emit(blks, al_fx_add(i, int64_t{1}), nb, reach, acc);
  }
}

/// Exclude address-taken trampoline labels and caller-supplied roots from threading.
// local
[[nodiscard]] AlVal xa_be_x64_ddb_prune_tramps(auto labels, auto root_m, auto tramps) {
  if (al_is_null(labels)) {
    return tramps;
  } else {
    const auto l = al_head(labels);
    return xa_be_x64_ddb_prune_tramps(
      al_tail(labels),
      root_m,
      al_if(al_has(root_m, l), [&]() { return al_del(tramps, l); }, [&]() { return tramps; })
    );
  }
}

/// Resolve local trampoline chain `L -> tramp-m[L] -> ...` with bounded fuel (safe on cycles).
[[nodiscard]] AlVal xa_be_x64_ddb_resolve(auto lbl, auto tramp_m, auto fuel) {
  if ((fuel <= int64_t{0}) || (!(al_has(tramp_m, lbl)))) {
    return lbl;
  } else {
    const auto nxt = al_get(tramp_m, lbl);
    if (al_equal(nxt, lbl)) {
      return lbl;
    } else {
      return xa_be_x64_ddb_resolve(nxt, tramp_m, al_fx_sub(fuel, int64_t{1}));
    }
  }
}

/// Rewrite `(5/6 cc L)` and `(7/8 L)` through `tramp-m`, returning `(cons rewritten-ir changed-p)`.
[[nodiscard]] AlVal xa_be_x64_ddb_apply_tramps(auto xs, auto tramp_m, auto chg, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(al_reverse(acc), chg);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (((op == int64_t{5}) || (op == int64_t{6})) && al_has(tramp_m, al_nth(int64_t{2}, ins))) {
      const auto nt = xa_be_x64_ddb_resolve(al_nth(int64_t{2}, ins), tramp_m, int64_t{8});
      if (al_equal(nt, al_nth(int64_t{2}, ins))) {
        return xa_be_x64_ddb_apply_tramps(al_tail(xs), tramp_m, chg, al_cons(ins, acc));
      } else {
        return xa_be_x64_ddb_apply_tramps(
          al_tail(xs),
          tramp_m,
          true,
          al_cons(al_list(op, al_nth(int64_t{1}, ins), nt), acc)
        );
      }
    } else if (((op == int64_t{7}) || (op == int64_t{8})) && al_has(tramp_m, al_nth(int64_t{1}, ins))) {
      const auto nt = xa_be_x64_ddb_resolve(al_nth(int64_t{1}, ins), tramp_m, int64_t{8});
      if (al_equal(nt, al_nth(int64_t{1}, ins))) {
        return xa_be_x64_ddb_apply_tramps(al_tail(xs), tramp_m, chg, al_cons(ins, acc));
      } else {
        return xa_be_x64_ddb_apply_tramps(al_tail(xs), tramp_m, true, al_cons(al_list(op, nt), acc));
      }
    } else {
      return xa_be_x64_ddb_apply_tramps(al_tail(xs), tramp_m, chg, al_cons(ins, acc));
    }
  }
}

/// Thread empty local trampolines and remove unreachable local basic blocks (such as 0-indegree trampolines or dead
/// exits left after branch folding, jump threading, shrink-wrapping, or external-tailcall rewrites) so ACR CFG
/// verification sees no orphan roots and `xa-peephole-o2` leaves no dead trampoline blocks behind.
[[nodiscard]] AlVal xa_be_x64_drop_dead_blks(auto ir, auto ref0) {
  if (al_is_null(ir)) {
    return ir;
  } else {
    const auto r0 = al_if(al_is_null(ref0), [&]() { return AlMap{}; }, [&]() { return ref0; });
    const auto rg = xa_be_x64_peep_def_lbl_span(ir, int64_t{0}, int64_t{0}, nullptr);
    const auto bs_p = ((!al_is_null(rg)) && (al_fx_sub(al_tail(rg), al_head(rg)) <= int64_t{65535}));
    const auto lo = al_if(al_truthy(bs_p), [&]() { return al_head(rg); }, [&]() { return int64_t{0}; });
    const auto hi = al_if(al_truthy(bs_p), [&]() { return al_tail(rg); }, [&]() { return int64_t{-1}; });
    const auto idx = [&]() -> AlVal {
      if (al_truthy(bs_p)) {
        return xa_be_x64_ddb_index_bs(
          ir,
          nullptr,
          r0,
          xa_be_x64_ddb_seed_bits(
            al_if((al_len(r0) == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_map_keys(r0); }),
            al_i64_vec_make(al_fx_add(al_fx_sub(hi, lo), int64_t{1}), int64_t{0}),
            lo,
            hi
          ),
          lo,
          hi,
          r0,
          nullptr,
          AlMap{}
        );
      } else {
        return xa_be_x64_ddb_index(ir, nullptr, r0, r0, nullptr, AlMap{});
      }
    }();
    const auto tm0 = al_nth(int64_t{3}, idx);
    const auto tm = al_if((al_len(tm0) == int64_t{0}), [&]() { return tm0; }, [&]() { return xa_be_x64_ddb_prune_tramps(al_map_keys(tm0), al_nth(int64_t{1}, idx), tm0); });
    const auto tr = al_if((al_len(tm) == int64_t{0}), [&]() { return al_cons(ir, nullptr); }, [&]() { return xa_be_x64_ddb_apply_tramps(ir, tm, nullptr, nullptr); });
    const auto ir1 = al_head(tr);
    if (!(al_truthy(al_tail(tr)) ||
      al_truthy([&]() -> AlVal {
        if (al_truthy(bs_p)) {
          return xa_be_x64_ddb_unreferenced_bs_p(
            al_nth(int64_t{2}, idx),
            al_nth(int64_t{0}, idx),
            al_nth(int64_t{4}, idx),
            lo,
            hi
          );
        } else {
          return xa_be_x64_ddb_unreferenced_p(al_nth(int64_t{2}, idx), al_nth(int64_t{0}, idx));
        }
      }()))) {
      return ir1;
    } else {
      const auto sp = xa_be_x64_lv_split(
        ir1,
        nullptr,
        nullptr,
        int64_t{0},
        nullptr,
        nullptr,
        nullptr,
        nullptr,
        nullptr,
        {}
      );
      const auto blks_raw = al_nth(int64_t{0}, sp);
      const auto l2b = al_nth(int64_t{1}, sp);
      if (al_is_null(blks_raw)) {
        return ir1;
      } else {
        const auto blks = xa_air_list_to_vec(blks_raw);
        const auto nb = al_len(blks);
        const auto reach = xa_be_x64_ddb_seed(blks, int64_t{0}, nb, al_nth(int64_t{1}, idx), l2b, nullptr, {});
        if (al_len(reach) == nb) {
          return ir1;
        } else {
          return xa_be_x64_ddb_emit(blks, int64_t{0}, nb, reach, nullptr);
        }
      }
    }
  }
}

/// Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches.
[[nodiscard]] AlVal xa_be_x64_post_lv_br_clean(auto ir, auto ref0, auto cold_first, [[maybe_unused]] auto counted_p) {
  const auto keep_lbl = al_if((al_is_pair(cold_first) && (al_head(cold_first) == int64_t{0})), [&]() { return al_nth(int64_t{1}, cold_first); }, [&]() { return nullptr; });
  const auto bc1 = xa_be_x64_br_clean(ir);
  const auto ir1 = al_head(bc1);
  const auto cands = al_if(al_truthy(al_tail(bc1)), [&]() { return xa_be_x64_stub_candidates(ir1, nullptr, keep_lbl, nullptr); }, [&]() { return nullptr; });
  const auto ir2 = [&]() -> AlVal {
    if (al_is_null(cands)) {
      return ir1;
    } else {
      const auto sc = xa_be_x64_stub_scan(ir1, nullptr, AlMap{}, AlMap{}, ref0);
      const auto col = xa_be_x64_stub_collect(
        cands,
        al_nth(int64_t{0}, sc),
        al_nth(int64_t{1}, sc),
        al_nth(int64_t{2}, sc),
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{}
      );
      if (al_len(al_nth(int64_t{0}, col)) == int64_t{0}) {
        return ir1;
      } else {
        return al_head(xa_be_x64_br_clean(
          xa_be_x64_stub_rewrite(
            ir1,
            al_nth(int64_t{0}, col),
            al_nth(int64_t{1}, col),
            al_nth(int64_t{2}, col),
            nullptr
          )
        ));
      }
    }
  }();
  return xa_be_x64_drop_dead_blks(
    ir2,
    al_if(al_is_null(keep_lbl), [&]() { return ref0; }, [&]() { return al_put(al_if(al_is_null(ref0), [&]() { return AlMap{}; }, [&]() { return ref0; }), keep_lbl, true); })
  );
}

/// Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis.
[[nodiscard]] AlVal xa_be_x64_dss_mark_span(auto off, auto n, auto used_m) {
  if (n <= int64_t{0}) {
    return used_m;
  } else {
    return xa_be_x64_dss_mark_span(
      al_fx_add(off, int64_t{8}),
      al_fx_sub(n, int64_t{8}),
      al_if(al_has(used_m, off), [&]() { return used_m; }, [&]() { return al_put(used_m, off, true); })
    );
  }
}

/// Mark the `[rbp - 8q]` save slot of one no-heap-regs header field `q` (`2..6`, `0` = none) in `used-m`.
// local
[[nodiscard]] AlVal xa_be_x64_dss_nhr_q(auto q, auto used_m) {
  if ((q >= int64_t{2}) && (q <= int64_t{6})) {
    return al_put(used_m, al_fx_sub(int64_t{0}, al_shl(q, int64_t{3})), true);
  } else {
    return used_m;
  }
}

/// Mark the `r12`/`r13` save slots a `push-i` no-heap-regs header `0x5A5A5A00 | (q12 << 4) | q13` declares: on an error
/// trap rt_restore_heap_regs reloads `r12`/`r13` from them, so their saves stay live after the epilogue reload is folded.
// local
[[nodiscard]] AlVal xa_be_x64_dss_nhr_mark(auto h, auto used_m) {
  if (al_is_int(h) && ((h & int64_t{-256}) == int64_t{1515870720})) {
    return xa_be_x64_dss_nhr_q(
      (h & int64_t{15}),
      xa_be_x64_dss_nhr_q((al_shr(h, int64_t{4}) & int64_t{15}), used_m)
    );
  } else {
    return used_m;
  }
}

/// Scan IR for all read/address-taken `[rbp + off]` slots (including the no-heap-regs header save slots, see
/// xa-be-x64-dss-nhr-mark); returns `'bail` if any negative-rbp address escapes or is unaligned.
[[nodiscard]] AlVal xa_be_x64_dss_scan(auto xs, auto used_m) {
  if (al_is_null(xs)) {
    return used_m;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{20}:
        {
          return xa_be_x64_dss_scan(al_tail(xs), xa_be_x64_dss_nhr_mark(al_nth(int64_t{1}, ins), used_m));
        }
        case int64_t{2}:
        case int64_t{38}:
        case int64_t{135}:
        case int64_t{143}:
        case int64_t{245}:
        {
          if (al_nth(int64_t{2}, ins) == int64_t{5}) {
            const auto off = al_nth(int64_t{3}, ins);
            if (off < int64_t{0}) {
              if (!((off & int64_t{7}) == int64_t{0})) {
                return al_sym("bail");
              } else {
                return xa_be_x64_dss_scan(
                  al_tail(xs),
                  al_if(al_has(used_m, off), [&]() { return used_m; }, [&]() { return al_put(used_m, off, true); })
                );
              }
            } else {
              return xa_be_x64_dss_scan(al_tail(xs), used_m);
            }
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{95}:
        case int64_t{114}:
        {
          if ((al_nth(int64_t{2}, ins) == int64_t{5}) && (al_nth(int64_t{3}, ins) < int64_t{0})) {
            if (!((al_nth(int64_t{3}, ins) & int64_t{7}) == int64_t{0})) {
              return al_sym("bail");
            } else {
              return xa_be_x64_dss_scan(al_tail(xs), al_put(used_m, al_nth(int64_t{3}, ins), true));
            }
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{81}:
        case int64_t{97}:
        case int64_t{111}:
        case int64_t{126}:
        case int64_t{134}:
        case int64_t{171}:
        {
          if ((al_nth(int64_t{2}, ins) == int64_t{5}) && (al_nth(int64_t{3}, ins) < int64_t{0})) {
            if (!((al_nth(int64_t{3}, ins) & int64_t{7}) == int64_t{0})) {
              return al_sym("bail");
            } else {
              return xa_be_x64_dss_scan(
                al_tail(xs),
                xa_be_x64_dss_mark_span(al_nth(int64_t{3}, ins), int64_t{16}, used_m)
              );
            }
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{106}:
        case int64_t{121}:
        case int64_t{127}:
        {
          if ((al_nth(int64_t{2}, ins) == int64_t{5}) && (al_nth(int64_t{3}, ins) < int64_t{0})) {
            if (!((al_nth(int64_t{3}, ins) & int64_t{7}) == int64_t{0})) {
              return al_sym("bail");
            } else {
              return xa_be_x64_dss_scan(
                al_tail(xs),
                xa_be_x64_dss_mark_span(al_nth(int64_t{3}, ins), int64_t{32}, used_m)
              );
            }
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{98}:
        case int64_t{151}:
        {
          if ((al_nth(int64_t{1}, ins) == int64_t{5}) && (al_nth(int64_t{2}, ins) < int64_t{0})) {
            if (!((al_nth(int64_t{2}, ins) & int64_t{7}) == int64_t{0})) {
              return al_sym("bail");
            } else {
              return xa_be_x64_dss_scan(
                al_tail(xs),
                xa_be_x64_dss_mark_span(al_nth(int64_t{2}, ins), int64_t{16}, used_m)
              );
            }
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{107}:
        case int64_t{122}:
        case int64_t{128}:
        {
          if ((al_nth(int64_t{1}, ins) == int64_t{5}) && (al_nth(int64_t{2}, ins) < int64_t{0})) {
            if (!((al_nth(int64_t{2}, ins) & int64_t{7}) == int64_t{0})) {
              return al_sym("bail");
            } else {
              return xa_be_x64_dss_scan(
                al_tail(xs),
                xa_be_x64_dss_mark_span(al_nth(int64_t{2}, ins), int64_t{32}, used_m)
              );
            }
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{39}:
        case int64_t{136}:
        case int64_t{144}:
        case int64_t{96}:
        case int64_t{115}:
        {
          if ((al_nth(int64_t{1}, ins) == int64_t{5}) && (al_nth(int64_t{2}, ins) < int64_t{0})) {
            if (!((al_nth(int64_t{2}, ins) & int64_t{7}) == int64_t{0})) {
              return al_sym("bail");
            } else {
              return xa_be_x64_dss_scan(al_tail(xs), al_put(used_m, al_nth(int64_t{2}, ins), true));
            }
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{14}:
        case int64_t{148}:
        {
          if ((al_nth(int64_t{2}, ins) == int64_t{5}) &&
            (al_if((op == int64_t{14}), [&]() { return al_nth(int64_t{3}, ins); }, [&]() { return al_nth(int64_t{5}, ins); }) < int64_t{0})) {
            return al_sym("bail");
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{40}:
        case int64_t{42}:
        case int64_t{44}:
        case int64_t{187}:
        case int64_t{196}:
        case int64_t{197}:
        case int64_t{120}:
        case int64_t{246}:
        case int64_t{247}:
        {
          if (al_nth(int64_t{2}, ins) == int64_t{5}) {
            return al_sym("bail");
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{41}:
        case int64_t{43}:
        case int64_t{45}:
        case int64_t{188}:
        case int64_t{190}:
        case int64_t{248}:
        case int64_t{72}:
        case int64_t{73}:
        case int64_t{74}:
        {
          if (al_nth(int64_t{1}, ins) == int64_t{5}) {
            return al_sym("bail");
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{210}:
        {
          if ((al_nth(int64_t{2}, ins) == int64_t{5}) || (al_nth(int64_t{3}, ins) == int64_t{5})) {
            return al_sym("bail");
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        case int64_t{211}:
        {
          if ((al_nth(int64_t{1}, ins) == int64_t{5}) || (al_nth(int64_t{2}, ins) == int64_t{5})) {
            return al_sym("bail");
          } else {
            return xa_be_x64_dss_scan(al_tail(xs), used_m);
          }
        }
        default: break;
      }
    }
    return xa_be_x64_dss_scan(al_tail(xs), used_m);
  }
}

/// Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read.
[[nodiscard]] AlVal xa_be_x64_dss_filter(auto xs, auto gc_floor, auto safe_slot_min, auto used_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (((op == int64_t{3}) || (op == int64_t{142})) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      al_truthy([&]() -> AlVal {
        const auto off = al_nth(int64_t{2}, ins);
        return ((off < gc_floor) && (off >= safe_slot_min) && (!(al_has(used_m, off))));
      }())) {
      return xa_be_x64_dss_filter(al_tail(xs), gc_floor, safe_slot_min, used_m, acc);
    } else {
      return xa_be_x64_dss_filter(al_tail(xs), gc_floor, safe_slot_min, used_m, al_cons(ins, acc));
    }
  }
}

/// Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads.
[[nodiscard]] AlVal xa_be_x64_dead_slot_stores(auto ir, auto fr, auto safe_slot_min, auto has_fp_get_p) {
  const auto gc_floor = al_if(al_truthy(xa_be_x64_fr_counted_p(fr)), [&]() { return al_fx_sub(int64_t{-8}, al_fx_mul(int64_t{8}, xa_be_x64_fr_n_tot(fr))); }, [&]() { return int64_t{-8}; });
  if (al_truthy(has_fp_get_p) ||
    al_truthy(xa_be_x64_fr_frameless_p(fr)) ||
    (safe_slot_min >= gc_floor) ||
    (al_fx_sub(int64_t{0}, xa_be_x64_fr_tot_bytes(fr)) >= gc_floor)) {
    return ir;
  } else {
    const auto used_m = xa_be_x64_dss_scan(ir, AlMap{});
    if (al_eq(used_m, al_sym("bail")) ||
      (!(al_truthy(xa_be_x64_dss_any_dead_p(ir, gc_floor, safe_slot_min, used_m))))) {
      return ir;
    } else {
      return xa_be_x64_dss_filter(ir, gc_floor, safe_slot_min, used_m, nullptr);
    }
  }
}

/// True when some store of `xs` is one `xa-be-x64-dss-filter` drops (so a function without any keeps its list).
[[nodiscard]] AlVal xa_be_x64_dss_any_dead_p(auto xs, auto gc_floor, auto safe_slot_min, auto used_m) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    return al_and(
      ((op == int64_t{3}) || (op == int64_t{142})),
      [&]() -> AlVal {
        return al_and(
          (al_nth(int64_t{1}, ins) == int64_t{5}),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto off = al_nth(int64_t{2}, ins);
              return ((off < gc_floor) && (off >= safe_slot_min) && (!(al_has(used_m, off))));
            }();
          }
        );
      }
    );
  }())) {
    return true;
  } else {
    return xa_be_x64_dss_any_dead_p(al_tail(xs), gc_floor, safe_slot_min, used_m);
  }
}

/// Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`.
[[nodiscard]] AlVal xa_be_x64_lcse_kill(auto lm, auto r, auto acc) {
  if (al_is_null(lm)) {
    return acc;
  } else if ((al_head(al_head(lm)) == r) || (al_head(al_tail(al_head(lm))) == r)) {
    return xa_be_x64_lcse_kill(al_tail(lm), r, acc);
  } else {
    return xa_be_x64_lcse_kill(al_tail(lm), r, al_cons(al_head(lm), acc));
  }
}

/// One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
/// lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
/// drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
[[nodiscard]] AlVal xa_be_x64_ll_prescan(auto xs, auto n, auto a16, auto jm) {
  if (al_is_null(xs)) {
    return al_list(a16, (n <= int64_t{0}), jm);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{7}) {
      return xa_be_x64_ll_prescan(al_tail(xs), n, a16, al_put(jm, al_nth(int64_t{1}, ins), true));
    } else if ((op == int64_t{51}) || (op == int64_t{191})) {
      return xa_be_x64_ll_prescan(al_tail(xs), n, true, jm);
    } else if ((op == int64_t{14}) &&
      (!(al_nth(int64_t{1}, ins) == al_nth(int64_t{2}, ins))) &&
      (!(al_nth(int64_t{2}, ins) == int64_t{4})) &&
      (!(al_nth(int64_t{2}, ins) == int64_t{5}))) {
      return xa_be_x64_ll_prescan(al_tail(xs), al_fx_sub(n, int64_t{1}), a16, jm);
    } else {
      return xa_be_x64_ll_prescan(al_tail(xs), n, a16, jm);
    }
  }
}

/// Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
/// exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
/// fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
/// transfers, calls and any instruction whose GPR writes are not known exactly.
[[nodiscard]] AlVal xa_be_x64_lea_cse(auto xs, auto ref, auto lm, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto r1 = al_tail(xs);
    if ((op == int64_t{1}) || (op == int64_t{2}) || (op == int64_t{4})) {
      return xa_be_x64_lea_cse(
        r1,
        ref,
        al_if(al_is_null(lm), [&]() { return lm; }, [&]() { return xa_be_x64_lcse_kill(lm, al_nth(int64_t{1}, ins), nullptr); }),
        al_cons(ins, acc)
      );
    } else if (op == int64_t{3}) {
      return xa_be_x64_lea_cse(r1, ref, lm, al_cons(ins, acc));
    } else if (op == int64_t{0}) {
      return xa_be_x64_lea_cse(
        r1,
        ref,
        [&]() -> AlVal {
          if (al_has(ref, al_nth(int64_t{1}, ins)) ||
            (!(al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, ins)))))) {
            return nullptr;
          } else {
            return lm;
          }
        }(),
        al_cons(ins, acc)
      );
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{5}:
          case int64_t{6}:
          case int64_t{10}:
          case int64_t{13}:
          case int64_t{22}:
          case int64_t{28}:
          case int64_t{51}:
          case int64_t{191}:
          case int64_t{91}:
          {
            return true;
          }
          default: break;
        }
      }
      return nullptr;
    }())) {
      return xa_be_x64_lea_cse(r1, ref, lm, al_cons(ins, acc));
    } else if (op == int64_t{14}) {
      const auto d = al_nth(int64_t{1}, ins);
      const auto b = al_nth(int64_t{2}, ins);
      const auto disp = al_nth(int64_t{3}, ins);
      if ((!(d == b)) &&
        (!(b == int64_t{4})) &&
        (!(b == int64_t{5})) &&
        al_truthy([&]() -> AlVal {
          const auto h = xa_be_x64_peep_al_get(d, lm);
          return (al_is_pair(h) && (al_head(h) == b) && al_equal(al_tail(h), disp));
        }())) {
        return xa_be_x64_lea_cse(r1, ref, lm, acc);
      } else if ((d == b) ||
        (b == int64_t{4}) ||
        (b == int64_t{5}) ||
        (d == int64_t{4}) ||
        (d == int64_t{5})) {
        return xa_be_x64_lea_cse(r1, ref, xa_be_x64_lcse_kill(lm, d, nullptr), al_cons(ins, acc));
      } else {
        return xa_be_x64_lea_cse(
          r1,
          ref,
          al_cons(al_cons(d, al_cons(b, disp)), xa_be_x64_lcse_kill(lm, d, nullptr)),
          al_cons(ins, acc)
        );
      }
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{39}:
          case int64_t{41}:
          case int64_t{43}:
          case int64_t{45}:
          case int64_t{188}:
          case int64_t{190}:
          case int64_t{248}:
          case int64_t{71}:
          case int64_t{96}:
          case int64_t{98}:
          case int64_t{107}:
          case int64_t{115}:
          case int64_t{122}:
          case int64_t{128}:
          case int64_t{136}:
          case int64_t{142}:
          case int64_t{144}:
          case int64_t{150}:
          case int64_t{151}:
          {
            return true;
          }
          default: break;
        }
      }
      return nullptr;
    }())) {
      return xa_be_x64_lea_cse(r1, ref, lm, al_cons(ins, acc));
    } else if (al_truthy(xa_be_x64_peep_single_gpr_def_p(op)) || (op == int64_t{163})) {
      return xa_be_x64_lea_cse(
        r1,
        ref,
        al_if(al_is_null(lm), [&]() { return lm; }, [&]() { return xa_be_x64_lcse_kill(lm, al_nth(int64_t{1}, ins), nullptr); }),
        al_cons(ins, acc)
      );
    } else if ((op == int64_t{76}) || (op == int64_t{140}) || (op == int64_t{145})) {
      return xa_be_x64_lea_cse(
        r1,
        ref,
        al_if(al_is_null(lm), [&]() { return lm; }, [&]() { return xa_be_x64_lcse_kill(lm, al_nth(int64_t{2}, ins), nullptr); }),
        al_cons(ins, acc)
      );
    } else if (al_truthy([&]() -> AlVal {
      const auto xar_case_k = op;
      if (al_is_int(xar_case_k)) {
        switch (al_int(xar_case_k)) {
          case int64_t{79}:
          case int64_t{81}:
          case int64_t{82}:
          case int64_t{83}:
          case int64_t{85}:
          case int64_t{86}:
          case int64_t{87}:
          case int64_t{88}:
          case int64_t{89}:
          case int64_t{90}:
          case int64_t{92}:
          case int64_t{94}:
          case int64_t{95}:
          case int64_t{97}:
          case int64_t{99}:
          case int64_t{100}:
          case int64_t{101}:
          case int64_t{102}:
          case int64_t{105}:
          case int64_t{106}:
          case int64_t{108}:
          case int64_t{109}:
          case int64_t{110}:
          case int64_t{111}:
          case int64_t{112}:
          case int64_t{113}:
          case int64_t{114}:
          case int64_t{116}:
          case int64_t{117}:
          case int64_t{118}:
          case int64_t{119}:
          case int64_t{121}:
          case int64_t{123}:
          case int64_t{124}:
          case int64_t{125}:
          case int64_t{126}:
          case int64_t{127}:
          case int64_t{129}:
          case int64_t{130}:
          case int64_t{131}:
          case int64_t{133}:
          case int64_t{134}:
          case int64_t{152}:
          case int64_t{153}:
          case int64_t{154}:
          case int64_t{155}:
          case int64_t{156}:
          case int64_t{157}:
          case int64_t{158}:
          case int64_t{159}:
          case int64_t{160}:
          case int64_t{161}:
          case int64_t{162}:
          case int64_t{164}:
          case int64_t{165}:
          case int64_t{166}:
          case int64_t{167}:
          case int64_t{168}:
          case int64_t{169}:
          case int64_t{170}:
          case int64_t{171}:
          case int64_t{172}:
          case int64_t{173}:
          case int64_t{174}:
          case int64_t{175}:
          case int64_t{176}:
          case int64_t{179}:
          case int64_t{180}:
          case int64_t{181}:
          case int64_t{184}:
          case int64_t{185}:
          case int64_t{192}:
          case int64_t{193}:
          case int64_t{194}:
          case int64_t{195}:
          case int64_t{196}:
          case int64_t{197}:
          case int64_t{198}:
          case int64_t{199}:
          case int64_t{200}:
          case int64_t{201}:
          case int64_t{202}:
          case int64_t{203}:
          case int64_t{204}:
          case int64_t{205}:
          case int64_t{206}:
          case int64_t{208}:
          case int64_t{209}:
          case int64_t{210}:
          case int64_t{211}:
          case int64_t{212}:
          case int64_t{213}:
          case int64_t{214}:
          case int64_t{215}:
          case int64_t{216}:
          case int64_t{217}:
          case int64_t{218}:
          case int64_t{219}:
          case int64_t{220}:
          case int64_t{221}:
          case int64_t{222}:
          case int64_t{223}:
          case int64_t{224}:
          case int64_t{225}:
          case int64_t{226}:
          {
            return true;
          }
          default: break;
        }
      }
      return nullptr;
    }())) {
      return xa_be_x64_lea_cse(r1, ref, lm, al_cons(ins, acc));
    } else {
      return xa_be_x64_lea_cse(r1, ref, nullptr, al_cons(ins, acc));
    }
  }
}

/// True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity).
[[nodiscard]] AlVal xa_be_x64_invertible_cc_p(auto cc) {
  return (al_is_str(cc) &&
    (al_equal(cc, "e") ||
      al_equal(cc, "ne") ||
      al_equal(cc, "l") ||
      al_equal(cc, "ge") ||
      al_equal(cc, "le") ||
      al_equal(cc, "g") ||
      al_equal(cc, "b") ||
      al_equal(cc, "ae") ||
      al_equal(cc, "be") ||
      al_equal(cc, "a") ||
      al_equal(cc, "o") ||
      al_equal(cc, "no") ||
      al_equal(cc, "s") ||
      al_equal(cc, "ns")));
}

/// True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
/// branch, call, return, pause, syscall, data or alignment directive.
[[nodiscard]] AlVal xa_be_x64_rot_plain_op_p(auto op) {
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      case int64_t{5}:
      case int64_t{6}:
      case int64_t{7}:
      case int64_t{8}:
      case int64_t{9}:
      case int64_t{21}:
      case int64_t{46}:
      case int64_t{47}:
      case int64_t{48}:
      case int64_t{49}:
      case int64_t{50}:
      case int64_t{51}:
      case int64_t{191}:
      case int64_t{53}:
      case int64_t{59}:
      case int64_t{60}:
      case int64_t{75}:
      case int64_t{186}:
      {
        return nullptr;
      }
      default: break;
    }
  }
  return true;
}

/// Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
/// invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
/// `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
[[nodiscard]] AlVal xa_be_x64_rot_hdr(auto xs, auto k, auto acc) {
  if (al_is_null(xs) || (k > int64_t{12})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{5}) &&
      (k > int64_t{0}) &&
      al_truthy(xa_be_x64_invertible_cc_p(al_nth(int64_t{1}, ins))) &&
      al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{2}, ins))) &&
      al_is_pair(al_tail(xs)) &&
      (al_head(al_head(al_tail(xs))) == int64_t{0}) &&
      al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, al_head(al_tail(xs))))) &&
      (!(al_equal(al_nth(int64_t{1}, al_head(al_tail(xs))), al_nth(int64_t{2}, ins))))) {
      return al_list(
        acc,
        al_nth(int64_t{1}, ins),
        al_nth(int64_t{2}, ins),
        al_nth(int64_t{1}, al_head(al_tail(xs))),
        al_tail(al_tail(xs))
      );
    } else if (al_truthy(xa_be_x64_rot_plain_op_p(op))) {
      return xa_be_x64_rot_hdr(al_tail(xs), al_fx_add(k, int64_t{1}), al_cons(ins, acc));
    } else {
      return nullptr;
    }
  }
}

/// Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
/// calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
[[nodiscard]] AlVal xa_be_x64_rot_last_back(auto xs, auto h, auto cold_first, auto i, auto calls, auto best) {
  if (al_is_null(xs) ||
    (al_is_pair(cold_first) &&
      al_eq(al_head(al_head(xs)), al_head(cold_first)) &&
      al_equal(al_head(xs), cold_first))) {
    return best;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{7}) && al_equal(al_nth(int64_t{1}, ins), h)) {
      return xa_be_x64_rot_last_back(
        al_tail(xs),
        h,
        cold_first,
        al_fx_add(i, int64_t{1}),
        calls,
        al_list(i, calls)
      );
    } else if ((op == int64_t{9}) || (op == int64_t{59})) {
      return xa_be_x64_rot_last_back(
        al_tail(xs),
        h,
        cold_first,
        al_fx_add(i, int64_t{1}),
        al_fx_add(calls, int64_t{1}),
        best
      );
    } else {
      return xa_be_x64_rot_last_back(
        al_tail(xs),
        h,
        cold_first,
        al_fx_add(i, int64_t{1}),
        calls,
        best
      );
    }
  }
}

/// Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`.
[[nodiscard]] AlVal xa_be_x64_rot_split(auto xs, auto n, auto acc) {
  if ((n <= int64_t{0}) || al_is_null(xs)) {
    return al_cons(acc, xs);
  } else {
    return xa_be_x64_rot_split(al_tail(xs), al_fx_sub(n, int64_t{1}), al_cons(al_head(xs), acc));
  }
}

/// True when the last emitted instruction `(car acc)` can fall through into what follows it.
[[nodiscard]] AlVal xa_be_x64_rot_falls_p(auto acc) {
  if (al_is_null(acc)) {
    return true;
  } else {
    const auto op = al_head(al_head(acc));
    return (!((op == int64_t{7}) || (op == int64_t{8}) || (op == int64_t{21}) || (op == int64_t{60})));
  }
}

/// Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
/// `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
/// jump back.
[[nodiscard]] AlVal xa_be_x64_rot_latches(auto rev, auto h, auto rtest, auto inv_cc, auto b1, auto e_lbl, auto acc) {
  if (al_is_null(rev)) {
    return acc;
  } else if ((al_head(al_head(rev)) == int64_t{7}) && al_equal(al_nth(int64_t{1}, al_head(rev)), h)) {
    return xa_be_x64_rot_latches(
      al_tail(rev),
      h,
      rtest,
      inv_cc,
      b1,
      e_lbl,
      xa_rev_prepend(
        rtest,
        al_cons(al_list(int64_t{5}, inv_cc, b1), al_cons(al_list(int64_t{7}, e_lbl), acc))
      )
    );
  } else {
    return xa_be_x64_rot_latches(
      al_tail(rev),
      h,
      rtest,
      inv_cc,
      b1,
      e_lbl,
      al_cons(al_head(rev), acc)
    );
  }
}

/// Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
///   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
/// Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
/// fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
/// now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
/// their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
/// edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
/// region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
[[nodiscard]] AlVal xa_be_x64_rotate_loops(auto xs, auto ref, auto cold_first, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(al_reverse(acc), ref);
  } else if ((al_head(al_head(xs)) == int64_t{51}) &&
    al_is_pair(al_tail(xs)) &&
    (al_head(al_head(al_tail(xs))) == int64_t{0}) &&
    al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, al_head(al_tail(xs)))))) {
    const auto h = al_nth(int64_t{1}, al_head(al_tail(xs)));
    const auto hdr = xa_be_x64_rot_hdr(al_tail(al_tail(xs)), int64_t{0}, nullptr);
    const auto scan_from = al_if(al_is_null(hdr), [&]() { return al_tail(al_tail(xs)); }, [&]() { return al_nth(int64_t{4}, hdr); });
    const auto lb = xa_be_x64_rot_last_back(scan_from, h, cold_first, int64_t{0}, int64_t{0}, nullptr);
    if ((!al_is_null(lb)) && (al_nth(int64_t{1}, lb) > int64_t{0})) {
      return xa_be_x64_rotate_loops(al_tail(xs), ref, cold_first, acc);
    } else if (al_is_null(hdr) || al_is_null(lb)) {
      return xa_be_x64_rotate_loops(al_tail(xs), ref, cold_first, al_cons(al_head(xs), acc));
    } else {
      const auto cc = al_nth(int64_t{1}, hdr);
      const auto e_lbl = al_nth(int64_t{2}, hdr);
      const auto b1 = al_nth(int64_t{3}, hdr);
      const auto sp = xa_be_x64_rot_split(al_nth(int64_t{4}, hdr), al_nth(int64_t{0}, lb), nullptr);
      const auto tail = al_tail(al_tail(sp));
      const auto acc1 = al_if(al_truthy(xa_be_x64_rot_falls_p(acc)), [&]() { return al_cons(al_list(int64_t{7}, h), acc); }, [&]() { return acc; });
      const auto acc2 = al_cons(al_list(int64_t{0}, b1), al_cons(al_list(int64_t{51}), acc1));
      const auto inv = xa_be_x64_invert_cc(cc);
      const auto body = al_if(al_truthy(xa_be_x64_list_longer_p(al_nth(int64_t{0}, hdr), int64_t{6})), [&]() { return al_reverse(al_head(sp)); }, [&]() { return xa_be_x64_rot_latches(al_head(sp), h, al_nth(int64_t{0}, hdr), inv, b1, e_lbl, nullptr); });
      const auto moved = al_cons(al_list(int64_t{0}, h), xa_rev_prepend(
        al_nth(int64_t{0}, hdr),
        al_cons(al_list(int64_t{5}, inv, b1), al_cons(al_list(int64_t{7}, e_lbl), tail))
      ));
      return xa_be_x64_rotate_loops(
        xa_append_fast(body, moved),
        al_put(ref, b1, true),
        cold_first,
        acc2
      );
    }
  } else {
    return xa_be_x64_rotate_loops(al_tail(xs), ref, cold_first, al_cons(al_head(xs), acc));
  }
}

/// True when list `xs` has more than `n` elements (stops after n + 1).
[[nodiscard]] AlVal xa_be_x64_list_longer_p(auto xs, auto n) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (n <= int64_t{0}) {
    return true;
  } else {
    return xa_be_x64_list_longer_p(al_tail(xs), al_fx_sub(n, int64_t{1}));
  }
}

/// True when inverted loop body starting at `xs` reaches back-edge `(7 h)` within `k` ops without calls or indirect jumps.
// local
[[nodiscard]] AlVal xa_be_x64_tight_b1_p(auto xs, auto h, auto k) {
  if (al_is_null(xs) || (k <= int64_t{0})) {
    return nullptr;
  } else if ((al_head(al_head(xs)) == int64_t{7}) && al_equal(al_nth(int64_t{1}, al_head(xs)), h)) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto op = al_head(al_head(xs));
    return ((op == int64_t{9}) || (op == int64_t{59}) || (op == int64_t{60}));
  }())) {
    return nullptr;
  } else {
    return xa_be_x64_tight_b1_p(al_tail(xs), h, al_fx_sub(k, int64_t{1}));
  }
}

/// Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
/// into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication), aligning tight `B1` bodies to 16 bytes.
[[nodiscard]] AlVal xa_be_x64_dup_back_edges(auto xs, auto hdrs, auto seen, auto cold_first, auto in_cold, auto acc, auto ref) {
  if (al_is_null(xs)) {
    return al_cons(al_reverse(acc), ref);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto cold1 = al_or(
      in_cold,
      [&]() -> AlVal {
        return (al_is_pair(cold_first) &&
          al_eq(al_head(ins), al_head(cold_first)) &&
          al_equal(ins, cold_first));
      }
    );
    if (al_truthy(cold1)) {
      return al_cons(xa_rev_prepend(acc, xs), ref);
    } else if ((op == int64_t{0}) && al_has(hdrs, al_nth(int64_t{1}, ins))) {
      const auto lbl = al_nth(int64_t{1}, ins);
      const auto b1 = al_nth(int64_t{3}, al_get(hdrs, lbl));
      const auto s0 = al_put(seen, lbl, true);
      const auto s1 = al_if((al_has(s0, al_sym("no-align")) || al_eq(al_get(s0, b1), true)), [&]() { return s0; }, [&]() { return al_put(s0, b1, al_cons(al_sym("b1"), lbl)); });
      return xa_be_x64_dup_back_edges(
        al_tail(xs),
        hdrs,
        s1,
        cold_first,
        cold1,
        al_cons(ins, acc),
        ref
      );
    } else if ((op == int64_t{0}) &&
      al_is_pair(al_get(seen, al_nth(int64_t{1}, ins))) &&
      al_eq(al_head(al_get(seen, al_nth(int64_t{1}, ins))), al_sym("b1")) &&
      (!(al_is_pair(acc) &&
        ((al_head(al_head(acc)) == int64_t{51}) || (al_head(al_head(acc)) == int64_t{191})))) &&
      al_truthy(xa_be_x64_tight_b1_p(
        al_tail(xs),
        al_tail(al_get(seen, al_nth(int64_t{1}, ins))),
        int64_t{64}
      ))) {
      return xa_be_x64_dup_back_edges(
        al_tail(xs),
        hdrs,
        seen,
        cold_first,
        cold1,
        al_cons(ins, al_cons(sexp(int64_t{51}), acc)),
        ref
      );
    } else if ((op == int64_t{7}) &&
      (!al_truthy(cold1)) &&
      al_eq(al_get(seen, al_nth(int64_t{1}, ins)), true)) {
      const auto h = al_get(hdrs, al_nth(int64_t{1}, ins));
      const auto b1 = al_nth(int64_t{3}, h);
      const auto acc1 = al_cons(al_list(int64_t{7}, al_nth(int64_t{2}, h)), al_cons(al_list(int64_t{5}, xa_be_x64_invert_cc(al_nth(int64_t{1}, h)), b1), xa_append_fast(al_nth(int64_t{0}, h), acc)));
      return xa_be_x64_dup_back_edges(
        al_tail(xs),
        hdrs,
        seen,
        cold_first,
        cold1,
        acc1,
        al_put(ref, b1, true)
      );
    } else {
      return xa_be_x64_dup_back_edges(
        al_tail(xs),
        hdrs,
        seen,
        cold_first,
        cold1,
        al_cons(ins, acc),
        ref
      );
    }
  }
}

/// One walk collecting both halves of the layout pass's label survey: `label -> (list rev-code cc E B1)` for unaligned
/// loop-header candidates (a local label some `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line
/// test, one invertible `jcc E`, then the body label B1) and `label -> code` for every local label whose block is a
/// small return block (a local label followed by at most 4 straight-line instructions and `ret`, the `ret`
/// included). Headers stop at `cold-first` (rotation never moves cold code); return
/// blocks span the whole list and are collected for all local labels, not only the jmp-targeted ones, because header
/// duplication grows the jump-target set with the header exits and must not pay a second traversal to see them.
/// Back-edge duplication only rewrites `jmp H` edges, which `xa-be-x64-ret-body` already refuses, so no return block
/// it collected here changes and none appears. Returns `(hdrs . rets)`.
// local
[[nodiscard]] AlVal xa_be_x64_hdr_ret_scan(auto xs, auto cold_first, int64_t prev_op, auto in_cold, auto jm, auto hdrs, auto rets) {
  if (al_is_null(xs)) {
    return al_cons(hdrs, rets);
  } else {
    const auto ins = al_head(xs);
    const auto cold1 = al_or(
      in_cold,
      [&]() -> AlVal {
        return (al_is_pair(cold_first) &&
          al_eq(al_head(ins), al_head(cold_first)) &&
          al_equal(ins, cold_first));
      }
    );
    if ((al_head(ins) == int64_t{0}) &&
      al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(int64_t{1}, ins)))) {
      const auto lbl = al_nth(int64_t{1}, ins);
      const auto tgt_p = al_has(jm, lbl);
      const auto hdr = al_if((al_truthy(cold1) || (prev_op == int64_t{51}) || (!al_truthy(tgt_p))), [&]() { return nullptr; }, [&]() { return xa_be_x64_rot_hdr(al_tail(xs), int64_t{0}, nullptr); });
      const auto body = xa_be_x64_ret_body(al_tail(xs), int64_t{0}, nullptr);
      return xa_be_x64_hdr_ret_scan(
        al_tail(xs),
        cold_first,
        int64_t{0},
        cold1,
        jm,
        [&]() -> AlVal {
          if ((!al_is_null(hdr)) &&
            (!(al_truthy(xa_be_x64_list_longer_p(al_nth(int64_t{0}, hdr), int64_t{6}))))) {
            return al_put(hdrs, lbl, al_list(
              al_nth(int64_t{0}, hdr),
              al_nth(int64_t{1}, hdr),
              al_nth(int64_t{2}, hdr),
              al_nth(int64_t{3}, hdr)
            ));
          } else {
            return hdrs;
          }
        }(),
        al_if(al_is_null(body), [&]() { return rets; }, [&]() { return al_put(rets, lbl, body); })
      );
    } else {
      return xa_be_x64_hdr_ret_scan(al_tail(xs), cold_first, al_head(ins), cold1, jm, hdrs, rets);
    }
  }
}

/// Keep only the surveyed return blocks whose label some `jmp` targets (per `jm`): the set xa-be-x64-dup-ret-jumps
/// may copy, so no edge is lost by duplicating a block that only ends a function path.
// local
[[nodiscard]] AlVal xa_be_x64_rets_for_tgts(auto ks, auto rets, auto jm, auto m) {
  if (al_is_null(ks)) {
    return m;
  } else {
    const auto k = al_head(ks);
    return xa_be_x64_rets_for_tgts(
      al_tail(ks),
      rets,
      jm,
      al_if(al_has(jm, k), [&]() { return al_put(m, k, al_get(rets, k)); }, [&]() { return m; })
    );
  }
}

/// Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil.
[[nodiscard]] AlVal xa_be_x64_ret_body(auto xs, auto k, auto acc) {
  if (al_is_null(xs) || (k > int64_t{4})) {
    return nullptr;
  } else if (al_head(al_head(xs)) == int64_t{21}) {
    return al_reverse(al_cons(al_head(xs), acc));
  } else if (al_truthy(xa_be_x64_rot_plain_op_p(al_head(al_head(xs))))) {
    return xa_be_x64_ret_body(al_tail(xs), al_fx_add(k, int64_t{1}), al_cons(al_head(xs), acc));
  } else {
    return nullptr;
  }
}

/// Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit).
[[nodiscard]] AlVal xa_be_x64_dup_ret_jumps(auto xs, auto rets, auto cold_first, auto in_cold, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto cold1 = al_or(
      in_cold,
      [&]() -> AlVal {
        return (al_is_pair(cold_first) &&
          al_eq(al_head(ins), al_head(cold_first)) &&
          al_equal(ins, cold_first));
      }
    );
    if (al_truthy(cold1)) {
      return xa_rev_prepend(acc, xs);
    } else if ((al_head(ins) == int64_t{7}) && al_has(rets, al_nth(int64_t{1}, ins))) {
      return xa_be_x64_dup_ret_jumps(
        al_tail(xs),
        rets,
        cold_first,
        cold1,
        xa_rev_prepend(al_get(rets, al_nth(int64_t{1}, ins)), acc)
      );
    } else {
      return xa_be_x64_dup_ret_jumps(al_tail(xs), rets, cold_first, cold1, al_cons(ins, acc));
    }
  }
}

/// Collect local jump/address references for liveness label stripping. Global labels are never stripped.
[[nodiscard]] AlVal xa_be_x64_collect_ref_lbls(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{5}:
        case int64_t{6}:
        case int64_t{15}:
        case int64_t{16}:
        {
          const auto lbl = al_nth(int64_t{2}, ins);
          return xa_be_x64_collect_ref_lbls(
            al_tail(xs),
            al_if(al_truthy(xa_be_x64_peep_local_lbl_p(lbl)), [&]() { return al_put(m, lbl, true); }, [&]() { return m; })
          );
        }
        case int64_t{7}:
        case int64_t{8}:
        case int64_t{17}:
        case int64_t{47}:
        {
          const auto lbl = al_head(al_tail(ins));
          return xa_be_x64_collect_ref_lbls(
            al_tail(xs),
            al_if(al_truthy(xa_be_x64_peep_local_lbl_p(lbl)), [&]() { return al_put(m, lbl, true); }, [&]() { return m; })
          );
        }
        default: break;
      }
    }
    return xa_be_x64_collect_ref_lbls(al_tail(xs), m);
  }
}

/// Collect the labels targeted by an unconditional `(7 L)` into map `m`.
[[nodiscard]] AlVal xa_be_x64_jmp_tgts(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else if (al_head(al_head(xs)) == int64_t{7}) {
    return xa_be_x64_jmp_tgts(al_tail(xs), al_put(m, al_nth(int64_t{1}, al_head(xs)), true));
  } else {
    return xa_be_x64_jmp_tgts(al_tail(xs), m);
  }
}

/// Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`.
[[nodiscard]] AlVal xa_be_x64_hdr_exits(auto ks, auto hdrs, auto m) {
  if (al_is_null(ks)) {
    return m;
  } else {
    return xa_be_x64_hdr_exits(
      al_tail(ks),
      hdrs,
      al_put(m, al_nth(int64_t{2}, al_get(hdrs, al_head(ks))), true)
    );
  }
}

/// Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
/// loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
/// `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
/// (`eq`) when nothing applied.
[[nodiscard]] AlVal xa_be_x64_loop_layout(auto xs, auto ref, auto cold_first, auto has51_p, auto jm0) {
  const auto rot = al_if(al_truthy(has51_p), [&]() { return xa_be_x64_rotate_loops(xs, ref, cold_first, nullptr); }, [&]() { return al_cons(xs, ref); });
  const auto jm = al_if(al_truthy(has51_p), [&]() { return xa_be_x64_jmp_tgts(al_head(rot), AlMap{}); }, [&]() { return jm0; });
  const auto hr = [&]() -> AlVal {
    if (al_len(jm) == int64_t{0}) {
      return al_cons(jm, jm);
    } else {
      return xa_be_x64_hdr_ret_scan(
        al_head(rot),
        cold_first,
        int64_t{0},
        nullptr,
        jm,
        AlMap{},
        AlMap{}
      );
    }
  }();
  const auto hdrs = al_head(hr);
  const auto rets0 = al_tail(hr);
  const auto no_hdr = (al_len(hdrs) == int64_t{0});
  const auto dup = [&]() -> AlVal {
    if (al_truthy(no_hdr)) {
      return rot;
    } else {
      return xa_be_x64_dup_back_edges(
        al_head(rot),
        hdrs,
        [&]() -> AlVal {
          if (al_is_pair(xs) &&
            (al_head(al_head(xs)) == int64_t{0}) &&
            al_is_str(al_nth(int64_t{1}, al_head(xs))) &&
            al_string_eq_at(al_nth(int64_t{1}, al_head(xs)), int64_t{0}, "rt_")) {
            return al_put(AlMap{}, al_sym("no-align"), true);
          } else {
            return AlMap{};
          }
        }(),
        cold_first,
        nullptr,
        nullptr,
        al_tail(rot)
      );
    }
  }();
  const auto jm2 = al_if(al_truthy(no_hdr), [&]() { return jm; }, [&]() { return xa_be_x64_hdr_exits(al_map_keys(hdrs), hdrs, jm); });
  const auto rets = al_if((al_len(jm2) == int64_t{0}), [&]() { return jm2; }, [&]() { return xa_be_x64_rets_for_tgts(al_map_keys(rets0), rets0, jm2, AlMap{}); });
  if (al_len(rets) == int64_t{0}) {
    return dup;
  } else {
    return al_cons(xa_be_x64_dup_ret_jumps(al_head(dup), rets, cold_first, nullptr, nullptr), al_tail(dup));
  }
}

/// Bitmask of callee-saved GPRs (`rbx=3, r12..r15`) written by `ins`, or `61448` (all five) for unlisted ops.
/// Returning direct calls (op 9) preserve `saved-cs` in uncounted frames (`r12`/`r13` only enter `saved-cs` in NHR).
// local
[[nodiscard]] AlVal xa_be_x64_fcs_write_cs_mask(auto ins) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      case int64_t{3}:
      case int64_t{5}:
      case int64_t{6}:
      case int64_t{7}:
      case int64_t{8}:
      case int64_t{9}:
      case int64_t{10}:
      case int64_t{13}:
      case int64_t{17}:
      case int64_t{18}:
      case int64_t{20}:
      case int64_t{21}:
      case int64_t{22}:
      case int64_t{28}:
      case int64_t{39}:
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{50}:
      case int64_t{51}:
      case int64_t{52}:
      case int64_t{63}:
      case int64_t{64}:
      case int64_t{65}:
      case int64_t{66}:
      case int64_t{238}:
      case int64_t{71}:
      case int64_t{75}:
      case int64_t{79}:
      case int64_t{81}:
      case int64_t{82}:
      case int64_t{83}:
      case int64_t{85}:
      case int64_t{86}:
      case int64_t{87}:
      case int64_t{88}:
      case int64_t{89}:
      case int64_t{90}:
      case int64_t{91}:
      case int64_t{92}:
      case int64_t{94}:
      case int64_t{95}:
      case int64_t{96}:
      case int64_t{97}:
      case int64_t{98}:
      case int64_t{99}:
      case int64_t{100}:
      case int64_t{101}:
      case int64_t{102}:
      case int64_t{105}:
      case int64_t{106}:
      case int64_t{107}:
      case int64_t{108}:
      case int64_t{109}:
      case int64_t{110}:
      case int64_t{111}:
      case int64_t{112}:
      case int64_t{113}:
      case int64_t{114}:
      case int64_t{115}:
      case int64_t{116}:
      case int64_t{117}:
      case int64_t{118}:
      case int64_t{119}:
      case int64_t{121}:
      case int64_t{122}:
      case int64_t{123}:
      case int64_t{124}:
      case int64_t{125}:
      case int64_t{126}:
      case int64_t{127}:
      case int64_t{128}:
      case int64_t{129}:
      case int64_t{130}:
      case int64_t{131}:
      case int64_t{133}:
      case int64_t{134}:
      case int64_t{136}:
      case int64_t{142}:
      case int64_t{144}:
      case int64_t{150}:
      case int64_t{151}:
      case int64_t{152}:
      case int64_t{153}:
      case int64_t{154}:
      case int64_t{155}:
      case int64_t{156}:
      case int64_t{157}:
      case int64_t{158}:
      case int64_t{159}:
      case int64_t{160}:
      case int64_t{161}:
      case int64_t{162}:
      case int64_t{164}:
      case int64_t{165}:
      case int64_t{166}:
      case int64_t{167}:
      case int64_t{168}:
      case int64_t{169}:
      case int64_t{170}:
      case int64_t{171}:
      case int64_t{172}:
      case int64_t{173}:
      case int64_t{174}:
      case int64_t{175}:
      case int64_t{176}:
      case int64_t{178}:
      case int64_t{179}:
      case int64_t{180}:
      case int64_t{181}:
      case int64_t{184}:
      case int64_t{185}:
      case int64_t{186}:
      case int64_t{188}:
      case int64_t{190}:
      case int64_t{191}:
      case int64_t{192}:
      case int64_t{248}:
      case int64_t{193}:
      case int64_t{194}:
      case int64_t{195}:
      case int64_t{196}:
      case int64_t{197}:
      case int64_t{198}:
      case int64_t{199}:
      case int64_t{200}:
      case int64_t{201}:
      case int64_t{202}:
      case int64_t{203}:
      case int64_t{204}:
      case int64_t{205}:
      case int64_t{206}:
      case int64_t{208}:
      case int64_t{209}:
      case int64_t{210}:
      case int64_t{211}:
      case int64_t{212}:
      case int64_t{213}:
      case int64_t{214}:
      case int64_t{215}:
      case int64_t{216}:
      case int64_t{217}:
      case int64_t{218}:
      case int64_t{219}:
      case int64_t{220}:
      case int64_t{221}:
      case int64_t{222}:
      case int64_t{223}:
      case int64_t{224}:
      case int64_t{225}:
      case int64_t{226}:
      {
        return int64_t{0};
      }
      case int64_t{1}:
      case int64_t{2}:
      case int64_t{4}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{14}:
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{19}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{29}:
      case int64_t{30}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{37}:
      case int64_t{38}:
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{56}:
      case int64_t{57}:
      case int64_t{58}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{67}:
      case int64_t{69}:
      case int64_t{70}:
      case int64_t{77}:
      case int64_t{78}:
      case int64_t{80}:
      case int64_t{84}:
      case int64_t{93}:
      case int64_t{120}:
      case int64_t{132}:
      case int64_t{135}:
      case int64_t{137}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{139}:
      case int64_t{141}:
      case int64_t{143}:
      case int64_t{148}:
      case int64_t{163}:
      case int64_t{177}:
      case int64_t{183}:
      case int64_t{187}:
      case int64_t{189}:
      case int64_t{245}:
      case int64_t{246}:
      case int64_t{247}:
      {
        const auto r = al_nth(int64_t{1}, ins);
        if ((r == int64_t{3}) ||
          (r == int64_t{12}) ||
          (r == int64_t{13}) ||
          (r == int64_t{14}) ||
          (r == int64_t{15})) {
          return al_shl(int64_t{1}, r);
        } else {
          return int64_t{0};
        }
      }
      case int64_t{76}:
      case int64_t{140}:
      case int64_t{145}:
      {
        const auto r = al_nth(int64_t{2}, ins);
        if ((r == int64_t{3}) ||
          (r == int64_t{12}) ||
          (r == int64_t{13}) ||
          (r == int64_t{14}) ||
          (r == int64_t{15})) {
          return al_shl(int64_t{1}, r);
        } else {
          return int64_t{0};
        }
      }
      case int64_t{72}:
      case int64_t{73}:
      case int64_t{74}:
      {
        const auto r = al_nth(int64_t{3}, ins);
        if ((r == int64_t{3}) ||
          (r == int64_t{12}) ||
          (r == int64_t{13}) ||
          (r == int64_t{14}) ||
          (r == int64_t{15})) {
          return al_shl(int64_t{1}, r);
        } else {
          return int64_t{0};
        }
      }
      default: break;
    }
  }
  return int64_t{61448};
}

/// Skip leading entry labels and match canonical uncounted prologue; returns `(list rev-prefix saves tail)` or nil.
[[nodiscard]] AlVal xa_be_x64_fcs_split_pro(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_head(al_head(xs)) == int64_t{0}) {
    return xa_be_x64_fcs_split_pro(al_tail(xs), al_cons(al_head(xs), acc));
  } else if (al_equal(al_head(xs), sexp(int64_t{18}, int64_t{5})) &&
    al_is_pair(al_tail(xs)) &&
    al_equal(al_head(al_tail(xs)), sexp(int64_t{1}, int64_t{5}, int64_t{4})) &&
    al_is_pair(al_tail(al_tail(xs))) &&
    al_is_pair(al_head(al_tail(al_tail(xs)))) &&
    (al_head(al_head(al_tail(al_tail(xs)))) == int64_t{20})) {
    const auto a1 = al_cons(al_head(al_tail(al_tail(xs))), al_cons(al_head(al_tail(xs)), al_cons(al_head(xs), acc)));
    const auto r0 = al_tail(al_tail(al_tail(xs)));
    const auto has_sub = (al_is_pair(r0) &&
      al_is_pair(al_head(r0)) &&
      (al_head(al_head(r0)) == int64_t{12}) &&
      (al_nth(int64_t{1}, al_head(r0)) == int64_t{4}));
    const auto a2 = al_if(al_truthy(has_sub), [&]() { return al_cons(al_head(r0), a1); }, [&]() { return a1; });
    const auto r1 = al_if(al_truthy(has_sub), [&]() { return al_tail(r0); }, [&]() { return r0; });
    return xa_be_x64_fcs_match_saves(r1, AlMap{}, nullptr, a2);
  } else {
    return nullptr;
  }
}

/// Match consecutive callee-saved prologue stores `(3 5 off cs)` into `(list rev-prefix saves tail)`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_match_saves(auto xs, auto seen, auto saves, auto acc) {
  if (al_is_pair(xs) &&
    al_is_pair(al_head(xs)) &&
    (al_head(al_head(xs)) == int64_t{3}) &&
    (al_nth(int64_t{1}, al_head(xs)) == int64_t{5}) &&
    (al_nth(int64_t{2}, al_head(xs)) < int64_t{-8}) &&
    al_truthy([&]() -> AlVal {
      const auto r = al_nth(int64_t{3}, al_head(xs));
      return (((r == int64_t{3}) ||
          (r == int64_t{12}) ||
          (r == int64_t{13}) ||
          (r == int64_t{14}) ||
          (r == int64_t{15})) &&
        (!(al_has(seen, r))));
    }())) {
    const auto off = al_nth(int64_t{2}, al_head(xs));
    const auto r = al_nth(int64_t{3}, al_head(xs));
    return xa_be_x64_fcs_match_saves(
      al_tail(xs),
      al_put(seen, r, true),
      al_cons(al_cons(off, r), saves),
      al_cons(al_head(xs), acc)
    );
  } else if (al_is_null(saves)) {
    return nullptr;
  } else {
    return al_list(acc, al_reverse(saves), xs);
  }
}

/// Walk consecutive entry `(3 5 off src)` spills, `(1 dst src)` moves, and unreferenced entry labels recording origins
/// and chronological `cs-ord` (so duplicate coalescing always keeps the earliest-defined callee-saved register).
// local
[[nodiscard]] AlVal xa_be_x64_fcs_scan_entry(auto xs, auto ref_lbls, auto saved_cs, auto saved_offs, auto safe_min, auto val_m, auto slot_m, auto cs_m, auto cs_ord, auto acc) {
  if (al_is_null(xs)) {
    return al_list(acc, slot_m, cs_m, xs, al_reverse(cs_ord));
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{0}) && (!(al_has(ref_lbls, al_nth(int64_t{1}, ins))))) {
      return xa_be_x64_fcs_scan_entry(
        al_tail(xs),
        ref_lbls,
        saved_cs,
        saved_offs,
        safe_min,
        val_m,
        slot_m,
        cs_m,
        cs_ord,
        al_cons(ins, acc)
      );
    } else if ((op == int64_t{3}) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      (al_nth(int64_t{2}, ins) < int64_t{-8}) &&
      (al_nth(int64_t{2}, ins) >= safe_min) &&
      (!(al_has(saved_offs, al_nth(int64_t{2}, ins)))) &&
      (!(al_nth(int64_t{3}, ins) == int64_t{4})) &&
      (!(al_nth(int64_t{3}, ins) == int64_t{5}))) {
      const auto off = al_nth(int64_t{2}, ins);
      const auto src = al_nth(int64_t{3}, ins);
      const auto orig = al_if(al_has(val_m, src), [&]() { return al_get(val_m, src); }, [&]() { return src; });
      const auto sm1 = al_put(slot_m, off, al_if(al_has(slot_m, off), [&]() { return int64_t{-1}; }, [&]() { return orig; }));
      return xa_be_x64_fcs_scan_entry(
        al_tail(xs),
        ref_lbls,
        saved_cs,
        saved_offs,
        safe_min,
        val_m,
        sm1,
        cs_m,
        cs_ord,
        al_cons(ins, acc)
      );
    } else if ((op == int64_t{1}) &&
      (!(al_nth(int64_t{1}, ins) == int64_t{4})) &&
      (!(al_nth(int64_t{1}, ins) == int64_t{5})) &&
      (!(al_nth(int64_t{2}, ins) == int64_t{4})) &&
      (!(al_nth(int64_t{2}, ins) == int64_t{5}))) {
      const auto dst = al_nth(int64_t{1}, ins);
      const auto src = al_nth(int64_t{2}, ins);
      const auto orig = al_if(al_has(val_m, src), [&]() { return al_get(val_m, src); }, [&]() { return src; });
      const auto vm1 = al_put(val_m, dst, orig);
      const auto is_cs = al_has(saved_cs, dst);
      const auto cm1 = al_if(al_truthy(is_cs), [&]() { return al_put(cs_m, dst, al_if(al_has(cs_m, dst), [&]() { return int64_t{-1}; }, [&]() { return orig; })); }, [&]() { return cs_m; });
      const auto co1 = al_if((al_truthy(is_cs) && (!(al_has(cs_m, dst)))), [&]() { return al_cons(dst, cs_ord); }, [&]() { return cs_ord; });
      return xa_be_x64_fcs_scan_entry(
        al_tail(xs),
        ref_lbls,
        saved_cs,
        saved_offs,
        safe_min,
        vm1,
        slot_m,
        cm1,
        co1,
        al_cons(ins, acc)
      );
    } else {
      return al_list(acc, slot_m, cs_m, xs, al_reverse(cs_ord));
    }
  }
}

/// Build initial `off -> cs` candidate map from entry spills and callee-saved moves sharing an entry origin.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_build_cands(auto offs, auto slot_m, auto cs_ks, auto cs_m, auto acc) {
  if (al_is_null(offs)) {
    return acc;
  } else {
    const auto off = al_head(offs);
    const auto orig = al_get(slot_m, off);
    const auto hit = al_if((orig < int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return xa_be_x64_fcs_find_cs(cs_ks, cs_m, orig); });
    return xa_be_x64_fcs_build_cands(
      al_tail(offs),
      slot_m,
      cs_ks,
      cs_m,
      al_if((hit >= int64_t{0}), [&]() { return al_put(acc, off, hit); }, [&]() { return acc; })
    );
  }
}

/// Find a callee-saved register in `cs-ks` whose entry origin equals `orig`, or -1.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_find_cs(auto ks, auto cs_m, auto orig) {
  if (al_is_null(ks)) {
    return int64_t{-1};
  } else if (al_get(cs_m, al_head(ks)) == orig) {
    return al_head(ks);
  } else {
    return xa_be_x64_fcs_find_cs(al_tail(ks), cs_m, orig);
  }
}

/// Match an epilogue restore suffix (0..6 restores matching `save-m` followed by `mov rsp,rbp; pop rbp; ret`).
// local
[[nodiscard]] AlVal xa_be_x64_fcs_epi_tail(auto xs, auto save_m, auto n) {
  if (n > int64_t{6}) {
    return nullptr;
  } else if (al_is_pair(xs) &&
    al_equal(al_head(xs), sexp(int64_t{1}, int64_t{4}, int64_t{5})) &&
    al_is_pair(al_tail(xs)) &&
    al_equal(al_head(al_tail(xs)), sexp(int64_t{19}, int64_t{5})) &&
    al_is_pair(al_tail(al_tail(xs))) &&
    al_equal(al_head(al_tail(al_tail(xs))), sexp(int64_t{21}))) {
    return al_tail(al_tail(al_tail(xs)));
  } else if (al_is_pair(xs) &&
    (al_head(al_head(xs)) == int64_t{2}) &&
    (al_nth(int64_t{2}, al_head(xs)) == int64_t{5}) &&
    al_truthy([&]() -> AlVal {
      const auto r = al_nth(int64_t{1}, al_head(xs));
      const auto off = al_nth(int64_t{3}, al_head(xs));
      return (al_has(save_m, r) && (al_get(save_m, r) == off));
    }())) {
    return xa_be_x64_fcs_epi_tail(al_tail(xs), save_m, al_fx_add(n, int64_t{1}));
  } else {
    return nullptr;
  }
}

/// Drop every `off -> cs` entry in `cands` whose slot overlaps `[d, d+sz)` or whose register bit is in `wmask`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_prune(auto ks, auto cands, auto d, auto sz, auto wmask, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto off = al_head(ks);
    const auto cs = al_get(cands, off);
    const auto slot_hit = ((!al_is_null(d)) && (al_fx_add(d, sz) > off) && (d < al_fx_add(off, int64_t{8})));
    const auto reg_hit = (!((wmask & al_shl(int64_t{1}, cs)) == int64_t{0}));
    return xa_be_x64_fcs_prune(
      al_tail(ks),
      cands,
      d,
      sz,
      wmask,
      al_if((al_truthy(slot_hit) || al_truthy(reg_hit)), [&]() { return acc; }, [&]() { return al_put(acc, off, cs); })
    );
  }
}

/// Validate `cands` over the entire post-entry body, dropping any candidate whose slot or callee-saved reg is written.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_validate(auto xs, auto cands, auto save_m) {
  if (al_is_null(xs) || (al_len(cands) == int64_t{0})) {
    return cands;
  } else if (!(al_is_null(xa_be_x64_fcs_epi_tail(xs, save_m, int64_t{0})))) {
    return xa_be_x64_fcs_validate(xa_be_x64_fcs_epi_tail(xs, save_m, int64_t{0}), cands, save_m);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{14}) && (al_nth(int64_t{2}, ins) == int64_t{5})) {
      return AlMap{};
    } else if ((op == int64_t{148}) &&
      ((al_nth(int64_t{2}, ins) == int64_t{5}) || (al_nth(int64_t{3}, ins) == int64_t{5}))) {
      return AlMap{};
    } else if (((op == int64_t{41}) ||
        (op == int64_t{43}) ||
        (op == int64_t{45}) ||
        (op == int64_t{188}) ||
        (op == int64_t{190}) ||
        (op == int64_t{211}) ||
        (op == int64_t{248})) &&
      ((al_nth(int64_t{1}, ins) == int64_t{5}) || (al_nth(int64_t{2}, ins) == int64_t{5}))) {
      return AlMap{};
    } else {
      const auto st_bp = al_and(
        [&]() -> AlVal {
          const auto xar_case_k = op;
          if (al_is_int(xar_case_k)) {
            switch (al_int(xar_case_k)) {
              case int64_t{3}:
              case int64_t{39}:
              case int64_t{136}:
              case int64_t{144}:
              case int64_t{142}:
              case int64_t{72}:
              case int64_t{73}:
              case int64_t{74}:
              case int64_t{96}:
              case int64_t{98}:
              case int64_t{115}:
              case int64_t{151}:
              case int64_t{107}:
              case int64_t{122}:
              case int64_t{128}:
              {
                return true;
              }
              default: break;
            }
          }
          return nullptr;
        }(),
        [&]() -> AlVal {
          return (al_nth(int64_t{1}, ins) == int64_t{5});
        }
      );
      const auto d = al_if(al_truthy(st_bp), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return nullptr; });
      const auto sz = [&]() -> AlVal {
        if (!al_truthy(st_bp)) {
          return int64_t{0};
        } else if ((op == int64_t{107}) || (op == int64_t{122}) || (op == int64_t{128})) {
          return int64_t{32};
        } else if ((op == int64_t{98}) || (op == int64_t{151})) {
          return int64_t{16};
        } else {
          return int64_t{8};
        }
      }();
      const auto wm = xa_be_x64_fcs_write_cs_mask(ins);
      const auto c1 = al_if((al_truthy(st_bp) || (!(wm == int64_t{0}))), [&]() { return xa_be_x64_fcs_prune(al_map_keys(cands), cands, d, sz, wm, AlMap{}); }, [&]() { return cands; });
      return xa_be_x64_fcs_validate(al_tail(xs), c1, save_m);
    }
  }
}

/// Rewrite `(2 dst 5 off)` reloads in `xs` to `(1 dst cs)` for each proven invariant `off -> cs` in `cands`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_rewrite(auto xs, auto cands, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    if ((al_head(ins) == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      al_has(cands, al_nth(int64_t{3}, ins))) {
      return xa_be_x64_fcs_rewrite(
        al_tail(xs),
        cands,
        al_cons(al_list(int64_t{1}, al_nth(int64_t{1}, ins), al_get(cands, al_nth(int64_t{3}, ins))), acc)
      );
    } else {
      return xa_be_x64_fcs_rewrite(al_tail(xs), cands, al_cons(ins, acc));
    }
  }
}

/// Build maps `saved-cs` (`cs -> off`) and `saved-offs` (`off -> t`) from prologue `saves`.
[[nodiscard]] AlVal xa_be_x64_fcs_save_maps(auto saves, auto csm, auto offm) {
  if (al_is_null(saves)) {
    return al_cons(csm, offm);
  } else {
    return xa_be_x64_fcs_save_maps(
      al_tail(saves),
      al_put(csm, al_tail(al_head(saves)), al_head(al_head(saves))),
      al_put(offm, al_head(al_head(saves)), true)
    );
  }
}

/// Build `cs1 -> cs2` duplicate map for pairs of invariant entry callee-saved registers sharing the same origin.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_build_dup_cs(auto ks, auto cs_m, auto seen, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto cs = al_head(ks);
    const auto orig = al_get(cs_m, cs);
    if (orig < int64_t{0}) {
      return xa_be_x64_fcs_build_dup_cs(al_tail(ks), cs_m, seen, acc);
    } else if (al_has(seen, orig)) {
      return xa_be_x64_fcs_build_dup_cs(al_tail(ks), cs_m, seen, al_put(acc, cs, al_get(seen, orig)));
    } else {
      return xa_be_x64_fcs_build_dup_cs(al_tail(ks), cs_m, al_put(seen, orig, cs), acc);
    }
  }
}

/// Substitute every register occurrence of key `cs1` -> `cs2` in `dup-m` across straight-line/body instruction `ins`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_subst_reg(auto r, auto dup_m) {
  if (al_is_int(r) && al_has(dup_m, r)) {
    return al_get(dup_m, r);
  } else {
    return r;
  }
}

/// Substitute register operands of `ins` using `dup-m` (returns `(cons ok new-ins)`; `ok=nil` on unmodeled op).
/// Passthrough ops (`0 5 6 7 8 9 20 21 50 51 52 75 150 186 191`) have zero callee-saved GPR operands per xa_ir_asm_enc;
/// `18` (`push r`) and `19` (`pop r`) intentionally bail out via `else`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_subst_ins(auto ins, auto dup_m) {
  const auto op = al_head(ins);
  const auto xar_case_k = op;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{0}:
      case int64_t{5}:
      case int64_t{6}:
      case int64_t{7}:
      case int64_t{8}:
      case int64_t{9}:
      case int64_t{20}:
      case int64_t{21}:
      case int64_t{50}:
      case int64_t{51}:
      case int64_t{52}:
      case int64_t{75}:
      case int64_t{150}:
      case int64_t{186}:
      case int64_t{191}:
      {
        return al_cons(true, ins);
      }
      case int64_t{1}:
      case int64_t{22}:
      case int64_t{23}:
      case int64_t{24}:
      case int64_t{25}:
      case int64_t{26}:
      case int64_t{27}:
      case int64_t{28}:
      case int64_t{29}:
      case int64_t{30}:
      case int64_t{37}:
      case int64_t{56}:
      case int64_t{69}:
      case int64_t{78}:
      case int64_t{139}:
      case int64_t{189}:
      case int64_t{163}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m)
        ));
      }
      case int64_t{2}:
      case int64_t{14}:
      case int64_t{38}:
      case int64_t{135}:
      case int64_t{143}:
      case int64_t{245}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m),
          al_nth(int64_t{3}, ins)
        ));
      }
      case int64_t{3}:
      case int64_t{39}:
      case int64_t{136}:
      case int64_t{144}:
      case int64_t{72}:
      case int64_t{73}:
      case int64_t{74}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          al_nth(int64_t{2}, ins),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{3}, ins), dup_m)
        ));
      }
      case int64_t{4}:
      case int64_t{10}:
      case int64_t{11}:
      case int64_t{12}:
      case int64_t{13}:
      case int64_t{31}:
      case int64_t{32}:
      case int64_t{33}:
      case int64_t{34}:
      case int64_t{35}:
      case int64_t{36}:
      case int64_t{137}:
      case int64_t{183}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          al_nth(int64_t{2}, ins)
        ));
      }
      case int64_t{57}:
      case int64_t{58}:
      case int64_t{61}:
      case int64_t{62}:
      case int64_t{63}:
      case int64_t{64}:
      case int64_t{65}:
      case int64_t{66}:
      case int64_t{238}:
      case int64_t{67}:
      case int64_t{138}:
      case int64_t{207}:
      case int64_t{141}:
      {
        return al_cons(true, al_list(op, xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m)));
      }
      case int64_t{142}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          al_nth(int64_t{2}, ins),
          al_nth(int64_t{3}, ins)
        ));
      }
      case int64_t{15}:
      case int64_t{16}:
      case int64_t{70}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          al_nth(int64_t{2}, ins)
        ));
      }
      case int64_t{17}:
      case int64_t{71}:
      {
        return al_cons(true, al_list(
          op,
          al_nth(int64_t{1}, ins),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m)
        ));
      }
      case int64_t{40}:
      case int64_t{42}:
      case int64_t{44}:
      case int64_t{120}:
      case int64_t{187}:
      case int64_t{41}:
      case int64_t{43}:
      case int64_t{45}:
      case int64_t{188}:
      case int64_t{246}:
      case int64_t{247}:
      case int64_t{248}:
      {
        const auto a1 = xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m);
        const auto a2 = xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m);
        const auto a3 = xa_be_x64_fcs_subst_reg(al_nth(int64_t{3}, ins), dup_m);
        return al_cons(true, al_if(al_is_pair(al_tail(al_tail(al_tail(al_tail(ins))))), [&]() { return al_list(op, a1, a2, a3, al_nth(int64_t{4}, ins)); }, [&]() { return al_list(op, a1, a2, a3); }));
      }
      case int64_t{148}:
      case int64_t{190}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{3}, ins), dup_m),
          al_nth(int64_t{4}, ins),
          al_nth(int64_t{5}, ins)
        ));
      }
      case int64_t{76}:
      case int64_t{145}:
      {
        return al_cons(true, al_list(
          op,
          al_nth(int64_t{1}, ins),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{3}, ins), dup_m)
        ));
      }
      case int64_t{77}:
      {
        return al_cons(true, al_list(
          op,
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{1}, ins), dup_m),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m),
          al_nth(int64_t{3}, ins)
        ));
      }
      case int64_t{140}:
      {
        return al_cons(true, al_list(
          op,
          al_nth(int64_t{1}, ins),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m)
        ));
      }
      default: break;
    }
  }
  return al_cons(nullptr, ins);
}

/// Prune any `cs1 -> cs2` pair from `dup-m` where either `cs1` or `cs2` is written in `xs` (outside epilogues).
// local
[[nodiscard]] AlVal xa_be_x64_fcs_val_dup(auto xs, auto dup_m, auto save_m) {
  if (al_is_null(xs) || (al_len(dup_m) == int64_t{0})) {
    return dup_m;
  } else if (!(al_is_null(xa_be_x64_fcs_epi_tail(xs, save_m, int64_t{0})))) {
    return xa_be_x64_fcs_val_dup(xa_be_x64_fcs_epi_tail(xs, save_m, int64_t{0}), dup_m, save_m);
  } else {
    const auto ins = al_head(xs);
    const auto wm = xa_be_x64_fcs_write_cs_mask(ins);
    const auto d1 = al_if((wm == int64_t{0}), [&]() { return dup_m; }, [&]() { return xa_be_x64_fcs_prune_dup(al_map_keys(dup_m), dup_m, wm, AlMap{}); });
    return xa_be_x64_fcs_val_dup(al_tail(xs), d1, save_m);
  }
}

/// Filter `dup-m` dropping any `cs1 -> cs2` where either `cs1` or `cs2` appears in `wmask`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_prune_dup(auto ks, auto dup_m, auto wmask, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto c1 = al_head(ks);
    const auto c2 = al_get(dup_m, c1);
    return xa_be_x64_fcs_prune_dup(
      al_tail(ks),
      dup_m,
      wmask,
      [&]() -> AlVal {
        if (((wmask & al_shl(int64_t{1}, c1)) == int64_t{0}) &&
          ((wmask & al_shl(int64_t{1}, c2)) == int64_t{0})) {
          return al_put(acc, c1, c2);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Rewrite body `xs` substituting `dup-m` (leaving epilogues intact); returns rewritten list or nil on unmodeled op.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_rewrite_dup(auto xs, auto dup_m, auto save_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (!(al_is_null(xa_be_x64_fcs_epi_tail(xs, save_m, int64_t{0})))) {
    const auto et = xa_be_x64_fcs_epi_tail(xs, save_m, int64_t{0});
    return xa_be_x64_fcs_rewrite_dup(et, dup_m, save_m, xa_be_x64_fcs_push_until(xs, et, acc));
  } else {
    const auto sr = xa_be_x64_fcs_subst_ins(al_head(xs), dup_m);
    if (al_is_null(al_head(sr))) {
      return nullptr;
    } else {
      return xa_be_x64_fcs_rewrite_dup(al_tail(xs), dup_m, save_m, al_cons(al_tail(sr), acc));
    }
  }
}

/// Push elements of `xs` onto `acc` until `eq` to `stop`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_push_until(auto xs, auto stop, auto acc) {
  if (al_is_null(xs) || al_eq(xs, stop)) {
    return acc;
  } else {
    return xa_be_x64_fcs_push_until(al_tail(xs), stop, al_cons(al_head(xs), acc));
  }
}

/// Drop entry `(1 cs1 src)` moves in reversed post-prologue `rev-ent` for eliminated duplicate regs in `dup-m`,
/// and substitute `cs1 -> cs2` in any remaining entry move/spill reading `cs1`.
// local
[[nodiscard]] AlVal xa_be_x64_fcs_drop_dup_entry(auto rev_ent, auto dup_m, auto acc) {
  if (al_is_null(rev_ent)) {
    return acc;
  } else {
    const auto ins = al_head(rev_ent);
    const auto op = al_head(ins);
    if ((op == int64_t{1}) && al_has(dup_m, al_nth(int64_t{1}, ins))) {
      return xa_be_x64_fcs_drop_dup_entry(al_tail(rev_ent), dup_m, acc);
    } else if (op == int64_t{1}) {
      return xa_be_x64_fcs_drop_dup_entry(
        al_tail(rev_ent),
        dup_m,
        al_cons(al_list(
          int64_t{1},
          al_nth(int64_t{1}, ins),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{2}, ins), dup_m)
        ), acc)
      );
    } else if (op == int64_t{3}) {
      return xa_be_x64_fcs_drop_dup_entry(
        al_tail(rev_ent),
        dup_m,
        al_cons(al_list(
          int64_t{3},
          al_nth(int64_t{1}, ins),
          al_nth(int64_t{2}, ins),
          xa_be_x64_fcs_subst_reg(al_nth(int64_t{3}, ins), dup_m)
        ), acc)
      );
    } else {
      return xa_be_x64_fcs_drop_dup_entry(al_tail(rev_ent), dup_m, al_cons(ins, acc));
    }
  }
}

/// Forward function-invariant entry spill slots `[rbp+off]` to callee-saved registers holding the same entry value,
/// and coalesce duplicate invariant entry callee-saved registers (`cs1 -> cs2`) so `trim-framed-cs` can drop `cs1`.
/// Runs only on uncounted framed functions (`counted-p == nil` strictly implies `n-tot == 0`, zero GC-rooted slots per
/// `xa-be-x64-build-frame-opts`) without `l.fp.get`, before forward peephole copy propagation.
[[nodiscard]] AlVal xa_be_x64_fwd_const_slots(auto ir_list, auto ref_lbls, auto fr, auto safe_slot_min, auto has_fp_get_p) {
  if (al_is_null(ir_list) ||
    al_truthy(has_fp_get_p) ||
    al_truthy(xa_be_x64_fr_counted_p(fr)) ||
    (!(xa_be_x64_fr_n_tot(fr) == int64_t{0})) ||
    al_truthy(xa_be_x64_fr_frameless_p(fr))) {
    return ir_list;
  } else {
    const auto sp = xa_be_x64_fcs_split_pro(ir_list, nullptr);
    if (al_is_null(sp)) {
      return ir_list;
    } else {
      const auto sms = xa_be_x64_fcs_save_maps(al_nth(int64_t{1}, sp), AlMap{}, AlMap{});
      const auto er = xa_be_x64_fcs_scan_entry(
        al_nth(int64_t{2}, sp),
        ref_lbls,
        al_head(sms),
        al_tail(sms),
        safe_slot_min,
        AlMap{},
        AlMap{},
        AlMap{},
        nullptr,
        nullptr
      );
      const auto cs_ord = al_nth(int64_t{4}, er);
      const auto c0 = xa_be_x64_fcs_build_cands(
        al_map_keys(al_nth(int64_t{1}, er)),
        al_nth(int64_t{1}, er),
        cs_ord,
        al_nth(int64_t{2}, er),
        AlMap{}
      );
      const auto c1 = al_if((al_len(c0) == int64_t{0}), [&]() { return c0; }, [&]() { return xa_be_x64_fcs_validate(al_nth(int64_t{3}, er), c0, al_head(sms)); });
      const auto b1 = al_if((al_len(c1) == int64_t{0}), [&]() { return al_nth(int64_t{3}, er); }, [&]() { return xa_be_x64_fcs_rewrite(al_nth(int64_t{3}, er), c1, nullptr); });
      const auto d0 = xa_be_x64_fcs_build_dup_cs(cs_ord, al_nth(int64_t{2}, er), AlMap{}, AlMap{});
      const auto d1 = al_if((al_len(d0) == int64_t{0}), [&]() { return d0; }, [&]() { return xa_be_x64_fcs_val_dup(b1, d0, al_head(sms)); });
      const auto b2 = al_if((al_len(d1) == int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_be_x64_fcs_rewrite_dup(b1, d1, al_head(sms), nullptr); });
      if (!al_is_null(b2)) {
        return xa_rev_prepend(
          al_nth(int64_t{0}, sp),
          xa_append_fast(xa_be_x64_fcs_drop_dup_entry(al_nth(int64_t{0}, er), d1, nullptr), b2)
        );
      } else if (al_len(c1) > int64_t{0}) {
        return xa_rev_prepend(al_nth(int64_t{0}, sp), xa_rev_prepend(al_nth(int64_t{0}, er), b1));
      } else {
        return ir_list;
      }
    }
  }
}

/// True when `(0 lbl)` is followed within `fuel` call-free instructions by a backward branch to `lbl` (tight inner loop).
[[nodiscard]] AlVal xa_be_x64_pp_tight_loop_p(auto lbl, auto xs, int64_t fuel) {
  if (al_is_null(xs) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (((op == int64_t{5}) || (op == int64_t{6})) && al_equal(al_nth(int64_t{2}, ins), lbl)) {
      return true;
    } else if (((op == int64_t{7}) || (op == int64_t{8})) && al_equal(al_nth(int64_t{1}, ins), lbl)) {
      return true;
    } else if ((op == int64_t{9}) || (op == int64_t{21}) || (op == int64_t{59}) || (op == int64_t{60})) {
      return nullptr;
    } else {
      return xa_be_x64_pp_tight_loop_p(lbl, al_tail(xs), al_fx_sub(fuel, int64_t{1}));
    }
  }
}

/// Bit contribution of a GPR read of `r` for CRF `cs -> r11` analysis: bit 0 = reads `cs`, bit 3 = reads `r11`.
// local
[[nodiscard]] AlVal xa_be_x64_crf_rd(auto r, auto cs) {
  if (r == cs) {
    return int64_t{1};
  } else if (r == int64_t{11}) {
    return int64_t{8};
  } else {
    return int64_t{0};
  }
}

/// Bit contribution of an unconditional 64-bit write of `r` (write + kill): bits 1..2 for `cs`, bits 4..5 for `r11`.
// local
[[nodiscard]] AlVal xa_be_x64_crf_wk(auto r, auto cs) {
  if (r == cs) {
    return int64_t{6};
  } else if (r == int64_t{11}) {
    return int64_t{48};
  } else {
    return int64_t{0};
  }
}

/// Bit contribution of a partial or conditional write of `r` (write, no kill): bit 1 for `cs`, bit 4 for `r11`.
// local
[[nodiscard]] AlVal xa_be_x64_crf_wr(auto r, auto cs) {
  if (r == cs) {
    return int64_t{2};
  } else if (r == int64_t{11}) {
    return int64_t{16};
  } else {
    return int64_t{0};
  }
}

/// Classify `ins` with respect to `(cs, r11)` for CRF demotion: bits 0..2 = read/write/kill `cs`,
/// bits 3..5 = read/write/kill `r11`, bit 6 = returning call, or `-1` on any unmodeled or disallowed op.
// local
[[nodiscard]] AlVal xa_be_x64_crf_rw11(auto ins, auto cs, auto save_off) {
  const auto op = al_head(ins);
  if ((op == int64_t{3}) &&
    (al_nth(int64_t{1}, ins) == int64_t{5}) &&
    (al_nth(int64_t{2}, ins) == save_off) &&
    (al_nth(int64_t{3}, ins) == cs)) {
    return int64_t{0};
  } else if ((op == int64_t{2}) &&
    (al_nth(int64_t{1}, ins) == cs) &&
    (al_nth(int64_t{2}, ins) == int64_t{5}) &&
    (al_nth(int64_t{3}, ins) == save_off)) {
    return int64_t{0};
  } else if (al_equal(ins, sexp(int64_t{18}, int64_t{5})) ||
    al_equal(ins, sexp(int64_t{19}, int64_t{5})) ||
    (op == int64_t{20})) {
    return int64_t{0};
  } else {
    const auto xar_case_k = op;
    if (al_is_int(xar_case_k)) {
      switch (al_int(xar_case_k)) {
        case int64_t{0}:
        case int64_t{5}:
        case int64_t{6}:
        case int64_t{7}:
        case int64_t{8}:
        case int64_t{21}:
        case int64_t{50}:
        case int64_t{51}:
        case int64_t{52}:
        case int64_t{75}:
        case int64_t{186}:
        case int64_t{191}:
        {
          return int64_t{0};
        }
        case int64_t{9}:
        {
          const auto tgt = al_nth(int64_t{1}, ins);
          if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
            return int64_t{0};
          } else if (al_equal(tgt, "rt_tail_guard") || al_equal(tgt, "rt_tail_guard_chk")) {
            return int64_t{-1};
          } else {
            return int64_t{112};
          }
        }
        case int64_t{27}:
        case int64_t{163}:
        {
          const auto d = al_nth(int64_t{1}, ins);
          const auto s = al_nth(int64_t{2}, ins);
          if (d == s) {
            return xa_be_x64_crf_wk(d, cs);
          } else {
            return (xa_be_x64_crf_wk(d, cs) | (xa_be_x64_crf_rd(d, cs) | xa_be_x64_crf_rd(s, cs)));
          }
        }
        case int64_t{4}:
        case int64_t{15}:
        case int64_t{16}:
        {
          return xa_be_x64_crf_wk(al_nth(int64_t{1}, ins), cs);
        }
        case int64_t{1}:
        case int64_t{2}:
        case int64_t{14}:
        case int64_t{38}:
        case int64_t{56}:
        case int64_t{69}:
        case int64_t{77}:
        case int64_t{135}:
        case int64_t{143}:
        case int64_t{245}:
        case int64_t{189}:
        {
          return (xa_be_x64_crf_wk(al_nth(int64_t{1}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs));
        }
        case int64_t{78}:
        case int64_t{139}:
        {
          return (xa_be_x64_crf_wr(al_nth(int64_t{1}, ins), cs) | (xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs)));
        }
        case int64_t{40}:
        case int64_t{42}:
        case int64_t{44}:
        case int64_t{120}:
        case int64_t{148}:
        case int64_t{187}:
        case int64_t{246}:
        case int64_t{247}:
        {
          return (xa_be_x64_crf_wk(al_nth(int64_t{1}, ins), cs) | (xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{3}, ins), cs)));
        }
        case int64_t{23}:
        case int64_t{24}:
        case int64_t{25}:
        case int64_t{26}:
        case int64_t{29}:
        case int64_t{30}:
        case int64_t{37}:
        {
          return (xa_be_x64_crf_wk(al_nth(int64_t{1}, ins), cs) | (xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs)));
        }
        case int64_t{11}:
        case int64_t{12}:
        case int64_t{31}:
        case int64_t{32}:
        case int64_t{33}:
        case int64_t{34}:
        case int64_t{35}:
        case int64_t{36}:
        case int64_t{57}:
        case int64_t{58}:
        case int64_t{61}:
        case int64_t{62}:
        case int64_t{67}:
        case int64_t{137}:
        case int64_t{138}:
        case int64_t{207}:
        case int64_t{141}:
        case int64_t{183}:
        {
          return (xa_be_x64_crf_wk(al_nth(int64_t{1}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs));
        }
        case int64_t{10}:
        case int64_t{13}:
        case int64_t{63}:
        case int64_t{64}:
        case int64_t{65}:
        case int64_t{66}:
        case int64_t{238}:
        case int64_t{142}:
        {
          return xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs);
        }
        case int64_t{22}:
        case int64_t{28}:
        {
          return (xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs));
        }
        case int64_t{3}:
        case int64_t{39}:
        case int64_t{136}:
        case int64_t{144}:
        case int64_t{74}:
        {
          return (xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{3}, ins), cs));
        }
        case int64_t{41}:
        case int64_t{43}:
        case int64_t{45}:
        case int64_t{188}:
        case int64_t{190}:
        case int64_t{248}:
        {
          return (xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs) | (xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{3}, ins), cs)));
        }
        case int64_t{17}:
        {
          if (al_nth(int64_t{2}, ins) == cs) {
            return int64_t{-1};
          } else {
            return xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs);
          }
        }
        case int64_t{72}:
        case int64_t{73}:
        {
          return (xa_be_x64_crf_rd(al_nth(int64_t{1}, ins), cs) | (xa_be_x64_crf_rd(al_nth(int64_t{3}, ins), cs) | xa_be_x64_crf_wk(al_nth(int64_t{3}, ins), cs)));
        }
        case int64_t{76}:
        {
          return (xa_be_x64_crf_wr(al_nth(int64_t{2}, ins), cs) | (xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{3}, ins), cs)));
        }
        case int64_t{140}:
        {
          return (xa_be_x64_crf_wr(al_nth(int64_t{2}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{2}, ins), cs));
        }
        case int64_t{145}:
        {
          return (xa_be_x64_crf_wk(al_nth(int64_t{2}, ins), cs) | xa_be_x64_crf_rd(al_nth(int64_t{3}, ins), cs));
        }
        default: break;
      }
    }
    return int64_t{-1};
  }
}

/// Build `lbl -> index` map for instruction vector `v`; returns nil if any label is duplicated.
// local
[[nodiscard]] AlVal xa_be_x64_crf_lbl_idx(auto v, auto i, auto n, auto lbl_m) {
  if (i >= n) {
    return lbl_m;
  } else {
    const auto ins = al_vec_ref(v, i);
    if (al_head(ins) == int64_t{0}) {
      const auto lbl = al_nth(int64_t{1}, ins);
      if (al_has(lbl_m, lbl)) {
        return nullptr;
      } else {
        return xa_be_x64_crf_lbl_idx(v, al_fx_add(i, int64_t{1}), n, al_put(lbl_m, lbl, i));
      }
    } else {
      return xa_be_x64_crf_lbl_idx(v, al_fx_add(i, int64_t{1}), n, lbl_m);
    }
  }
}

/// Populate per-instruction `(cs, r11)` rw masks in `rw`; returns nil on any unmodeled op or same-ins `cs`+`r11` touch.
// local
// !unique: rw: !i64-vec
[[nodiscard]] AlVal xa_be_x64_crf_fill_rw(auto v, auto i, auto n, auto cs, auto save_off, std::vector<int64_t> rw) {
  if (i >= n) {
    return rw;
  } else {
    const auto m = xa_be_x64_crf_rw11(al_vec_ref(v, i), cs, save_off);
    if ((m < int64_t{0}) ||
      ((!((m & int64_t{7}) == int64_t{0})) && (!((m & int64_t{56}) == int64_t{0})))) {
      return nullptr;
    } else {
      return xa_be_x64_crf_fill_rw(
        v,
        al_fx_add(i, int64_t{1}),
        n,
        cs,
        save_off,
        al_vec_set(rw, i, m)
      );
    }
  }
}

/// Compute 2-bit live-out mask `(bit0=cs, bit1=r11)` after instruction `i` in `v`, or `-1` on invalid control flow.
// local
[[nodiscard]] AlVal xa_be_x64_crf_live_out(auto v, auto i, auto n, auto lbl_m, auto live_in) {
  const auto ins = al_vec_ref(v, i);
  const auto op = al_head(ins);
  const auto next = al_fx_add(i, int64_t{1});
  if (op == int64_t{21}) {
    return int64_t{0};
  } else if ((op == int64_t{9}) && al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
    return int64_t{0};
  } else if ((op == int64_t{7}) || (op == int64_t{8})) {
    const auto tgt = al_nth(int64_t{1}, ins);
    if (al_has(lbl_m, tgt)) {
      return al_vec_ref(live_in, al_get(lbl_m, tgt));
    } else if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
      return int64_t{0};
    } else {
      return int64_t{-1};
    }
  } else if ((op == int64_t{5}) || (op == int64_t{6})) {
    const auto tgt = al_nth(int64_t{2}, ins);
    const auto t_in = [&]() -> AlVal {
      if (al_has(lbl_m, tgt)) {
        return al_vec_ref(live_in, al_get(lbl_m, tgt));
      } else if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
        return int64_t{0};
      } else {
        return int64_t{-1};
      }
    }();
    if ((t_in < int64_t{0}) || (next >= n)) {
      return int64_t{-1};
    } else {
      return (al_vec_ref(live_in, next) | t_in);
    }
  } else if (next < n) {
    return al_vec_ref(live_in, next);
  } else if (op == int64_t{75}) {
    return int64_t{0};
  } else {
    return int64_t{-1};
  }
}

/// Backward fixed-point liveness sweep for `(cs, r11)` across `v[n-1..0]`; returns converged `live-in` or nil.
// local
// !unique: live_in: !i64-vec
[[nodiscard]] AlVal xa_be_x64_crf_lv_sweep(auto v, auto i, auto n, auto lbl_m, auto rw, std::vector<int64_t> live_in, auto iter, auto chg) {
  if (i < int64_t{0}) {
    if (!al_truthy(chg)) {
      return live_in;
    } else if (iter >= al_fx_add(n, int64_t{4})) {
      return nullptr;
    } else {
      return xa_be_x64_crf_lv_sweep(
        v,
        al_fx_sub(n, int64_t{1}),
        n,
        lbl_m,
        rw,
        live_in,
        al_fx_add(iter, int64_t{1}),
        nullptr
      );
    }
  } else {
    const auto ins = al_vec_ref(v, i);
    const auto op = al_head(ins);
    const auto next = al_fx_add(i, int64_t{1});
    const auto out = [&]() -> AlVal {
      if (op == int64_t{21}) {
        return int64_t{0};
      } else if ((op == int64_t{9}) && al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
        return int64_t{0};
      } else if ((op == int64_t{7}) || (op == int64_t{8})) {
        const auto tgt = al_nth(int64_t{1}, ins);
        if (al_has(lbl_m, tgt)) {
          return al_vec_ref(live_in, al_get(lbl_m, tgt));
        } else if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
          return int64_t{0};
        } else {
          return int64_t{-1};
        }
      } else if ((op == int64_t{5}) || (op == int64_t{6})) {
        const auto tgt = al_nth(int64_t{2}, ins);
        const auto t_in = [&]() -> AlVal {
          if (al_has(lbl_m, tgt)) {
            return al_vec_ref(live_in, al_get(lbl_m, tgt));
          } else if (al_truthy(xa_be_x64_noreturn_rt_p(tgt))) {
            return int64_t{0};
          } else {
            return int64_t{-1};
          }
        }();
        if ((t_in < int64_t{0}) || (next >= n)) {
          return int64_t{-1};
        } else {
          return (al_vec_ref(live_in, next) | t_in);
        }
      } else if (next < n) {
        return al_vec_ref(live_in, next);
      } else if (op == int64_t{75}) {
        return int64_t{0};
      } else {
        return int64_t{-1};
      }
    }();
    if (out < int64_t{0}) {
      return nullptr;
    } else {
      const auto m = al_vec_ref(rw, i);
      const auto rd = (((!((m & int64_t{1}) == int64_t{0})) ? int64_t{1} : int64_t{0}) | ((!((m & int64_t{8}) == int64_t{0})) ? int64_t{2} : int64_t{0}));
      const auto kl = (((!((m & int64_t{4}) == int64_t{0})) ? int64_t{1} : int64_t{0}) | ((!((m & int64_t{32}) == int64_t{0})) ? int64_t{2} : int64_t{0}));
      const auto nin = ((out & (kl ^ int64_t{3})) | rd);
      const auto old = al_vec_ref(live_in, i);
      if (nin == old) {
        return xa_be_x64_crf_lv_sweep(v, al_fx_sub(i, int64_t{1}), n, lbl_m, rw, live_in, iter, chg);
      } else {
        return xa_be_x64_crf_lv_sweep(
          v,
          al_fx_sub(i, int64_t{1}),
          n,
          lbl_m,
          rw,
          al_vec_set(live_in, i, nin),
          iter,
          true
        );
      }
    }
  }
}

/// Verify zero interference between `cs` and `r11` (and zero returning calls with `cs` live-out) across `v[i..n)`.
// local
[[nodiscard]] AlVal xa_be_x64_crf_no_conflict_p(auto v, auto i, auto n, auto lbl_m, auto rw, auto live_in) {
  if (i >= n) {
    return true;
  } else {
    const auto in = al_vec_ref(live_in, i);
    const auto out = xa_be_x64_crf_live_out(v, i, n, lbl_m, live_in);
    const auto m = al_vec_ref(rw, i);
    if ((out < int64_t{0}) ||
      (in == int64_t{3}) ||
      (out == int64_t{3}) ||
      ((!((m & int64_t{2}) == int64_t{0})) && (!((out & int64_t{2}) == int64_t{0}))) ||
      ((!((m & int64_t{16}) == int64_t{0})) && (!((out & int64_t{1}) == int64_t{0}))) ||
      ((!((m & int64_t{64}) == int64_t{0})) && (!((out & int64_t{1}) == int64_t{0})))) {
      return nullptr;
    } else {
      return xa_be_x64_crf_no_conflict_p(v, al_fx_add(i, int64_t{1}), n, lbl_m, rw, live_in);
    }
  }
}

/// Rewrite every body occurrence of `cs` to `r11` (11), keeping prologue save `(3 5 save-off cs)`, epilogue restore
/// `(2 cs 5 save-off)`, and frame push/pop `(18 5)` / `(19 5)` intact for `xa-be-x64-crf-rewrite`.
// local
[[nodiscard]] AlVal xa_be_x64_crf_subst_all(auto xs, auto cs, auto save_off, auto dup_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (((op == int64_t{3}) &&
        (al_nth(int64_t{1}, ins) == int64_t{5}) &&
        (al_nth(int64_t{2}, ins) == save_off) &&
        (al_nth(int64_t{3}, ins) == cs)) ||
      ((op == int64_t{2}) &&
        (al_nth(int64_t{1}, ins) == cs) &&
        (al_nth(int64_t{2}, ins) == int64_t{5}) &&
        (al_nth(int64_t{3}, ins) == save_off)) ||
      al_equal(ins, sexp(int64_t{18}, int64_t{5})) ||
      al_equal(ins, sexp(int64_t{19}, int64_t{5}))) {
      return xa_be_x64_crf_subst_all(al_tail(xs), cs, save_off, dup_m, al_cons(ins, acc));
    } else {
      const auto sr = xa_be_x64_fcs_subst_ins(ins, dup_m);
      if (al_truthy(al_head(sr))) {
        return xa_be_x64_crf_subst_all(al_tail(xs), cs, save_off, dup_m, al_cons(al_tail(sr), acc));
      } else {
        return nullptr;
      }
    }
  }
}

/// True when RFLAGS is dead (overwritten before any flag-reading op) in straight-line `xs` (up to `fuel` ops).
[[nodiscard]] AlVal xa_be_x64_pp_flags_dead_p(auto xs, int64_t fuel) {
  if (al_is_null(xs) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{9}) ||
      (op == int64_t{21}) ||
      (op == int64_t{10}) ||
      (op == int64_t{11}) ||
      (op == int64_t{12}) ||
      (op == int64_t{13}) ||
      (op == int64_t{22}) ||
      (op == int64_t{23}) ||
      (op == int64_t{24}) ||
      (op == int64_t{25}) ||
      (op == int64_t{26}) ||
      (op == int64_t{27}) ||
      (op == int64_t{28}) ||
      (op == int64_t{31}) ||
      (op == int64_t{32}) ||
      (op == int64_t{33}) ||
      (op == int64_t{163})) {
      return true;
    } else if ((op == int64_t{5}) ||
      (op == int64_t{6}) ||
      (op == int64_t{7}) ||
      (op == int64_t{8}) ||
      (op == int64_t{76}) ||
      (op == int64_t{140}) ||
      (op == int64_t{29}) ||
      (op == int64_t{30})) {
      return nullptr;
    } else if ((op == int64_t{0}) ||
      (op == int64_t{1}) ||
      (op == int64_t{2}) ||
      (op == int64_t{3}) ||
      (op == int64_t{4}) ||
      (op == int64_t{14}) ||
      (op == int64_t{38}) ||
      (op == int64_t{39}) ||
      (op == int64_t{40}) ||
      (op == int64_t{41}) ||
      (op == int64_t{42}) ||
      (op == int64_t{43}) ||
      (op == int64_t{44}) ||
      (op == int64_t{45}) ||
      (op == int64_t{51}) ||
      (op == int64_t{186}) ||
      (op == int64_t{191}) ||
      (op == int64_t{135}) ||
      (op == int64_t{136}) ||
      (op == int64_t{142}) ||
      (op == int64_t{143}) ||
      (op == int64_t{144}) ||
      (op == int64_t{148}) ||
      (op == int64_t{187}) ||
      (op == int64_t{188}) ||
      (op == int64_t{245}) ||
      (op == int64_t{246}) ||
      (op == int64_t{247}) ||
      (op == int64_t{248})) {
      return xa_be_x64_pp_flags_dead_p(al_tail(xs), al_fx_sub(fuel, int64_t{1}));
    } else {
      return nullptr;
    }
  }
}

/// Scan a framed `no-tc`+`noguard` body collecting callee-saved regs referenced outside exact save/restore slots.
// local
[[nodiscard]] AlVal xa_be_x64_framed_used_cs(auto xs, auto save_m, auto used) {
  if (al_is_null(xs)) {
    return used;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      al_has(save_m, al_nth(int64_t{1}, ins)) &&
      (al_get(save_m, al_nth(int64_t{1}, ins)) == al_nth(int64_t{3}, ins))) {
      return xa_be_x64_framed_used_cs(al_tail(xs), save_m, used);
    } else if (al_equal(ins, sexp(int64_t{1}, int64_t{4}, int64_t{5})) ||
      al_equal(ins, sexp(int64_t{19}, int64_t{5})) ||
      al_equal(ins, sexp(int64_t{18}, int64_t{5}))) {
      return xa_be_x64_framed_used_cs(al_tail(xs), save_m, used);
    } else {
      return xa_be_x64_framed_used_cs(al_tail(xs), save_m, (used | xa_be_x64_crf_ins_cs_mask(ins)));
    }
  }
}

/// Rewrite a callee-saved reg `cs` to `r11` (11) across `xs` when exact CFG liveness proves `cs` is never live on
/// entry, never live across a returning call, and never interferes with `r11`. Returns rewritten `xs` or nil.
// local
[[nodiscard]] AlVal xa_be_x64_crf_demote_one(auto xs, auto cs, auto save_off, [[maybe_unused]] auto _lt_m, [[maybe_unused]] auto _acc) {
  const auto v = xa_air_list_to_vec(xs);
  const auto n = al_len(v);
  const auto lbl_m = al_if((n <= int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_be_x64_crf_lbl_idx(v, int64_t{0}, n, AlMap{}); });
  const auto rw = al_if(al_is_null(lbl_m), [&]() { return nullptr; }, [&]() { return xa_be_x64_crf_fill_rw(v, int64_t{0}, n, cs, save_off, al_i64_vec_make(n, int64_t{0})); });
  const auto live_in = [&]() -> AlVal {
    if (al_is_null(rw)) {
      return nullptr;
    } else {
      return xa_be_x64_crf_lv_sweep(
        v,
        al_fx_sub(n, int64_t{1}),
        n,
        lbl_m,
        rw,
        al_i64_vec_make(n, int64_t{0}),
        int64_t{0},
        nullptr
      );
    }
  }();
  if ((!al_is_null(live_in)) &&
    (al_at_c<0>(live_in) == int64_t{0}) &&
    al_truthy(xa_be_x64_crf_no_conflict_p(v, int64_t{0}, n, lbl_m, rw, live_in))) {
    return xa_be_x64_crf_subst_all(xs, cs, save_off, al_put(AlMap{}, cs, int64_t{11}), nullptr);
  } else {
    return nullptr;
  }
}

/// Try to demote each callee-saved reg in `kept` to `r11` (eliminating `push`/`pop`); returns `(cons new-ir new-kept)`.
[[nodiscard]] AlVal xa_be_x64_crf_demote_loop(auto ir, auto kept, auto lt_m, auto acc_kept) {
  if (al_is_null(kept)) {
    return al_cons(ir, al_reverse(acc_kept));
  } else {
    const auto sv = al_head(kept);
    const auto dem = xa_be_x64_crf_demote_one(ir, al_tail(sv), al_head(sv), lt_m, nullptr);
    if (al_is_null(dem)) {
      return xa_be_x64_crf_demote_loop(ir, al_tail(kept), lt_m, al_cons(sv, acc_kept));
    } else {
      return xa_be_x64_crf_demote_loop(dem, al_tail(kept), lt_m, acc_kept);
    }
  }
}

/// Drop unused callee-saved saves/restores from a framed `no-tc`+`noguard` function and update its `(20 hdr)` tag.
// local
[[nodiscard]] AlVal xa_be_x64_framed_strip_cs(auto xs, auto drop_m, auto new_hdr, auto done_pro, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((!al_truthy(done_pro)) && (op == int64_t{20})) {
      return xa_be_x64_framed_strip_cs(
        al_tail(xs),
        drop_m,
        new_hdr,
        true,
        al_cons(al_list(int64_t{20}, new_hdr), acc)
      );
    } else if ((op == int64_t{3}) &&
      (al_nth(int64_t{1}, ins) == int64_t{5}) &&
      al_has(drop_m, al_nth(int64_t{3}, ins)) &&
      (al_get(drop_m, al_nth(int64_t{3}, ins)) == al_nth(int64_t{2}, ins))) {
      return xa_be_x64_framed_strip_cs(al_tail(xs), drop_m, new_hdr, done_pro, acc);
    } else if ((op == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      al_has(drop_m, al_nth(int64_t{1}, ins)) &&
      (al_get(drop_m, al_nth(int64_t{1}, ins)) == al_nth(int64_t{3}, ins))) {
      return xa_be_x64_framed_strip_cs(al_tail(xs), drop_m, new_hdr, done_pro, acc);
    } else {
      return xa_be_x64_framed_strip_cs(al_tail(xs), drop_m, new_hdr, done_pro, al_cons(ins, acc));
    }
  }
}

/// Build `cs -> off` map for unused saves (absent from `used-cs`) and `kept` `(reg-name . off)` pairs for hdr tag.
/// Names all 5 callee-saved GPRs (`rbx`, `r12`..`r15`) and returns nil if any kept register or `r12`/`r13` slot is unsupported.
// local
[[nodiscard]] AlVal xa_be_x64_framed_split_cs(auto saves, auto used_cs, auto drop_m, auto kept) {
  if (al_is_null(saves)) {
    return al_cons(drop_m, al_reverse(kept));
  } else {
    const auto sv = al_head(saves);
    const auto off = al_head(sv);
    const auto r = al_tail(sv);
    if ((used_cs & al_shl(int64_t{1}, r)) == int64_t{0}) {
      return xa_be_x64_framed_split_cs(al_tail(saves), used_cs, al_put(drop_m, r, off), kept);
    } else {
      const auto rn = [&]() -> AlVal {
        if (r == int64_t{3}) {
          return "rbx";
        } else if (r == int64_t{12}) {
          return "r12";
        } else if (r == int64_t{13}) {
          return "r13";
        } else if (r == int64_t{14}) {
          return "r14";
        } else if (r == int64_t{15}) {
          return "r15";
        } else {
          return nullptr;
        }
      }();
      const auto q = al_shr(al_fx_sub(int64_t{0}, off), int64_t{3});
      if (al_is_null(rn) ||
        (((r == int64_t{12}) || (r == int64_t{13})) &&
          ((!((off & int64_t{7}) == int64_t{0})) || (q < int64_t{2}) || (q > int64_t{6})))) {
        return nullptr;
      } else {
        return xa_be_x64_framed_split_cs(
          al_tail(saves),
          used_cs,
          drop_m,
          al_cons(al_cons(rn, off), kept)
        );
      }
    }
  }
}

/// Trim unused callee-saved saves/restores in a framed `no-tc`+`noguard` function (when `crf` could not fire).
[[nodiscard]] AlVal xa_be_x64_trim_framed_cs(auto ir) {
  const auto sp = xa_be_x64_fcs_split_pro(ir, nullptr);
  if (al_is_null(sp)) {
    return ir;
  } else {
    const auto saves = al_nth(int64_t{1}, sp);
    const auto sm = al_head(xa_be_x64_fcs_save_maps(saves, AlMap{}, AlMap{}));
    const auto used = xa_be_x64_framed_used_cs(al_nth(int64_t{2}, sp), sm, int64_t{0});
    const auto sd = xa_be_x64_framed_split_cs(saves, used, AlMap{}, nullptr);
    if (al_is_null(sd) || (al_len(al_head(sd)) == int64_t{0})) {
      return ir;
    } else {
      return xa_be_x64_framed_strip_cs(
        ir,
        al_head(sd),
        xa_be_x64_nhr_hdr_tag(al_tail(sd)),
        nullptr,
        nullptr
      );
    }
  }
}

/// True when GPR `r` (non-callee-saved caller reg) is dead at label `lbl`: the target returns a constant
/// (`mov r0, imm` / `xor r0, r0`) after optional callee-saved pops (`19`), `add rsp` (`11 4`), or rbp epilogue.
[[nodiscard]] AlVal xa_be_x64_pp_dead_at_lbl_p(auto r, auto lbl, auto lt_m, auto single_ret_p) {
  const auto tail = al_get(lt_m, lbl);
  if (al_is_null(tail) ||
    (r == int64_t{3}) ||
    (r == int64_t{4}) ||
    (r == int64_t{5}) ||
    (r == int64_t{12}) ||
    (r == int64_t{13}) ||
    (r == int64_t{14}) ||
    (r == int64_t{15})) {
    return nullptr;
  } else {
    return xa_be_x64_pp_const_ret_p(r, tail, int64_t{12}, single_ret_p);
  }
}

/// True when GPR `r` is a caller-saved scratch register never used as a SysV argument (only rax=0, r10=10, r11=11).
// local
[[nodiscard]] AlVal xa_be_x64_pp_non_arg_p(auto r) {
  return ((r == int64_t{0}) || (r == int64_t{10}) || (r == int64_t{11}));
}

/// Walk up to `fuel` instructions at a target checking that `r` is never read before `ret` or an overwrite of `r`.
[[nodiscard]] AlVal xa_be_x64_pp_const_ret_p(auto r, auto xs, int64_t fuel, auto single_ret_p) {
  if (al_is_null(xs) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if (op == int64_t{21}) {
      if (al_truthy(single_ret_p)) {
        return (!(r == int64_t{0}));
      } else {
        return ((r == int64_t{10}) || (r == int64_t{11}));
      }
    } else if (((op == int64_t{7}) || (op == int64_t{9})) &&
      al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
      return xa_be_x64_pp_non_arg_p(r);
    } else if ((op == int64_t{4}) && (al_head(al_tail(ins)) == r)) {
      return true;
    } else if (((op == int64_t{27}) || (op == int64_t{163})) &&
      (al_head(al_tail(ins)) == r) &&
      (al_nth(int64_t{2}, ins) == r)) {
      return true;
    } else if ((op == int64_t{4}) ||
      (((op == int64_t{27}) || (op == int64_t{163})) &&
        (al_head(al_tail(ins)) == al_nth(int64_t{2}, ins)))) {
      return xa_be_x64_pp_const_ret_p(r, al_tail(xs), al_fx_sub(fuel, int64_t{1}), single_ret_p);
    } else if ((op == int64_t{2}) &&
      (al_nth(int64_t{2}, ins) == int64_t{5}) &&
      (!(al_head(al_tail(ins)) == r))) {
      return xa_be_x64_pp_const_ret_p(r, al_tail(xs), al_fx_sub(fuel, int64_t{1}), single_ret_p);
    } else if ((op == int64_t{33}) && (!(al_head(al_tail(ins)) == r))) {
      return xa_be_x64_pp_const_ret_p(r, al_tail(xs), al_fx_sub(fuel, int64_t{1}), single_ret_p);
    } else if ((op == int64_t{190}) &&
      (!(al_nth(int64_t{1}, ins) == r)) &&
      (!(al_nth(int64_t{2}, ins) == r)) &&
      (!(al_nth(int64_t{3}, ins) == r))) {
      return xa_be_x64_pp_const_ret_p(r, al_tail(xs), al_fx_sub(fuel, int64_t{1}), single_ret_p);
    } else if (al_equal(ins, sexp(int64_t{1}, int64_t{4}, int64_t{5})) ||
      (op == int64_t{19}) ||
      ((op == int64_t{11}) && (al_head(al_tail(ins)) == int64_t{4}))) {
      return xa_be_x64_pp_const_ret_p(r, al_tail(xs), al_fx_sub(fuel, int64_t{1}), single_ret_p);
    } else {
      return nullptr;
    }
  }
}

/// True when the first non-label instruction at label `lbl` in `lt-m` immediately overwrites GPR `a` without reading it.
[[nodiscard]] AlVal xa_be_x64_pp_lbl_overwrites_p(auto a, auto lbl, auto lt_m) {
  return xa_be_x64_pp_first_ow_p(a, al_get(lt_m, lbl), int64_t{4});
}

/// Walk up to `fuel` leading labels/NOPs checking if the first real instruction overwrites `a` without reading `a`.
/// Single-base `[base+disp]` ops (`2, 14, 135`) check `base=(nth 2)`; indexed ops (`40, 42, 44, 120, 148, 187`) check both `base` and `idx`.
// local
[[nodiscard]] AlVal xa_be_x64_pp_first_ow_p(auto a, auto xs, int64_t fuel) {
  if (al_is_null(xs) || (fuel <= int64_t{0})) {
    return nullptr;
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    if ((op == int64_t{0}) || (op == int64_t{51}) || (op == int64_t{191})) {
      return xa_be_x64_pp_first_ow_p(a, al_tail(xs), al_fx_sub(fuel, int64_t{1}));
    } else if ((op == int64_t{4}) && (al_head(al_tail(ins)) == a)) {
      return true;
    } else if (((op == int64_t{27}) || (op == int64_t{163})) &&
      (al_head(al_tail(ins)) == a) &&
      (al_nth(int64_t{2}, ins) == a)) {
      return true;
    } else if (((op == int64_t{1}) ||
        (op == int64_t{2}) ||
        (op == int64_t{14}) ||
        (op == int64_t{38}) ||
        (op == int64_t{135}) ||
        (op == int64_t{143}) ||
        (op == int64_t{245})) &&
      (al_head(al_tail(ins)) == a) &&
      (!(al_nth(int64_t{2}, ins) == a))) {
      return true;
    } else if (((op == int64_t{40}) ||
        (op == int64_t{42}) ||
        (op == int64_t{44}) ||
        (op == int64_t{120}) ||
        (op == int64_t{148}) ||
        (op == int64_t{187}) ||
        (op == int64_t{246}) ||
        (op == int64_t{247})) &&
      (al_head(al_tail(ins)) == a) &&
      (!(al_nth(int64_t{2}, ins) == a)) &&
      (!(al_nth(int64_t{3}, ins) == a))) {
      return true;
    } else {
      return nullptr;
    }
  }
}

/// Tail-recursive worklist proving GPR `a` is overwritten before any read along every `(xs . fuel)` branch path.
/// At `ret` (21) `r10`/`r11` are always dead; volatile non-return GPRs (`rcx,rdx,r8,r9`) are dead only when `single-ret-p` is true.
// local
[[nodiscard]] AlVal xa_be_x64_pp_ow_work(auto a, auto work, auto lt_m, auto single_ret_p) {
  if (al_is_null(work)) {
    return true;
  } else {
    const auto item = al_head(work);
    const auto xs = al_head(item);
    const auto fuel = al_tail(item);
    const auto rest_w = al_tail(work);
    if (al_is_null(xs) || (fuel <= int64_t{0})) {
      return nullptr;
    } else {
      const auto ins = al_head(xs);
      const auto op = al_head(ins);
      if ((op == int64_t{0}) || (op == int64_t{51}) || (op == int64_t{191}) || (op == int64_t{186})) {
        return xa_be_x64_pp_ow_work(
          a,
          al_cons(al_cons(al_tail(xs), al_fx_sub(fuel, int64_t{1})), rest_w),
          lt_m,
          single_ret_p
        );
      } else if (op == int64_t{21}) {
        if ((a == int64_t{10}) ||
          (a == int64_t{11}) ||
          (al_truthy(single_ret_p) &&
            ((a == int64_t{1}) || (a == int64_t{2}) || (a == int64_t{8}) || (a == int64_t{9})))) {
          return xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p);
        } else {
          return nullptr;
        }
      } else if (((op == int64_t{7}) || (op == int64_t{9})) &&
        al_truthy(xa_be_x64_noreturn_rt_p(al_nth(int64_t{1}, ins)))) {
        if (al_truthy(xa_be_x64_pp_non_arg_p(a))) {
          return xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p);
        } else {
          return nullptr;
        }
      } else if (((op == int64_t{7}) || (op == int64_t{8})) && al_has(lt_m, al_nth(int64_t{1}, ins))) {
        return xa_be_x64_pp_ow_work(
          a,
          al_cons(al_cons(al_get(lt_m, al_nth(int64_t{1}, ins)), al_fx_sub(fuel, int64_t{1})), rest_w),
          lt_m,
          single_ret_p
        );
      } else if ((((op == int64_t{1}) ||
            (op == int64_t{2}) ||
            (op == int64_t{14}) ||
            (op == int64_t{38}) ||
            (op == int64_t{135}) ||
            (op == int64_t{143}) ||
            (op == int64_t{245})) &&
          (al_head(al_tail(ins)) == a) &&
          (!(al_nth(int64_t{2}, ins) == a))) ||
        (((op == int64_t{40}) ||
            (op == int64_t{42}) ||
            (op == int64_t{44}) ||
            (op == int64_t{120}) ||
            (op == int64_t{148}) ||
            (op == int64_t{187}) ||
            (op == int64_t{246}) ||
            (op == int64_t{247})) &&
          (al_head(al_tail(ins)) == a) &&
          (!(al_nth(int64_t{2}, ins) == a)) &&
          (!(al_nth(int64_t{3}, ins) == a))) ||
        ((op == int64_t{4}) && (al_head(al_tail(ins)) == a)) ||
        (((op == int64_t{27}) || (op == int64_t{163})) &&
          (al_head(al_tail(ins)) == a) &&
          (al_nth(int64_t{2}, ins) == a))) {
        return xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p);
      } else if ((((op == int64_t{1}) ||
            (op == int64_t{2}) ||
            (op == int64_t{14}) ||
            (op == int64_t{38}) ||
            (op == int64_t{135}) ||
            (op == int64_t{143}) ||
            (op == int64_t{245})) &&
          (!(al_head(al_tail(ins)) == a)) &&
          (!(al_nth(int64_t{2}, ins) == a))) ||
        (((op == int64_t{40}) ||
            (op == int64_t{42}) ||
            (op == int64_t{44}) ||
            (op == int64_t{120}) ||
            (op == int64_t{148}) ||
            (op == int64_t{187}) ||
            (op == int64_t{246}) ||
            (op == int64_t{247})) &&
          (!(al_head(al_tail(ins)) == a)) &&
          (!(al_nth(int64_t{2}, ins) == a)) &&
          (!(al_nth(int64_t{3}, ins) == a))) ||
        (((op == int64_t{4}) ||
            (op == int64_t{10}) ||
            (op == int64_t{11}) ||
            (op == int64_t{12}) ||
            (op == int64_t{13}) ||
            (op == int64_t{31}) ||
            (op == int64_t{32}) ||
            (op == int64_t{33}) ||
            (op == int64_t{34}) ||
            (op == int64_t{35}) ||
            (op == int64_t{36}) ||
            (op == int64_t{61}) ||
            (op == int64_t{62}) ||
            (op == int64_t{137}) ||
            (op == int64_t{138}) ||
            (op == int64_t{207}) ||
            (op == int64_t{141}) ||
            (op == int64_t{142}) ||
            (op == int64_t{183})) &&
          (!(al_head(al_tail(ins)) == a))) ||
        ((op == int64_t{140}) && (!(al_nth(int64_t{2}, ins) == a))) ||
        (((op == int64_t{22}) ||
            (op == int64_t{25}) ||
            (op == int64_t{26}) ||
            (op == int64_t{27}) ||
            (op == int64_t{23}) ||
            (op == int64_t{24}) ||
            (op == int64_t{28}) ||
            (op == int64_t{163})) &&
          (!(al_head(al_tail(ins)) == a)) &&
          (!(al_nth(int64_t{2}, ins) == a))) ||
        (((op == int64_t{3}) || (op == int64_t{39}) || (op == int64_t{136}) || (op == int64_t{144})) &&
          (!(al_head(al_tail(ins)) == a)) &&
          (!(al_nth(int64_t{3}, ins) == a))) ||
        (((op == int64_t{188}) || (op == int64_t{190}) || (op == int64_t{248})) &&
          (!(al_nth(int64_t{1}, ins) == a)) &&
          (!(al_nth(int64_t{2}, ins) == a)) &&
          (!(al_nth(int64_t{3}, ins) == a))) ||
        ((op == int64_t{77}) &&
          (!(al_head(al_tail(ins)) == a)) &&
          (!(al_nth(int64_t{2}, ins) == a)))) {
        return xa_be_x64_pp_ow_work(
          a,
          al_cons(al_cons(al_tail(xs), al_fx_sub(fuel, int64_t{1})), rest_w),
          lt_m,
          single_ret_p
        );
      } else if ((op == int64_t{5}) || (op == int64_t{6})) {
        const auto tgt = al_nth(int64_t{2}, ins);
        if (al_truthy(xa_be_x64_pp_dead_at_lbl_p(a, tgt, lt_m, single_ret_p)) ||
          al_truthy(xa_be_x64_pp_lbl_overwrites_p(a, tgt, lt_m))) {
          return xa_be_x64_pp_ow_work(
            a,
            al_cons(al_cons(al_tail(xs), al_fx_sub(fuel, int64_t{1})), rest_w),
            lt_m,
            single_ret_p
          );
        } else if ((fuel > int64_t{12}) && al_has(lt_m, tgt)) {
          return xa_be_x64_pp_ow_work(
            a,
            al_cons(al_cons(al_tail(xs), al_fx_sub(fuel, int64_t{1})), al_cons(al_cons(al_get(lt_m, tgt), al_fx_sub(fuel, int64_t{12})), rest_w)),
            lt_m,
            single_ret_p
          );
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }
  }
}

/// True when `xs` overwrites GPR `a` without reading it (conservative: only `r10`/`r11` dead at `ret`).
[[nodiscard]] AlVal xa_be_x64_pp_overwrites_soon_p(auto a, auto xs, auto lt_m, int64_t fuel) {
  return xa_be_x64_pp_ow_work(a, al_list(al_cons(xs, fuel)), lt_m, nullptr);
}

/// Single-return-aware variant: treats volatile non-return GPRs (`rcx,rdx,r8,r9`) as dead at `ret` only when `single-ret-p` is true.
[[nodiscard]] AlVal xa_be_x64_pp_overwrites_soon_sr_p(auto a, auto xs, auto lt_m, int64_t fuel, auto single_ret_p) {
  return xa_be_x64_pp_ow_work(a, al_list(al_cons(xs, fuel)), lt_m, single_ret_p);
}

/// True when `r` is dead at branch target `lbl` (either returning a constant or overwritten before any read).
[[nodiscard]] AlVal xa_be_x64_pp_dead_at_tgt_p(auto r, auto lbl, auto lt_m, auto single_ret_p) {
  return al_or(
    xa_be_x64_pp_dead_at_lbl_p(r, lbl, lt_m, single_ret_p),
    [&]() -> AlVal {
      return al_or(
        xa_be_x64_pp_lbl_overwrites_p(r, lbl, lt_m),
        [&]() -> AlVal {
          return xa_be_x64_pp_overwrites_soon_sr_p(r, al_get(lt_m, lbl), lt_m, int64_t{36}, single_ret_p);
        }
      );
    }
  );
}

/// Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 16B constant pool entry matching `(lo, hi)`
/// whose label carries prefix `pfx` (`"xbx_dfk_"` or `"xbx_vb16_"`), returning the existing label or nil.
// local
[[nodiscard]] AlVal xa_be_x64_find_fp_pool_lbl(auto xs, auto lo, auto hi, auto pfx, auto lim) {
  if (al_is_null(xs) || (lim <= int64_t{0})) {
    return nullptr;
  } else {
    const auto d0 = al_head(xs);
    const auto r1 = al_tail(xs);
    if (al_is_pair(d0) &&
      al_eq(al_head(d0), int64_t{46}) &&
      al_equal(al_head(al_tail(d0)), hi) &&
      al_is_pair(r1) &&
      al_is_pair(al_head(r1)) &&
      al_eq(al_head(al_head(r1)), int64_t{46}) &&
      al_equal(al_head(al_tail(al_head(r1))), lo)) {
      const auto r2 = al_tail(r1);
      if (al_is_pair(r2) &&
        al_is_pair(al_head(r2)) &&
        al_eq(al_head(al_head(r2)), int64_t{0}) &&
        al_is_str(al_head(al_tail(al_head(r2)))) &&
        al_truthy([&]() -> AlVal {
          const auto p = al_string_find(al_head(al_tail(al_head(r2))), pfx, int64_t{0});
          return (al_is_int(p) && (p >= int64_t{0}));
        }()) &&
        al_is_pair(al_tail(r2)) &&
        al_equal(al_head(al_tail(r2)), sexp(int64_t{50}))) {
        return al_head(al_tail(al_head(r2)));
      } else {
        return xa_be_x64_find_fp_pool_lbl(r1, lo, hi, pfx, al_fx_sub(lim, int64_t{1}));
      }
    } else {
      return xa_be_x64_find_fp_pool_lbl(r1, lo, hi, pfx, al_fx_sub(lim, int64_t{1}));
    }
  }
}

/// Load a deduplicated 16-byte static data constant `(lo, hi)` into `xreg` via RIP-relative `movdqu` (op 180),
/// reusing any matching `pfx` pool slot already emitted in `cmod`.
[[nodiscard]] AlVal xa_be_x64_emit_pool_v16_load(auto lo, auto hi, auto pfx, auto xreg, auto st) {
  const auto hit = xa_be_x64_find_fp_pool_lbl(
    xa_cmod_xcmdata(al_nth(int64_t{2}, st)),
    lo,
    hi,
    pfx,
    int64_t{512}
  );
  if (!al_is_null(hit)) {
    return xa_be_x64_emit(al_list(int64_t{180}, xreg, hit), st);
  } else {
    const auto lp = xa_be_x64_new_data_lbl(pfx, st);
    const auto lbl = al_head(lp);
    const auto st1 = al_tail(lp);
    const auto cm1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_nth(int64_t{2}, st1);
      [[maybe_unused]] const auto _x_th_2 = xa_cmod_emit_data(al_list(int64_t{50}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_cmod_emit_data(al_list(int64_t{0}, lbl), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_cmod_emit_data(al_list(int64_t{46}, lo), _x_th_3);
      return xa_cmod_emit_data(al_list(int64_t{46}, hi), _x_th_4);
    }();
    return xa_be_x64_emit(
      al_list(int64_t{180}, xreg, lbl),
      al_list(al_nth(int64_t{0}, st1), al_nth(int64_t{1}, st1), cm1)
    );
  }
}

/// Materialize 64-bit IEEE-754 bits into `xreg`: `pxor` for +0.0 (never -0.0), else deduplicated RIP-relative `movdqu`.
[[nodiscard]] AlVal xa_be_x64_emit_f64_bits_xmm(auto bits, auto xreg, auto st) {
  if (al_equal(bits, int64_t{0})) {
    return xa_be_x64_emit(al_list(int64_t{168}, xreg, xreg), st);
  } else {
    return xa_be_x64_emit_pool_v16_load(bits, int64_t{0}, "xbx_dfk_", xreg, st);
  }
}

/// Load an AIR operand into `xreg`, pooling `imm-f` constants via `xa-be-x64-emit-f64-bits-xmm` and narrowing to f32
/// via `cvtsd2ss` when `ety` is `"f32"` (skipping `cvtsd2ss` for +0.0).
[[nodiscard]] AlVal xa_be_x64_load_op_xmm_pooled(auto op, auto ety, auto xreg, auto loc_map, auto vmap, auto fr, auto data_map, auto st) {
  if (al_eq(xa_air_v_op_tag(op), al_sym("imm-f"))) {
    const auto bits = xa_be_a64_imm_f_bits(xa_air_v_op_arg1(op));
    if (al_equal(bits, int64_t{0})) {
      return xa_be_x64_emit(al_list(int64_t{168}, xreg, xreg), st);
    } else {
      const auto st1 = xa_be_x64_emit_pool_v16_load(bits, int64_t{0}, "xbx_dfk_", xreg, st);
      if (al_equal(ety, "f32")) {
        return xa_be_x64_emit(al_list(int64_t{117}, xreg, xreg), st1);
      } else {
        return st1;
      }
    }
  } else {
    const auto st1 = xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st);
    if (al_equal(ety, "f32") && (!(al_eq(xa_air_v_op_tag(op), al_sym("var"))))) {
      return xa_be_x64_emit(al_list(int64_t{117}, xreg, xreg), st1);
    } else {
      return st1;
    }
  }
}

