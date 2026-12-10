// [Alien pure view (cpp) | 57 fns, 0 structs | 2 effectful]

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
template <typename T> inline bool al_is_sym(const T& x) {
  if constexpr (requires { x.is_sym(); }) return x.is_sym();
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);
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
template <typename T> inline bool al_is_map(const T& x) {
  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);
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
template <std::size_t I, typename C> inline auto al_at_c(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { std::tuple_size<D>::value; }) {
    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);
    else return AlVal{};
  } else { return al_at(c, static_cast<int64_t>(I)); }
}
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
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
template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {
  using D = std::decay_t<C>;
  const int64_t lo0 = al_int(a), hi0 = al_int(b);
  if constexpr (std::is_same_v<D, std::string>) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);
    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);
    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));
  } else if constexpr (requires { c.begin(); c.size(); }) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);
    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);
    return D(c.begin() + lo, c.begin() + hi);
  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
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
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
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
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }

[[nodiscard]] AlVal xa_dws_sig(auto xs, auto k, auto acc);
[[nodiscard]] AlVal xa_dws_same_loop(auto wl, auto budget);
[[nodiscard]] AlVal xa_dws_same_level(auto x, auto y, auto wl, auto budget);
[[nodiscard]] AlVal xa_dws_step(auto s, auto n, auto fi, auto p, auto stk, auto lp, auto ln, auto acc);
[[nodiscard]] AlVal xa_dws_bare_dot_p(auto s, auto q, auto n);
[[nodiscard]] AlVal xa_dws_pad13(auto xs, auto i, auto info, auto acc);
[[nodiscard]] AlVal xa_dws_x64_label_loop(auto xs, auto dm, auto fl, auto cur, auto k, auto acc);
[[nodiscard]] AlVal xa_dws_a64_label_loop(auto xs, auto dm, auto fl, auto cur, auto k, auto acc);
[[nodiscard]] AlVal xa_dws_last_us(auto s, auto i);
[[nodiscard]] AlVal xa_dws_rows_of(auto as, auto m, auto acc);

/// Pack a file index and a 1-based line into a source position.
[[nodiscard]] AlVal xa_dws_src(auto file, auto line) {
  return al_fx_add(al_fx_mul(file, int64_t{16777216}), line);
}

/// File index of a source position.
[[nodiscard]] AlVal xa_dws_src_file(auto src) {
  return al_shr(src, int64_t{24});
}

/// Line of a source position.
[[nodiscard]] AlVal xa_dws_src_line(auto src) {
  return (src & int64_t{16777215});
}

/// Number of elements of the proper part of a list.
[[nodiscard]] AlVal xa_dws_plen(auto xs, auto n) {
  if (al_is_pair(xs)) {
    return xa_dws_plen(al_tail(xs), al_fx_add(n, int64_t{1}));
  } else {
    return n;
  }
}

/// Bucket key of a list form: `(head-name length signature)`, head-name "" for a non-symbol head, the signature
/// summarizing its first four arguments (symbols by name, numbers, a marker for anything else), so the structurally
/// equal forms the lookup needs share a key while unrelated forms of one shape (a deep `(fx+ (fx+ ...) v)` chain)
/// mostly do not.
[[nodiscard]] AlVal xa_dws_key(auto form) {
  return al_list(
    al_if(al_is_sym(al_head(form)), [&]() { return al_str(al_head(form)); }, [&]() { return ""; }),
    xa_dws_plen(form, int64_t{0}),
    xa_dws_sig(al_tail(form), int64_t{4}, nullptr)
  );
}

/// Signature string of up to `k` elements of `xs`.
[[nodiscard]] AlVal xa_dws_sig(auto xs, auto k, auto acc) {
  if ((k <= int64_t{0}) || (!al_is_pair(xs))) {
    return xa_dw_join(al_reverse(acc));
  } else {
    const auto x = al_head(xs);
    return xa_dws_sig(
      al_tail(xs),
      al_fx_sub(k, int64_t{1}),
      al_cons([&]() -> AlVal {
        if (al_is_sym(x)) {
          return al_cat(al_str(x), " ");
        } else if (al_is_int(x)) {
          return al_cat(al_str(x), " ");
        } else if (al_is_pair(x)) {
          return "( ";
        } else if (al_is_null(x)) {
          return "n ";
        } else {
          return "? ";
        }
      }(), acc)
    );
  }
}

/// True when forms `a` and `b` are structurally equal, compared level by level (the atoms of a list before its
/// sublists, so unrelated deep chains differ at once) with an explicit worklist and at most 4096 compared nodes
/// (nil beyond that: such a form keeps the enclosing position). Never recurses on the depth of the forms.
[[nodiscard]] AlVal xa_dws_same_p(auto a, auto b) {
  return xa_dws_same_loop(al_list(al_cons(a, b)), int64_t{4096});
}

/// Compare the pairs of the worklist `wl` within `budget` nodes.
[[nodiscard]] AlVal xa_dws_same_loop(auto wl, auto budget) {
  if (al_is_null(wl)) {
    return true;
  } else if (budget <= int64_t{0}) {
    return nullptr;
  } else {
    const auto x = al_head(al_head(wl));
    const auto y = al_tail(al_head(wl));
    if (al_eq(x, y)) {
      return xa_dws_same_loop(al_tail(wl), al_fx_sub(budget, int64_t{1}));
    } else if (al_is_pair(x) && al_is_pair(y)) {
      const auto r = xa_dws_same_level(x, y, al_tail(wl), al_fx_sub(budget, int64_t{1}));
      if (al_is_null(r)) {
        return nullptr;
      } else {
        return xa_dws_same_loop(al_head(r), al_tail(r));
      }
    } else if (al_is_pair(x) || al_is_pair(y) || al_is_vec(x) || al_is_vec(y)) {
      return nullptr;
    } else if (al_equal(x, y)) {
      return xa_dws_same_loop(al_tail(wl), al_fx_sub(budget, int64_t{1}));
    } else {
      return nullptr;
    }
  }
}

