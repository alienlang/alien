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
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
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
template <typename T> inline bool al_is_sym(const T& x) {
  if constexpr (requires { x.is_sym(); }) return x.is_sym();
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);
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
template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    for (const auto& e : xs) { if (al_equal(x, e)) return true; }
    return false;
  } else { (void)x; (void)xs; return false; }
}
template <typename K, typename C> inline AlVal al_assoc(const K&, const C&) { return nullptr; }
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}

[[nodiscard]] AlVal xan_t21c_parse_rec(auto e, auto tp_set, auto depth, auto nodes, auto root);
[[nodiscard]] AlVal xan_t21c_collect_term_vars(auto ts, auto acc);
[[nodiscard]] AlVal xan_t21c_coeffs_nonneg_p(auto ts);
[[nodiscard]] AlVal xan_t21c_find_self_anchor_loop(auto pents, auto v);

/// Surface parse node cap per linear length expression (Wave-T21 Section 4.2).
[[nodiscard]] AlVal xan_t21c_max_nodes() {
  return int64_t{32};
}

/// Surface parse nesting depth cap per linear length expression.
[[nodiscard]] AlVal xan_t21c_max_depth() {
  return int64_t{8};
}

/// Distinct length variable cap per linear length expression.
[[nodiscard]] AlVal xan_t21c_max_vars() {
  return int64_t{8};
}

/// Surface literal and final canonical coefficient bound ([-1048576, 1048576]).
[[nodiscard]] AlVal xan_t21c_max_lit() {
  return int64_t{1048576};
}

/// Intermediate exact arithmetic work bound ([-2^30, 2^30]).
[[nodiscard]] AlVal xan_t21c_max_work() {
  return int64_t{1073741824};
}

/// True when a type-position length expression is a compound list rather than an atom.
[[nodiscard]] AlVal xan_t21c_lin_shape_p(auto x) {
  return al_and(
    al_is_pair(x),
    [&]() -> AlVal {
      return al_and(
        xan_proper_list_p(x),
        [&]() -> AlVal {
          return (al_is_sym(al_head(x)) && (!al_is_null(al_head(x))) && (!(al_eq(al_head(x), true))));
        }
      );
    }
  );
}

/// Build a C10 fail-closed diagnostic for an unmodelled linear-length obligation.
[[nodiscard]] AlVal xan_t21c_c10(auto ctx, auto reason) {
  return al_cons(nullptr, al_cat("Unmodelled length obligation in ", ctx, ": ", reason));
}

/// Test whether an exact integer lies within the symmetric bound [-lim, lim].
// local
[[nodiscard]] AlVal xan_t21c_in_bound_p(auto v, auto lim) {
  return ((v >= (int64_t{0} - lim)) && (v <= lim));
}

/// Compare two symbols by their lowercased string names for canonical term ordering.
// local
[[nodiscard]] AlVal xan_t21c_sym_lt_p(auto a, auto b) {
  const auto sa = al_string_downcase(al_str(a));
  const auto sb = al_string_downcase(al_str(b));
  return xan_str_lt_loop(sa, sb, int64_t{0}, al_len(sa), al_len(sb));
}

/// Merge two sorted (sym . coeff) term lists with exact addition, checking intermediate bounds.
// local
[[nodiscard]] AlVal xan_t21c_merge_terms(auto as, auto bs, auto acc) {
  if (al_is_null(as) && al_is_null(bs)) {
    return al_cons(true, al_reverse(acc));
  } else if (al_is_null(as)) {
    return al_cons(true, xan_rev_append(acc, bs));
  } else if (al_is_null(bs)) {
    return al_cons(true, xan_rev_append(acc, as));
  } else {
    const auto a = al_head(as);
    const auto b = al_head(bs);
    const auto va = al_head(a);
    const auto vb = al_head(b);
    if (al_eq(va, vb)) {
      const auto c = (al_tail(a) + al_tail(b));
      if (!(al_truthy(xan_t21c_in_bound_p(c, xan_t21c_max_work())))) {
        return al_cons(nullptr, "budget");
      } else {
        return xan_t21c_merge_terms(
          al_tail(as),
          al_tail(bs),
          al_if((c == int64_t{0}), [&]() { return acc; }, [&]() { return al_cons(al_cons(va, c), acc); })
        );
      }
    } else if (al_truthy(xan_t21c_sym_lt_p(va, vb))) {
      return xan_t21c_merge_terms(al_tail(as), bs, al_cons(a, acc));
    } else {
      return xan_t21c_merge_terms(as, al_tail(bs), al_cons(b, acc));
    }
  }
}

/// Scale every coefficient in a term list by a non-negative integer k, checking intermediate bounds.
// local
[[nodiscard]] AlVal xan_t21c_scale_terms(auto ts, auto k, auto acc) {
  if (al_is_null(ts)) {
    return al_cons(true, al_reverse(acc));
  } else if (k == int64_t{0}) {
    return al_cons(true, nullptr);
  } else {
    const auto c = (al_tail(al_head(ts)) * k);
    if (!(al_truthy(xan_t21c_in_bound_p(c, xan_t21c_max_work())))) {
      return al_cons(nullptr, "budget");
    } else {
      return xan_t21c_scale_terms(al_tail(ts), k, al_cons(al_cons(al_head(al_head(ts)), c), acc));
    }
  }
}

/// Negate every coefficient in a term list, checking intermediate bounds.
// local
[[nodiscard]] AlVal xan_t21c_neg_terms(auto ts, auto acc) {
  if (al_is_null(ts)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto c = (int64_t{0} - al_tail(al_head(ts)));
    if (!(al_truthy(xan_t21c_in_bound_p(c, xan_t21c_max_work())))) {
      return al_cons(nullptr, "budget");
    } else {
      return xan_t21c_neg_terms(al_tail(ts), al_cons(al_cons(al_head(al_head(ts)), c), acc));
    }
  }
}

/// Add two canonical linear forms (c0 . terms), enforcing the intermediate work and variable caps.
// local
[[nodiscard]] AlVal xan_t21c_lin_add(auto l1, auto l2) {
  const auto c0 = (al_head(l1) + al_head(l2));
  if (!(al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_work())))) {
    return al_cons(nullptr, "budget");
  } else {
    return xan_let_ok(
      (ts(xan_t21c_merge_terms(al_tail(l1), al_tail(l2), nullptr)))(),
      al_if((xan_proper_list_len(ts) > xan_t21c_max_vars()), [&]() { return al_cons(nullptr, "budget"); }, [&]() { return al_cons(true, al_cons(c0, ts)); })
    );
  }
}

/// Subtract canonical linear form l2 from l1 within intermediate work and variable caps.
// local
[[nodiscard]] AlVal xan_t21c_lin_sub(auto l1, auto l2) {
  const auto c0 = (int64_t{0} - al_head(l2));
  if (!(al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_work())))) {
    return al_cons(nullptr, "budget");
  } else {
    return xan_let_ok(
      (nts(xan_t21c_neg_terms(al_tail(l2), nullptr)))(),
      xan_t21c_lin_add(l1, al_cons(c0, nts))
    );
  }
}

/// Scale a canonical linear form by non-negative integer k within intermediate work bounds.
// local
[[nodiscard]] AlVal xan_t21c_lin_scale(auto l, auto k) {
  const auto c0 = (al_head(l) * k);
  if (!(al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_work())))) {
    return al_cons(nullptr, "budget");
  } else {
    return xan_let_ok(
      (ts(xan_t21c_scale_terms(al_tail(l), k, nullptr)))(),
      al_cons(true, al_cons(c0, ts))
    );
  }
}

