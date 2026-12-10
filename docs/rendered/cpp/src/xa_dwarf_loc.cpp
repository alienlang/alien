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

using AlMap = std::unordered_map<AlVal, AlVal>;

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

[[nodiscard]] AlVal xa_dwl_any_f64_p(auto tys);
[[nodiscard]] AlVal xa_dwl_params_loop(auto ps, auto acc);
[[nodiscard]] AlVal xa_dwl_eff_pfx(auto s, auto i, auto end);
[[nodiscard]] AlVal xa_dwl_eff_op(auto s, auto i, auto end, auto rex);
[[nodiscard]] AlVal xa_dwl_eff_0f(auto s, auto i, auto end, auto rex);
[[nodiscard]] AlVal xa_dwl_not(auto x, auto a64);

/// Name of one parameter spec (a symbol, or `(name type ...)`), or nil for `&`-markers and destructuring patterns.
[[nodiscard]] AlVal xa_dwl_param_name(auto p) {
  if (al_is_sym(p)) {
    const auto n = al_str(p);
    if ((al_len(n) == int64_t{0}) || (al_at_c<0>(n) == int64_t{38})) {
      return nullptr;
    } else {
      return n;
    }
  } else if (al_is_pair(p) && al_is_sym(al_head(p))) {
    return xa_dwl_param_name(al_head(p));
  } else {
    return nullptr;
  }
}

/// True when a type-table parameter type is an FP/SIMD type (passed in xmm/v0..v7 rather than GPRs; aliases are
/// already resolved there; a refinement keeps the base type at its head).
[[nodiscard]] AlVal xa_dwl_f64_type_p(auto ty) {
  if (al_is_str(ty)) {
    return (al_equal(ty, "f64") ||
      al_equal(ty, "f32") ||
      al_equal(ty, "f64x2") ||
      al_equal(ty, "f32x4") ||
      al_equal(ty, "i64x2") ||
      al_equal(ty, "i32x4") ||
      al_equal(ty, "i16x8") ||
      al_equal(ty, "i8x16"));
  } else if (al_is_sym(ty)) {
    return xa_dwl_f64_type_p(al_str(ty));
  } else if (al_is_pair(ty)) {
    return xa_dwl_f64_type_p(al_head(ty));
  } else {
    return nullptr;
  }
}

/// True when function `name` has an `f64` parameter according to the type table `ftypes` (name -> `(ptypes . rtype)`).
[[nodiscard]] AlVal xa_dwl_f64_fn_p(auto name, auto ftypes) {
  const auto hit = al_if(al_is_null(ftypes), [&]() { return nullptr; }, [&]() { return xa_sb_get(name, ftypes); });
  return al_and(
    al_is_pair(hit),
    [&]() -> AlVal {
      return al_and(
        al_is_pair(al_tail(hit)),
        [&]() -> AlVal {
          return xa_dwl_any_f64_p(al_head(al_tail(hit)));
        }
      );
    }
  );
}

/// True when a parameter type list holds an `f64`.
[[nodiscard]] AlVal xa_dwl_any_f64_p(auto tys) {
  if (!al_is_pair(tys)) {
    return nullptr;
  } else if (al_truthy(xa_dwl_f64_type_p(al_head(tys)))) {
    return true;
  } else {
    return xa_dwl_any_f64_p(al_tail(tys));
  }
}

/// Parameter names of the function table entry `rec`, or nil (none, or not describable).
[[nodiscard]] AlVal xa_dwl_params(auto rec) {
  if (al_is_pair(rec) && al_is_pair(al_tail(rec)) && al_is_pair(al_tail(al_tail(rec)))) {
    return xa_dwl_params_loop(al_nth(int64_t{2}, rec), nullptr);
  } else {
    return nullptr;
  }
}

/// Collect the names of the parameter specs `ps`; nil as soon as one cannot be described.
[[nodiscard]] AlVal xa_dwl_params_loop(auto ps, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else if (!al_is_pair(ps)) {
    return nullptr;
  } else {
    const auto n = xa_dwl_param_name(al_head(ps));
    if (al_is_null(n)) {
      return nullptr;
    } else {
      return xa_dwl_params_loop(al_tail(ps), al_cons(n, acc));
    }
  }
}

/// Mask of the x86-64 registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are
/// preserved, r12, r13, rbp and rsp pinned).
[[nodiscard]] AlVal xa_dwl_call_mask() {
  return int64_t{4039};
}

/// Mask of the AArch64 registers a call may change: x0..x18, x26, x27 and x30 (x19..x25, x28 and x29 survive calls).
[[nodiscard]] AlVal xa_dwl_call_mask_a64() {
  return int64_t{1275592703};
}

/// Bit of hardware register `r`.
[[nodiscard]] AlVal xa_dwl_bit(auto r) {
  return al_shl(int64_t{1}, r);
}

/// Bit of AArch64 GPR `r` (0 for xzr/sp = 31).
[[nodiscard]] AlVal xa_dwl_a64_bit(auto r) {
  if ((r < int64_t{0}) || (r >= int64_t{31})) {
    return int64_t{0};
  } else {
    return al_shl(int64_t{1}, r);
  }
}

/// Write-mask effect for a single AArch64 destination GPR `r` (xzr/sp writes no tracked register).
[[nodiscard]] AlVal xa_dwl_a64_w1(auto r) {
  return al_list(int64_t{1}, xa_dwl_a64_bit(r));
}

