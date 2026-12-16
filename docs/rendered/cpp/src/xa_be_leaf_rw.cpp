// [Alien pure view (cpp) | 220 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }
  else if constexpr (requires { x.is_f64(); }) return x.is_f64();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename X, typename C> inline bool al_member(const X& x, const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    for (const auto& e : xs) { if (al_equal(x, e)) return true; }
    return false;
  } else { (void)x; (void)xs; return false; }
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
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_init(auto ref, auto ns);
[[nodiscard]] AlVal xa_be_leaf_rw_idx_blk_delta(auto ref, auto b, auto d);
[[nodiscard]] AlVal xa_be_leaf_rw_init_tags(auto fps, auto cps, auto m);
[[nodiscard]] AlVal xa_be_leaf_rw_mk_blks(auto ref, auto names, auto i, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_blk(auto ref, auto nm);
[[nodiscard]] AlVal xa_be_leaf_rw_seeds(auto ref, auto ps, auto m);
[[nodiscard]] AlVal xa_be_leaf_rw_sites_blks(auto ref, auto names, auto nm, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_sites_insts(auto bn, auto is, auto nm, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_op(auto ins);
[[nodiscard]] AlVal xa_be_leaf_rw_subst_ops_acc(auto os, auto nm, auto o, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_subst_flat(auto os, auto nm, auto o, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_subst_inst1(auto ins, auto nm, auto o);
[[nodiscard]] AlVal xa_be_leaf_rw_subst_term1(auto tm, auto nm, auto o);
[[nodiscard]] AlVal xa_be_leaf_rw_subst_blks(auto ref, auto names, auto nm, auto o);
[[nodiscard]] AlVal xa_be_leaf_rw_subst_is(auto is, auto nm, auto o, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_rm_inst(auto is, auto ins, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_repl_is(auto is, auto old, auto new_, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_repl_is_many(auto is, auto old, auto news, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_refs_to_blks(auto ref, auto names, auto nm, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_refs_to_in(auto ref, auto names, auto pm, auto nm, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_refs_match(auto pb, auto rs, auto nm, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_rename_bref(auto r, auto tgt);
[[nodiscard]] AlVal xa_be_leaf_rw_retarget_sw(auto os, auto k, auto slot, auto tgt);
[[nodiscard]] AlVal xa_be_leaf_rw_retarget_sw_acc(auto os, auto k, auto slot, auto tgt, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_reach(auto ref, auto wl, auto seen);
[[nodiscard]] AlVal xa_be_leaf_rw_ref_names(auto rs, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_unseen(auto names, auto seen, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_rm_blks(auto ref, auto dead);
[[nodiscard]] AlVal xa_be_leaf_rw_del_blks(auto ref, auto dead);
[[nodiscard]] AlVal xa_be_leaf_rw_rm_blks_log(auto ref, auto dead);
[[nodiscard]] AlVal xa_be_leaf_rw_list_rm_acc(auto xs, auto x, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_any_nonpre_ref_p(auto ref, auto is);
[[nodiscard]] AlVal xa_be_leaf_rw_any_nonpre_at_p(auto ref, auto an, auto bn, auto is);
[[nodiscard]] AlVal xa_be_leaf_rw_has_div_ns(auto ref, auto ns);
[[nodiscard]] AlVal xa_be_leaf_rw_has_div_is(auto is);
[[nodiscard]] AlVal xa_be_leaf_rw_touched_seed(auto ref, auto an, auto wm, auto wr_p, auto ns, auto tm, auto wl);
[[nodiscard]] AlVal xa_be_leaf_rw_touched_bfs(auto ref, auto wl, auto tm);
[[nodiscard]] AlVal xa_be_leaf_rw_push_succs(auto rs, auto tm, auto wl);
[[nodiscard]] AlVal xa_be_leaf_rw_blk_dsts(auto is, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_rename_ps(auto ps, auto sfx);
[[nodiscard]] AlVal xa_be_leaf_rw_rename_ps_acc(auto ps, auto sfx, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_rename_is(auto is, auto sfx);
[[nodiscard]] AlVal xa_be_leaf_rw_rename_is_acc(auto is, auto sfx, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_rename_uses(auto b, auto names, auto sfx);
[[nodiscard]] AlVal xa_be_leaf_rw_local_names_ub(auto ub, auto bn, auto names);
[[nodiscard]] AlVal xa_be_leaf_rw_local_ps_p(auto ub, auto bn, auto ps);
[[nodiscard]] AlVal xa_be_leaf_rw_local_is_p(auto ub, auto bn, auto is);
[[nodiscard]] AlVal xa_be_leaf_rw_r0_copies(auto ref, auto b, auto rs, auto k, auto names);
[[nodiscard]] AlVal xa_be_leaf_rw_splice(auto order, auto bn, auto names);
[[nodiscard]] AlVal xa_be_leaf_rw_splice_acc(auto order, auto bn, auto names, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_r1b_match(auto ref, auto bigs, auto hn);
[[nodiscard]] AlVal xa_be_leaf_rw_r1b_big_sym(auto ref, auto bigs, auto vn);
[[nodiscard]] AlVal xa_be_leaf_rw_r1b_tag_chain(auto ref, auto c, auto kn);
[[nodiscard]] AlVal xa_be_leaf_rw_r1bt_match(auto ref, auto bigs, auto c);
[[nodiscard]] AlVal xa_be_leaf_rw_r1bt_word(auto ref, auto bigs, auto w);
[[nodiscard]] AlVal xa_be_leaf_rw_sb_operand(auto ref, auto ci);
[[nodiscard]] AlVal xa_be_leaf_rw_sb_load_p(auto ti);
[[nodiscard]] AlVal xa_be_leaf_rw_pure_p(auto ins);
[[nodiscard]] AlVal xa_be_leaf_rw_all_dead_p(auto ref, auto ns);
[[nodiscard]] AlVal xa_be_leaf_rw_r10s_subst(auto ref, auto ps, auto as);
[[nodiscard]] AlVal xa_be_leaf_rw_r10s_drop(auto ref, auto pbn, auto bn, auto j);
[[nodiscard]] AlVal xa_be_leaf_rw_drop_nth(auto xs, auto j);
[[nodiscard]] AlVal xa_be_leaf_rw_drop_nth_acc(auto xs, auto j, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_drop_arg_refs(auto ref, auto names, auto bn, auto j);
[[nodiscard]] AlVal xa_be_leaf_rw_drop_arg_ops(auto os, auto bn, auto j);
[[nodiscard]] AlVal xa_be_leaf_rw_drop_arg_acc(auto os, auto bn, auto j, auto acc);
[[nodiscard]] AlVal xa_be_leaf_rw_all_vars_p(auto os);
[[nodiscard]] AlVal xa_be_leaf_rw_r10m_subst(auto ref, auto tps, auto jargs);
[[nodiscard]] AlVal xa_be_leaf_rw_r8_scan(auto is, auto call_p, auto boxes, auto tags, auto consts);
[[nodiscard]] AlVal xa_be_leaf_rw_names_any_p(auto os, auto ns);
[[nodiscard]] AlVal xa_be_leaf_rw_r8_private_p(auto ref, auto bn, auto ns);
[[nodiscard]] AlVal xa_be_leaf_rw_r8_sites_in_p(auto ss, auto bn);
[[nodiscard]] AlVal xa_be_leaf_rw_has_ret_ns(auto ref, auto ns);
[[nodiscard]] AlVal xa_be_leaf_rw_any_irred_is(auto ref, auto an, auto bn, auto is);
[[nodiscard]] AlVal xa_be_leaf_rw_inv_param_src(auto ref, auto bn, auto idx, auto v, auto prs, auto cur);
[[nodiscard]] AlVal xa_be_leaf_rw_param_pos(auto ps, auto v, int64_t i);
[[nodiscard]] AlVal xa_be_leaf_rw_sole_bref(auto refs, auto bn, auto found);
[[nodiscard]] AlVal xa_be_leaf_rw_dom_arm_preds_p(auto an, auto idom, auto ti, auto dn, auto prs);
[[nodiscard]] AlVal xa_be_leaf_rw_sub8_of_p(auto ref, auto xn, auto nid);
[[nodiscard]] AlVal xa_be_leaf_rw_r1_dom_sum_p(auto ref, auto an, auto bi, auto bn, auto b);
[[nodiscard]] AlVal xa_be_leaf_rw_excl_missing_ks(auto ref, auto ex, auto ks);
[[nodiscard]] AlVal xa_be_leaf_rw_r17_put_bs(auto ref, auto bs, auto nms, auto effs);
[[nodiscard]] AlVal xa_be_leaf_rw_r17_spec_b(auto ref, auto an, auto bn, auto rs, auto args, auto avs, auto pse);
[[nodiscard]] AlVal xa_be_leaf_rw_r17_le_dom_p(auto ref, auto an, auto bn, auto so, auto eo);
[[nodiscard]] AlVal xa_be_leaf_rw_r17_le_walk(auto ref, auto cfg, auto idom, auto bi, auto sk, auto ek, auto ns);
[[nodiscard]] AlVal xa_be_leaf_rw_r17_env(auto ks, auto xs, auto m);

/// Block record of the replay state: `(name params insts term attrs)` with insts a list.
[[nodiscard]] AlVal xa_be_leaf_rb_mk(auto name, auto params, auto insts, auto term, auto attrs) {
  return al_list(name, params, insts, term, attrs);
}

[[nodiscard]] AlVal xa_be_leaf_rb_name(auto b) {
  return al_nth(int64_t{0}, b);
}

[[nodiscard]] AlVal xa_be_leaf_rb_params(auto b) {
  return al_nth(int64_t{1}, b);
}

[[nodiscard]] AlVal xa_be_leaf_rb_insts(auto b) {
  return al_nth(int64_t{2}, b);
}

[[nodiscard]] AlVal xa_be_leaf_rb_term(auto b) {
  return al_nth(int64_t{3}, b);
}

[[nodiscard]] AlVal xa_be_leaf_rb_attrs(auto b) {
  return al_nth(int64_t{3}, al_tail(b));
}

/// Convert an instruction vector or list to a list.
[[nodiscard]] AlVal xa_be_leaf_rw_insts_list(auto insts, auto i, auto n, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    return xa_be_leaf_rw_insts_list(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(xa_air_v_inst_at(insts, i), acc)
    );
  }
}

/// Collect the blocks of AIR function blocks into `(order . blkmap)`.
[[nodiscard]] AlVal xa_be_leaf_rw_blks_of(auto blks, auto b, auto nb, auto order, auto m) {
  if (b >= nb) {
    return al_cons(al_reverse(order), m);
  } else {
    const auto blk = xa_air_v_blk_at(blks, b);
    const auto nm = xa_air_blk_name(blk);
    const auto is = xa_air_blk_insts(blk);
    return xa_be_leaf_rw_blks_of(
      blks,
      al_fx_add(b, int64_t{1}),
      nb,
      al_cons(nm, order),
      al_put(m, nm, xa_be_leaf_rb_mk(
        nm,
        xa_air_blk_params(blk),
        xa_be_leaf_rw_insts_list(is, int64_t{0}, xa_air_v_ninsts(is), nullptr),
        xa_air_blk_term(blk),
        xa_air_blk_attrs(blk)
      ))
    );
  }
}

/// Filter module read-only LUT map `ro` to only labels referenced by `h.const (imm-data ...)` in `blks`.
[[nodiscard]] AlVal xa_be_leaf_rw_fn_ro_filter(auto blks, auto i, auto k, auto ro, auto acc) {
  if (i >= xa_air_v_nblks(blks)) {
    return acc;
  } else {
    const auto is = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
    if (k >= xa_air_v_ninsts(is)) {
      return xa_be_leaf_rw_fn_ro_filter(blks, al_fx_add(i, int64_t{1}), int64_t{0}, ro, acc);
    } else {
      const auto ins = xa_air_v_inst_at(is, k);
      const auto a0 = al_if(al_equal(xa_be_leaf_rw_op(ins), "h.const"), [&]() { return xa_be_leaf_rw_arg(ins, int64_t{0}); }, [&]() { return nullptr; });
      const auto nm = al_if((al_is_pair(a0) && al_eq(al_head(a0), al_sym("imm-data"))), [&]() { return al_str(al_nth(int64_t{1}, a0)); }, [&]() { return nullptr; });
      return xa_be_leaf_rw_fn_ro_filter(
        blks,
        i,
        al_fx_add(k, int64_t{1}),
        ro,
        al_if((al_truthy(nm) && al_has(ro, nm)), [&]() { return al_put(acc, nm, al_get(ro, nm)); }, [&]() { return acc; })
      );
    }
  }
}

/// Initial replay state `ref := fn-pre` for C parameters cps (FFI descriptors), C return type cret, and optional
/// immutable module BigInt map `bigs` (`sym -> exact-int` outside 61-bit fixnum range). Maintains exact incremental
/// indexes (`defm`, `uc`, `useb`, `pc`, `preds`) across all block mutations so def/use/pred lookups stay O(1).
[[nodiscard]] AlVal xa_be_leaf_rw_of_fn_ex(auto fn, auto cps, auto cret, auto bigs0) {
  const auto brp = (al_is_pair(bigs0) && al_eq(al_head(bigs0), al_sym("bigs-ro")));
  const auto bigs = al_if(al_truthy(brp), [&]() { return al_nth(int64_t{1}, bigs0); }, [&]() { return bigs0; });
  const auto ro0 = al_if(al_truthy(brp), [&]() { return al_nth(int64_t{2}, bigs0); }, [&]() { return nullptr; });
  const auto crc_ok = al_if((al_truthy(brp) && al_is_pair(al_tail(al_tail(al_tail(bigs0))))), [&]() { return al_nth(int64_t{3}, bigs0); }, [&]() { return nullptr; });
  const auto f64s0 = [&]() -> AlVal {
    if (al_truthy(brp) &&
      al_is_pair(al_tail(al_tail(al_tail(bigs0)))) &&
      al_is_pair(al_tail(al_tail(al_tail(al_tail(bigs0)))))) {
      return al_nth(int64_t{4}, bigs0);
    } else {
      return nullptr;
    }
  }();
  const auto blks = xa_air_fn_blocks(fn);
  const auto ro = al_if((al_is_map(ro0) && (al_len(ro0) > int64_t{0})), [&]() { return xa_be_leaf_rw_fn_ro_filter(blks, int64_t{0}, int64_t{0}, ro0, AlMap{}); }, [&]() { return nullptr; });
  const auto ro1 = al_if((al_is_map(ro) && (al_len(ro) > int64_t{0})), [&]() { return ro; }, [&]() { return nullptr; });
  const auto f64s = al_if((al_is_map(f64s0) && (al_len(f64s0) > int64_t{0})), [&]() { return xa_be_leaf_rw_fn_ro_filter(blks, int64_t{0}, int64_t{0}, f64s0, AlMap{}); }, [&]() { return nullptr; });
  const auto f64s1 = al_if((al_is_map(f64s) && (al_len(f64s) > int64_t{0})), [&]() { return f64s; }, [&]() { return nullptr; });
  const auto ob = xa_be_leaf_rw_blks_of(blks, int64_t{0}, xa_air_v_nblks(blks), nullptr, AlMap{});
  const auto r0 = xa_be_leaf_iv_puts(
    AlMap{},
    al_list(
      "name",
      xa_air_fn_name(fn),
      "params",
      xa_air_fn_params(fn),
      "rets",
      xa_air_fn_rets(fn),
      "eff",
      xa_air_fn_effects(fn),
      "caps",
      xa_air_fn_caps(fn),
      "attrs",
      xa_air_fn_attrs(fn),
      "order",
      al_head(ob),
      "blk",
      al_tail(ob),
      "tags",
      xa_be_leaf_rw_init_tags(xa_air_fn_params(fn), cps, AlMap{}),
      "rp",
      AlMap{},
      "nz",
      AlMap{},
      "bigs",
      al_if(al_is_map(bigs), [&]() { return bigs; }, [&]() { return AlMap{}; }),
      "ro",
      ro1,
      "f64s",
      f64s1,
      "crc-ok",
      crc_ok,
      "has-alloca",
      nullptr,
      "ro-err-blks",
      AlMap{},
      "defm",
      AlMap{},
      "uc",
      AlMap{},
      "useb",
      AlMap{},
      "pc",
      AlMap{},
      "preds",
      AlMap{},
      "tch",
      nullptr,
      "tch-stale",
      nullptr,
      "log",
      nullptr,
      "an",
      nullptr,
      "r6-an",
      nullptr,
      "r6-tch",
      nullptr,
      "dirty",
      true,
      "cps",
      cps,
      "cret",
      cret,
      "round",
      int64_t{0},
      "fresh",
      int64_t{0}
    )
  );
  return xa_be_leaf_rw_idx_init(r0, al_head(ob));
}

/// Populate incremental def/use/pred indexes across initial block list ns in O(N).
[[nodiscard]] AlVal xa_be_leaf_rw_idx_init(auto ref, auto ns) {
  if (al_is_null(ns)) {
    return ref;
  } else {
    return xa_be_leaf_rw_idx_init(
      xa_be_leaf_rw_idx_blk_delta(ref, xa_be_leaf_rw_blk(ref, al_head(ns)), int64_t{1}),
      al_tail(ns)
    );
  }
}

/// Incremental index helpers: update `uc`/`useb` for one var use, operand lists, instructions, `defm`, and `pc`/`preds`.
[[nodiscard]] AlVal xa_be_leaf_rw_idx_uop(auto st, auto bn, auto nm, auto d) {
  const auto uc = al_head(st);
  const auto ub = al_tail(st);
  const auto c = al_fx_add(al_if(al_has(uc, nm), [&]() { return al_get(uc, nm); }, [&]() { return int64_t{0}; }), d);
  const auto uc1 = al_if((c > int64_t{0}), [&]() { return al_put(uc, nm, c); }, [&]() { return al_del(uc, nm); });
  const auto bm = al_if(al_has(ub, nm), [&]() { return al_get(ub, nm); }, [&]() { return AlMap{}; });
  const auto bc = al_fx_add(al_if(al_has(bm, bn), [&]() { return al_get(bm, bn); }, [&]() { return int64_t{0}; }), d);
  const auto bm1 = al_if((bc > int64_t{0}), [&]() { return al_put(bm, bn, bc); }, [&]() { return al_del(bm, bn); });
  const auto ub1 = al_if((al_len(bm1) > int64_t{0}), [&]() { return al_put(ub, nm, bm1); }, [&]() { return al_del(ub, nm); });
  return al_cons(uc1, ub1);
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_ops(auto st, auto bn, auto os, auto d) {
  if (al_is_null(os)) {
    return st;
  } else if (!al_is_pair(al_head(os))) {
    return xa_be_leaf_rw_idx_ops(st, bn, al_tail(os), d);
  } else if (al_eq(al_head(al_head(os)), al_sym("var")) && al_is_str(al_nth(int64_t{1}, al_head(os)))) {
    return xa_be_leaf_rw_idx_ops(
      xa_be_leaf_rw_idx_uop(st, bn, al_nth(int64_t{1}, al_head(os)), d),
      bn,
      al_tail(os),
      d
    );
  } else if (al_eq(al_head(al_head(os)), al_sym("blk-ref"))) {
    return xa_be_leaf_rw_idx_ops(
      st,
      bn,
      xa_append_fast(al_nth(int64_t{2}, al_head(os)), al_tail(os)),
      d
    );
  } else if (al_eq(al_head(al_head(os)), al_sym("sw-arm"))) {
    return xa_be_leaf_rw_idx_ops(
      st,
      bn,
      xa_append_fast(al_tail(al_tail(al_head(os))), al_tail(os)),
      d
    );
  } else {
    return xa_be_leaf_rw_idx_ops(st, bn, al_tail(os), d);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_insts_u(auto st, auto bn, auto is, auto d) {
  if (al_is_null(is)) {
    return st;
  } else {
    return xa_be_leaf_rw_idx_insts_u(
      xa_be_leaf_rw_idx_ops(st, bn, xa_air_inst_args(al_head(is)), d),
      bn,
      al_tail(is),
      d
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_defs_ps(auto dm, auto bn, auto ps, auto add_p) {
  if (al_is_null(ps)) {
    return dm;
  } else {
    const auto nm = al_head(al_head(ps));
    return xa_be_leaf_rw_idx_defs_ps(
      al_if(al_truthy(add_p), [&]() { return al_put(dm, nm, al_cons(bn, al_sym("param"))); }, [&]() { return al_del(dm, nm); }),
      bn,
      al_tail(ps),
      add_p
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_defs_ds(auto dm, auto bn, auto ins, auto ds, auto add_p) {
  if (al_is_null(ds)) {
    return dm;
  } else {
    const auto nm = xa_air_v_dst_name(al_head(ds));
    return xa_be_leaf_rw_idx_defs_ds(
      al_if(al_truthy(add_p), [&]() { return al_put(dm, nm, al_cons(bn, ins)); }, [&]() { return al_del(dm, nm); }),
      bn,
      ins,
      al_tail(ds),
      add_p
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_defs_is(auto dm, auto bn, auto is, auto add_p) {
  if (al_is_null(is)) {
    return dm;
  } else {
    return xa_be_leaf_rw_idx_defs_is(
      xa_be_leaf_rw_idx_defs_ds(dm, bn, al_head(is), xa_air_inst_dsts(al_head(is)), add_p),
      bn,
      al_tail(is),
      add_p
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_edges(auto st, auto bn, auto rs, auto d) {
  if (al_is_null(rs)) {
    return st;
  } else {
    const auto pc = al_head(st);
    const auto pr = al_tail(st);
    const auto tgt = al_nth(int64_t{1}, al_head(rs));
    const auto c = al_fx_add(al_if(al_has(pc, tgt), [&]() { return al_get(pc, tgt); }, [&]() { return int64_t{0}; }), d);
    const auto pc1 = al_if((c > int64_t{0}), [&]() { return al_put(pc, tgt, c); }, [&]() { return al_del(pc, tgt); });
    const auto pm = al_if(al_has(pr, tgt), [&]() { return al_get(pr, tgt); }, [&]() { return AlMap{}; });
    const auto ec = al_fx_add(al_if(al_has(pm, bn), [&]() { return al_get(pm, bn); }, [&]() { return int64_t{0}; }), d);
    const auto pm1 = al_if((ec > int64_t{0}), [&]() { return al_put(pm, bn, ec); }, [&]() { return al_del(pm, bn); });
    const auto pr1 = al_if((al_len(pm1) > int64_t{0}), [&]() { return al_put(pr, tgt, pm1); }, [&]() { return al_del(pr, tgt); });
    return xa_be_leaf_rw_idx_edges(al_cons(pc1, pr1), bn, al_tail(rs), d);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_idx_blk_delta(auto ref, auto b, auto d) {
  const auto bn = xa_be_leaf_rb_name(b);
  const auto add_p = (d > int64_t{0});
  const auto dm1 = xa_be_leaf_rw_idx_defs_is(
    xa_be_leaf_rw_idx_defs_ps(al_get(ref, "defm"), bn, xa_be_leaf_rb_params(b), add_p),
    bn,
    xa_be_leaf_rb_insts(b),
    add_p
  );
  const auto u0 = al_cons(al_get(ref, "uc"), al_get(ref, "useb"));
  const auto u1 = xa_be_leaf_rw_idx_ops(
    xa_be_leaf_rw_idx_insts_u(u0, bn, xa_be_leaf_rb_insts(b), d),
    bn,
    xa_air_term_args(xa_be_leaf_rb_term(b)),
    d
  );
  const auto e1 = xa_be_leaf_rw_idx_edges(
    al_cons(al_get(ref, "pc"), al_get(ref, "preds")),
    bn,
    xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)),
    d
  );
  return xa_be_leaf_iv_puts(
    ref,
    al_list(
      "defm",
      dm1,
      "uc",
      al_head(u1),
      "useb",
      al_tail(u1),
      "pc",
      al_head(e1),
      "preds",
      al_tail(e1)
    )
  );
}

/// Initial representation tag of every parameter from its C type (Section 3.4); `raw-u64-mod`, `raw-bool`, and
/// `raw-f64` are only reached through an R11 transaction, so `u64`/`i64`/`int` start tagged and bool/f64 untagged.
[[nodiscard]] AlVal xa_be_leaf_rw_init_tags(auto fps, auto cps, auto m) {
  if (al_is_null(fps) || al_is_null(cps)) {
    return m;
  } else {
    const auto fty = xa_be_x64_param_fty(al_head(cps));
    return xa_be_leaf_rw_init_tags(
      al_tail(fps),
      al_tail(cps),
      al_put(m, xa_air_v_param_name(al_head(fps)), [&]() -> AlVal {
        if (al_equal(fty, "i64") || al_equal(fty, "int")) {
          return "tagged-61-signed";
        } else if (al_equal(fty, "u64")) {
          return "tagged-60-unsigned";
        } else if (al_equal(fty, "c-ptr")) {
          return "tagged-56-ptr";
        } else if (al_equal(fty, "i32")) {
          return "raw-i32";
        } else if (al_equal(fty, "u32")) {
          return "raw-u32";
        } else if (al_equal(fty, "bool")) {
          return "val-bool-pending";
        } else if (al_equal(fty, "f64")) {
          return "f64-pending";
        } else {
          return "unsupported";
        }
      }())
    );
  }
}

/// Rebuild an AIR-L function from replay state ref (blocks numbered by position).
[[nodiscard]] AlVal xa_be_leaf_rw_to_fn(auto ref) {
  const auto bl = xa_be_leaf_rw_mk_blks(ref, al_get(ref, "order"), int64_t{0}, nullptr);
  const auto bv = xa_air_list_to_vec(bl);
  const auto f0 = xa_air_mk_fn(
    al_get(ref, "name"),
    al_get(ref, "params"),
    al_get(ref, "rets"),
    al_get(ref, "eff"),
    al_get(ref, "caps"),
    bv,
    nullptr,
    nullptr,
    nullptr,
    al_get(ref, "attrs")
  );
  return xa_air_opt_rebuild_fn(f0, bv);
}

[[nodiscard]] AlVal xa_be_leaf_rw_mk_blks(auto ref, auto names, auto i, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    const auto b = xa_be_leaf_rw_blk(ref, al_head(names));
    return xa_be_leaf_rw_mk_blks(
      ref,
      al_tail(names),
      al_fx_add(i, int64_t{1}),
      al_cons(xa_air_mk_blk(
        i,
        xa_be_leaf_rb_name(b),
        xa_be_leaf_rb_params(b),
        xa_air_list_to_vec(xa_be_leaf_rb_insts(b)),
        xa_be_leaf_rb_term(b),
        xa_be_leaf_rb_attrs(b)
      ), acc)
    );
  }
}

/// Block record of name nm, or nil.
[[nodiscard]] AlVal xa_be_leaf_rw_blk(auto ref, auto nm) {
  const auto m = al_get(ref, "blk");
  if (al_has(m, nm)) {
    return al_get(m, nm);
  } else {
    return nullptr;
  }
}

/// Replace (or add) block record b, incrementally updating `defm`/`uc`/`useb`/`pc`/`preds` on changed parts only.
[[nodiscard]] AlVal xa_be_leaf_rw_put_blk(auto ref, auto b) {
  const auto bn = xa_be_leaf_rb_name(b);
  const auto old = xa_be_leaf_rw_blk(ref, bn);
  if (al_is_null(old)) {
    return al_put(xa_be_leaf_rw_idx_blk_delta(ref, b, int64_t{1}), "blk", al_put(al_get(ref, "blk"), bn, b));
  } else {
    const auto p_chg = (!(al_eq(xa_be_leaf_rb_params(old), xa_be_leaf_rb_params(b))));
    const auto i_chg = (!(al_eq(xa_be_leaf_rb_insts(old), xa_be_leaf_rb_insts(b))));
    const auto t_chg = (!(al_eq(xa_be_leaf_rb_term(old), xa_be_leaf_rb_term(b))));
    const auto dm0 = al_get(ref, "defm");
    const auto dm1 = al_if(al_truthy(p_chg), [&]() { return xa_be_leaf_rw_idx_defs_ps(dm0, bn, xa_be_leaf_rb_params(old), nullptr); }, [&]() { return dm0; });
    const auto dm2 = al_if(al_truthy(i_chg), [&]() { return xa_be_leaf_rw_idx_defs_is(dm1, bn, xa_be_leaf_rb_insts(old), nullptr); }, [&]() { return dm1; });
    const auto dm3 = al_if(al_truthy(p_chg), [&]() { return xa_be_leaf_rw_idx_defs_ps(dm2, bn, xa_be_leaf_rb_params(b), true); }, [&]() { return dm2; });
    const auto dm4 = al_if(al_truthy(i_chg), [&]() { return xa_be_leaf_rw_idx_defs_is(dm3, bn, xa_be_leaf_rb_insts(b), true); }, [&]() { return dm3; });
    const auto u0 = al_cons(al_get(ref, "uc"), al_get(ref, "useb"));
    const auto u1 = [&]() -> AlVal {
      if (al_truthy(i_chg)) {
        return xa_be_leaf_rw_idx_insts_u(
          xa_be_leaf_rw_idx_insts_u(u0, bn, xa_be_leaf_rb_insts(old), int64_t{-1}),
          bn,
          xa_be_leaf_rb_insts(b),
          int64_t{1}
        );
      } else {
        return u0;
      }
    }();
    const auto u2 = [&]() -> AlVal {
      if (al_truthy(t_chg)) {
        return xa_be_leaf_rw_idx_ops(
          xa_be_leaf_rw_idx_ops(u1, bn, xa_air_term_args(xa_be_leaf_rb_term(old)), int64_t{-1}),
          bn,
          xa_air_term_args(xa_be_leaf_rb_term(b)),
          int64_t{1}
        );
      } else {
        return u1;
      }
    }();
    const auto e0 = al_cons(al_get(ref, "pc"), al_get(ref, "preds"));
    const auto e1 = [&]() -> AlVal {
      if (al_truthy(t_chg)) {
        return xa_be_leaf_rw_idx_edges(
          xa_be_leaf_rw_idx_edges(
            e0,
            bn,
            xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(old)),
            int64_t{-1}
          ),
          bn,
          xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)),
          int64_t{1}
        );
      } else {
        return e0;
      }
    }();
    return xa_be_leaf_iv_puts(
      ref,
      al_list(
        "blk",
        al_put(al_get(ref, "blk"), bn, b),
        "defm",
        dm4,
        "uc",
        al_head(u2),
        "useb",
        al_tail(u2),
        "pc",
        al_head(e1),
        "preds",
        al_tail(e1)
      )
    );
  }
}

/// Remove block record named bn and subtract its defs/uses/edges from incremental indexes (also pruning `ro-err-blks`).
[[nodiscard]] AlVal xa_be_leaf_rw_del_blk(auto ref, auto bn) {
  const auto old = xa_be_leaf_rw_blk(ref, bn);
  if (al_is_null(old)) {
    return ref;
  } else {
    const auto r1 = al_put(xa_be_leaf_rw_idx_blk_delta(ref, old, int64_t{-1}), "blk", al_del(al_get(ref, "blk"), bn));
    const auto rb = al_get(r1, "ro-err-blks");
    if (al_is_map(rb) && al_has(rb, bn)) {
      return al_put(r1, "ro-err-blks", al_del(rb, bn));
    } else {
      return r1;
    }
  }
}

/// Mark ref dirty (its cached analysis and `touched` map must be recomputed before the next interval/PRE proof).
[[nodiscard]] AlVal xa_be_leaf_rw_dirty(auto ref) {
  return xa_be_leaf_iv_puts(
    ref,
    al_list(
      "dirty",
      true,
      "an",
      nullptr,
      "r6-an",
      nullptr,
      "r6-tch",
      nullptr,
      "tch",
      nullptr,
      "tch-stale",
      nullptr
    )
  );
}

/// Append a deletion/rewrite record to the accounting log.
[[nodiscard]] AlVal xa_be_leaf_rw_log(auto ref, auto e) {
  return al_put(ref, "log", al_cons(e, al_get(ref, "log")));
}

/// The analysis of the current ref (recomputed when dirty), or 'fail. Seeds come from the current tags.
[[nodiscard]] AlVal xa_be_leaf_rw_an(auto ref) {
  if ((!(al_truthy(al_get(ref, "dirty")))) && (!(al_is_null(al_get(ref, "an"))))) {
    return al_cons(ref, al_get(ref, "an"));
  } else {
    const auto s0 = xa_be_leaf_rw_seeds(ref, al_get(ref, "params"), AlMap{});
    const auto ro = al_get(ref, "ro");
    const auto s1 = al_if((al_is_map(ro) && (al_len(ro) > int64_t{0})), [&]() { return al_put(s0, al_sym("xa-leaf-ro"), ro); }, [&]() { return s0; });
    const auto an = xa_be_leaf_iv_analyze(xa_be_leaf_rw_to_fn(ref), s1);
    return al_cons(al_put(al_put(ref, "an", an), "dirty", nullptr), an);
  }
}

/// Analysis seeds of the function parameters from their current representation tags.
[[nodiscard]] AlVal xa_be_leaf_rw_seeds(auto ref, auto ps, auto m) {
  if (al_is_null(ps)) {
    return m;
  } else {
    const auto pn = xa_air_v_param_name(al_head(ps));
    const auto tg = al_get(al_get(ref, "tags"), pn);
    return xa_be_leaf_rw_seeds(ref, al_tail(ps), al_put(m, pn, xa_be_leaf_iv_seed(tg)));
  }
}

/// True when operand o is `(var nm)`.
[[nodiscard]] AlVal xa_be_leaf_rw_var_p(auto o, auto nm) {
  return (al_is_pair(o) && al_eq(al_head(o), al_sym("var")) && al_equal(al_nth(int64_t{1}, o), nm));
}

/// SSA name of `(var x)` operand o, else nil.
[[nodiscard]] AlVal xa_be_leaf_rw_vname(auto o) {
  if (al_is_pair(o) && al_eq(al_head(o), al_sym("var")) && al_is_str(al_nth(int64_t{1}, o))) {
    return al_nth(int64_t{1}, o);
  } else {
    return nullptr;
  }
}

/// Count reads of nm inside operand list os (block-ref and switch-arm arguments included).
[[nodiscard]] AlVal xa_be_leaf_rw_count_ops(auto os, auto nm, auto n) {
  if (al_is_null(os)) {
    return n;
  } else if (!al_is_pair(al_head(os))) {
    return xa_be_leaf_rw_count_ops(al_tail(os), nm, n);
  } else if (al_truthy(xa_be_leaf_rw_var_p(al_head(os), nm))) {
    return xa_be_leaf_rw_count_ops(al_tail(os), nm, al_fx_add(n, int64_t{1}));
  } else if (al_eq(al_head(al_head(os)), al_sym("blk-ref"))) {
    return xa_be_leaf_rw_count_ops(
      xa_append_fast(al_nth(int64_t{2}, al_head(os)), al_tail(os)),
      nm,
      n
    );
  } else if (al_eq(al_head(al_head(os)), al_sym("sw-arm"))) {
    return xa_be_leaf_rw_count_ops(
      xa_append_fast(al_tail(al_tail(al_head(os))), al_tail(os)),
      nm,
      n
    );
  } else {
    return xa_be_leaf_rw_count_ops(al_tail(os), nm, n);
  }
}

/// Number of reads of SSA name nm anywhere in ref (O(1) via incremental `uc` index).
[[nodiscard]] AlVal xa_be_leaf_rw_nuses(auto ref, auto nm) {
  const auto uc = al_get(ref, "uc");
  if (al_has(uc, nm)) {
    return al_get(uc, nm);
  } else {
    return int64_t{0};
  }
}

/// Use sites of nm: list of `(blkname kind inst)` with kind 'inst or 'term, scanning only blocks in `useb[nm]`.
[[nodiscard]] AlVal xa_be_leaf_rw_sites(auto ref, auto nm) {
  const auto ub = al_get(ref, "useb");
  const auto bm = al_if(al_has(ub, nm), [&]() { return al_get(ub, nm); }, [&]() { return nullptr; });
  if (al_is_null(bm)) {
    return nullptr;
  } else {
    return xa_be_leaf_rw_sites_blks(ref, al_map_keys(bm), nm, nullptr);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_sites_blks(auto ref, auto names, auto nm, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    const auto b = xa_be_leaf_rw_blk(ref, al_head(names));
    const auto a1 = xa_be_leaf_rw_sites_insts(al_head(names), xa_be_leaf_rb_insts(b), nm, acc);
    const auto a2 = al_if((xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(b)), nm, int64_t{0}) > int64_t{0}), [&]() { return al_cons(al_list(al_head(names), al_sym("term"), xa_be_leaf_rb_term(b)), a1); }, [&]() { return a1; });
    return xa_be_leaf_rw_sites_blks(ref, al_tail(names), nm, a2);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_sites_insts(auto bn, auto is, auto nm, auto acc) {
  if (al_is_null(is)) {
    return acc;
  } else if (xa_be_leaf_rw_count_ops(xa_air_inst_args(al_head(is)), nm, int64_t{0}) > int64_t{0}) {
    return xa_be_leaf_rw_sites_insts(
      bn,
      al_tail(is),
      nm,
      al_cons(al_list(bn, al_sym("inst"), al_head(is)), acc)
    );
  } else {
    return xa_be_leaf_rw_sites_insts(bn, al_tail(is), nm, acc);
  }
}

/// Defining `(blkname . inst)` of SSA name nm, `(blkname . 'param)` for a block parameter, or nil (O(1) via `defm`).
[[nodiscard]] AlVal xa_be_leaf_rw_def(auto ref, auto nm) {
  const auto dm = al_get(ref, "defm");
  if (al_truthy(nm) && al_has(dm, nm)) {
    return al_get(dm, nm);
  } else {
    return nullptr;
  }
}

/// Defining instruction of nm or nil.
[[nodiscard]] AlVal xa_be_leaf_rw_dinst(auto ref, auto nm) {
  const auto d = xa_be_leaf_rw_def(ref, nm);
  if (al_is_pair(d) && (!(al_eq(al_tail(d), al_sym("param"))))) {
    return al_tail(d);
  } else {
    return nullptr;
  }
}

/// Opcode string of instruction ins.
[[nodiscard]] AlVal xa_be_leaf_rw_op(auto ins) {
  return al_str(xa_air_inst_op(ins));
}

/// First destination name of ins, or nil.
[[nodiscard]] AlVal xa_be_leaf_rw_d0(auto ins) {
  const auto ds = xa_air_inst_dsts(ins);
  if (al_is_pair(ds)) {
    return xa_air_v_dst_name(al_head(ds));
  } else {
    return nullptr;
  }
}

/// First destination type string of ins, or "".
[[nodiscard]] AlVal xa_be_leaf_rw_dty(auto ins) {
  const auto ds = xa_air_inst_dsts(ins);
  if (al_is_pair(ds)) {
    return al_str(xa_air_v_param_type(al_head(ds)));
  } else {
    return "";
  }
}

/// Substitute operand o for every read of nm inside operand list os.
[[nodiscard]] AlVal xa_be_leaf_rw_subst_ops(auto os, auto nm, auto o) {
  return xa_be_leaf_rw_subst_ops_acc(os, nm, o, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_subst_ops_acc(auto os, auto nm, auto o, auto acc) {
  if (al_is_null(os)) {
    return al_reverse(acc);
  } else if (!al_is_pair(al_head(os))) {
    return xa_be_leaf_rw_subst_ops_acc(al_tail(os), nm, o, al_cons(al_head(os), acc));
  } else if (al_truthy(xa_be_leaf_rw_var_p(al_head(os), nm))) {
    return xa_be_leaf_rw_subst_ops_acc(al_tail(os), nm, o, al_cons(o, acc));
  } else if (al_eq(al_head(al_head(os)), al_sym("blk-ref"))) {
    return xa_be_leaf_rw_subst_ops_acc(
      al_tail(os),
      nm,
      o,
      al_cons(al_list(
        al_sym("blk-ref"),
        al_nth(int64_t{1}, al_head(os)),
        xa_be_leaf_rw_subst_flat(al_nth(int64_t{2}, al_head(os)), nm, o, nullptr)
      ), acc)
    );
  } else if (al_eq(al_head(al_head(os)), al_sym("sw-arm"))) {
    return xa_be_leaf_rw_subst_ops_acc(
      al_tail(os),
      nm,
      o,
      al_cons(al_cons(al_sym("sw-arm"), al_cons(al_nth(int64_t{1}, al_head(os)), xa_be_leaf_rw_subst_ops(al_tail(al_tail(al_head(os))), nm, o))), acc)
    );
  } else {
    return xa_be_leaf_rw_subst_ops_acc(al_tail(os), nm, o, al_cons(al_head(os), acc));
  }
}

/// Substitute o for `(var nm)` in a flat operand list (block-reference arguments).
[[nodiscard]] AlVal xa_be_leaf_rw_subst_flat(auto os, auto nm, auto o, auto acc) {
  if (al_is_null(os)) {
    return al_reverse(acc);
  } else if (al_truthy(xa_be_leaf_rw_var_p(al_head(os), nm))) {
    return xa_be_leaf_rw_subst_flat(al_tail(os), nm, o, al_cons(o, acc));
  } else {
    return xa_be_leaf_rw_subst_flat(al_tail(os), nm, o, al_cons(al_head(os), acc));
  }
}

/// Instruction ins with its operands rewritten by `(xa-be-leaf-rw-subst-ops args nm o)` (the identical record when
/// it does not read nm, so instruction identity survives unrelated substitutions).
[[nodiscard]] AlVal xa_be_leaf_rw_subst_inst(auto ins, auto nm, auto o) {
  if (xa_be_leaf_rw_count_ops(xa_air_inst_args(ins), nm, int64_t{0}) == int64_t{0}) {
    return ins;
  } else {
    return xa_be_leaf_rw_subst_inst1(ins, nm, o);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_subst_inst1(auto ins, auto nm, auto o) {
  return xa_air_mk_inst(
    xa_air_inst_dsts(ins),
    xa_air_inst_op(ins),
    xa_be_leaf_rw_subst_ops(xa_air_inst_args(ins), nm, o),
    xa_air_inst_facts(ins),
    xa_air_inst_src(ins),
    xa_air_inst_attrs(ins)
  );
}

/// Terminator tm with operands rewritten (identical when it does not read nm).
[[nodiscard]] AlVal xa_be_leaf_rw_subst_term(auto tm, auto nm, auto o) {
  if (xa_be_leaf_rw_count_ops(xa_air_term_args(tm), nm, int64_t{0}) == int64_t{0}) {
    return tm;
  } else {
    return xa_be_leaf_rw_subst_term1(tm, nm, o);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_subst_term1(auto tm, auto nm, auto o) {
  return xa_air_mk_term(
    xa_air_term_op(tm),
    xa_be_leaf_rw_subst_ops(xa_air_term_args(tm), nm, o),
    xa_air_term_src(tm),
    xa_air_term_attrs(tm)
  );
}

/// Replace every read of nm in ref by operand o, visiting only blocks in `useb[nm]`.
[[nodiscard]] AlVal xa_be_leaf_rw_subst(auto ref, auto nm, auto o) {
  const auto ub = al_get(ref, "useb");
  const auto bm = al_if(al_has(ub, nm), [&]() { return al_get(ub, nm); }, [&]() { return nullptr; });
  if (al_is_null(bm)) {
    return ref;
  } else {
    return xa_be_leaf_rw_subst_blks(ref, al_map_keys(bm), nm, o);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_subst_blks(auto ref, auto names, auto nm, auto o) {
  if (al_is_null(names)) {
    return ref;
  } else {
    const auto b = xa_be_leaf_rw_blk(ref, al_head(names));
    return xa_be_leaf_rw_subst_blks(
      xa_be_leaf_rw_put_blk(
        ref,
        xa_be_leaf_rb_mk(
          xa_be_leaf_rb_name(b),
          xa_be_leaf_rb_params(b),
          xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(b), nm, o, nullptr),
          xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(b), nm, o),
          xa_be_leaf_rb_attrs(b)
        )
      ),
      al_tail(names),
      nm,
      o
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_subst_is(auto is, auto nm, auto o, auto acc) {
  if (al_is_null(is)) {
    return al_reverse(acc);
  } else {
    return xa_be_leaf_rw_subst_is(
      al_tail(is),
      nm,
      o,
      al_cons(xa_be_leaf_rw_subst_inst(al_head(is), nm, o), acc)
    );
  }
}

/// Delete the instruction defining nm (logged as `(rule blk dst op)`): O(1) index lookup/delta on `defm`/`uc`/`useb`,
/// plus O(I) instruction-list prefix scan and rebuild via `xa-be-leaf-rw-rm-inst` (up to O(I^2) for I dead defs in one block).
[[nodiscard]] AlVal xa_be_leaf_rw_del_def(auto ref, auto nm, auto rule) {
  const auto d = xa_be_leaf_rw_def(ref, nm);
  if (al_is_null(d) || al_eq(al_tail(d), al_sym("param"))) {
    return ref;
  } else {
    const auto bn = al_head(d);
    const auto ins = al_tail(d);
    const auto b = xa_be_leaf_rw_blk(ref, bn);
    const auto nb = xa_be_leaf_rb_mk(
      bn,
      xa_be_leaf_rb_params(b),
      xa_be_leaf_rw_rm_inst(xa_be_leaf_rb_insts(b), ins, nullptr),
      xa_be_leaf_rb_term(b),
      xa_be_leaf_rb_attrs(b)
    );
    const auto dm1 = xa_be_leaf_rw_idx_defs_ds(al_get(ref, "defm"), bn, ins, xa_air_inst_dsts(ins), nullptr);
    const auto u1 = xa_be_leaf_rw_idx_ops(
      al_cons(al_get(ref, "uc"), al_get(ref, "useb")),
      bn,
      xa_air_inst_args(ins),
      int64_t{-1}
    );
    return xa_be_leaf_rw_log(
      xa_be_leaf_iv_puts(
        ref,
        al_list(
          "blk",
          al_put(al_get(ref, "blk"), bn, nb),
          "defm",
          dm1,
          "uc",
          al_head(u1),
          "useb",
          al_tail(u1)
        )
      ),
      al_list(rule, bn, nm, xa_be_leaf_rw_op(ins))
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_rm_inst(auto is, auto ins, auto acc) {
  if (al_is_null(is)) {
    return al_reverse(acc);
  } else if (al_eq(al_head(is), ins)) {
    return xa_append_fast(al_reverse(acc), al_tail(is));
  } else {
    return xa_be_leaf_rw_rm_inst(al_tail(is), ins, al_cons(al_head(is), acc));
  }
}

/// Replace instruction old (by identity) with new in ref, applying the index delta only when old was found in block bn.
[[nodiscard]] AlVal xa_be_leaf_rw_repl_inst(auto ref, auto bn, auto old, auto new_) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  const auto nis = al_if(al_truthy(b), [&]() { return xa_be_leaf_rw_repl_is(xa_be_leaf_rb_insts(b), old, new_, nullptr); }, [&]() { return nullptr; });
  if (al_is_null(nis)) {
    return ref;
  } else {
    const auto nb = xa_be_leaf_rb_mk(
      bn,
      xa_be_leaf_rb_params(b),
      nis,
      xa_be_leaf_rb_term(b),
      xa_be_leaf_rb_attrs(b)
    );
    const auto dm1 = xa_be_leaf_rw_idx_defs_ds(
      xa_be_leaf_rw_idx_defs_ds(al_get(ref, "defm"), bn, old, xa_air_inst_dsts(old), nullptr),
      bn,
      new_,
      xa_air_inst_dsts(new_),
      true
    );
    const auto u1 = xa_be_leaf_rw_idx_ops(
      xa_be_leaf_rw_idx_ops(
        al_cons(al_get(ref, "uc"), al_get(ref, "useb")),
        bn,
        xa_air_inst_args(old),
        int64_t{-1}
      ),
      bn,
      xa_air_inst_args(new_),
      int64_t{1}
    );
    return xa_be_leaf_iv_puts(
      ref,
      al_list(
        "blk",
        al_put(al_get(ref, "blk"), bn, nb),
        "defm",
        dm1,
        "uc",
        al_head(u1),
        "useb",
        al_tail(u1)
      )
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_repl_is(auto is, auto old, auto new_, auto acc) {
  if (al_is_null(is)) {
    return nullptr;
  } else if (al_eq(al_head(is), old)) {
    return xa_append_fast(al_reverse(al_cons(new_, acc)), al_tail(is));
  } else {
    return xa_be_leaf_rw_repl_is(al_tail(is), old, new_, al_cons(al_head(is), acc));
  }
}

/// Replace instruction old (by identity) with a list of instructions news in block bn of ref.
[[nodiscard]] AlVal xa_be_leaf_rw_repl_inst_many(auto ref, auto bn, auto old, auto news) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  const auto nb = xa_be_leaf_rb_mk(
    bn,
    xa_be_leaf_rb_params(b),
    xa_be_leaf_rw_repl_is_many(xa_be_leaf_rb_insts(b), old, news, nullptr),
    xa_be_leaf_rb_term(b),
    xa_be_leaf_rb_attrs(b)
  );
  const auto dm1 = xa_be_leaf_rw_idx_defs_is(
    xa_be_leaf_rw_idx_defs_ds(al_get(ref, "defm"), bn, old, xa_air_inst_dsts(old), nullptr),
    bn,
    news,
    true
  );
  const auto u1 = xa_be_leaf_rw_idx_insts_u(
    xa_be_leaf_rw_idx_ops(
      al_cons(al_get(ref, "uc"), al_get(ref, "useb")),
      bn,
      xa_air_inst_args(old),
      int64_t{-1}
    ),
    bn,
    news,
    int64_t{1}
  );
  return xa_be_leaf_iv_puts(
    ref,
    al_list(
      "blk",
      al_put(al_get(ref, "blk"), bn, nb),
      "defm",
      dm1,
      "uc",
      al_head(u1),
      "useb",
      al_tail(u1)
    )
  );
}

[[nodiscard]] AlVal xa_be_leaf_rw_repl_is_many(auto is, auto old, auto news, auto acc) {
  if (al_is_null(is)) {
    return al_reverse(acc);
  } else if (al_eq(al_head(is), old)) {
    return xa_rev_prepend(acc, xa_append_fast(news, al_tail(is)));
  } else {
    return xa_be_leaf_rw_repl_is_many(al_tail(is), old, news, al_cons(al_head(is), acc));
  }
}

/// Replace the terminator of block bn.
[[nodiscard]] AlVal xa_be_leaf_rw_set_term(auto ref, auto bn, auto tm) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  return xa_be_leaf_rw_put_blk(
    ref,
    xa_be_leaf_rb_mk(
      bn,
      xa_be_leaf_rb_params(b),
      xa_be_leaf_rb_insts(b),
      tm,
      xa_be_leaf_rb_attrs(b)
    )
  );
}

/// Every reference `(pblk slot args)` to block nm from terminators of ref, in block order: avoids an `order` scan when
/// nm has 0 or 1 distinct predecessor via `preds[nm]` (scanned predecessor terminators and returned edges still cost
/// work), and scans `order` (O(V)) when nm has >= 2 distinct predecessor blocks to preserve block order.
[[nodiscard]] AlVal xa_be_leaf_rw_refs_to(auto ref, auto nm) {
  const auto pr = al_get(ref, "preds");
  const auto pm = al_if(al_has(pr, nm), [&]() { return al_get(pr, nm); }, [&]() { return nullptr; });
  if (al_is_null(pm)) {
    return nullptr;
  } else if (al_len(pm) == int64_t{1}) {
    return xa_be_leaf_rw_refs_to_blks(ref, al_map_keys(pm), nm, nullptr);
  } else {
    return xa_be_leaf_rw_refs_to_in(ref, al_get(ref, "order"), pm, nm, nullptr);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_refs_to_blks(auto ref, auto names, auto nm, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    return xa_be_leaf_rw_refs_to_blks(
      ref,
      al_tail(names),
      nm,
      xa_be_leaf_rw_refs_match(
        al_head(names),
        xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, al_head(names)))),
        nm,
        acc
      )
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_refs_to_in(auto ref, auto names, auto pm, auto nm, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else if (al_has(pm, al_head(names))) {
    return xa_be_leaf_rw_refs_to_in(
      ref,
      al_tail(names),
      pm,
      nm,
      xa_be_leaf_rw_refs_match(
        al_head(names),
        xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, al_head(names)))),
        nm,
        acc
      )
    );
  } else {
    return xa_be_leaf_rw_refs_to_in(ref, al_tail(names), pm, nm, acc);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_refs_match(auto pb, auto rs, auto nm, auto acc) {
  if (al_is_null(rs)) {
    return acc;
  } else if (al_equal(al_nth(int64_t{1}, al_head(rs)), nm)) {
    return xa_be_leaf_rw_refs_match(
      pb,
      al_tail(rs),
      nm,
      al_cons(al_list(pb, al_nth(int64_t{0}, al_head(rs)), al_nth(int64_t{2}, al_head(rs))), acc)
    );
  } else {
    return xa_be_leaf_rw_refs_match(pb, al_tail(rs), nm, acc);
  }
}

/// True when block attrs carry `cold`.
[[nodiscard]] AlVal xa_be_leaf_rw_cold_p(auto b) {
  return xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(b), "cold");
}

/// Terminator opcode string of block b.
[[nodiscard]] AlVal xa_be_leaf_rw_top(auto b) {
  return al_str(xa_air_term_op(xa_be_leaf_rb_term(b)));
}

/// True when the cached interval analysis of ref (possibly older than ref) holds a type for name nm: such a name may
/// carry a stale interval there, so `xa-be-leaf-rw-fresh` never reuses it.
[[nodiscard]] AlVal xa_be_leaf_rw_an_knows_p(auto ref, auto nm) {
  const auto an = al_get(ref, "an");
  return (al_is_map(an) &&
    al_is_map(al_get(an, "cfg")) &&
    al_is_map(al_get(al_get(an, "cfg"), "ty")) &&
    al_has(al_get(al_get(an, "cfg"), "ty"), nm));
}

/// Fresh SSA/block name derived from base that is unused in ref; returns `(name . ref)`.
[[nodiscard]] AlVal xa_be_leaf_rw_fresh(auto ref, auto base) {
  const auto k = al_get(ref, "fresh");
  const auto nm = al_cat(base, "__lf", al_str(k));
  if (al_truthy(xa_be_leaf_rw_blk(ref, nm)) ||
    al_truthy(xa_be_leaf_rw_def(ref, nm)) ||
    (xa_be_leaf_rw_nuses(ref, nm) > int64_t{0}) ||
    al_truthy(xa_be_leaf_rw_an_knows_p(ref, nm))) {
    return xa_be_leaf_rw_fresh(al_put(ref, "fresh", al_fx_add(k, int64_t{1})), base);
  } else {
    return al_cons(nm, al_put(ref, "fresh", al_fx_add(k, int64_t{1})));
  }
}

/// Retarget slot `slot` of the terminator of block pb to block name tgt (keeping its arguments).
[[nodiscard]] AlVal xa_be_leaf_rw_retarget(auto ref, auto pb, auto slot, auto tgt) {
  const auto tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, pb));
  const auto op = al_str(xa_air_term_op(tm));
  const auto ta = xa_air_term_args(tm);
  return xa_be_leaf_rw_set_term(
    ref,
    pb,
    xa_air_mk_term(
      xa_air_term_op(tm),
      [&]() -> AlVal {
        if (al_equal(op, "jump")) {
          return al_list(xa_be_leaf_rw_rename_bref(al_head(ta), tgt));
        } else if (al_equal(op, "br")) {
          return al_list(
            al_head(ta),
            al_if((slot == int64_t{1}), [&]() { return xa_be_leaf_rw_rename_bref(al_nth(int64_t{1}, ta), tgt); }, [&]() { return al_nth(int64_t{1}, ta); }),
            al_if((slot == int64_t{2}), [&]() { return xa_be_leaf_rw_rename_bref(al_nth(int64_t{2}, ta), tgt); }, [&]() { return al_nth(int64_t{2}, ta); })
          );
        } else {
          return al_cons(al_head(ta), xa_be_leaf_rw_retarget_sw(al_tail(ta), int64_t{3}, slot, tgt));
        }
      }(),
      xa_air_term_src(tm),
      xa_air_term_attrs(tm)
    )
  );
}

[[nodiscard]] AlVal xa_be_leaf_rw_rename_bref(auto r, auto tgt) {
  return al_list(al_sym("blk-ref"), tgt, al_nth(int64_t{2}, r));
}

[[nodiscard]] AlVal xa_be_leaf_rw_retarget_sw(auto os, auto k, auto slot, auto tgt) {
  return xa_be_leaf_rw_retarget_sw_acc(os, k, slot, tgt, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_retarget_sw_acc(auto os, auto k, auto slot, auto tgt, auto acc) {
  if (al_is_null(os)) {
    return al_reverse(acc);
  } else if (al_is_pair(al_head(os)) && al_eq(al_head(al_head(os)), al_sym("blk-ref"))) {
    return xa_be_leaf_rw_retarget_sw_acc(
      al_tail(os),
      al_fx_add(k, int64_t{1}),
      slot,
      tgt,
      al_cons(al_if((k == slot), [&]() { return xa_be_leaf_rw_rename_bref(al_head(os), tgt); }, [&]() { return al_head(os); }), acc)
    );
  } else if (al_is_pair(al_head(os)) && al_eq(al_head(al_head(os)), al_sym("sw-arm"))) {
    return xa_be_leaf_rw_retarget_sw_acc(
      al_tail(os),
      al_fx_add(k, int64_t{1}),
      slot,
      tgt,
      al_cons([&]() -> AlVal {
        if (k == slot) {
          return al_list(
            al_sym("sw-arm"),
            al_nth(int64_t{1}, al_head(os)),
            xa_be_leaf_rw_rename_bref(al_nth(int64_t{2}, al_head(os)), tgt)
          );
        } else {
          return al_head(os);
        }
      }(), acc)
    );
  } else {
    return xa_be_leaf_rw_retarget_sw_acc(al_tail(os), k, slot, tgt, al_cons(al_head(os), acc));
  }
}

/// Remove every block not reachable from entry in the current ref structurally (logged as `('prune blk)`).
[[nodiscard]] AlVal xa_be_leaf_rw_prune(auto ref) {
  const auto seen = xa_be_leaf_rw_reach(ref, al_list(al_head(al_get(ref, "order"))), AlMap{});
  const auto dead = xa_be_leaf_rw_unseen(al_get(ref, "order"), seen, nullptr);
  return xa_be_leaf_rw_rm_blks(ref, dead);
}

[[nodiscard]] AlVal xa_be_leaf_rw_reach(auto ref, auto wl, auto seen) {
  if (al_is_null(wl)) {
    return seen;
  } else if (al_has(seen, al_head(wl))) {
    return xa_be_leaf_rw_reach(ref, al_tail(wl), seen);
  } else {
    return xa_be_leaf_rw_reach(
      ref,
      xa_be_leaf_rw_ref_names(
        xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, al_head(wl)))),
        al_tail(wl)
      ),
      al_put(seen, al_head(wl), true)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_ref_names(auto rs, auto acc) {
  if (al_is_null(rs)) {
    return acc;
  } else {
    return xa_be_leaf_rw_ref_names(al_tail(rs), al_cons(al_nth(int64_t{1}, al_head(rs)), acc));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_unseen(auto names, auto seen, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else if (al_has(seen, al_head(names))) {
    return xa_be_leaf_rw_unseen(al_tail(names), seen, acc);
  } else {
    return xa_be_leaf_rw_unseen(al_tail(names), seen, al_cons(al_head(names), acc));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_rm_blks(auto ref, auto dead) {
  if (al_is_null(dead)) {
    return ref;
  } else {
    const auto dm = xa_be_leaf_rw_set_add(AlMap{}, dead);
    return xa_be_leaf_rw_rm_blks_log(
      al_put(xa_be_leaf_rw_del_blks(ref, dead), "order", xa_be_leaf_rw_unseen(al_get(ref, "order"), dm, nullptr)),
      dead
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_del_blks(auto ref, auto dead) {
  if (al_is_null(dead)) {
    return ref;
  } else {
    return xa_be_leaf_rw_del_blks(xa_be_leaf_rw_del_blk(ref, al_head(dead)), al_tail(dead));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_rm_blks_log(auto ref, auto dead) {
  if (al_is_null(dead)) {
    return ref;
  } else {
    return xa_be_leaf_rw_rm_blks_log(
      xa_be_leaf_rw_log(ref, al_list(al_sym("prune"), al_head(dead))),
      al_tail(dead)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_list_rm(auto xs, auto x) {
  return xa_be_leaf_rw_list_rm_acc(xs, x, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_list_rm_acc(auto xs, auto x, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(xs), x)) {
    return xa_rev_prepend(acc, al_tail(xs));
  } else {
    return xa_be_leaf_rw_list_rm_acc(al_tail(xs), x, al_cons(al_head(xs), acc));
  }
}

/// Positive whitelist PRE_OPS (Section 3.5); every other opcode is NON_PRE.
[[nodiscard]] AlVal xa_be_leaf_rw_pre_op_p(auto op) {
  return xa_set_has(
    op,
    " h.refine l.val.bits l.fix.word l.add l.sub l.mul l.and l.or l.xor l.not l.neg l.shl l.shr l.sar l.rotr32 l.bswap l.clz l.ctz l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge l.sext l.zext l.trunc l.select l.i64.to.ptr "
  );
}

/// True when instruction ins is in PRE_OPS: `h.const` only for an in-range `imm-i` (signed 61-bit) or `imm-nil`
/// (NEVER `imm-data`, an out-of-range BigInt, or an uncanonicalized `imm-t`).
[[nodiscard]] AlVal xa_be_leaf_rw_pre_inst_p(auto ins) {
  const auto op = xa_be_leaf_rw_op(ins);
  const auto a = xa_air_inst_args(ins);
  if (al_equal(op, "h.const")) {
    return al_and(
      al_is_pair(a),
      [&]() -> AlVal {
        return al_and(
          al_is_pair(al_head(a)),
          [&]() -> AlVal {
            return al_or(
              al_and(
                al_eq(al_head(al_head(a)), al_sym("imm-i")),
                [&]() -> AlVal {
                  return xa_be_leaf_iv_fix_p(al_nth(int64_t{1}, al_head(a)));
                }
              ),
              [&]() -> AlVal {
                return al_eq(al_head(al_head(a)), al_sym("imm-nil"));
              }
            );
          }
        );
      }
    );
  } else {
    return xa_be_leaf_rw_pre_op_p(op);
  }
}

/// True when ins is a pure immutable module BigInt constant `(h.const (data sym))` with `sym` in `bigs`.
[[nodiscard]] AlVal xa_be_leaf_rw_pre_big_p(auto ref, auto ins) {
  const auto bigs = al_get(ref, "bigs");
  const auto a = xa_air_inst_args(ins);
  return (al_is_map(bigs) &&
    (al_len(bigs) > int64_t{0}) &&
    al_equal(xa_be_leaf_rw_op(ins), "h.const") &&
    al_is_pair(a) &&
    al_is_pair(al_head(a)) &&
    al_eq(al_head(al_head(a)), al_sym("imm-data")) &&
    al_has(bigs, al_str(al_nth(int64_t{1}, al_head(a)))));
}

/// True when ins is a pure immutable `.rodata` LUT constant `(h.const (data sym))` with `sym` in `ro`.
[[nodiscard]] AlVal xa_be_leaf_rw_pre_ro_p(auto ref, auto ins) {
  const auto ro = al_get(ref, "ro");
  return al_and(
    (!al_is_null(ro)),
    [&]() -> AlVal {
      return al_and(
        al_equal(xa_be_leaf_rw_op(ins), "h.const"),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto a = xa_air_inst_args(ins);
            return (al_is_pair(a) &&
              al_is_pair(al_head(a)) &&
              al_eq(al_head(al_head(a)), al_sym("imm-data")) &&
              al_has(ro, al_str(al_nth(int64_t{1}, al_head(a)))));
          }();
        }
      );
    }
  );
}

/// True when ins is a strict-PRE replayable private-stack (`l.alloca`) integer memory op with statically constant
/// offset (`l.alloca`, base+disp `l.load`/`l.store`, or constant-index `l.loadx`/`l.storex`), matching MIR's
/// independent `xa-be-leaf-pre-prov-mem-p` (zero caller memory, zero FP ops/flags, zero dynamic index).
[[nodiscard]] AlVal xa_be_leaf_rw_pre_mem_p(auto ref, auto an, auto bn, auto ins) {
  if (al_eq(an, al_sym("fail"))) {
    return nullptr;
  } else {
    const auto op = xa_be_leaf_rw_op(ins);
    const auto a0 = xa_be_leaf_rw_arg(ins, int64_t{0});
    const auto ity = al_and(
      al_is_pair(a0),
      [&]() -> AlVal {
        return al_and(
          al_eq(al_head(a0), al_sym("imm-type")),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto ty = al_str(al_nth(int64_t{1}, a0));
              return (al_equal(ty, "i8") || al_equal(ty, "i16") || al_equal(ty, "i32") || al_equal(ty, "i64"));
            }();
          }
        );
      }
    );
    if (al_equal(op, "l.alloca")) {
      return al_and(
        al_get(ref, "has-alloca"),
        [&]() -> AlVal {
          return (al_equal(xa_be_leaf_rw_dty(ins), "ptr") &&
            al_is_pair(a0) &&
            al_eq(al_head(a0), al_sym("imm-i")) &&
            al_is_int(al_nth(int64_t{1}, a0)) &&
            (!(al_is_f64(al_nth(int64_t{1}, a0)))) &&
            (al_nth(int64_t{1}, a0) >= int64_t{1}) &&
            (al_nth(int64_t{1}, a0) <= int64_t{2048}));
        }
      );
    } else if (al_equal(op, "l.load") || al_equal(op, "l.store")) {
      return al_and(
        al_get(ref, "has-alloca"),
        [&]() -> AlVal {
          return al_and(ity, [&]() -> AlVal { return xa_be_leaf_ub_alloca_mem_ok_p(ref, an, bn, ins); });
        }
      );
    } else if (al_equal(op, "l.loadx") || al_equal(op, "l.storex")) {
      return al_and(
        al_get(ref, "has-alloca"),
        [&]() -> AlVal {
          return al_and(
            ity,
            [&]() -> AlVal {
              return al_and(
                [&]() -> AlVal {
                  const auto idx = xa_be_leaf_rw_arg(ins, int64_t{2});
                  return (al_is_pair(idx) && al_eq(al_head(idx), al_sym("imm-i")));
                }(),
                [&]() -> AlVal {
                  return xa_be_leaf_ub_alloca_mem_ok_p(ref, an, bn, ins);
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
}

/// True when ins is a read-only integer load (`i8`/`i16`/`i32`/`i64`, never FP, never stores) from `ptr-raw`,
/// bounds-proven `.rodata`, or bounds-proven `l.alloca`: replayable strictly ahead of per-site `R8e` cold-error
/// bailouts (never ahead of strict `R6`/`R8`/`R9g` bailouts).
[[nodiscard]] AlVal xa_be_leaf_rw_ro_load_p(auto ref, auto an, auto bn, auto ins) {
  const auto op = xa_be_leaf_rw_op(ins);
  const auto a0 = xa_be_leaf_rw_arg(ins, int64_t{0});
  return al_and(
    (al_equal(op, "l.load") || al_equal(op, "l.loadx")),
    [&]() -> AlVal {
      return al_and(
        al_is_pair(a0),
        [&]() -> AlVal {
          return al_and(
            al_eq(al_head(a0), al_sym("imm-type")),
            [&]() -> AlVal {
              return al_and(
                [&]() -> AlVal {
                  const auto ty = al_str(al_nth(int64_t{1}, a0));
                  return (al_equal(ty, "i8") || al_equal(ty, "i16") || al_equal(ty, "i32") || al_equal(ty, "i64"));
                }(),
                [&]() -> AlVal {
                  return al_or(
                    xa_be_leaf_ub_ptr_p(ref, xa_be_leaf_rw_arg(ins, int64_t{1})),
                    [&]() -> AlVal {
                      return al_or(
                        al_and(
                          (!(al_eq(an, al_sym("fail")))),
                          [&]() -> AlVal {
                            return al_and(
                              (!(al_is_null(al_get(ref, "ro")))),
                              [&]() -> AlVal {
                                return xa_be_leaf_ub_ro_val_p(ref, an, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1})));
                              }
                            );
                          }
                        ),
                        [&]() -> AlVal {
                          return al_and(
                            (!(al_eq(an, al_sym("fail")))),
                            [&]() -> AlVal {
                              return al_and(
                                al_get(ref, "has-alloca"),
                                [&]() -> AlVal {
                                  return xa_be_leaf_ub_alloca_mem_ok_p(ref, an, bn, ins);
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

/// True when block b contains a NON_PRE instruction under `ref` (divisions are NON_PRE here; read-only module
/// BigInt and `.rodata` LUT constants are side-effect-free in PRE).
[[nodiscard]] AlVal xa_be_leaf_rw_nonpre_blk_ref_p(auto ref, auto b) {
  return xa_be_leaf_rw_any_nonpre_ref_p(ref, xa_be_leaf_rb_insts(b));
}

[[nodiscard]] AlVal xa_be_leaf_rw_any_nonpre_ref_p(auto ref, auto is) {
  if (al_is_null(is)) {
    return nullptr;
  } else if (al_truthy(xa_be_leaf_rw_pre_inst_p(al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_big_p(ref, al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_ro_p(ref, al_head(is)))) {
    return xa_be_leaf_rw_any_nonpre_ref_p(ref, al_tail(is));
  } else {
    return true;
  }
}

/// True when block bn contains a NON_PRE instruction under analysis an: a 64-bit integer division (`l.sdiv`/`l.srem`/
/// `l.udiv`/`l.urem`) is replayable in PRE ONLY when it already has a re-derived W1/W2 nonzero divisor witness
/// (every idiv is either guarded or has a proven non-INT64_MIN dividend, and the MIR re-verifies every division `#DE`-free);
/// proven private `l.alloca` and immutable `.rodata` LUT accesses are also replayable in PRE.
[[nodiscard]] AlVal xa_be_leaf_rw_nonpre_blk_at_p(auto ref, auto an, auto bn, auto b) {
  return xa_be_leaf_rw_any_nonpre_at_p(ref, an, bn, xa_be_leaf_rb_insts(b));
}

[[nodiscard]] AlVal xa_be_leaf_rw_any_nonpre_at_p(auto ref, auto an, auto bn, auto is) {
  if (al_is_null(is)) {
    return nullptr;
  } else if (al_truthy(xa_be_leaf_rw_pre_inst_p(al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_big_p(ref, al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_ro_p(ref, al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_mem_p(ref, an, bn, al_head(is)))) {
    return xa_be_leaf_rw_any_nonpre_at_p(ref, an, bn, al_tail(is));
  } else if ((!(al_eq(an, al_sym("fail")))) &&
    (!(al_is_null(xa_be_leaf_rw_div_wit(ref, an, bn, al_head(is)))))) {
    return xa_be_leaf_rw_any_nonpre_at_p(ref, an, bn, al_tail(is));
  } else {
    return true;
  }
}

/// Indexed variant of `nonpre-blk-at-p` (`wr-p = t` also permits read-only integer foreign loads for `R8e`).
[[nodiscard]] AlVal xa_be_leaf_rw_any_nonpre_wm_p(auto ref, auto an, auto wm, auto wr_p, auto bn, auto is) {
  if (al_is_null(is)) {
    return nullptr;
  } else if (al_truthy(xa_be_leaf_rw_pre_inst_p(al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_big_p(ref, al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_ro_p(ref, al_head(is))) ||
    al_truthy(xa_be_leaf_rw_pre_mem_p(ref, an, bn, al_head(is))) ||
    (al_truthy(wr_p) && al_truthy(xa_be_leaf_rw_ro_load_p(ref, an, bn, al_head(is))))) {
    return xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, wr_p, bn, al_tail(is));
  } else if ((!(al_eq(an, al_sym("fail")))) &&
    (!(al_is_null(xa_be_leaf_rw_div_wit_wm(ref, an, wm, bn, al_head(is)))))) {
    return xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, wr_p, bn, al_tail(is));
  } else {
    return true;
  }
}

/// True when any instruction of ref is a 64-bit integer division (`l.sdiv`/`l.srem`/`l.udiv`/`l.urem`).
[[nodiscard]] AlVal xa_be_leaf_rw_has_div_p(auto ref) {
  return xa_be_leaf_rw_has_div_ns(ref, al_get(ref, "order"));
}

[[nodiscard]] AlVal xa_be_leaf_rw_has_div_ns(auto ref, auto ns) {
  if (al_is_null(ns)) {
    return nullptr;
  } else if (al_truthy(xa_be_leaf_rw_has_div_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref, al_head(ns)))))) {
    return true;
  } else {
    return xa_be_leaf_rw_has_div_ns(ref, al_tail(ns));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_has_div_is(auto is) {
  if (al_is_null(is)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto o = xa_be_leaf_rw_op(al_head(is));
    return (al_equal(o, "l.sdiv") ||
      al_equal(o, "l.srem") ||
      al_equal(o, "l.udiv") ||
      al_equal(o, "l.urem"));
  }())) {
    return true;
  } else {
    return xa_be_leaf_rw_has_div_is(al_tail(is));
  }
}

/// Incremental use-count map `ssa-name -> count` across all instructions and terminators of ref (O(1) lookup).
[[nodiscard]] AlVal xa_be_leaf_rw_use_counts(auto ref) {
  return al_get(ref, "uc");
}

/// Incremental incoming CFG reference count map `blk-name -> count` across all terminators of ref (O(1) lookup).
[[nodiscard]] AlVal xa_be_leaf_rw_pred_counts(auto ref) {
  return al_get(ref, "pc");
}

/// Conservative cached `touched-effect` map `(ref1 . tm)` (`wr-p = nil`: strict Theorem-2 PRE; `wr-p = t`: read-only
/// `wr-touched` for `R8e` terminal cold-error outlining, permitting read-only integer foreign loads).
[[nodiscard]] AlVal xa_be_leaf_rw_touched_core(auto ref, auto wr_p) {
  if ((!al_truthy(wr_p)) && (!(al_is_null(al_get(ref, "tch"))))) {
    return al_cons(ref, al_get(ref, "tch"));
  } else {
    const auto div_p = xa_be_leaf_rw_has_div_p(ref);
    const auto need_an = al_or(
      div_p,
      [&]() -> AlVal {
        return al_or(
          al_get(ref, "has-alloca"),
          [&]() -> AlVal {
            return (!(al_is_null(al_get(ref, "ro"))));
          }
        );
      }
    );
    const auto ra = al_if(al_truthy(need_an), [&]() { return xa_be_leaf_rw_an(ref); }, [&]() { return al_cons(ref, nullptr); });
    const auto ref1 = al_head(ra);
    const auto an = al_tail(ra);
    const auto wm = al_if((al_truthy(div_p) && (!(al_eq(an, al_sym("fail"))))), [&]() { return xa_be_leaf_rw_w2_index(ref1, an); }, [&]() { return nullptr; });
    const auto seed = xa_be_leaf_rw_touched_seed(ref1, an, wm, wr_p, al_get(ref1, "order"), AlMap{}, nullptr);
    const auto tm = xa_be_leaf_rw_touched_bfs(ref1, al_tail(seed), al_head(seed));
    return al_cons(al_if(al_truthy(wr_p), [&]() { return ref1; }, [&]() { return al_put(al_put(ref1, "tch", tm), "tch-stale", nullptr); }), tm);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_touched_res(auto ref) {
  return xa_be_leaf_rw_touched_core(ref, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_touched(auto ref) {
  return al_tail(xa_be_leaf_rw_touched_core(ref, nullptr));
}

[[nodiscard]] AlVal xa_be_leaf_rw_touched_seed(auto ref, auto an, auto wm, auto wr_p, auto ns, auto tm, auto wl) {
  if (al_is_null(ns)) {
    return al_cons(tm, wl);
  } else {
    const auto bn = al_head(ns);
    const auto b = xa_be_leaf_rw_blk(ref, bn);
    const auto np = [&]() -> AlVal {
      if (al_truthy(wr_p)) {
        return xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, true, bn, xa_be_leaf_rb_insts(b));
      } else if (al_is_null(an)) {
        return xa_be_leaf_rw_nonpre_blk_ref_p(ref, b);
      } else {
        return xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, nullptr, bn, xa_be_leaf_rb_insts(b));
      }
    }();
    if (al_truthy(np)) {
      const auto st = xa_be_leaf_rw_push_succs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), tm, wl);
      return xa_be_leaf_rw_touched_seed(ref, an, wm, wr_p, al_tail(ns), al_head(st), al_tail(st));
    } else {
      return xa_be_leaf_rw_touched_seed(ref, an, wm, wr_p, al_tail(ns), tm, wl);
    }
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_touched_bfs(auto ref, auto wl, auto tm) {
  if (al_is_null(wl)) {
    return tm;
  } else {
    const auto b = xa_be_leaf_rw_blk(ref, al_head(wl));
    const auto st = [&]() -> AlVal {
      if (al_truthy(b)) {
        return xa_be_leaf_rw_push_succs(
          xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)),
          tm,
          al_tail(wl)
        );
      } else {
        return al_cons(tm, al_tail(wl));
      }
    }();
    return xa_be_leaf_rw_touched_bfs(ref, al_tail(st), al_head(st));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_push_succs(auto rs, auto tm, auto wl) {
  if (al_is_null(rs)) {
    return al_cons(tm, wl);
  } else {
    const auto t0 = al_nth(int64_t{1}, al_head(rs));
    if (al_has(tm, t0)) {
      return xa_be_leaf_rw_push_succs(al_tail(rs), tm, wl);
    } else {
      return xa_be_leaf_rw_push_succs(al_tail(rs), al_put(tm, t0, true), al_cons(t0, wl));
    }
  }
}

/// True when a `(trap "leaf_bail")` terminator tm is in its canonical form (kind operand only, no extra operands).
[[nodiscard]] AlVal xa_be_leaf_rw_bail_term_p(auto tm) {
  return (al_equal(al_str(xa_air_term_op(tm)), "trap") &&
    al_equal(xa_air_v_trap_kind_norm(al_head(xa_air_term_args(tm))), "leaf_bail") &&
    al_is_null(al_tail(xa_air_term_args(tm))));
}

/// The canonical bailout terminator.
[[nodiscard]] AlVal xa_be_leaf_rw_bail_term() {
  return xa_air_mk_term(
    "trap",
    al_list(al_list(al_sym("imm-str"), "leaf_bail")),
    nullptr,
    nullptr
  );
}

/// Rename every destination and block parameter of block b with suffix sfx, returning the renamed block.
[[nodiscard]] AlVal xa_be_leaf_rw_rename_blk(auto b, auto sfx) {
  const auto names = xa_append_fast(
    xa_be_x64_leaf_names(xa_be_leaf_rb_params(b), nullptr),
    xa_be_leaf_rw_blk_dsts(xa_be_leaf_rb_insts(b), nullptr)
  );
  const auto b1 = xa_be_leaf_rb_mk(
    al_cat(xa_be_leaf_rb_name(b), sfx),
    xa_be_leaf_rw_rename_ps(xa_be_leaf_rb_params(b), sfx),
    xa_be_leaf_rw_rename_is(xa_be_leaf_rb_insts(b), sfx),
    xa_be_leaf_rb_term(b),
    xa_be_leaf_rb_attrs(b)
  );
  return xa_be_leaf_rw_rename_uses(b1, names, sfx);
}

[[nodiscard]] AlVal xa_be_leaf_rw_blk_dsts(auto is, auto acc) {
  if (al_is_null(is)) {
    return al_reverse(acc);
  } else {
    return xa_be_leaf_rw_blk_dsts(
      al_tail(is),
      xa_rev_prepend(xa_be_x64_leaf_names(xa_air_inst_dsts(al_head(is)), nullptr), acc)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_rename_ps(auto ps, auto sfx) {
  return xa_be_leaf_rw_rename_ps_acc(ps, sfx, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_rename_ps_acc(auto ps, auto sfx, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    return xa_be_leaf_rw_rename_ps_acc(
      al_tail(ps),
      sfx,
      al_cons(al_cons(al_cat(al_head(al_head(ps)), sfx), al_tail(al_head(ps))), acc)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_rename_is(auto is, auto sfx) {
  return xa_be_leaf_rw_rename_is_acc(is, sfx, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_rename_is_acc(auto is, auto sfx, auto acc) {
  if (al_is_null(is)) {
    return al_reverse(acc);
  } else {
    return xa_be_leaf_rw_rename_is_acc(
      al_tail(is),
      sfx,
      al_cons(xa_air_mk_inst(
        xa_be_leaf_rw_rename_ps(xa_air_inst_dsts(al_head(is)), sfx),
        xa_air_inst_op(al_head(is)),
        xa_air_inst_args(al_head(is)),
        xa_air_inst_facts(al_head(is)),
        xa_air_inst_src(al_head(is)),
        xa_air_inst_attrs(al_head(is))
      ), acc)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_rename_uses(auto b, auto names, auto sfx) {
  if (al_is_null(names)) {
    return b;
  } else {
    const auto o = al_list(al_sym("var"), al_cat(al_head(names), sfx));
    return xa_be_leaf_rw_rename_uses(
      xa_be_leaf_rb_mk(
        xa_be_leaf_rb_name(b),
        xa_be_leaf_rb_params(b),
        xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(b), al_head(names), o, nullptr),
        xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(b), al_head(names), o),
        xa_be_leaf_rb_attrs(b)
      ),
      al_tail(names),
      sfx
    );
  }
}

/// True when SSA name nm is never read outside block bn (O(1) via incremental `useb` index: dead when absent from
/// `useb`, or strictly local when `useb[nm]` has exactly one entry, `bn`).
[[nodiscard]] AlVal xa_be_leaf_rw_local_name_p(auto ub, auto bn, auto nm) {
  const auto bm = al_if(al_has(ub, nm), [&]() { return al_get(ub, nm); }, [&]() { return nullptr; });
  return (al_is_null(bm) || ((al_len(bm) == int64_t{1}) && al_has(bm, bn)));
}

[[nodiscard]] AlVal xa_be_leaf_rw_local_names_p(auto ref, auto bn, auto names) {
  return xa_be_leaf_rw_local_names_ub(al_get(ref, "useb"), bn, names);
}

[[nodiscard]] AlVal xa_be_leaf_rw_local_names_ub(auto ub, auto bn, auto names) {
  if (al_is_null(names)) {
    return true;
  } else if (al_truthy(xa_be_leaf_rw_local_name_p(ub, bn, al_head(names)))) {
    return xa_be_leaf_rw_local_names_ub(ub, bn, al_tail(names));
  } else {
    return nullptr;
  }
}

/// True when no value defined in block b (parameter or destination) is read outside b (O(D) via O(1) `useb` lookups,
/// zero intermediate list allocation, and early exit on the first escaping def).
[[nodiscard]] AlVal xa_be_leaf_rw_local_defs_p(auto ref, auto b) {
  const auto ub = al_get(ref, "useb");
  const auto bn = xa_be_leaf_rb_name(b);
  return al_and(
    xa_be_leaf_rw_local_ps_p(ub, bn, xa_be_leaf_rb_params(b)),
    [&]() -> AlVal {
      return xa_be_leaf_rw_local_is_p(ub, bn, xa_be_leaf_rb_insts(b));
    }
  );
}

[[nodiscard]] AlVal xa_be_leaf_rw_local_ps_p(auto ub, auto bn, auto ps) {
  if (al_is_null(ps)) {
    return true;
  } else if (al_truthy(xa_be_leaf_rw_local_name_p(ub, bn, xa_air_v_param_name(al_head(ps))))) {
    return xa_be_leaf_rw_local_ps_p(ub, bn, al_tail(ps));
  } else {
    return nullptr;
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_local_ds_p(auto ub, auto bn, auto ds) {
  if (al_is_null(ds)) {
    return true;
  } else if (al_truthy(xa_be_leaf_rw_local_name_p(ub, bn, xa_air_v_dst_name(al_head(ds))))) {
    return xa_be_leaf_rw_local_ds_p(ub, bn, al_tail(ds));
  } else {
    return nullptr;
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_local_is_p(auto ub, auto bn, auto is) {
  if (al_is_null(is)) {
    return true;
  } else if (al_truthy(xa_be_leaf_rw_local_ds_p(ub, bn, xa_air_inst_dsts(al_head(is))))) {
    return xa_be_leaf_rw_local_is_p(ub, bn, al_tail(is));
  } else {
    return nullptr;
  }
}

/// (R0) Split a shared `("cold")` block bn with multiple incoming references into one private copy per reference,
/// each repeating the original body exactly (SSA names suffixed `__e<k>`), placed at bn's position.
[[nodiscard]] AlVal xa_be_leaf_rw_r0(auto ref, auto bn) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  const auto rs = al_if(al_truthy(b), [&]() { return xa_be_leaf_rw_refs_to(ref, bn); }, [&]() { return nullptr; });
  if (al_is_null(b) ||
    (!al_truthy(xa_be_leaf_rw_cold_p(b))) ||
    (xa_list_len(rs) < int64_t{2}) ||
    al_equal(bn, al_head(al_get(ref, "order"))) ||
    (!(al_truthy(xa_be_leaf_rw_local_defs_p(ref, b))))) {
    return al_sym("fail");
  } else {
    return xa_be_leaf_rw_r0_copies(ref, b, rs, int64_t{0}, nullptr);
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r0_copies(auto ref, auto b, auto rs, auto k, auto names) {
  if (al_is_null(rs)) {
    const auto ord = xa_be_leaf_rw_splice(al_get(ref, "order"), xa_be_leaf_rb_name(b), al_reverse(names));
    return xa_be_leaf_rw_dirty(
      xa_be_leaf_rw_log(
        al_put(xa_be_leaf_rw_del_blk(ref, xa_be_leaf_rb_name(b)), "order", ord),
        al_list(al_sym("r0"), xa_be_leaf_rb_name(b), al_reverse(names))
      )
    );
  } else {
    const auto sfx = al_cat("__e", al_str(k));
    const auto c = xa_be_leaf_rw_rename_blk(b, sfx);
    if (al_truthy(xa_be_leaf_rw_blk(ref, xa_be_leaf_rb_name(c)))) {
      return al_sym("fail");
    } else {
      return xa_be_leaf_rw_r0_copies(
        xa_be_leaf_rw_retarget(
          xa_be_leaf_rw_put_blk(ref, c),
          al_nth(int64_t{0}, al_head(rs)),
          al_nth(int64_t{1}, al_head(rs)),
          xa_be_leaf_rb_name(c)
        ),
        b,
        al_tail(rs),
        al_fx_add(k, int64_t{1}),
        al_cons(xa_be_leaf_rb_name(c), names)
      );
    }
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_splice(auto order, auto bn, auto names) {
  return xa_be_leaf_rw_splice_acc(order, bn, names, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_splice_acc(auto order, auto bn, auto names, auto acc) {
  if (al_is_null(order)) {
    return al_reverse(acc);
  } else if (al_equal(al_head(order), bn)) {
    return xa_rev_prepend(acc, xa_append_fast(names, al_tail(order)));
  } else {
    return xa_be_leaf_rw_splice_acc(al_tail(order), bn, names, al_cons(al_head(order), acc));
  }
}

/// (R1) Fold the `br` of block bn to a `jump` on a b1 proved constant in the post-fixpoint of the CURRENT ref (or by a
/// dominating loop-versioning non-overflow sum bound for `p + i > 0`), then prune unreachable blocks via a CFG walk.
/// Keeps cached `an` valid within the current round (dead edges pruned) and clears cached `tch` so subsequent R8 sees
/// newly-untouched blocks immediately.
[[nodiscard]] AlVal xa_be_leaf_rw_r1(auto ref, auto bn) {
  const auto ra = xa_be_leaf_rw_an(ref);
  const auto ref1 = al_head(ra);
  const auto an = al_tail(ra);
  const auto b = xa_be_leaf_rw_blk(ref1, bn);
  const auto bi = al_if((al_eq(an, al_sym("fail")) || al_is_null(b)), [&]() { return nullptr; }, [&]() { return xa_be_leaf_iv_bidx(an, bn); });
  const auto d0 = al_if((al_truthy(bi) && al_equal(xa_be_leaf_rw_top(b), "br")), [&]() { return xa_be_leaf_iv_decision(an, bi); }, [&]() { return nullptr; });
  const auto d = [&]() -> AlVal {
    if (al_is_null(d0) &&
      al_truthy(bi) &&
      al_equal(xa_be_leaf_rw_top(b), "br") &&
      al_truthy(xa_be_leaf_rw_r1_dom_sum_p(ref1, an, bi, bn, b))) {
      return al_sym("true");
    } else {
      return d0;
    }
  }();
  if (al_is_null(d)) {
    return al_sym("fail");
  } else {
    const auto ta = xa_air_term_args(xa_be_leaf_rb_term(b));
    const auto keep = al_if(al_eq(d, al_sym("true")), [&]() { return al_nth(int64_t{1}, ta); }, [&]() { return al_nth(int64_t{2}, ta); });
    const auto tm = xa_air_mk_term(
      "jump",
      al_list(keep),
      xa_air_term_src(xa_be_leaf_rb_term(b)),
      xa_air_term_attrs(xa_be_leaf_rb_term(b))
    );
    return xa_be_leaf_iv_puts(
      xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_set_term(ref1, bn, tm), al_list(al_sym("r1"), bn, d))),
      al_list("tch", nullptr, "tch-stale", nullptr)
    );
  }
}

/// (R1b) Constant-BigInt comparison collapse at block hn: checks structural `H -> (F, C)` + `bigs` match FIRST
/// before computing/reading the post-fixpoint `an` to prove `Z(x) == true`.
[[nodiscard]] AlVal xa_be_leaf_rw_r1b(auto ref, auto hn) {
  const auto bigs = al_get(ref, "bigs");
  const auto m = al_if((al_is_map(bigs) && (al_len(bigs) > int64_t{0})), [&]() { return xa_be_leaf_rw_r1b_match(ref, bigs, hn); }, [&]() { return nullptr; });
  if (al_is_null(m)) {
    return al_sym("fail");
  } else {
    const auto ra = xa_be_leaf_rw_an(ref);
    const auto ref1 = al_head(ra);
    const auto an = al_tail(ra);
    const auto xn = al_nth(int64_t{3}, m);
    if (al_eq(an, al_sym("fail")) ||
      (!(al_truthy(xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, hn, al_list(al_sym("var"), xn))))))) {
      return al_sym("fail");
    } else {
      const auto keep = al_nth(int64_t{0}, m);
      const auto sw = al_nth(int64_t{1}, m);
      const auto sym = al_nth(int64_t{2}, m);
      const auto r1 = xa_be_leaf_rw_set_term(
        ref1,
        hn,
        xa_air_mk_term("jump", al_list(keep), nullptr, nullptr)
      );
      const auto r2 = xa_be_leaf_rw_prune(r1);
      const auto r3 = xa_be_leaf_rw_sweep(r2, sw);
      return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, al_list(al_sym("r1b"), hn, sym)));
    }
  }
}

/// True when every instruction in list is is pure.
[[nodiscard]] AlVal xa_be_leaf_rw_all_pure_p(auto is) {
  if (al_is_null(is)) {
    return true;
  } else if (al_truthy(xa_be_leaf_rw_pure_p(al_head(is)))) {
    return xa_be_leaf_rw_all_pure_p(al_tail(is));
  } else {
    return nullptr;
  }
}

/// Exact boolean result of comparing any 61-bit fixnum `x in [-2^60, 2^60 - 1]` against exact BigInt B outside that range.
[[nodiscard]] AlVal xa_be_leaf_rw_big_cmp_eval(auto rtsym, auto bval, auto swapped) {
  const auto bpos = (bval > int64_t{1152921504606846975LL});
  if (al_equal(rtsym, "rt_b_num_eq")) {
    return nullptr;
  } else if (al_equal(rtsym, "rt_b_lt") || al_equal(rtsym, "rt_b_le")) {
    if (al_truthy(swapped)) {
      return (!al_truthy(bpos));
    } else {
      return bpos;
    }
  } else if (al_equal(rtsym, "rt_b_gt") || al_equal(rtsym, "rt_b_ge")) {
    if (al_truthy(swapped)) {
      return bpos;
    } else {
      return (!al_truthy(bpos));
    }
  } else {
    return nullptr;
  }
}

/// Structural match of the R1b constant-BigInt comparison diamond headed by hn: `(keep-bref sweep-names sym xname)` or nil.
[[nodiscard]] AlVal xa_be_leaf_rw_r1b_match(auto ref, auto bigs, auto hn) {
  const auto hb = xa_be_leaf_rw_blk(ref, hn);
  const auto ta = al_if((al_truthy(hb) && al_equal(xa_be_leaf_rw_top(hb), "br")), [&]() { return xa_air_term_args(xa_be_leaf_rb_term(hb)); }, [&]() { return nullptr; });
  const auto c = al_if(al_truthy(ta), [&]() { return xa_be_leaf_rw_vname(al_head(ta)); }, [&]() { return nullptr; });
  const auto fn = al_if(al_truthy(ta), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, ta)); }, [&]() { return nullptr; });
  const auto cn = al_if(al_truthy(ta), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{2}, ta)); }, [&]() { return nullptr; });
  const auto fb = al_if(al_truthy(fn), [&]() { return xa_be_leaf_rw_blk(ref, fn); }, [&]() { return nullptr; });
  const auto cb = al_if(al_truthy(cn), [&]() { return xa_be_leaf_rw_blk(ref, cn); }, [&]() { return nullptr; });
  if (!(al_truthy(c) &&
    al_truthy(fb) &&
    al_truthy(cb) &&
    (!(al_equal(fn, cn))) &&
    al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
    al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta))) &&
    al_truthy(xa_be_leaf_rw_cold_p(cb)) &&
    (xa_list_len(xa_be_leaf_rb_insts(cb)) == int64_t{3}) &&
    al_truthy(xa_be_leaf_rw_single_entry_p(ref, fn, hn, int64_t{1})) &&
    al_truthy(xa_be_leaf_rw_single_entry_p(ref, cn, hn, int64_t{2})) &&
    al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(fb))) &&
    al_truthy(xa_be_leaf_rw_local_defs_p(ref, fb)) &&
    al_truthy(xa_be_leaf_rw_local_defs_p(ref, cb)))) {
    return nullptr;
  } else {
    const auto cis = xa_be_leaf_rb_insts(cb);
    const auto ctm = xa_be_leaf_rb_term(cb);
    const auto cta = al_if(al_equal(xa_be_leaf_rw_top(cb), "br"), [&]() { return xa_air_term_args(ctm); }, [&]() { return nullptr; });
    const auto i0 = al_if(al_truthy(cta), [&]() { return al_nth(int64_t{0}, cis); }, [&]() { return nullptr; });
    const auto i1 = al_if(al_truthy(i0), [&]() { return al_nth(int64_t{1}, cis); }, [&]() { return nullptr; });
    const auto i2 = al_if(al_truthy(i0), [&]() { return al_nth(int64_t{2}, cis); }, [&]() { return nullptr; });
    const auto rts = al_if(al_truthy(i0), [&]() { return xa_be_leaf_rw_rt_sym(i0); }, [&]() { return ""; });
    const auto c_ok = al_and(
      i0,
      [&]() -> AlVal {
        return al_and(
          (al_equal(rts, "rt_b_lt") ||
            al_equal(rts, "rt_b_le") ||
            al_equal(rts, "rt_b_gt") ||
            al_equal(rts, "rt_b_ge") ||
            al_equal(rts, "rt_b_num_eq")),
          [&]() -> AlVal {
            return al_and(
              (xa_list_len(xa_air_inst_args(i0)) == int64_t{3}),
              [&]() -> AlVal {
                return al_and(
                  al_equal(xa_be_leaf_rw_op(i1), "l.val.bits"),
                  [&]() -> AlVal {
                    return al_and(
                      xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i1, int64_t{0}), xa_be_leaf_rw_d0(i0)),
                      [&]() -> AlVal {
                        return al_and(
                          al_equal(xa_be_leaf_rw_op(i2), "l.ne"),
                          [&]() -> AlVal {
                            return al_and(
                              al_or(
                                al_and(
                                  xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, int64_t{0}), xa_be_leaf_rw_d0(i1)),
                                  [&]() -> AlVal {
                                    return xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, int64_t{1}), int64_t{7});
                                  }
                                ),
                                [&]() -> AlVal {
                                  return al_and(
                                    xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, int64_t{1}), xa_be_leaf_rw_d0(i1)),
                                    [&]() -> AlVal {
                                      return xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, int64_t{0}), int64_t{7});
                                    }
                                  );
                                }
                              ),
                              [&]() -> AlVal {
                                return xa_be_leaf_rw_var_p(al_head(cta), xa_be_leaf_rw_d0(i2));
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
    const auto a1 = al_if(al_truthy(c_ok), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, int64_t{1})); }, [&]() { return nullptr; });
    const auto a2 = al_if(al_truthy(c_ok), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, int64_t{2})); }, [&]() { return nullptr; });
    const auto k1 = al_if(al_truthy(a1), [&]() { return xa_be_leaf_rw_r1b_big_sym(ref, bigs, a1); }, [&]() { return nullptr; });
    const auto k2 = al_if(al_truthy(a2), [&]() { return xa_be_leaf_rw_r1b_big_sym(ref, bigs, a2); }, [&]() { return nullptr; });
    const auto sw = al_and(k1, [&]() -> AlVal { return al_is_null(k2); });
    const auto kn = [&]() -> AlVal {
      if (al_truthy(k2) && al_is_null(k1)) {
        return a2;
      } else if (al_truthy(sw)) {
        return a1;
      } else {
        return nullptr;
      }
    }();
    const auto sym = [&]() -> AlVal {
      if (al_truthy(k2) && al_is_null(k1)) {
        return k2;
      } else if (al_truthy(sw)) {
        return k1;
      } else {
        return nullptr;
      }
    }();
    const auto xn = [&]() -> AlVal {
      if (al_truthy(k2) && al_is_null(k1)) {
        return a1;
      } else if (al_truthy(sw)) {
        return a2;
      } else {
        return nullptr;
      }
    }();
    const auto swp = al_if((al_truthy(kn) && al_truthy(xn) && al_equal(xa_be_leaf_rw_ty(ref, xn), "val")), [&]() { return xa_be_leaf_rw_r1b_tag_chain(ref, c, kn); }, [&]() { return nullptr; });
    if (al_is_null(swp)) {
      return nullptr;
    } else {
      return al_list(
        al_if(al_truthy(xa_be_leaf_rw_big_cmp_eval(rts, al_get(bigs, sym), sw)), [&]() { return al_nth(int64_t{1}, cta); }, [&]() { return al_nth(int64_t{2}, cta); }),
        xa_append_fast(swp, al_list(kn)),
        sym,
        xn
      );
    }
  }
}

/// Immutable module BigInt symbol of `(h.const (data sym))` value vn when `bigs[sym]` is outside 61-bit fixnum range.
[[nodiscard]] AlVal xa_be_leaf_rw_r1b_big_sym(auto ref, auto bigs, auto vn) {
  const auto hi = xa_be_leaf_rw_dop(ref, vn, "h.const");
  const auto a0 = al_if((al_truthy(hi) && al_equal(xa_be_leaf_rw_dty(hi), "val")), [&]() { return xa_be_leaf_rw_arg(hi, int64_t{0}); }, [&]() { return nullptr; });
  const auto sym = al_if((al_is_pair(a0) && al_eq(al_head(a0), al_sym("imm-data"))), [&]() { return al_str(al_nth(int64_t{1}, a0)); }, [&]() { return nullptr; });
  const auto bv = al_if((al_truthy(sym) && al_has(bigs, sym)), [&]() { return al_get(bigs, sym); }, [&]() { return nullptr; });
  if (al_is_int(bv) && (!al_is_f64(bv)) && (!al_truthy(xa_be_leaf_iv_fix_p(bv)))) {
    return sym;
  } else {
    return nullptr;
  }
}

/// Verify `c = (l.eq (l.and (l.or _ wk | wk) 7) 0)` where `wk = (l.val.bits kn)`: returns dead chain names or nil.
[[nodiscard]] AlVal xa_be_leaf_rw_r1b_tag_chain(auto ref, auto c, auto kn) {
  const auto ci = xa_be_leaf_rw_dop(ref, c, "l.eq");
  const auto tv = [&]() -> AlVal {
    if (al_is_null(ci)) {
      return nullptr;
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, int64_t{1}), int64_t{0}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{0}));
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, int64_t{0}), int64_t{0}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{1}));
    } else {
      return nullptr;
    }
  }();
  const auto ti = xa_be_leaf_rw_dop(ref, tv, "l.and");
  const auto mv = [&]() -> AlVal {
    if (al_is_null(ti)) {
      return nullptr;
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, int64_t{1}), int64_t{7}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, int64_t{0}));
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, int64_t{0}), int64_t{7}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, int64_t{1}));
    } else {
      return nullptr;
    }
  }();
  const auto oi = xa_be_leaf_rw_dop(ref, mv, "l.or");
  const auto wk = [&]() -> AlVal {
    if (al_truthy(mv) && al_truthy(xa_be_leaf_rw_word_of_p(ref, mv, kn))) {
      return mv;
    } else if (al_truthy(oi) &&
      al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{0})), kn))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{0}));
    } else if (al_truthy(oi) &&
      al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{1})), kn))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{1}));
    } else {
      return nullptr;
    }
  }();
  if (al_truthy(wk)) {
    return al_list(c, tv, mv, wk);
  } else {
    return nullptr;
  }
}

/// (R1bt) Constant-BigInt tag-6 non-fixnum branch fold at block hn: any `(br c T F)` where `c` is
/// `(l.eq (l.and (l.or _ wk | wk) 7) 0)` and `wk = (l.val.bits kn)` for an immutable out-of-fixnum module BigInt
/// constant `kn` (`bigs[sym]`) is unconditionally false (tag 6 sets bits 1..2), so `hn` folds to `(jump F)`.
[[nodiscard]] AlVal xa_be_leaf_rw_r1bt(auto ref, auto hn) {
  const auto bigs = al_get(ref, "bigs");
  const auto hb = al_if((al_is_map(bigs) && (al_len(bigs) > int64_t{0})), [&]() { return xa_be_leaf_rw_blk(ref, hn); }, [&]() { return nullptr; });
  const auto ta = al_if((al_truthy(hb) && al_equal(xa_be_leaf_rw_top(hb), "br")), [&]() { return xa_air_term_args(xa_be_leaf_rb_term(hb)); }, [&]() { return nullptr; });
  const auto c = al_if(al_truthy(ta), [&]() { return xa_be_leaf_rw_vname(al_head(ta)); }, [&]() { return nullptr; });
  const auto m = al_if(al_truthy(c), [&]() { return xa_be_leaf_rw_r1bt_match(ref, bigs, c); }, [&]() { return nullptr; });
  if (al_is_null(m)) {
    return al_sym("fail");
  } else {
    const auto r1 = xa_be_leaf_rw_set_term(
      ref,
      hn,
      xa_air_mk_term("jump", al_list(al_nth(int64_t{2}, ta)), nullptr, nullptr)
    );
    const auto r2 = xa_be_leaf_rw_prune(r1);
    const auto r3 = xa_be_leaf_rw_sweep(r2, al_tail(m));
    return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, al_list(al_sym("r1bt"), hn, al_head(m))));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r1bt_match(auto ref, auto bigs, auto c) {
  const auto ci = xa_be_leaf_rw_dop(ref, c, "l.eq");
  const auto tv = [&]() -> AlVal {
    if (al_is_null(ci)) {
      return nullptr;
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, int64_t{1}), int64_t{0}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{0}));
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, int64_t{0}), int64_t{0}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{1}));
    } else {
      return nullptr;
    }
  }();
  const auto ti = xa_be_leaf_rw_dop(ref, tv, "l.and");
  const auto mv = [&]() -> AlVal {
    if (al_is_null(ti)) {
      return nullptr;
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, int64_t{1}), int64_t{7}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, int64_t{0}));
    } else if (al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, int64_t{0}), int64_t{7}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, int64_t{1}));
    } else {
      return nullptr;
    }
  }();
  const auto oi = xa_be_leaf_rw_dop(ref, mv, "l.or");
  const auto hit = [&]() -> AlVal {
    if (al_is_null(mv)) {
      return nullptr;
    } else if (al_truthy(xa_be_leaf_rw_r1bt_word(ref, bigs, mv))) {
      return al_cons(mv, xa_be_leaf_rw_r1bt_word(ref, bigs, mv));
    } else if (al_truthy(oi) &&
      al_truthy(xa_be_leaf_rw_r1bt_word(
        ref,
        bigs,
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{0}))
      ))) {
      return al_cons(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{0})), xa_be_leaf_rw_r1bt_word(
        ref,
        bigs,
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{0}))
      ));
    } else if (al_truthy(oi) &&
      al_truthy(xa_be_leaf_rw_r1bt_word(
        ref,
        bigs,
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{1}))
      ))) {
      return al_cons(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{1})), xa_be_leaf_rw_r1bt_word(
        ref,
        bigs,
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, int64_t{1}))
      ));
    } else {
      return nullptr;
    }
  }();
  if (al_truthy(hit)) {
    return al_cons(al_tail(al_tail(hit)), al_list(c, tv, mv, al_head(hit), al_head(al_tail(hit))));
  } else {
    return nullptr;
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r1bt_word(auto ref, auto bigs, auto w) {
  const auto wi = xa_be_leaf_rw_dop(ref, w, "l.val.bits");
  const auto kn = al_if(al_truthy(wi), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(wi, int64_t{0})); }, [&]() { return nullptr; });
  const auto sym = al_if(al_truthy(kn), [&]() { return xa_be_leaf_rw_r1b_big_sym(ref, bigs, kn); }, [&]() { return nullptr; });
  if (al_truthy(sym)) {
    return al_cons(kn, sym);
  } else {
    return nullptr;
  }
}

/// (R2) Invariant I1 sandbox fold at the `br` of block bn: ONLY `(l.tc.load i64 sandbox) == 2 -> false` and
/// `!= 2 -> true` (never `== 0`, `== 3`, or a bare value use), deleting the compare and, when its only use was that
/// compare, the then-dead `l.tc.load`.
[[nodiscard]] AlVal xa_be_leaf_rw_r2(auto ref, auto bn) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  const auto ta = al_if((al_truthy(b) && al_equal(xa_be_leaf_rw_top(b), "br")), [&]() { return xa_air_term_args(xa_be_leaf_rb_term(b)); }, [&]() { return nullptr; });
  const auto cn = al_if(al_truthy(ta), [&]() { return xa_be_leaf_rw_vname(al_head(ta)); }, [&]() { return nullptr; });
  const auto ci = al_if(al_truthy(cn), [&]() { return xa_be_leaf_rw_dinst(ref, cn); }, [&]() { return nullptr; });
  const auto cop = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_op(ci); }, [&]() { return ""; });
  const auto tn = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_sb_operand(ref, ci); }, [&]() { return nullptr; });
  if (al_is_null(tn) ||
    (!(al_equal(cop, "l.eq") || al_equal(cop, "l.ne"))) ||
    (!(xa_be_leaf_rw_nuses(ref, cn) == int64_t{1}))) {
    return al_sym("fail");
  } else {
    const auto keep = al_if(al_equal(cop, "l.eq"), [&]() { return al_nth(int64_t{2}, ta); }, [&]() { return al_nth(int64_t{1}, ta); });
    const auto r1 = xa_be_leaf_rw_set_term(
      ref,
      bn,
      xa_air_mk_term("jump", al_list(keep), xa_air_term_src(xa_be_leaf_rb_term(b)), nullptr)
    );
    const auto r2 = xa_be_leaf_rw_del_def(r1, cn, al_sym("r2"));
    const auto r3 = al_if((xa_be_leaf_rw_nuses(r2, tn) == int64_t{0}), [&]() { return xa_be_leaf_rw_del_def(r2, tn, al_sym("r2")); }, [&]() { return r2; });
    return xa_be_leaf_rw_dirty(xa_be_leaf_rw_prune(xa_be_leaf_rw_log(r3, al_list(al_sym("r2"), bn))));
  }
}

/// (R2z) Invariant I1 sandbox fold on a zext'd compare `z = (l.zext i64 (l.eq|l.ne (l.tc.load i64 sandbox) 2))`
/// (emitted by `-O2` loop versioning): `== 2 -> 0`, `!= 2 -> 1`, deleting z, the compare, and the then-dead `l.tc.load`.
[[nodiscard]] AlVal xa_be_leaf_rw_r2z(auto ref, auto zn) {
  const auto zi = xa_be_leaf_rw_dop(ref, zn, "l.zext");
  const auto zas = al_if(al_truthy(zi), [&]() { return xa_air_inst_args(zi); }, [&]() { return nullptr; });
  const auto cn = [&]() -> AlVal {
    if (al_truthy(zi) &&
      al_equal(xa_be_leaf_rw_dty(zi), "i64") &&
      (xa_list_len(zas) == int64_t{2}) &&
      al_is_pair(al_head(zas)) &&
      al_eq(al_head(al_head(zas)), al_sym("imm-type")) &&
      al_equal(al_str(al_nth(int64_t{1}, al_head(zas))), "i64")) {
      return xa_be_leaf_rw_vname(al_nth(int64_t{1}, zas));
    } else {
      return nullptr;
    }
  }();
  const auto ci = al_if(al_truthy(cn), [&]() { return xa_be_leaf_rw_dinst(ref, cn); }, [&]() { return nullptr; });
  const auto cop = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_op(ci); }, [&]() { return ""; });
  const auto tn = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_sb_operand(ref, ci); }, [&]() { return nullptr; });
  if (al_is_null(tn) ||
    (!(al_equal(cop, "l.eq") || al_equal(cop, "l.ne"))) ||
    (!(xa_be_leaf_rw_nuses(ref, cn) == int64_t{1}))) {
    return al_sym("fail");
  } else {
    const auto imm = al_list(al_sym("imm-i"), (al_equal(cop, "l.eq") ? int64_t{0} : int64_t{1}));
    const auto r1 = xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(ref, zn, imm), zn, al_sym("r2"));
    const auto r2 = xa_be_leaf_rw_del_def(r1, cn, al_sym("r2"));
    const auto r3 = al_if((xa_be_leaf_rw_nuses(r2, tn) == int64_t{0}), [&]() { return xa_be_leaf_rw_del_def(r2, tn, al_sym("r2")); }, [&]() { return r2; });
    return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, al_list(al_sym("r2z"), zn)));
  }
}

/// Name of the `(l.tc.load (type i64) (sym sandbox))` operand of compare ci against the immediate 2, else nil.
[[nodiscard]] AlVal xa_be_leaf_rw_sb_operand(auto ref, auto ci) {
  const auto as = xa_air_inst_args(ci);
  const auto a = al_if(al_is_pair(as), [&]() { return al_head(as); }, [&]() { return nullptr; });
  const auto b = al_if((al_is_pair(as) && al_is_pair(al_tail(as))), [&]() { return al_nth(int64_t{1}, as); }, [&]() { return nullptr; });
  const auto vn = [&]() -> AlVal {
    if (al_truthy(xa_be_leaf_rw_vname(a)) && al_equal(b, sexp(al_sym("imm-i"), int64_t{2}))) {
      return xa_be_leaf_rw_vname(a);
    } else if (al_truthy(xa_be_leaf_rw_vname(b)) && al_equal(a, sexp(al_sym("imm-i"), int64_t{2}))) {
      return xa_be_leaf_rw_vname(b);
    } else {
      return nullptr;
    }
  }();
  const auto ti = al_if(al_truthy(vn), [&]() { return xa_be_leaf_rw_dinst(ref, vn); }, [&]() { return nullptr; });
  if (al_truthy(ti) &&
    al_equal(xa_be_leaf_rw_op(ti), "l.tc.load") &&
    al_truthy(xa_be_leaf_rw_sb_load_p(ti))) {
    return vn;
  } else {
    return nullptr;
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_sb_load_p(auto ti) {
  const auto as = xa_air_inst_args(ti);
  return (al_equal(xa_be_leaf_rw_dty(ti), "i64") &&
    (xa_list_len(as) == int64_t{2}) &&
    al_is_pair(al_head(as)) &&
    al_eq(al_head(al_head(as)), al_sym("imm-type")) &&
    al_equal(al_str(al_nth(int64_t{1}, al_head(as))), "i64") &&
    al_is_pair(al_nth(int64_t{1}, as)) &&
    al_eq(al_head(al_nth(int64_t{1}, as)), al_sym("imm-sym")) &&
    al_equal(al_str(al_nth(int64_t{1}, al_nth(int64_t{1}, as))), "sandbox"));
}

/// Positive purity whitelist (Sol R1 A2): the ONLY opcodes R10 and the transaction sweeps may delete once dead, and the
/// only ones the Section 3.4 (b) effect trace omits. An opcode is pure only when it is listed here AND the AIR operation
/// table (`xa-air-op-info`) gives it a zero effect mask, so an opcode whose AIR semantics allocate, read, write, trap,
/// divide or synchronize (`l.xadd`, `l.cas`, `l.alloc.fill`, `l.sys`, `l.fence`, ...) and every unknown or future opcode
/// is effectful. FP ops (status flags), `l.cvt.*` and `l.bitcast` stay effectful by design although their mask is 0.
[[nodiscard]] AlVal xa_be_leaf_rw_pure_op_p(auto op) {
  return al_and(
    al_or(
      al_equal(op, "h.const"),
      [&]() -> AlVal {
        return al_or(
          al_equal(op, "l.tag"),
          [&]() -> AlVal {
            return al_or(al_equal(op, "l.popcnt"), [&]() -> AlVal { return xa_be_leaf_rw_pre_op_p(op); });
          }
        );
      }
    ),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto oi = xa_air_op_info(op);
        return (al_is_pair(oi) && al_equal(al_nth(int64_t{4}, oi), int64_t{0}));
      }();
    }
  );
}

/// Conservative effect classifier of the independent replay effect accounting (Section 3.4 (b)): every opcode outside
/// the purity whitelist is traced (allocation, memory, TC, calls, divisions, FP, atomics, syscalls, unknown ops).
[[nodiscard]] AlVal xa_be_leaf_rw_effect_op_p(auto op) {
  return (!al_truthy(xa_be_leaf_rw_pure_op_p(op)));
}

/// True when ins is a pure instruction R10 may delete once dead (never an effect-traced op or a trap).
[[nodiscard]] AlVal xa_be_leaf_rw_pure_p(auto ins) {
  return xa_be_leaf_rw_pure_op_p(xa_be_leaf_rw_op(ins));
}

/// (R10) Delete the pure instruction defining nm when none of its destinations has a remaining use (O(1) `defm`/`uc`
/// lookup plus O(I) instruction-list prefix rebuild via `del-def`). Preserves live values, CFG edges, and dominance
/// (`an` stays valid); cached `tch` stays a conservative over-approximation (deleting a dead pure non-PRE `h.const` can
/// leave a stale positive bit that only declines a subsequent R8 until round reset/invalidation, never falsely allows one).
[[nodiscard]] AlVal xa_be_leaf_rw_r10(auto ref, auto nm) {
  const auto ins = xa_be_leaf_rw_dinst(ref, nm);
  if (al_is_null(ins) ||
    (!al_truthy(xa_be_leaf_rw_pure_p(ins))) ||
    (!(al_truthy(xa_be_leaf_rw_all_dead_p(ref, xa_be_x64_leaf_names(xa_air_inst_dsts(ins), nullptr)))))) {
    return al_sym("fail");
  } else {
    return xa_be_leaf_rw_del_def(ref, nm, al_sym("r10"));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_all_dead_p(auto ref, auto ns) {
  if (al_is_null(ns)) {
    return true;
  } else if (xa_be_leaf_rw_nuses(ref, al_head(ns)) == int64_t{0}) {
    return xa_be_leaf_rw_all_dead_p(ref, al_tail(ns));
  } else {
    return nullptr;
  }
}

/// (R10p) Prune unused parameter j of non-entry block bn together with the matching argument of EVERY incoming CFG
/// reference, touching only predecessor blocks in `preds[bn]` (work scales with target parameter width plus the total
/// inspected predecessor terminator and operand size, including multi-arm switches, not the whole CFG). Preserves
/// live values, CFG edges, dominance, and conservative `an`/`tch`.
/// (R10s) Substitute and remove all block parameters of non-entry block `bn` when it has exactly one incoming edge
/// `(pbn slot args)` with `pbn != bn` (so `pbn` strictly dominates `bn` and every `args[j]` dominates all uses of `ps[j]`).
[[nodiscard]] AlVal xa_be_leaf_rw_r10s(auto ref, auto bn) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  const auto ps = al_if(al_truthy(b), [&]() { return xa_be_leaf_rb_params(b); }, [&]() { return nullptr; });
  const auto rs = al_if((al_truthy(ps) && (!(al_equal(bn, al_head(al_get(ref, "order")))))), [&]() { return xa_be_leaf_rw_refs_to(ref, bn); }, [&]() { return nullptr; });
  if (!(al_is_pair(rs) &&
    al_is_null(al_tail(rs)) &&
    (!(al_equal(al_nth(int64_t{0}, al_head(rs)), bn))) &&
    (xa_list_len(al_nth(int64_t{2}, al_head(rs))) == xa_list_len(ps)))) {
    return al_sym("fail");
  } else {
    const auto pbn = al_nth(int64_t{0}, al_head(rs));
    const auto as = al_nth(int64_t{2}, al_head(rs));
    const auto r1 = xa_be_leaf_rw_r10s_subst(ref, ps, as);
    const auto r2 = al_if(al_eq(r1, al_sym("fail")), [&]() { return al_sym("fail"); }, [&]() { return xa_be_leaf_rw_r10s_drop(r1, pbn, bn, al_fx_sub(xa_list_len(ps), int64_t{1})); });
    if (al_eq(r2, al_sym("fail"))) {
      return al_sym("fail");
    } else {
      return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r2, al_list(al_sym("r10s"), bn)));
    }
  }
}

/// Substitute each parameter of ps by its argument in as, checking and threading return provenance (`rp`) step by step
/// as `xa-be-leaf-rw-r10m-subst` does: 'fail when a parameter's `rp` differs from its `var` argument's current one (so
/// a kept unsigned `u64` join of R3 is never merged into its signed word, and one argument feeding two parameters of
/// different `rp` fails at the second) or when a parameter with `rp` receives an immediate; otherwise the parameter's
/// `rp` and `vb` marks carry over to the argument and the parameter's own `rp` entry is dropped.
[[nodiscard]] AlVal xa_be_leaf_rw_r10s_subst(auto ref, auto ps, auto as) {
  if (al_is_null(ps) || al_is_null(as)) {
    return ref;
  } else {
    const auto pn = xa_air_v_param_name(al_head(ps));
    const auto an = xa_be_leaf_rw_vname(al_head(as));
    const auto rp = al_if(al_is_map(al_get(ref, "rp")), [&]() { return al_get(ref, "rp"); }, [&]() { return AlMap{}; });
    const auto vb = al_if(al_is_null(al_get(ref, "vb")), [&]() { return AlMap{}; }, [&]() { return al_get(ref, "vb"); });
    const auto prp = al_if(al_has(rp, pn), [&]() { return al_get(rp, pn); }, [&]() { return nullptr; });
    const auto arp = al_if((al_truthy(an) && al_has(rp, an)), [&]() { return al_get(rp, an); }, [&]() { return nullptr; });
    if ((al_truthy(prp) && al_is_null(an)) ||
      (al_truthy(prp) && al_truthy(arp) && (!(al_eq(prp, arp))))) {
      return al_sym("fail");
    } else {
      const auto r1 = xa_be_leaf_rw_subst(ref, pn, al_head(as));
      const auto m1 = al_if(al_truthy(prp), [&]() { return al_del(al_if(al_is_null(arp), [&]() { return al_put(rp, an, prp); }, [&]() { return rp; }), pn); }, [&]() { return rp; });
      const auto r2 = al_put(r1, "rp", m1);
      const auto r3 = al_if((al_truthy(an) && al_has(vb, pn)), [&]() { return al_put(r2, "vb", al_put(vb, an, true)); }, [&]() { return r2; });
      return xa_be_leaf_rw_r10s_subst(r3, al_tail(ps), al_tail(as));
    }
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r10s_drop(auto ref, auto pbn, auto bn, auto j) {
  if (j < int64_t{0}) {
    return ref;
  } else {
    const auto b = xa_be_leaf_rw_blk(ref, bn);
    return xa_be_leaf_rw_r10s_drop(
      xa_be_leaf_rw_drop_arg_refs(
        xa_be_leaf_rw_put_blk(
          ref,
          xa_be_leaf_rb_mk(
            bn,
            xa_be_leaf_rw_drop_nth(xa_be_leaf_rb_params(b), j),
            xa_be_leaf_rb_insts(b),
            xa_be_leaf_rb_term(b),
            xa_be_leaf_rb_attrs(b)
          )
        ),
        al_list(pbn),
        bn,
        j
      ),
      pbn,
      bn,
      al_fx_sub(j, int64_t{1})
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r10p(auto ref, auto bn, auto j) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  const auto ps = al_if(al_truthy(b), [&]() { return xa_be_leaf_rb_params(b); }, [&]() { return nullptr; });
  const auto pn = al_if((al_truthy(ps) && (j < xa_list_len(ps))), [&]() { return xa_air_v_param_name(al_nth(j, ps)); }, [&]() { return nullptr; });
  if (al_is_null(pn) ||
    al_equal(bn, al_head(al_get(ref, "order"))) ||
    (!(xa_be_leaf_rw_nuses(ref, pn) == int64_t{0}))) {
    return al_sym("fail");
  } else {
    const auto pr = al_get(ref, "preds");
    const auto pns = al_if(al_has(pr, bn), [&]() { return al_map_keys(al_get(pr, bn)); }, [&]() { return nullptr; });
    return xa_be_leaf_rw_log(
      xa_be_leaf_rw_drop_arg_refs(
        xa_be_leaf_rw_put_blk(
          ref,
          xa_be_leaf_rb_mk(
            bn,
            xa_be_leaf_rw_drop_nth(ps, j),
            xa_be_leaf_rb_insts(b),
            xa_be_leaf_rb_term(b),
            xa_be_leaf_rb_attrs(b)
          )
        ),
        pns,
        bn,
        j
      ),
      al_list(al_sym("r10p"), bn, pn)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_drop_nth(auto xs, auto j) {
  return xa_be_leaf_rw_drop_nth_acc(xs, j, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_drop_nth_acc(auto xs, auto j, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (j == int64_t{0}) {
    return xa_rev_prepend(acc, al_tail(xs));
  } else {
    return xa_be_leaf_rw_drop_nth_acc(
      al_tail(xs),
      al_fx_sub(j, int64_t{1}),
      al_cons(al_head(xs), acc)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_drop_arg_refs(auto ref, auto names, auto bn, auto j) {
  if (al_is_null(names)) {
    return ref;
  } else {
    const auto tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, al_head(names)));
    return xa_be_leaf_rw_drop_arg_refs(
      xa_be_leaf_rw_set_term(
        ref,
        al_head(names),
        xa_air_mk_term(
          xa_air_term_op(tm),
          xa_be_leaf_rw_drop_arg_ops(xa_air_term_args(tm), bn, j),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        )
      ),
      al_tail(names),
      bn,
      j
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_drop_arg_ops(auto os, auto bn, auto j) {
  return xa_be_leaf_rw_drop_arg_acc(os, bn, j, nullptr);
}

[[nodiscard]] AlVal xa_be_leaf_rw_drop_arg_acc(auto os, auto bn, auto j, auto acc) {
  if (al_is_null(os)) {
    return al_reverse(acc);
  } else if (al_is_pair(al_head(os)) &&
    al_eq(al_head(al_head(os)), al_sym("blk-ref")) &&
    al_equal(al_nth(int64_t{1}, al_head(os)), bn)) {
    return xa_be_leaf_rw_drop_arg_acc(
      al_tail(os),
      bn,
      j,
      al_cons(al_list(
        al_sym("blk-ref"),
        bn,
        xa_be_leaf_rw_drop_nth(al_nth(int64_t{2}, al_head(os)), j)
      ), acc)
    );
  } else if (al_is_pair(al_head(os)) &&
    al_eq(al_head(al_head(os)), al_sym("sw-arm")) &&
    al_is_pair(al_nth(int64_t{2}, al_head(os))) &&
    al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, al_head(os))), bn)) {
    return xa_be_leaf_rw_drop_arg_acc(
      al_tail(os),
      bn,
      j,
      al_cons(al_list(
        al_sym("sw-arm"),
        al_nth(int64_t{1}, al_head(os)),
        al_list(
          al_sym("blk-ref"),
          bn,
          xa_be_leaf_rw_drop_nth(al_nth(int64_t{2}, al_nth(int64_t{2}, al_head(os))), j)
        )
      ), acc)
    );
  } else {
    return xa_be_leaf_rw_drop_arg_acc(al_tail(os), bn, j, al_cons(al_head(os), acc));
  }
}

/// (R10m) Merge non-cold single-predecessor jump successor `tgt` into non-cold block `pn` when `pn` ends in
/// `(jump tgt args)` (all block-arg values are `var`s so R6/R9 operand forms stay intact, `tgt != pn`, `tgt != entry`,
/// `tgt` is non-cold and not a `trap` block, and `tgt`'s sole incoming CFG reference is `pn` slot 0). Eliminates
/// trivial straight-line jump chains left behind by folded fixnum/FFI/sandbox guards before the post-unbox block cap.
[[nodiscard]] AlVal xa_be_leaf_rw_r10m(auto ref, auto pn) {
  const auto pb = xa_be_leaf_rw_blk(ref, pn);
  const auto ta = [&]() -> AlVal {
    if (al_truthy(pb) &&
      (!al_truthy(xa_be_leaf_rw_cold_p(pb))) &&
      al_equal(xa_be_leaf_rw_top(pb), "jump")) {
      return xa_air_term_args(xa_be_leaf_rb_term(pb));
    } else {
      return nullptr;
    }
  }();
  const auto bref = [&]() -> AlVal {
    if (al_is_pair(ta) &&
      al_is_pair(al_head(ta)) &&
      al_eq(al_head(al_head(ta)), al_sym("blk-ref"))) {
      return al_head(ta);
    } else {
      return nullptr;
    }
  }();
  const auto tgt = al_if(al_truthy(bref), [&]() { return al_nth(int64_t{1}, bref); }, [&]() { return nullptr; });
  const auto jargs = al_if(al_truthy(bref), [&]() { return al_nth(int64_t{2}, bref); }, [&]() { return nullptr; });
  const auto tb = [&]() -> AlVal {
    if (al_truthy(tgt) &&
      (!(al_equal(tgt, pn))) &&
      (!(al_equal(tgt, al_head(al_get(ref, "order")))))) {
      return xa_be_leaf_rw_blk(ref, tgt);
    } else {
      return nullptr;
    }
  }();
  const auto rs = al_if(al_truthy(tb), [&]() { return xa_be_leaf_rw_refs_to(ref, tgt); }, [&]() { return nullptr; });
  const auto tps = al_if(al_truthy(tb), [&]() { return xa_be_leaf_rb_params(tb); }, [&]() { return nullptr; });
  const auto cv = al_get(ref, "conv");
  if (!(al_truthy(tb) &&
    (!al_truthy(xa_be_leaf_rw_cold_p(tb))) &&
    (!(al_equal(xa_be_leaf_rw_top(tb), "trap"))) &&
    (!(al_is_map(cv) && (al_has(cv, pn) || al_has(cv, tgt)))) &&
    al_is_pair(rs) &&
    al_is_null(al_tail(rs)) &&
    al_equal(al_nth(int64_t{0}, al_head(rs)), pn) &&
    (al_nth(int64_t{1}, al_head(rs)) == int64_t{0}) &&
    (xa_list_len(tps) == xa_list_len(jargs)) &&
    al_truthy(xa_be_leaf_rw_all_vars_p(jargs)) &&
    (!(al_truthy(xa_be_leaf_rw_names_any_p(jargs, xa_be_x64_leaf_names(tps, nullptr))))))) {
    return al_sym("fail");
  } else {
    const auto r1 = xa_be_leaf_rw_r10m_subst(ref, tps, jargs);
    if (al_eq(r1, al_sym("fail"))) {
      return al_sym("fail");
    } else {
      const auto pb1 = xa_be_leaf_rw_blk(r1, pn);
      const auto tb1 = xa_be_leaf_rw_blk(r1, tgt);
      const auto mb = xa_be_leaf_rb_mk(
        pn,
        xa_be_leaf_rb_params(pb1),
        xa_append_fast(xa_be_leaf_rb_insts(pb1), xa_be_leaf_rb_insts(tb1)),
        xa_be_leaf_rb_term(tb1),
        xa_be_leaf_rb_attrs(pb1)
      );
      const auto r2 = al_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_del_blk(r1, tgt), mb), "order", xa_be_leaf_rw_list_rm(al_get(r1, "order"), tgt));
      const auto ex = al_get(r1, "r8ncro-excl");
      const auto r3 = al_if((al_is_map(ex) && al_truthy(al_get(ex, tgt))), [&]() { return al_put(r2, "r8ncro-excl", al_put(al_put(ex, tgt, nullptr), pn, true)); }, [&]() { return r2; });
      return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, al_list(al_sym("r10m"), pn, tgt)));
    }
  }
}

/// True when every operand in os is a `(var nm)`.
[[nodiscard]] AlVal xa_be_leaf_rw_all_vars_p(auto os) {
  if (al_is_null(os)) {
    return true;
  } else if (al_truthy(xa_be_leaf_rw_vname(al_head(os)))) {
    return xa_be_leaf_rw_all_vars_p(al_tail(os));
  } else {
    return nullptr;
  }
}

/// Substitute merged block parameters `tps` with their single-edge `var` arguments `jargs`, propagating `vb`/`rp`.
[[nodiscard]] AlVal xa_be_leaf_rw_r10m_subst(auto ref, auto tps, auto jargs) {
  if (al_is_null(tps)) {
    return ref;
  } else {
    const auto pnm = al_head(al_head(tps));
    const auto anm = xa_be_leaf_rw_vname(al_head(jargs));
    const auto rp = al_get(ref, "rp");
    const auto vb = al_if(al_is_null(al_get(ref, "vb")), [&]() { return AlMap{}; }, [&]() { return al_get(ref, "vb"); });
    const auto prp = al_if((al_truthy(rp) && al_has(rp, pnm)), [&]() { return al_get(rp, pnm); }, [&]() { return nullptr; });
    const auto arp = al_if((al_truthy(rp) && al_has(rp, anm)), [&]() { return al_get(rp, anm); }, [&]() { return nullptr; });
    if (al_truthy(prp) && al_truthy(arp) && (!(al_eq(prp, arp)))) {
      return al_sym("fail");
    } else {
      const auto r1 = xa_be_leaf_rw_subst(ref, pnm, al_head(jargs));
      const auto r2 = al_if(al_truthy(prp), [&]() { return al_put(r1, "rp", al_del(al_put(al_get(r1, "rp"), anm, prp), pnm)); }, [&]() { return r1; });
      const auto r3 = al_if(al_has(vb, pnm), [&]() { return al_put(r2, "vb", al_put(vb, anm, true)); }, [&]() { return r2; });
      return xa_be_leaf_rw_r10m_subst(r3, al_tail(tps), al_tail(jargs));
    }
  }
}

/// R8 footprint (Theorem 2 dead cold-boxing, Sol R1 A3, Sol R2-M1; Sections 3.4-3.5), checked over the WHOLE block:
/// only PRE_OPS instructions and dead boxing (a fresh `l.alloc`, an `l.store` whose DESTINATION operand is such a box and
/// whose type, offset and value operands name no box, an `l.tag` of a box) precede the single slow `call.rt`, which MUST
/// be the block's LAST instruction, immediately before its `ret` / `jump` / `br` / `trap` terminator: no instruction,
/// not even a pure one, follows the call. A block without a call must end in `trap`. Every box and tagged box stays
/// private: read only by instructions of the block (its stores as their destination, its tag, the terminal call), never
/// by a terminator or another block. Returns t or nil.
[[nodiscard]] AlVal xa_be_leaf_rw_r8_body_ok_p(auto ref, auto b) {
  const auto r = xa_be_leaf_rw_r8_scan(xa_be_leaf_rb_insts(b), nullptr, nullptr, nullptr, nullptr);
  return al_and(
    (!(al_eq(r, al_sym("fail")))),
    [&]() -> AlVal {
      return al_and(
        al_if(al_truthy(al_nth(int64_t{0}, r)), [&]() { return xa_be_x64_leaf_in_p(xa_be_leaf_rw_top(b), sexp("ret", "jump", "br", "trap")); }, [&]() { return al_equal(xa_be_leaf_rw_top(b), "trap"); }),
        [&]() -> AlVal {
          return al_and(
            xa_be_leaf_rw_r8_private_p(
              ref,
              xa_be_leaf_rb_name(b),
              xa_append_fast(al_nth(int64_t{1}, r), al_nth(int64_t{2}, r))
            ),
            [&]() -> AlVal {
              return xa_be_leaf_rw_local_names_p(ref, xa_be_leaf_rb_name(b), al_nth(int64_t{3}, r));
            }
          );
        }
      );
    }
  );
}

/// Scan state `(call-p boxes tags consts)` after instructions is, or 'fail (a second call, or any instruction after the call).
[[nodiscard]] AlVal xa_be_leaf_rw_r8_scan(auto is, auto call_p, auto boxes, auto tags, auto consts) {
  if (al_is_null(is)) {
    return al_list(call_p, boxes, tags, consts);
  } else {
    const auto i = al_head(is);
    const auto op = xa_be_leaf_rw_op(i);
    const auto as = xa_air_inst_args(i);
    const auto bt = xa_append_fast(boxes, tags);
    if (al_truthy(call_p)) {
      return al_sym("fail");
    } else if (al_equal(op, "call.rt")) {
      return xa_be_leaf_rw_r8_scan(al_tail(is), true, boxes, tags, consts);
    } else if (al_truthy(xa_be_leaf_rw_pre_inst_p(i))) {
      if (al_truthy(xa_be_leaf_rw_names_any_p(as, bt))) {
        return al_sym("fail");
      } else {
        return xa_be_leaf_rw_r8_scan(al_tail(is), nullptr, boxes, tags, consts);
      }
    } else if (al_equal(op, "h.const") && al_truthy(xa_be_leaf_rw_d0(i))) {
      return xa_be_leaf_rw_r8_scan(
        al_tail(is),
        nullptr,
        boxes,
        tags,
        al_cons(xa_be_leaf_rw_d0(i), consts)
      );
    } else if (al_equal(op, "l.alloc") &&
      (!(al_truthy(xa_be_leaf_rw_names_any_p(as, bt)))) &&
      al_truthy(xa_be_leaf_rw_d0(i))) {
      return xa_be_leaf_rw_r8_scan(
        al_tail(is),
        nullptr,
        al_cons(xa_be_leaf_rw_d0(i), boxes),
        tags,
        consts
      );
    } else if (al_equal(op, "l.store") &&
      (xa_list_len(as) == int64_t{4}) &&
      al_truthy(xa_be_leaf_rw_vname(al_nth(int64_t{1}, as))) &&
      al_truthy(al_member(xa_be_leaf_rw_vname(al_nth(int64_t{1}, as)), boxes)) &&
      (!(al_truthy(xa_be_leaf_rw_names_any_p(
        al_list(al_nth(int64_t{0}, as), al_nth(int64_t{2}, as), al_nth(int64_t{3}, as)),
        bt
      ))))) {
      return xa_be_leaf_rw_r8_scan(al_tail(is), nullptr, boxes, tags, consts);
    } else if (al_equal(op, "l.tag") &&
      (xa_list_len(as) == int64_t{2}) &&
      al_truthy(xa_be_leaf_rw_vname(al_head(as))) &&
      al_truthy(al_member(xa_be_leaf_rw_vname(al_head(as)), boxes)) &&
      (!(al_truthy(xa_be_leaf_rw_names_any_p(al_tail(as), bt)))) &&
      al_truthy(xa_be_leaf_rw_d0(i))) {
      return xa_be_leaf_rw_r8_scan(
        al_tail(is),
        nullptr,
        boxes,
        al_cons(xa_be_leaf_rw_d0(i), tags),
        consts
      );
    } else {
      return al_sym("fail");
    }
  }
}

/// True when some operand of os reads a name of ns.
[[nodiscard]] AlVal xa_be_leaf_rw_names_any_p(auto os, auto ns) {
  if (al_is_null(ns)) {
    return nullptr;
  } else if (xa_be_leaf_rw_count_ops(os, al_head(ns), int64_t{0}) > int64_t{0}) {
    return true;
  } else {
    return xa_be_leaf_rw_names_any_p(os, al_tail(ns));
  }
}

/// True when every read of every name of ns is an instruction of block bn (no terminator, no other block).
[[nodiscard]] AlVal xa_be_leaf_rw_r8_private_p(auto ref, auto bn, auto ns) {
  if (al_is_null(ns)) {
    return true;
  } else if (al_truthy(xa_be_leaf_rw_r8_sites_in_p(xa_be_leaf_rw_sites(ref, al_head(ns)), bn))) {
    return xa_be_leaf_rw_r8_private_p(ref, bn, al_tail(ns));
  } else {
    return nullptr;
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r8_sites_in_p(auto ss, auto bn) {
  if (al_is_null(ss)) {
    return true;
  } else if (al_equal(al_nth(int64_t{0}, al_head(ss)), bn) &&
    al_eq(al_nth(int64_t{1}, al_head(ss)), al_sym("inst"))) {
    return xa_be_leaf_rw_r8_sites_in_p(al_tail(ss), bn);
  } else {
    return nullptr;
  }
}

/// (R8) Rewrite the reachable `("cold")` or trap block bn with `touched-effect[bn] == false` (strictly inside PRE)
/// from its entry to the single terminator `(trap "leaf_bail")`, dropping dead boxing (pruning unreachable blocks via
/// a CFG walk on success). Checks body shape FIRST before computing/reading conservative cached `tch`. Within a round,
/// keeps `an` and over-approximating `tch`, marking `"tch-stale"` when `bn` had outgoing edges so any later `R8` in the
/// same round hitting a positive `tch` entry refreshes `tch` once (reusing cached `an`, zero extra `iv-analyze`).
[[nodiscard]] AlVal xa_be_leaf_rw_r8(auto ref, auto bn) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  if (al_is_null(b) ||
    al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))) ||
    (!(al_truthy(xa_be_leaf_rw_cold_p(b)) || al_equal(xa_be_leaf_rw_top(b), "trap"))) ||
    (!(al_truthy(xa_be_leaf_rw_r8_body_ok_p(ref, b))))) {
    return al_sym("fail");
  } else {
    const auto rt0 = xa_be_leaf_rw_touched_res(ref);
    const auto rt = al_if((al_has(al_tail(rt0), bn) && al_truthy(al_get(al_head(rt0), "tch-stale"))), [&]() { return xa_be_leaf_rw_touched_res(al_put(al_put(al_head(rt0), "tch", nullptr), "tch-stale", nullptr)); }, [&]() { return rt0; });
    const auto ref1 = al_head(rt);
    const auto tch = al_tail(rt);
    if (al_has(tch, bn)) {
      return al_sym("fail");
    } else {
      const auto had_out = al_is_pair(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)));
      const auto r2 = xa_be_leaf_rw_prune(
        xa_be_leaf_rw_log(
          xa_be_leaf_rw_put_blk(
            ref1,
            xa_be_leaf_rb_mk(
              bn,
              xa_be_leaf_rb_params(b),
              nullptr,
              xa_be_leaf_rw_bail_term(),
              xa_be_leaf_rb_attrs(b)
            )
          ),
          al_list(al_sym("r8"), bn)
        )
      );
      if (al_truthy(had_out)) {
        return al_put(r2, "tch-stale", true);
      } else {
        return r2;
      }
    }
  }
}

/// True when ref has at least one reachable block ending in `ret`.
[[nodiscard]] AlVal xa_be_leaf_rw_has_ret_p(auto ref) {
  return xa_be_leaf_rw_has_ret_ns(ref, al_get(ref, "order"));
}

[[nodiscard]] AlVal xa_be_leaf_rw_has_ret_ns(auto ref, auto ns) {
  if (al_is_null(ns)) {
    return nullptr;
  } else if (al_equal(xa_be_leaf_rw_top(xa_be_leaf_rw_blk(ref, al_head(ns))), "ret")) {
    return true;
  } else {
    return xa_be_leaf_rw_has_ret_ns(ref, al_tail(ns));
  }
}

/// True when block b contains at least one instruction not admitted by `xa-be-leaf-ub-inst-ok-an-p` or ends in a non-bail trap.
[[nodiscard]] AlVal xa_be_leaf_rw_has_irred_p(auto ref, auto b) {
  return al_or(
    (al_equal(xa_be_leaf_rw_top(b), "trap") &&
      (!al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))))),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        if (al_truthy(al_get(ref, "has-alloca")) || (!(al_is_null(al_get(ref, "ro"))))) {
          const auto ra = xa_be_leaf_rw_an(ref);
          return xa_be_leaf_rw_any_irred_is(
            al_head(ra),
            al_tail(ra),
            xa_be_leaf_rb_name(b),
            xa_be_leaf_rb_insts(b)
          );
        } else {
          return xa_be_leaf_rw_any_irred_is(
            ref,
            al_sym("fail"),
            xa_be_leaf_rb_name(b),
            xa_be_leaf_rb_insts(b)
          );
        }
      }();
    }
  );
}

[[nodiscard]] AlVal xa_be_leaf_rw_any_irred_is(auto ref, auto an, auto bn, auto is) {
  if (al_is_null(is)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto i = al_head(is);
    const auto a0 = al_if(al_equal(xa_be_leaf_rw_op(i), "h.const"), [&]() { return xa_be_leaf_rw_arg(i, int64_t{0}); }, [&]() { return nullptr; });
    return ((!(al_truthy(xa_be_leaf_ub_inst_ok_an_p(ref, an, bn, i)))) &&
      (!(al_is_pair(a0) &&
        (al_eq(al_head(a0), al_sym("imm-nil")) || al_eq(al_head(a0), al_sym("imm-t"))))));
  }())) {
    return true;
  } else {
    return xa_be_leaf_rw_any_irred_is(ref, an, bn, al_tail(is));
  }
}

/// (R8nc) Late Theorem-2 bailout of a non-entry (possibly non-cold) block bn strictly inside PRE (`touched-effect[bn] == false`):
/// replaces the whole block from its entry by `(trap "leaf_bail")` (zero instructions of bn execute before bailout), prunes
/// unreachable blocks, and requires at least one `ret` block to remain reachable so no degenerate all-bailout leaf is ever emitted.
[[nodiscard]] AlVal xa_be_leaf_rw_r8nc(auto ref, auto bn) {
  const auto ord = al_get(ref, "order");
  const auto b = al_if((al_is_pair(ord) && (!(al_equal(bn, al_head(ord))))), [&]() { return xa_be_leaf_rw_blk(ref, bn); }, [&]() { return nullptr; });
  if (al_is_null(b) || al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b)))) {
    return al_sym("fail");
  } else {
    const auto rt0 = xa_be_leaf_rw_touched_res(ref);
    const auto rt = al_if((al_has(al_tail(rt0), bn) && al_truthy(al_get(al_head(rt0), "tch-stale"))), [&]() { return xa_be_leaf_rw_touched_res(al_put(al_put(al_head(rt0), "tch", nullptr), "tch-stale", nullptr)); }, [&]() { return rt0; });
    const auto ref1 = al_head(rt);
    const auto tch = al_tail(rt);
    if (al_has(tch, bn)) {
      return al_sym("fail");
    } else {
      const auto had_out = al_is_pair(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)));
      const auto r2 = xa_be_leaf_rw_prune(
        xa_be_leaf_rw_log(
          xa_be_leaf_rw_put_blk(
            ref1,
            xa_be_leaf_rb_mk(
              bn,
              xa_be_leaf_rb_params(b),
              nullptr,
              xa_be_leaf_rw_bail_term(),
              xa_be_leaf_rb_attrs(b)
            )
          ),
          al_list(al_sym("r8"), bn)
        )
      );
      if (!al_truthy(xa_be_leaf_rw_has_ret_p(r2))) {
        return al_sym("fail");
      } else if (al_truthy(had_out)) {
        return al_put(r2, "tch-stale", true);
      } else {
        return r2;
      }
    }
  }
}

/// (R8edge) PRE-edge bailout on `br` terminator arm `slot` (1 or 2) of block `bn`: requires `touched[bn] == false` AND
/// `nonpre-blk[bn] == false` (zero memory/call/FP/unwitnessed-div effects on any path through the end of `bn`), redirects
/// arm `slot` to a fresh cold `(trap "leaf_bail")` block `<bn>_eb<slot>`, prunes dead blocks, and keeps >= 1 reachable `ret`.
[[nodiscard]] AlVal xa_be_leaf_rw_r8edge(auto ref, auto bn, auto slot) {
  const auto b = xa_be_leaf_rw_blk(ref, bn);
  const auto tm = al_if(al_truthy(b), [&]() { return xa_be_leaf_rb_term(b); }, [&]() { return nullptr; });
  const auto ta = al_if((al_truthy(b) && al_equal(xa_be_leaf_rw_top(b), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
  const auto ok0 = al_and(
    b,
    [&]() -> AlVal {
      return (((slot == int64_t{1}) || (slot == int64_t{2})) && (xa_list_len(ta) == int64_t{3}));
    }
  );
  const auto tgt = al_if(al_truthy(ok0), [&]() { return al_nth(int64_t{1}, al_nth(slot, ta)); }, [&]() { return nullptr; });
  const auto tb = al_if(al_truthy(tgt), [&]() { return xa_be_leaf_rw_blk(ref, tgt); }, [&]() { return nullptr; });
  const auto bail_bn = al_if(al_truthy(ok0), [&]() { return al_cat(bn, ((slot == int64_t{1}) ? "_eb1" : "_eb2")); }, [&]() { return nullptr; });
  if ((!al_truthy(ok0)) ||
    al_is_null(tb) ||
    al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(tb))) ||
    (!(al_is_null(xa_be_leaf_rw_blk(ref, bail_bn))))) {
    return al_sym("fail");
  } else {
    const auto rt0 = xa_be_leaf_rw_touched_res(ref);
    const auto rt = al_if((al_has(al_tail(rt0), bn) && al_truthy(al_get(al_head(rt0), "tch-stale"))), [&]() { return xa_be_leaf_rw_touched_res(al_put(al_put(al_head(rt0), "tch", nullptr), "tch-stale", nullptr)); }, [&]() { return rt0; });
    const auto ref1 = al_head(rt);
    const auto tch = al_tail(rt);
    const auto ra = al_if(al_has(tch, bn), [&]() { return nullptr; }, [&]() { return xa_be_leaf_rw_an(ref1); });
    const auto ref2 = al_if(al_truthy(ra), [&]() { return al_head(ra); }, [&]() { return ref1; });
    const auto an = al_if(al_truthy(ra), [&]() { return al_tail(ra); }, [&]() { return al_sym("fail"); });
    if (al_has(tch, bn) ||
      al_eq(an, al_sym("fail")) ||
      al_truthy(xa_be_leaf_rw_nonpre_blk_at_p(ref2, an, bn, b))) {
      return al_sym("fail");
    } else {
      const auto bref = al_list(al_sym("blk-ref"), bail_bn, nullptr);
      const auto nta = al_if((slot == int64_t{1}), [&]() { return al_list(al_nth(int64_t{0}, ta), bref, al_nth(int64_t{2}, ta)); }, [&]() { return al_list(al_nth(int64_t{0}, ta), al_nth(int64_t{1}, ta), bref); });
      const auto ntm = xa_air_mk_term("br", nta, xa_air_term_src(tm), xa_air_term_attrs(tm));
      const auto bblk = xa_be_leaf_rb_mk(bail_bn, nullptr, nullptr, xa_be_leaf_rw_bail_term(), al_list("cold"));
      const auto r1 = al_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_set_term(ref2, bn, ntm), bblk), "order", xa_append_fast(al_get(ref2, "order"), al_list(bail_bn)));
      const auto r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(r1, al_list(al_sym("r8edge"), bail_bn)));
      if (!al_truthy(xa_be_leaf_rw_has_ret_p(r2))) {
        return al_sym("fail");
      } else {
        return al_put(r2, "tch-stale", true);
      }
    }
  }
}

/// List of predecessor block names of `nm` from `ref`'s incremental `preds` index.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_preds(auto ref, auto nm) {
  const auto pr = al_get(ref, "preds");
  if (al_has(pr, nm)) {
    return al_map_keys(al_get(pr, nm));
  } else {
    return nullptr;
  }
}

/// Follow invariant/single-pred non-entry block-parameter copies on SSA var `v` up to `fuel` hops to canonicalize aliases.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_root_val(auto ref, auto v, auto fuel) {
  if ((fuel <= int64_t{0}) || (!al_is_str(v))) {
    return v;
  } else {
    const auto dm = al_get(ref, "defm");
    const auto de = al_if(al_has(dm, v), [&]() { return al_get(dm, v); }, [&]() { return nullptr; });
    const auto e0 = al_head(al_get(ref, "order"));
    const auto bn = al_if((al_is_pair(de) && al_eq(al_tail(de), al_sym("param")) && (!(al_equal(al_head(de), e0)))), [&]() { return al_head(de); }, [&]() { return nullptr; });
    const auto b = al_if(al_truthy(bn), [&]() { return xa_be_leaf_rw_blk(ref, bn); }, [&]() { return nullptr; });
    const auto ps = al_if(al_truthy(b), [&]() { return xa_be_leaf_rb_params(b); }, [&]() { return nullptr; });
    const auto idx = al_if(al_truthy(ps), [&]() { return xa_be_leaf_rw_param_pos(ps, v, int64_t{0}); }, [&]() { return int64_t{-1}; });
    const auto prs = al_if((idx >= int64_t{0}), [&]() { return xa_be_leaf_rw_preds(ref, bn); }, [&]() { return nullptr; });
    const auto nv = al_if(al_is_pair(prs), [&]() { return xa_be_leaf_rw_inv_param_src(ref, bn, idx, v, prs, nullptr); }, [&]() { return nullptr; });
    if (al_truthy(nv) && (!(al_equal(nv, v)))) {
      return xa_be_leaf_rw_root_val(ref, nv, al_fx_sub(fuel, int64_t{1}));
    } else {
      return v;
    }
  }
}

/// Sole non-self incoming SSA var at param `idx` of block `bn` across all predecessors `prs`, else nil.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_inv_param_src(auto ref, auto bn, auto idx, auto v, auto prs, auto cur) {
  if (al_is_null(prs)) {
    return cur;
  } else {
    const auto pb = xa_be_leaf_rw_blk(ref, al_head(prs));
    const auto refs = al_if(al_truthy(pb), [&]() { return xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(pb)); }, [&]() { return nullptr; });
    const auto mref = al_if(al_truthy(refs), [&]() { return xa_be_leaf_rw_sole_bref(refs, bn, nullptr); }, [&]() { return nullptr; });
    const auto arg = [&]() -> AlVal {
      if (al_truthy(mref) &&
        al_is_pair(al_nth(int64_t{2}, mref)) &&
        (idx < xa_list_len(al_nth(int64_t{2}, mref)))) {
        return al_nth(idx, al_nth(int64_t{2}, mref));
      } else {
        return nullptr;
      }
    }();
    const auto av = al_if(al_truthy(arg), [&]() { return xa_be_leaf_rw_vname(arg); }, [&]() { return nullptr; });
    if (al_is_null(av)) {
      return nullptr;
    } else if (al_equal(av, v)) {
      return xa_be_leaf_rw_inv_param_src(ref, bn, idx, v, al_tail(prs), cur);
    } else if (al_is_null(cur) || al_equal(cur, av)) {
      return xa_be_leaf_rw_inv_param_src(ref, bn, idx, v, al_tail(prs), av);
    } else {
      return nullptr;
    }
  }
}