/// Verify final canonical constant and every coefficient lie in [-1048576, 1048576].
// local
[[nodiscard]] AlVal xan_t21c_canon_bounds_ok_p(auto ts) {
  if (al_is_null(ts)) {
    return true;
  } else if (!(al_truthy(xan_t21c_in_bound_p(al_tail(al_head(ts)), xan_t21c_max_lit())))) {
    return nullptr;
  } else {
    return xan_t21c_canon_bounds_ok_p(al_tail(ts));
  }
}

/// Parse a list of + operands and accumulate their canonical sum and AST node count.
// local
[[nodiscard]] AlVal xan_t21c_parse_sum(auto args, auto tp_set, auto depth, auto nodes, auto acc, auto root) {
  if (al_is_null(args)) {
    return al_cons(true, al_cons(acc, nodes));
  } else {
    return xan_let_ok(
      (r(xan_t21c_parse_rec(al_head(args), tp_set, depth, nodes, root)))(),
      [&]() -> AlVal {
        const auto sr = xan_t21c_lin_add(acc, al_head(r));
        if (al_is_null(al_head(sr))) {
          return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
        } else {
          return xan_t21c_parse_sum(al_tail(args), tp_set, depth, al_tail(r), al_tail(sr), root);
        }
      }()
    );
  }
}

/// Parse a (* a b) length expression: one operand must be a non-negative literal in budget.
// local
[[nodiscard]] AlVal xan_t21c_parse_mul(auto a, auto b, auto tp_set, auto depth, auto nodes, auto root) {
  const auto a_lit = (al_is_int(a) && (!al_is_f64(a)));
  const auto b_lit = (al_is_int(b) && (!al_is_f64(b)));
  if ((!al_truthy(a_lit)) && (!al_truthy(b_lit))) {
    return al_cons(nullptr, al_cat("Type error: nonlinear length ", al_str(root), ": a length may multiply a variable only by a non-negative integer literal"));
  } else if (al_truthy(a_lit) && (a < int64_t{0})) {
    return al_cons(nullptr, al_cat("Type error: nonlinear length ", al_str(root), ": a length may multiply a variable only by a non-negative integer literal"));
  } else if (al_truthy(b_lit) && (b < int64_t{0})) {
    return al_cons(nullptr, al_cat("Type error: nonlinear length ", al_str(root), ": a length may multiply a variable only by a non-negative integer literal"));
  } else if ((al_truthy(a_lit) && (a > xan_t21c_max_lit())) ||
    (al_truthy(b_lit) && (b > xan_t21c_max_lit()))) {
    return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
  } else if (al_truthy(a_lit)) {
    return xan_let_ok(
      (r(xan_t21c_parse_rec(b, tp_set, depth, al_fx_add(nodes, int64_t{1}), root)))(),
      [&]() -> AlVal {
        const auto sr = xan_t21c_lin_scale(al_head(r), a);
        if (al_is_null(al_head(sr))) {
          return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
        } else {
          return al_cons(true, al_cons(al_tail(sr), al_tail(r)));
        }
      }()
    );
  } else {
    return xan_let_ok(
      (r(xan_t21c_parse_rec(a, tp_set, depth, al_fx_add(nodes, int64_t{1}), root)))(),
      [&]() -> AlVal {
        const auto sr = xan_t21c_lin_scale(al_head(r), b);
        if (al_is_null(al_head(sr))) {
          return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
        } else {
          return al_cons(true, al_cons(al_tail(sr), al_tail(r)));
        }
      }()
    );
  }
}

/// Recursively parse and fold one length expression under node and depth budgets.
// local
[[nodiscard]] AlVal xan_t21c_parse_rec(auto e, auto tp_set, auto depth, auto nodes, auto root) {
  const auto n1 = al_fx_add(nodes, int64_t{1});
  if ((depth > xan_t21c_max_depth()) || (n1 > xan_t21c_max_nodes())) {
    return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
  } else if (al_is_f64(e)) {
    return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
  } else if (al_is_int(e)) {
    if (e < int64_t{0}) {
      return al_cons(nullptr, al_cat("Type error: length ", al_str(e), " is negative"));
    } else if (e > xan_t21c_max_lit()) {
      return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
    } else {
      return al_cons(true, al_cons(al_cons(e, nullptr), n1));
    }
  } else if (al_truthy(xan_name_sym_p(e))) {
    if ((!al_is_null(tp_set)) && al_has(tp_set, e)) {
      return al_cons(true, al_cons(al_cons(int64_t{0}, al_list(al_cons(e, int64_t{1}))), n1));
    } else {
      return al_cons(nullptr, al_cat("Type error: undeclared length parameter ", al_str(e)));
    }
  } else if (!(al_is_pair(e) &&
    al_truthy(xan_proper_list_p(e)) &&
    al_is_sym(al_head(e)) &&
    (!al_is_null(al_head(e))) &&
    (!(al_eq(al_head(e), true))))) {
    return al_cons(nullptr, al_cat("Type error: invalid length expression ", al_str(e)));
  } else {
    const auto op = al_head(e);
    const auto args = al_tail(e);
    const auto argc = xan_proper_list_len(args);
    const auto d1 = al_fx_add(depth, int64_t{1});
    if (al_eq(op, al_sym("+"))) {
      if ((argc < int64_t{2}) || (argc > int64_t{8})) {
        return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
      } else {
        return xan_t21c_parse_sum(args, tp_set, d1, n1, al_cons(int64_t{0}, nullptr), root);
      }
    } else if (al_eq(op, al_sym("-"))) {
      if (!(argc == int64_t{2})) {
        return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
      } else {
        return xan_let_ok(
          (r1(xan_t21c_parse_rec(al_nth(int64_t{0}, args), tp_set, d1, n1, root)))(r2(xan_t21c_parse_rec(al_nth(int64_t{1}, args), tp_set, d1, al_tail(r1), root))),
          [&]() -> AlVal {
            const auto sr = xan_t21c_lin_sub(al_head(r1), al_head(r2));
            if (al_is_null(al_head(sr))) {
              return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
            } else {
              return al_cons(true, al_cons(al_tail(sr), al_tail(r2)));
            }
          }()
        );
      }
    } else if (al_eq(op, al_sym("*"))) {
      if (!(argc == int64_t{2})) {
        return al_cons(nullptr, al_cat("Type error: length ", al_str(root), " exceeds the length budget"));
      } else {
        return xan_t21c_parse_mul(
          al_nth(int64_t{0}, args),
          al_nth(int64_t{1}, args),
          tp_set,
          d1,
          n1,
          root
        );
      }
    } else {
      return al_cons(nullptr, al_cat("Type error: ", al_str(op), " is not a length operator; lengths use +, - and * by an integer literal"));
    }
  }
}

/// Parse and canonicalize a surface length expression, checking final bounds and negative constants.
[[nodiscard]] AlVal xan_t21c_parse_lin(auto expr, auto tp_set) {
  return xan_let_ok(
    (r(xan_t21c_parse_rec(expr, tp_set, int64_t{0}, int64_t{0}, expr)))(),
    [&]() -> AlVal {
      const auto lin = al_head(r);
      const auto c0 = al_head(lin);
      const auto ts = al_tail(lin);
      if ((!(al_truthy(xan_t21c_in_bound_p(c0, xan_t21c_max_lit())))) ||
        (!al_truthy(xan_t21c_canon_bounds_ok_p(ts))) ||
        (xan_proper_list_len(ts) > xan_t21c_max_vars())) {
        return al_cons(nullptr, al_cat("Type error: length ", al_str(expr), " exceeds the length budget"));
      } else if (al_is_null(ts) && (c0 < int64_t{0})) {
        return al_cons(nullptr, al_cat("Type error: length ", al_str(expr), " is negative"));
      } else {
        return al_cons(true, lin);
      }
    }()
  );
}

