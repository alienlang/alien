// [Alien pure view (cpp) | 56 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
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
template <typename T> inline bool al_is_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }
  else if constexpr (requires { x.is_f64(); }) return x.is_f64();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;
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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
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

[[nodiscard]] AlVal xa_be_a64_nhr_st_find(auto funcs, auto nm);

/// Encode an f64 bit pattern as the 8-bit VFP immediate of `fmov Dd, #imm`, or return -1 when it is not representable
/// (the low 48 bits must be zero and the exponent must be `!b:bbbbbbbb:cd`).
[[nodiscard]] AlVal xa_be_a64_fmov_imm8(auto bits) {
  const auto cs = xa_be_a64_u64_chunks(bits);
  const auto w3 = al_nth(int64_t{3}, cs);
  if (!((al_nth(int64_t{0}, cs) == int64_t{0}) &&
    (al_nth(int64_t{1}, cs) == int64_t{0}) &&
    (al_nth(int64_t{2}, cs) == int64_t{0}))) {
    return int64_t{-1};
  } else {
    const auto b = (al_shr(w3, int64_t{13}) & int64_t{1});
    const auto mid = (al_shr(w3, int64_t{6}) & int64_t{255});
    const auto nb = (al_shr(w3, int64_t{14}) & int64_t{1});
    if ((mid == ((b == int64_t{1}) ? int64_t{255} : int64_t{0})) &&
      (nb == al_fx_sub(int64_t{1}, b))) {
      return (al_shl(al_shr(w3, int64_t{15}), int64_t{7}) | (al_shl(b, int64_t{6}) | (al_shl((al_shr(w3, int64_t{4}) & int64_t{3}), int64_t{4}) | (w3 & int64_t{15}))));
    } else {
      return int64_t{-1};
    }
  }
}

/// Decode the raw IEEE-754 bit pattern of an `imm-f` AIR operand payload (special names, `#x` hex, or decimal).
[[nodiscard]] AlVal xa_be_a64_imm_f_bits(auto a1) {
  const auto spbits = xa_be_a64_float_special_bits(a1);
  if (!al_is_null(spbits)) {
    return spbits;
  } else if (al_truthy(xa_air_hex_imm_p(a1))) {
    return xa_be_a64_parse_hex_i64(a1);
  } else {
    return xa_be_a64_f64_to_bits(al_f64(a1));
  }
}

/// Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 8B `xba_dfk_` pool entry matching `bits`.
// local
[[nodiscard]] AlVal xa_be_a64_find_f64_pool_lbl(auto xs, auto bits, auto lim) {
  if (al_is_null(xs) || (lim <= int64_t{0})) {
    return nullptr;
  } else {
    const auto d0 = al_head(xs);
    const auto r1 = al_tail(xs);
    if (al_is_pair(d0) &&
      al_eq(al_head(d0), int64_t{46}) &&
      al_equal(al_head(al_tail(d0)), bits) &&
      al_is_pair(r1) &&
      al_is_pair(al_head(r1)) &&
      al_eq(al_head(al_head(r1)), int64_t{0}) &&
      al_is_str(al_head(al_tail(al_head(r1)))) &&
      al_truthy([&]() -> AlVal {
        const auto p = al_string_find(al_head(al_tail(al_head(r1))), "xba_dfk_", int64_t{0});
        return (al_is_int(p) && (p >= int64_t{0}));
      }()) &&
      al_is_pair(al_tail(r1)) &&
      al_equal(al_head(al_tail(r1)), sexp(int64_t{50}))) {
      return al_head(al_tail(al_head(r1)));
    } else {
      return xa_be_a64_find_f64_pool_lbl(r1, bits, al_fx_sub(lim, int64_t{1}));
    }
  }
}

/// Materialize f64 bits into FPR `freg` with the shortest sequence: `movi` for +0.0, one `fmov #imm8`, a deduplicated
/// data-pool `adrp`+`add`+`ldr d` through GPR `tmp` when move-wide needs >= 3 insns, else move-wide + `fmov`.
[[nodiscard]] AlVal xa_be_a64_emit_f64_bits_fpr(auto bits, auto freg, auto tmp, auto st) {
  const auto imm8 = xa_be_a64_fmov_imm8(bits);
  if (al_equal(bits, int64_t{0})) {
    return xa_be_a64_emit(al_list(al_sym("v-movi0"), freg), st);
  } else if (imm8 >= int64_t{0}) {
    return xa_be_a64_emit(al_list(al_sym("fmov-di"), freg, imm8), st);
  } else if (xa_list_len(xa_be_a64_emit_imm64_onto(tmp, bits, nullptr)) >= int64_t{3}) {
    const auto hit = xa_be_a64_find_f64_pool_lbl(xa_cmod_xcmdata(al_nth(int64_t{2}, st)), bits, int64_t{512});
    if (!al_is_null(hit)) {
      [[maybe_unused]] const auto _x_th_1 = st;
      [[maybe_unused]] const auto _x_th_2 = xa_be_a64_emit(al_list(al_sym("adr-lbl"), tmp, hit), _x_th_1);
      return xa_be_a64_emit_load_off(al_sym("d"), freg, tmp, int64_t{0}, int64_t{17}, _x_th_2);
    } else {
      const auto lp = xa_be_a64_new_data_lbl("xba_dfk_", st);
      const auto lbl = al_head(lp);
      const auto st1 = al_tail(lp);
      const auto cm1 = [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = al_nth(int64_t{2}, st1);
        [[maybe_unused]] const auto _x_th_2 = xa_cmod_emit_data(al_list(int64_t{50}), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_cmod_emit_data(al_list(int64_t{0}, lbl), _x_th_2);
        return xa_cmod_emit_data(al_list(int64_t{46}, bits), _x_th_3);
      }();
      [[maybe_unused]] const auto _x_th_1 = al_list(al_nth(int64_t{0}, st1), al_nth(int64_t{1}, st1), cm1);
      [[maybe_unused]] const auto _x_th_2 = xa_be_a64_emit(al_list(al_sym("adr-lbl"), tmp, lbl), _x_th_1);
      return xa_be_a64_emit_load_off(al_sym("d"), freg, tmp, int64_t{0}, int64_t{17}, _x_th_2);
    }
  } else {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_a64_emit_imm64(tmp, bits, _x_th_1);
    return xa_be_a64_emit(al_list(al_sym("fmov-dx"), freg, tmp), _x_th_2);
  }
}

/// Load a constant AIR operand into FPR `freg`: `imm-f` payloads use `xa-be-a64-emit-f64-bits-fpr`, every other constant
/// keeps the GPR staging through `tmp` + `fmov`.
[[nodiscard]] AlVal xa_be_a64_load_const_fpr(auto op, auto freg, auto tmp, auto data_map, auto st) {
  if (al_eq(xa_air_v_op_tag(op), al_sym("imm-f"))) {
    return xa_be_a64_emit_f64_bits_fpr(xa_be_a64_imm_f_bits(xa_air_v_op_arg1(op)), freg, tmp, st);
  } else {
    [[maybe_unused]] const auto _x_th_1 = st;
    [[maybe_unused]] const auto _x_th_2 = xa_be_a64_load_const_reg(op, tmp, nullptr, data_map, _x_th_1);
    return xa_be_a64_emit(al_list(al_sym("fmov-dx"), freg, tmp), _x_th_2);
  }
}

/// True when `l.bitcast` of constant `op` into f64 location `xloc` can use the FPR constant forms: the destination is an
/// FPR and the operand is raw integer bits (`imm-i`) or an `imm-f` literal.
[[nodiscard]] AlVal xa_be_a64_f64_imm_to_fpr_p(auto xloc, auto op) {
  const auto tag = xa_air_v_op_tag(op);
  const auto a1 = xa_air_v_op_arg1(op);
  return ((xa_be_a64_op_fpr_id(xloc) >= int64_t{0}) &&
    ((al_eq(tag, al_sym("imm-i")) && al_is_int(a1) && (!al_is_f64(a1))) ||
      al_eq(tag, al_sym("imm-f"))));
}

/// Materialize the constant f64 operand `op` straight into the FPR named by `xloc` (staging through `x16` if needed).
[[nodiscard]] AlVal xa_be_a64_emit_f64_imm_to_fpr(auto xloc, auto op, auto st) {
  const auto a1 = xa_air_v_op_arg1(op);
  const auto bits = al_if(al_eq(xa_air_v_op_tag(op), al_sym("imm-f")), [&]() { return xa_be_a64_imm_f_bits(a1); }, [&]() { return a1; });
  return xa_be_a64_emit_f64_bits_fpr(bits, xa_be_a64_op_fpr_id(xloc), int64_t{16}, st);
}

/// Audited runtime leaves allowed inside NHR code: GC-free per `xa-be-a64-rt-nogc-p`, never arena entry/exit, never the
/// variadic argv-staging ABI, and none of the helpers that read `hp`/`hl` or touch GC metadata.
[[nodiscard]] AlVal xa_be_a64_rt_nhr_p(auto callee) {
  return al_and(
    al_is_str(callee),
    [&]() -> AlVal {
      return al_and(
        xa_be_a64_rt_nogc_p(callee),
        [&]() -> AlVal {
          return ((!(al_string_eq_at(callee, int64_t{0}, "rt_arena_"))) &&
            (!al_truthy(xa_be_a64_rt_variadic_p(callee))) &&
            (!(al_equal(callee, "rt_rem_slot"))) &&
            (!(al_equal(callee, "rt_b_recv_stash_put"))) &&
            (!(al_equal(callee, "rt_ffi_memset"))) &&
            (!(al_equal(callee, "rt_fatal_str"))) &&
            (!(al_equal(callee, "rt_w1d_in_nursery"))) &&
            (!(al_equal(callee, "rt_w1d_vec_writable"))) &&
            (!(al_equal(callee, "rt_w1d_strbuf_writable"))) &&
            (!(al_equal(callee, "rt_b_fx_add"))) &&
            (!(al_equal(callee, "rt_b_fx_sub"))) &&
            (!(al_equal(callee, "rt_b_fx_mul"))) &&
            (!(al_equal(callee, "rt_b_fx_div"))) &&
            (!(al_equal(callee, "rt_b_fx_mod"))));
        }
      );
    }
  );
}

/// True for AIR-L `l.*` opcodes that may appear in NHR code (rejects allocation, GC polls, write barriers, syscalls,
/// frame/heap/limit register access, thread-context slots and any `l.arena*` op).
[[nodiscard]] AlVal xa_be_a64_nhr_l_op_ok_p(auto op) {
  return (!(al_equal(op, "l.alloc") ||
    al_equal(op, "l.alloc.fill") ||
    al_equal(op, "l.gc.poll") ||
    al_equal(op, "l.sys") ||
    al_equal(op, "l.store.wb") ||
    al_equal(op, "l.fp.get") ||
    al_equal(op, "l.hp.get") ||
    al_equal(op, "l.hp.set") ||
    al_equal(op, "l.hl.get") ||
    al_equal(op, "l.hl.set") ||
    al_equal(op, "l.tc.load") ||
    al_equal(op, "l.tc.store") ||
    al_string_eq_at(op, int64_t{0}, "l.arena")));
}

/// Classify one call for NHR analysis: `deps` (t = none yet, list = module callees) or nil when the call is not provable.
[[nodiscard]] AlVal xa_be_a64_nhr_call_deps(auto op, auto args, auto attrs, auto deps) {
  const auto callee = xa_air_v_callee_name(args);
  if (al_is_null(callee) ||
    (al_is_pair(attrs) && al_truthy(xa_air_v_has_attr_p(attrs, "safepoint")))) {
    return nullptr;
  } else if (al_truthy(xa_air_v_call_op_p(op))) {
    return al_cons(callee, al_if(al_eq(deps, true), [&]() { return nullptr; }, [&]() { return deps; }));
  } else if (al_truthy(xa_be_a64_rt_nhr_p(callee))) {
    return deps;
  } else {
    return nullptr;
  }
}

/// Scan one block's instructions for NHR eligibility, threading the dependency state (nil stops the scan).
[[nodiscard]] AlVal xa_be_a64_nhr_inst_deps(auto insts, auto i, auto n, auto deps) {
  if (al_is_null(deps) || (i >= n)) {
    return deps;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto d1 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "call.rt")) {
        return xa_be_a64_nhr_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps);
      } else if (al_equal(op, "h.const") || al_equal(op, "h.refine")) {
        return deps;
      } else if (al_string_eq_at(op, int64_t{0}, "v.")) {
        return deps;
      } else if (al_string_eq_at(op, int64_t{0}, "l.") && al_truthy(xa_be_a64_nhr_l_op_ok_p(op))) {
        return deps;
      } else {
        return nullptr;
      }
    }();
    return xa_be_a64_nhr_inst_deps(insts, al_fx_add(i, int64_t{1}), n, d1);
  }
}