/// ModRM reg field extended by REX.R.
[[nodiscard]] AlVal xa_dwl_reg(auto m, auto rex) {
  return ((al_shr(m, int64_t{3}) & int64_t{7}) | (((rex & int64_t{4}) == int64_t{0}) ? int64_t{0} : int64_t{8}));
}

/// ModRM rm field extended by REX.B.
[[nodiscard]] AlVal xa_dwl_rm(auto m, auto rex) {
  return ((m & int64_t{7}) | (((rex & int64_t{1}) == int64_t{0}) ? int64_t{0} : int64_t{8}));
}

/// Register in the low three opcode bits, extended by REX.B.
[[nodiscard]] AlVal xa_dwl_opreg(auto op, auto rex) {
  return ((op & int64_t{7}) | (((rex & int64_t{1}) == int64_t{0}) ? int64_t{0} : int64_t{8}));
}

/// Write effect on the rm operand: its register when the operand is a register (mod 3), nothing for memory.
[[nodiscard]] AlVal xa_dwl_rm_write(auto m, auto rex) {
  return al_list(
    int64_t{1},
    al_if((al_shr(m, int64_t{6}) == int64_t{3}), [&]() { return xa_dwl_bit(xa_dwl_rm(m, rex)); }, [&]() { return int64_t{0}; })
  );
}

/// Effect of the instruction `[i, end)` of `s` (decoded length known).
[[nodiscard]] AlVal xa_dwl_effect(auto s, auto i, auto end) {
  return xa_dwl_eff_pfx(s, i, end);
}

/// Skip legacy prefixes, then a REX byte, and classify the opcode.
[[nodiscard]] AlVal xa_dwl_eff_pfx(auto s, auto i, auto end) {
  if (i >= end) {
    return al_list(int64_t{4});
  } else {
    const auto b = al_at(s, i);
    if (al_truthy(xa_dwc_legacy_pfx_p(b))) {
      return xa_dwl_eff_pfx(s, al_fx_add(i, int64_t{1}), end);
    } else if ((b >= int64_t{64}) && (b <= int64_t{79})) {
      return xa_dwl_eff_op(s, al_fx_add(i, int64_t{1}), end, b);
    } else {
      return xa_dwl_eff_op(s, i, end, int64_t{0});
    }
  }
}

/// ALU block `00`-`3F`: rows 0-6 write their destination, `cmp` (row 7) writes nothing.
[[nodiscard]] AlVal xa_dwl_eff_alu(auto op, auto m, auto rex) {
  const auto lo = (op & int64_t{7});
  if (lo >= int64_t{6}) {
    return al_list(int64_t{4});
  } else if ((op & int64_t{56}) == int64_t{56}) {
    return al_list(int64_t{1}, int64_t{0});
  } else if (lo < int64_t{2}) {
    return xa_dwl_rm_write(m, rex);
  } else if (lo < int64_t{4}) {
    return al_list(int64_t{1}, xa_dwl_bit(xa_dwl_reg(m, rex)));
  } else {
    return al_list(int64_t{1}, int64_t{1});
  }
}

/// Groups `F6`/`F7` (test, not, neg, mul/imul/div/idiv) and `FE`/`FF` (inc, dec, call, jmp, push) by ModRM reg `g`.
[[nodiscard]] AlVal xa_dwl_eff_grp(auto op, auto g, auto m, auto rex) {
  if (op < int64_t{254}) {
    if (g < int64_t{2}) {
      return al_list(int64_t{1}, int64_t{0});
    } else if (g < int64_t{4}) {
      return xa_dwl_rm_write(m, rex);
    } else {
      return al_list(int64_t{1}, int64_t{5});
    }
  } else if (g < int64_t{2}) {
    return xa_dwl_rm_write(m, rex);
  } else if (g < int64_t{4}) {
    return al_list(int64_t{3});
  } else if (g < int64_t{6}) {
    return al_list(int64_t{0});
  } else if (g == int64_t{6}) {
    return al_list(int64_t{1}, int64_t{0});
  } else {
    return al_list(int64_t{4});
  }
}