/// Index of parameter `v` in block parameter list `ps`, or -1.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_param_pos(auto ps, auto v, int64_t i) {
  if (al_is_null(ps)) {
    return int64_t{-1};
  } else if (al_equal(xa_air_v_param_name(al_head(ps)), v)) {
    return i;
  } else {
    return xa_be_leaf_rw_param_pos(al_tail(ps), v, al_fx_add(i, int64_t{1}));
  }
}

/// Sole `blk-ref` in `refs` targeting `bn`, or nil when zero or multiple refs target `bn`.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_sole_bref(auto refs, auto bn, auto found) {
  if (al_is_null(refs)) {
    return found;
  } else if (al_equal(al_nth(int64_t{1}, al_head(refs)), bn)) {
    if (al_truthy(found)) {
      return nullptr;
    } else {
      return xa_be_leaf_rw_sole_bref(al_tail(refs), bn, al_head(refs));
    }
  } else {
    return xa_be_leaf_rw_sole_bref(al_tail(refs), bn, found);
  }
}

/// Canonical identity of a tagged fixnum word: `(l.val.bits v)` or `(l.shl v 3)` canonicalizes through root copies.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_word_id(auto ref, auto wn) {
  const auto rw = xa_be_leaf_rw_root_val(ref, wn, int64_t{8});
  const auto iv = xa_be_leaf_rw_dop(ref, rw, "l.val.bits");
  const auto is = al_if(al_truthy(iv), [&]() { return nullptr; }, [&]() { return xa_be_leaf_rw_dop(ref, rw, "l.shl"); });
  if (al_truthy(iv) && al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(iv, int64_t{0})))) {
    return al_cons(al_sym("vb"), xa_be_leaf_rw_root_val(
      ref,
      xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(iv, int64_t{0})),
      int64_t{8}
    ));
  } else if (al_truthy(is) &&
    al_equal(xa_be_leaf_rw_arg(is, int64_t{1}), sexp(al_sym("imm-i"), int64_t{3})) &&
    al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(is, int64_t{0})))) {
    return al_cons(al_sym("shl3"), xa_be_leaf_rw_root_val(
      ref,
      xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(is, int64_t{0})),
      int64_t{8}
    ));
  } else {
    return al_cons(al_sym("raw"), rw);
  }
}