/// Match the elements of lists `x` and `y` one level deep: atoms now, sublist pairs queued onto `wl`. Returns
/// `(worklist . budget)`, or nil on a mismatch (different lengths, an atom against a list, unequal atoms).
[[nodiscard]] AlVal xa_dws_same_level(auto x, auto y, auto wl, auto budget) {
  if (budget < int64_t{0}) {
    return nullptr;
  } else if (al_is_pair(x) && al_is_pair(y)) {
    const auto a = al_head(x);
    const auto b = al_head(y);
    if (al_is_pair(a) && al_is_pair(b)) {
      return xa_dws_same_level(
        al_tail(x),
        al_tail(y),
        al_cons(al_cons(a, b), wl),
        al_fx_sub(budget, int64_t{1})
      );
    } else if (al_is_pair(a) || al_is_pair(b) || al_is_vec(a) || al_is_vec(b)) {
      if (al_is_vec(a) && al_is_vec(b) && al_equal(a, b)) {
        return xa_dws_same_level(al_tail(x), al_tail(y), wl, al_fx_sub(budget, int64_t{1}));
      } else {
        return nullptr;
      }
    } else if (al_eq(a, b) || al_equal(a, b)) {
      return xa_dws_same_level(al_tail(x), al_tail(y), wl, al_fx_sub(budget, int64_t{1}));
    } else {
      return nullptr;
    }
  } else if (al_is_pair(x) || al_is_pair(y)) {
    return nullptr;
  } else if (al_eq(x, y) || al_equal(x, y)) {
    return al_cons(wl, budget);
  } else {
    return nullptr;
  }
}

/// Line of offset `to` given that offset `from` is on line `line` (counts the newlines in between).
[[nodiscard]] AlVal xa_dws_line_at(auto s, auto from, auto to, auto line) {
  const auto nl = al_string_find(s, "\n", from);
  if ((nl < int64_t{0}) || (nl >= to)) {
    return line;
  } else {
    return xa_dws_line_at(s, al_fx_add(nl, int64_t{1}), to, al_fx_add(line, int64_t{1}));
  }
}

/// Lowercased name of a symbol, or nil.
[[nodiscard]] AlVal xa_dws_sym_name(auto x) {
  if (al_is_sym(x)) {
    return al_string_downcase(al_str(x));
  } else {
    return nullptr;
  }
}

/// The defined name of a `def`-like form: its plain symbol, or the first symbol of a generic header list.
[[nodiscard]] AlVal xa_dws_def_name(auto form) {
  const auto h = al_if(al_is_pair(al_tail(form)), [&]() { return al_head(al_tail(form)); }, [&]() { return nullptr; });
  if (al_is_sym(h)) {
    return xa_dws_sym_name(h);
  } else if (al_is_pair(h)) {
    return xa_dws_sym_name(al_head(h));
  } else {
    return nullptr;
  }
}