/// Scan every block (handler blocks and user traps disqualify; tail calls count as call-graph edges).
[[nodiscard]] AlVal xa_be_a64_nhr_blk_deps(auto blocks, auto i, auto n, auto deps) {
  if (al_is_null(deps) || (i >= n)) {
    return deps;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, i);
    const auto tm = xa_air_blk_term(blk);
    const auto op = al_str(xa_air_term_op(tm));
    const auto args = xa_air_term_args(tm);
    const auto d1 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) {
        return nullptr;
      } else if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "tailcall.rt")) {
        return xa_be_a64_nhr_call_deps(op, args, xa_air_term_attrs(tm), deps);
      } else if (al_equal(op, "ret") ||
        al_equal(op, "jump") ||
        al_equal(op, "br") ||
        al_equal(op, "switch") ||
        al_equal(op, "unreachable")) {
        return deps;
      } else if (al_equal(op, "trap") &&
        al_is_pair(args) &&
        (!(al_equal(al_str(xa_air_v_op_arg1(al_head(args))), "user")))) {
        return deps;
      } else {
        return nullptr;
      }
    }();
    return xa_be_a64_nhr_blk_deps(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      xa_be_a64_nhr_inst_deps(
        xa_air_blk_insts(blk),
        int64_t{0},
        xa_air_v_ninsts(xa_air_blk_insts(blk)),
        d1
      )
    );
  }
}

/// Dependency state of one AIR-L function: t (leaf-like), a callee name list, or nil (not NHR).
[[nodiscard]] AlVal xa_be_a64_nhr_fn_deps(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  return xa_be_a64_nhr_blk_deps(blocks, int64_t{0}, xa_air_v_nblks(blocks), true);
}

/// Collect optimistic NHR candidates and their call-graph edges for greatest-fixpoint pruning.
[[nodiscard]] AlVal xa_be_a64_nhr_init(auto funcs, auto candidates, auto edges) {
  if (al_is_null(funcs)) {
    return al_cons(candidates, edges);
  } else {
    const auto fn = al_head(funcs);
    const auto nm = xa_air_fn_name(fn);
    const auto deps = xa_be_a64_nhr_fn_deps(fn);
    return xa_be_a64_nhr_init(
      al_tail(funcs),
      al_if(al_truthy(deps), [&]() { return al_put(candidates, nm, true); }, [&]() { return candidates; }),
      al_if(al_is_pair(deps), [&]() { return al_cons(al_cons(nm, deps), edges); }, [&]() { return edges; })
    );
  }
}

/// Prove transitive NHR over `funcs` (closed recursive cycles survive, calls leaving the set are pruned); returns the
/// name map or nil when no function qualifies.
[[nodiscard]] AlVal xa_be_a64_compute_nhr_fns(auto funcs) {
  const auto init = xa_be_a64_nhr_init(funcs, AlMap{}, nullptr);
  const auto m = xa_be_a64_sv_fixpoint(al_tail(init), al_head(init));
  if (al_len(m) == int64_t{0}) {
    return nullptr;
  } else {
    return m;
  }
}

/// True when every callee in `deps` is `self-nm` (self-recursion is the only call-graph edge a local check can close).
[[nodiscard]] AlVal xa_be_a64_nhr_all_self_p(auto deps, auto self_nm) {
  if (al_is_null(deps)) {
    return true;
  } else if (al_equal(al_head(deps), self_nm)) {
    return xa_be_a64_nhr_all_self_p(al_tail(deps), self_nm);
  } else {
    return nullptr;
  }
}

/// Single-function NHR check used without module facts: leaf, NHR-runtime-only, or purely self-recursive functions.
[[nodiscard]] AlVal xa_be_a64_fn_local_nhr_p(auto air_fn) {
  const auto deps = xa_be_a64_nhr_fn_deps(air_fn);
  if (al_is_null(deps)) {
    return nullptr;
  } else if (al_eq(deps, true)) {
    return true;
  } else {
    return xa_be_a64_nhr_all_self_p(deps, xa_air_fn_name(air_fn));
  }
}

/// Resolve the NHR callee map for compiling `air-fn`: nil when disabled (fast RA, sandbox), a module map as given, or for
/// `'local` the singleton self map when the function passes the local check.
[[nodiscard]] AlVal xa_be_a64_nhr_resolve(auto nhr, auto air_fn, auto cmod, auto fast_ra_p) {
  if (al_is_null(nhr) || al_truthy(fast_ra_p) || al_truthy(xa_cmod_sandbox_p(cmod))) {
    return nullptr;
  } else if (al_eq(nhr, al_sym("local"))) {
    if (al_truthy(xa_be_a64_fn_local_nhr_p(air_fn))) {
      return al_put(AlMap{}, xa_air_fn_name(air_fn), true);
    } else {
      return nullptr;
    }
  } else {
    return nhr;
  }
}

/// Module NHR map for user code compiled into `cmod` (nil for sandboxed modules, which keep every call a safepoint).
[[nodiscard]] AlVal xa_be_a64_user_nhr_fns(auto funcs, auto cmod) {
  if (al_truthy(xa_cmod_sandbox_p(cmod))) {
    return nullptr;
  } else {
    return xa_be_a64_compute_nhr_fns(funcs);
  }
}

/// Append no-heap-regs facts `nhr` as element 8 of each packed worker task list in vector `tasks` (unchanged when nil).
[[nodiscard]] AlVal xa_be_a64_par_tasks_add_nhr(auto tasks, auto i, auto n, auto nhr) {
  if (al_is_null(nhr) || (i >= n)) {
    return tasks;
  } else {
    return xa_be_a64_par_tasks_add_nhr(
      al_put(tasks, i, xa_append_fast(al_vec_ref(tasks, i), al_list(nhr))),
      al_fx_add(i, int64_t{1}),
      n,
      nhr
    );
  }
}

/// Clear the safepoint bit of a direct `call`/`call.u` MIR instruction whose callee is in `nhr-m` (no GC can run in the
/// callee, so live roots need no GC-visible home across it); every other instruction is returned unchanged.
[[nodiscard]] AlVal xa_be_a64_nhr_demote_call(auto mi, auto ins, auto op, auto c0, auto nhr_m) {
  if (al_is_null(nhr_m) ||
    (!(c0 == int64_t{99})) ||
    ((xa_air_ra_minst_flags(mi) & int64_t{1}) == int64_t{0}) ||
    (!(al_equal(op, "call") || al_equal(op, "call.u")))) {
    return mi;
  } else {
    const auto attrs = xa_air_inst_attrs(ins);
    const auto callee = xa_air_v_callee_name(xa_air_inst_args(ins));
    if ((!al_is_null(callee)) &&
      al_has(nhr_m, callee) &&
      (!(al_is_pair(attrs) && al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))))) {
      return al_put(mi, int64_t{4}, al_fx_sub(xa_air_ra_minst_flags(mi), int64_t{1}));
    } else {
      return mi;
    }
  }
}

/// True when `ins` neither reads nor writes NZCV nor touches GPR `r`, so a `cset r` may move across it.
[[nodiscard]] AlVal xa_be_a64_peep_cset_neutral_p(auto ins, auto r) {
  const auto xar_case_k = al_head(ins);
  if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("adr-ldr-x")) || al_equal(xar_case_k, al_sym("adr-lbl")) || al_equal(xar_case_k, al_sym("adr-lbl-add"))) {
    return (!(al_equal(al_nth(int64_t{1}, ins), r)));
  } else if (al_equal(xar_case_k, al_sym("mov-rr")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("neg-r")) || al_equal(xar_case_k, al_sym("mvn-r"))) {
    return ((!(al_equal(al_nth(int64_t{1}, ins), r))) && (!(al_equal(al_nth(int64_t{2}, ins), r))));
  } else {
    return nullptr;
  }
}