/// One-byte opcodes `40`-`FF`.
[[nodiscard]] AlVal xa_dwl_eff_1b(auto op, auto m, auto rex) {
  const auto w = (!((rex & int64_t{8}) == int64_t{0}));
  const auto mod3 = (al_shr(m, int64_t{6}) == int64_t{3});
  const auto reg = xa_dwl_reg(m, rex);
  if ((op >= int64_t{80}) && (op <= int64_t{87})) {
    return al_list(int64_t{1}, int64_t{0});
  } else if ((op >= int64_t{88}) && (op <= int64_t{95})) {
    return al_list(int64_t{1}, xa_dwl_bit(xa_dwl_opreg(op, rex)));
  } else if ((op == int64_t{104}) ||
    (op == int64_t{106}) ||
    (op == int64_t{132}) ||
    (op == int64_t{133}) ||
    (op == int64_t{168}) ||
    (op == int64_t{169})) {
    return al_list(int64_t{1}, int64_t{0});
  } else if ((op == int64_t{105}) ||
    (op == int64_t{107}) ||
    (op == int64_t{138}) ||
    (op == int64_t{141})) {
    return al_list(int64_t{1}, xa_dwl_bit(reg));
  } else if ((op >= int64_t{112}) && (op <= int64_t{127})) {
    return al_list(int64_t{1}, int64_t{0});
  } else if ((op >= int64_t{128}) && (op <= int64_t{131})) {
    if ((al_shr(m, int64_t{3}) & int64_t{7}) == int64_t{7}) {
      return al_list(int64_t{1}, int64_t{0});
    } else {
      return xa_dwl_rm_write(m, rex);
    }
  } else if ((op == int64_t{134}) || (op == int64_t{135})) {
    return al_list(
      int64_t{1},
      (xa_dwl_bit(reg) | al_if(al_truthy(mod3), [&]() { return xa_dwl_bit(xa_dwl_rm(m, rex)); }, [&]() { return int64_t{0}; }))
    );
  } else if (op == int64_t{136}) {
    return xa_dwl_rm_write(m, rex);
  } else if (op == int64_t{137}) {
    if (al_truthy(mod3) && al_truthy(w)) {
      return al_list(int64_t{2}, xa_dwl_rm(m, rex), reg);
    } else {
      return xa_dwl_rm_write(m, rex);
    }
  } else if (op == int64_t{139}) {
    if (al_truthy(mod3) && al_truthy(w)) {
      return al_list(int64_t{2}, reg, xa_dwl_rm(m, rex));
    } else {
      return al_list(int64_t{1}, xa_dwl_bit(reg));
    }
  } else if ((op >= int64_t{144}) && (op <= int64_t{151})) {
    const auto r = xa_dwl_opreg(op, rex);
    if (r == int64_t{0}) {
      return al_list(int64_t{1}, int64_t{0});
    } else {
      return al_list(int64_t{1}, (int64_t{1} | xa_dwl_bit(r)));
    }
  } else if (op == int64_t{152}) {
    return al_list(int64_t{1}, int64_t{1});
  } else if (op == int64_t{153}) {
    return al_list(int64_t{1}, int64_t{4});
  } else if ((op >= int64_t{176}) && (op <= int64_t{191})) {
    return al_list(int64_t{1}, xa_dwl_bit(xa_dwl_opreg(op, rex)));
  } else if ((op == int64_t{192}) ||
    (op == int64_t{193}) ||
    ((op >= int64_t{208}) && (op <= int64_t{211})) ||
    (op == int64_t{198}) ||
    (op == int64_t{199})) {
    return xa_dwl_rm_write(m, rex);
  } else if ((op == int64_t{194}) ||
    (op == int64_t{195}) ||
    (op == int64_t{204}) ||
    (op == int64_t{205}) ||
    (op == int64_t{233}) ||
    (op == int64_t{235})) {
    return al_list(int64_t{0});
  } else if (op == int64_t{201}) {
    return al_list(int64_t{1}, int64_t{48});
  } else if (op == int64_t{232}) {
    return al_list(int64_t{3});
  } else if ((op == int64_t{246}) ||
    (op == int64_t{247}) ||
    (op == int64_t{254}) ||
    (op == int64_t{255})) {
    return xa_dwl_eff_grp(op, (al_shr(m, int64_t{3}) & int64_t{7}), m, rex);
  } else {
    return al_list(int64_t{4});
  }
}

/// Opcode at `i` (after prefixes and REX `rex`).
[[nodiscard]] AlVal xa_dwl_eff_op(auto s, auto i, auto end, auto rex) {
  if (i >= end) {
    return al_list(int64_t{4});
  } else {
    const auto op = al_at(s, i);
    const auto m = al_if((al_fx_add(i, int64_t{1}) < end), [&]() { return al_at(s, al_fx_add(i, int64_t{1})); }, [&]() { return int64_t{0}; });
    if (op == int64_t{15}) {
      return xa_dwl_eff_0f(s, al_fx_add(i, int64_t{1}), end, rex);
    } else if (op < int64_t{64}) {
      return xa_dwl_eff_alu(op, m, rex);
    } else {
      return xa_dwl_eff_1b(op, m, rex);
    }
  }
}