/// Context for the elements of list form `form` met in context `ctx`: inside a function (a name string) everything
/// stays in it; at top level, or in a module or impl body (`#(mod pfx)` / `#(impl tr ty)`), a definition opens its
/// function, `module` and `impl` forms open their bodies, and anything else records nothing.
[[nodiscard]] AlVal xa_dws_child_ctx(auto form, auto ctx) {
  const auto hd = xa_dws_sym_name(al_head(form));
  if (al_is_str(ctx)) {
    return ctx;
  } else if (al_is_null(hd)) {
    return nullptr;
  } else if (al_truthy(xa_dw_def_head_p(hd))) {
    const auto nm = xa_dws_def_name(form);
    if (al_is_null(nm)) {
      return nullptr;
    } else if (al_is_null(ctx)) {
      return nm;
    } else if (al_eq(al_at_c<0>(ctx), al_sym("mod"))) {
      return al_cat(al_at_c<1>(ctx), nm);
    } else {
      return xa_tr_impl_name(al_at_c<1>(ctx), al_at_c<2>(ctx), nm);
    }
  } else if (al_equal(hd, "module") && al_is_null(ctx)) {
    const auto m = xa_dws_def_name(form);
    if (al_is_null(m)) {
      return nullptr;
    } else {
      return std::vector<AlVal>{al_sym("mod"), al_cat(m, "/")};
    }
  } else if (al_equal(hd, "impl") &&
    al_is_pair(al_tail(form)) &&
    al_is_pair(al_head(al_tail(form))) &&
    al_is_pair(al_tail(al_head(al_tail(form))))) {
    const auto tr = xa_dws_sym_name(al_head(al_head(al_tail(form))));
    const auto ty = xa_dws_sym_name(al_head(al_tail(al_head(al_tail(form)))));
    if (al_truthy(tr) && al_truthy(ty)) {
      return std::vector<AlVal>{al_sym("impl"), tr, ty};
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when `form` is the reader's expansion of the quote prefix at `q` (`'x`, backquote, `,x`, `,@x`).
[[nodiscard]] AlVal xa_dws_quote_p(auto form, auto c) {
  const auto hd = xa_dws_sym_name(al_head(form));
  return (al_is_pair(al_tail(form)) &&
    al_is_null(al_tail(al_tail(form))) &&
    (((c == int64_t{39}) && al_equal(hd, "quote")) ||
      ((c == int64_t{96}) && al_equal(hd, "quasiquote")) ||
      ((c == int64_t{44}) && (al_equal(hd, "unquote") || al_equal(hd, "unquote-splicing")))));
}

/// Visit datum `form` of context `ctx` whose text starts at or after `p` (`stk` the open frames, `lp`/`ln` the last
/// offset whose line is known, `acc` the reversed records `(owner form src)`, a def's own record having form nil).
/// Returns `#(end lp ln acc)` once the frames close, or nil when the text and the forms disagree.
[[nodiscard]] AlVal xa_dws_visit(auto form, auto ctx, auto s, auto n, auto fi, auto p, auto stk, auto lp, auto ln, auto acc) {
  const auto q = xa_dw_skip_ws(s, p, n);
  if (q >= n) {
    return nullptr;
  } else {
    const auto c = al_at(s, q);
    if (!al_is_pair(form)) {
      return xa_dws_step(s, n, fi, xa_dw_skip_datum(s, q, n, int64_t{0}), stk, lp, ln, acc);
    } else if (c == int64_t{40}) {
      const auto ln2 = xa_dws_line_at(s, lp, q, ln);
      const auto src = xa_dws_src(fi, ln2);
      const auto cctx = xa_dws_child_ctx(form, ctx);
      const auto acc1 = al_if(al_is_str(ctx), [&]() { return al_cons(al_list(ctx, form, src), acc); }, [&]() { return acc; });
      const auto acc2 = al_if((al_is_str(cctx) && (!al_is_str(ctx))), [&]() { return al_cons(al_list(cctx, nullptr, src), acc1); }, [&]() { return acc1; });
      return xa_dws_step(
        s,
        n,
        fi,
        al_fx_add(q, int64_t{1}),
        al_cons(std::vector<AlVal>{int64_t{0}, form, cctx}, stk),
        q,
        ln2,
        acc2
      );
    } else if (al_truthy(xa_dws_quote_p(form, c))) {
      const auto ln2 = xa_dws_line_at(s, lp, q, ln);
      const auto acc1 = al_if(al_is_str(ctx), [&]() { return al_cons(al_list(ctx, form, xa_dws_src(fi, ln2)), acc); }, [&]() { return acc; });
      const auto w = [&]() -> AlVal {
        if ((c == int64_t{44}) &&
          (al_fx_add(q, int64_t{1}) < n) &&
          (al_at(s, al_fx_add(q, int64_t{1})) == int64_t{64})) {
          return int64_t{2};
        } else {
          return int64_t{1};
        }
      }();
      return xa_dws_visit(
        al_head(al_tail(form)),
        ctx,
        s,
        n,
        fi,
        al_fx_add(q, w),
        al_cons(std::vector<AlVal>{int64_t{1}, nullptr, ctx}, stk),
        q,
        ln2,
        acc1
      );
    } else {
      return nullptr;
    }
  }
}

/// Continue the walk after a datum ends at `p`: the next element of the innermost open list, its closing
/// parenthesis, the dotted tail before it, or the end of a quote wrapper. A bare `.` is checked first: the reader
/// folds `(a . nil)` into `(a)`, `(a . (b c))` into `(a b c)` and `(a . ,x)` into `(a unquote x)`, so the datum after
/// the dot is the whole remaining list (or atom), whatever shape it now has.
[[nodiscard]] AlVal xa_dws_step(auto s, auto n, auto fi, auto p, auto stk, auto lp, auto ln, auto acc) {
  if (al_is_null(stk)) {
    return std::vector<AlVal>{p, lp, ln, acc};
  } else {
    const auto fr = al_head(stk);
    if (al_at_c<0>(fr) == int64_t{1}) {
      return xa_dws_step(s, n, fi, p, al_tail(stk), lp, ln, acc);
    } else {
      const auto rest = al_at_c<1>(fr);
      const auto q = xa_dw_skip_ws(s, p, n);
      if (q >= n) {
        return nullptr;
      } else if (al_truthy(xa_dws_bare_dot_p(s, q, n))) {
        return xa_dws_visit(
          rest,
          al_at_c<2>(fr),
          s,
          n,
          fi,
          al_fx_add(q, int64_t{1}),
          al_cons(std::vector<AlVal>{int64_t{0}, nullptr, al_at_c<2>(fr)}, al_tail(stk)),
          lp,
          ln,
          acc
        );
      } else if (al_is_pair(rest)) {
        return xa_dws_visit(
          al_head(rest),
          al_at_c<2>(fr),
          s,
          n,
          fi,
          p,
          al_cons(std::vector<AlVal>{int64_t{0}, al_tail(rest), al_at_c<2>(fr)}, al_tail(stk)),
          lp,
          ln,
          acc
        );
      } else if (al_is_null(rest)) {
        if (al_at(s, q) == int64_t{41}) {
          return xa_dws_step(s, n, fi, al_fx_add(q, int64_t{1}), al_tail(stk), lp, ln, acc);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }
  }
}

/// True when the token at `q` is a bare `.` (the dotted-pair marker): a dot followed by a delimiter or the end.
[[nodiscard]] AlVal xa_dws_bare_dot_p(auto s, auto q, auto n) {
  return al_and(
    (al_at(s, q) == int64_t{46}),
    [&]() -> AlVal {
      return al_or(
        (al_fx_add(q, int64_t{1}) >= n),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto c = al_at(s, al_fx_add(q, int64_t{1}));
            return ((c <= int64_t{32}) ||
              (c == int64_t{40}) ||
              (c == int64_t{41}) ||
              (c == int64_t{34}) ||
              (c == int64_t{59}) ||
              (c == int64_t{39}) ||
              (c == int64_t{96}) ||
              (c == int64_t{44}));
          }();
        }
      );
    }
  );
}

/// Walk the top-level forms of one source text from offset `p`; the reversed records. A top-level form the walk
/// cannot follow keeps no records of its own and the text is skipped one datum ahead, so the other forms keep theirs.
[[nodiscard]] AlVal xa_dws_walk_top(auto forms, auto s, auto n, auto fi, auto p, auto lp, auto ln, auto acc) {
  if (al_is_null(forms)) {
    return acc;
  } else {
    const auto r = xa_dws_visit(al_head(forms), nullptr, s, n, fi, p, nullptr, lp, ln, acc);
    if (al_is_null(r)) {
      const auto q = xa_dw_skip_ws(s, p, n);
      if (q >= n) {
        return acc;
      } else {
        return xa_dws_walk_top(
          al_tail(forms),
          s,
          n,
          fi,
          xa_dw_skip_datum(s, q, n, int64_t{0}),
          lp,
          ln,
          acc
        );
      }
    } else {
      return xa_dws_walk_top(
        al_tail(forms),
        s,
        n,
        fi,
        al_at_c<0>(r),
        al_at_c<1>(r),
        al_at_c<2>(r),
        al_at_c<3>(r)
      );
    }
  }
}

/// Position records of source text `s` (file index `fi`): reversed `(owner form src)`, nil when unreadable.
[[nodiscard]] AlVal xa_dws_source_recs(auto s, auto fi) {
  const auto n = al_len(s);
  const auto start = al_if(((n >= int64_t{2}) && al_string_eq_at(s, int64_t{0}, "#!")), [&]() { return xa_std_tok_comment(s, int64_t{2}, n); }, [&]() { return int64_t{0}; });
  const auto pr = al_try_parse_lisp(s);
  if (!(al_eq(al_at_c<0>(pr), al_sym("ok")))) {
    return nullptr;
  } else {
    return xa_dws_walk_top(al_at_c<1>(pr), s, n, fi, start, int64_t{0}, int64_t{1}, nullptr);
  }
}

/// Add the records `recs` (latest first) to the tables `tb`: a def record sets the function's def position (the
/// earliest record wins, i.e. the later definition, as the compiler keeps it), a form record joins its bucket.
[[nodiscard]] AlVal xa_dws_add_recs(auto recs, auto tb) {
  if (al_is_null(recs)) {
    return tb;
  } else {
    const auto r = al_head(recs);
    const auto owner = al_head(r);
    const auto form = al_head(al_tail(r));
    const auto src = al_nth(int64_t{2}, r);
    const auto cur = al_get(tb, owner);
    const auto dsrc = al_if(al_is_null(cur), [&]() { return nullptr; }, [&]() { return al_at_c<0>(cur); });
    const auto km = al_if(al_is_null(cur), [&]() { return AlMap{}; }, [&]() { return al_at_c<1>(cur); });
    return xa_dws_add_recs(
      al_tail(recs),
      al_put(tb, owner, [&]() -> AlVal {
        if (al_is_null(form)) {
          return std::vector<AlVal>{
            al_if(al_is_null(dsrc), [&]() { return src; }, [&]() { return dsrc; }),
            km,
          };
        } else {
          const auto k = xa_dws_key(form);
          return std::vector<AlVal>{dsrc, al_put(km, k, al_cons(al_cons(form, src), al_get(km, k)))};
        }
      }())
    );
  }
}

/// Read every program source of `paths` (file indices from 1) into the function -> `#(def-src keymap)` tables.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xa_dws_tables(auto paths, auto fi, auto tb) {
  if (al_is_null(paths)) {
    return tb;
  } else {
    const auto r = al_try([=]() -> AlVal {
      return al_read_file(al_head(paths));
    });
    const auto txt = al_if((al_eq(al_at_c<0>(r), al_sym("ok")) && al_is_str(al_at_c<1>(r))), [&]() { return al_at_c<1>(r); }, [&]() { return nullptr; });
    return xa_dws_tables(
      al_tail(paths),
      al_fx_add(fi, int64_t{1}),
      al_if(al_is_null(txt), [&]() { return tb; }, [&]() { return xa_dws_add_recs(xa_dws_source_recs(txt, fi), tb); })
    );
  }
}

/// The `-g` debug context stored on the compiler module: `#(xa-dwarf tables checkpoints)` for program sources `paths`.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xa_dws_ctx(auto paths) {
  return std::vector<AlVal>{
    al_sym("xa-dwarf"),
    xa_dws_tables(paths, int64_t{1}, AlMap{}),
    nullptr,
  };
}

/// Debug info of definition `fname` under `-g`: its own table, else that of its source owner (lambda owner or generic
/// function of a trait specialization); nil without `-g` or when the function has no table.
[[nodiscard]] AlVal xa_dws_def_info(auto fname, auto cmod) {
  const auto d = xa_cmod_xcmdbg(cmod);
  if (!al_is_vec(d)) {
    return nullptr;
  } else {
    const auto hit = al_get(al_at_c<1>(d), fname);
    if (al_is_null(hit)) {
      return al_get(al_at_c<1>(d), xa_dw_line_key(fname));
    } else {
      return hit;
    }
  }
}

/// Definition record `def` with field 13 set to the `-g` debug info of `fname` (unchanged when there is none).
[[nodiscard]] AlVal xa_dws_def_with_info(auto def, auto fname, auto cmod) {
  const auto info = xa_dws_def_info(fname, cmod);
  if (al_is_null(info) || al_is_null(al_at_c<0>(info))) {
    return def;
  } else {
    return al_append(def, al_list(info));
  }
}

/// Rebuilt definition record `nd` with the debug field 13 of the original record `d` carried over (fields up to 12
/// padded with nil), for the passes that keep only the first fields.
[[nodiscard]] AlVal xa_dws_def_keep(auto d, auto nd) {
  if (xa_list_len(d) > int64_t{13}) {
    return xa_dws_pad13(nd, int64_t{0}, al_nth(int64_t{13}, d), nullptr);
  } else {
    return nd;
  }
}

/// The first 13 fields of `xs` (nil-padded) followed by `info`.
[[nodiscard]] AlVal xa_dws_pad13(auto xs, auto i, auto info, auto acc) {
  if (i >= int64_t{13}) {
    return al_reverse(al_cons(info, acc));
  } else {
    return xa_dws_pad13(
      al_if(al_is_pair(xs), [&]() { return al_tail(xs); }, [&]() { return nullptr; }),
      al_fx_add(i, int64_t{1}),
      info,
      al_cons(al_if(al_is_pair(xs), [&]() { return al_head(xs); }, [&]() { return nullptr; }), acc)
    );
  }
}

/// Best candidate position of `form` among `cs`: the nearest at or after the current position `cur`, else the
/// nearest before it; nil when no candidate is structurally equal.
[[nodiscard]] AlVal xa_dws_pick(auto cs, auto form, auto cur, auto after, auto before) {
  if (al_is_null(cs)) {
    if (al_is_null(after)) {
      return before;
    } else {
      return after;
    }
  } else {
    const auto c = al_head(cs);
    if (!(al_truthy(xa_dws_same_p(al_head(c), form)))) {
      return xa_dws_pick(al_tail(cs), form, cur, after, before);
    } else {
      const auto s = al_tail(c);
      if (s >= cur) {
        return xa_dws_pick(
          al_tail(cs),
          form,
          cur,
          al_if((al_is_null(after) || (s < after)), [&]() { return s; }, [&]() { return after; }),
          before
        );
      } else {
        return xa_dws_pick(
          al_tail(cs),
          form,
          cur,
          after,
          al_if((al_is_null(before) || (s > before)), [&]() { return s; }, [&]() { return before; })
        );
      }
    }
  }
}

/// Source position of list form `form` for the debug slot `d`, or nil when it has no different known line.
[[nodiscard]] AlVal xa_dws_l_src(auto form, auto d) {
  const auto cs = al_get(al_at_c<1>(d), xa_dws_key(form));
  const auto s = al_if(al_is_null(cs), [&]() { return nullptr; }, [&]() { return xa_dws_pick(cs, form, al_at_c<0>(d), nullptr, nullptr); });
  if (al_is_null(s) || (s == al_at_c<0>(d))) {
    return nullptr;
  } else {
    return s;
  }
}

/// `-g` twin of the list arm of `xa-air-l-eval`: lower `expr` at its own line when it has one.
[[nodiscard]] AlVal xa_dws_l_eval_call(auto expr, auto env, auto in_tail, auto want_mv, auto kstk, auto st) {
  const auto d = xa_air_l_st_dbg(st);
  const auto s = xa_dws_l_src(expr, d);
  if (al_is_null(s)) {
    return xa_air_l_eval_call(expr, env, in_tail, want_mv, kstk, st);
  } else {
    return xa_air_l_eval_call(
      expr,
      env,
      in_tail,
      want_mv,
      al_cons(al_list(al_sym("dbg-src"), al_at_c<0>(d)), kstk),
      xa_air_l_st_set_dbg(st, std::vector<AlVal>{s, al_at_c<1>(d)})
    );
  }
}

/// `-g` twin of `xa-air-l-eval-cond`: lower a branch condition at its own line when it has one.
[[nodiscard]] AlVal xa_dws_l_eval_cond(auto test, auto env, auto true_blk, auto false_blk, auto allow_t, auto allow_f, auto kstk, auto st) {
  const auto d = xa_air_l_st_dbg(st);
  const auto s = al_if(al_is_pair(test), [&]() { return xa_dws_l_src(test, d); }, [&]() { return nullptr; });
  if (al_is_null(s)) {
    return xa_air_l_eval_cond_at(test, env, true_blk, false_blk, allow_t, allow_f, kstk, st);
  } else {
    return xa_air_l_eval_cond_at(
      test,
      env,
      true_blk,
      false_blk,
      allow_t,
      allow_f,
      al_cons(al_list(al_sym("dbg-src"), al_at_c<0>(d)), kstk),
      xa_air_l_st_set_dbg(st, std::vector<AlVal>{s, al_at_c<1>(d)})
    );
  }
}

/// Restore the current source position `src` saved by a `dbg-src` frame.
[[nodiscard]] AlVal xa_dws_l_restore(auto st, auto src) {
  const auto d = xa_air_l_st_dbg(st);
  if (al_is_null(d)) {
    return st;
  } else {
    return xa_air_l_st_set_dbg(st, std::vector<AlVal>{src, al_at_c<1>(d)});
  }
}

/// Instruction `ins` stamped with the current position of debug slot `d` when it has no `src` yet.
[[nodiscard]] AlVal xa_dws_l_stamp(auto ins, auto d) {
  const auto is_inst = (al_is_vec(ins) ? al_eq(al_at_c<0>(ins), al_sym("air-inst")) : (al_is_pair(ins) && al_eq(al_head(ins), al_sym("air-inst"))));
  if ((!al_truthy(is_inst)) || al_is_null(al_at_c<0>(d)) || (!al_is_null(xa_air_inst_src(ins)))) {
    return ins;
  } else {
    return xa_air_mk_inst(
      xa_air_inst_dsts(ins),
      xa_air_inst_op(ins),
      xa_air_inst_args(ins),
      xa_air_inst_facts(ins),
      al_at_c<0>(d),
      xa_air_inst_attrs(ins)
    );
  }
}

/// Terminator `term` stamped with the current position of debug slot `d` when it has no `src` yet.
[[nodiscard]] AlVal xa_dws_l_stamp_term(auto term, auto d) {
  const auto is_term = (al_is_vec(term) ? al_eq(al_at_c<0>(term), al_sym("air-term")) : (al_is_pair(term) && al_eq(al_head(term), al_sym("air-term"))));
  if ((!al_truthy(is_term)) || al_is_null(al_at_c<0>(d)) || (!al_is_null(xa_air_term_src(term)))) {
    return term;
  } else {
    return xa_air_mk_term(
      xa_air_term_op(term),
      xa_air_term_args(term),
      al_at_c<0>(d),
      xa_air_term_attrs(term)
    );
  }
}

/// Compiler module `cmod` with an empty checkpoint list (unchanged when `-g` is off or the list is empty).
[[nodiscard]] AlVal xa_dws_x64_reset(auto cmod) {
  const auto d = xa_cmod_xcmdbg(cmod);
  if ((!al_is_vec(d)) || al_is_null(al_at_c<2>(d))) {
    return cmod;
  } else {
    return xa_cmod_upd(
      cmod,
      al_sym(":dbg"),
      std::vector<AlVal>{al_at_c<0>(d), al_at_c<1>(d), nullptr}
    );
  }
}

/// Codegen state `st` with a checkpoint for AIR-L instruction `i` of `insts` (unchanged without `-g` or position).
[[nodiscard]] AlVal xa_dws_x64_ckpt_at(auto insts, auto i, auto st) {
  const auto d = xa_cmod_xcmdbg(al_nth(int64_t{2}, st));
  if (!al_is_vec(d)) {
    return st;
  } else {
    const auto src = xa_air_inst_src(xa_air_v_inst_at(insts, i));
    if (al_is_null(src)) {
      return st;
    } else {
      return al_list(
        al_nth(int64_t{0}, st),
        al_nth(int64_t{1}, st),
        xa_cmod_upd(
          al_nth(int64_t{2}, st),
          al_sym(":dbg"),
          std::vector<AlVal>{
            al_at_c<0>(d),
            al_at_c<1>(d),
            al_cons(al_list(al_nth(int64_t{0}, st), al_nth(int64_t{1}, st), src), al_at_c<2>(d)),
          }
        )
      );
    }
  }
}

/// Checkpoint at the end of a block's separately lowered instructions: the first instruction fused into the
/// terminator, when there is one.
[[nodiscard]] AlVal xa_dws_x64_ckpt_end(auto insts, auto n, auto st) {
  if ((!(al_is_vec(xa_cmod_xcmdbg(al_nth(int64_t{2}, st))))) || (n >= xa_air_v_ninsts(insts))) {
    return st;
  } else {
    return xa_dws_x64_ckpt_at(insts, n, st);
  }
}

/// `(instruction . src)` pairs of the reversed IR list `pos`, split by the checkpoints `ks` (latest first) whose
/// list `w` (0 hot, 1 cold) marks where each one began; prepended to `acc` in program order.
[[nodiscard]] AlVal xa_dws_x64_assign(auto pos, auto ks, auto w, auto acc) {
  if (al_is_null(ks) || (!al_is_pair(pos))) {
    return acc;
  } else if (al_eq(pos, al_nth(w, al_head(ks)))) {
    return xa_dws_x64_assign(pos, al_tail(ks), w, acc);
  } else {
    return xa_dws_x64_assign(
      al_tail(pos),
      ks,
      w,
      al_cons(al_cons(al_head(pos), al_nth(int64_t{2}, al_head(ks))), acc)
    );
  }
}

/// Bucket the `(instruction . src)` pairs `rev` (reverse program order) by instruction content.
[[nodiscard]] AlVal xa_dws_x64_bucket(auto rev, auto m) {
  if (al_is_null(rev)) {
    return m;
  } else {
    const auto ins = al_head(al_head(rev));
    return xa_dws_x64_bucket(al_tail(rev), al_put(m, ins, al_cons(al_head(rev), al_get(m, ins))));
  }
}

/// The content -> `(object . src)` map of one function's freshly lowered IR `st3`, or nil without `-g`.
[[nodiscard]] AlVal xa_dws_x64_map(auto st3) {
  const auto d = xa_cmod_xcmdbg(al_nth(int64_t{2}, st3));
  if ((!al_is_vec(d)) || al_is_null(al_at_c<2>(d))) {
    return nullptr;
  } else {
    const auto hot = xa_dws_x64_assign(al_nth(int64_t{0}, st3), al_at_c<2>(d), int64_t{0}, nullptr);
    const auto cold = xa_dws_x64_assign(al_nth(int64_t{1}, st3), al_at_c<2>(d), int64_t{1}, nullptr);
    return xa_dws_x64_bucket(al_reverse(al_append(hot, cold)), AlMap{});
  }
}

/// Remove the entry for object `ins` from bucket `es`: `(src . remaining)`, or nil when absent.
[[nodiscard]] AlVal xa_dws_take_eq(auto es, auto ins, auto pre) {
  if (al_is_null(es)) {
    return nullptr;
  } else if (al_eq(al_head(al_head(es)), ins)) {
    return al_cons(al_tail(al_head(es)), xa_rev_prepend(pre, al_tail(es)));
  } else {
    return xa_dws_take_eq(al_tail(es), ins, al_cons(al_head(es), pre));
  }
}

/// Final IR `ir` of function `fn-lbl` with its `xdbg_*` labels and, right after the entry label, the marker label
/// `xdbg_<fn>_m` that tells the production peephole to look past them (`ir` unchanged when `dm` is nil).
[[nodiscard]] AlVal xa_dws_x64_label(auto ir, auto dm, auto fn_lbl) {
  if (al_is_null(dm) || (!al_is_pair(ir))) {
    return ir;
  } else {
    const auto fl = al_if(al_is_str(fn_lbl), [&]() { return fn_lbl; }, [&]() { return al_format_sexp(fn_lbl); });
    const auto out = xa_dws_x64_label_loop(al_tail(ir), dm, fl, nullptr, int64_t{0}, nullptr);
    return al_cons(al_head(ir), al_cons(al_list(int64_t{0}, xa_dw_join(al_list("xdbg_", fl, "_m"))), out));
  }
}

/// Walk the final IR, inserting a label wherever the instruction's position differs from `cur`. Never before a
/// tail-call store (op 150): the encoder fuses it with the instruction before it unless a label intervenes.
[[nodiscard]] AlVal xa_dws_x64_label_loop(auto xs, auto dm, auto fl, auto cur, auto k, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    if ((!al_is_pair(ins)) || al_eq(al_head(ins), int64_t{0}) || al_eq(al_head(ins), int64_t{150})) {
      return xa_dws_x64_label_loop(al_tail(xs), dm, fl, cur, k, al_cons(ins, acc));
    } else {
      const auto hit = xa_dws_take_eq(al_get(dm, ins), ins, nullptr);
      const auto src = al_if(al_is_null(hit), [&]() { return nullptr; }, [&]() { return al_head(hit); });
      const auto dm1 = al_if(al_is_null(hit), [&]() { return dm; }, [&]() { return al_put(dm, ins, al_tail(hit)); });
      if (al_is_null(src) || al_eq(src, cur)) {
        return xa_dws_x64_label_loop(al_tail(xs), dm1, fl, cur, k, al_cons(ins, acc));
      } else {
        return xa_dws_x64_label_loop(
          al_tail(xs),
          dm1,
          fl,
          src,
          al_fx_add(k, int64_t{1}),
          al_cons(ins, al_cons(al_list(int64_t{0}, xa_dw_join(al_list("xdbg_", fl, "_", al_str(k), "_", al_str(src)))), acc))
        );
      }
    }
  }
}