/// Scan up to `fuel` neutral insns after `cset r`; returns `(mids-rev . rest)` when `rest` starts with `cmp-i r 0`.
[[nodiscard]] AlVal xa_be_a64_peep_cset_sink_scan(auto xs, auto r, auto fuel, auto mids_rev) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_head(xs);
    return (al_eq(al_head(ins), al_sym("cmp-i")) &&
      al_equal(al_nth(int64_t{1}, ins), r) &&
      al_equal(al_nth(int64_t{2}, ins), int64_t{0}));
  }())) {
    if (al_is_null(mids_rev)) {
      return nullptr;
    } else {
      return al_cons(mids_rev, xs);
    }
  } else if (fuel <= int64_t{0}) {
    return nullptr;
  } else if (al_truthy(xa_be_a64_peep_cset_neutral_p(al_head(xs), r))) {
    return xa_be_a64_peep_cset_sink_scan(
      al_tail(xs),
      r,
      al_fx_sub(fuel, int64_t{1}),
      al_cons(al_head(xs), mids_rev)
    );
  } else {
    return nullptr;
  }
}

/// Forward loop sinking each `cset r cc` past flag/`r`-neutral moves so it lands next to its `cmp-i r 0` test.
[[nodiscard]] AlVal xa_be_a64_peep_pre_loop(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    if (al_eq(al_head(ins), al_sym("cset")) && al_is_pair(al_tail(xs))) {
      const auto m = xa_be_a64_peep_cset_sink_scan(al_tail(xs), al_nth(int64_t{1}, ins), int64_t{4}, nullptr);
      if (al_is_null(m)) {
        return xa_be_a64_peep_pre_loop(al_tail(xs), al_cons(ins, acc));
      } else {
        return xa_be_a64_peep_pre_loop(al_tail(m), al_cons(ins, xa_append_fast(al_head(m), acc)));
      }
    } else {
      return xa_be_a64_peep_pre_loop(al_tail(xs), al_cons(ins, acc));
    }
  }
}

/// True when `xs` contains an instruction with opcode `op` (zero-alloc prescan).
[[nodiscard]] AlVal xa_be_a64_peep_has_op_p(auto xs, auto op) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_eq(al_head(al_head(xs)), op)) {
    return true;
  } else {
    return xa_be_a64_peep_has_op_p(al_tail(xs), op);
  }
}

/// Pre-peephole pass: sinks `cset` next to its `cmp-i #0` so the backward fusion folds `cset; cmp; csel/b.cc` (bool
/// boxing of `fcmp` results). Returns `ir` itself when it contains no `cset`.
[[nodiscard]] AlVal xa_be_a64_peep_pre(auto ir) {
  if (al_truthy(xa_be_a64_peep_has_op_p(ir, al_sym("cset")))) {
    return xa_be_a64_peep_pre_loop(ir, nullptr);
  } else {
    return ir;
  }
}

/// True for the frame base registers whose slots are thread-private and never device memory (`x29`, `sp`).
[[nodiscard]] AlVal xa_be_a64_peep_frame_base_p(auto b) {
  return (al_equal(b, int64_t{29}) || al_equal(b, int64_t{31}));
}

/// Rewrite for `str/stur xR, [fb, off]; ldr/ldur xR2, [fb, off]`: `'drop` (R2 = R), a `mov-rr R2 R`, or nil (no match).
[[nodiscard]] AlVal xa_be_a64_peep_st_ld_rep(auto ins, auto ins1) {
  const auto op = al_head(ins);
  const auto op1 = al_head(ins1);
  if ((al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) &&
    (al_eq(op1, al_sym("ldr-x")) || al_eq(op1, al_sym("ldur-x"))) &&
    al_truthy(xa_be_a64_peep_frame_base_p(al_nth(int64_t{2}, ins))) &&
    al_equal(al_nth(int64_t{2}, ins), al_nth(int64_t{2}, ins1)) &&
    al_equal(al_nth(int64_t{3}, ins), al_nth(int64_t{3}, ins1)) &&
    al_is_int(al_nth(int64_t{1}, ins)) &&
    al_is_int(al_nth(int64_t{1}, ins1)) &&
    (al_nth(int64_t{1}, ins) < int64_t{29}) &&
    (al_nth(int64_t{1}, ins1) < int64_t{29})) {
    if (al_nth(int64_t{1}, ins) == al_nth(int64_t{1}, ins1)) {
      return al_sym("drop");
    } else {
      return al_list(al_sym("mov-rr"), al_nth(int64_t{1}, ins1), al_nth(int64_t{1}, ins));
    }
  } else {
    return nullptr;
  }
}

/// True when `mov-rr d s` is dead because the very next instruction overwrites all of `d` without reading it.
[[nodiscard]] AlVal xa_be_a64_peep_dead_mov_p(auto ins, auto ins1) {
  const auto d = al_nth(int64_t{1}, ins);
  const auto s = al_nth(int64_t{2}, ins);
  return al_and(
    al_is_int(d),
    [&]() -> AlVal {
      return al_and(
        al_is_int(s),
        [&]() -> AlVal {
          return al_and(
            (d < int64_t{29}),
            [&]() -> AlVal {
              return al_and((s < int64_t{31}), [&]() -> AlVal { return xa_be_a64_peep_kills_gpr_p(ins1, d); });
            }
          );
        }
      );
    }
  );
}

/// Rewrite `cmp-i r 0; b.eq/b.ne L` to `cbz/cbnz r L` (flags must be dead on fallthrough and at `L`), or return nil.
[[nodiscard]] AlVal xa_be_a64_peep_cmp0_br(auto ins, auto ins1, auto rest, auto flag_m) {
  if (al_eq(al_head(ins), al_sym("cmp-i")) &&
    al_equal(al_nth(int64_t{2}, ins), int64_t{0}) &&
    al_is_int(al_nth(int64_t{1}, ins)) &&
    (al_nth(int64_t{1}, ins) < int64_t{31}) &&
    al_eq(al_head(ins1), al_sym("bcond")) &&
    (al_equal(al_nth(int64_t{1}, ins1), "eq") || al_equal(al_nth(int64_t{1}, ins1), "ne")) &&
    al_truthy(xa_be_a64_peep_flags_dead_both_p(rest, al_nth(int64_t{2}, ins1), flag_m))) {
    return al_list(
      (al_equal(al_nth(int64_t{1}, ins1), "eq") ? al_sym("cbz") : al_sym("cbnz")),
      al_nth(int64_t{1}, ins),
      al_nth(int64_t{2}, ins1)
    );
  } else {
    return nullptr;
  }
}

/// Forward post-RA rewrite loop over the final IR (self/dead moves, frame reload forwarding, cbz/cbnz fusion).
[[nodiscard]] AlVal xa_be_a64_peep_post_loop(auto xs, auto flag_m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto op = al_head(ins);
    const auto rest = al_tail(xs);
    const auto ins1 = al_if(al_is_pair(rest), [&]() { return al_head(rest); }, [&]() { return nullptr; });
    if (al_eq(op, al_sym("mov-rr")) && al_equal(al_nth(int64_t{1}, ins), al_nth(int64_t{2}, ins))) {
      return xa_be_a64_peep_post_loop(rest, flag_m, acc);
    } else if (al_eq(op, al_sym("mov-rr")) &&
      al_is_pair(ins1) &&
      al_truthy(xa_be_a64_peep_dead_mov_p(ins, ins1))) {
      return xa_be_a64_peep_post_loop(rest, flag_m, acc);
    } else if (al_is_null(ins1)) {
      return xa_be_a64_peep_post_loop(rest, flag_m, al_cons(ins, acc));
    } else if (al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) {
      const auto rep = xa_be_a64_peep_st_ld_rep(ins, ins1);
      if (al_is_null(rep)) {
        return xa_be_a64_peep_post_loop(rest, flag_m, al_cons(ins, acc));
      } else if (al_eq(rep, al_sym("drop"))) {
        return xa_be_a64_peep_post_loop(al_tail(rest), flag_m, al_cons(ins, acc));
      } else {
        return xa_be_a64_peep_post_loop(al_tail(rest), flag_m, al_cons(rep, al_cons(ins, acc)));
      }
    } else if (al_eq(op, al_sym("cmp-i")) && (!al_is_null(flag_m))) {
      const auto fz = xa_be_a64_peep_cmp0_br(ins, ins1, al_tail(rest), flag_m);
      if (al_is_null(fz)) {
        return xa_be_a64_peep_post_loop(rest, flag_m, al_cons(ins, acc));
      } else {
        return xa_be_a64_peep_post_loop(al_tail(rest), flag_m, al_cons(fz, acc));
      }
    } else {
      return xa_be_a64_peep_post_loop(rest, flag_m, al_cons(ins, acc));
    }
  }
}

/// True when `xs` holds any `cmp-i r 0` immediately followed by `b.eq`/`b.ne` (gates the label-info pass).
[[nodiscard]] AlVal xa_be_a64_peep_has_cmp0_br_p(auto xs) {
  if (al_is_null(xs) || al_is_null(al_tail(xs))) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_head(xs);
    const auto ins1 = al_head(al_tail(xs));
    return (al_eq(al_head(ins), al_sym("cmp-i")) &&
      al_equal(al_nth(int64_t{2}, ins), int64_t{0}) &&
      al_eq(al_head(ins1), al_sym("bcond")) &&
      (al_equal(al_nth(int64_t{1}, ins1), "eq") || al_equal(al_nth(int64_t{1}, ins1), "ne")));
  }())) {
    return true;
  } else {
    return xa_be_a64_peep_has_cmp0_br_p(al_tail(xs));
  }
}

/// True when `xs` holds a self move, a dead move, or an adjacent frame store/reload pair (zero-alloc prescan).
[[nodiscard]] AlVal xa_be_a64_peep_has_mov_st_p(auto xs) {
  if (al_is_null(xs) || al_is_null(al_tail(xs))) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto ins = al_head(xs);
    const auto ins1 = al_head(al_tail(xs));
    const auto op = al_head(ins);
    if (al_eq(op, al_sym("mov-rr"))) {
      return al_or(
        al_equal(al_nth(int64_t{1}, ins), al_nth(int64_t{2}, ins)),
        [&]() -> AlVal {
          return xa_be_a64_peep_dead_mov_p(ins, ins1);
        }
      );
    } else if (al_eq(op, al_sym("str-x")) || al_eq(op, al_sym("stur-x"))) {
      return (!(al_is_null(xa_be_a64_peep_st_ld_rep(ins, ins1))));
    } else {
      return nullptr;
    }
  }())) {
    return true;
  } else {
    return xa_be_a64_peep_has_mov_st_p(al_tail(xs));
  }
}