/// True when `tgt` is a non-entry block whose every non-backedge predecessor is `dn` via `br` arm `slot` only.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_dom_arm_p(auto ref, auto an, auto idom, auto tgt, auto dn, auto slot) {
  const auto ti = xa_be_leaf_iv_bidx(an, tgt);
  const auto db = xa_be_leaf_rw_blk(ref, dn);
  const auto ta = al_if((al_truthy(db) && al_equal(xa_be_leaf_rw_top(db), "br")), [&]() { return xa_air_term_args(xa_be_leaf_rb_term(db)); }, [&]() { return nullptr; });
  const auto o_slot = ((slot == int64_t{1}) ? int64_t{2} : int64_t{1});
  return al_and(
    ti,
    [&]() -> AlVal {
      return al_and(
        (ti > int64_t{0}),
        [&]() -> AlVal {
          return al_and(
            (!(al_equal(tgt, al_head(al_get(ref, "order"))))),
            [&]() -> AlVal {
              return al_and(
                ta,
                [&]() -> AlVal {
                  return al_and(
                    al_equal(al_nth(int64_t{1}, al_nth(slot, ta)), tgt),
                    [&]() -> AlVal {
                      return al_and(
                        (!(al_equal(al_nth(int64_t{1}, al_nth(o_slot, ta)), tgt))),
                        [&]() -> AlVal {
                          return xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, xa_be_leaf_rw_preds(ref, tgt));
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

/// Verify every predecessor in `prs` is either `dn` or dominated by `ti` (a loop backedge).
// local
[[nodiscard]] AlVal xa_be_leaf_rw_dom_arm_preds_p(auto an, auto idom, auto ti, auto dn, auto prs) {
  if (al_is_null(prs)) {
    return true;
  } else if (al_equal(al_head(prs), dn)) {
    return xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, al_tail(prs));
  } else {
    const auto pi = xa_be_leaf_iv_bidx(an, al_head(prs));
    return al_and(
      pi,
      [&]() -> AlVal {
        return al_and(
          xa_be_leaf_iv_dom_p(idom, ti, pi),
          [&]() -> AlVal {
            return xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, al_tail(prs));
          }
        );
      }
    );
  }
}

/// Return untagged var `u` when `wn = (l.shl u 3)` and `0 <= u <= 2^60 - 1` at `bn` (no shift wraparound), else nil.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_untag_of(auto ref, auto an, auto bn, auto wn) {
  const auto i = xa_be_leaf_rw_dop(ref, wn, "l.shl");
  const auto u = [&]() -> AlVal {
    if (al_truthy(i) &&
      al_equal(xa_be_leaf_rw_arg(i, int64_t{1}), sexp(al_sym("imm-i"), int64_t{3}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, int64_t{0}));
    } else {
      return nullptr;
    }
  }();
  const auto uav = al_if(al_truthy(u), [&]() { return xa_be_leaf_rw_av(an, bn, al_list(al_sym("var"), u)); }, [&]() { return nullptr; });
  if (al_truthy(u) &&
    al_is_vec(uav) &&
    (xa_be_leaf_iv_lo(uav) >= int64_t{0}) &&
    (xa_be_leaf_iv_hi(uav) <= int64_t{1152921504606846975LL})) {
    return u;
  } else {
    return nullptr;
  }
}

/// Collect `(req-true . req-false)` `b1` sets implied by `b1` var `cn` being true (walking `l.ne ... 0`, `l.and`, `l.zext`, `l.eq ... 0`, `l.or`).
// local
[[nodiscard]] AlVal xa_be_leaf_rw_req_b1(auto ref, auto wl, auto rt, auto rf, auto fuel) {
  if (al_is_null(wl) || (fuel <= int64_t{0})) {
    return al_cons(rt, rf);
  } else {
    const auto it = al_head(wl);
    const auto mode = al_head(it);
    const auto nm = al_tail(it);
    const auto ins = xa_be_leaf_rw_dinst(ref, nm);
    const auto op = al_if(al_truthy(ins), [&]() { return xa_be_leaf_rw_op(ins); }, [&]() { return ""; });
    if (al_eq(mode, al_sym("t1")) && al_has(rt, nm)) {
      return xa_be_leaf_rw_req_b1(ref, al_tail(wl), rt, rf, fuel);
    } else if (al_eq(mode, al_sym("f1")) && al_has(rf, nm)) {
      return xa_be_leaf_rw_req_b1(ref, al_tail(wl), rt, rf, fuel);
    } else if (al_eq(mode, al_sym("t1"))) {
      const auto rt1 = al_put(rt, nm, true);
      if (al_equal(op, "l.ne") &&
        al_equal(xa_be_leaf_rw_arg(ins, int64_t{1}), sexp(al_sym("imm-i"), int64_t{0})) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))), al_tail(wl)),
          rt1,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else if (al_equal(op, "l.eq") &&
        al_equal(xa_be_leaf_rw_arg(ins, int64_t{1}), sexp(al_sym("imm-i"), int64_t{0})) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))), al_tail(wl)),
          rt1,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        return xa_be_leaf_rw_req_b1(ref, al_tail(wl), rt1, rf, al_fx_sub(fuel, int64_t{1}));
      }
    } else if (al_eq(mode, al_sym("f1"))) {
      return xa_be_leaf_rw_req_b1(
        ref,
        al_tail(wl),
        rt,
        al_put(rf, nm, true),
        al_fx_sub(fuel, int64_t{1})
      );
    } else if (al_eq(mode, al_sym("nz"))) {
      if (al_equal(op, "l.and") &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))), al_cons(al_cons(al_sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1}))), al_tail(wl))),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else if (al_equal(op, "l.and") &&
        al_equal(xa_be_leaf_rw_arg(ins, int64_t{0}), sexp(al_sym("imm-i"), int64_t{1})) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1}))), al_tail(wl)),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else if (al_equal(op, "l.and") &&
        al_equal(xa_be_leaf_rw_arg(ins, int64_t{1}), sexp(al_sym("imm-i"), int64_t{1})) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))), al_tail(wl)),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else if (al_equal(op, "l.zext") &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("t1"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1}))), al_tail(wl)),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        return xa_be_leaf_rw_req_b1(ref, al_tail(wl), rt, rf, al_fx_sub(fuel, int64_t{1}));
      }
    } else if (al_eq(mode, al_sym("zr"))) {
      if (al_equal(op, "l.or") &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))), al_cons(al_cons(al_sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1}))), al_tail(wl))),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else if (al_equal(op, "l.or") &&
        al_equal(xa_be_leaf_rw_arg(ins, int64_t{0}), sexp(al_sym("imm-i"), int64_t{0})) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1}))), al_tail(wl)),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else if (al_equal(op, "l.or") &&
        al_equal(xa_be_leaf_rw_arg(ins, int64_t{1}), sexp(al_sym("imm-i"), int64_t{0})) &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{0}))), al_tail(wl)),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else if (al_equal(op, "l.zext") &&
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1})))) {
        return xa_be_leaf_rw_req_b1(
          ref,
          al_cons(al_cons(al_sym("f1"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, int64_t{1}))), al_tail(wl)),
          rt,
          rf,
          al_fx_sub(fuel, int64_t{1})
        );
      } else {
        return xa_be_leaf_rw_req_b1(ref, al_tail(wl), rt, rf, al_fx_sub(fuel, int64_t{1}));
      }
    } else {
      return xa_be_leaf_rw_req_b1(ref, al_tail(wl), rt, rf, al_fx_sub(fuel, int64_t{1}));
    }
  }
}