/// True for a `-g` statement or marker label instruction.
[[nodiscard]] AlVal xa_dws_dbg_label_p(auto ins) {
  return al_and(
    al_is_pair(ins),
    [&]() -> AlVal {
      return al_and(
        al_eq(al_head(ins), int64_t{0}),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(al_tail(ins)),
            [&]() -> AlVal {
              return al_and(
                al_is_str(al_head(al_tail(ins))),
                [&]() -> AlVal {
                  return xa_dw_prefix_p(al_head(al_tail(ins)), "xdbg_");
                }
              );
            }
          );
        }
      );
    }
  );
}

/// True when function IR `insts` carries `-g` statement labels (the marker label right after its entry label, which
/// may follow an entry align16/align32).
[[nodiscard]] AlVal xa_dws_ir_marked_p(auto insts) {
  if (al_is_pair(insts) &&
    al_is_pair(al_head(insts)) &&
    (al_equal(al_head(insts), sexp(int64_t{51})) ||
      al_equal(al_head(insts), sexp(int64_t{191})))) {
    return xa_dws_ir_marked_p(al_tail(insts));
  } else {
    return al_and(
      al_is_pair(insts),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(al_tail(insts)),
          [&]() -> AlVal {
            return xa_dws_dbg_label_p(al_head(al_tail(insts)));
          }
        );
      }
    );
  }
}