/// Post-RA AArch64 peephole on a finished function IR list, run before LDP/STP pairing so new adjacencies pair:
/// drops `mov xA, xA` and dead moves, forwards `str xR,[fp/sp,#o]; ldr xR2,[fp/sp,#o]` and fuses flag-dead
/// `cmp xR, #0; b.eq/b.ne` into `cbz`/`cbnz`. Returns `ir` itself when nothing applies.
[[nodiscard]] AlVal xa_be_a64_peep_post(auto ir) {
  const auto br_p = xa_be_a64_peep_has_cmp0_br_p(ir);
  if ((!al_truthy(br_p)) && (!al_truthy(xa_be_a64_peep_has_mov_st_p(ir)))) {
    return ir;
  } else {
    const auto flag_m = al_if(al_truthy(br_p), [&]() { return al_nth(int64_t{1}, xa_be_a64_peep_label_info(ir, AlMap{}, AlMap{}, AlMap{})); }, [&]() { return nullptr; });
    return xa_be_a64_peep_post_loop(ir, flag_m, nullptr);
  }
}

/// True when any integer operand in `args` equals `29` (x29) or `30` (x30), conservatively guarding leaf frame elision.
// local
[[nodiscard]] AlVal xa_be_a64_peep_args_has_fp_lr_p(auto args) {
  if (al_is_null(args)) {
    return nullptr;
  } else if (al_equal(al_head(args), int64_t{29}) || al_equal(al_head(args), int64_t{30})) {
    return true;
  } else {
    return xa_be_a64_peep_args_has_fp_lr_p(al_tail(args));
  }
}

/// True when `ins` reads or writes `x29`, `x30`, or `sp` (register `31` in SP-bearing operand positions), or is a call/indirect jump.
// local
[[nodiscard]] AlVal xa_be_a64_peep_leaf_unsafe_p(auto ins) {
  const auto op = al_head(ins);
  if (al_truthy([&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("lbl")) || al_equal(xar_case_k, al_sym("b")) || al_equal(xar_case_k, al_sym("bcond")) || al_equal(xar_case_k, al_sym("bcond-far")) || al_equal(xar_case_k, al_sym("ret")) || al_equal(xar_case_k, al_sym("brk")) || al_equal(xar_case_k, al_sym("nop")) || al_equal(xar_case_k, al_sym("dmb-ish"))) {
      return true;
    } else {
      return nullptr;
    }
  }())) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("bl")) || al_equal(xar_case_k, al_sym("blr")) || al_equal(xar_case_k, al_sym("svc")) || al_equal(xar_case_k, al_sym("br"))) {
      return true;
    } else {
      return nullptr;
    }
  }())) {
    return true;
  } else if (al_truthy(xa_be_a64_chk_neg_fp_p(ins))) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("add-i12"))) {
      return (al_equal(al_nth(int64_t{1}, ins), int64_t{31}) ||
        al_equal(al_nth(int64_t{2}, ins), int64_t{31}));
    } else if (al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("stur-b")) || al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("stur-q"))) {
      return al_equal(al_nth(int64_t{2}, ins), int64_t{31});
    } else if (al_equal(xar_case_k, al_sym("stp-off")) || al_equal(xar_case_k, al_sym("ldp-off")) || al_equal(xar_case_k, al_sym("stp-pre")) || al_equal(xar_case_k, al_sym("ldp-post")) || al_equal(xar_case_k, al_sym("stp-d-off")) || al_equal(xar_case_k, al_sym("ldp-d-off")) || al_equal(xar_case_k, al_sym("stp-q-off")) || al_equal(xar_case_k, al_sym("ldp-q-off"))) {
      return al_equal(al_nth(int64_t{3}, ins), int64_t{31});
    } else if (al_equal(xar_case_k, al_sym("mov-rr"))) {
      return (al_equal(al_nth(int64_t{1}, ins), int64_t{31}) ||
        al_equal(al_nth(int64_t{2}, ins), int64_t{31}));
    } else {
      return nullptr;
    }
  }())) {
    return true;
  } else {
    const auto xar_case_k = op;
    if (al_equal(xar_case_k, al_sym("movz")) || al_equal(xar_case_k, al_sym("movn")) || al_equal(xar_case_k, al_sym("movk")) || al_equal(xar_case_k, al_sym("add-i")) || al_equal(xar_case_k, al_sym("sub-i")) || al_equal(xar_case_k, al_sym("add-i12")) || al_equal(xar_case_k, al_sym("sub-i12")) || al_equal(xar_case_k, al_sym("adds-i")) || al_equal(xar_case_k, al_sym("subs-i")) || al_equal(xar_case_k, al_sym("adds-i12")) || al_equal(xar_case_k, al_sym("subs-i12")) || al_equal(xar_case_k, al_sym("cmp-i")) || al_equal(xar_case_k, al_sym("cmn-i")) || al_equal(xar_case_k, al_sym("cmp-i12")) || al_equal(xar_case_k, al_sym("cmn-i12")) || al_equal(xar_case_k, al_sym("ubfm")) || al_equal(xar_case_k, al_sym("sbfm")) || al_equal(xar_case_k, al_sym("and-bm")) || al_equal(xar_case_k, al_sym("and-bm0")) || al_equal(xar_case_k, al_sym("orr-bm")) || al_equal(xar_case_k, al_sym("orr-bm0")) || al_equal(xar_case_k, al_sym("eor-bm")) || al_equal(xar_case_k, al_sym("eor-bm0")) || al_equal(xar_case_k, al_sym("tst-bm")) || al_equal(xar_case_k, al_sym("tst-bm0")) || al_equal(xar_case_k, al_sym("ror-i32")) || al_equal(xar_case_k, al_sym("ror-i64")) || al_equal(xar_case_k, al_sym("add-r-lsl")) || al_equal(xar_case_k, al_sym("add-r-lsr")) || al_equal(xar_case_k, al_sym("add-r-asr")) || al_equal(xar_case_k, al_sym("sub-r-lsl")) || al_equal(xar_case_k, al_sym("sub-r-lsr")) || al_equal(xar_case_k, al_sym("sub-r-asr")) || al_equal(xar_case_k, al_sym("and-r-lsl")) || al_equal(xar_case_k, al_sym("and-r-lsr")) || al_equal(xar_case_k, al_sym("and-r-asr")) || al_equal(xar_case_k, al_sym("orr-r-lsl")) || al_equal(xar_case_k, al_sym("orr-r-lsr")) || al_equal(xar_case_k, al_sym("orr-r-asr")) || al_equal(xar_case_k, al_sym("eor-r-lsl")) || al_equal(xar_case_k, al_sym("eor-r-lsr")) || al_equal(xar_case_k, al_sym("eor-r-asr")) || al_equal(xar_case_k, al_sym("cmp-r-lsl")) || al_equal(xar_case_k, al_sym("cmp-r-lsr")) || al_equal(xar_case_k, al_sym("cmp-r-asr")) || al_equal(xar_case_k, al_sym("tst-r-lsl")) || al_equal(xar_case_k, al_sym("tst-r-lsr")) || al_equal(xar_case_k, al_sym("tst-r-asr")) || al_equal(xar_case_k, al_sym("tbz")) || al_equal(xar_case_k, al_sym("tbnz")) || al_equal(xar_case_k, al_sym("ldr-x")) || al_equal(xar_case_k, al_sym("ldur-x")) || al_equal(xar_case_k, al_sym("str-x")) || al_equal(xar_case_k, al_sym("stur-x")) || al_equal(xar_case_k, al_sym("ldr-w")) || al_equal(xar_case_k, al_sym("ldur-w")) || al_equal(xar_case_k, al_sym("str-w")) || al_equal(xar_case_k, al_sym("stur-w")) || al_equal(xar_case_k, al_sym("ldr-h")) || al_equal(xar_case_k, al_sym("ldur-h")) || al_equal(xar_case_k, al_sym("str-h")) || al_equal(xar_case_k, al_sym("stur-h")) || al_equal(xar_case_k, al_sym("ldr-b")) || al_equal(xar_case_k, al_sym("ldur-b")) || al_equal(xar_case_k, al_sym("str-b")) || al_equal(xar_case_k, al_sym("stur-b")) || al_equal(xar_case_k, al_sym("ldrsw-x")) || al_equal(xar_case_k, al_sym("ldursw-x")) || al_equal(xar_case_k, al_sym("ldrsh-x")) || al_equal(xar_case_k, al_sym("ldursh-x")) || al_equal(xar_case_k, al_sym("ldrsb-x")) || al_equal(xar_case_k, al_sym("ldursb-x")) || al_equal(xar_case_k, al_sym("ldr-rx")) || al_equal(xar_case_k, al_sym("ldr-rw")) || al_equal(xar_case_k, al_sym("ldrsw-rx")) || al_equal(xar_case_k, al_sym("ldr-rh")) || al_equal(xar_case_k, al_sym("ldrsh-rx")) || al_equal(xar_case_k, al_sym("ldr-rb")) || al_equal(xar_case_k, al_sym("ldrsb-rx")) || al_equal(xar_case_k, al_sym("str-rx")) || al_equal(xar_case_k, al_sym("str-rw")) || al_equal(xar_case_k, al_sym("str-rh")) || al_equal(xar_case_k, al_sym("str-rb")) || al_equal(xar_case_k, al_sym("ldr-rd")) || al_equal(xar_case_k, al_sym("ldr-rs")) || al_equal(xar_case_k, al_sym("ldr-rq")) || al_equal(xar_case_k, al_sym("str-rd")) || al_equal(xar_case_k, al_sym("str-rs")) || al_equal(xar_case_k, al_sym("str-rq"))) {
      const auto r1 = al_nth(int64_t{1}, ins);
      const auto r2 = al_if(al_is_pair(al_tail(al_tail(ins))), [&]() { return al_nth(int64_t{2}, ins); }, [&]() { return nullptr; });
      const auto r3 = al_if(al_is_pair(al_tail(al_tail(al_tail(ins)))), [&]() { return al_nth(int64_t{3}, ins); }, [&]() { return nullptr; });
      return al_or(
        ((!(al_truthy([&]() -> AlVal {
            const auto xar_case_k_2 = op;
            if (al_equal(xar_case_k_2, al_sym("ldr-rd")) || al_equal(xar_case_k_2, al_sym("ldr-rs")) || al_equal(xar_case_k_2, al_sym("ldr-rq")) || al_equal(xar_case_k_2, al_sym("str-rd")) || al_equal(xar_case_k_2, al_sym("str-rs")) || al_equal(xar_case_k_2, al_sym("str-rq"))) {
              return true;
            } else {
              return nullptr;
            }
          }()))) &&
          (al_equal(r1, int64_t{29}) || al_equal(r1, int64_t{30}))),
        [&]() -> AlVal {
          return al_or(
            ((!(al_truthy([&]() -> AlVal {
                const auto xar_case_k_2 = op;
                if (al_equal(xar_case_k_2, al_sym("movz")) || al_equal(xar_case_k_2, al_sym("movn")) || al_equal(xar_case_k_2, al_sym("movk")) || al_equal(xar_case_k_2, al_sym("tbz")) || al_equal(xar_case_k_2, al_sym("tbnz")) || al_equal(xar_case_k_2, al_sym("cmp-i")) || al_equal(xar_case_k_2, al_sym("cmn-i")) || al_equal(xar_case_k_2, al_sym("cmp-i12")) || al_equal(xar_case_k_2, al_sym("cmn-i12"))) {
                  return true;
                } else {
                  return nullptr;
                }
              }()))) &&
              (al_equal(r2, int64_t{29}) || al_equal(r2, int64_t{30}))),
            [&]() -> AlVal {
              return al_and(
                [&]() -> AlVal {
                  const auto xar_case_k_2 = op;
                  if (al_equal(xar_case_k_2, al_sym("add-r-lsl")) || al_equal(xar_case_k_2, al_sym("add-r-lsr")) || al_equal(xar_case_k_2, al_sym("add-r-asr")) || al_equal(xar_case_k_2, al_sym("sub-r-lsl")) || al_equal(xar_case_k_2, al_sym("sub-r-lsr")) || al_equal(xar_case_k_2, al_sym("sub-r-asr")) || al_equal(xar_case_k_2, al_sym("and-r-lsl")) || al_equal(xar_case_k_2, al_sym("and-r-lsr")) || al_equal(xar_case_k_2, al_sym("and-r-asr")) || al_equal(xar_case_k_2, al_sym("orr-r-lsl")) || al_equal(xar_case_k_2, al_sym("orr-r-lsr")) || al_equal(xar_case_k_2, al_sym("orr-r-asr")) || al_equal(xar_case_k_2, al_sym("eor-r-lsl")) || al_equal(xar_case_k_2, al_sym("eor-r-lsr")) || al_equal(xar_case_k_2, al_sym("eor-r-asr")) || al_equal(xar_case_k_2, al_sym("ldr-rx")) || al_equal(xar_case_k_2, al_sym("ldr-rw")) || al_equal(xar_case_k_2, al_sym("ldrsw-rx")) || al_equal(xar_case_k_2, al_sym("ldr-rh")) || al_equal(xar_case_k_2, al_sym("ldrsh-rx")) || al_equal(xar_case_k_2, al_sym("ldr-rb")) || al_equal(xar_case_k_2, al_sym("ldrsb-rx")) || al_equal(xar_case_k_2, al_sym("str-rx")) || al_equal(xar_case_k_2, al_sym("str-rw")) || al_equal(xar_case_k_2, al_sym("str-rh")) || al_equal(xar_case_k_2, al_sym("str-rb")) || al_equal(xar_case_k_2, al_sym("ldr-rd")) || al_equal(xar_case_k_2, al_sym("ldr-rs")) || al_equal(xar_case_k_2, al_sym("ldr-rq")) || al_equal(xar_case_k_2, al_sym("str-rd")) || al_equal(xar_case_k_2, al_sym("str-rs")) || al_equal(xar_case_k_2, al_sym("str-rq"))) {
                    return true;
                  } else {
                    return nullptr;
                  }
                }(),
                [&]() -> AlVal {
                  return (al_equal(r3, int64_t{29}) || al_equal(r3, int64_t{30}));
                }
              );
            }
          );
        }
      );
    } else if (al_equal(xar_case_k, al_sym("fmov-di")) || al_equal(xar_case_k, al_sym("v-movi0")) || al_equal(xar_case_k, al_sym("fadd-d")) || al_equal(xar_case_k, al_sym("fsub-d")) || al_equal(xar_case_k, al_sym("fmul-d")) || al_equal(xar_case_k, al_sym("fdiv-d")) || al_equal(xar_case_k, al_sym("fsqrt-d")) || al_equal(xar_case_k, al_sym("fmadd-d")) || al_equal(xar_case_k, al_sym("fmsub-d")) || al_equal(xar_case_k, al_sym("fcmp-d")) || al_equal(xar_case_k, al_sym("fcsel-d")) || al_equal(xar_case_k, al_sym("fmov-dd")) || al_equal(xar_case_k, al_sym("fadd-s")) || al_equal(xar_case_k, al_sym("fsub-s")) || al_equal(xar_case_k, al_sym("fmul-s")) || al_equal(xar_case_k, al_sym("fdiv-s")) || al_equal(xar_case_k, al_sym("fsqrt-s")) || al_equal(xar_case_k, al_sym("fmadd-s")) || al_equal(xar_case_k, al_sym("fmsub-s")) || al_equal(xar_case_k, al_sym("fcmp-s")) || al_equal(xar_case_k, al_sym("fmov-ss")) || al_equal(xar_case_k, al_sym("fcvt-ds")) || al_equal(xar_case_k, al_sym("fcvt-sd")) || al_equal(xar_case_k, al_sym("fcvt-sh")) || al_equal(xar_case_k, al_sym("fcvt-hs"))) {
      return nullptr;
    } else if (al_equal(xar_case_k, al_sym("ldr-d")) || al_equal(xar_case_k, al_sym("ldur-d")) || al_equal(xar_case_k, al_sym("str-d")) || al_equal(xar_case_k, al_sym("stur-d")) || al_equal(xar_case_k, al_sym("ldr-s")) || al_equal(xar_case_k, al_sym("ldur-s")) || al_equal(xar_case_k, al_sym("str-s")) || al_equal(xar_case_k, al_sym("stur-s")) || al_equal(xar_case_k, al_sym("ldr-q")) || al_equal(xar_case_k, al_sym("ldur-q")) || al_equal(xar_case_k, al_sym("str-q")) || al_equal(xar_case_k, al_sym("stur-q"))) {
      return (al_equal(al_nth(int64_t{2}, ins), int64_t{29}) ||
        al_equal(al_nth(int64_t{2}, ins), int64_t{30}));
    } else if (al_equal(xar_case_k, al_sym("fmov-dx")) || al_equal(xar_case_k, al_sym("fmov-sx")) || al_equal(xar_case_k, al_sym("scvtf-dx"))) {
      return (al_equal(al_nth(int64_t{2}, ins), int64_t{29}) ||
        al_equal(al_nth(int64_t{2}, ins), int64_t{30}));
    } else if (al_equal(xar_case_k, al_sym("fmov-xd")) || al_equal(xar_case_k, al_sym("fmov-xs")) || al_equal(xar_case_k, al_sym("fcvtzs-xd"))) {
      return (al_equal(al_nth(int64_t{1}, ins), int64_t{29}) ||
        al_equal(al_nth(int64_t{1}, ins), int64_t{30}));
    } else {
      return xa_be_a64_peep_args_has_fp_lr_p(al_tail(ins));
    }
  }
}