/// Two-byte opcodes `0F xx`: the general-register forms used by the code generator and the SSE forms whose only
/// destination is a vector register (or memory or flags).
[[nodiscard]] AlVal xa_dwl_eff_0f(auto s, auto i, auto end, auto rex) {
  if (i >= end) {
    return al_list(int64_t{4});
  } else {
    const auto op = al_at(s, i);
    const auto m = al_if((al_fx_add(i, int64_t{1}) < end), [&]() { return al_at(s, al_fx_add(i, int64_t{1})); }, [&]() { return int64_t{0}; });
    const auto reg = xa_dwl_reg(m, rex);
    if (op == int64_t{5}) {
      return al_list(int64_t{1}, int64_t{2051});
    } else if (op == int64_t{11}) {
      return al_list(int64_t{0});
    } else if ((op == int64_t{31}) ||
      (op == int64_t{163}) ||
      ((op >= int64_t{128}) && (op <= int64_t{143}))) {
      return al_list(int64_t{1}, int64_t{0});
    } else if (op == int64_t{49}) {
      return al_list(int64_t{1}, int64_t{5});
    } else if (op == int64_t{162}) {
      return al_list(int64_t{1}, int64_t{15});
    } else if (((op >= int64_t{64}) && (op <= int64_t{79})) ||
      (op == int64_t{175}) ||
      (op == int64_t{182}) ||
      (op == int64_t{183}) ||
      (op == int64_t{190}) ||
      (op == int64_t{191}) ||
      (op == int64_t{188}) ||
      (op == int64_t{189}) ||
      (op == int64_t{184}) ||
      (op == int64_t{44}) ||
      (op == int64_t{45}) ||
      (op == int64_t{80}) ||
      (op == int64_t{197}) ||
      (op == int64_t{215})) {
      return al_list(int64_t{1}, xa_dwl_bit(reg));
    } else if (((op >= int64_t{144}) && (op <= int64_t{159})) ||
      (op == int64_t{171}) ||
      (op == int64_t{179}) ||
      (op == int64_t{187}) ||
      (op == int64_t{164}) ||
      (op == int64_t{165}) ||
      (op == int64_t{172}) ||
      (op == int64_t{173}) ||
      (op == int64_t{126})) {
      return xa_dwl_rm_write(m, rex);
    } else if (op == int64_t{186}) {
      if ((al_shr(m, int64_t{3}) & int64_t{7}) == int64_t{4}) {
        return al_list(int64_t{1}, int64_t{0});
      } else {
        return xa_dwl_rm_write(m, rex);
      }
    } else if ((op >= int64_t{200}) && (op <= int64_t{207})) {
      return al_list(int64_t{1}, xa_dwl_bit(xa_dwl_opreg(op, rex)));
    } else if ((op == int64_t{16}) ||
      (op == int64_t{17}) ||
      (op == int64_t{40}) ||
      (op == int64_t{41}) ||
      (op == int64_t{46}) ||
      (op == int64_t{47}) ||
      ((op >= int64_t{81}) && (op <= int64_t{95})) ||
      (op == int64_t{110}) ||
      (op == int64_t{194}) ||
      (op == int64_t{198}) ||
      (op == int64_t{214}) ||
      (op == int64_t{127}) ||
      (op == int64_t{111})) {
      return al_list(int64_t{1}, int64_t{0});
    } else {
      return al_list(int64_t{4});
    }
  }
}

/// AArch64 branch, exception and system register effects.
[[nodiscard]] AlVal xa_dwl_eff_a64_br(auto w) {
  if ((w & int64_t{4227858432LL}) == int64_t{335544320}) {
    return al_list(int64_t{0});
  } else if ((w & int64_t{4227858432LL}) == int64_t{2483027968LL}) {
    return al_list(int64_t{3});
  } else if (((w & int64_t{4278190096LL}) == int64_t{1409286144}) ||
    ((w & int64_t{2113929216}) == int64_t{872415232}) ||
    ((w & int64_t{2113929216}) == int64_t{905969664})) {
    return al_list(int64_t{1}, int64_t{0});
  } else if ((w & int64_t{4294966303LL}) == int64_t{3592355840LL}) {
    return al_list(int64_t{0});
  } else if ((w & int64_t{4294966303LL}) == int64_t{3594452992LL}) {
    return al_list(int64_t{3});
  } else if ((w & int64_t{4294966303LL}) == int64_t{3596550144LL}) {
    return al_list(int64_t{0});
  } else if (((w & int64_t{4292870175LL}) == int64_t{3558866944LL}) ||
    (al_shr(w, int64_t{16}) == int64_t{0})) {
    return al_list(int64_t{0});
  } else if ((((w & int64_t{4294967071LL}) == int64_t{3573751839LL}) && (w <= int64_t{3573751999LL})) ||
    ((w & int64_t{4294967103LL}) == int64_t{3573752863LL}) ||
    (w == int64_t{3573752479LL}) ||
    ((w & int64_t{4294963231LL}) == int64_t{3573755935LL})) {
    return al_list(int64_t{1}, int64_t{0});
  } else if ((w & int64_t{4293918720LL}) == int64_t{3576692736LL}) {
    return xa_dwl_a64_w1((w & int64_t{31}));
  } else {
    return al_list(int64_t{4});
  }
}

/// AArch64 data-processing immediate register effects.
[[nodiscard]] AlVal xa_dwl_eff_a64_imm(auto w) {
  const auto rd = (w & int64_t{31});
  const auto rn = (al_shr(w, int64_t{5}) & int64_t{31});
  if (((w & int64_t{4294966272LL}) == int64_t{2432696320LL}) &&
    (rd < int64_t{31}) &&
    (rn < int64_t{31})) {
    return al_list(int64_t{2}, rd, rn);
  } else if (((w & int64_t{520093696}) == int64_t{268435456}) ||
    ((w & int64_t{520093696}) == int64_t{285212672}) ||
    ((w & int64_t{528482304}) == int64_t{301989888}) ||
    ((w & int64_t{528482304}) == int64_t{310378496}) ||
    ((w & int64_t{528482304}) == int64_t{318767104}) ||
    ((w & int64_t{528482304}) == int64_t{327155712})) {
    return xa_dwl_a64_w1(rd);
  } else {
    return al_list(int64_t{4});
  }
}

/// AArch64 data-processing register effects (GPR instructions).
[[nodiscard]] AlVal xa_dwl_eff_a64_reg(auto w) {
  const auto rd = (w & int64_t{31});
  const auto rm = (al_shr(w, int64_t{16}) & int64_t{31});
  if ((w & int64_t{4292935648LL}) == int64_t{2852127712LL}) {
    if ((rd < int64_t{31}) && (rm < int64_t{31})) {
      return al_list(int64_t{2}, rd, rm);
    } else {
      return xa_dwl_a64_w1(rd);
    }
  } else if ((w & int64_t{534773760}) == int64_t{440401920}) {
    return al_list(int64_t{1}, int64_t{0});
  } else {
    return xa_dwl_a64_w1(rd);
  }
}