/// True when `rt`/`rf` (proven true/false `b1` vars) prove `ovf(pw' + (nw' - 8)) == 0 && (pw' + (nw' - 8)) > 0`.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_req_has_sum_p(auto ref, auto rt_ks, auto rf, auto pid, auto nid) {
  if (al_is_null(rt_ks)) {
    return nullptr;
  } else {
    const auto ci = xa_be_leaf_rw_dop(ref, al_head(rt_ks), "l.gt");
    const auto rv = [&]() -> AlVal {
      if (al_truthy(ci) &&
        al_equal(xa_be_leaf_rw_arg(ci, int64_t{1}), sexp(al_sym("imm-i"), int64_t{0}))) {
        return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{0}));
      } else {
        return nullptr;
      }
    }();
    const auto ai = al_if(al_truthy(rv), [&]() { return xa_be_leaf_rw_dop(ref, rv, "l.add.ovf"); }, [&]() { return nullptr; });
    const auto ds = al_if(al_truthy(ai), [&]() { return xa_air_inst_dsts(ai); }, [&]() { return nullptr; });
    const auto o1 = al_if((al_truthy(ds) && al_is_pair(al_tail(ds)) && al_equal(xa_air_v_dst_name(al_head(ds)), rv)), [&]() { return xa_air_v_dst_name(al_nth(int64_t{1}, ds)); }, [&]() { return nullptr; });
    const auto a0 = al_if(al_truthy(o1), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, int64_t{0})); }, [&]() { return nullptr; });
    const auto a1 = al_if(al_truthy(o1), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, int64_t{1})); }, [&]() { return nullptr; });
    const auto ok = al_and(
      o1,
      [&]() -> AlVal {
        return al_and(
          al_has(rf, o1),
          [&]() -> AlVal {
            return al_and(
              a0,
              [&]() -> AlVal {
                return al_and(
                  a1,
                  [&]() -> AlVal {
                    return al_or(
                      al_and(
                        al_equal(xa_be_leaf_rw_word_id(ref, a0), pid),
                        [&]() -> AlVal {
                          return xa_be_leaf_rw_sub8_of_p(ref, a1, nid);
                        }
                      ),
                      [&]() -> AlVal {
                        return al_and(
                          al_equal(xa_be_leaf_rw_word_id(ref, a1), pid),
                          [&]() -> AlVal {
                            return xa_be_leaf_rw_sub8_of_p(ref, a0, nid);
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
    if (al_truthy(ok)) {
      return true;
    } else {
      return xa_be_leaf_rw_req_has_sum_p(ref, al_tail(rt_ks), rf, pid, nid);
    }
  }
}

/// True when `xn` is `(l.sub nw' (imm-i 8))` whose `nw'` matches word-id `nid`.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_sub8_of_p(auto ref, auto xn, auto nid) {
  const auto si = xa_be_leaf_rw_dop(ref, xn, "l.sub");
  return al_and(
    si,
    [&]() -> AlVal {
      return al_and(
        al_equal(xa_be_leaf_rw_arg(si, int64_t{1}), sexp(al_sym("imm-i"), int64_t{8})),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto n0 = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, int64_t{0}));
            return al_and(n0, [&]() -> AlVal { return al_equal(xa_be_leaf_rw_word_id(ref, n0), nid); });
          }();
        }
      );
    }
  );
}

/// Walk dominator chain from `cur` to find a strictly dominating `single-entry` true-arm `br` proving `ovf(pid + nid - 8) == 0 && > 0`.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_dom_ovf_ok_p(auto ref, auto an, auto idom, auto blks, auto bi, auto cur, auto pid, auto nid, auto fuel) {
  if ((fuel <= int64_t{0}) || (!(al_has(idom, cur)))) {
    return nullptr;
  } else {
    const auto d = al_get(idom, cur);
    const auto dn = xa_air_blk_name(xa_air_v_blk_at(blks, d));
    const auto db = al_if(al_truthy(dn), [&]() { return xa_be_leaf_rw_blk(ref, dn); }, [&]() { return nullptr; });
    const auto ta = al_if((al_truthy(db) && al_equal(xa_be_leaf_rw_top(db), "br")), [&]() { return xa_air_term_args(xa_be_leaf_rb_term(db)); }, [&]() { return nullptr; });
    const auto cn = al_if(al_truthy(ta), [&]() { return xa_be_leaf_rw_vname(al_head(ta)); }, [&]() { return nullptr; });
    const auto t1 = al_if(al_truthy(ta), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, ta)); }, [&]() { return nullptr; });
    const auto hit = al_and(
      cn,
      [&]() -> AlVal {
        return al_and(
          t1,
          [&]() -> AlVal {
            return al_and(
              xa_be_leaf_rw_dom_arm_p(ref, an, idom, t1, dn, int64_t{1}),
              [&]() -> AlVal {
                return al_and(
                  [&]() -> AlVal {
                    const auto t1i = xa_be_leaf_iv_bidx(an, t1);
                    return al_and(t1i, [&]() -> AlVal { return xa_be_leaf_iv_dom_p(idom, t1i, bi); });
                  }(),
                  [&]() -> AlVal {
                    return [&]() -> AlVal {
                      const auto rq = xa_be_leaf_rw_req_b1(
                        ref,
                        al_list(al_cons(al_sym("t1"), cn)),
                        AlMap{},
                        AlMap{},
                        int64_t{64}
                      );
                      return xa_be_leaf_rw_req_has_sum_p(ref, al_map_keys(al_head(rq)), al_tail(rq), pid, nid);
                    }();
                  }
                );
              }
            );
          }
        );
      }
    );
    if (al_truthy(hit)) {
      return true;
    } else if (d == cur) {
      return nullptr;
    } else {
      return xa_be_leaf_rw_dom_ovf_ok_p(
        ref,
        an,
        idom,
        blks,
        bi,
        d,
        pid,
        nid,
        al_fx_sub(fuel, int64_t{1})
      );
    }
  }
}

/// Return `word-id` of upper bound `nw` if `nw` has `Z(nw) = true` (multiple of 8) at `dn`, else nil.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_tag0_nid(auto ref, auto an, auto dn, auto nw) {
  const auto nav = al_if(al_truthy(nw), [&]() { return xa_be_leaf_rw_av(an, dn, al_list(al_sym("var"), nw)); }, [&]() { return nullptr; });
  if (al_is_vec(nav) && al_truthy(xa_be_leaf_iv_z(nav))) {
    return xa_be_leaf_rw_word_id(ref, nw);
  } else {
    return nullptr;
  }
}