/// Remove the statement labels of `xs`: `(stripped . anchors)`, anchors mapping instruction content to the
/// `(object . labels)` entries (program order) of the instructions they preceded.
[[nodiscard]] AlVal xa_dws_split(auto xs, auto pend, auto acc, auto m) {
  if (al_is_null(xs)) {
    return al_cons(al_reverse(acc), m);
  } else if (al_truthy(xa_dws_dbg_label_p(al_head(xs)))) {
    return xa_dws_split(al_tail(xs), al_cons(al_head(xs), pend), acc, m);
  } else if (al_is_null(pend) || (!al_is_pair(al_head(xs))) || al_eq(al_head(al_head(xs)), int64_t{0})) {
    return xa_dws_split(al_tail(xs), pend, al_cons(al_head(xs), acc), m);
  } else {
    const auto ins = al_head(xs);
    return xa_dws_split(
      al_tail(xs),
      nullptr,
      al_cons(ins, acc),
      al_put(m, ins, al_append(al_get(m, ins), al_list(al_cons(ins, al_reverse(pend)))))
    );
  }
}

/// Put the anchored labels of `m` back before their instruction objects in the peephole output `xs`.
[[nodiscard]] AlVal xa_dws_merge(auto xs, auto m, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    if ((!al_is_pair(ins)) || al_eq(al_head(ins), int64_t{0})) {
      return xa_dws_merge(al_tail(xs), m, al_cons(ins, acc));
    } else {
      const auto hit = xa_dws_take_eq(al_get(m, ins), ins, nullptr);
      if (al_is_null(hit)) {
        return xa_dws_merge(al_tail(xs), m, al_cons(ins, acc));
      } else {
        return xa_dws_merge(
          al_tail(xs),
          al_put(m, ins, al_tail(hit)),
          al_cons(ins, xa_rev_prepend(al_head(hit), acc))
        );
      }
    }
  }
}