/// AArch64 load/store register effects (pairs, single-reg unscaled/scaled/reg-offset, literals).
[[nodiscard]] AlVal xa_dwl_eff_a64_ldst(auto w) {
  const auto rt = (w & int64_t{31});
  const auto rn = (al_shr(w, int64_t{5}) & int64_t{31});
  const auto rt2 = (al_shr(w, int64_t{10}) & int64_t{31});
  const auto v = (!((w & int64_t{67108864}) == int64_t{0}));
  if ((w & int64_t{973078528}) == int64_t{671088640}) {
    const auto load = (!((w & int64_t{4194304}) == int64_t{0}));
    const auto idx = (al_shr(w, int64_t{23}) & int64_t{3});
    const auto wb = ((idx == int64_t{1}) || (idx == int64_t{3}));
    const auto m0 = al_if((al_truthy(load) && (!al_truthy(v))), [&]() { return (xa_dwl_a64_bit(rt) | xa_dwl_a64_bit(rt2)); }, [&]() { return int64_t{0}; });
    return al_list(
      int64_t{1},
      al_if(al_truthy(wb), [&]() { return (m0 | xa_dwl_a64_bit(rn)); }, [&]() { return m0; })
    );
  } else if (((w & int64_t{991952896}) == int64_t{941621248}) &&
    (!((w & int64_t{3072}) == int64_t{2048}))) {
    return al_list(int64_t{4});
  } else if (((w & int64_t{989855744}) == int64_t{939524096}) ||
    ((w & int64_t{989855744}) == int64_t{956301312})) {
    const auto opc = (al_shr(w, int64_t{22}) & int64_t{3});
    const auto wb = ((w & int64_t{18875392}) == int64_t{1024});
    const auto m0 = al_if(((!al_truthy(v)) && (!(opc == int64_t{0}))), [&]() { return xa_dwl_a64_bit(rt); }, [&]() { return int64_t{0}; });
    return al_list(
      int64_t{1},
      al_if(al_truthy(wb), [&]() { return (m0 | xa_dwl_a64_bit(rn)); }, [&]() { return m0; })
    );
  } else if ((w & int64_t{989855744}) == int64_t{402653184}) {
    if (al_truthy(v)) {
      return al_list(int64_t{1}, int64_t{0});
    } else {
      return xa_dwl_a64_w1(rt);
    }
  } else {
    return al_list(int64_t{4});
  }
}

/// AArch64 scalar FP and Advanced SIMD register effects (vector-only ops write no GPR; FP/SIMD-to-GPR writes Rd).
[[nodiscard]] AlVal xa_dwl_eff_a64_fp(auto w) {
  if (((w & int64_t{1595935744}) == int64_t{505415680}) ||
    ((w & int64_t{1595964416}) == int64_t{505430016}) ||
    ((w & int64_t{1593835520}) == int64_t{520093696}) ||
    ((w & int64_t{1595935744}) == int64_t{505416704}) ||
    ((w & int64_t{1595939840}) == int64_t{505417728}) ||
    ((w & int64_t{1595948032}) == int64_t{505421824})) {
    return al_list(int64_t{1}, int64_t{0});
  } else if ((w & int64_t{520093696}) == int64_t{234881024}) {
    if ((w & int64_t{2682317824LL}) == int64_t{234892288}) {
      return xa_dwl_a64_w1((w & int64_t{31}));
    } else {
      return al_list(int64_t{1}, int64_t{0});
    }
  } else {
    return xa_dwl_a64_w1((w & int64_t{31}));
  }
}

/// General-register effect of one 32-bit AArch64 instruction word `w`.
[[nodiscard]] AlVal xa_dwl_effect_a64(auto w) {
  const auto op0 = (al_shr(w, int64_t{25}) & int64_t{15});
  if ((op0 & int64_t{14}) == int64_t{10}) {
    return xa_dwl_eff_a64_br(w);
  } else if ((op0 & int64_t{14}) == int64_t{8}) {
    return xa_dwl_eff_a64_imm(w);
  } else if ((op0 & int64_t{5}) == int64_t{4}) {
    return xa_dwl_eff_a64_ldst(w);
  } else if ((op0 & int64_t{7}) == int64_t{5}) {
    return xa_dwl_eff_a64_reg(w);
  } else if ((op0 & int64_t{7}) == int64_t{7}) {
    return xa_dwl_eff_a64_fp(w);
  } else {
    if (al_shr(w, int64_t{16}) == int64_t{0}) {
      return al_list(int64_t{0});
    } else {
      return al_list(int64_t{4});
    }
  }
}

/// Initial states of `n` parameters: parameter k in the k-th ABI argument register (k < 6 on x86-64, k < 8 on AArch64).
[[nodiscard]] AlVal xa_dwl_init(auto k, auto n, auto acc, auto a64) {
  if (k >= n) {
    return al_reverse(acc);
  } else {
    const auto r = [&]() -> AlVal {
      if (al_truthy(a64)) {
        if (k < int64_t{8}) {
          return k;
        } else {
          return int64_t{-1};
        }
      } else if (k < int64_t{6}) {
        return al_nth(k, al_list(int64_t{7}, int64_t{6}, int64_t{2}, int64_t{1}, int64_t{8}, int64_t{9}));
      } else {
        return int64_t{-1};
      }
    }();
    return xa_dwl_init(
      al_fx_add(k, int64_t{1}),
      n,
      al_cons(std::vector<AlVal>{
        al_if((r < int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return xa_dwl_bit(r); }),
        r,
        int64_t{0},
        nullptr,
      }, acc),
      a64
    );
  }
}