/// Walk `idom` from `cur` to find a dominating strict upper bound `iw < nw` (or `iu < nw >> 3`) with `Z(nw) = true`.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_dom_lt_nid(auto ref, auto an, auto idom, auto blks, auto bi, auto cur, auto iw, auto iu, auto fuel) {
  if ((fuel <= int64_t{0}) || (!(al_has(idom, cur)))) {
    return nullptr;
  } else {
    const auto d = al_get(idom, cur);
    const auto dn = xa_air_blk_name(xa_air_v_blk_at(blks, d));
    const auto db = al_if(al_truthy(dn), [&]() { return xa_be_leaf_rw_blk(ref, dn); }, [&]() { return nullptr; });
    const auto ta = al_if((al_truthy(db) && al_equal(xa_be_leaf_rw_top(db), "br")), [&]() { return xa_air_term_args(xa_be_leaf_rb_term(db)); }, [&]() { return nullptr; });
    const auto cn = al_if(al_truthy(ta), [&]() { return xa_be_leaf_rw_vname(al_head(ta)); }, [&]() { return nullptr; });
    const auto ci = al_if(al_truthy(cn), [&]() { return xa_be_leaf_rw_dinst(ref, cn); }, [&]() { return nullptr; });
    const auto cop = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_op(ci); }, [&]() { return ""; });
    const auto t1 = al_if(al_truthy(ta), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, ta)); }, [&]() { return nullptr; });
    const auto t2 = al_if(al_truthy(ta), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{2}, ta)); }, [&]() { return nullptr; });
    const auto t1i = al_if(al_truthy(t1), [&]() { return xa_be_leaf_iv_bidx(an, t1); }, [&]() { return nullptr; });
    const auto t2i = al_if(al_truthy(t2), [&]() { return xa_be_leaf_iv_bidx(an, t2); }, [&]() { return nullptr; });
    const auto in_t = al_and(
      t1i,
      [&]() -> AlVal {
        return al_and(
          xa_be_leaf_rw_dom_arm_p(ref, an, idom, t1, dn, int64_t{1}),
          [&]() -> AlVal {
            return xa_be_leaf_iv_dom_p(idom, t1i, bi);
          }
        );
      }
    );
    const auto in_f = al_and(
      t2i,
      [&]() -> AlVal {
        return al_and(
          xa_be_leaf_rw_dom_arm_p(ref, an, idom, t2, dn, int64_t{2}),
          [&]() -> AlVal {
            return xa_be_leaf_iv_dom_p(idom, t2i, bi);
          }
        );
      }
    );
    const auto a0 = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{0})); }, [&]() { return nullptr; });
    const auto a1 = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{1})); }, [&]() { return nullptr; });
    const auto ub = [&]() -> AlVal {
      if (al_truthy(a0) &&
        al_truthy(a1) &&
        ((al_truthy(in_t) && al_equal(cop, "l.lt")) || (al_truthy(in_f) && al_equal(cop, "l.ge")))) {
        if (al_equal(a0, iw)) {
          return xa_be_leaf_rw_tag0_nid(ref, an, dn, a1);
        } else if (al_truthy(iu) && al_equal(a0, iu)) {
          const auto si = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_root_val(ref, a1, int64_t{8}), "l.sar");
          if (al_truthy(si) &&
            al_equal(xa_be_leaf_rw_arg(si, int64_t{1}), sexp(al_sym("imm-i"), int64_t{3}))) {
            return xa_be_leaf_rw_tag0_nid(
              ref,
              an,
              dn,
              xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, int64_t{0}))
            );
          } else {
            return nullptr;
          }
        } else {
          return nullptr;
        }
      } else if (al_truthy(a0) &&
        al_truthy(a1) &&
        ((al_truthy(in_t) && al_equal(cop, "l.gt")) || (al_truthy(in_f) && al_equal(cop, "l.le")))) {
        if (al_equal(a1, iw)) {
          return xa_be_leaf_rw_tag0_nid(ref, an, dn, a0);
        } else if (al_truthy(iu) && al_equal(a1, iu)) {
          const auto si = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_root_val(ref, a0, int64_t{8}), "l.sar");
          if (al_truthy(si) &&
            al_equal(xa_be_leaf_rw_arg(si, int64_t{1}), sexp(al_sym("imm-i"), int64_t{3}))) {
            return xa_be_leaf_rw_tag0_nid(
              ref,
              an,
              dn,
              xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, int64_t{0}))
            );
          } else {
            return nullptr;
          }
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    if (!al_is_null(ub)) {
      return ub;
    } else if (d == cur) {
      return nullptr;
    } else {
      return xa_be_leaf_rw_dom_lt_nid(
        ref,
        an,
        idom,
        blks,
        bi,
        d,
        iw,
        iu,
        al_fx_sub(fuel, int64_t{1})
      );
    }
  }
}