/// Scan `xs` for pure zero-call leaf frame elision: exactly one `stp x29,x30; mov x29,sp` prologue (with optional
/// empty 16B `sub sp,#16; stur xzr,[x29,#-8]`), matching `ldp x29,x30` epilogue(s), and zero calls or fp/lr/sp uses.
// local
[[nodiscard]] AlVal xa_be_a64_pure_leaf_scan(auto xs, auto pro_cnt) {
  if (al_is_null(xs)) {
    return (pro_cnt == int64_t{1});
  } else {
    const auto ins = al_head(xs);
    const auto r1 = al_tail(xs);
    if (al_equal(ins, sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2})) &&
      al_is_pair(r1) &&
      al_equal(al_head(r1), sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}))) {
      if (pro_cnt == int64_t{0}) {
        const auto r2 = al_tail(r1);
        if (al_is_pair(r2) &&
          al_equal(al_head(r2), sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16})) &&
          al_is_pair(al_tail(r2)) &&
          al_equal(al_head(al_tail(r2)), sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-8}))) {
          return xa_be_a64_pure_leaf_scan(al_tail(al_tail(r2)), int64_t{1});
        } else {
          return xa_be_a64_pure_leaf_scan(r2, int64_t{1});
        }
      } else {
        return nullptr;
      }
    } else if (al_equal(ins, sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29})) &&
      al_is_pair(r1) &&
      al_equal(al_head(r1), sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}))) {
      if (pro_cnt == int64_t{1}) {
        return xa_be_a64_pure_leaf_scan(al_tail(r1), pro_cnt);
      } else {
        return nullptr;
      }
    } else if (al_equal(ins, sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}))) {
      if (pro_cnt == int64_t{1}) {
        return xa_be_a64_pure_leaf_scan(r1, pro_cnt);
      } else {
        return nullptr;
      }
    } else if (al_truthy(xa_be_a64_peep_leaf_unsafe_p(ins))) {
      return nullptr;
    } else {
      return xa_be_a64_pure_leaf_scan(r1, pro_cnt);
    }
  }
}

/// Strip the validated pure zero-call leaf frame (`stp-pre`/`mov-rr 29 31`/optional empty 16B slot and `ldp-post`).
// local
[[nodiscard]] AlVal xa_be_a64_pure_leaf_strip(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    const auto r1 = al_tail(xs);
    if (al_equal(ins, sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2})) &&
      al_is_pair(r1) &&
      al_equal(al_head(r1), sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}))) {
      const auto r2 = al_tail(r1);
      if (al_is_pair(r2) &&
        al_equal(al_head(r2), sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16})) &&
        al_is_pair(al_tail(r2)) &&
        al_equal(al_head(al_tail(r2)), sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-8}))) {
        return xa_be_a64_pure_leaf_strip(al_tail(al_tail(r2)), acc);
      } else {
        return xa_be_a64_pure_leaf_strip(r2, acc);
      }
    } else if (al_equal(ins, sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29})) &&
      al_is_pair(r1) &&
      al_equal(al_head(r1), sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}))) {
      return xa_be_a64_pure_leaf_strip(al_tail(r1), acc);
    } else if (al_equal(ins, sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}))) {
      return xa_be_a64_pure_leaf_strip(r1, acc);
    } else {
      return xa_be_a64_pure_leaf_strip(r1, al_cons(ins, acc));
    }
  }
}