/// The `-O2` (`o2` true) or `-O1` production peephole of marked IR `insts`, statement labels kept in place.
[[nodiscard]] AlVal xa_dws_peep(auto insts, auto o2) {
  const auto sp = xa_dws_split(al_tail(al_tail(insts)), nullptr, nullptr, AlMap{});
  const auto plain = al_cons(al_head(insts), al_head(sp));
  const auto res = al_if(al_truthy(o2), [&]() { return xa_peephole_o2(plain); }, [&]() { return xa_peephole(plain); });
  if (al_is_pair(res)) {
    return al_cons(al_head(res), al_cons(al_head(al_tail(insts)), xa_dws_merge(al_tail(res), al_tail(sp), nullptr)));
  } else {
    return res;
  }
}

/// Checkpoint at the end of an AArch64 block's separately lowered instructions: the first instruction fused into the
/// terminator when present, else the terminator's own position.
[[nodiscard]] AlVal xa_dws_a64_ckpt_end(auto insts, auto n, auto term, auto st) {
  const auto d = xa_cmod_xcmdbg(al_nth(int64_t{2}, st));
  if (!al_is_vec(d)) {
    return st;
  } else {
    const auto src = [&]() -> AlVal {
      if ((n < xa_air_v_ninsts(insts)) &&
        (!(al_is_null(xa_air_inst_src(xa_air_v_inst_at(insts, n)))))) {
        return xa_air_inst_src(xa_air_v_inst_at(insts, n));
      } else if ((!al_is_null(term)) && (!al_is_null(xa_air_term_src(term)))) {
        return xa_air_term_src(term);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(src)) {
      return st;
    } else {
      return al_list(
        al_nth(int64_t{0}, st),
        al_nth(int64_t{1}, st),
        xa_cmod_upd(
          al_nth(int64_t{2}, st),
          al_sym(":dbg"),
          std::vector<AlVal>{
            al_at_c<0>(d),
            al_at_c<1>(d),
            al_cons(al_list(al_nth(int64_t{0}, st), al_nth(int64_t{1}, st), src), al_at_c<2>(d)),
          }
        )
      );
    }
  }
}

/// Store the freshly lowered AArch64 instruction -> position map `dm` in slot 2 of `cmod`'s `:dbg` vector so the
/// post-peephole pass can attach `xdbg_*` labels without changing `xa-be-a64-emit-fn-body-ex`'s return shape.
[[nodiscard]] AlVal xa_dws_a64_save_map(auto cmod, auto dm) {
  const auto d = xa_cmod_xcmdbg(cmod);
  if (!al_is_vec(d)) {
    return cmod;
  } else {
    return xa_cmod_upd(cmod, al_sym(":dbg"), std::vector<AlVal>{al_at_c<0>(d), al_at_c<1>(d), dm});
  }
}

/// True for an AArch64 IR entry that is a label, alignment directive or inline data word rather than an instruction.
[[nodiscard]] AlVal xa_dws_a64_non_ins_p(auto ins) {
  return al_or(
    (!al_is_pair(ins)),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto op = al_head(ins);
        return (al_eq(op, al_sym("lbl")) ||
          al_eq(op, al_sym("align8")) ||
          al_eq(op, al_sym("align16")) ||
          al_eq(op, al_sym("align32")) ||
          al_eq(op, al_sym("zeros")) ||
          al_eq(op, al_sym("u64")) ||
          al_eq(op, al_sym("u64-lbl")) ||
          al_eq(op, al_sym("bytes")) ||
          al_eq(op, al_sym("air-mark")));
      }();
    }
  );
}