/// Prove `br (l.gt (l.add pw iw) 0)` statically true when `0 < pw`, `0 <= iw < nw` (all tag0), and a dominating dispatch proved `pw + nw - 8` non-overflowing > 0.
// local
[[nodiscard]] AlVal xa_be_leaf_rw_r1_dom_sum_p(auto ref, auto an, auto bi, auto bn, auto b) {
  const auto ta = xa_air_term_args(xa_be_leaf_rb_term(b));
  const auto cn = xa_be_leaf_rw_vname(al_head(ta));
  const auto ci = al_if(al_truthy(cn), [&]() { return xa_be_leaf_rw_dop(ref, cn, "l.gt"); }, [&]() { return nullptr; });
  const auto sv = [&]() -> AlVal {
    if (al_truthy(ci) &&
      al_equal(xa_be_leaf_rw_arg(ci, int64_t{1}), sexp(al_sym("imm-i"), int64_t{0}))) {
      return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{0}));
    } else {
      return nullptr;
    }
  }();
  const auto si = al_if(al_truthy(sv), [&]() { return xa_be_leaf_rw_dop(ref, sv, "l.add"); }, [&]() { return nullptr; });
  const auto x0 = al_if(al_truthy(si), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, int64_t{0})); }, [&]() { return nullptr; });
  const auto x1 = al_if(al_truthy(si), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, int64_t{1})); }, [&]() { return nullptr; });
  if (!(al_truthy(x0) && al_truthy(x1))) {
    return nullptr;
  } else {
    const auto av0 = xa_be_leaf_rw_av(an, bn, al_list(al_sym("var"), x0));
    const auto av1 = xa_be_leaf_rw_av(an, bn, al_list(al_sym("var"), x1));
    const auto ok0 = al_and(
      al_is_vec(av0),
      [&]() -> AlVal {
        return al_and(
          xa_be_leaf_iv_z(av0),
          [&]() -> AlVal {
            return al_and(al_is_vec(av1), [&]() -> AlVal { return xa_be_leaf_iv_z(av1); });
          }
        );
      }
    );
    const auto idom = al_get(an, "idom");
    const auto blks = al_get(al_get(an, "cfg"), "blks");
    return al_and(
      ok0,
      [&]() -> AlVal {
        return al_or(
          al_and(
            (xa_be_leaf_iv_lo(av0) > int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                (xa_be_leaf_iv_lo(av1) >= int64_t{0}),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto nid = xa_be_leaf_rw_dom_lt_nid(
                      ref,
                      an,
                      idom,
                      blks,
                      bi,
                      bi,
                      x1,
                      xa_be_leaf_rw_untag_of(ref, an, bn, x1),
                      int64_t{64}
                    );
                    return al_and(
                      nid,
                      [&]() -> AlVal {
                        return xa_be_leaf_rw_dom_ovf_ok_p(
                          ref,
                          an,
                          idom,
                          blks,
                          bi,
                          bi,
                          xa_be_leaf_rw_word_id(ref, x0),
                          nid,
                          int64_t{64}
                        );
                      }
                    );
                  }();
                }
              );
            }
          ),
          [&]() -> AlVal {
            return al_and(
              (xa_be_leaf_iv_lo(av1) > int64_t{0}),
              [&]() -> AlVal {
                return al_and(
                  (xa_be_leaf_iv_lo(av0) >= int64_t{0}),
                  [&]() -> AlVal {
                    return [&]() -> AlVal {
                      const auto nid = xa_be_leaf_rw_dom_lt_nid(
                        ref,
                        an,
                        idom,
                        blks,
                        bi,
                        bi,
                        x0,
                        xa_be_leaf_rw_untag_of(ref, an, bn, x0),
                        int64_t{64}
                      );
                      return al_and(
                        nid,
                        [&]() -> AlVal {
                          return xa_be_leaf_rw_dom_ovf_ok_p(
                            ref,
                            an,
                            idom,
                            blks,
                            bi,
                            bi,
                            xa_be_leaf_rw_word_id(ref, x1),
                            nid,
                            int64_t{64}
                          );
                        }
                      );
                    }();
                  }
                );
              }
            );
          }
        );
      }
    );
  }
}

/// Normalized trap kind of terminator `tm` (string), or `nil` when `tm` is not a trap or has no valid kind.
[[nodiscard]] AlVal xa_be_leaf_rw_trap_kind(auto tm) {
  if (al_equal(al_str(xa_air_term_op(tm)), "trap")) {
    const auto as = xa_air_term_args(tm);
    if (al_is_pair(as)) {
      return xa_air_v_trap_kind_norm(al_head(as));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when `tm` is a non-bail, non-`div0` AIR `trap` terminator eligible for `R8e` read-only cold-error outlining
/// (`"div0"` stays strictly under `R8` so division-after-read witnesses remain fail-closed).
[[nodiscard]] AlVal xa_be_leaf_rw_r8e_trap_p(auto tm) {
  const auto k = xa_be_leaf_rw_trap_kind(tm);
  return (al_is_str(k) && (!(al_equal(k, "leaf_bail"))) && (!(al_equal(k, "div0"))));
}

/// True when block b is a terminal cold error/panic/trap block (zero outgoing CFG edges back to normal execution):
/// rejects `"leaf_bail"` and `"div0"` up front; when `b`'s final instruction is `call.rt`, unconditionally requires
/// the callee to be in the cold non-div0 error allowlist (regardless of whether `b` ends in `trap` or `ret`);
/// otherwise requires a non-bail, non-`div0` `(trap ...)` terminator (e.g. `(error "msg")` or bare `(trap bounds)`).
[[nodiscard]] AlVal xa_be_leaf_rw_r8e_blk_ok_p(auto ref, auto b) {
  const auto tm = xa_be_leaf_rb_term(b);
  const auto top = xa_be_leaf_rw_top(b);
  const auto tk = xa_be_leaf_rw_trap_kind(tm);
  const auto is = xa_be_leaf_rb_insts(b);
  const auto last_i = al_if(al_is_pair(is), [&]() { return xa_be_leaf_last(is); }, [&]() { return nullptr; });
  const auto call_p = al_and(last_i, [&]() -> AlVal { return al_equal(xa_be_leaf_rw_op(last_i), "call.rt"); });
  const auto rs = al_if(al_truthy(call_p), [&]() { return xa_be_leaf_rw_rt_sym(last_i); }, [&]() { return ""; });
  return al_and(
    (!al_truthy(xa_be_leaf_rw_bail_term_p(tm))),
    [&]() -> AlVal {
      return al_and(
        (!(al_equal(tk, "div0"))),
        [&]() -> AlVal {
          return al_and(
            xa_be_leaf_rw_local_defs_p(ref, b),
            [&]() -> AlVal {
              return al_and(
                xa_be_leaf_rw_r8_body_ok_p(ref, b),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    if (al_truthy(call_p)) {
                      return al_and(
                        (al_equal(top, "trap") || al_equal(top, "ret")),
                        [&]() -> AlVal {
                          return xa_set_has(
                            rs,
                            " rt_error rt_err_user rt_err_type rt_err_not_num rt_err_not_str rt_err_i64_msg rt_prim_oob rt_prim_oob_val rt_ffi_trap_msg rt_ffi_err_int_ovf rt_ffi_sb_cap_val rt_ffi_sb_cap_i64 rt_w1d_err_not_num_val rt_w1d_err_vsz_val rt_w1d_err_not_i32v_val rt_w1d_err_not_i64v_val rt_w1d_err_not_u8v_val rt_w1d_err_not_f64v_val rt_w1d_err_i32_rng_val "
                          );
                        }
                      );
                    } else {
                      return xa_be_leaf_rw_r8e_trap_p(tm);
                    }
                  }();
                }
              );
            }
          );
        }
      );
    }
  );
}

/// (R8e) Read-only terminal cold-error outlining: rewrites a non-entry terminal error/trap block `bn` with
/// `wr-touched[bn] == false` (zero foreign stores, zero `l.memcpy`, zero FP ops, zero `l.popcnt`, zero unwitnessed
/// divisions, and zero calls on any path from entry; only pure ALU, constant-offset private stack scratch, and
/// read-only integer loads may precede it) to `(trap "leaf_bail")`, recording `bn` in `"ro-err-blks"` for per-exit
/// AIR and dual-label MIR verification. Never touches `R6` return checks or value-returning fallbacks.
[[nodiscard]] AlVal xa_be_leaf_rw_r8e(auto ref, auto bn) {
  const auto ord = al_get(ref, "order");
  const auto b = al_if((al_is_pair(ord) && (!(al_equal(bn, al_head(ord))))), [&]() { return xa_be_leaf_rw_blk(ref, bn); }, [&]() { return nullptr; });
  if (al_is_null(b) || (!(al_truthy(xa_be_leaf_rw_r8e_blk_ok_p(ref, b))))) {
    return al_sym("fail");
  } else {
    const auto rt = xa_be_leaf_rw_touched_core(ref, true);
    const auto ref1 = al_head(rt);
    const auto wt = al_tail(rt);
    if (al_has(wt, bn)) {
      return al_sym("fail");
    } else {
      const auto r2 = xa_be_leaf_rw_prune(
        xa_be_leaf_rw_log(
          xa_be_leaf_rw_put_blk(
            ref1,
            xa_be_leaf_rb_mk(
              bn,
              xa_be_leaf_rb_params(b),
              nullptr,
              xa_be_leaf_rw_bail_term(),
              xa_be_leaf_rb_attrs(b)
            )
          ),
          al_list(al_sym("r8"), bn)
        )
      );
      if (!al_truthy(xa_be_leaf_rw_has_ret_p(r2))) {
        return al_sym("fail");
      } else {
        return xa_be_leaf_rw_dirty(al_put(r2, "ro-err-blks", al_put(al_get(r2, "ro-err-blks"), bn, true)));
      }
    }
  }
}

/// True when runtime symbol `rs` is a scalar FFI read/write/ptr-add fallback (must be proved by R1/R3/R3w or
/// remain strict `R8` under Theorem 2 Test #5, never outlined by `R8ncro`).
[[nodiscard]] AlVal xa_be_leaf_rw_scalar_ffi_fb_p(auto rs) {
  return al_and(
    (al_len(rs) > int64_t{11}),
    [&]() -> AlVal {
      return al_and(
        al_string_eq_at(rs, int64_t{0}, "rt_ffi_"),
        [&]() -> AlVal {
          return xa_set_has(
            rs,
            " rt_ffi_read_u8 rt_ffi_read_u16 rt_ffi_read_i32 rt_ffi_read_u32 rt_ffi_read_u32_be rt_ffi_read_i64 rt_ffi_read_i64_fx rt_ffi_read_u64 rt_ffi_read_u64_be rt_ffi_read_f32 rt_ffi_read_f64 rt_ffi_read_f32_u rt_ffi_read_f64_u rt_ffi_write_u8 rt_ffi_write_u16 rt_ffi_write_i32 rt_ffi_write_u32_be rt_ffi_write_i64 rt_ffi_write_u64_be rt_ffi_write_f32 rt_ffi_write_f64 rt_ffi_write_f32_u rt_ffi_write_f64_u rt_ffi_ptr_add "
          );
        }
      );
    }
  );
}

/// True when decoded runtime callee name `rs` is `rt_div_zero` or a scalar FFI fallback.
[[nodiscard]] AlVal xa_be_leaf_rw_excl_rt_p(auto rs) {
  return al_and(
    al_is_str(rs),
    [&]() -> AlVal {
      return al_or(
        al_equal(rs, "rt_div_zero"),
        [&]() -> AlVal {
          return xa_be_leaf_rw_scalar_ffi_fb_p(rs);
        }
      );
    }
  );
}

/// True when instruction list `is` contains a scalar FFI fallback call or `rt_div_zero` (any `xa-air-v-callee-name` encoding).
[[nodiscard]] AlVal xa_be_leaf_rw_has_excl_call_p(auto is) {
  if (al_is_null(is)) {
    return nullptr;
  } else if (al_equal(xa_be_leaf_rw_op(al_head(is)), "call.rt") &&
    al_truthy(xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_inst_args(al_head(is)))))) {
    return true;
  } else {
    return xa_be_leaf_rw_has_excl_call_p(al_tail(is));
  }
}