/// Fold `(add-i d s 1)` / `(neg-r d s)` / `(mvn-r d s)` + `(csel dst a b cc)` into one `csinc`/`csneg`/`csinv`
/// (caller verifies `d == dst` or `d` is dead after `csel`). Returns the fused instruction or nil.
[[nodiscard]] AlVal xa_be_a64_peep_fold_csel_op(auto ins, auto ins1) {
  const auto op = al_head(ins);
  if (!(al_eq(al_head(ins1), al_sym("csel")) &&
    (xa_be_a64_cc_code(al_nth(int64_t{4}, ins1)) < int64_t{14}))) {
    return nullptr;
  } else {
    const auto cop = [&]() -> AlVal {
      if (al_eq(op, al_sym("add-i")) && al_equal(al_nth(int64_t{3}, ins), int64_t{1})) {
        return al_sym("csinc");
      } else if (al_eq(op, al_sym("neg-r"))) {
        return al_sym("csneg");
      } else if (al_eq(op, al_sym("mvn-r"))) {
        return al_sym("csinv");
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(cop) || (!(al_nth(int64_t{2}, ins) < int64_t{31}))) {
      return nullptr;
    } else {
      const auto d = al_nth(int64_t{1}, ins);
      const auto s = al_nth(int64_t{2}, ins);
      const auto dst = al_nth(int64_t{1}, ins1);
      const auto a = al_nth(int64_t{2}, ins1);
      const auto b = al_nth(int64_t{3}, ins1);
      const auto cc = al_nth(int64_t{4}, ins1);
      if (al_equal(a, d) && (!(al_equal(b, d))) && (b < int64_t{31})) {
        return al_list(cop, dst, b, s, xa_be_a64_invert_cc(cc));
      } else if (al_equal(b, d) && (!(al_equal(a, d))) && (a < int64_t{31})) {
        return al_list(cop, dst, a, s, cc);
      } else {
        return nullptr;
      }
    }
  }
}

/// Elide unused `x29`/`x30` prologue/epilogue in pure zero-call `no-tc`+`noguard`+non-counted+non-fp-get leaves;
/// returns `ir` unchanged whenever any call, trap, or `x29`/`x30`/`sp` use exists (preserving all user backtraces).
[[nodiscard]] AlVal xa_be_a64_elide_pure_leaf_frame(auto ir, auto no_tc_p, auto noguard_p, auto counted_p, auto has_fp) {
  if (al_truthy(no_tc_p) &&
    al_truthy(noguard_p) &&
    (!al_truthy(counted_p)) &&
    (!al_truthy(has_fp)) &&
    (!al_truthy(xa_be_a64_tier2_in_p(ir))) &&
    al_truthy(xa_be_a64_pure_leaf_scan(ir, int64_t{0}))) {
    return xa_be_a64_pure_leaf_strip(ir, nullptr);
  } else {
    return ir;
  }
}

/// AIR-L fixture for the NHR analysis: a leaf, a self-recursive fn, a caller of the leaf, an `hp` reader and its caller.
[[nodiscard]] AlVal xa_be_a64_nhr_st_src() {
  return "(air-module nhr_st (attrs privileged)\n    (func leaf ((a i64)) -> (i64) (attrs (effects) (caps))\n      (block entry ((a i64)) (= (r i64) (l.add a (i 1))) (ret r)))\n    (func rec ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym rec) a)) (ret r)))\n    (func mid ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym leaf) a)) (ret r)))\n    (func hpr ((a i64)) -> (i64) (attrs (effects hp) (caps) noguard)\n      (block entry ((a i64)) (= (h i64) (l.hp.get)) (ret h)))\n    (func up ((a i64)) -> (i64) (attrs (effects trap hp) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym hpr) a)) (ret r))))";
}

/// NHR analysis checks: transitive membership, pruning through an `hp` reader, and the local self-recursion check.
[[nodiscard]] AlVal xa_be_a64_nhr_selftest() {
  const auto pr = xa_air_parse_str(xa_be_a64_nhr_st_src());
  const auto funcs = al_if(al_truthy(al_head(pr)), [&]() { return xa_air_mod_funcs(al_tail(pr)); }, [&]() { return nullptr; });
  const auto m = xa_be_a64_compute_nhr_fns(funcs);
  const auto by_name = xa_be_a64_nhr_st_find(funcs, "rec");
  const auto mid_fn = xa_be_a64_nhr_st_find(funcs, "mid");
  return al_and(
    (!al_is_null(m)),
    [&]() -> AlVal {
      return al_and(
        al_has(m, "leaf"),
        [&]() -> AlVal {
          return al_and(
            al_has(m, "rec"),
            [&]() -> AlVal {
              return al_and(
                al_has(m, "mid"),
                [&]() -> AlVal {
                  return al_and(
                    (!(al_has(m, "hpr"))),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_has(m, "up"))),
                        [&]() -> AlVal {
                          return al_and(
                            xa_be_a64_fn_local_nhr_p(by_name),
                            [&]() -> AlVal {
                              return al_and(
                                (!al_truthy(xa_be_a64_fn_local_nhr_p(mid_fn))),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_a64_rt_nhr_p("rt_b_len"),
                                    [&]() -> AlVal {
                                      return ((!al_truthy(xa_be_a64_rt_nhr_p("rt_arena_enter"))) &&
                                        (!al_truthy(xa_be_a64_rt_nhr_p("rt_w1d_in_nursery"))) &&
                                        (!al_truthy(xa_be_a64_rt_nhr_p("rt_alloc"))));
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
        }
      );
    }
  );
}

/// Find the AIR function named `nm` in `funcs` (nil when absent).
[[nodiscard]] AlVal xa_be_a64_nhr_st_find(auto funcs, auto nm) {
  if (al_is_null(funcs)) {
    return nullptr;
  } else if (al_equal(al_str(xa_air_fn_name(al_head(funcs))), nm)) {
    return al_head(funcs);
  } else {
    return xa_be_a64_nhr_st_find(al_tail(funcs), nm);
  }
}

/// f64 constant checks: VFP imm8 encodability (incl. the 2^-3..31 range edges) and the exact `fmov-di` encoding.
[[nodiscard]] AlVal xa_be_a64_fconst_selftest() {
  return ((xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(int64_t{1}))) == int64_t{112}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(int64_t{3}))) == int64_t{8}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(-2.5))) == int64_t{132}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(0.125))) == int64_t{64}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(int64_t{31}))) == int64_t{63}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(int64_t{32}))) == int64_t{-1}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(0.0625))) == int64_t{-1}) &&
    (xa_be_a64_fmov_imm8(int64_t{0}) == int64_t{-1}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64(0.1))) == int64_t{-1}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(al_f64("inf"))) == int64_t{-1}) &&
    (xa_be_a64_fmov_imm8(xa_be_a64_u64_to_i64(al_big_int("9223372036854775808"))) == int64_t{-1}) &&
    al_equal(xa_be_a64_inst_word(
      al_list(al_sym("fmov-di"), int64_t{1}, int64_t{112}),
      int64_t{0},
      nullptr
    ), int64_t{510529537}) &&
    al_equal(xa_be_a64_inst_word(
      al_list(al_sym("fmov-di"), int64_t{31}, int64_t{132}),
      int64_t{0},
      nullptr
    ), int64_t{510693407}));
}