/// Final AArch64 IR `ir` of function `fn-lbl` with its zero-size `(lbl "xdbg_<fn>_<k>_<src>")` statement labels
/// (`ir` unchanged when `-g` is off or `cmod` holds no instruction position map).
[[nodiscard]] AlVal xa_dws_a64_label(auto ir, auto cmod, auto fn_lbl) {
  const auto d = xa_cmod_xcmdbg(cmod);
  if ((!al_is_vec(d)) || (!al_is_map(al_at_c<2>(d))) || (!al_is_pair(ir))) {
    return ir;
  } else {
    const auto fl = al_if(al_is_str(fn_lbl), [&]() { return fn_lbl; }, [&]() { return al_format_sexp(fn_lbl); });
    return al_cons(al_head(ir), xa_dws_a64_label_loop(al_tail(ir), al_at_c<2>(d), fl, nullptr, int64_t{0}, nullptr));
  }
}

/// Walk final AArch64 IR, inserting `(lbl "xdbg_<fn>_<k>_<src>")` wherever the instruction's position changes.
[[nodiscard]] AlVal xa_dws_a64_label_loop(auto xs, auto dm, auto fl, auto cur, auto k, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(xs);
    if (al_truthy(xa_dws_a64_non_ins_p(ins))) {
      return xa_dws_a64_label_loop(al_tail(xs), dm, fl, cur, k, al_cons(ins, acc));
    } else {
      const auto hit = xa_dws_take_eq(al_get(dm, ins), ins, nullptr);
      const auto src = al_if(al_is_null(hit), [&]() { return nullptr; }, [&]() { return al_head(hit); });
      const auto dm1 = al_if(al_is_null(hit), [&]() { return dm; }, [&]() { return al_put(dm, ins, al_tail(hit)); });
      if (al_is_null(src) || al_eq(src, cur)) {
        return xa_dws_a64_label_loop(al_tail(xs), dm1, fl, cur, k, al_cons(ins, acc));
      } else {
        return xa_dws_a64_label_loop(
          al_tail(xs),
          dm1,
          fl,
          src,
          al_fx_add(k, int64_t{1}),
          al_cons(ins, al_cons(al_list(
            al_sym("lbl"),
            xa_dw_join(al_list("xdbg_", fl, "_", al_str(k), "_", al_str(src)))
          ), acc))
        );
      }
    }
  }
}