/// True when x is a valid compound linear length slot under tp-set (admitted by xan-t12-tylen-slot-p).
[[nodiscard]] AlVal xan_t21c_lin_slot_p(auto x, auto tp_set) {
  return al_and(
    xan_t21c_lin_shape_p(x),
    [&]() -> AlVal {
      return (!(al_is_null(al_head(xan_t21c_parse_lin(x, tp_set)))));
    }
  );
}

/// Diagnose a malformed length slot inside a vector type expression, or nil when not a bad length.
[[nodiscard]] AlVal xan_t21c_diagnose_bad_vec_len(auto ty, auto tp_set) {
  const auto ix = xan_t12_tylen_index(ty);
  if (al_is_null(ix)) {
    return nullptr;
  } else if (al_truthy(xan_t21c_lin_shape_p(ix)) ||
    (al_is_int(ix) && (!al_is_f64(ix)) && ((ix < int64_t{0}) || (ix > xan_t21c_max_lit())))) {
    const auto r = xan_t21c_parse_lin(ix, tp_set);
    if (al_is_null(al_head(r))) {
      return al_tail(r);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Collect every bound variable symbol referenced by a vector type's length slot (atomic or compound).
[[nodiscard]] AlVal xan_t21c_type_len_vars(auto ty, auto tp_set, auto acc) {
  const auto ix = xan_t12_tylen_index(ty);
  if (al_is_null(ix)) {
    return acc;
  } else if (al_truthy(xan_name_sym_p(ix)) && (!al_is_null(tp_set)) && al_has(tp_set, ix)) {
    if (al_truthy(al_member(ix, acc))) {
      return acc;
    } else {
      return al_cons(ix, acc);
    }
  } else if (al_truthy(xan_t21c_lin_shape_p(ix))) {
    const auto r = xan_t21c_parse_lin(ix, tp_set);
    if (al_is_null(al_head(r))) {
      return acc;
    } else {
      return xan_t21c_collect_term_vars(al_tail(al_tail(r)), acc);
    }
  } else {
    return acc;
  }
}

/// Push variable names from a canonical linear term list onto acc without duplicates.
// local
[[nodiscard]] AlVal xan_t21c_collect_term_vars(auto ts, auto acc) {
  if (al_is_null(ts)) {
    return acc;
  } else {
    const auto v = al_head(al_head(ts));
    return xan_t21c_collect_term_vars(
      al_tail(ts),
      al_if(al_truthy(al_member(v, acc)), [&]() { return acc; }, [&]() { return al_cons(v, acc); })
    );
  }
}

/// True when any parameter or return type carries a compound length expression.
[[nodiscard]] AlVal xan_t21c_sig_has_compound_p(auto types, auto ret_ty) {
  if (al_is_pair(types)) {
    if (al_truthy(xan_t21c_lin_shape_p(xan_t12_tylen_index(al_head(types))))) {
      return true;
    } else {
      return xan_t21c_sig_has_compound_p(al_tail(types), ret_ty);
    }
  } else {
    return xan_t21c_lin_shape_p(xan_t12_tylen_index(ret_ty));
  }
}

/// True when canonical form c0 + sum(ci * vi) is syntactically non-negative (c0 >= 0 and all ci >= 0).
// local
[[nodiscard]] AlVal xan_t21c_nonneg_syn_p(auto lin) {
  return al_and(
    (al_head(lin) >= int64_t{0}),
    [&]() -> AlVal {
      return xan_t21c_coeffs_nonneg_p(al_tail(lin));
    }
  );
}

/// Check that every coefficient in a canonical term list is non-negative.
// local
[[nodiscard]] AlVal xan_t21c_coeffs_nonneg_p(auto ts) {
  if (al_is_null(ts)) {
    return true;
  } else if (al_tail(al_head(ts)) < int64_t{0}) {
    return nullptr;
  } else {
    return xan_t21c_coeffs_nonneg_p(al_tail(ts));
  }
}

/// Build a positive Alien arithmetic term for (v . c) with c > 0 using anchor-expr.
// local
[[nodiscard]] AlVal xan_t21c_pos_term_expr(auto c, auto aexpr) {
  if (c == int64_t{1}) {
    return aexpr;
  } else {
    return al_list(al_sym("*"), c, aexpr);
  }
}

/// Partition canonical terms into positive and negated-negative Alien arithmetic operand lists.
// local
[[nodiscard]] AlVal xan_t21c_split_expr_terms(auto ts, auto amap, auto pos, auto neg) {
  if (al_is_null(ts)) {
    return al_cons(al_reverse(pos), al_reverse(neg));
  } else {
    const auto v = al_head(al_head(ts));
    const auto c = al_tail(al_head(ts));
    const auto ae = al_at_c<2>(al_get(amap, v));
    if (c > int64_t{0}) {
      return xan_t21c_split_expr_terms(
        al_tail(ts),
        amap,
        al_cons(xan_t21c_pos_term_expr(c, ae), pos),
        neg
      );
    } else {
      return xan_t21c_split_expr_terms(
        al_tail(ts),
        amap,
        pos,
        al_cons(xan_t21c_pos_term_expr((int64_t{0} - c), ae), neg)
      );
    }
  }
}

/// Fold a non-empty list of Alien terms into binary + expressions.
// local
[[nodiscard]] AlVal xan_t21c_fold_plus(auto xs) {
  if (al_is_null(xs)) {
    return int64_t{0};
  } else if (al_is_null(al_tail(xs))) {
    return al_head(xs);
  } else {
    return al_list(al_sym("+"), al_head(xs), xan_t21c_fold_plus(al_tail(xs)));
  }
}

/// Instantiate a canonical linear length expression over the parameter anchor map as an Alien term.
// local
[[nodiscard]] AlVal xan_t21c_subst_lin(auto lin, auto amap) {
  const auto c0 = al_head(lin);
  const auto sp = xan_t21c_split_expr_terms(al_tail(lin), amap, nullptr, nullptr);
  const auto pos0 = al_head(sp);
  const auto neg0 = al_tail(sp);
  const auto pos = al_if((c0 > int64_t{0}), [&]() { return al_cons(c0, pos0); }, [&]() { return pos0; });
  const auto neg = al_if((c0 < int64_t{0}), [&]() { return al_cons((int64_t{0} - c0), neg0); }, [&]() { return neg0; });
  if (al_is_null(pos) && al_is_null(neg)) {
    return int64_t{0};
  } else if (al_is_null(neg)) {
    return xan_t21c_fold_plus(pos);
  } else if (al_is_null(pos)) {
    return al_list(al_sym("-"), int64_t{0}, xan_t21c_fold_plus(neg));
  } else {
    return al_list(al_sym("-"), xan_t21c_fold_plus(pos), xan_t21c_fold_plus(neg));
  }
}

/// Parse every parameter's length slot into entries (vec pname fam op lin is-compound).
// local
[[nodiscard]] AlVal xan_t21c_collect_param_lens(auto names, auto types, auto tp_set, auto acc) {
  if (al_is_null(names) || al_is_null(types)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto ty = al_head(types);
    const auto ix = xan_t12_tylen_index(ty);
    if (al_is_null(ix)) {
      return xan_t21c_collect_param_lens(al_tail(names), al_tail(types), tp_set, acc);
    } else {
      return xan_let_ok(
        (lin(xan_t21c_parse_lin(ix, tp_set)))(),
        [&]() -> AlVal {
          const auto fam = xan_unbang_type_str(al_head(ty));
          const auto op = xan_t12_tylen_op(ty);
          return xan_t21c_collect_param_lens(
            al_tail(names),
            al_tail(types),
            tp_set,
            al_cons(std::vector<AlVal>{al_head(names), fam, op, lin, xan_t21c_lin_shape_p(ix)}, acc)
          );
        }()
      );
    }
  }
}

/// Count how many parameter length entries mention variable v.
// local
[[nodiscard]] AlVal xan_t21c_count_var_params(auto pents, auto v, auto n) {
  if (al_is_null(pents)) {
    return n;
  } else {
    const auto has_v = (!(al_is_null(al_assoc(v, al_tail(al_at_c<3>(al_head(pents)))))));
    return xan_t21c_count_var_params(
      al_tail(pents),
      v,
      al_if(al_truthy(has_v), [&]() { return al_fx_add(n, int64_t{1}); }, [&]() { return n; })
    );
  }
}

/// Find leftmost atomic parameter (c0=0, terms=((v . 1))) for v, preferring modelled families.
// local
[[nodiscard]] AlVal xan_t21c_find_atomic_anchor(auto pents, auto v, auto want_modelled) {
  if (al_is_null(pents)) {
    return nullptr;
  } else {
    const auto e = al_head(pents);
    const auto op = al_at_c<2>(e);
    const auto lin = al_at_c<3>(e);
    const auto ts = al_tail(lin);
    const auto is_atom = ((al_head(lin) == int64_t{0}) &&
      al_is_pair(ts) &&
      al_is_null(al_tail(ts)) &&
      al_eq(al_head(al_head(ts)), v) &&
      (al_tail(al_head(ts)) == int64_t{1}));
    if (al_truthy(is_atom) && ((!al_truthy(want_modelled)) || (!al_is_null(op)))) {
      return e;
    } else {
      return xan_t21c_find_atomic_anchor(al_tail(pents), v, want_modelled);
    }
  }
}

/// Find a unique self-anchor parameter for v: terms=((v . k)) with k >= 1 and v in no other param.
// local
[[nodiscard]] AlVal xan_t21c_find_self_anchor(auto pents, auto v) {
  if (!(xan_t21c_count_var_params(pents, v, int64_t{0}) == int64_t{1})) {
    return nullptr;
  } else {
    return xan_t21c_find_self_anchor_loop(pents, v);
  }
}

/// Scan parameter entries for the unique single-variable linear entry mentioning v.
// local
[[nodiscard]] AlVal xan_t21c_find_self_anchor_loop(auto pents, auto v) {
  if (al_is_null(pents)) {
    return nullptr;
  } else {
    const auto e = al_head(pents);
    const auto ts = al_tail(al_at_c<3>(e));
    if (al_is_pair(ts) &&
      al_is_null(al_tail(ts)) &&
      al_eq(al_head(al_head(ts)), v) &&
      (al_tail(al_head(ts)) > int64_t{0})) {
      return e;
    } else {
      return xan_t21c_find_self_anchor_loop(al_tail(pents), v);
    }
  }
}

/// Resolve the anchor for one length variable v, returning (cons t (cons anchor-entry extra-reqs)) or C10.
// local
[[nodiscard]] AlVal xan_t21c_resolve_one_anchor(auto v, auto pents, auto ctx) {
  const auto mod_at = xan_t21c_find_atomic_anchor(pents, v, true);
  if (!al_is_null(mod_at)) {
    return al_cons(true, al_cons(std::vector<AlVal>{
      al_sym("atomic"),
      al_at_c<0>(mod_at),
      al_list(al_at_c<2>(mod_at), al_at_c<0>(mod_at)),
    }, nullptr));
  } else {
    const auto flt_at = xan_t21c_find_atomic_anchor(pents, v, nullptr);
    if (!al_is_null(flt_at)) {
      return al_cons(true, al_cons(std::vector<AlVal>{al_sym("float"), al_at_c<0>(flt_at), nullptr}, nullptr));
    } else {
      const auto sa = xan_t21c_find_self_anchor(pents, v);
      if (al_is_null(sa)) {
        return xan_t21c_c10(
          ctx,
          al_cat("length variable ", al_str(v), " has no modelled anchor parameter")
        );
      } else {
        const auto pname = al_at_c<0>(sa);
        const auto op = al_at_c<2>(sa);
        const auto lin = al_at_c<3>(sa);
        const auto c0 = al_head(lin);
        const auto k = al_tail(al_head(al_tail(lin)));
        if (k > int64_t{1}) {
          return xan_t21c_c10(
            ctx,
            al_cat("self-anchor for ", al_str(v), " requires divisibility by ", al_str(k))
          );
        } else if (al_is_null(op)) {
          return xan_t21c_c10(
            ctx,
            al_cat("self-anchor for ", al_str(v), " depends on an unmodelled float lane")
          );
        } else {
          const auto lt = al_list(op, pname);
          const auto aexpr = [&]() -> AlVal {
            if (c0 == int64_t{0}) {
              return lt;
            } else if (c0 > int64_t{0}) {
              return al_list(al_sym("-"), lt, c0);
            } else {
              return al_list(al_sym("+"), lt, (int64_t{0} - c0));
            }
          }();
          const auto req = al_if((c0 > int64_t{0}), [&]() { return al_list(al_list(al_sym(">="), lt, c0)); }, [&]() { return nullptr; });
          return al_cons(true, al_cons(std::vector<AlVal>{al_sym("self"), pname, aexpr}, req));
        }
      }
    }
  }
}

/// Resolve anchors for all length variables in a signature, accumulating self-anchor non-negativity reqs.
// local
[[nodiscard]] AlVal xan_t21c_build_anchors(auto lvs, auto pents, auto ctx, auto amap, auto reqs) {
  if (al_is_null(lvs)) {
    return al_cons(true, al_cons(amap, al_reverse(reqs)));
  } else {
    return xan_let_ok(
      (r(xan_t21c_resolve_one_anchor(al_head(lvs), pents, ctx)))(),
      xan_t21c_build_anchors(
        al_tail(lvs),
        pents,
        ctx,
        al_put(amap, al_head(lvs), al_head(r)),
        xan_rev_append(al_tail(r), reqs)
      )
    );
  }
}

/// Verify no variable in a canonical term list relies on an unmodelled float-lane anchor.
// local
[[nodiscard]] AlVal xan_t21c_check_no_float_anchor(auto ts, auto amap, auto ctx) {
  if (al_is_null(ts)) {
    return al_cons(true, nullptr);
  } else {
    const auto v = al_head(al_head(ts));
    const auto a = al_get(amap, v);
    if (al_is_null(a) || al_eq(al_at_c<0>(a), al_sym("float"))) {
      return xan_t21c_c10(
        ctx,
        al_cat("length variable ", al_str(v), " depends on an unmodelled float-lane anchor")
      );
    } else {
      return xan_t21c_check_no_float_anchor(al_tail(ts), amap, ctx);
    }
  }
}

/// True when parameter entry e is already used as the atomic or self anchor for its sole variable.
// local
[[nodiscard]] AlVal xan_t21c_is_anchor_param_p(auto e, auto amap) {
  const auto ts = al_tail(al_at_c<3>(e));
  const auto v = al_if((al_is_pair(ts) && al_is_null(al_tail(ts))), [&]() { return al_head(al_head(ts)); }, [&]() { return nullptr; });
  const auto a = al_if(al_is_null(v), [&]() { return nullptr; }, [&]() { return al_get(amap, v); });
  return ((!al_is_null(a)) && al_eq(al_at_c<1>(a), al_at_c<0>(e)));
}

/// Emit implicit linear entry preconditions for every parameter length entry, failing closed on float lanes.
// local
[[nodiscard]] AlVal xan_t21c_emit_param_facts(auto pents, auto amap, auto ctx, auto acc) {
  if (al_is_null(pents)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto e = al_head(pents);
    const auto pname = al_at_c<0>(e);
    const auto fam = al_at_c<1>(e);
    const auto op = al_at_c<2>(e);
    const auto lin = al_at_c<3>(e);
    const auto is_cmp = al_at_c<4>(e);
    if (al_is_null(op)) {
      if (al_truthy(is_cmp)) {
        return xan_t21c_c10(ctx, al_cat("compound length on unmodelled float lane ", fam));
      } else {
        return xan_t21c_emit_param_facts(al_tail(pents), amap, ctx, acc);
      }
    } else if (al_is_null(al_tail(lin)) && (!al_truthy(is_cmp))) {
      return xan_t21c_emit_param_facts(al_tail(pents), amap, ctx, acc);
    } else {
      return xan_let_ok(
        (_f(xan_t21c_check_no_float_anchor(al_tail(lin), amap, ctx)))(),
        [&]() -> AlVal {
          const auto expr = xan_t21c_subst_lin(lin, amap);
          const auto acc1 = al_if(al_truthy(xan_t21c_is_anchor_param_p(e, amap)), [&]() { return acc; }, [&]() { return al_cons(al_list(al_sym("="), al_list(op, pname), expr), acc); });
          const auto acc2 = al_if((al_truthy(xan_t21c_nonneg_syn_p(lin)) || al_truthy(xan_t21c_is_anchor_param_p(e, amap))), [&]() { return acc1; }, [&]() { return al_cons(al_list(al_sym(">="), expr, int64_t{0}), acc1); });
          return xan_t21c_emit_param_facts(al_tail(pents), amap, ctx, acc2);
        }()
      );
    }
  }
}

/// Emit implicit return length obligation and any return-only L >= 0 entry guard.
// local
[[nodiscard]] AlVal xan_t21c_emit_ret_facts(auto ret_ty, auto tp_set, auto amap, auto ctx) {
  const auto ix = xan_t12_tylen_index(ret_ty);
  if (al_is_null(ix)) {
    return al_cons(true, al_cons(nullptr, nullptr));
  } else {
    return xan_let_ok(
      (lin(xan_t21c_parse_lin(ix, tp_set)))(),
      [&]() -> AlVal {
        const auto fam = xan_unbang_type_str(al_head(ret_ty));
        const auto op = xan_t12_tylen_op(ret_ty);
        const auto is_cmp = xan_t21c_lin_shape_p(ix);
        if (al_is_null(op)) {
          return xan_t21c_c10(ctx, al_cat("return length on unmodelled float lane ", fam));
        } else if (al_is_null(al_tail(lin)) && (!al_truthy(is_cmp))) {
          return al_cons(true, al_cons(nullptr, nullptr));
        } else {
          return xan_let_ok(
            (_f(xan_t21c_check_no_float_anchor(al_tail(lin), amap, ctx)))(),
            [&]() -> AlVal {
              const auto expr = xan_t21c_subst_lin(lin, amap);
              const auto req = al_if(al_truthy(xan_t21c_nonneg_syn_p(lin)), [&]() { return nullptr; }, [&]() { return al_list(al_list(al_sym(">="), expr, int64_t{0})); });
              const auto ens = al_list(al_list(al_sym("="), al_list(op, al_sym("result")), expr));
              return al_cons(true, al_cons(req, ens));
            }()
          );
        }
      }()
    );
  }
}

/// Whole-signature Pillar C length-fact builder called when a signature has any compound length.
[[nodiscard]] AlVal xan_t21c_vlen_sig_facts(auto names, auto types, auto ret_ty, auto tps, auto tp_set, auto ctx) {
  const auto all_tys = al_if(al_is_null(ret_ty), [&]() { return types; }, [&]() { return al_append(types, al_list(ret_ty)); });
  const auto bad = al_if(al_is_null(tps), [&]() { return nullptr; }, [&]() { return xan_t12_vlen_tvar_conflict(all_tys, tps, tp_set); });
  if (!al_is_null(bad)) {
    return al_cons(nullptr, al_cat("Type parameter '", al_str(bad), "' of ", ctx, " is used as both a vector length index and an element type"));
  } else {
    return xan_let_ok(
      (pents(xan_t21c_collect_param_lens(names, types, tp_set, nullptr)))(),
      [&]() -> AlVal {
        const auto lvs = xan_t12_len_tvars(all_tys, tp_set, nullptr);
        return xan_let_ok(
          (ar(xan_t21c_build_anchors(lvs, pents, ctx, AlMap{}, nullptr)))(preqs(xan_t21c_emit_param_facts(pents, al_head(ar), ctx, nullptr)), rres(xan_t21c_emit_ret_facts(ret_ty, tp_set, al_head(ar), ctx))),
          al_cons(true, al_cons(xan_append_fast(al_tail(ar), xan_append_fast(preqs, al_head(rres))), al_tail(rres)))
        );
      }()
    );
  }
}

/// True when op is one of the six Wave-T21 Pillar C vector builtins.
[[nodiscard]] AlVal xan_t21c_vecx_op_p(auto op) {
  return (al_eq(op, al_sym("vec-append")) ||
    al_eq(op, al_sym("vec-push")) ||
    al_eq(op, al_sym("vec-sub")) ||
    al_eq(op, al_sym("vec-take")) ||
    al_eq(op, al_sym("vec-drop")) ||
    al_eq(op, al_sym("vec-tail")));
}

/// Classify a symbolic vector kind into (vec fam cap res-k elem-k ref-k st1) or an error/C10 pair.
/// Unparameterized `'vec` may promote to `(vec T)` when `check-empty` proves `len(vid) == 0`, or when the caller proves
/// the sliced result length is 0 (so zero unchecked elements can enter `(vec T)`).
// local
[[nodiscard]] AlVal xan_t21c_vec_fam(auto vid, auto k, auto st, auto exp_k, auto op, auto check_empty) {
  if (al_eq(k, al_sym("i64vec"))) {
    return al_cons(true, std::vector<AlVal>{
      al_sym("i64vec"),
      xan_i64vec_cap(),
      al_sym("i64vec"),
      al_sym("int"),
      nullptr,
      st,
    });
  } else if (al_eq(k, al_sym("i32vec"))) {
    return al_cons(true, std::vector<AlVal>{
      al_sym("i32vec"),
      xan_i32vec_cap(),
      al_sym("i32vec"),
      al_sym("int"),
      nullptr,
      st,
    });
  } else if (al_eq(k, al_sym("u8vec"))) {
    return al_cons(true, std::vector<AlVal>{
      al_sym("u8vec"),
      xan_u8vec_cap(),
      al_sym("u8vec"),
      al_sym("int"),
      nullptr,
      st,
    });
  } else if (al_eq(k, al_sym("f32vec"))) {
    return al_cons(true, std::vector<AlVal>{
      al_sym("f32vec"),
      xan_f32vec_cap(),
      al_sym("f32vec"),
      al_sym("float"),
      nullptr,
      st,
    });
  } else if (al_eq(k, al_sym("f64vec"))) {
    return xan_t21c_c10(al_str(op), "f64-vec is an unmodelled float lane");
  } else if (al_is_pair(k) && al_eq(al_head(k), al_sym("vec"))) {
    return al_cons(true, std::vector<AlVal>{
      al_sym("vec"),
      int64_t{33554432},
      k,
      al_tail(k),
      xan_t18_ref_container_elem_ref(k),
      st,
    });
  } else if (al_truthy(xan_tuple_kind_p(k)) &&
    al_is_pair(al_tail(k)) &&
    al_truthy(xan_all_kinds_equal_p(al_tail(k)))) {
    const auto ek = al_head(al_tail(k));
    return al_cons(true, std::vector<AlVal>{
      al_sym("vec"),
      int64_t{33554432},
      al_cons(al_sym("vec"), ek),
      ek,
      nullptr,
      st,
    });
  } else if (al_eq(k, al_sym("vec")) && al_is_pair(exp_k) && al_eq(al_head(exp_k), al_sym("vec"))) {
    if (al_truthy(check_empty)) {
      const auto lr = xan_st_vlen(st, vid);
      const auto pr = xan_vc_prove_le(
        al_tail(lr),
        xan_lin_var(al_head(lr)),
        al_cat(al_str(op), " requires empty vec to promote unparameterized vec")
      );
      if (al_truthy(al_head(pr))) {
        return al_cons(true, std::vector<AlVal>{
          al_sym("vec"),
          int64_t{33554432},
          exp_k,
          al_tail(exp_k),
          xan_t18_ref_container_elem_ref(exp_k),
          al_tail(pr),
        });
      } else {
        return al_cons(nullptr, al_cat(al_str(op), " cannot promote non-empty unparameterized vec to ", al_str(exp_k)));
      }
    } else {
      return al_cons(true, std::vector<AlVal>{
        al_sym("vec"),
        int64_t{33554432},
        exp_k,
        al_tail(exp_k),
        xan_t18_ref_container_elem_ref(exp_k),
        st,
      });
    }
  } else {
    return al_cons(nullptr, al_cat(al_str(op), " requires a modelled vector family, got ", al_str(k)));
  }
}

/// Prove that a slice of an unparameterized `'vec` has result length 0 before promoting it to `(vec T)`.
// local
[[nodiscard]] AlVal xan_t21c_check_unparam_empty_res(auto op, auto vk, auto exp_k, auto st, auto res_len_lin) {
  if (al_eq(vk, al_sym("vec"))) {
    const auto pr = xan_vc_prove_le(
      st,
      res_len_lin,
      al_cat(al_str(op), " requires empty result to promote unparameterized vec")
    );
    if (al_truthy(al_head(pr))) {
      return pr;
    } else {
      return al_cons(nullptr, al_cat(al_str(op), " cannot promote non-empty unparameterized vec to ", al_str(exp_k)));
    }
  } else {
    return al_cons(true, st);
  }
}

/// Intern the vector length of vid, pinning fixed tuple lengths when needed.
// local
[[nodiscard]] AlVal xan_t21c_vlen_of(auto st, auto vid, auto k) {
  return xan_st_vlen(
    al_if(al_truthy(xan_tuple_kind_p(k)), [&]() { return xan_st_assume_tuple_len(st, vid, k); }, [&]() { return st; }),
    vid
  );
}

/// Evaluate (vec-append a b) on one branch: check family/element match and sum <= max-len, then add length law.
// local
[[nodiscard]] AlVal xan_t21c_append_one(auto a_id, auto b_id, auto ka, auto kb, auto st, auto exp_k) {
  return xan_let_ok(
    (fa(xan_t21c_vec_fam(a_id, ka, st, exp_k, al_sym("vec-append"), true)))(fb(xan_t21c_vec_fam(b_id, kb, al_at_c<5>(fa), exp_k, al_sym("vec-append"), true))),
    [&]() -> AlVal {
      if (!(al_eq(al_at_c<0>(fa), al_at_c<0>(fb)))) {
        return al_cons(nullptr, al_cat("vec-append family mismatch: ", al_str(al_at_c<0>(fa)), " vs ", al_str(al_at_c<0>(fb))));
      } else if (al_eq(al_at_c<0>(fa), al_sym("vec")) && (!(al_equal(al_at_c<2>(fa), al_at_c<2>(fb))))) {
        return al_cons(nullptr, al_cat("vec-append element type mismatch: ", al_str(al_at_c<3>(fa)), " vs ", al_str(al_at_c<3>(fb))));
      } else {
        const auto cap = al_at_c<1>(fa);
        const auto rk = al_at_c<2>(fa);
        const auto la = xan_t21c_vlen_of(al_at_c<5>(fb), a_id, ka);
        const auto lb = xan_t21c_vlen_of(al_tail(la), b_id, kb);
        const auto sum_le = xan_lin_add(
          xan_lin_add(xan_lin_var(al_head(la)), xan_lin_var(al_head(lb))),
          xan_lin_const((int64_t{0} - cap))
        );
        return xan_let_ok(
          (r1(
            xan_vc_prove_le(
              al_tail(lb),
              sum_le,
              al_cat("vec-append result length <= max-len (", al_str(cap), ")")
            )
          ))(),
          [&]() -> AlVal {
            const auto ar = xan_st_app(
              r1,
              al_cat("vapp:", al_str(al_at_c<0>(fa))),
              al_cons(al_sym("vapp"), al_at_c<0>(fa)),
              al_list(a_id, b_id),
              rk
            );
            const auto nid = al_head(ar);
            const auto nlr = xan_st_vlen(al_tail(ar), nid);
            const auto s2 = xan_st_add_eq_int(
              al_tail(nlr),
              xan_lin_sub(
                xan_lin_var(al_head(nlr)),
                xan_lin_add(xan_lin_var(al_head(la)), xan_lin_var(al_head(lb)))
              )
            );
            return al_cons(true, std::vector<AlVal>{nid, rk, s2});
          }()
        );
      }
    }()
  );
}

/// True when a symbolic kind is an exact or fixnum integer ('int or 'exint).
// local
[[nodiscard]] AlVal xan_t21c_int_k_p(auto k) {
  return (al_eq(k, al_sym("int")) || al_eq(k, al_sym("exint")));
}

/// Prove element conversion / range obligation for (vec-push v x) across all modelled families.
// local
[[nodiscard]] AlVal xan_t21c_push_elem_vc(auto st, auto fam, auto ek, auto ref_k, auto x_id, auto xk, auto genv) {
  if (al_eq(fam, al_sym("i64vec"))) {
    if (!al_truthy(xan_t21c_int_k_p(xk))) {
      return al_cons(nullptr, al_cat("vec-push i64-vec element must be int, got ", al_str(xk)));
    } else {
      return xan_vc_prove_range(
        st,
        x_id,
        xan_i64_raw_min(),
        xan_i64_raw_max(),
        "vec-push i64-vec element i64"
      );
    }
  } else if (al_eq(fam, al_sym("i32vec"))) {
    if (!al_truthy(xan_t21c_int_k_p(xk))) {
      return al_cons(nullptr, al_cat("vec-push i32-vec element must be int, got ", al_str(xk)));
    } else {
      return xan_vc_prove_range(
        st,
        x_id,
        xan_i32_min(),
        xan_i32_max(),
        "vec-push i32-vec element i32"
      );
    }
  } else if (al_eq(fam, al_sym("u8vec"))) {
    if (!al_truthy(xan_t21c_int_k_p(xk))) {
      return al_cons(nullptr, al_cat("vec-push u8-vec element must be int, got ", al_str(xk)));
    } else {
      return xan_vc_prove_range(st, x_id, int64_t{0}, int64_t{255}, "vec-push u8-vec element u8");
    }
  } else if (al_eq(fam, al_sym("f32vec"))) {
    if (al_eq(xk, al_sym("float")) || al_truthy(xan_t21c_int_k_p(xk))) {
      return al_cons(true, st);
    } else {
      return al_cons(nullptr, al_cat("vec-push f32-vec element must be float or int, got ", al_str(xk)));
    }
  } else if (!al_is_null(ref_k)) {
    return xan_t18_prove_elem_ref(ref_k, x_id, xk, st, genv, "vec-push element");
  } else if (!(al_truthy(xan_kind_guard_compat_p(xk, ek, true)))) {
    return al_cons(nullptr, al_cat("vec-push element type mismatch: expected ", al_str(ek), ", got ", al_str(xk)));
  } else if (al_truthy(xan_t21c_int_k_p(xk)) &&
    (al_eq(ek, al_sym("int")) || al_truthy(xan_kind_opt_or_union_has_int_p(ek)))) {
    return xan_vc_prove_range(st, x_id, xan_fx_min(), xan_fx_max(), "vec-push i64 fix61");
  } else {
    return al_cons(true, st);
  }
}

/// Evaluate (vec-push v x) on one branch: prove len(v)+1 <= max-len and element range before len = len(v)+1.
// local
[[nodiscard]] AlVal xan_t21c_push_one(auto v_id, auto x_id, auto vk, auto xk, auto st, auto exp_k, auto genv) {
  return xan_let_ok(
    (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, al_sym("vec-push"), true)))(),
    [&]() -> AlVal {
      const auto fam = al_at_c<0>(fv);
      const auto cap = al_at_c<1>(fv);
      const auto rk = al_at_c<2>(fv);
      const auto ek = al_at_c<3>(fv);
      const auto ref_k = al_at_c<4>(fv);
      const auto lv = xan_t21c_vlen_of(al_at_c<5>(fv), v_id, vk);
      const auto sz_le = xan_lin_add(xan_lin_var(al_head(lv)), xan_lin_const((int64_t{1} - cap)));
      return xan_let_ok(
        (r1(
          xan_vc_prove_le(
            al_tail(lv),
            sz_le,
            al_cat("vec-push result length <= max-len (", al_str(cap), ")")
          )
        ))(r2(xan_t21c_push_elem_vc(r1, fam, ek, ref_k, x_id, xk, genv))),
        [&]() -> AlVal {
          const auto r2b = al_if(al_eq(fam, al_sym("vec")), [&]() { return xan_t18_mark_utd_elem(r2, x_id, xk); }, [&]() { return r2; });
          const auto ar = xan_st_app(
            r2b,
            al_cat("vpush:", al_str(fam)),
            al_cons(al_sym("vpush"), fam),
            al_list(v_id, x_id),
            rk
          );
          const auto nid = al_head(ar);
          const auto nlr = xan_st_vlen(al_tail(ar), nid);
          const auto s3 = xan_st_add_eq_int(
            al_tail(nlr),
            xan_lin_sub(
              xan_lin_var(al_head(nlr)),
              xan_lin_add(xan_lin_var(al_head(lv)), xan_lin_const(int64_t{1}))
            )
          );
          return al_cons(true, std::vector<AlVal>{nid, rk, s3});
        }()
      );
    }()
  );
}

/// Evaluate (vec-sub v lo hi) on one branch: prove 0 <= lo <= hi <= len(v) before len = hi - lo.
// local
[[nodiscard]] AlVal xan_t21c_sub_one(auto v_id, auto lo_id, auto hi_id, auto vk, auto lok, auto hik, auto st, auto exp_k) {
  return xan_let_ok(
    (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, al_sym("vec-sub"), nullptr)))(),
    [&]() -> AlVal {
      if (!(al_truthy(xan_t21c_int_k_p(lok)) && al_truthy(xan_t21c_int_k_p(hik)))) {
        return al_cons(nullptr, al_cat("vec-sub requires int bounds, got ", al_str(lok), " and ", al_str(hik)));
      } else {
        const auto fam = al_at_c<0>(fv);
        const auto rk = al_at_c<2>(fv);
        const auto lv = xan_t21c_vlen_of(al_at_c<5>(fv), v_id, vk);
        const auto lid = al_head(lv);
        const auto res_len = xan_lin_diff(hi_id, lo_id);
        return xan_let_ok(
          (r1(xan_vc_prove_le(al_tail(lv), xan_lin_var_c(lo_id, int64_t{-1}), "vec-sub lo >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_diff(lo_id, hi_id), "vec-sub lo <= hi")), r3(xan_vc_prove_le(r2, xan_lin_diff(hi_id, lid), "vec-sub hi <= len")), r4(xan_t21c_check_unparam_empty_res(al_sym("vec-sub"), vk, exp_k, r3, res_len))),
          [&]() -> AlVal {
            const auto ar = xan_st_app(
              r4,
              al_cat("vsub:", al_str(fam)),
              al_cons(al_sym("vsub"), fam),
              al_list(v_id, lo_id, hi_id),
              rk
            );
            const auto nid = al_head(ar);
            const auto nlr = xan_st_vlen(al_tail(ar), nid);
            const auto s4 = xan_st_add_eq_int(al_tail(nlr), xan_lin_sub(xan_lin_var(al_head(nlr)), res_len));
            return al_cons(true, std::vector<AlVal>{nid, rk, s4});
          }()
        );
      }
    }()
  );
}

/// Evaluate (vec-take v k) or (vec-drop v k) on one branch: prove 0 <= k <= len(v) before length law.
// local
[[nodiscard]] AlVal xan_t21c_takedrop_one(auto op, auto v_id, auto k_id, auto vk, auto kk, auto st, auto exp_k) {
  return xan_let_ok(
    (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, op, nullptr)))(),
    [&]() -> AlVal {
      if (!al_truthy(xan_t21c_int_k_p(kk))) {
        return al_cons(nullptr, al_cat(al_str(op), " requires int count, got ", al_str(kk)));
      } else {
        const auto fam = al_at_c<0>(fv);
        const auto rk = al_at_c<2>(fv);
        const auto lv = xan_t21c_vlen_of(al_at_c<5>(fv), v_id, vk);
        const auto lid = al_head(lv);
        const auto len_rhs = al_if(al_eq(op, al_sym("vec-take")), [&]() { return xan_lin_var(k_id); }, [&]() { return xan_lin_diff(lid, k_id); });
        return xan_let_ok(
          (r1(
            xan_vc_prove_le(
              al_tail(lv),
              xan_lin_var_c(k_id, int64_t{-1}),
              al_cat(al_str(op), " k >= 0")
            )
          ))(r2(xan_vc_prove_le(r1, xan_lin_diff(k_id, lid), al_cat(al_str(op), " k <= len"))), r3(xan_t21c_check_unparam_empty_res(op, vk, exp_k, r2, len_rhs))),
          [&]() -> AlVal {
            const auto ar = xan_st_app(
              r3,
              al_cat(al_str(op), ":", al_str(fam)),
              al_cons(op, fam),
              al_list(v_id, k_id),
              rk
            );
            const auto nid = al_head(ar);
            const auto nlr = xan_st_vlen(al_tail(ar), nid);
            const auto s3 = xan_st_add_eq_int(al_tail(nlr), xan_lin_sub(xan_lin_var(al_head(nlr)), len_rhs));
            return al_cons(true, std::vector<AlVal>{nid, rk, s3});
          }()
        );
      }
    }()
  );
}