/// True when terminator `tm` is an `R8ncro`-excluded `"div0"` trap or `tailcall.rt` targeting `rt_div_zero`/scalar FFI.
[[nodiscard]] AlVal xa_be_leaf_rw_excl_term_p(auto tm) {
  return al_or(
    al_equal(xa_be_leaf_rw_trap_kind(tm), "div0"),
    [&]() -> AlVal {
      return al_and(
        al_equal(al_str(xa_air_term_op(tm)), "tailcall.rt"),
        [&]() -> AlVal {
          return xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_term_args(tm)));
        }
      );
    }
  );
}

/// True when block `b` carries an `R8ncro`-excluded `div0` trap, `rt_div_zero`, or scalar FFI fallback call/tailcall.
[[nodiscard]] AlVal xa_be_leaf_rw_r8ncro_excl_blk_p(auto b) {
  return al_and(
    b,
    [&]() -> AlVal {
      return al_or(
        xa_be_leaf_rw_excl_term_p(xa_be_leaf_rb_term(b)),
        [&]() -> AlVal {
          return xa_be_leaf_rw_has_excl_call_p(xa_be_leaf_rb_insts(b));
        }
      );
    }
  );
}

/// Collect into `acc` (`bn -> t`) every block in `order` carrying an `R8ncro`-excluded `div0`/scalar-FFI site.
[[nodiscard]] AlVal xa_be_leaf_rw_excl_blks(auto ref, auto order, auto acc) {
  if (al_is_null(order)) {
    return acc;
  } else {
    const auto bn = al_head(order);
    const auto b = xa_be_leaf_rw_blk(ref, bn);
    return xa_be_leaf_rw_excl_blks(
      ref,
      al_tail(order),
      al_if(al_truthy(xa_be_leaf_rw_r8ncro_excl_blk_p(b)), [&]() { return al_put(acc, bn, true); }, [&]() { return acc; })
    );
  }
}

/// Propagate `"r8ncro-excl"` across a block split (`bn` -> prefix `bn` + continuation `cn` in `R9g`/`R5aloop`/`R17`).
[[nodiscard]] AlVal xa_be_leaf_rw_excl_split(auto ref, auto bn, auto cn) {
  const auto ex = al_get(ref, "r8ncro-excl");
  if (!(al_is_map(ex) && al_truthy(al_get(ex, bn)))) {
    return ref;
  } else {
    const auto bk = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(ref, bn));
    const auto ck = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(ref, cn));
    return al_put(ref, "r8ncro-excl", al_put(al_put(ex, bn, al_if(al_truthy(bk), [&]() { return true; }, [&]() { return nullptr; })), cn, al_if((al_truthy(ck) || (!al_truthy(bk))), [&]() { return true; }, [&]() { return nullptr; })));
  }
}

/// True when any active block name in `ex` (`bn -> t`) has been deleted from `ref`.
[[nodiscard]] AlVal xa_be_leaf_rw_excl_missing_p(auto ref, auto ex) {
  if (!al_is_map(ex)) {
    return nullptr;
  } else {
    return xa_be_leaf_rw_excl_missing_ks(ref, ex, al_map_keys(ex));
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_excl_missing_ks(auto ref, auto ex, auto ks) {
  if (al_is_null(ks)) {
    return nullptr;
  } else if (al_truthy(al_get(ex, al_head(ks))) && al_is_null(xa_be_leaf_rw_blk(ref, al_head(ks)))) {
    return true;
  } else {
    return xa_be_leaf_rw_excl_missing_ks(ref, ex, al_tail(ks));
  }
}

/// (R8ncro) Read-only general cold-arm bailout: rewrites a non-entry block `bn` with `wr-touched[bn] == false`
/// (only pure ALU, constant-offset private stack scratch, and read-only GPR integer loads may precede `bn`; zero
/// foreign stores, `l.memcpy`, FP ops, `l.popcnt`, unwitnessed divisions, or calls) to `(trap "leaf_bail")` and
/// records `bn` in `"ro-err-blks"` for per-exit AIR and dual-label MIR 3-state lattice verification. Unconditionally
/// refuses any block (or pruned dominated subgraph) containing `"div0"`, `rt_div_zero`, or a scalar FFI fallback,
/// and unions all live excluded block names into `"r8ncro-excl"` so downstream replay/shared-prefix steps reject
/// any transitive pruning of excluded blocks across resumed rounds.
[[nodiscard]] AlVal xa_be_leaf_rw_r8nc_ro(auto ref, auto bn) {
  const auto ord = al_get(ref, "order");
  const auto b = al_if((al_is_pair(ord) && (!(al_equal(bn, al_head(ord))))), [&]() { return xa_be_leaf_rw_blk(ref, bn); }, [&]() { return nullptr; });
  const auto tm = al_if(al_truthy(b), [&]() { return xa_be_leaf_rb_term(b); }, [&]() { return nullptr; });
  if (al_is_null(b) ||
    al_truthy(xa_be_leaf_rw_bail_term_p(tm)) ||
    al_truthy(xa_be_leaf_rw_r8ncro_excl_blk_p(b))) {
    return al_sym("fail");
  } else {
    const auto rt = xa_be_leaf_rw_touched_core(ref, true);
    const auto ref1 = al_head(rt);
    const auto wt = al_tail(rt);
    if (al_has(wt, bn)) {
      return al_sym("fail");
    } else {
      const auto ex0 = al_get(ref1, "r8ncro-excl");
      const auto ex1 = xa_be_leaf_rw_excl_blks(
        ref1,
        al_get(ref1, "order"),
        al_if(al_is_map(ex0), [&]() { return ex0; }, [&]() { return AlMap{}; })
      );
      const auto r2 = xa_be_leaf_rw_prune(
        xa_be_leaf_rw_log(
          xa_be_leaf_rw_put_blk(
            ref1,
            xa_be_leaf_rb_mk(
              bn,
              xa_be_leaf_rb_params(b),
              nullptr,
              xa_be_leaf_rw_bail_term(),
              xa_be_leaf_rb_attrs(b)
            )
          ),
          al_list(al_sym("r8"), bn)
        )
      );
      if ((!al_truthy(xa_be_leaf_rw_has_ret_p(r2))) ||
        al_truthy(xa_be_leaf_rw_excl_missing_p(r2, ex1))) {
        return al_sym("fail");
      } else {
        return xa_be_leaf_rw_dirty(al_put(al_put(r2, "ro-err-blks", al_put(al_get(r2, "ro-err-blks"), bn, true)), "r8ncro-excl", ex1));
      }
    }
  }
}

/// Exact Castagnoli (0x82F63B78 = 2197175160) 256-entry CRC32C table as an immutable `.rodata` `'i32v` entry.
[[nodiscard]] AlVal xa_be_leaf_crc32c_loop(auto i, auto c, auto k, auto acc) {
  if (k > int64_t{0}) {
    return xa_be_leaf_crc32c_loop(
      i,
      (al_shr(c, int64_t{1}) ^ (((c & int64_t{1}) == int64_t{1}) ? int64_t{2197175160LL} : int64_t{0})),
      al_fx_sub(k, int64_t{1}),
      acc
    );
  } else if (i >= int64_t{256}) {
    return al_list(al_sym("i32v"), int64_t{256}, al_reverse(acc));
  } else {
    return xa_be_leaf_crc32c_loop(
      al_fx_add(i, int64_t{1}),
      al_fx_add(i, int64_t{1}),
      int64_t{8},
      al_cons(c, acc)
    );
  }
}

/// Instruction-list effect trace for R17 replay logging.
[[nodiscard]] AlVal xa_be_leaf_rw_r17_is_effs(auto is, auto acc) {
  if (al_is_null(is)) {
    return al_reverse(acc);
  } else if (al_truthy(xa_be_leaf_rw_effect_op_p(xa_be_leaf_rw_op(al_head(is))))) {
    return xa_be_leaf_rw_r17_is_effs(
      al_tail(is),
      al_cons(al_cons(xa_be_leaf_rw_op(al_head(is)), xa_be_leaf_rw_d0(al_head(is))), acc)
    );
  } else {
    return xa_be_leaf_rw_r17_is_effs(al_tail(is), acc);
  }
}

/// AV of `o` at `bn`, meeting with the refined AV of `w` when `o = (l.fix.word w)` with `Z(w)` (same 64-bit word).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_av(auto ref, auto an, auto bn, auto o) {
  const auto a0 = xa_be_leaf_rw_av(an, bn, o);
  const auto fi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o), "l.fix.word");
  const auto wo = al_if(al_truthy(fi), [&]() { return xa_be_leaf_rw_arg(fi, int64_t{0}); }, [&]() { return nullptr; });
  const auto a1 = al_if(al_truthy(wo), [&]() { return xa_be_leaf_rw_av(an, bn, wo); }, [&]() { return nullptr; });
  if (al_is_vec(a0) && al_is_vec(a1) && al_truthy(xa_be_leaf_iv_z(a1))) {
    return xa_be_leaf_iv_meet(a0, a1);
  } else {
    return a0;
  }
}

/// Shared bounds & AIR-builder helpers for R17 expansions (each expansion uses one fresh prefix `p` from `fresh`).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_avs(auto ref, auto an, auto bn, auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_be_leaf_rw_r17_avs(
      ref,
      an,
      bn,
      al_tail(xs),
      al_cons(xa_be_leaf_rw_r17_av(ref, an, bn, al_head(xs)), acc)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_fix_in_p(auto av, auto lo, auto hi) {
  return al_and(
    al_is_vec(av),
    [&]() -> AlVal {
      return al_and(
        xa_be_leaf_iv_z(av),
        [&]() -> AlVal {
          return ((xa_be_leaf_iv_lo(av) >= lo) && (xa_be_leaf_iv_hi(av) <= hi));
        }
      );
    }
  );
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_span_ok_p(auto ap, auto ao, auto anv) {
  return al_and(
    xa_be_leaf_rw_r17_fix_in_p(
      ap,
      int64_t{8},
      (xa_be_leaf_iv_smax() - int64_t{2147483656LL})
    ),
    [&]() -> AlVal {
      return al_and(
        xa_be_leaf_rw_r17_fix_in_p(ao, int64_t{0}, int64_t{2147483648LL}),
        [&]() -> AlVal {
          return al_and(
            xa_be_leaf_rw_r17_fix_in_p(anv, int64_t{0}, int64_t{2147483648LL}),
            [&]() -> AlVal {
              return (((xa_be_leaf_iv_hi(ap) + xa_be_leaf_iv_hi(ao)) + xa_be_leaf_iv_hi(anv)) <= (xa_be_leaf_iv_smax() - int64_t{8}));
            }
          );
        }
      );
    }
  );
}

/// Compact R17 template interpreter: `(d op . args)` defaults dst type to `"i64"` (use `b1`/`val`/`ptr`/`i8`/`i32`
/// shorthand opcodes `vb`/`fw`/`i2p`/`ld8`/`ld32`/`ld64`/`st8`/`st64`/`st64m`/`z64`/`t8`/`hc`/`crt`/`+`/`-`/`*`/`&`/`|`/`^`/`~`/`<<`/`>>`/`>>s`/`==`/`!=`/`<`/`<=`/`>`/`>=`/`u<`/`u<=`/`u>`/`u>=`/`ctz`/`neg`)
/// so all 14 R17 templates fit in ~3.5 KiB total in `.data` with 0 B static cons `.bss`.
[[nodiscard]] AlVal xa_be_leaf_rw_r17_eas(auto p, auto env, auto as, auto acc) {
  if (al_is_null(as)) {
    return al_reverse(acc);
  } else {
    const auto a = al_head(as);
    return xa_be_leaf_rw_r17_eas(
      p,
      env,
      al_tail(as),
      al_cons([&]() -> AlVal {
        if (al_is_int(a)) {
          return al_list(al_sym("imm-i"), a);
        } else if (al_is_str(a)) {
          return al_list(al_sym("var"), al_cat(p, a));
        } else if (al_eq(a, true)) {
          return sexp(al_sym("imm-t"));
        } else if (al_eq(a, nullptr)) {
          return sexp(al_sym("imm-nil"));
        } else if (al_is_sym(a)) {
          const auto xar_case_k = a;
          if (al_equal(xar_case_k, al_sym("kp1"))) {
            return sexp(al_sym("imm-i"), int64_t{-7046029288634856825LL});
          } else if (al_equal(xar_case_k, al_sym("kp2"))) {
            return sexp(al_sym("imm-i"), int64_t{-4417276706812531889LL});
          } else if (al_equal(xar_case_k, al_sym("kp3"))) {
            return sexp(al_sym("imm-i"), int64_t{1609587929392839161LL});
          } else if (al_equal(xar_case_k, al_sym("kp4"))) {
            return sexp(al_sym("imm-i"), int64_t{-8796714831421723037LL});
          } else if (al_equal(xar_case_k, al_sym("kp5"))) {
            return sexp(al_sym("imm-i"), int64_t{2870177450012600261LL});
          } else if (al_equal(xar_case_k, al_sym("km01"))) {
            return sexp(al_sym("imm-i"), int64_t{72340172838076673LL});
          } else if (al_equal(xar_case_k, al_sym("km80"))) {
            return sexp(al_sym("imm-i"), int64_t{-9187201950435737472LL});
          } else {
            if (al_has(env, a)) {
              return al_get(env, a);
            } else {
              return al_list(al_sym("var"), al_cat(p, al_str(a)));
            }
          }
        } else if (al_eq(al_head(a), al_sym("ty"))) {
          return al_list(al_sym("imm-type"), al_str(al_nth(int64_t{1}, a)));
        } else if (al_eq(al_head(a), al_sym("sym"))) {
          return al_list(al_sym("imm-sym"), al_str(al_nth(int64_t{1}, a)));
        } else {
          return al_list(al_sym("imm-data"), al_str(al_nth(int64_t{1}, a)));
        }
      }(), acc)
    );
  }
}

/// Decode compact R17 op alias `s` to AIR-L opcode string (zero static cons pairs in `.data`).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_op(auto s) {
  const auto xar_case_k = s;
  if (al_equal(xar_case_k, al_sym("vb"))) {
    return "l.val.bits";
  } else if (al_equal(xar_case_k, al_sym("fw"))) {
    return "l.fix.word";
  } else if (al_equal(xar_case_k, al_sym("i2p"))) {
    return "l.i64.to.ptr";
  } else if (al_equal(xar_case_k, al_sym("hc"))) {
    return "h.const";
  } else if (al_equal(xar_case_k, al_sym("crt")) || al_equal(xar_case_k, al_sym("crti"))) {
    return "call.rt";
  } else if (al_equal(xar_case_k, al_sym("+"))) {
    return "l.add";
  } else if (al_equal(xar_case_k, al_sym("-"))) {
    return "l.sub";
  } else if (al_equal(xar_case_k, al_sym("*"))) {
    return "l.mul";
  } else if (al_equal(xar_case_k, al_sym("&"))) {
    return "l.and";
  } else if (al_equal(xar_case_k, al_sym("bor"))) {
    return "l.or";
  } else if (al_equal(xar_case_k, al_sym("^"))) {
    return "l.xor";
  } else if (al_equal(xar_case_k, al_sym("~"))) {
    return "l.not";
  } else if (al_equal(xar_case_k, al_sym("neg"))) {
    return "l.neg";
  } else if (al_equal(xar_case_k, al_sym("<<"))) {
    return "l.shl";
  } else if (al_equal(xar_case_k, al_sym(">>"))) {
    return "l.shr";
  } else if (al_equal(xar_case_k, al_sym(">>s"))) {
    return "l.sar";
  } else if (al_equal(xar_case_k, al_sym("ctz"))) {
    return "l.ctz";
  } else if (al_equal(xar_case_k, al_sym("z64"))) {
    return "l.zext";
  } else if (al_equal(xar_case_k, al_sym("t8"))) {
    return "l.trunc";
  } else if (al_equal(xar_case_k, al_sym("=="))) {
    return "l.eq";
  } else if (al_equal(xar_case_k, al_sym("!="))) {
    return "l.ne";
  } else if (al_equal(xar_case_k, al_sym("<"))) {
    return "l.lt";
  } else if (al_equal(xar_case_k, al_sym("<="))) {
    return "l.le";
  } else if (al_equal(xar_case_k, al_sym(">"))) {
    return "l.gt";
  } else if (al_equal(xar_case_k, al_sym(">="))) {
    return "l.ge";
  } else if (al_equal(xar_case_k, al_sym("u<"))) {
    return "l.ult";
  } else if (al_equal(xar_case_k, al_sym("u<="))) {
    return "l.ule";
  } else if (al_equal(xar_case_k, al_sym("u>"))) {
    return "l.ugt";
  } else if (al_equal(xar_case_k, al_sym("u>="))) {
    return "l.uge";
  } else if (al_equal(xar_case_k, al_sym("ld8")) || al_equal(xar_case_k, al_sym("ld32")) || al_equal(xar_case_k, al_sym("ld64"))) {
    return "l.loadx";
  } else if (al_equal(xar_case_k, al_sym("st8")) || al_equal(xar_case_k, al_sym("st64"))) {
    return "l.storex";
  } else if (al_equal(xar_case_k, al_sym("st64m"))) {
    return "l.store";
  } else {
    return nullptr;
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_eis(auto p, auto env, auto ss, auto acc) {
  if (al_is_null(ss)) {
    return al_reverse(acc);
  } else {
    const auto s = al_head(ss);
    const auto d = al_nth(int64_t{0}, s);
    const auto so = al_nth(int64_t{1}, s);
    if (al_eq(so, al_sym("rol"))) {
      const auto dn = al_cat(p, al_str(d));
      const auto xv = al_head(xa_be_leaf_rw_r17_eas(p, env, al_list(al_nth(int64_t{2}, s)), nullptr));
      const auto k = al_nth(int64_t{3}, s);
      const auto i0 = xa_be_leaf_rw_mk(
        al_cat(dn, "a"),
        "i64",
        "l.shl",
        al_list(xv, al_list(al_sym("imm-i"), k))
      );
      const auto i1 = xa_be_leaf_rw_mk(
        al_cat(dn, "b"),
        "i64",
        "l.shr",
        al_list(xv, al_list(al_sym("imm-i"), al_fx_sub(int64_t{64}, k)))
      );
      const auto i2 = xa_be_leaf_rw_mk(
        dn,
        "i64",
        "l.or",
        al_list(
          al_list(al_sym("var"), al_cat(dn, "a")),
          al_list(al_sym("var"), al_cat(dn, "b"))
        )
      );
      return xa_be_leaf_rw_r17_eis(p, env, al_tail(ss), al_cons(i2, al_cons(i1, al_cons(i0, acc))));
    } else {
      const auto mop = xa_be_leaf_rw_r17_op(so);
      const auto op = al_if(al_truthy(mop), [&]() { return mop; }, [&]() { return al_str(al_nth(int64_t{2}, s)); });
      const auto ty = [&]() -> AlVal {
        if (al_is_null(mop)) {
          return al_str(so);
        } else {
          const auto xar_case_k = so;
          if (al_equal(xar_case_k, al_sym("fw")) || al_equal(xar_case_k, al_sym("hc")) || al_equal(xar_case_k, al_sym("crt"))) {
            return "val";
          } else if (al_equal(xar_case_k, al_sym("i2p"))) {
            return "ptr";
          } else if (al_equal(xar_case_k, al_sym("t8")) || al_equal(xar_case_k, al_sym("ld8"))) {
            return "i8";
          } else if (al_equal(xar_case_k, al_sym("ld32"))) {
            return "i32";
          } else if (al_equal(xar_case_k, al_sym("==")) || al_equal(xar_case_k, al_sym("!=")) || al_equal(xar_case_k, al_sym("<")) || al_equal(xar_case_k, al_sym("<=")) || al_equal(xar_case_k, al_sym(">")) || al_equal(xar_case_k, al_sym(">=")) || al_equal(xar_case_k, al_sym("u<")) || al_equal(xar_case_k, al_sym("u<=")) || al_equal(xar_case_k, al_sym("u>")) || al_equal(xar_case_k, al_sym("u>="))) {
            return "b1";
          } else {
            return "i64";
          }
        }
      }();
      const auto eas0 = xa_be_leaf_rw_r17_eas(
        p,
        env,
        al_if(al_truthy(mop), [&]() { return al_tail(al_tail(s)); }, [&]() { return al_tail(al_tail(al_tail(s))); }),
        nullptr
      );
      const auto eas = [&]() -> AlVal {
        if (al_truthy([&]() -> AlVal {
            const auto xar_case_k = so;
            if (al_equal(xar_case_k, al_sym("ld8")) || al_equal(xar_case_k, al_sym("ld32")) || al_equal(xar_case_k, al_sym("ld64"))) {
              return true;
            } else {
              return nullptr;
            }
          }()) &&
          (xa_list_len(eas0) == int64_t{2})) {
          return xa_append_fast(
            eas0,
            sexp(sexp(al_sym("imm-i"), int64_t{1}), sexp(al_sym("imm-i"), int64_t{0}))
          );
        } else if (al_truthy([&]() -> AlVal {
            const auto xar_case_k = so;
            if (al_equal(xar_case_k, al_sym("st8")) || al_equal(xar_case_k, al_sym("st64"))) {
              return true;
            } else {
              return nullptr;
            }
          }()) &&
          (xa_list_len(eas0) == int64_t{3})) {
          return al_list(
            al_nth(int64_t{0}, eas0),
            al_nth(int64_t{1}, eas0),
            sexp(al_sym("imm-i"), int64_t{1}),
            sexp(al_sym("imm-i"), int64_t{0}),
            al_nth(int64_t{2}, eas0)
          );
        } else {
          return eas0;
        }
      }();
      const auto as = [&]() -> AlVal {
        const auto xar_case_k = so;
        if (al_equal(xar_case_k, al_sym("z64")) || al_equal(xar_case_k, al_sym("ld64")) || al_equal(xar_case_k, al_sym("st64")) || al_equal(xar_case_k, al_sym("st64m"))) {
          return al_cons(sexp(al_sym("imm-type"), "i64"), eas);
        } else if (al_equal(xar_case_k, al_sym("ld32"))) {
          return al_cons(sexp(al_sym("imm-type"), "i32"), eas);
        } else if (al_equal(xar_case_k, al_sym("t8")) || al_equal(xar_case_k, al_sym("ld8")) || al_equal(xar_case_k, al_sym("st8"))) {
          return al_cons(sexp(al_sym("imm-type"), "i8"), eas);
        } else {
          return eas;
        }
      }();
      return xa_be_leaf_rw_r17_eis(
        p,
        env,
        al_tail(ss),
        al_cons([&]() -> AlVal {
          if (al_is_null(d)) {
            return xa_air_mk_inst(nullptr, op, as, nullptr, nullptr, nullptr);
          } else if (al_equal(op, "l.i64.to.ptr")) {
            return xa_air_mk_inst(
              al_list(al_list(al_cat(p, al_str(d)), "ptr")),
              op,
              as,
              nullptr,
              nullptr,
              sexp(sexp("cap", "ffi"))
            );
          } else {
            return xa_be_leaf_rw_mk(al_cat(p, al_str(d)), ty, op, as);
          }
        }(), acc)
      );
    }
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_etm(auto p, auto env, auto tm) {
  if (al_eq(al_head(tm), al_sym("j"))) {
    return xa_air_mk_term(
      "jump",
      al_list(
        al_list(
          al_sym("blk-ref"),
          al_cat(p, al_str(al_nth(int64_t{1}, tm))),
          xa_be_leaf_rw_r17_eas(p, env, al_nth(int64_t{2}, tm), nullptr)
        )
      ),
      nullptr,
      nullptr
    );
  } else {
    return xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), al_cat(p, al_str(al_nth(int64_t{1}, tm)))),
        al_list(
          al_sym("blk-ref"),
          al_cat(p, al_str(al_nth(int64_t{2}, tm))),
          xa_be_leaf_rw_r17_eas(p, env, al_nth(int64_t{3}, tm), nullptr)
        ),
        al_list(
          al_sym("blk-ref"),
          al_cat(p, al_str(al_nth(int64_t{4}, tm))),
          xa_be_leaf_rw_r17_eas(p, env, al_nth(int64_t{5}, tm), nullptr)
        )
      ),
      nullptr,
      nullptr
    );
  }
}

/// Instantiate R17 template block parameter list `ps` under fresh prefix `p` (defaulting untyped params to `i64`).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_eps(auto p, auto ps, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto e = al_head(ps);
    return xa_be_leaf_rw_r17_eps(
      p,
      al_tail(ps),
      al_cons(al_if(al_is_pair(e), [&]() { return al_list(al_cat(p, al_str(al_head(e))), al_str(al_nth(int64_t{1}, e)), nullptr); }, [&]() { return al_list(al_cat(p, al_str(e)), "i64", nullptr); }), acc)
    );
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_ebs(auto p, auto env, auto bs, auto acc) {
  if (al_is_null(bs)) {
    return al_reverse(acc);
  } else {
    const auto b = al_head(bs);
    const auto at = al_if(al_is_pair(al_tail(al_tail(al_tail(al_tail(b))))), [&]() { return al_nth(int64_t{4}, b); }, [&]() { return nullptr; });
    return xa_be_leaf_rw_r17_ebs(
      p,
      env,
      al_tail(bs),
      al_cons(xa_be_leaf_rb_mk(
        al_cat(p, al_str(al_nth(int64_t{0}, b))),
        xa_be_leaf_rw_r17_eps(p, al_nth(int64_t{1}, b), nullptr),
        xa_be_leaf_rw_r17_eis(p, env, al_nth(int64_t{2}, b), nullptr),
        xa_be_leaf_rw_r17_etm(p, env, al_nth(int64_t{3}, b)),
        at
      ), acc)
    );
  }
}

/// Splice expanded blocks `(pre-extra pre-term new-blks jn jty bail-or-nil)` into block `bn` at `(pre . post)` for `dn`.
[[nodiscard]] AlVal xa_be_leaf_rw_r17_commit(auto ref, auto bn, auto b, auto pre, auto post, auto dn, auto pre_is, auto pre_tm, auto new_blks, auto jn, auto jty, auto bail) {
  const auto r1 = xa_be_leaf_rw_put_blk(
    ref,
    xa_be_leaf_rb_mk(
      bn,
      xa_be_leaf_rb_params(b),
      xa_append_fast(pre, pre_is),
      pre_tm,
      xa_be_leaf_rb_attrs(b)
    )
  );
  const auto pb = xa_be_leaf_rw_r17_put_bs(r1, new_blks, nullptr, nullptr);
  const auto r3 = xa_be_leaf_rw_put_blk(
    al_nth(int64_t{0}, pb),
    xa_be_leaf_rb_mk(
      jn,
      al_list(al_list(dn, jty, nullptr)),
      post,
      xa_be_leaf_rb_term(b),
      nullptr
    )
  );
  const auto r4 = xa_be_leaf_rw_excl_split(
    al_put(r3, "order", xa_be_leaf_rw_splice(
      al_get(r3, "order"),
      bn,
      xa_append_fast(al_cons(bn, al_nth(int64_t{1}, pb)), al_list(jn))
    )),
    bn,
    jn
  );
  return xa_be_leaf_rw_dirty(
    xa_be_leaf_rw_log(
      r4,
      al_list(
        al_sym("r17"),
        bn,
        jn,
        dn,
        xa_be_leaf_rw_r17_is_effs(pre_is, nullptr),
        al_nth(int64_t{2}, pb),
        bail
      )
    )
  );
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_put_bs(auto ref, auto bs, auto nms, auto effs) {
  if (al_is_null(bs)) {
    return al_list(ref, al_reverse(nms), al_reverse(effs));
  } else {
    const auto b = al_head(bs);
    return xa_be_leaf_rw_r17_put_bs(
      xa_be_leaf_rw_put_blk(ref, b),
      al_tail(bs),
      al_cons(xa_be_leaf_rb_name(b), nms),
      al_cons(al_cons(xa_be_leaf_rb_name(b), xa_be_leaf_rw_r17_is_effs(xa_be_leaf_rb_insts(b), nullptr)), effs)
    );
  }
}

/// Parse a flat-string R17 template `(pre-tpl tm-tpl blks-tpl)` on demand (zero static cons/GC-root bloat in `.data`/`.bss`).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_p(auto s, auto bp) {
  const auto xs = xa_std_parse_lisp(s);
  return al_list(al_nth(int64_t{0}, xs), al_nth(int64_t{1}, xs), al_nth(int64_t{2}, xs), bp);
}