/// Post-RA peephole checks: self/dead moves, frame reload forwarding (and non-frame refusal), cbz/cbnz fusion only with
/// dead flags on both paths, and `cset` sinking that stops at labels and `r` writers.
[[nodiscard]] AlVal xa_be_a64_post_peep_selftest() {
  return (al_equal(xa_be_a64_peep_post(sexp(sexp(al_sym("mov-rr"), int64_t{3}, int64_t{3}), sexp(al_sym("ret")))), sexp(sexp(al_sym("ret")))) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("mov-rr"), int64_t{4}, int64_t{5}),
        sexp(al_sym("movz"), int64_t{4}, int64_t{1}, int64_t{0}),
        sexp(al_sym("ret"))
      )
    ), sexp(sexp(al_sym("movz"), int64_t{4}, int64_t{1}, int64_t{0}), sexp(al_sym("ret")))) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("mov-rr"), int64_t{4}, int64_t{5}),
        sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("mov-rr"), int64_t{4}, int64_t{5}),
      sexp(al_sym("add-i"), int64_t{4}, int64_t{4}, int64_t{1}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("ldur-x"), int64_t{5}, int64_t{29}, int64_t{-24}),
        sexp(al_sym("ret"))
      )
    ), sexp(sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-24}), sexp(al_sym("ret")))) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{16}),
        sexp(al_sym("ldr-x"), int64_t{6}, int64_t{31}, int64_t{16}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{16}),
      sexp(al_sym("mov-rr"), int64_t{6}, int64_t{5}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("stur-x"), int64_t{5}, int64_t{0}, int64_t{8}),
        sexp(al_sym("ldur-x"), int64_t{6}, int64_t{0}, int64_t{8}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("stur-x"), int64_t{5}, int64_t{0}, int64_t{8}),
      sexp(al_sym("ldur-x"), int64_t{6}, int64_t{0}, int64_t{8}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-8}),
        sexp(al_sym("ldur-x"), int64_t{6}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("stur-x"), int64_t{5}, int64_t{29}, int64_t{-8}),
      sexp(al_sym("ldur-x"), int64_t{6}, int64_t{29}, int64_t{-16}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
        sexp(al_sym("bcond"), "eq", int64_t{7}),
        sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), int64_t{7}),
        sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("cbz"), int64_t{3}, int64_t{7}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{7}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
        sexp(al_sym("bcond"), "ne", int64_t{7}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), int64_t{7}),
        sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("cbnz"), int64_t{3}, int64_t{7}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{7}),
      sexp(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
        sexp(al_sym("bcond"), "eq", int64_t{7}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), int64_t{7}),
        sexp(al_sym("cset"), int64_t{0}, "eq"),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
      sexp(al_sym("bcond"), "eq", int64_t{7}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{7}),
      sexp(al_sym("cset"), int64_t{0}, "eq"),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
        sexp(al_sym("bcond"), "ne", int64_t{7}),
        sexp(al_sym("cset"), int64_t{0}, "eq"),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), int64_t{7}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
      sexp(al_sym("bcond"), "ne", int64_t{7}),
      sexp(al_sym("cset"), int64_t{0}, "eq"),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{7}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_post(
      sexp(
        sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
        sexp(al_sym("bcond"), "lt", int64_t{7}),
        sexp(al_sym("ret")),
        sexp(al_sym("lbl"), int64_t{7}),
        sexp(al_sym("ret"))
      )
    ), sexp(
      sexp(al_sym("cmp-i"), int64_t{3}, int64_t{0}),
      sexp(al_sym("bcond"), "lt", int64_t{7}),
      sexp(al_sym("ret")),
      sexp(al_sym("lbl"), int64_t{7}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_pre(
      sexp(
        sexp(al_sym("fcmp-d"), int64_t{0}, int64_t{1}),
        sexp(al_sym("cset"), int64_t{0}, "mi"),
        sexp(al_sym("adr-ldr-x"), int64_t{1}, "rt_val_t"),
        sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
        sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
        sexp(al_sym("csel"), int64_t{0}, int64_t{1}, int64_t{2}, "ne")
      )
    ), sexp(
      sexp(al_sym("fcmp-d"), int64_t{0}, int64_t{1}),
      sexp(al_sym("adr-ldr-x"), int64_t{1}, "rt_val_t"),
      sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
      sexp(al_sym("cset"), int64_t{0}, "mi"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
      sexp(al_sym("csel"), int64_t{0}, int64_t{1}, int64_t{2}, "ne")
    )) &&
    al_equal(xa_be_a64_peep_pre(
      sexp(
        sexp(al_sym("cset"), int64_t{0}, "mi"),
        sexp(al_sym("lbl"), int64_t{9}),
        sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
        sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0})
      )
    ), sexp(
      sexp(al_sym("cset"), int64_t{0}, "mi"),
      sexp(al_sym("lbl"), int64_t{9}),
      sexp(al_sym("movz"), int64_t{2}, int64_t{7}, int64_t{0}),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0})
    )) &&
    al_equal(xa_be_a64_peep_pre(
      sexp(
        sexp(al_sym("cset"), int64_t{0}, "mi"),
        sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
        sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0})
      )
    ), sexp(
      sexp(al_sym("cset"), int64_t{0}, "mi"),
      sexp(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0})
    )) &&
    al_equal(xa_be_a64_peep_pre(
      sexp(
        sexp(al_sym("cset"), int64_t{0}, "eq"),
        sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{1}),
        sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
        sexp(al_sym("csel"), int64_t{0}, int64_t{2}, int64_t{1}, "ne")
      )
    ), sexp(
      sexp(al_sym("add-i"), int64_t{2}, int64_t{1}, int64_t{1}),
      sexp(al_sym("cset"), int64_t{0}, "eq"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
      sexp(al_sym("csel"), int64_t{0}, int64_t{2}, int64_t{1}, "ne")
    )) &&
    al_equal(xa_be_a64_peep_pre(
      sexp(
        sexp(al_sym("cset"), int64_t{0}, "eq"),
        sexp(al_sym("neg-r"), int64_t{2}, int64_t{1}),
        sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
        sexp(al_sym("csel"), int64_t{0}, int64_t{2}, int64_t{1}, "ne")
      )
    ), sexp(
      sexp(al_sym("neg-r"), int64_t{2}, int64_t{1}),
      sexp(al_sym("cset"), int64_t{0}, "eq"),
      sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
      sexp(al_sym("csel"), int64_t{0}, int64_t{2}, int64_t{1}, "ne")
    )) &&
    al_equal(xa_be_a64_elide_pure_leaf_frame(
      sexp(
        sexp(al_sym("lbl"), "f"),
        sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
        sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
        sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{16}),
        sexp(al_sym("stur-x"), int64_t{31}, int64_t{29}, int64_t{-8}),
        sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}),
        sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      ),
      true,
      true,
      nullptr,
      nullptr
    ), sexp(
      sexp(al_sym("lbl"), "f"),
      sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_elide_pure_leaf_frame(
      sexp(
        sexp(al_sym("lbl"), "f"),
        sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
        sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
        sexp(al_sym("bl"), "g"),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      ),
      true,
      true,
      nullptr,
      nullptr
    ), sexp(
      sexp(al_sym("lbl"), "f"),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("bl"), "g"),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_elide_pure_leaf_frame(
      sexp(
        sexp(al_sym("lbl"), "f"),
        sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
        sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
        sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}),
        sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
        sexp(al_sym("ret"))
      ),
      nullptr,
      true,
      nullptr,
      nullptr
    ), sexp(
      sexp(al_sym("lbl"), "f"),
      sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
      sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
      sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}),
      sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_pair_ldst(
      sexp(
        sexp(al_sym("ldur-x"), int64_t{1}, int64_t{29}, int64_t{-16}),
        sexp(al_sym("ldur-x"), int64_t{2}, int64_t{29}, int64_t{-8}),
        sexp(al_sym("ret"))
      ),
      nullptr
    ), sexp(
      sexp(al_sym("ldp-off"), int64_t{1}, int64_t{2}, int64_t{29}, int64_t{-2}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_pair_ldst(
      sexp(
        sexp(al_sym("str-d"), int64_t{0}, int64_t{31}, int64_t{16}),
        sexp(al_sym("str-d"), int64_t{1}, int64_t{31}, int64_t{24}),
        sexp(al_sym("ret"))
      ),
      nullptr
    ), sexp(
      sexp(al_sym("stp-d-off"), int64_t{0}, int64_t{1}, int64_t{31}, int64_t{2}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_pair_ldst(
      sexp(
        sexp(al_sym("ldr-x"), int64_t{0}, int64_t{0}, int64_t{0}),
        sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{8}),
        sexp(al_sym("ret"))
      ),
      nullptr
    ), sexp(
      sexp(al_sym("ldr-x"), int64_t{0}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{8}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_pair_ldst(
      sexp(
        sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{0}),
        sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{8}),
        sexp(al_sym("ret"))
      ),
      nullptr
    ), sexp(
      sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{0}),
      sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{8}),
      sexp(al_sym("ret"))
    )) &&
    al_equal(xa_be_a64_peep_pair_ldst(
      sexp(
        sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{512}),
        sexp(al_sym("ldr-x"), int64_t{2}, int64_t{0}, int64_t{520}),
        sexp(al_sym("ret"))
      ),
      nullptr
    ), sexp(
      sexp(al_sym("ldr-x"), int64_t{1}, int64_t{0}, int64_t{512}),
      sexp(al_sym("ldr-x"), int64_t{2}, int64_t{0}, int64_t{520}),
      sexp(al_sym("ret"))
    )));
}

/// Combined P9 AArch64 peephole/NHR/f64-constant selftest returning t, or raising with the failing group's name.
[[nodiscard]] AlVal xa_be_a64_p9_peep_selftest() {
  if (!al_truthy(xa_be_a64_fconst_selftest())) {
    throw std::runtime_error(al_str("a64 P9 f64 constant selftest failed"));
  } else if (!al_truthy(xa_be_a64_post_peep_selftest())) {
    throw std::runtime_error(al_str("a64 P9 post-RA peephole selftest failed"));
  } else if (!al_truthy(xa_be_a64_nhr_selftest())) {
    throw std::runtime_error(al_str("a64 P9 NHR selftest failed"));
  } else {
    return true;
  }
}