/// Evaluate (vec-tail v) on one branch: prove 1 <= len(v) before len = len(v) - 1.
// local
[[nodiscard]] AlVal xan_t21c_tail_one(auto v_id, auto vk, auto st, auto exp_k) {
  return xan_let_ok(
    (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, al_sym("vec-tail"), nullptr)))(),
    [&]() -> AlVal {
      const auto fam = al_at_c<0>(fv);
      const auto rk = al_at_c<2>(fv);
      const auto lv = xan_t21c_vlen_of(al_at_c<5>(fv), v_id, vk);
      const auto lid = al_head(lv);
      const auto res_len = xan_lin_add(xan_lin_var(lid), xan_lin_const(int64_t{-1}));
      return xan_let_ok(
        (r1(
          xan_vc_prove_le(
            al_tail(lv),
            xan_lin_add(xan_lin_var_c(lid, int64_t{-1}), xan_lin_const(int64_t{1})),
            "vec-tail len >= 1"
          )
        ))(r2(xan_t21c_check_unparam_empty_res(al_sym("vec-tail"), vk, exp_k, r1, res_len))),
        [&]() -> AlVal {
          const auto ar = xan_st_app(
            r2,
            al_cat("vtail:", al_str(fam)),
            al_cons(al_sym("vtail"), fam),
            al_list(v_id),
            rk
          );
          const auto nid = al_head(ar);
          const auto nlr = xan_st_vlen(al_tail(ar), nid);
          const auto s2 = xan_st_add_eq_int(al_tail(nlr), xan_lin_sub(xan_lin_var(al_head(nlr)), res_len));
          return al_cons(true, std::vector<AlVal>{nid, rk, s2});
        }()
      );
    }()
  );
}