/// Lowest register of a non-zero mask.
[[nodiscard]] AlVal xa_dwl_low(auto mask, auto r) {
  if ((mask & xa_dwl_bit(r)) == int64_t{0}) {
    return xa_dwl_low(mask, al_fx_add(r, int64_t{1}));
  } else {
    return r;
  }
}

/// One parameter state after effect `eff` of the instruction `[i, nxt)`. A register that loses the value ends its
/// range at `nxt`, except across a call, where it ends at `i`: a debugger looks a caller frame up at its return
/// address - 1, inside the call, where the caller-saved registers already hold the callee's values. A surviving copy
/// (after a call, a callee-saved one) takes over from the same point.
[[nodiscard]] AlVal xa_dwl_step(auto p, auto eff, auto i, auto nxt, auto a64) {
  const auto mask = al_at_c<0>(p);
  const auto k = al_head(eff);
  const auto m2 = [&]() -> AlVal {
    if (k == int64_t{1}) {
      return (mask & xa_dwl_not(al_head(al_tail(eff)), a64));
    } else if (k == int64_t{2}) {
      if ((mask & xa_dwl_bit(al_nth(int64_t{2}, eff))) == int64_t{0}) {
        return (mask & xa_dwl_not(xa_dwl_bit(al_head(al_tail(eff))), a64));
      } else {
        return ((mask & xa_dwl_not(xa_dwl_bit(al_head(al_tail(eff))), a64)) | xa_dwl_bit(al_head(al_tail(eff))));
      }
    } else if (k == int64_t{3}) {
      return (mask & xa_dwl_not(
        al_if(al_truthy(a64), [&]() { return xa_dwl_call_mask_a64(); }, [&]() { return xa_dwl_call_mask(); }),
        a64
      ));
    } else if (k == int64_t{4}) {
      return int64_t{0};
    } else {
      return mask;
    }
  }();
  const auto prim = al_at_c<1>(p);
  const auto cut = al_if((k == int64_t{3}), [&]() { return i; }, [&]() { return nxt; });
  if ((prim >= int64_t{0}) && (!((m2 & xa_dwl_bit(prim)) == int64_t{0}))) {
    return std::vector<AlVal>{m2, prim, al_at_c<2>(p), al_at_c<3>(p)};
  } else {
    return std::vector<AlVal>{
      m2,
      al_if((m2 == int64_t{0}), [&]() { return int64_t{-1}; }, [&]() { return xa_dwl_low(m2, int64_t{0}); }),
      cut,
      al_if(((prim >= int64_t{0}) && (al_at_c<2>(p) < cut)), [&]() { return al_cons(al_list(al_at_c<2>(p), cut, prim), al_at_c<3>(p)); }, [&]() { return al_at_c<3>(p); }),
    };
  }
}

/// Complement of `x` within the target's general-purpose register bits (16 on x86-64, 31 on AArch64).
[[nodiscard]] AlVal xa_dwl_not(auto x, auto a64) {
  const auto all = (al_truthy(a64) ? int64_t{2147483647} : int64_t{65535});
  return ((x ^ all) & all);
}

/// States of all parameters after effect `eff` of the instruction `[i, nxt)`.
[[nodiscard]] AlVal xa_dwl_step_all(auto ps, auto eff, auto i, auto nxt, auto acc, auto a64) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    return xa_dwl_step_all(
      al_tail(ps),
      eff,
      i,
      nxt,
      al_cons(xa_dwl_step(al_head(ps), eff, i, nxt, a64), acc),
      a64
    );
  }
}

/// Ranges of all parameters, closing every open range at `e`; each list ascending.
[[nodiscard]] AlVal xa_dwl_close(auto ps, auto e, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    const auto rs = al_if(((al_at_c<1>(p) >= int64_t{0}) && (al_at_c<2>(p) < e)), [&]() { return al_cons(al_list(al_at_c<2>(p), e, al_at_c<1>(p)), al_at_c<3>(p)); }, [&]() { return al_at_c<3>(p); });
    return xa_dwl_close(al_tail(ps), e, al_cons(al_reverse(rs), acc));
  }
}