// local
[[nodiscard]] int64_t xa_be_a64_hc_imm_weight(auto op, auto idx, auto c) {
  if ((!al_is_int(c)) || al_is_f64(c)) {
    return int64_t{0};
  } else if ((al_equal(op, "l.mul") || al_equal(op, "l.umulh") || al_equal(op, "l.mulh")) &&
    (idx == int64_t{1})) {
    if ((c < int64_t{0}) || (c > int64_t{65535})) {
      return int64_t{8};
    } else if (c > int64_t{1}) {
      return int64_t{3};
    } else {
      return int64_t{0};
    }
  } else if ((al_equal(op, "l.udiv") || al_equal(op, "l.sdiv")) && (idx == int64_t{0})) {
    if ((c < int64_t{0}) || (c > int64_t{65535})) {
      return int64_t{6};
    } else {
      return int64_t{0};
    }
  } else if (al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne")) {
    if ((c >= int64_t{0}) && (c <= int64_t{4095})) {
      return int64_t{0};
    } else if ((c < int64_t{0}) || (c > int64_t{65535})) {
      return int64_t{6};
    } else {
      return int64_t{2};
    }
  } else {
    return int64_t{0};
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_add_cnt(auto c, int64_t w, auto cnt_m, auto ks) {
  if (w <= int64_t{0}) {
    return al_cons(cnt_m, ks);
  } else {
    const auto prev = al_if(al_has(cnt_m, c), [&]() { return al_get(cnt_m, c); }, [&]() { return int64_t{0}; });
    const auto nks = al_if((prev == int64_t{0}), [&]() { return al_cons(c, ks); }, [&]() { return ks; });
    return al_cons(al_put(cnt_m, c, al_fx_add(prev, w)), nks);
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_count_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto cnt_m, auto ks) {
  if (i >= n) {
    return al_cons(cnt_m, ks);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto i64_ok = (al_is_pair(dsts) &&
      (al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") ||
        (al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "b1") &&
          al_is_pair(args) &&
          al_is_pair(al_tail(args)) &&
          al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, args), valtbl)), "i64") &&
          al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl)), "i64"))));
    if ((!al_truthy(i64_ok)) ||
      (!al_is_pair(args)) ||
      (!al_is_pair(al_tail(args))) ||
      (al_equal(op, "l.add") &&
        al_equal(al_nth(int64_t{1}, args), sexp(al_sym("imm-i"), int64_t{0})))) {
      return xa_be_a64_hc_count_insts(insts, al_fx_add(i, int64_t{1}), n, valtbl, cnt_m, ks);
    } else {
      const auto a0 = al_nth(int64_t{0}, args);
      const auto a1 = al_nth(int64_t{1}, args);
      const auto r0 = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(a0), al_sym("imm-i"))) {
          return xa_be_a64_hc_add_cnt(
            xa_air_v_op_arg1(a0),
            xa_be_a64_hc_imm_weight(op, int64_t{0}, xa_air_v_op_arg1(a0)),
            cnt_m,
            ks
          );
        } else {
          return al_cons(cnt_m, ks);
        }
      }();
      const auto r1 = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(a1), al_sym("imm-i"))) {
          return xa_be_a64_hc_add_cnt(
            xa_air_v_op_arg1(a1),
            xa_be_a64_hc_imm_weight(op, int64_t{1}, xa_air_v_op_arg1(a1)),
            al_head(r0),
            al_tail(r0)
          );
        } else {
          return r0;
        }
      }();
      return xa_be_a64_hc_count_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        al_head(r1),
        al_tail(r1)
      );
    }
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_count_blks(auto bids, auto bm, auto valtbl, auto cnt_m, auto ks) {
  if (al_is_null(bids)) {
    return al_cons(cnt_m, ks);
  } else {
    const auto iv = al_get(bm, al_head(bids));
    const auto r = xa_be_a64_hc_count_insts(iv, int64_t{0}, al_len(iv), valtbl, cnt_m, ks);
    return xa_be_a64_hc_count_blks(al_tail(bids), bm, valtbl, al_head(r), al_tail(r));
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_pick_best(auto ks, auto cnt_m, auto taken, auto best_k, int64_t best_w) {
  if (al_is_null(ks)) {
    return best_k;
  } else {
    const auto k = al_head(ks);
    const auto w = al_get(cnt_m, k);
    if ((!(al_has(taken, k))) && (w > best_w)) {
      return xa_be_a64_hc_pick_best(al_tail(ks), cnt_m, taken, k, w);
    } else {
      return xa_be_a64_hc_pick_best(al_tail(ks), cnt_m, taken, best_k, best_w);
    }
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_pick_n(auto ks, auto cnt_m, auto valtbl, int64_t rem, int64_t id, auto km, auto ins_acc) {
  if (rem <= int64_t{0}) {
    return al_list(km, al_reverse(ins_acc), id);
  } else {
    const auto bk = xa_be_a64_hc_pick_best(ks, cnt_m, km, nullptr, int64_t{3});
    if (al_is_null(bk)) {
      return al_list(km, al_reverse(ins_acc), id);
    } else {
      const auto fr = xa_air_opt_fresh_var("_a64k_", id, valtbl);
      const auto vn = al_head(fr);
      const auto mi = xa_air_mk_inst(
        al_list(al_list(vn, "i64")),
        "l.add",
        al_list(al_list(al_sym("imm-i"), bk), al_list(al_sym("imm-i"), int64_t{0})),
        nullptr,
        nullptr,
        nullptr
      );
      return xa_be_a64_hc_pick_n(
        ks,
        cnt_m,
        valtbl,
        al_fx_sub(rem, int64_t{1}),
        al_tail(fr),
        al_put(km, bk, vn),
        al_cons(mi, ins_acc)
      );
    }
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_rw_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto valtbl, auto km, auto acc, auto chg) {
  if (i >= n) {
    if (al_truthy(chg)) {
      return xa_air_list_to_vec(al_reverse(acc));
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto dsts = xa_air_inst_dsts(ins);
    const auto i64_ok = (al_is_pair(dsts) &&
      (al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "i64") ||
        (al_equal(al_str(xa_air_v_dst_type(al_head(dsts))), "b1") &&
          al_is_pair(args) &&
          al_is_pair(al_tail(args)) &&
          al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, args), valtbl)), "i64") &&
          al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{1}, args), valtbl)), "i64"))));
    if ((!al_truthy(i64_ok)) ||
      (!al_is_pair(args)) ||
      (!al_is_pair(al_tail(args))) ||
      (al_equal(op, "l.add") &&
        al_equal(al_nth(int64_t{1}, args), sexp(al_sym("imm-i"), int64_t{0})))) {
      return xa_be_a64_hc_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        valtbl,
        km,
        al_cons(ins, acc),
        chg
      );
    } else {
      const auto a0 = al_nth(int64_t{0}, args);
      const auto a1 = al_nth(int64_t{1}, args);
      const auto h0 = (al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
        (xa_be_a64_hc_imm_weight(op, int64_t{0}, xa_air_v_op_arg1(a0)) > int64_t{0}) &&
        al_has(km, xa_air_v_op_arg1(a0)));
      const auto h1 = (al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
        (xa_be_a64_hc_imm_weight(op, int64_t{1}, xa_air_v_op_arg1(a1)) > int64_t{0}) &&
        al_has(km, xa_air_v_op_arg1(a1)));
      if (al_truthy(h0) || al_truthy(h1)) {
        const auto na0 = al_if(al_truthy(h0), [&]() { return al_list(al_sym("var"), al_get(km, xa_air_v_op_arg1(a0))); }, [&]() { return a0; });
        const auto na1 = al_if(al_truthy(h1), [&]() { return al_list(al_sym("var"), al_get(km, xa_air_v_op_arg1(a1))); }, [&]() { return a1; });
        const auto nins = xa_air_mk_inst(
          dsts,
          xa_air_inst_op(ins),
          al_cons(na0, al_cons(na1, al_tail(al_tail(args)))),
          xa_air_inst_facts(ins),
          xa_air_inst_src(ins),
          xa_air_inst_attrs(ins)
        );
        return xa_be_a64_hc_rw_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          km,
          al_cons(nins, acc),
          true
        );
      } else {
        return xa_be_a64_hc_rw_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          valtbl,
          km,
          al_cons(ins, acc),
          chg
        );
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_rw_blks(auto bids, auto bm, auto valtbl, auto km) {
  if (al_is_null(bids)) {
    return bm;
  } else {
    const auto b = al_head(bids);
    const auto iv = al_get(bm, b);
    const auto nv = xa_be_a64_hc_rw_insts(iv, int64_t{0}, al_len(iv), valtbl, km, nullptr, nullptr);
    return xa_be_a64_hc_rw_blks(
      al_tail(bids),
      al_if(al_is_null(nv), [&]() { return bm; }, [&]() { return al_put(bm, b, nv); }),
      valtbl,
      km
    );
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_hc_loops(auto hdrs, auto hm, auto preds_m, auto rn, auto rpo, auto blocks, auto blkidx, auto valtbl, auto bm, auto entry_ins, int64_t id, auto chg) {
  if (al_is_null(hdrs)) {
    return al_list(bm, entry_ins, id, chg);
  } else {
    const auto h = al_head(hdrs);
    const auto li = xa_air_opt_licm_loop_info(h, hm, preds_m, rn, rpo, bm, blocks, blkidx, valtbl);
    const auto bids = al_nth(int64_t{1}, li);
    const auto pre = al_nth(int64_t{2}, li);
    if (al_is_null(pre) || (!(al_truthy(xa_air_opt_lh_loop_safe_p(bids, bm))))) {
      return xa_be_a64_hc_loops(
        al_tail(hdrs),
        hm,
        preds_m,
        rn,
        rpo,
        blocks,
        blkidx,
        valtbl,
        bm,
        entry_ins,
        id,
        chg
      );
    } else {
      const auto cr = xa_be_a64_hc_count_blks(bids, bm, valtbl, AlMap{}, nullptr);
      const auto pr = xa_be_a64_hc_pick_n(al_tail(cr), al_head(cr), valtbl, int64_t{6}, id, AlMap{}, nullptr);
      const auto km = al_nth(int64_t{0}, pr);
      const auto pins = al_nth(int64_t{1}, pr);
      if (al_is_null(pins)) {
        return xa_be_a64_hc_loops(
          al_tail(hdrs),
          hm,
          preds_m,
          rn,
          rpo,
          blocks,
          blkidx,
          valtbl,
          bm,
          entry_ins,
          al_nth(int64_t{2}, pr),
          chg
        );
      } else {
        const auto bm1 = xa_be_a64_hc_rw_blks(bids, bm, valtbl, km);
        if (al_eq(pre, al_sym("entry"))) {
          return xa_be_a64_hc_loops(
            al_tail(hdrs),
            hm,
            preds_m,
            rn,
            rpo,
            blocks,
            blkidx,
            valtbl,
            bm1,
            xa_append_fast(entry_ins, pins),
            al_nth(int64_t{2}, pr),
            true
          );
        } else {
          const auto pv = al_get(bm1, pre);
          const auto npv = xa_air_opt_licm_vec_append(pv, int64_t{0}, al_len(pv), pins, nullptr);
          return xa_be_a64_hc_loops(
            al_tail(hdrs),
            hm,
            preds_m,
            rn,
            rpo,
            blocks,
            blkidx,
            valtbl,
            al_put(bm1, pre, npv),
            entry_ins,
            al_nth(int64_t{2}, pr),
            true
          );
        }
      }
    }
  }
}

/// Hoist up to 6 multi-instruction / >12-bit immediates out of call-free natural loops on AArch64.
[[nodiscard]] AlVal xa_be_a64_hoist_loop_consts(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blocks) ? al_len(blocks) : int64_t{0});
  const auto blkidx = xa_air_fn_blkidx(fn);
  if ((nb <= int64_t{1}) ||
    al_is_null(blkidx) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "isr")) ||
    (!(al_truthy(xa_air_opt_licm_has_retreat_p(blocks, int64_t{0}, nb, blkidx)))) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb)) ||
    al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(int64_t{0}, nb, nullptr), blocks))) {
    return fn;
  } else {
    const auto valtbl = xa_air_fn_valtbl(fn);
    const auto pri = xa_air_opt_blks_pri(blocks, blkidx);
    const auto preds_m = al_nth(int64_t{0}, pri);
    const auto rpo = al_nth(int64_t{1}, pri);
    const auto idom = al_nth(int64_t{2}, pri);
    const auto hm = xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, AlMap{});
    if (al_len(hm) == int64_t{0}) {
      return fn;
    } else {
      const auto rn = xa_air_opt_build_rpo_num(rpo, int64_t{0}, AlMap{});
      const auto bm0 = xa_air_opt_licm_bm_init(blocks, int64_t{0}, nb, AlMap{});
      const auto hdrs = xa_air_opt_licm_headers(rpo, hm, nullptr);
      const auto res = xa_be_a64_hc_loops(
        hdrs,
        hm,
        preds_m,
        rn,
        rpo,
        blocks,
        blkidx,
        valtbl,
        bm0,
        nullptr,
        int64_t{0},
        nullptr
      );
      if (!(al_truthy(al_nth(int64_t{3}, res)))) {
        return fn;
      } else {
        const auto blks = xa_air_opt_licm_blks_from_bm(blocks, int64_t{0}, nb, al_nth(int64_t{0}, res), nullptr);
        const auto blks2 = al_if(al_is_null(al_nth(int64_t{1}, res)), [&]() { return blks; }, [&]() { return xa_air_opt_licm_entry_pre(blks, al_nth(int64_t{1}, res), blkidx, valtbl); });
        return xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(blks2));
      }
    }
  }
}