/// Evaluate one Pillar C vector builtin across all argument branches.
// local
[[nodiscard]] AlVal xan_t21c_eval_brs(auto op, auto brs, auto exp_k, auto genv, auto acc) {
  if (al_is_null(brs)) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto b = al_head(brs);
    const auto ids = al_at_c<0>(b);
    const auto ks = al_at_c<1>(b);
    const auto st = al_at_c<2>(b);
    const auto res = [&]() -> AlVal {
      if (al_eq(op, al_sym("vec-append"))) {
        return xan_t21c_append_one(
          al_nth(int64_t{0}, ids),
          al_nth(int64_t{1}, ids),
          al_nth(int64_t{0}, ks),
          al_nth(int64_t{1}, ks),
          st,
          exp_k
        );
      } else if (al_eq(op, al_sym("vec-push"))) {
        return xan_t21c_push_one(
          al_nth(int64_t{0}, ids),
          al_nth(int64_t{1}, ids),
          al_nth(int64_t{0}, ks),
          al_nth(int64_t{1}, ks),
          st,
          exp_k,
          genv
        );
      } else if (al_eq(op, al_sym("vec-sub"))) {
        return xan_t21c_sub_one(
          al_nth(int64_t{0}, ids),
          al_nth(int64_t{1}, ids),
          al_nth(int64_t{2}, ids),
          al_nth(int64_t{0}, ks),
          al_nth(int64_t{1}, ks),
          al_nth(int64_t{2}, ks),
          st,
          exp_k
        );
      } else if (al_eq(op, al_sym("vec-take")) || al_eq(op, al_sym("vec-drop"))) {
        return xan_t21c_takedrop_one(
          op,
          al_nth(int64_t{0}, ids),
          al_nth(int64_t{1}, ids),
          al_nth(int64_t{0}, ks),
          al_nth(int64_t{1}, ks),
          st,
          exp_k
        );
      } else {
        return xan_t21c_tail_one(al_nth(int64_t{0}, ids), al_nth(int64_t{0}, ks), st, exp_k);
      }
    }();
    if (al_is_null(al_head(res))) {
      return res;
    } else {
      return xan_t21c_eval_brs(op, al_tail(brs), exp_k, genv, al_cons(al_tail(res), acc));
    }
  }
}