/// Single-engine R17 template expansion: `(pre-tpl tm-tpl blks-tpl bail-p)` -> 1 shared `fresh`/`eis`/`ebs`/`commit`.
[[nodiscard]] AlVal xa_be_leaf_rw_r17_spec(auto ref, auto an, auto bn, auto rs, auto args, auto avs, auto pre) {
  const auto z0 = xa_be_leaf_iv_const(int64_t{0});
  const auto na = xa_list_len(args);
  const auto pse = "((pw vb a1)(pb >> pw 3)(pp i2p pb)(sw vb a2)(sv >>s sw 3)(ew vb a3)(ev >>s ew 3)";
  if (al_equal(rs, "rt_ffi_crc32c") &&
    (na == int64_t{3}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{1}, avs)))) {
    const auto bp = al_and(
      (xa_be_leaf_iv_hi(al_nth(int64_t{1}, avs)) > int64_t{2048}),
      [&]() -> AlVal {
        return al_and(
          (!(al_has(xa_be_leaf_rw_touched(ref), bn))),
          [&]() -> AlVal {
            return xa_be_leaf_rw_r9g_pre_ok_p(ref, an, bn, pre);
          }
        );
      }
    );
    return xa_be_leaf_rw_r17_p(
      al_cat("((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(tb hc (dt __leaf_crc32c_t0))", (al_truthy(bp) ? "(g u<= nv 32))(b g h (0 4294967295) _bl nil)" : ")(j h (0 4294967295))"), "((h (i c)((lc < i nv))(b lc b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(xr ^ c bz)(ix & xr 255)(t3 ld32 tb ix 4 11)(tz z64 t3)(cs >> c 8)(c1 ^ cs tz)(i1 + i 1))(j h (i1 c1)))(d nil((fx ^ c 4294967295)(fa & fx 4294967295)(fs << fa 3)(f fw fs))(j _j (f))))"),
      bp
    );
  } else if (al_equal(rs, "rt_ffi_find_byte") &&
    (na == int64_t{5}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{2}, avs))) &&
    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{1}, avs), int64_t{0}, xa_be_leaf_iv_smax())) &&
    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{3}, avs), int64_t{0}, int64_t{2040})) &&
    al_truthy(xa_be_leaf_rw_r17_le_dom_p(
      ref,
      an,
      bn,
      al_nth(int64_t{2}, args),
      al_nth(int64_t{3}, args)
    ))) {
    return xa_be_leaf_rw_r17_p(
      al_cat(pse, "(bw vb a4)(bv >>s bw 3)(rp * bv km01)(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(x ^ w rp)(x1 - x km01)(nx ~ x)(m0 & x1 nx)(m & m0 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(ce == bz bv))(b ce h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((m1 hc -1))(j _j (m1))))"),
      nullptr
    );
  } else if (al_equal(rs, "rt_ffi_memeq") &&
    (na == int64_t{6}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(
      al_nth(int64_t{0}, avs),
      al_nth(int64_t{1}, avs),
      al_nth(int64_t{4}, avs)
    )) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(
      al_nth(int64_t{2}, avs),
      al_nth(int64_t{3}, avs),
      al_nth(int64_t{4}, avs)
    ))) {
    return xa_be_leaf_rw_r17_p(
      "((w1 vb a1)(b1 >> w1 3)(o1 vb a2)(v1 >>s o1 3)(q1 + b1 v1)(p1 i2p q1)(w2 vb a3)(b2 >> w2 3)(o2 vb a4)(v2 >>s o2 3)(q2 + b2 v2)(p2 i2p q2)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((u1 ld64 p1 i)(u2 ld64 p2 i)(ce == u1 u2))(b ce sn nil nq nil))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil eq nil))(tb nil((x1 ld8 p1 ti)(z1 z64 x1)(x2 ld8 p2 ti)(z2 z64 x2)(cb == z1 z2))(b cb tn nil nq nil))(tn nil((t1 + ti 1))(j th (t1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))",
      nullptr
    );
  } else if (al_equal(rs, "rt_ffi_memset") &&
    (na == int64_t{4}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{2}, avs))) &&
    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{1}, avs), int64_t{0}, int64_t{2040}))) {
    return xa_be_leaf_rw_r17_p(
      "((dw vb a1)(db >> dw 3)(dp i2p db)(bw vb a2)(bv >>s bw 3)(b8 t8 bv)(rp * bv km01)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((nil st64 dp i rp)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (a3)))(tb nil((nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))",
      nullptr
    );
  } else if ((al_equal(rs, "rt_ffi_memcpy") &&
      (na == int64_t{4}) &&
      al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{2}, avs))) &&
      al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{1}, avs), z0, al_nth(int64_t{2}, avs)))) ||
    (al_equal(rs, "rt_ffi_copy_at") &&
      (na == int64_t{6}) &&
      al_truthy(xa_be_leaf_rw_r17_span_ok_p(
        al_nth(int64_t{0}, avs),
        al_nth(int64_t{1}, avs),
        al_nth(int64_t{4}, avs)
      )) &&
      al_truthy(xa_be_leaf_rw_r17_span_ok_p(
        al_nth(int64_t{2}, avs),
        al_nth(int64_t{3}, avs),
        al_nth(int64_t{4}, avs)
      )))) {
    const auto cat_p = (na == int64_t{6});
    return xa_be_leaf_rw_r17_p(
      al_cat((al_truthy(cat_p) ? "((dw vb a1)(db >> dw 3)(do vb a2)(dv >>s do 3)(da + db dv)(dp i2p da)(sw vb a3)(sb >> sw 3)(so vb a4)(sv >>s so 3)(sa + sb sv)(sp i2p sa)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))" : "((dw vb a1)(db >> dw 3)(dp i2p db)(sw vb a2)(sb >> sw 3)(sp i2p sb)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))"), "(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 sp i)(nil st64 dp i w)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (", (al_truthy(cat_p) ? "a5" : "a3"), ")))(tb nil((b8 ld8 sp ti)(nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))"),
      nullptr
    );
  } else {
    return xa_be_leaf_rw_r17_spec_b(ref, an, bn, rs, args, avs, pse);
  }
}

/// Generate one XXH64 stripe round (`m-p = nil`) or lane-merge round (`m-p = t`) template string for lane `j`.
[[nodiscard]] AlVal xa_be_leaf_rw_r17_xxh_s(auto m_p, auto j, auto a) {
  const auto k = al_str(j);
  if (al_truthy(m_p)) {
    return al_cat("(t", k, " * v", k, " kp2)(u", k, "c rol t", k, " 31)(u", k, " * u", k, "c kp1)(x", k, " ^ ", a, " u", k, ")(y", k, " * x", k, " kp1)(z", k, " + y", k, " kp4)");
  } else {
    return al_cat("(w", k, " ld64 pp si 1 ", al_str(a), ")(m", k, " * w", k, " kp2)(q", k, " + v", k, " m", k, ")(r", k, " rol q", k, " 31)(n", k, " * r", k, " kp1)");
  }
}

/// Exact upstream XXH64 R17 template (`rt_ffi_xxh64`, 4-lane stripe + 8/4/1 tail + avalanche).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_xxh64(auto raw_seed_p) {
  return xa_be_leaf_rw_r17_p(
    al_cat((al_truthy(raw_seed_p) ? "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3))(j kj (a3))(" : "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(kw vb a3)(kt & kw 7)(kf == kt 0))(b kf kfx nil kcl nil)((kfx nil((k0 >>s kw 3))(j kj (k0)))(kcl nil((k1 crti (sym rt_w1d_val_to_low_u64) a3))(j kj (k1))(\"cold\"))"), "(kj (kv)((g32 >= nv 32))(b g32 s0 nil sm nil))(s0 nil((v1a + kv kp1)(v10 + v1a kp2)(v20 + kv kp2)(v40 - kv kp1)(l32 - nv 32))(j sl (0 v10 v20 kv v40)))(sl (si v1 v2 v3 v4)((sc <= si l32))(b sc sb nil sd nil))(sb nil(", xa_be_leaf_rw_r17_xxh_s(nullptr, int64_t{1}, int64_t{0}), xa_be_leaf_rw_r17_xxh_s(nullptr, int64_t{2}, int64_t{8}), xa_be_leaf_rw_r17_xxh_s(nullptr, int64_t{3}, int64_t{16}), xa_be_leaf_rw_r17_xxh_s(nullptr, int64_t{4}, int64_t{24}), "(si2 + si 32))(j sl (si2 n1 n2 n3 n4)))(sd nil((c1 rol v1 1)(c2 rol v2 7)(c3 rol v3 12)(c4 rol v4 18)(h0a + c1 c2)(h0b + c3 c4)(h00 + h0a h0b)", xa_be_leaf_rw_r17_xxh_s(true, int64_t{1}, "h00"), xa_be_leaf_rw_r17_xxh_s(true, int64_t{2}, "z1"), xa_be_leaf_rw_r17_xxh_s(true, int64_t{3}, "z2"), xa_be_leaf_rw_r17_xxh_s(true, int64_t{4}, "z3"), ")(j ta (si z4)))(sm nil((hs + kv kp5))(j ta (0 hs)))(ta (ti h0)((h1 + h0 nv)(l8 - nv 8))(j t8h (ti h1)))(t8h (i8 h8)((c8 <= i8 l8))(b c8 t8b nil t4 nil))(t8b nil((w8 ld64 pp i8)(p8 * w8 kp2)(q8 rol p8 31)(k8 * q8 kp1)(x8 ^ h8 k8)(d8 rol x8 27)(e8 * d8 kp1)(h8n + e8 kp4)(i8n + i8 8))(j t8h (i8n h8n)))(t4 nil((l4 - nv 4)(c40 <= i8 l4))(b c40 t4b nil t1h (i8 h8)))(t4b nil((w40 ld32 pp i8)(w4z z64 w40)(k4 * w4z kp1)(x40 ^ h8 k4)(d4 rol x40 23)(e4 * d4 kp2)(h4n + e4 kp3)(i4n + i8 4))(j t1h (i4n h4n)))(t1h (i1 h1a)((c10 < i1 nv))(b c10 t1b nil av nil))(t1b nil((b10 ld8 pp i1)(b1z z64 b10)(k10 * b1z kp5)(x10 ^ h1a k10)(d1 rol x10 11)(h1n * d1 kp1)(i1n + i1 1))(j t1h (i1n h1n)))(av nil((av1 >> h1a 33)(av2 ^ h1a av1)(av3 * av2 kp2)(av4 >> av3 29)(av5 ^ av3 av4)(av6 * av5 kp3)(av7 >> av6 32)(hf ^ av6 av7)(rv crt (sym rt_w1d_u64_to_val) hf))(j _j (rv))))"),
    nullptr
  );
}

/// R17 template builder for LEB128/ZigZag read (`zz-p = nil/t`) and write (`zz-p = nil/t`).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_read_leb(auto zz_p, auto pse) {
  return xa_be_leaf_rw_r17_p(
    al_cat(pse, "(ow vb a4)(ob >> ow 3)(fw vb a5)(fv >>s fw 3)(oa + ob fv)(op i2p oa)(ce >= sv ev))(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((b0 ld8 pp sv)(z0 z64 b0)(c0 < z0 128)(p1 + sv 1))(b c0 st (z0 p1) lp0 nil))(lp0 nil((q0 & z0 127))(j lh (p1 q0 7)))(lh (p ac sh)((cs < sh 63))(b cs lb nil b9c nil))(lb nil((cp >= p ev))(b cp er nil lb2 nil))(lb2 nil((bi ld8 pp p)(bz z64 bi)(p2 + p 1)(bm & bz 127)(bs << bm sh)(q2 bor ac bs)(hi & bz 128)(cd == hi 0)(sh2 + sh 7))(b cd st (q2 p2) lh (p2 q2 sh2)))(b9c nil((cp9 >= p ev))(b cp9 er nil b9 nil))(b9 nil((b98 ld8 pp p)(b9z z64 b98)(ov9 u> b9z 1)(b9s << b9z 63)(q9 bor ac b9s)(p9 + p 1))(b ov9 er nil st (q9 p9)))", (al_truthy(zz_p) ? "(st (rv0 rp)((zs >> rv0 1)(za & rv0 1)(zn neg za)(zv ^ zs zn)(nil st64m op 0 zv)(rs << rp 3)(rw fw rs))(j _j (rw))))" : "(st (rv0 rp)((nil st64m op 0 rv0)(rs << rp 3)(rw fw rs))(j _j (rw))))")),
    nullptr
  );
}

/// Build R17 LEB128/ZigZag write template string (`zz-p` = zigzag, `raw-u-p` = untagged `raw-u64-mod` input).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_write_leb(auto zz_p, auto raw_u_p, auto pse) {
  return xa_be_leaf_rw_r17_p(
    al_cat(pse, [&]() -> AlVal {
      if (al_truthy(zz_p)) {
        return "(vw vb a4)(vs >>s vw 3)(vl << vs 1)(vr >>s vs 63)(u0 ^ vl vr)(ce >= sv ev))";
      } else if (al_truthy(raw_u_p)) {
        return "(u0 + a4 0)(ce >= sv ev))";
      } else {
        return "(vw vb a4)(u0 >> vw 3)(ce >= sv ev))";
      }
    }(), "(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((c1 u< u0 128))(b c1 f1 nil ch (u0 1)))(f1 nil((b0 t8 u0)(nil st8 pp sv b0)(p1 + sv 1)(s1 << p1 3)(w1 fw s1))(j _j (w1)))(ch (tt nd)((ct u>= tt 128))(b ct cb nil ck nil))(cb nil((t2 >> tt 7)(n2 + nd 1))(j ch (t2 n2)))(ck nil((pe + sv nd)(ov > pe ev))(b ov er nil wh (sv u0)))(wh (wp wv)((cw2 u>= wv 128))(b cw2 wb nil wd nil))(wb nil((wm & wv 127)(wo bor wm 128)(w8 t8 wo)(nil st8 pp wp w8)(wp2 + wp 1)(wv2 >> wv 7))(j wh (wp2 wv2)))(wd nil((wf8 t8 wv)(nil st8 pp wp wf8)(wpf + wp 1)(ws << wpf 3)(ww fw ws))(j _j (ww))))"),
    nullptr
  );
}

/// Second half of R17 specs (XXH64, JSON WS/special SWAR, `.rodata` span_eq, LEB128/ZigZag read/write).
[[nodiscard]] AlVal xa_be_leaf_rw_r17_spec_b(auto ref, auto an, auto bn, auto rs, auto args, auto avs, auto pse) {
  const auto z0 = xa_be_leaf_iv_const(int64_t{0});
  const auto na = xa_list_len(args);
  if (al_equal(rs, "rt_ffi_xxh64") &&
    (na == int64_t{4}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{1}, avs)))) {
    const auto sn = xa_be_leaf_rw_vname(al_nth(int64_t{3}, args));
    const auto stg = al_if(al_truthy(sn), [&]() { return al_get(al_get(ref, "tags"), sn); }, [&]() { return nullptr; });
    const auto raw_p = al_and(
      sn,
      [&]() -> AlVal {
        return (al_equal(xa_be_leaf_rw_ty(ref, sn), "i64") && al_equal(stg, "raw-u64-mod"));
      }
    );
    const auto ok = al_or(
      raw_p,
      [&]() -> AlVal {
        return al_or(
          al_and(
            al_is_vec(al_nth(int64_t{2}, avs)),
            [&]() -> AlVal {
              return xa_be_leaf_iv_z(al_nth(int64_t{2}, avs));
            }
          ),
          [&]() -> AlVal {
            return (al_equal(stg, "tagged-60-unsigned") || al_equal(stg, "tagged-61-signed"));
          }
        );
      }
    );
    if (al_truthy(ok)) {
      return xa_be_leaf_rw_r17_xxh64(raw_p);
    } else {
      return nullptr;
    }
  } else if (al_equal(rs, "rt_ffi_skip_json_ws") &&
    (na == int64_t{4}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{2}, avs))) &&
    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{1}, avs), int64_t{0}, xa_be_leaf_iv_smax())) &&
    al_truthy(xa_be_leaf_rw_r17_le_dom_p(
      ref,
      an,
      bn,
      al_nth(int64_t{2}, args),
      al_nth(int64_t{3}, args)
    ))) {
    return xa_be_leaf_rw_r17_p(
      al_cat(pse, ")(j h (sv))((h (i)((c < i ev))(b c b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(cg > bz 32))(b cg d nil b2 nil))(b2 nil((sh >> 4294977024 bz)(m & sh 1)(cw != m 0)(i1 + i 1))(b cw h (i1) d nil))(d nil((fs << i 3)(f fw fs))(j _j (f))))"),
      nullptr
    );
  } else if (al_equal(rs, "rt_ffi_find_json_special") &&
    (na == int64_t{4}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{2}, avs))) &&
    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{1}, avs), int64_t{0}, xa_be_leaf_iv_smax())) &&
    al_truthy(xa_be_leaf_rw_r17_le_dom_p(
      ref,
      an,
      bn,
      al_nth(int64_t{2}, args),
      al_nth(int64_t{3}, args)
    ))) {
    return xa_be_leaf_rw_r17_p(
      al_cat(pse, "(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(q ^ w 2459565876494606882)(b ^ w 6655295901103053916)(w0 - w 2314885530818453536)(lo bor w w0)(q1 - q km01)(nq ~ q)(mq & q1 nq)(b1 - b km01)(nb ~ b)(mb & b1 nb)(m0 bor mq mb)(m1 bor lo m0)(m & m1 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(bd - bz 32)(s1 u> bd 95))(b s1 h2 nil tb2 nil))(tb2 nil((s3 == bz 34))(b s3 h2 nil tb3 nil))(tb3 nil((s4 == bz 92))(b s4 h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((es << ev 3)(ew2 fw es))(j _j (ew2))))"),
      nullptr
    );
  } else if (al_equal(rs, "rt_ffi_span_eq") && (na == int64_t{4})) {
    const auto ro = al_get(ref, "ro");
    const auto hi = al_if(al_is_map(ro), [&]() { return xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(al_nth(int64_t{3}, args)), "h.const"); }, [&]() { return nullptr; });
    const auto a0 = al_if((al_truthy(hi) && al_equal(xa_be_leaf_rw_dty(hi), "val")), [&]() { return xa_be_leaf_rw_arg(hi, int64_t{0}); }, [&]() { return nullptr; });
    const auto re = [&]() -> AlVal {
      if (al_is_pair(a0) &&
        al_eq(al_head(a0), al_sym("imm-data")) &&
        al_has(ro, al_str(al_nth(int64_t{1}, a0)))) {
        return al_get(ro, al_str(al_nth(int64_t{1}, a0)));
      } else {
        return nullptr;
      }
    }();
    const auto sl = al_if((al_truthy(re) && al_eq(al_head(re), al_sym("str"))), [&]() { return al_nth(int64_t{1}, re); }, [&]() { return nullptr; });
    if (al_truthy(sl) &&
      al_truthy(xa_be_leaf_rw_r17_span_ok_p(
        al_nth(int64_t{0}, avs),
        al_nth(int64_t{1}, avs),
        xa_be_leaf_iv_const((sl * int64_t{8}))
      ))) {
      return xa_be_leaf_rw_r17_p(
        al_cat("((pw vb a1)(pb >> pw 3)(ow vb a2)(ov >>s ow 3)(pa + pb ov)(pp i2p pa))(j h (0))((h (i)((c < i ", al_str(sl), "))(b c b nil eq nil))(b nil((x1 ld8 pp i)(z1 z64 x1)(x2 ld8 a3 i 1 14)(z2 z64 x2)(ce == z1 z2))(b ce n nil nq nil))(n nil((i1 + i 1))(j h (i1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))"),
        nullptr
      );
    } else {
      return nullptr;
    }
  } else if ((al_equal(rs, "rt_ffi_read_leb128_to") || al_equal(rs, "rt_ffi_read_zigzag_to")) &&
    (na == int64_t{6}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{2}, avs))) &&
    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{1}, avs), int64_t{0}, xa_be_leaf_iv_smax())) &&
    al_truthy(xa_be_leaf_rw_r17_le_dom_p(
      ref,
      an,
      bn,
      al_nth(int64_t{2}, args),
      al_nth(int64_t{3}, args)
    )) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(
      al_nth(int64_t{3}, avs),
      al_nth(int64_t{4}, avs),
      xa_be_leaf_iv_const(int64_t{64})
    ))) {
    return xa_be_leaf_rw_r17_read_leb(al_equal(rs, "rt_ffi_read_zigzag_to"), pse);
  } else if ((al_equal(rs, "rt_ffi_write_leb128") || al_equal(rs, "rt_ffi_write_zigzag")) &&
    (na == int64_t{5}) &&
    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(int64_t{0}, avs), z0, al_nth(int64_t{2}, avs))) &&
    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{1}, avs), int64_t{0}, xa_be_leaf_iv_smax())) &&
    al_truthy(xa_be_leaf_rw_r17_le_dom_p(
      ref,
      an,
      bn,
      al_nth(int64_t{2}, args),
      al_nth(int64_t{3}, args)
    ))) {
    const auto zz_p = al_equal(rs, "rt_ffi_write_zigzag");
    const auto vn = xa_be_leaf_rw_vname(al_nth(int64_t{4}, args));
    const auto raw_p = al_and(
      (!al_truthy(zz_p)),
      [&]() -> AlVal {
        return al_and(
          vn,
          [&]() -> AlVal {
            return (al_equal(xa_be_leaf_rw_ty(ref, vn), "i64") &&
              al_equal(al_get(al_get(ref, "tags"), vn), "raw-u64-mod"));
          }
        );
      }
    );
    const auto vok = [&]() -> AlVal {
      if (al_truthy(zz_p)) {
        return al_and(
          al_is_vec(al_nth(int64_t{3}, avs)),
          [&]() -> AlVal {
            return xa_be_leaf_iv_z(al_nth(int64_t{3}, avs));
          }
        );
      } else if (al_truthy(raw_p)) {
        return true;
      } else {
        return xa_be_leaf_rw_r17_fix_in_p(al_nth(int64_t{3}, avs), int64_t{0}, xa_be_leaf_iv_smax());
      }
    }();
    if (al_truthy(vok)) {
      return xa_be_leaf_rw_r17_write_leb(zz_p, raw_p, pse);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when `so <= eo` is proven at block `bn` by intervals or a strictly dominating single-entry compare edge.
[[nodiscard]] AlVal xa_be_leaf_rw_r17_le_dom_p(auto ref, auto an, auto bn, auto so, auto eo) {
  return al_or(
    (xa_be_leaf_iv_hi(xa_be_leaf_rw_av(an, bn, so)) <= xa_be_leaf_iv_lo(xa_be_leaf_rw_av(an, bn, eo))),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto bi = xa_be_leaf_iv_bidx(an, bn);
        const auto cfg = al_get(an, "cfg");
        const auto sk = al_if((al_is_pair(so) && al_eq(al_head(so), al_sym("var"))), [&]() { return xa_be_leaf_iv_ckey(al_get(an, "cfg"), al_nth(int64_t{1}, so)); }, [&]() { return nullptr; });
        const auto ek = al_if((al_is_pair(eo) && al_eq(al_head(eo), al_sym("var"))), [&]() { return xa_be_leaf_iv_ckey(al_get(an, "cfg"), al_nth(int64_t{1}, eo)); }, [&]() { return nullptr; });
        return al_and(
          bi,
          [&]() -> AlVal {
            return al_and(
              sk,
              [&]() -> AlVal {
                return al_and(
                  ek,
                  [&]() -> AlVal {
                    return xa_be_leaf_rw_r17_le_walk(
                      ref,
                      cfg,
                      al_get(an, "idom"),
                      bi,
                      sk,
                      ek,
                      al_get(ref, "order")
                    );
                  }
                );
              }
            );
          }
        );
      }();
    }
  );
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_le_walk(auto ref, auto cfg, auto idom, auto bi, auto sk, auto ek, auto ns) {
  if (al_is_null(ns)) {
    return nullptr;
  } else {
    const auto pn = al_head(ns);
    const auto b = xa_be_leaf_rw_blk(ref, pn);
    const auto ta = al_if((al_truthy(b) && al_equal(xa_be_leaf_rw_top(b), "br")), [&]() { return xa_air_term_args(xa_be_leaf_rb_term(b)); }, [&]() { return nullptr; });
    const auto ci = al_if(al_truthy(ta), [&]() { return xa_be_leaf_rw_dinst(ref, xa_be_leaf_rw_vname(al_head(ta))); }, [&]() { return nullptr; });
    const auto op = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_op(ci); }, [&]() { return ""; });
    const auto a0 = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{0})); }, [&]() { return nullptr; });
    const auto a1 = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, int64_t{1})); }, [&]() { return nullptr; });
    const auto k0 = al_if(al_truthy(a0), [&]() { return xa_be_leaf_iv_ckey(cfg, a0); }, [&]() { return nullptr; });
    const auto k1 = al_if(al_truthy(a1), [&]() { return xa_be_leaf_iv_ckey(cfg, a1); }, [&]() { return nullptr; });
    const auto lt_p = (al_equal(op, "l.lt") || al_equal(op, "l.le"));
    const auto gt_p = (al_equal(op, "l.gt") || al_equal(op, "l.ge"));
    const auto slot = [&]() -> AlVal {
      if (al_equal(k0, sk) && al_equal(k1, ek)) {
        if (al_truthy(lt_p)) {
          return int64_t{1};
        } else if (al_truthy(gt_p)) {
          return int64_t{2};
        } else {
          return int64_t{0};
        }
      } else if (al_equal(k0, ek) && al_equal(k1, sk)) {
        if (al_truthy(gt_p)) {
          return int64_t{1};
        } else if (al_truthy(lt_p)) {
          return int64_t{2};
        } else {
          return int64_t{0};
        }
      } else {
        return int64_t{0};
      }
    }();
    const auto tn = al_if((slot > int64_t{0}), [&]() { return al_nth(int64_t{1}, al_nth(slot, ta)); }, [&]() { return nullptr; });
    const auto tbi = al_if(al_truthy(tn), [&]() { return al_get(al_get(cfg, "bidx"), tn); }, [&]() { return nullptr; });
    if (al_truthy(tbi) &&
      al_truthy(xa_be_leaf_rw_single_entry_p(ref, tn, pn, slot)) &&
      al_truthy(xa_be_leaf_iv_dom_p(idom, tbi, bi))) {
      return true;
    } else {
      return xa_be_leaf_rw_r17_le_walk(ref, cfg, idom, bi, sk, ek, al_tail(ns));
    }
  }
}

/// True when runtime symbol `rs` is one of the 14 pure borrowed-slice FFI routines expanded by R17.
[[nodiscard]] AlVal xa_be_leaf_rw_r17_sym_p(auto rs) {
  return al_and(
    al_is_str(rs),
    [&]() -> AlVal {
      return al_and(
        (al_len(rs) >= int64_t{12}),
        [&]() -> AlVal {
          return al_and(
            al_string_eq_at(rs, int64_t{0}, "rt_ffi_"),
            [&]() -> AlVal {
              return xa_set_has(
                rs,
                " rt_ffi_crc32c rt_ffi_find_byte rt_ffi_memeq rt_ffi_memset rt_ffi_memcpy rt_ffi_copy_at rt_ffi_xxh64 rt_ffi_skip_json_ws rt_ffi_find_json_special rt_ffi_span_eq rt_ffi_read_leb128_to rt_ffi_read_zigzag_to rt_ffi_write_leb128 rt_ffi_write_zigzag "
              );
            }
          );
        }
      );
    }
  );
}

/// (R17) Checked borrowed-slice FFI call expansion for `dn = (call.rt (sym rt_ffi_*) ...)`.
[[nodiscard]] AlVal xa_be_leaf_rw_r17(auto ref, auto dn) {
  const auto d = xa_be_leaf_rw_def(ref, dn);
  const auto bn = al_if((al_truthy(d) && (!(al_eq(al_tail(d), al_sym("param"))))), [&]() { return al_head(d); }, [&]() { return nullptr; });
  const auto ci = al_if(al_truthy(bn), [&]() { return al_tail(d); }, [&]() { return nullptr; });
  const auto rs = al_if(al_truthy(ci), [&]() { return xa_be_leaf_rw_rt_sym(ci); }, [&]() { return ""; });
  const auto args = al_if(al_truthy(ci), [&]() { return xa_air_inst_args(ci); }, [&]() { return nullptr; });
  const auto cap_ok = xa_air_cap_allowed_p(
    xa_air_cap_bit("ffi"),
    [&]() -> AlVal {
      const auto c = al_get(ref, "caps");
      if (al_is_null(c)) {
        return int64_t{0};
      } else {
        return c;
      }
    }()
  );
  if (!(al_truthy(cap_ok) &&
    al_truthy(xa_be_leaf_rw_r17_sym_p(rs)) &&
    ((!(al_equal(rs, "rt_ffi_crc32c"))) || al_truthy(al_get(ref, "crc-ok"))))) {
    return al_sym("fail");
  } else {
    const auto ra = xa_be_leaf_rw_an(ref);
    const auto ref1 = al_head(ra);
    const auto an = al_tail(ra);
    const auto b = xa_be_leaf_rw_blk(ref1, bn);
    const auto sp = al_if((al_truthy(b) && (!(al_eq(an, al_sym("fail"))))), [&]() { return xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(b), ci, nullptr); }, [&]() { return nullptr; });
    const auto spec = [&]() -> AlVal {
      if (al_truthy(sp)) {
        return xa_be_leaf_rw_r17_spec(
          ref1,
          an,
          bn,
          rs,
          args,
          xa_be_leaf_rw_r17_avs(ref1, an, bn, al_tail(args), nullptr),
          al_head(sp)
        );
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(spec)) {
      return al_sym("fail");
    } else {
      const auto fr = xa_be_leaf_rw_fresh(ref1, al_cat(dn, "_r"));
      const auto p = al_head(fr);
      const auto r0 = [&]() -> AlVal {
        if (al_equal(rs, "rt_ffi_crc32c")) {
          const auto ro0 = al_get(al_tail(fr), "ro");
          return al_put(al_tail(fr), "ro", al_put(al_if(al_is_map(ro0), [&]() { return ro0; }, [&]() { return AlMap{}; }), "__leaf_crc32c_t0", sexp(al_sym("i32v"), int64_t{256}, nullptr)));
        } else {
          return al_tail(fr);
        }
      }();
      const auto env = xa_be_leaf_rw_r17_env(
        sexp(al_sym("a1"), al_sym("a2"), al_sym("a3"), al_sym("a4"), al_sym("a5")),
        al_tail(args),
        AlMap{}
      );
      const auto pre_is = xa_be_leaf_rw_r17_eis(p, env, al_nth(int64_t{0}, spec), nullptr);
      const auto pre_tm = xa_be_leaf_rw_r17_etm(p, env, al_nth(int64_t{1}, spec));
      const auto bs0 = xa_be_leaf_rw_r17_ebs(p, env, al_nth(int64_t{2}, spec), nullptr);
      const auto bp = al_nth(int64_t{3}, spec);
      const auto blks = [&]() -> AlVal {
        if (al_truthy(bp)) {
          return al_cons(xa_be_leaf_rb_mk(
            al_cat(p, "_bl"),
            nullptr,
            nullptr,
            xa_be_leaf_rw_bail_term(),
            sexp("cold")
          ), bs0);
        } else {
          return bs0;
        }
      }();
      return xa_be_leaf_rw_r17_commit(
        r0,
        bn,
        b,
        al_head(sp),
        al_tail(al_tail(sp)),
        dn,
        pre_is,
        pre_tm,
        blks,
        al_cat(p, "_j"),
        "val",
        al_if(al_truthy(bp), [&]() { return al_cat(p, "_bl"); }, [&]() { return nullptr; })
      );
    }
  }
}

[[nodiscard]] AlVal xa_be_leaf_rw_r17_env(auto ks, auto xs, auto m) {
  if (al_is_null(ks) || al_is_null(xs)) {
    return m;
  } else {
    return xa_be_leaf_rw_r17_env(al_tail(ks), al_tail(xs), al_put(m, al_head(ks), al_head(xs)));
  }
}