/// Parse `xdbg_<fn>_<k>_<src>`: `(k . src)`, or nil for any other label.
[[nodiscard]] AlVal xa_dws_parse_label(auto l) {
  if (!(al_is_str(l) && al_truthy(xa_dw_prefix_p(l, "xdbg_")))) {
    return nullptr;
  } else {
    const auto u2 = xa_dws_last_us(l, al_fx_sub(al_len(l), int64_t{1}));
    const auto u1 = al_if((u2 > int64_t{0}), [&]() { return xa_dws_last_us(l, al_fx_sub(u2, int64_t{1})); }, [&]() { return int64_t{-1}; });
    if (u1 < int64_t{5}) {
      return nullptr;
    } else {
      const auto k = xa_dw_digits(al_sub(l, al_fx_add(u1, int64_t{1}), u2), int64_t{0});
      const auto src = xa_dw_digits(l, al_fx_add(u2, int64_t{1}));
      if (al_is_null(k) || al_is_null(src)) {
        return nullptr;
      } else {
        return al_cons(k, src);
      }
    }
  }
}

/// Index of the last `_` at or before `i`, or -1.
[[nodiscard]] AlVal xa_dws_last_us(auto s, auto i) {
  if (i < int64_t{0}) {
    return int64_t{-1};
  } else if (al_at(s, i) == int64_t{95}) {
    return i;
  } else {
    return xa_dws_last_us(s, al_fx_sub(i, int64_t{1}));
  }
}

/// Address -> `(k . src)` map of the `xdbg_*` labels of `lbls` in `[lo, hi)`; at one address the label with the
/// larger k (the later one, which the following bytes belong to) wins.
[[nodiscard]] AlVal xa_dws_label_map(auto lbls, auto tbl, auto lo, auto hi, auto m) {
  if (al_is_null(lbls)) {
    return m;
  } else {
    const auto l = al_head(lbls);
    const auto ks = xa_dws_parse_label(l);
    const auto a = al_if(al_is_null(ks), [&]() { return nullptr; }, [&]() { return xa_dw_lbl_addr(al_get(tbl, l)); });
    const auto old = al_if(al_is_int(a), [&]() { return al_get(m, a); }, [&]() { return nullptr; });
    return xa_dws_label_map(
      al_tail(lbls),
      tbl,
      lo,
      hi,
      al_if((al_is_int(a) && (a >= lo) && (a < hi) && (al_is_null(old) || (al_head(ks) > al_head(old)))), [&]() { return al_put(m, a, ks); }, [&]() { return m; })
    );
  }
}

/// Ascending `(addr . src)` statement rows from the final label table `tbl`, code range `[lo, hi)`.
[[nodiscard]] AlVal xa_dws_label_rows(auto tbl, auto lo, auto hi) {
  const auto m = xa_dws_label_map(al_map_keys(tbl), tbl, lo, hi, AlMap{});
  return xa_dws_rows_of(xa_dwc_isort(al_map_keys(m)), m, nullptr);
}

/// `(addr . src)` of the ascending addresses `as` from the address -> `(k . src)` map `m`.
[[nodiscard]] AlVal xa_dws_rows_of(auto as, auto m, auto acc) {
  if (al_is_null(as)) {
    return al_reverse(acc);
  } else {
    return xa_dws_rows_of(
      al_tail(as),
      m,
      al_cons(al_cons(al_head(as), al_tail(al_get(m, al_head(as)))), acc)
    );
  }
}