/// True when conditional branch `pk` at `[i, nxt)` targets an out-of-line single-call stub `(call; jmp nxt)`
/// that is the sole internal branch to `nxt` (tcnt[nxt] == 1, tcnt[ctgt] == 1), as emitted by ACR inline polls.
[[nodiscard]] AlVal xa_dwl_call_stub_p(auto s, auto off, auto fnlen, auto nxt, auto pk, auto tcnt, auto a64) {
  if ((xa_dwc_pk_kind(pk) == int64_t{10}) && al_equal(al_get(tcnt, nxt), int64_t{1})) {
    const auto ctgt = al_fx_add(nxt, xa_dwc_pk_arg(pk));
    if ((ctgt >= int64_t{0}) && (ctgt < fnlen) && al_equal(al_get(tcnt, ctgt), int64_t{1})) {
      const auto pk1 = al_if(al_truthy(a64), [&]() { return xa_dwa_decode(s, al_fx_add(off, ctgt), al_fx_add(off, fnlen)); }, [&]() { return xa_dwc_decode(s, al_fx_add(off, ctgt), al_fx_add(off, fnlen)); });
      if ((!(pk1 == int64_t{0})) && (xa_dwc_pk_kind(pk1) == int64_t{18})) {
        const auto c2 = al_fx_add(ctgt, xa_dwc_pk_len(pk1));
        const auto pk2 = al_if(al_truthy(a64), [&]() { return xa_dwa_decode(s, al_fx_add(off, c2), al_fx_add(off, fnlen)); }, [&]() { return xa_dwc_decode(s, al_fx_add(off, c2), al_fx_add(off, fnlen)); });
        return ((!(pk2 == int64_t{0})) &&
          (xa_dwc_pk_kind(pk2) == int64_t{9}) &&
          (al_fx_add(al_fx_add(c2, xa_dwc_pk_len(pk2)), xa_dwc_pk_arg(pk2)) == nxt));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when an AArch64 conditional branch `pk` at `[i, nxt)` is a widened external branch `(b.cond i+8; b external)`
/// whose resume offset `i+8` has no other internal predecessor (`tcnt[i+8] == 1`), as emitted by the stack guard.
[[nodiscard]] AlVal xa_dwl_a64_far_trap_p(auto s, auto off, auto fnlen, auto nxt, auto pk, auto tcnt, auto a64) {
  if (al_truthy(a64) &&
    (xa_dwc_pk_kind(pk) == int64_t{10}) &&
    (xa_dwc_pk_arg(pk) == int64_t{4}) &&
    (al_fx_add(nxt, int64_t{4}) < fnlen) &&
    al_equal(al_get(tcnt, al_fx_add(nxt, int64_t{4})), int64_t{1})) {
    const auto pk1 = xa_dwa_decode(s, al_fx_add(off, nxt), al_fx_add(off, fnlen));
    return al_and(
      (!(pk1 == int64_t{0})),
      [&]() -> AlVal {
        return al_or(
          (xa_dwc_pk_kind(pk1) == int64_t{12}),
          [&]() -> AlVal {
            return al_and(
              (xa_dwc_pk_kind(pk1) == int64_t{9}),
              [&]() -> AlVal {
                return [&]() -> AlVal {
                  const auto tg = al_fx_add(al_fx_add(nxt, int64_t{4}), xa_dwc_pk_arg(pk1));
                  return ((tg < int64_t{0}) || (tg >= fnlen));
                }();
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

/// Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
/// `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub or AArch64
/// widened external trap branch.
[[nodiscard]] AlVal xa_dwl_walk(auto s, auto off, auto fnlen, auto i, auto tcnt, auto skip_p, auto ps, auto a64) {
  if ((i >= fnlen) || ((!al_truthy(skip_p)) && (i > int64_t{0}) && al_has(tcnt, i))) {
    return xa_dwl_close(ps, i, nullptr);
  } else {
    const auto pk = al_if(al_truthy(a64), [&]() { return xa_dwa_decode(s, al_fx_add(off, i), al_fx_add(off, fnlen)); }, [&]() { return xa_dwc_decode(s, al_fx_add(off, i), al_fx_add(off, fnlen)); });
    if (pk == int64_t{0}) {
      return xa_dwl_close(ps, i, nullptr);
    } else {
      const auto nxt = al_fx_add(i, xa_dwc_pk_len(pk));
      const auto far_p = xa_dwl_a64_far_trap_p(s, off, fnlen, nxt, pk, tcnt, a64);
      if (al_truthy(far_p)) {
        return xa_dwl_walk(s, off, fnlen, al_fx_add(nxt, int64_t{4}), tcnt, true, ps, a64);
      } else {
        const auto stub_p = xa_dwl_call_stub_p(s, off, fnlen, nxt, pk, tcnt, a64);
        const auto eff = [&]() -> AlVal {
          if (al_truthy(stub_p)) {
            return al_list(int64_t{3});
          } else if (al_truthy(a64)) {
            return xa_dwl_effect_a64(xa_dwa_word(s, al_fx_add(off, i)));
          } else {
            return xa_dwl_effect(s, al_fx_add(off, i), al_fx_add(off, nxt));
          }
        }();
        const auto ps2 = xa_dwl_step_all(ps, eff, i, nxt, nullptr, a64);
        if (al_head(eff) == int64_t{0}) {
          return xa_dwl_close(ps2, nxt, nullptr);
        } else {
          return xa_dwl_walk(s, off, fnlen, nxt, tcnt, stub_p, ps2, a64);
        }
      }
    }
  }
}

/// Count occurrences of each internal branch target offset in `xs`.
[[nodiscard]] AlVal xa_dwl_target_counts(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    const auto k = al_head(xs);
    const auto c = al_get(m, k);
    return xa_dwl_target_counts(
      al_tail(xs),
      al_put(m, k, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
    );
  }
}

/// Per-parameter ascending `(begin end hardware-register)` ranges (offsets in the function) of `n` parameters of the
/// function `[off, off+fnlen)` of `s`, or nil when its code does not decode.
[[nodiscard]] AlVal xa_dwl_fn_locs(auto s, auto off, auto fnlen, auto n, auto a64) {
  const auto dec = xa_dwc_fn_decode(s, off, al_fx_add(off, fnlen), off, nullptr, a64);
  if (!al_truthy(al_head(dec))) {
    return nullptr;
  } else {
    return xa_dwl_walk(
      s,
      off,
      fnlen,
      int64_t{0},
      xa_dwl_target_counts(
        xa_dwc_fn_targets(al_reverse(al_tail(dec)), fnlen, nullptr, a64),
        AlMap{}
      ),
      nullptr,
      xa_dwl_init(int64_t{0}, n, nullptr, a64),
      a64
    );
  }
}

/// DWARF register number of hardware register `r`: on AArch64 x0..x30 map directly to 0..30; on x86-64
/// rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15.
[[nodiscard]] AlVal xa_dwl_dwreg(auto r, auto a64) {
  if (al_truthy(a64)) {
    return r;
  } else if (r >= int64_t{8}) {
    return r;
  } else {
    return al_nth(r, al_list(
      int64_t{0},
      int64_t{2},
      int64_t{1},
      int64_t{3},
      int64_t{7},
      int64_t{6},
      int64_t{4},
      int64_t{5}
    ));
  }
}

/// Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
/// (low three bits clear), as a computed value.
[[nodiscard]] AlVal xa_dwl_expr(auto r, auto a64) {
  return xa_dwc_bytes(
    al_reverse(al_list(
      al_fx_add(int64_t{112}, xa_dwl_dwreg(r, a64)),
      int64_t{0},
      int64_t{18},
      int64_t{55},
      int64_t{26},
      int64_t{40},
      int64_t{2},
      int64_t{0},
      int64_t{51},
      int64_t{38},
      int64_t{159}
    ))
  );
}

/// Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
[[nodiscard]] AlVal xa_dwl_loclist(auto rs, auto base, auto acc, auto a64) {
  if (al_is_null(rs)) {
    return xa_dw_join(al_reverse(al_cons(xa_dw_join(al_list(xa_dw_u64(int64_t{0}), xa_dw_u64(int64_t{0}))), acc)));
  } else {
    const auto r = al_head(rs);
    const auto e = xa_dwl_expr(al_nth(int64_t{2}, r), a64);
    return xa_dwl_loclist(
      al_tail(rs),
      base,
      al_cons(xa_dw_join(
        al_list(
          xa_dw_u64(al_fx_add(base, al_nth(int64_t{0}, r))),
          xa_dw_u64(al_fx_add(base, al_nth(int64_t{1}, r))),
          xa_dw_u16(al_len(e)),
          e
        )
      ), acc),
      a64
    );
  }
}

/// Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
/// strings, `pos` bytes so far); returns `(entries pos . loc)`.
[[nodiscard]] AlVal xa_dwl_fn_params(auto names, auto ranges, auto base, auto pos, auto loc, auto acc, auto a64) {
  if (al_is_null(names)) {
    return al_cons(al_reverse(acc), al_cons(pos, loc));
  } else {
    const auto rs = al_if(al_is_pair(ranges), [&]() { return al_head(ranges); }, [&]() { return nullptr; });
    if (al_is_null(rs)) {
      return xa_dwl_fn_params(
        al_tail(names),
        al_if(al_is_pair(ranges), [&]() { return al_tail(ranges); }, [&]() { return nullptr; }),
        base,
        pos,
        loc,
        al_cons(al_cons(al_head(names), nullptr), acc),
        a64
      );
    } else {
      const auto ll = xa_dwl_loclist(rs, base, nullptr, a64);
      return xa_dwl_fn_params(
        al_tail(names),
        al_tail(ranges),
        base,
        al_fx_add(pos, al_len(ll)),
        al_cons(ll, loc),
        al_cons(al_cons(al_head(names), pos), acc),
        a64
      );
    }
  }
}

/// Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
/// and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
[[nodiscard]] AlVal xa_dwl_cu_params(auto fs, auto funs, auto ftypes, auto img, auto vb, auto m, auto pos, auto loc, auto a64) {
  if (al_is_null(fs)) {
    return al_cons(m, xa_dw_join(al_reverse(loc)));
  } else {
    const auto f = al_head(fs);
    const auto names = [&]() -> AlVal {
      if (al_truthy(al_at_c<3>(f)) &&
        (al_at_c<6>(f) == int64_t{0}) &&
        (!(al_truthy(xa_dwl_f64_fn_p(al_at_c<2>(f), ftypes))))) {
        return xa_dwl_params(xa_sb_get_val(al_at_c<2>(f), funs));
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(names)) {
      return xa_dwl_cu_params(al_tail(fs), funs, ftypes, img, vb, m, pos, loc, a64);
    } else {
      const auto rngs = xa_dwl_fn_locs(
        img,
        al_fx_sub(al_at_c<0>(f), vb),
        al_fx_sub(al_at_c<1>(f), al_at_c<0>(f)),
        al_len(names),
        a64
      );
      const auto r = xa_dwl_fn_params(names, rngs, al_at_c<0>(f), pos, loc, nullptr, a64);
      return xa_dwl_cu_params(
        al_tail(fs),
        funs,
        ftypes,
        img,
        vb,
        al_put(m, al_at_c<0>(f), al_head(r)),
        al_head(al_tail(r)),
        al_tail(al_tail(r)),
        a64
      );
    }
  }
}