/// Entry point invoked from xan-vc-eval-app-b for vec-append, vec-push, vec-sub, vec-take, vec-drop, vec-tail.
[[nodiscard]] AlVal xan_t21c_eval_vecx(auto hd, auto args, auto alen, auto env, auto st, auto genv, auto exp_k) {
  const auto vec_exp = al_if((al_is_pair(exp_k) && al_eq(al_head(exp_k), al_sym("vec"))), [&]() { return exp_k; }, [&]() { return nullptr; });
  if (al_eq(hd, al_sym("vec-append"))) {
    if (!(alen == int64_t{2})) {
      return al_cons(nullptr, "vec-append requires 2 args");
    } else {
      return xan_let_ok(
        (ar(xan_vc_eval_args_typed(args, al_list(vec_exp, vec_exp), env, st, genv)))(),
        xan_t21c_eval_brs(hd, ar, exp_k, genv, nullptr)
      );
    }
  } else if (al_eq(hd, al_sym("vec-push"))) {
    if (!(alen == int64_t{2})) {
      return al_cons(nullptr, "vec-push requires 2 args");
    } else {
      const auto ref_k = al_if(al_is_null(vec_exp), [&]() { return nullptr; }, [&]() { return xan_t18_ref_container_elem_ref(vec_exp); });
      const auto elem_exp = [&]() -> AlVal {
        if (!al_is_null(ref_k)) {
          return xan_t12_ref_k_base(ref_k);
        } else if (!al_is_null(vec_exp)) {
          return al_tail(vec_exp);
        } else {
          return nullptr;
        }
      }();
      return xan_let_ok(
        (ar(xan_vc_eval_args_typed(args, al_list(vec_exp, elem_exp), env, st, genv)))(),
        xan_t21c_eval_brs(hd, ar, exp_k, genv, nullptr)
      );
    }
  } else if (al_eq(hd, al_sym("vec-sub"))) {
    if (!(alen == int64_t{3})) {
      return al_cons(nullptr, "vec-sub requires 3 args");
    } else {
      return xan_let_ok(
        (ar(
          xan_vc_eval_args_typed(
            args,
            al_list(vec_exp, al_sym("int"), al_sym("int")),
            env,
            st,
            genv
          )
        ))(),
        xan_t21c_eval_brs(hd, ar, exp_k, genv, nullptr)
      );
    }
  } else if (al_eq(hd, al_sym("vec-take")) || al_eq(hd, al_sym("vec-drop"))) {
    if (!(alen == int64_t{2})) {
      return al_cons(nullptr, al_cat(al_str(hd), " requires 2 args"));
    } else {
      return xan_let_ok(
        (ar(xan_vc_eval_args_typed(args, al_list(vec_exp, al_sym("int")), env, st, genv)))(),
        xan_t21c_eval_brs(hd, ar, exp_k, genv, nullptr)
      );
    }
  } else if (al_eq(hd, al_sym("vec-tail"))) {
    if (!(alen == int64_t{1})) {
      return al_cons(nullptr, "vec-tail requires 1 arg");
    } else {
      return xan_let_ok(
        (ar(xan_vc_eval_args_typed(args, al_list(vec_exp), env, st, genv)))(),
        xan_t21c_eval_brs(hd, ar, exp_k, genv, nullptr)
      );
    }
  } else {
    return al_cons(nullptr, al_cat("Unsupported vector op: ", al_str(hd)));
  }
}

