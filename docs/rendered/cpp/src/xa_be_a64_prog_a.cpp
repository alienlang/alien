// [Alien pure view (cpp) | 66 fns, 0 structs | 0 effectful]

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
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }

[[nodiscard]] AlVal xa_be_a64_rt_data_globals_base_core();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_opts(auto cli_main_p);
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p1();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p2();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p3_opts(auto cli_main_p, auto dd_p);
[[nodiscard]] AlVal xa_be_a64_tramp_start_cli_scan_ir();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p4();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p5();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p6();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p7();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p8();
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p9();
[[nodiscard]] AlVal xa_be_a64_tramp_start_result_ir();
[[nodiscard]] AlVal xa_be_a64_tramp_start_exit_ir();
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p1();
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p2();
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p3();
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p4();
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p5();
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_opts(auto ffi_p);
[[nodiscard]] AlVal xa_be_a64_tramp_try_ffi_unwind();
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_a();
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_b();
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_b_p1();
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_b_p2();
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_c();
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p1();
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p2();
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p3();
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p4();
[[nodiscard]] AlVal xa_be_a64_tramp_sha256_hw_ir();
[[nodiscard]] AlVal xa_be_a64_tramp_crc32c_hw_ir();
[[nodiscard]] AlVal xa_be_a64_tramp_cpu_detect_ir();

/// Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd
[[nodiscard]] AlVal xa_be_a64_cmod_set_data(auto mod, auto dacc) {
  const auto v = al_tail(al_tail(al_tail(mod)));
  return xa_cmod_with_v(mod, al_put(v, int64_t{13}, dacc));
}

/// Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data.
[[nodiscard]] AlVal xa_be_a64_cmod_reset_code(auto mod) {
  return al_cons(nullptr, al_cons(nullptr, al_tail(al_tail(mod))));
}

/// Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms
[[nodiscard]] AlVal xa_be_a64_x86data_to_a64_loop(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(xs);
    const auto op = al_if(al_is_pair(f), [&]() { return al_head(f); }, [&]() { return nullptr; });
    const auto nf = [&]() -> AlVal {
      if (al_is_int(op)) {
        const auto xar_case_k = op;
        if (al_is_int(xar_case_k)) {
          switch (al_int(xar_case_k)) {
            case int64_t{0}:
            {
              return al_list(al_sym("lbl"), al_nth(int64_t{1}, f));
            }
            case int64_t{46}:
            {
              return al_list(al_sym("u64"), al_nth(int64_t{1}, f));
            }
            case int64_t{47}:
            {
              return al_list(al_sym("addr"), al_nth(int64_t{1}, f));
            }
            case int64_t{48}:
            {
              return al_list(al_sym("bytes"), al_nth(int64_t{1}, f));
            }
            case int64_t{49}:
            {
              return al_list(al_sym("zeros"), al_nth(int64_t{1}, f));
            }
            case int64_t{50}:
            {
              return al_list(al_sym("align8"));
            }
            case int64_t{51}:
            {
              return al_list(al_sym("align16"));
            }
            default: break;
          }
        }
        throw std::runtime_error(al_str(al_cat("Unsupported x86 data opcode for A64: ", al_str(op))));
      } else {
        return f;
      }
    }();
    return xa_be_a64_x86data_to_a64_loop(al_tail(xs), al_cons(nf, acc));
  }
}

/// Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad).
[[nodiscard]] AlVal xa_be_a64_rt_str_data(auto lbl, auto s) {
  const auto n = al_len(s);
  const auto aligned = xa_be_a64_align_up((int64_t{17} + n), int64_t{8});
  const auto hdr = (int64_t{16} + (aligned * int64_t{256}));
  const auto pad = (aligned - (int64_t{16} + n));
  return al_list(
    al_list(al_sym("lbl"), lbl),
    al_list(al_sym("u64"), hdr),
    al_list(al_sym("u64"), n),
    al_list(al_sym("bytes"), s),
    al_list(al_sym("zeros"), pad)
  );
}

/// Build static AArch64 data forms for an 8B-aligned NUL-terminated C string.
[[nodiscard]] AlVal xa_be_a64_rt_cstr_data(auto lbl, auto s) {
  const auto n = al_len(s);
  const auto pad = al_fx_sub(xa_be_a64_align_up((n + int64_t{1}), int64_t{8}), n);
  return al_list(
    al_list(al_sym("lbl"), lbl),
    al_list(al_sym("bytes"), s),
    al_list(al_sym("zeros"), pad)
  );
}

/// Build static AArch64 data forms for a tightly packed NUL-terminated C string (1-byte aligned).
[[nodiscard]] AlVal xa_be_a64_rt_packed_cstr_data(auto lbl, auto s) {
  return al_list(
    al_list(al_sym("lbl"), lbl),
    al_list(al_sym("bytes"), s),
    al_list(al_sym("zeros"), int64_t{1})
  );
}

/// Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins.
[[nodiscard]] AlVal xa_be_a64_rt_bclo_data_loop(auto refs, auto bclo_tbl, auto seen, auto acc) {
  if (al_is_null(refs)) {
    return al_reverse(acc);
  } else {
    const auto clbl = al_head(refs);
    if (al_has(seen, clbl)) {
      return xa_be_a64_rt_bclo_data_loop(al_tail(refs), bclo_tbl, seen, acc);
    } else {
      const auto info = al_get(bclo_tbl, clbl);
      if (al_is_null(info)) {
        return xa_be_a64_rt_bclo_data_loop(al_tail(refs), bclo_tbl, al_put(seen, clbl, true), acc);
      } else {
        const auto flbl = al_nth(int64_t{0}, info);
        const auto arity = al_nth(int64_t{1}, info);
        const auto acc1 = [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = acc;
          [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("align8")), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("lbl"), clbl), _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("u64"), int64_t{10272}), _x_th_3);
          [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("addr"), flbl), _x_th_4);
          [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("u64"), arity), _x_th_5);
          [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("u64"), int64_t{0}), _x_th_6);
          return al_cons(al_list(al_sym("u64"), int64_t{7}), _x_th_7);
        }();
        return xa_be_a64_rt_bclo_data_loop(al_tail(refs), bclo_tbl, al_put(seen, clbl, true), acc1);
      }
    }
  }
}

/// Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels.
// local
[[nodiscard]] AlVal xa_be_a64_parse_cstrs(auto s, int64_t i, int64_t n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto bar = al_string_find(s, "|", i);
    const auto end = al_if((bar < int64_t{0}), [&]() { return n; }, [&]() { return bar; });
    const auto tb = al_string_find(s, "\t", i);
    return xa_be_a64_parse_cstrs(
      s,
      al_fx_add(end, int64_t{1}),
      n,
      xa_rev_prepend(
        xa_be_a64_rt_packed_cstr_data(
          al_sub(s, i, tb),
          al_sub(s, al_fx_add(tb, int64_t{1}), end)
        ),
        acc
      )
    );
  }
}

[[nodiscard]] AlVal xa_be_a64_rt_data_strs() {
  const auto acc0 = xa_air_rt_pal_concat_rev(
    al_list(
      xa_be_a64_rt_str_data("a64_d_msg_bad_try", "xa-try expects a 0-arg function\n"),
      xa_be_a64_rt_str_data("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"),
      xa_be_a64_rt_str_data("a64_d_msg_bad_ret", "return-val outside catch-return\n")
    ),
    nullptr
  );
  const auto s = "a64_fl_sbworker\t--sandbox-worker|a64_fl_gcsize\t--gc-size|a64_fl_gcthresh\t--gc-thresh|a64_fl_call\t--call|a64_fl_arg\t--arg|a64_fl_intarg\t--int-arg|a64_fl_args\t--args|a64_fl_filearg\t--file-arg|a64_fl_filearg2\t--file-arg2|a64_fl_alnfilearg\t--aln-file-arg|a64_fl_alnmanifest\t--aln-manifest|a64_fl_out\t--out|a64_fl_outelf\t--out-elf|a64_fl_outelfhex\t--out-elf-hex|a64_fl_jitaln\t--jit-aln|a64_fl_bench\t--bench|a64_fl_gcstats\t--gc-stats|a64_fl_raw\t--raw|a64_fl_fmtprog\t--format-program|a64_fl_profile\t--profile|a64_fl_profjson\t--profile-json|a64_fl_compd\t--compile-daemon|a64_fl_rinit\t--repl-init|a64_fl_rstep\t--repl-step|a64_fl_rreply\t--repl-reply|a64_fl_tsep\t--turn-sep|a64_fl_sfile\t--script-file|a64_fl_dashdash\t--|a64_cstr_xa_cli_main\txa-cli-main|a64_msg_bench_pfx\tBENCH_MS=|a64_msg_gccoll_pfx\tGC_COLLECTIONS=|a64_msg_gc_minor\t MINOR=|a64_msg_gc_major\t MAJOR=|a64_msg_gc_alloc\t ALLOC_BYTES=|a64_msg_gc_live\t LIVE_BYTES=|a64_msg_gc_wswept\t WEAK_SWEPT=|a64_msg_gc_tpeak\t TRUE_PEAK_LIVE=|a64_msg_gc_plos\t PEAK_LOS=|a64_msg_gc_apeak\t ARENA_PEAK=|a64_msg_dot\t.|a64_msg_nl\t\n|a64_msg_bad_call\tUnknown --call function\n|a64_msg_init_oom\tOut of memory: cannot map the GC heap (try a smaller --gc-size)\n|a64_msg_bad_cli\tInvalid CLI option\n|";
  return al_reverse(xa_be_a64_parse_cstrs(s, int64_t{0}, al_len(s), acc0));
}

/// Pack a list of 32-bit unsigned words into little-endian raw bytes (tail-recursive helper).
// local
[[nodiscard]] AlVal xa_be_a64_u32_list_bytes_loop(auto ws, auto acc) {
  if (al_is_null(ws)) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    return xa_be_a64_u32_list_bytes_loop(al_tail(ws), al_cons(al_bytes_u32(al_head(ws)), acc));
  }
}

/// Return the 256-byte packed SHA-256 K64 round constant table in little-endian u32 order for ARMv8 SHA2.
// local
[[nodiscard]] AlVal xa_be_a64_sha256_k64_bytes() {
  return xa_be_a64_u32_list_bytes_loop(
    al_list(
      int64_t{1116352408},
      int64_t{1899447441},
      int64_t{3049323471LL},
      int64_t{3921009573LL},
      int64_t{961987163},
      int64_t{1508970993},
      int64_t{2453635748LL},
      int64_t{2870763221LL},
      int64_t{3624381080LL},
      int64_t{310598401},
      int64_t{607225278},
      int64_t{1426881987},
      int64_t{1925078388},
      int64_t{2162078206LL},
      int64_t{2614888103LL},
      int64_t{3248222580LL},
      int64_t{3835390401LL},
      int64_t{4022224774LL},
      int64_t{264347078},
      int64_t{604807628},
      int64_t{770255983},
      int64_t{1249150122},
      int64_t{1555081692},
      int64_t{1996064986},
      int64_t{2554220882LL},
      int64_t{2821834349LL},
      int64_t{2952996808LL},
      int64_t{3210313671LL},
      int64_t{3336571891LL},
      int64_t{3584528711LL},
      int64_t{113926993},
      int64_t{338241895},
      int64_t{666307205},
      int64_t{773529912},
      int64_t{1294757372},
      int64_t{1396182291},
      int64_t{1695183700},
      int64_t{1986661051},
      int64_t{2177026350LL},
      int64_t{2456956037LL},
      int64_t{2730485921LL},
      int64_t{2820302411LL},
      int64_t{3259730800LL},
      int64_t{3345764771LL},
      int64_t{3516065817LL},
      int64_t{3600352804LL},
      int64_t{4094571909LL},
      int64_t{275423344},
      int64_t{430227734},
      int64_t{506948616},
      int64_t{659060556},
      int64_t{883997877},
      int64_t{958139571},
      int64_t{1322822218},
      int64_t{1537002063},
      int64_t{1747873779},
      int64_t{1955562222},
      int64_t{2024104815},
      int64_t{2227730452LL},
      int64_t{2361852424LL},
      int64_t{2428436474LL},
      int64_t{2756734187LL},
      int64_t{3204031479LL},
      int64_t{3329325298LL}
    ),
    nullptr
  );
}

/// Return true when `tgt-desc` and `minos` statically guarantee optional ARMv8.0 / mandatory ARMv8.1 CRC32
/// (macOS, iOS simulator, or iOS with `--minos >= 17`; iOS `< 17` includes A7/A8/A9 which lack CRC32).
// local
[[nodiscard]] AlVal xa_be_a64_static_crc32_p(auto tgt_desc, auto minos) {
  if (al_is_null(tgt_desc)) {
    return nullptr;
  } else {
    const auto os = xa_tgt_os(tgt_desc);
    if (al_equal(os, "darwin") || al_equal(os, "ios-sim")) {
      return true;
    } else if (al_equal(os, "ios")) {
      return (xa_be_a64_minos_major(minos) >= int64_t{17});
    } else {
      return nullptr;
    }
  }
}

/// Emit AArch64 hardware feature flags, optional SHA-256 K64 table, and CPU-override env prefixes.
// local
[[nodiscard]] AlVal xa_be_a64_rt_data_hw_tail_opts(auto tgt_desc, auto minos, auto shani_p) {
  const auto apple_p = al_and((!al_is_null(tgt_desc)), [&]() -> AlVal { return xa_tgt_apple_p(tgt_desc); });
  const auto crc32_p = xa_be_a64_static_crc32_p(tgt_desc, minos);
  return xa_append_fast(
    al_list(
      al_list(al_sym("lbl"), "rt_has_avx2_fma"),
      al_list(al_sym("u64"), int64_t{1}),
      al_list(al_sym("lbl"), "rt_bss_str_cache"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_has_sha_ni"),
      al_list(al_sym("u64"), (al_truthy(apple_p) ? int64_t{1} : int64_t{0})),
      al_list(al_sym("lbl"), "rt_has_sse42"),
      al_list(
        al_sym("u64"),
        [&]() -> AlVal {
          if (al_truthy(crc32_p)) {
            return int64_t{1};
          } else if ((!al_is_null(tgt_desc)) && al_truthy(xa_tgt_linux_kernel_p(tgt_desc))) {
            return int64_t{0};
          } else {
            return int64_t{2};
          }
        }()
      )
    ),
    xa_append_fast(
      [&]() -> AlVal {
        if (al_truthy(shani_p)) {
          return al_list(
            al_list(al_sym("align16")),
            al_list(al_sym("lbl"), "a64_sha256_k64"),
            al_list(al_sym("bytes"), xa_be_a64_sha256_k64_bytes())
          );
        } else {
          return nullptr;
        }
      }(),
      xa_append_fast(
        xa_be_a64_rt_packed_cstr_data("a64_env_crc32", "ALIEN_A64_CRC32="),
        xa_append_fast(
          xa_be_a64_rt_packed_cstr_data("a64_env_sha2", "ALIEN_A64_SHA2="),
          xa_be_a64_rt_packed_cstr_data("a64_env_noshani", "ALIEN_NO_SHA_NI=")
        )
      )
    )
  );
}

/// Emit AArch64 hardware feature flags, SHA-256 K64 table, and Linux/Android CPU-override env prefixes for
/// `tgt-desc` and `minos` (`rt_has_sha_ni=1` on Apple arm64; `rt_has_sse42=1` only when static CRC32 is guaranteed).
// local
[[nodiscard]] AlVal xa_be_a64_rt_data_hw_tail(auto tgt_desc, auto minos) {
  return xa_be_a64_rt_data_hw_tail_opts(tgt_desc, minos, true);
}

/// Emit core RW runtime data layout parameterized by `tgt-desc` and `minos` for static Apple HW feature baselines.
[[nodiscard]] AlVal xa_be_a64_rt_data_globals_base_tgt(auto tgt_desc, auto minos) {
  return xa_append_fast(
    xa_be_a64_rt_data_globals_base_core(),
    xa_be_a64_rt_data_hw_tail(tgt_desc, minos)
  );
}

/// Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
/// symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
// local
[[nodiscard]] AlVal xa_be_a64_parse_uint(auto s, int64_t i, int64_t end, int64_t acc) {
  if (i >= end) {
    return acc;
  } else {
    return xa_be_a64_parse_uint(
      s,
      al_fx_add(i, int64_t{1}),
      end,
      al_fx_add(al_fx_mul(acc, int64_t{10}), al_fx_sub(al_at(s, i), int64_t{48}))
    );
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_parse_rt_data(auto s, int64_t i, int64_t n, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto sp = al_string_find(s, " ", i);
    const auto end = al_if((sp < int64_t{0}), [&]() { return n; }, [&]() { return sp; });
    if ((al_fx_sub(end, i) == int64_t{1}) && (al_at(s, i) == int64_t{65})) {
      return xa_be_a64_parse_rt_data(
        s,
        al_fx_add(end, int64_t{1}),
        n,
        al_cons(al_list(al_sym("align8")), acc)
      );
    } else {
      const auto co = al_string_find(s, ":", i);
      const auto nm = al_sub(s, i, co);
      if ((al_fx_sub(co, i) == int64_t{1}) && (al_at(s, i) == int64_t{66})) {
        return xa_be_a64_parse_rt_data(
          s,
          al_fx_add(end, int64_t{1}),
          n,
          al_cons(al_list(al_sym("bytes"), al_sub(s, al_fx_add(co, int64_t{1}), end)), acc)
        );
      } else if ((al_fx_sub(co, i) == int64_t{1}) && (al_at(s, i) == int64_t{85})) {
        return xa_be_a64_parse_rt_data(
          s,
          al_fx_add(end, int64_t{1}),
          n,
          al_cons(al_list(
            al_sym("u64"),
            xa_be_a64_parse_uint(s, al_fx_add(co, int64_t{1}), end, int64_t{0})
          ), acc)
        );
      } else if ((al_fx_sub(co, i) == int64_t{1}) && (al_at(s, i) == int64_t{90})) {
        return xa_be_a64_parse_rt_data(
          s,
          al_fx_add(end, int64_t{1}),
          n,
          al_cons(al_list(
            al_sym("zeros"),
            xa_be_a64_parse_uint(s, al_fx_add(co, int64_t{1}), end, int64_t{0})
          ), acc)
        );
      } else {
        const auto tag = al_at(s, al_fx_add(co, int64_t{1}));
        const auto acc1 = al_cons(al_list(al_sym("lbl"), nm), acc);
        if (tag == int64_t{48}) {
          return xa_be_a64_parse_rt_data(
            s,
            al_fx_add(end, int64_t{1}),
            n,
            al_cons(al_list(al_sym("u64"), int64_t{0}), acc1)
          );
        } else if (tag == int64_t{108}) {
          return xa_be_a64_parse_rt_data(s, al_fx_add(end, int64_t{1}), n, acc1);
        } else if (tag == int64_t{117}) {
          return xa_be_a64_parse_rt_data(
            s,
            al_fx_add(end, int64_t{1}),
            n,
            al_cons(al_list(
              al_sym("u64"),
              xa_be_a64_parse_uint(s, al_fx_add(co, int64_t{2}), end, int64_t{0})
            ), acc1)
          );
        } else if (tag == int64_t{109}) {
          return xa_be_a64_parse_rt_data(
            s,
            al_fx_add(end, int64_t{1}),
            n,
            al_cons(al_list(
              al_sym("u64"),
              al_fx_sub(int64_t{0}, xa_be_a64_parse_uint(s, al_fx_add(co, int64_t{2}), end, int64_t{0}))
            ), acc1)
          );
        } else {
          return xa_be_a64_parse_rt_data(
            s,
            al_fx_add(end, int64_t{1}),
            n,
            al_cons(al_list(
              al_sym("zeros"),
              xa_be_a64_parse_uint(s, al_fx_add(co, int64_t{2}), end, int64_t{0})
            ), acc1)
          );
        }
      }
    }
  }
}

// local
[[nodiscard]] AlVal xa_be_a64_parse_rt_data_str(auto s) {
  return xa_be_a64_parse_rt_data(s, int64_t{0}, al_len(s), nullptr);
}

// local
[[nodiscard]] AlVal xa_be_a64_rt_data_globals_base_core() {
  return xa_be_a64_parse_rt_data_str("A a64_static_roots_start:l rt_static_roots_start:l rt_val_t:u7 rt_user_cli_list:u7 rt_cli_call_args:u7 rt_ffi_state_root:u7 rt_static_roots_end:l rt_cli_argc:0 rt_cli_argv:0 rt_cli_envp:0 rt_main_stk_limit:0 rt_nur_rsv_base:0 rt_nur_rsv_end:0 rt_arena_epoch_gen:0 rt_const_frozen:0 rt_perm_lock:0 rt_perm_ptr:0 rt_perm_end:0 rt_sym_lock:0 rt_sym_buckets:0 rt_hash_seed:0 rt_semi_size:u33554432 rt_multicore_active:0 rt_weak_swept:0 rt_node_id:0 rt_next_local_id:u2 rt_ffi_handle_next_gen:0 rt_actor_lock:0 rt_actor_buckets:z8192 rt_mon_fl_lock:0 rt_mon_freelist:0 rt_msg_slab_lock:0 rt_msg_slab_head:0 rt_msg_slab_cnt:0 rt_xf_blk_lock:0 rt_xf_blk_head:z40 rt_xf_blk_cnt:z40 rt_dead_thr_lock:0 rt_dead_thr_head:0 rt_pool_lock:0 rt_pool_inited:0 rt_pool_nworkers:0 rt_pool_wake_seq:0 rt_pool_l0_lock:0 rt_pool_l0_job:0 rt_pool_l0_gen:0 rt_pool_l0_done:0 rt_pool_l0_scratch:0 rt_pool_l0_inline_job:z2112 rt_pool_l1_lock:0 rt_pool_l1_job:0 rt_pool_l1_done:0 rt_pool_l1_helpers:0 rt_pool_l1_inline_job:z320 rt_pool_fut_lock:0 rt_pool_fut_ring:0 rt_pool_fut_head:0 rt_pool_fut_tail:0 rt_peer_lock:0 rt_peer_buckets:z2048 rt_listen_fd:m1 rt_ext_bytes_default_reg:l B:TYBTXE2R U:549755813889 U:0 U:1 U:1 U:536870912 U:0 Z:24 U:1 Z:40 rt_ext_bytes_reg_ptr:0 rt_ext_bytes_state:0 rt_mut_bytes_gen:0 rt_listen_port:0 rt_tcp_conn_cnt:0 rt_remote_pend:0 rt_cpend_next:0 rt_conn_pend:z2048 rt_hs_next:0 rt_hs_slots:z256 rt_ux_fd_lock:0 rt_ux_fd_generation:0 rt_unix_fd_tab:z32768 rt_shm_generation:0 rt_shm_tab:z2048 rt_proc_lock:0 rt_proc_generation:0 rt_rl_stdin_poison:0 rt_media_hw_flags:0 rt_proc_tab:z2048 rt_mmap_tab:z8208 rt_uring_tab:z8208 rt_slab_pool:z544 rt_opt_sbworker:0 a64_opt_call_cstr:0 a64_opt_out_cstr:0 a64_opt_outelf_cstr:0 a64_opt_outelfhex_cstr:0 a64_opt_jit_cstr:0 a64_opt_bench:0 a64_opt_gcstats:0 a64_opt_raw:0 a64_opt_fmtprog:0 a64_opt_profile:0 a64_opt_profjson:0 a64_opt_compd:0 a64_opt_rinit:0 a64_opt_rstep:0 a64_opt_rreply:0 a64_opt_tsep:0 a64_opt_sfile:0 a64_bench_t0:z16 a64_bench_t1:z16 ");
}

/// Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`.
[[nodiscard]] AlVal xa_be_a64_rt_jsym_strs_loop(auto syms, auto idx, auto acc) {
  if (al_is_null(syms)) {
    return acc;
  } else {
    const auto cstr = xa_be_a64_rt_cstr_data(al_cat(".La_jsym_", al_str(idx)), al_head(syms));
    return xa_be_a64_rt_jsym_strs_loop(
      al_tail(syms),
      al_fx_add(idx, int64_t{1}),
      xa_rev_prepend(cstr, acc)
    );
  }
}

/// Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table.
[[nodiscard]] AlVal xa_be_a64_rt_jsym_ents_loop(auto syms, auto idx, auto acc) {
  if (al_is_null(syms)) {
    return al_reverse(al_cons(al_list(al_sym("u64"), int64_t{0}), al_cons(al_list(al_sym("u64"), int64_t{0}), acc)));
  } else {
    const auto clbl = al_cat(".La_jsym_", al_str(idx));
    return xa_be_a64_rt_jsym_ents_loop(
      al_tail(syms),
      al_fx_add(idx, int64_t{1}),
      al_cons(al_list(al_sym("addr"), al_head(syms)), al_cons(al_list(al_sym("addr"), clbl), acc))
    );
  }
}

/// Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel.
[[nodiscard]] AlVal xa_be_a64_rt_jit_symtab_data(auto syms) {
  const auto s0 = xa_rev_prepend(xa_be_a64_rt_cstr_data(".La_jsym_arch", "__xa_arch_a64"), nullptr);
  const auto s1 = al_reverse(xa_be_a64_rt_jsym_strs_loop(syms, int64_t{0}, s0));
  const auto hdr = al_list(
    al_list(al_sym("align8")),
    al_list(al_sym("lbl"), "rt_jit_symtab"),
    al_list(al_sym("addr"), ".La_jsym_arch"),
    al_list(al_sym("u64"), int64_t{1})
  );
  const auto ents = xa_be_a64_rt_jsym_ents_loop(syms, int64_t{0}, nullptr);
  return xa_append_fast(s1, xa_append_fast(hdr, ents));
}

/// Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab)
/// with `tgt-desc` and `minos` selecting static Apple HW feature baselines.
[[nodiscard]] AlVal xa_be_a64_rt_data_for_opts_tgt(auto bclo_refs, auto jit_syms, auto tgt_desc, auto minos) {
  const auto bclo_data = al_if(al_is_null(bclo_refs), [&]() { return nullptr; }, [&]() { return xa_be_a64_rt_bclo_data_loop(bclo_refs, xa_air_rt_bclo_table(), AlMap{}, nullptr); });
  const auto symtab_data = [&]() -> AlVal {
    if (al_is_null(jit_syms)) {
      return al_list(
        al_list(al_sym("align8")),
        al_list(al_sym("lbl"), "rt_jit_symtab"),
        al_list(al_sym("u64"), int64_t{0}),
        al_list(al_sym("u64"), int64_t{0})
      );
    } else {
      return xa_be_a64_rt_jit_symtab_data(jit_syms);
    }
  }();
  return xa_append_fast(
    al_list(
      al_list(al_sym("align8")),
      al_list(al_sym("lbl"), "a64_str_t_raw"),
      al_list(al_sym("bytes"), "t"),
      al_list(al_sym("zeros"), int64_t{7}),
      al_list(al_sym("lbl"), "a64_str_ok_raw"),
      al_list(al_sym("bytes"), "ok"),
      al_list(al_sym("zeros"), int64_t{6}),
      al_list(al_sym("lbl"), "a64_str_err_raw"),
      al_list(al_sym("bytes"), "err"),
      al_list(al_sym("zeros"), int64_t{5}),
      al_list(al_sym("lbl"), "rt_str_empty"),
      al_list(al_sym("u64"), int64_t{6160}),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_val_empty_str"),
      al_list(al_sym("u64"), int64_t{7})
    ),
    xa_append_fast(
      xa_be_a64_rt_data_strs(),
      xa_append_fast(
        xa_be_a64_rt_data_globals_base_tgt(tgt_desc, minos),
        xa_append_fast(bclo_data, symtab_data)
      )
    )
  );
}

/// Assemble all static runtime `.data` forms with default Linux/Android conservative HW flags.
[[nodiscard]] AlVal xa_be_a64_rt_data_for_opts(auto bclo_refs, auto jit_syms) {
  return xa_be_a64_rt_data_for_opts_tgt(bclo_refs, jit_syms, nullptr, nullptr);
}

/// Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
/// handle table, init error buffer) for relocatable AArch64 objects; the 8 KiB futex parking table only on Apple
/// targets. Static zero-libc ELF binaries never reference any of them.
[[nodiscard]] AlVal xa_be_a64_rt_data_pal(auto apple_p) {
  return xa_append_fast(
    al_list(
      al_list(al_sym("align8")),
      al_list(al_sym("lbl"), "rt_perm_chunk_head"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_lifecycle_lock"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_init_state"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_err_active"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_init_owner"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_tc_count"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_tc_key"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_thr_live"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_stopping"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_pool_stop"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_orphan_msgs"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_has_fsgsbase"),
      al_list(al_sym("u64"), int64_t{0}),
      al_list(al_sym("lbl"), "rt_lib_pool_thr"),
      al_list(al_sym("zeros"), int64_t{128}),
      al_list(al_sym("lbl"), "rt_lib_init_errbuf"),
      al_list(al_sym("zeros"), int64_t{256})
    ),
    [&]() -> AlVal {
      if (al_truthy(apple_p)) {
        return al_list(
          al_list(al_sym("align16")),
          al_list(al_sym("lbl"), "rt_pal_futex_table"),
          al_list(al_sym("zeros"), int64_t{8192})
        );
      } else {
        return nullptr;
      }
    }()
  );
}

/// Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols.
[[nodiscard]] AlVal xa_be_a64_rt_data_for(auto bclo_refs) {
  return xa_be_a64_rt_data_for_opts(bclo_refs, nullptr);
}

/// Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
/// mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir() {
  return xa_be_a64_tramp_start_ir_opts(nullptr);
}

/// Emit `_start` and the CLI dispatcher for AArch64 Linux ELFs (`cli-main-p` drops generic CLI, `dd-p` keeps `--` scan).
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_opts_dd(auto cli_main_p, auto dd_p) {
  return xa_append_fast(
    xa_be_a64_tramp_start_ir_p1(),
    xa_append_fast(
      xa_be_a64_tramp_start_ir_p2(),
      xa_append_fast(
        xa_be_a64_tramp_start_ir_p3_opts(cli_main_p, dd_p),
        [&]() -> AlVal {
          if (al_truthy(cli_main_p)) {
            return xa_be_a64_tramp_start_exit_ir();
          } else {
            return xa_append_fast(
              xa_be_a64_tramp_start_cli_scan_ir(),
              xa_append_fast(
                xa_be_a64_tramp_start_ir_p4(),
                xa_append_fast(
                  xa_be_a64_tramp_start_ir_p5(),
                  xa_append_fast(
                    xa_be_a64_tramp_start_ir_p6(),
                    xa_append_fast(
                      xa_be_a64_tramp_start_ir_p7(),
                      xa_append_fast(xa_be_a64_tramp_start_ir_p8(), xa_be_a64_tramp_start_ir_p9())
                    )
                  )
                )
              )
            );
          }
        }()
      )
    )
  );
}

/// Omit generic dispatch when the export table is known to contain the custom CLI entry.
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_opts(auto cli_main_p) {
  return xa_be_a64_tramp_start_ir_opts_dd(cli_main_p, true);
}

/// Part 1 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Helper: a64_cstr_eq(x0=s1, x1=s2) -> x0=1|0.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p1() {
  return xa_std_parse_lisp("(lbl\"a64_cstr_eq\")(movz 2 0 0)(lbl\".La_ceq_lp\")(ldr-rb 3 0 2 0)(ldr-rb 4 1 2 0)(cmp-r 3 4)(bcond\"ne\"\".La_ceq_no\")(add-i 2 2 1)(cbnz 3\".La_ceq_lp\")(movz 0 1 0)(ret)(lbl\".La_ceq_no\")(movz 0 0 0)(ret)(lbl\"a64_write_cstr_raw\")(movn 2 0 0)(lbl\".La_wcr_lp\")(add-i 2 2 1)(ldr-rb 3 1 2 0)(cbnz 3\".La_wcr_lp\")(movz 8 64 0)(svc 0)(ret)(lbl\"a64_write_u64\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(str-x 0 31 0)(mov-rr 3 29)(movz 4 10 0)(movz 5 0 0)(lbl\".La_wu_lp\")(udiv 6 1 4)(msub 7 6 4 1)(add-i 7 7 48)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(mov-rr 1 6)(cbnz 1\".La_wu_lp\")(lbl\".La_wu_pad\")(cmp-r 5 2)(bcond\"ge\"\".La_wu_wr\")(movz 7 48 0)(sub-i 3 3 1)(str-b 7 3 0)(add-i 5 5 1)(b\".La_wu_pad\")(lbl\".La_wu_wr\")(ldr-x 0 31 0)(mov-rr 1 3)(mov-rr 2 5)(movz 8 64 0)(svc 0)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"a64_gc_kv\")(mov-rr 21 30)(movz 0 2 0)(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 19)(movz 2 1 0)(mov-rr 30 21)(b\"a64_write_u64\")(lbl\"_start\")(ldr-x 19 31 0)(add-i 20 31 8)(adr-lbl 16\"rt_cli_argc\")(str-x 19 16 0)(adr-lbl 16\"rt_cli_argv\")(str-x 20 16 0)(add-i 0 19 1)(add-r-lsl 0 20 0 3)(adr-lbl 16\"rt_cli_envp\")(str-x 0 16 0)(bl\"a64_detect_cpu_features\")(movz 21 64 1)(movz 23 0 0)(movz 22 1 0)(lbl\".La_m4a_arg_lp\")(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 1)(cmp-i 0 45)(bcond\"eq\"\".La_m4a_arg_dd\")(cmp-i 0 115)(bcond\"ne\"\".La_m4a_arg_nx\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_dd\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_m4a_arg_dn\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_sbworker\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_m4a_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"rt_opt_sbworker\")(str-x 16 17 0)(b\".La_m4a_arg_nx\")(lbl\".La_m4a_chk_gcsz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_m4a_arg_sz\")(b\".La_m4a_arg_nx\")(lbl\".La_m4a_arg_sz\")(add-i 22 22 1)(cmp-r 22 19)(bcond\"ge\"\".La_m4a_arg_dn\")(add-r-lsl 9 20 22 3)");
}

/// Part 2 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), continuing into: Allocate 131072B TC via mmap (syscall 222 on Linux AArch64).
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p2() {
  return xa_std_parse_lisp("(ldr-x 9 9 0)(cmp-i 9 0)(bcond\"eq\"\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(movz 4 16384 1)(lbl\".La_m4a_num_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 48)(bcond\"lt\"\".La_m4a_num_dn\")(cmp-i 2 57)(bcond\"gt\"\".La_m4a_num_dn\")(cmp-i 1 18)(bcond\"lt\"\".La_m4a_num_dig\")(mov-rr 0 4)(b\".La_m4a_num_nx\")(lbl\".La_m4a_num_dig\")(sub-i 2 2 48)(mul 0 0 3)(add-r 0 0 2)(cmp-r 0 4)(bcond\"le\"\".La_m4a_num_nx\")(mov-rr 0 4)(lbl\".La_m4a_num_nx\")(add-i 1 1 1)(b\".La_m4a_num_lp\")(lbl\".La_m4a_num_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_m4a_arg_nx\")(movz 3 1 1)(cmp-r 0 3)(bcond\"cs\"\".La_m4a_num_ok\")(mov-rr 0 3)(lbl\".La_m4a_num_ok\")(add-i 0 0 4095)(and-bm 21 0 52 51)(movz 23 1 0)(lbl\".La_m4a_arg_nx\")(add-i 22 22 1)(b\".La_m4a_arg_lp\")(lbl\".La_m4a_arg_dn\")(movz 0 0 0)(movz 1 2 1)(movz 2 3 0)(movz 3 34 0)(movn 4 0 0)(movz 5 0 0)(movz 8 222 0)(svc 0)(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(mov-rr 28 0)(str-x 28 28 0)(msr-tpidr 28)(add-i12 16 28 15)(movz 17 7 0)(str-x 17 16 4040)(mov-rr 0 21)(bl\"rt_w1s_init_heap\")(cmp-i 0 0)(bcond\"le\"\".La_m4a_oom\")(add-r 1 0 21)(str-x 0 28 16)(str-x 1 28 24)(str-x 21 28 32)(mov-rr 27 0)(mov-rr 26 1)(cmp-i 23 0)(bcond\"eq\"\".La_m4a_semi_ok\")(adr-lbl 16\"rt_semi_size\")(str-x 21 16 0)(lbl\".La_m4a_semi_ok\")(mov-rr 0 31)(sub-i12 0 0 1536)(str-x 0 28 504)(adr-lbl 0\"rt_str_empty\")(add-i 0 0 2)(adr-lbl 16\"rt_val_empty_str\")(str-x 0 16 0)(movz 29 0 0)(movz 30 0 0)(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 48)(movz 16 4 0)(stur-x 16 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(stur-x 16 29 -24)(stur-x 16 29 -32)(stur-x 16 29 -40)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)");
}

/// Initialize telemetry, the top-level program and argv, then look up the custom CLI entry.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p3_opts(auto cli_main_p, auto dd_p) {
  return xa_append_fast(
    al_list(
      al_list(al_sym("bl"), "rt_sigaction_ign_pipe"),
      al_list(al_sym("bl"), "rt_init_main_stk"),
      al_list(al_sym("bl"), "rt_cli_env_telemetry"),
      al_list(al_sym("tbz"), int64_t{0}, int64_t{0}, ".La_env_nogc"),
      al_list(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
      al_list(al_sym("adr-lbl"), int64_t{17}, "a64_opt_gcstats"),
      al_list(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{0}),
      al_list(al_sym("lbl"), ".La_env_nogc"),
      al_list(al_sym("tbz"), int64_t{0}, int64_t{1}, ".La_env_noprof"),
      al_list(al_sym("movz"), int64_t{16}, int64_t{1}, int64_t{0}),
      al_list(al_sym("adr-lbl"), int64_t{17}, "a64_opt_profile"),
      al_list(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{0}),
      al_list(al_sym("adr-lbl"), int64_t{17}, "a64_opt_profjson"),
      al_list(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{0}),
      al_list(al_sym("lbl"), ".La_env_noprof"),
      al_list(al_sym("adr-lbl"), int64_t{0}, "a64_str_t_raw"),
      al_list(al_sym("movz"), int64_t{1}, int64_t{1}, int64_t{0}),
      al_list(al_sym("bl"), "rt_intern_buf"),
      al_list(al_sym("adr-lbl"), int64_t{16}, "rt_val_t"),
      al_list(al_sym("str-x"), int64_t{0}, int64_t{16}, int64_t{0})
    ),
    xa_append_fast(
      [&]() -> AlVal {
        if (al_truthy(dd_p)) {
          return al_list(
            al_list(al_sym("movz"), int64_t{23}, int64_t{1}, int64_t{0}),
            al_list(al_sym("adr-lbl"), int64_t{16}, "rt_cli_argc"),
            al_list(al_sym("ldr-x"), int64_t{24}, int64_t{16}, int64_t{0}),
            al_list(al_sym("adr-lbl"), int64_t{16}, "rt_cli_argv"),
            al_list(al_sym("ldr-x"), int64_t{25}, int64_t{16}, int64_t{0}),
            al_list(al_sym("lbl"), ".La_cli_dd_find"),
            al_list(al_sym("cmp-r"), int64_t{23}, int64_t{24}),
            al_list(al_sym("bcond"), "ge", ".La_cli_dd_done"),
            al_list(al_sym("add-r-lsl"), int64_t{16}, int64_t{25}, int64_t{23}, int64_t{3}),
            al_list(al_sym("ldr-x"), int64_t{0}, int64_t{16}, int64_t{0}),
            al_list(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
            al_list(al_sym("bcond"), "eq", ".La_cli_dd_done"),
            al_list(al_sym("adr-lbl"), int64_t{1}, "a64_fl_dashdash"),
            al_list(al_sym("bl"), "a64_cstr_eq"),
            al_list(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
            al_list(al_sym("bcond"), "ne", ".La_cli_dd_found"),
            al_list(al_sym("add-i"), int64_t{23}, int64_t{23}, int64_t{1}),
            al_list(al_sym("b"), ".La_cli_dd_find"),
            al_list(al_sym("lbl"), ".La_cli_dd_found"),
            al_list(al_sym("add-i"), int64_t{23}, int64_t{23}, int64_t{1}),
            al_list(al_sym("sub-i"), int64_t{24}, int64_t{24}, int64_t{1}),
            al_list(al_sym("lbl"), ".La_cli_dd_build"),
            al_list(al_sym("cmp-r"), int64_t{24}, int64_t{23}),
            al_list(al_sym("bcond"), "lt", ".La_cli_dd_done"),
            al_list(al_sym("add-r-lsl"), int64_t{16}, int64_t{25}, int64_t{24}, int64_t{3}),
            al_list(al_sym("ldr-x"), int64_t{0}, int64_t{16}, int64_t{0}),
            al_list(al_sym("bl"), "rt_w1s_str_from_cstr"),
            al_list(al_sym("adr-lbl"), int64_t{16}, "rt_user_cli_list"),
            al_list(al_sym("ldr-x"), int64_t{1}, int64_t{16}, int64_t{0}),
            al_list(al_sym("bl"), "rt_b_cons"),
            al_list(al_sym("adr-lbl"), int64_t{16}, "rt_user_cli_list"),
            al_list(al_sym("str-x"), int64_t{0}, int64_t{16}, int64_t{0}),
            al_list(al_sym("sub-i"), int64_t{24}, int64_t{24}, int64_t{1}),
            al_list(al_sym("b"), ".La_cli_dd_build"),
            al_list(al_sym("lbl"), ".La_cli_dd_done")
          );
        } else {
          return nullptr;
        }
      }(),
      al_list(
        al_list(al_sym("bl"), "xa_init_program"),
        al_list(al_sym("bl"), "rt_freeze_const_globals"),
        al_list(al_sym("adr-lbl"), int64_t{16}, "rt_opt_sbworker"),
        al_list(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{0}),
        al_list(al_sym("cmp-i"), int64_t{16}, int64_t{0}),
        al_list(al_sym("bcond"), "eq", ".La_cli_sbw_done"),
        al_list(al_sym("bl"), "rt_sandbox_worker_main"),
        al_list(al_sym("b"), ".La_cli_exit0"),
        al_list(al_sym("lbl"), ".La_cli_sbw_done"),
        al_list(al_sym("adr-lbl"), int64_t{0}, "xa_exports_table"),
        al_list(al_sym("adr-lbl"), int64_t{1}, "a64_cstr_xa_cli_main"),
        al_list(al_sym("bl"), "rt_find_export"),
        al_list(al_sym("cmp-i"), int64_t{0}, int64_t{0}),
        al_list(
          al_sym("bcond"),
          "eq",
          (al_truthy(cli_main_p) ? ".La_cli_exit0" : ".La_cli_nocli")
        ),
        al_list(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
        al_list(al_sym("mov-rr"), int64_t{2}, int64_t{31}),
        al_list(al_sym("bl"), "rt_call_clo"),
        al_list(al_sym("mov-rr"), int64_t{25}, int64_t{0}),
        al_list(al_sym("b"), ".La_cli_after_call")
      )
    )
  );
}

/// Without a custom CLI, validate and scan the native runtime options.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_cli_scan_ir() {
  return xa_std_parse_lisp("(lbl\".La_cli_nocli\")(bl\"rt_cli_validate_flags\")(movz 23 1 0)(adr-lbl 16\"rt_cli_argc\")(ldr-x 24 16 0)(adr-lbl 16\"rt_cli_argv\")(ldr-x 25 16 0)(lbl\".La_cli_fl_lp\")(cmp-r 23 24)(bcond\"ge\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_dn\")(adr-lbl 1\"a64_fl_dashdash\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_fl_dn\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_gcstats\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_gcsz\")(movz 16 1 0)(adr-lbl 17\"a64_opt_gcstats\")(str-x 16 17 0)(b\".La_cli_fl_nx\")");
}

/// Part 4 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --gc-size / --gc-thresh / -s (skip value).
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p4() {
  return xa_std_parse_lisp("(lbl\".La_cli_chk_gcsz\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(ldr-b 0 9 0)(cmp-i 0 45)(bcond\"ne\"\".La_cli_chk_raw\")(ldr-b 0 9 1)(cmp-i 0 115)(bcond\"ne\"\".La_cli_chk_gcsz2\")(ldr-b 0 9 2)(cmp-i 0 0)(bcond\"eq\"\".La_cli_skip_val\")(b\".La_cli_chk_raw\")(lbl\".La_cli_chk_gcsz2\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcsize\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_skip_val\")(mov-rr 0 9)(adr-lbl 1\"a64_fl_gcthresh\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_raw\")(lbl\".La_cli_skip_val\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_raw\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_raw\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_call\")(movz 16 1 0)(adr-lbl 17\"a64_opt_raw\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_call\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_call\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_arg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_call_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_arg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_arg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_iarg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_iarg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_intarg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_args\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_string_to_number\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")");
}

/// Part 5 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --args.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p5() {
  return xa_std_parse_lisp("(lbl\".La_cli_chk_args\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_args\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_bench\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_w1s_str_from_cstr\")(bl\"rt_b_parse_lisp\")(bl\"rt_cli_args_list\")(stur-x 0 29 -32)(lbl\".La_cli_args_lp\")(ldur-x 0 29 -32)(and-bm 16 0 0 2)(cmp-i 16 1)(bcond\"ne\"\".La_cli_fl_nx\")(bl\"rt_b_car\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(ldur-x 0 29 -32)(bl\"rt_b_cdr\")(stur-x 0 29 -32)(b\".La_cli_args_lp\")(lbl\".La_cli_chk_bench\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_bench\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 9 16 0)(movz 0 0 0)(movz 1 0 0)(movz 3 10 0)(lbl\".La_cli_bn_lp\")(add-r 16 9 1)(ldr-b 2 16 0)(cmp-i 2 0)(bcond\"eq\"\".La_cli_bn_dn\")(sub-i 2 2 48)(cmp-i 2 9)(bcond\"hi\"\".La_cli_bad\")(mul 0 0 3)(add-r 0 0 2)(add-i 1 1 1)(cmp-i 1 18)(bcond\"hi\"\".La_cli_bad\")(b\".La_cli_bn_lp\")(lbl\".La_cli_bn_dn\")(cmp-i 1 0)(bcond\"eq\"\".La_cli_bad\")(adr-lbl 16\"a64_opt_bench\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"ne\"\".La_cli_do_filearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_filearg2\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnfilearg\")(lbl\".La_cli_do_filearg\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_alnfilearg\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnfilearg\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_alnmanifest\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")");
}

/// Part 6 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --aln-manifest.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p6() {
  return xa_std_parse_lisp("(lbl\".La_cli_chk_alnmanifest\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_alnmanifest\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_out\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(bl\"rt_cli_aln_manifest\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_b_cons\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_out\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_out\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelf\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_out_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelf\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelf\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_outelfhex\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_outelfhex\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_outelfhex\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_jitaln\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_jitaln\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_jitaln\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_prof\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_jit_cstr\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_prof\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_profj\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_profj\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_profjson\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_fmtprog\")(movz 16 1 0)(adr-lbl 17\"a64_opt_profile\")(str-x 16 17 0)(adr-lbl 17\"a64_opt_profjson\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_fmtprog\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_fmtprog\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_compd\")(movz 16 1 0)(adr-lbl 17\"a64_opt_fmtprog\")(str-x 16 17 0)(b\".La_cli_fl_nx\")");
}

/// Part 7 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: --compile-daemon.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p7() {
  return xa_std_parse_lisp("(lbl\".La_cli_chk_compd\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_compd\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rinit\")(movz 16 1 0)(adr-lbl 17\"a64_opt_compd\")(str-x 16 17 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rinit\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rinit\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rstep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rinit\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rstep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rstep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_rreply\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rstep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_rreply\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_rreply\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_tsep\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_rreply\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_tsep\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_tsep\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_sfile\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_tsep\")(str-x 0 16 0)(b\".La_cli_fl_nx\")(lbl\".La_cli_chk_sfile\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 1\"a64_fl_sfile\")(bl\"a64_cstr_eq\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_fl_nx\")(add-i 23 23 1)(cmp-r 23 24)(bcond\"ge\"\".La_cli_bad\")(add-r-lsl 16 25 23 3)(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_sfile\")(str-x 0 16 0)(lbl\".La_cli_fl_nx\")(add-i 23 23 1)(b\".La_cli_fl_lp\")(lbl\".La_cli_fl_dn\")(adr-lbl 16\"rt_cli_call_args\")(ldr-x 0 16 0)(bl\"rt_b_reverse\")(adr-lbl 16\"rt_cli_call_args\")(str-x 0 16 0)(movz 25 7 0)(adr-lbl 16\"a64_opt_compd\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dorepl\")(bl\"rt_cli_run_comp_daemon\")(b\".La_cli_after_call\")");
}

/// Part 8 of 9 of the `xa-be-a64-tramp-start-ir` instruction list (concatenated in order), starting at: Dispatch --repl-init if specified.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p8() {
  return xa_std_parse_lisp("(lbl\".La_cli_chk_dorepl\")(adr-lbl 16\"a64_opt_rinit\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_rstep\")(ldr-x 1 16 0)(adr-lbl 16\"a64_opt_rreply\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_tsep\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_sfile\")(ldr-x 4 16 0)(adr-lbl 16\"a64_opt_raw\")(ldr-x 5 16 0)(bl\"rt_cli_run_repl\")(b\".La_cli_after_call\")(lbl\".La_cli_chk_dojit\")(adr-lbl 16\"a64_opt_jit_cstr\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_chk_docall\")(bl\"rt_cli_aln_file_arg\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 2 16 0)(bl\"rt_w2s_jit_cli_exec\")(stur-x 0 29 -24)(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(b\".La_cli_print_res\")(lbl\".La_cli_chk_docall\")(adr-lbl 16\"a64_opt_call_cstr\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_after_call\")(adr-lbl 0\"xa_exports_table\")(bl\"rt_find_export\")(cmp-i 0 0)(bcond\"eq\"\".La_cli_bad_call\")(stur-x 0 29 -16)(adr-lbl 16\"a64_opt_bench\")(ldr-x 23 16 0)(cmp-i 23 0)(bcond\"gt\"\".La_cli_have_it\")(movz 23 1 0)(lbl\".La_cli_have_it\")(mov-rr 24 23)(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_blp\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t0\")(movz 8 113 0)(svc 0)(lbl\".La_cli_blp\")(ldur-x 0 29 -16)(adr-lbl 16\"rt_cli_call_args\")(ldr-x 1 16 0)(bl\"rt_apply_list\")(stur-x 0 29 -24)(sub-i 23 23 1)(cmp-i 23 0)(bcond\"gt\"\".La_cli_blp\")(adr-lbl 16\"a64_opt_bench\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"le\"\".La_cli_print_res\")(movz 0 1 0)(adr-lbl 1\"a64_bench_t1\")(movz 8 113 0)(svc 0)(adr-lbl 16\"a64_bench_t0\")(adr-lbl 17\"a64_bench_t1\")(ldr-x 0 17 0)(ldr-x 1 16 0)(sub-r 0 0 1)(movz 2 51712 0)(movk 2 15258 1)(mul 0 0 2)(ldr-x 1 17 8)(ldr-x 2 16 8)(sub-r 1 1 2)(add-r 0 0 1)(movz 2 1000 0)(mul 1 24 2)(udiv 0 0 1)(udiv 23 0 2)(msub 24 23 2 0)(movz 0 2 0)(adr-lbl 1\"a64_msg_bench_pfx\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 23)(movz 2 1 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_dot\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(mov-rr 1 24)(movz 2 3 0)(bl\"a64_write_u64\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")");
}

/// Emit/print the generic call result, clean up any JIT buffer, then emit the common epilogue.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_ir_p9() {
  return xa_append_fast(xa_be_a64_tramp_start_result_ir(), xa_be_a64_tramp_start_exit_ir());
}

/// Emit the generic dispatcher's result and release any CLI-owned JIT buffer.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_result_ir() {
  return xa_std_parse_lisp("(lbl\".La_cli_print_res\")(ldur-x 0 29 -24)(adr-lbl 16\"a64_opt_fmtprog\")(ldr-x 1 16 0)(cmp-i 1 0)(bcond\"eq\"\".La_cli_use_raw\")(movz 1 2 0)(b\".La_cli_raw_ok\")(lbl\".La_cli_use_raw\")(adr-lbl 16\"a64_opt_raw\")(ldr-x 1 16 0)(lbl\".La_cli_raw_ok\")(adr-lbl 16\"a64_opt_out_cstr\")(ldr-x 2 16 0)(adr-lbl 16\"a64_opt_outelf_cstr\")(ldr-x 3 16 0)(adr-lbl 16\"a64_opt_outelfhex_cstr\")(ldr-x 4 16 0)(bl\"rt_cli_emit_result\")(bl\"rt_w2s_jit_cli_cleanup\")");
}

/// Share profile/GC reports, process exit, and startup failure handling across CLI layouts.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_start_exit_ir() {
  return xa_std_parse_lisp("(lbl\".La_cli_after_call\")(adr-lbl 16\"a64_opt_profile\")(ldr-x 0 16 0)(adr-lbl 16\"a64_opt_profjson\")(ldr-x 1 16 0)(orr-r 16 0 1)(cmp-i 16 0)(bcond\"eq\"\".La_cli_chk_gcst\")(mov-rr 0 1)(bl\"rt_print_profile\")(lbl\".La_cli_chk_gcst\")(adr-lbl 16\"a64_opt_gcstats\")(ldr-x 0 16 0)(cmp-i 0 0)(bcond\"eq\"\".La_cli_exit_ret\")(ldr-x 19 28 144)(ldr-x 2 28 152)(add-r 19 19 2)(adr-lbl 1\"a64_msg_gccoll_pfx\")(bl\"a64_gc_kv\")(ldr-x 19 28 144)(adr-lbl 1\"a64_msg_gc_minor\")(bl\"a64_gc_kv\")(ldr-x 19 28 152)(adr-lbl 1\"a64_msg_gc_major\")(bl\"a64_gc_kv\")(ldr-x 19 28 160)(ldr-x 2 28 16)(sub-r 3 27 2)(add-r 19 19 3)(adr-lbl 1\"a64_msg_gc_alloc\")(bl\"a64_gc_kv\")(ldr-x 19 28 168)(adr-lbl 1\"a64_msg_gc_live\")(bl\"a64_gc_kv\")(adr-lbl 16\"rt_weak_swept\")(ldr-x 19 16 0)(adr-lbl 1\"a64_msg_gc_wswept\")(bl\"a64_gc_kv\")(movz 20 4432 0)(movk 20 1 1)(add-r 20 28 20)(ldr-x 19 20 0)(adr-lbl 1\"a64_msg_gc_tpeak\")(bl\"a64_gc_kv\")(ldr-x 19 20 8)(adr-lbl 1\"a64_msg_gc_plos\")(bl\"a64_gc_kv\")(ldr-x 19 20 16)(adr-lbl 1\"a64_msg_gc_apeak\")(bl\"a64_gc_kv\")(movz 0 2 0)(adr-lbl 1\"a64_msg_nl\")(bl\"a64_write_cstr_raw\")(lbl\".La_cli_exit_ret\")(and-bm 16 25 0 2)(cmp-i 16 0)(bcond\"ne\"\".La_cli_exit0\")(movz 16 3 0)(asrv 0 25 16)(movz 8 94 0)(svc 0)(lbl\".La_cli_exit0\")(movz 0 0 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad_call\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_call\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)(lbl\".La_cli_bad\")(movz 0 2 0)(adr-lbl 1\"a64_msg_bad_cli\")(bl\"a64_write_cstr_raw\")(movz 0 2 0)(movz 8 94 0)(svc 0)(lbl\".La_m4a_oom\")(movz 0 2 0)(adr-lbl 1\"a64_msg_init_oom\")(bl\"a64_write_cstr_raw\")(movz 0 1 0)(movz 8 94 0)(svc 0)");
}

/// Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
/// `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir() {
  return xa_append_fast(
    xa_be_a64_tramp_core_ir_p1(),
    xa_append_fast(
      xa_be_a64_tramp_core_ir_p2(),
      xa_append_fast(
        xa_be_a64_tramp_core_ir_p3(),
        xa_append_fast(xa_be_a64_tramp_core_ir_p4(), xa_be_a64_tramp_core_ir_p5())
      )
    )
  );
}

/// Part 1 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: GC entrypoint (counted N=4 frame saving x19..x22).
// local
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p1() {
  return sexp(
    sexp(al_sym("lbl"), "rt_gc_entry"),
    sexp(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    sexp(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}),
    sexp(al_sym("movz"), int64_t{16}, int64_t{4}, int64_t{0}),
    sexp(al_sym("stp-off"), int64_t{19}, int64_t{16}, int64_t{29}, int64_t{-2}),
    sexp(al_sym("stp-off"), int64_t{21}, int64_t{20}, int64_t{29}, int64_t{-4}),
    sexp(al_sym("stur-x"), int64_t{22}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("bl"), "rt_gc_run"),
    sexp(al_sym("ldp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
    sexp(al_sym("ldp-off"), int64_t{22}, int64_t{21}, int64_t{29}, int64_t{-5}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    sexp(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    sexp(al_sym("ret")),
    sexp(al_sym("lbl"), "rt_call_clo"),
    sexp(al_sym("and-bm"), int64_t{16}, int64_t{0}, int64_t{0}, int64_t{2}),
    sexp(al_sym("cmp-i"), int64_t{16}, int64_t{4}),
    sexp(al_sym("bcond"), "ne", "rt_err_notfn"),
    sexp(al_sym("ldur-x"), int64_t{10}, int64_t{0}, int64_t{4}),
    sexp(al_sym("ldur-x"), int64_t{11}, int64_t{0}, int64_t{12}),
    sexp(al_sym("cmn-i"), int64_t{11}, int64_t{1}),
    sexp(al_sym("bcond"), "ne", ".La_cclo_fixed"),
    sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
    sexp(al_sym("mov-rr"), int64_t{0}, int64_t{1}),
    sexp(al_sym("mov-rr"), int64_t{1}, int64_t{2}),
    sexp(al_sym("br"), int64_t{10}),
    sexp(al_sym("lbl"), ".La_cclo_fixed"),
    sexp(al_sym("cmp-r"), int64_t{1}, int64_t{11}),
    sexp(al_sym("bcond"), "ne", "rt_err_arity_clo"),
    sexp(al_sym("mov-rr"), int64_t{9}, int64_t{0}),
    sexp(al_sym("cmp-i"), int64_t{1}, int64_t{8}),
    sexp(al_sym("bcond"), "le", ".La_cclo_regs"),
    sexp(al_sym("sub-i"), int64_t{12}, int64_t{1}, int64_t{8}),
    sexp(al_sym("cmp-i"), int64_t{12}, int64_t{1024}),
    sexp(al_sym("bcond"), "hi", "rt_err_arity"),
    sexp(al_sym("str-x"), int64_t{12}, int64_t{28}, int64_t{200}),
    sexp(al_sym("add-i"), int64_t{13}, int64_t{28}, int64_t{512}),
    sexp(al_sym("add-i"), int64_t{14}, int64_t{2}, int64_t{64}),
    sexp(al_sym("movz"), int64_t{15}, int64_t{0}, int64_t{0}),
    sexp(al_sym("lbl"), ".La_cclo_xloop"),
    sexp(al_sym("cmp-r"), int64_t{15}, int64_t{12}),
    sexp(al_sym("bcond"), "cs", ".La_cclo_regs"),
    sexp(al_sym("add-r-lsl"), int64_t{16}, int64_t{14}, int64_t{15}, int64_t{3}),
    sexp(al_sym("ldr-x"), int64_t{17}, int64_t{16}, int64_t{0}),
    sexp(al_sym("add-r-lsl"), int64_t{16}, int64_t{13}, int64_t{15}, int64_t{3}),
    sexp(al_sym("str-x"), int64_t{17}, int64_t{16}, int64_t{0}),
    sexp(al_sym("add-i"), int64_t{15}, int64_t{15}, int64_t{1}),
    sexp(al_sym("b"), ".La_cclo_xloop"),
    sexp(al_sym("lbl"), ".La_cclo_regs"),
    sexp(al_sym("mov-rr"), int64_t{12}, int64_t{2}),
    sexp(al_sym("mov-rr"), int64_t{13}, int64_t{1}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{1}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{0}, int64_t{12}, int64_t{0}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{2}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{1}, int64_t{12}, int64_t{8}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{3}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{2}, int64_t{12}, int64_t{16}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{4}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{3}, int64_t{12}, int64_t{24}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{5}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{4}, int64_t{12}, int64_t{32}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{6}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{5}, int64_t{12}, int64_t{40}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{7}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{6}, int64_t{12}, int64_t{48}),
    sexp(al_sym("cmp-i"), int64_t{13}, int64_t{8}),
    sexp(al_sym("bcond"), "lt", ".La_cclo_go"),
    sexp(al_sym("ldr-x"), int64_t{7}, int64_t{12}, int64_t{56}),
    sexp(al_sym("lbl"), ".La_cclo_go"),
    sexp(al_sym("br"), int64_t{10}),
    sexp(al_sym("lbl"), "rt_tail_guard"),
    sexp(al_sym("adr-lbl"), int64_t{12}, "rt_tail_guard_ret"),
    sexp(al_sym("cmp-r"), int64_t{30}, int64_t{12}),
    sexp(al_sym("bcond"), "ne", ".La_tg_push_new"),
    sexp(al_sym("cbz"), int64_t{11}, ".La_tg_go"),
    sexp(al_sym("cmp-i"), int64_t{11}, int64_t{1}),
    sexp(al_sym("bcond"), "ne", ".La_tg_upd_b"),
    sexp(al_sym("ldur-x"), int64_t{14}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("movz"), int64_t{15}, int64_t{65532}, int64_t{0}),
    sexp(al_sym("movk"), int64_t{15}, int64_t{255}, int64_t{1}),
    sexp(al_sym("and-r"), int64_t{13}, int64_t{14}, int64_t{15}),
    sexp(al_sym("ubfm"), int64_t{13}, int64_t{13}, int64_t{39}, int64_t{38}),
    sexp(al_sym("ubfm"), int64_t{14}, int64_t{14}, int64_t{24}, int64_t{63}),
    sexp(al_sym("ubfm"), int64_t{14}, int64_t{14}, int64_t{40}, int64_t{39}),
    sexp(al_sym("orr-r"), int64_t{14}, int64_t{14}, int64_t{13}),
    sexp(al_sym("movz"), int64_t{15}, int64_t{256}, int64_t{1}),
    sexp(al_sym("orr-r"), int64_t{14}, int64_t{14}, int64_t{15}),
    sexp(al_sym("stur-x"), int64_t{14}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("b"), ".La_tg_go"),
    sexp(al_sym("lbl"), ".La_tg_upd_b")
  );
}

/// Part 2 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: code in 2..23: set bit `code` in mask_B.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p2() {
  return xa_std_parse_lisp("(movz 13 1 0)(lslv 13 13 11)(ldur-x 14 29 -16)(orr-r 14 14 13)(stur-x 14 29 -16)(lbl\".La_tg_go\")(br 10)(lbl\".La_tg_push_new\")(cbz 11\".La_tg_push\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_init_b\")(movz 11 256 1)(b\".La_tg_push\")(lbl\".La_tg_init_b\")(movz 13 1 0)(lslv 11 13 11)(lbl\".La_tg_push\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 16)(movz 16 0 0)(stur-x 16 29 -8)(stur-x 11 29 -16)(blr 10)(lbl\"rt_tail_guard_ret\")(ldur-x 14 29 -16)(movz 15 65532 0)(movk 15 255 1)(and-r 12 14 15)(movz 11 0 0)(lbl\".La_tg_p1_lp\")(cbz 12\".La_tg_p2\")(tbz 12 0\".La_tg_p1_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p1_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p1_lp\")(lbl\".La_tg_p2\")(tbz 14 24\".La_tg_p3\")(movz 11 1 0)(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3\")(ubfm 12 14 25 63)(movz 11 0 0)(lbl\".La_tg_p3_lp\")(cbz 12\".La_tg_done\")(tbz 12 0\".La_tg_p3_sk\")(bl\"rt_tail_guard_chk\")(lbl\".La_tg_p3_sk\")(ubfm 12 12 1 63)(add-i 11 11 1)(b\".La_tg_p3_lp\")(lbl\".La_tg_done\")(str-x 31 28 224)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_tail_guard_chk\")(str-x 31 28 224)(cbz 11\".La_tg_ok\")(cmp-i 11 1)(bcond\"ne\"\".La_tg_c6\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(b\"rt_err_i64_val\")(lbl\".La_tg_c6\")(cmp-i 11 6)(bcond\"ne\"\".La_tg_c17\")(cmp-i 0 7)(bcond\"eq\"\".La_tg_ok\")(and-bm 17 0 0 2)(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c17\")(cmp-i 11 17)(bcond\"ne\"\".La_tg_c7\")(and-bm 17 0 0 2)(cbz 17\".La_tg_ok\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_c7\")(cmp-i 11 7)(bcond\"ne\"\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 17 104)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_tags\")(and-bm 17 0 0 2)(cmp-i 11 3)(bcond\"ne\"\".La_tg_t4\")(cmp-i 17 2)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t4\")(cmp-i 11 4)(bcond\"ne\"\".La_tg_t5\")(cmp-i 17 3)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t5\")(cmp-i 11 5)(bcond\"ne\"\".La_tg_t9\")");
}

/// Part 3 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), continuing into: Vector closure trampoline: rt_call_clo_vec(x0=clo, x1=args_vec) -> x0...
// local
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p3() {
  return xa_std_parse_lisp("(cmp-i 17 1)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t9\")(cmp-i 11 9)(bcond\"ne\"\".La_tg_t18\")(cmp-i 17 4)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_t18\")(cmp-i 11 18)(bcond\"ne\"\".La_tg_sub\")(cmp-i 17 6)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_sub\")(cmp-i 17 5)(bcond\"ne\"\"rt_err_type\")(ldur-x 17 0 -5)(and-bm 17 17 61 4)(cmp-i 11 2)(bcond\"ne\"\".La_tg_s8\")(cmp-i 17 216)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s8\")(cmp-i 11 8)(bcond\"ne\"\".La_tg_s10\")(cmp-i 17 168)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s10\")(cmp-i 11 10)(bcond\"ne\"\".La_tg_s11\")(cmp-i 17 200)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s11\")(cmp-i 11 11)(bcond\"ne\"\".La_tg_s12\")(cmp-i 17 72)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s12\")(cmp-i 11 12)(bcond\"ne\"\".La_tg_s13\")(cmp-i 17 136)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s13\")(cmp-i 11 13)(bcond\"ne\"\".La_tg_s14\")(cmp-i 17 56)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s14\")(cmp-i 11 14)(bcond\"ne\"\".La_tg_s15\")(cmp-i 17 88)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s15\")(cmp-i 11 15)(bcond\"ne\"\".La_tg_s16\")(cmp-i 17 184)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s16\")(cmp-i 11 16)(bcond\"ne\"\".La_tg_s19\")(cmp-i 17 248)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s19\")(cmp-i 11 19)(bcond\"ne\"\".La_tg_s20\")(cmp-i 17 176)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s20\")(cmp-i 11 20)(bcond\"ne\"\".La_tg_s21\")(cmp-i 17 120)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s21\")(cmp-i 11 21)(bcond\"ne\"\".La_tg_s22\")(cmp-i 17 152)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s22\")(cmp-i 11 22)(bcond\"ne\"\".La_tg_s23\")(cmp-i 17 64)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_s23\")(cmp-i 11 23)(bcond\"ne\"\"rt_err_type\")(cmp-i 17 96)(bcond\"eq\"\".La_tg_ok\")(b\"rt_err_type\")(lbl\".La_tg_ok\")(ret)(lbl\"rt_call_clo_vec\")(and-bm 16 0 0 2)(cmp-i 16 4)(bcond\"ne\"\"rt_err_notfn\")(and-bm 16 1 0 2)(cmp-i 16 5)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 16 1 -5)(and-bm 16 16 61 4)(cmp-i 16 104)(bcond\"ne\"\"rt_err_not_vec\")(ldur-x 10 0 4)(ldur-x 11 0 12)(ldur-x 12 1 3)(add-i 13 1 11)(cmp-i 12 1032)(bcond\"hi\"\"rt_err_arity\")(cmn-i 11 1)(bcond\"eq\"\".La_ccv_var\")");
}

/// Part 4 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: Fixed-arity tail-jump path.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p4() {
  return xa_std_parse_lisp("(cmp-r 12 11)(bcond\"ne\"\".La_ccv_arerr\")(mov-rr 9 0)(cmp-i 12 8)(bcond\"le\"\".La_ccv_regs\")(sub-i 14 12 8)(str-x 14 28 200)(add-i 15 28 512)(add-i 16 13 64)(movz 17 0 0)(lbl\".La_ccv_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_ccv_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_ccv_xlp\")(lbl\".La_ccv_regs\")(cmp-i 12 1)(bcond\"lt\"\".La_ccv_go\")(ldr-x 0 13 0)(cmp-i 12 2)(bcond\"lt\"\".La_ccv_go\")(ldr-x 1 13 8)(cmp-i 12 3)(bcond\"lt\"\".La_ccv_go\")(ldr-x 2 13 16)(cmp-i 12 4)(bcond\"lt\"\".La_ccv_go\")(ldr-x 3 13 24)(cmp-i 12 5)(bcond\"lt\"\".La_ccv_go\")(ldr-x 4 13 32)(cmp-i 12 6)(bcond\"lt\"\".La_ccv_go\")(ldr-x 5 13 40)(cmp-i 12 7)(bcond\"lt\"\".La_ccv_go\")(ldr-x 6 13 48)(cmp-i 12 8)(bcond\"lt\"\".La_ccv_go\")(ldr-x 7 13 56)(lbl\".La_ccv_go\")(br 10)(lbl\".La_ccv_arerr\")(mov-rr 1 12)(b\"rt_err_arity_clo\")(lbl\".La_ccv_var\")(orr-bm 14 12 0 0)(add-i 15 14 1)(movz 16 3 0)(lslv 15 15 16)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"eq\"\".La_ccv_stk_ok\")(add-i 16 16 16)(add-r 16 16 15)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(lbl\".La_ccv_stk_ok\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-ext 31 31 15)(stur-x 14 29 -8)(movz 16 7 0)(stur-x 16 29 -16)(movz 15 0 0)(lbl\".La_ccv_vlp\")(cmp-r 15 12)(bcond\"cs\"\".La_ccv_vcall\")(add-r-lsl 16 13 15 3)(ldr-x 17 16 0)(movz 16 3 0)(lslv 16 15 16)(add-ext 16 31 16)(str-x 17 16 0)(add-i 15 15 1)(b\".La_ccv_vlp\")(lbl\".La_ccv_vcall\")(mov-rr 9 0)(mov-rr 0 12)(mov-rr 1 31)(blr 10)(ldr-x 16 28 224)(cmp-r 16 29)(bcond\"ne\"\".La_ccv_nomv\")(ldr-x 16 29 0)(str-x 16 28 224)(lbl\".La_ccv_nomv\")(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_clone_thread\")(and-bm 2 2 60 59)(sub-i 9 2 32)(str-x 0 9 0)(str-x 1 9 8)(str-x 3 9 16)(str-x 31 9 24)");
}

/// Part 5 of 5 of the `xa-be-a64-tramp-core-ir` instruction list (concatenated in order), starting at: clone(CLONE_VM|CLONE_FS|CLONE_FILES|CLONE_SIGHAND|CLONE_THREAD|CLONE_...
// local
[[nodiscard]] AlVal xa_be_a64_tramp_core_ir_p5() {
  return xa_std_parse_lisp("(movz 0 3840 0)(movk 0 5 1)(mov-rr 1 9)(movz 2 0 0)(movz 3 0 0)(movz 4 0 0)(movz 8 220 0)(svc 0)(cmp-i 0 0)(bcond\"eq\"\".La_clone_child\")(ret)(lbl\".La_clone_child\")(ldr-x 9 31 0)(ldr-x 0 31 8)(ldr-x 28 31 16)(add-i 31 31 32)(msr-tpidr 28)(str-x 28 28 0)(movz 29 0 0)(movz 19 7 0)(movz 20 7 0)(movz 21 7 0)(movz 22 7 0)(ldr-x 27 28 16)(ldr-x 26 28 24)(ldr-x 16 28 504)(cmp-i 16 0)(bcond\"ne\"\".La_clone_sg_ok\")(sub-i12 16 31 64)(str-x 16 28 504)(lbl\".La_clone_sg_ok\")(blr 9)(movz 0 0 0)(movz 8 93 0)(svc 0)");
}

/// Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
/// `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir() {
  return xa_be_a64_tramp_try_ir_opts(nullptr);
}

/// Emit the AArch64 try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
/// (ffi-cleanup-top) at try entry in the free frame slot [x29-248] and, when the try catches a trap, unwinds the
/// c-str buffers marshaled inside the thunk back to that saved top (static builds keep the plain trampoline).
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_opts(auto ffi_p) {
  return xa_append_fast(
    xa_be_a64_tramp_try_ir_a(),
    xa_append_fast(
      [&]() -> AlVal {
        if (al_truthy(ffi_p)) {
          return al_list(
            al_list(al_sym("add-i12"), int64_t{16}, int64_t{28}, int64_t{17}),
            al_list(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{432}),
            al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-248})
          );
        } else {
          return nullptr;
        }
      }(),
      xa_append_fast(
        xa_be_a64_tramp_try_ir_b(),
        xa_append_fast(
          al_if(al_truthy(ffi_p), [&]() { return xa_be_a64_tramp_try_ffi_unwind(); }, [&]() { return nullptr; }),
          xa_be_a64_tramp_try_ir_c()
        )
      )
    )
  );
}

/// On a caught trap, unwind the c-str cleanup list (TC[70064]) back to the top saved at try entry.
[[nodiscard]] AlVal xa_be_a64_tramp_try_ffi_unwind() {
  return al_list(
    al_list(al_sym("add-i12"), int64_t{16}, int64_t{28}, int64_t{17}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{432}),
    al_list(al_sym("ldur-x"), int64_t{0}, int64_t{29}, int64_t{-248}),
    al_list(al_sym("cmp-r"), int64_t{16}, int64_t{0}),
    al_list(al_sym("bcond"), "eq", ".La_try_noffi"),
    al_list(al_sym("bl"), "rt_ffi_cleanup_unwind"),
    al_list(al_sym("lbl"), ".La_try_noffi")
  );
}

/// Try trampoline segment A: rt_b_xa_try entry, frame setup, and the callee-saved register and TC state saves.
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_a() {
  return al_list(
    al_list(al_sym("lbl"), "rt_b_xa_try"),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{320}),
    al_list(al_sym("cmp-i"), int64_t{16}, int64_t{0}),
    al_list(al_sym("bcond"), "eq", ".La_try_mok"),
    al_list(al_sym("cmp-i"), int64_t{16}, int64_t{3}),
    al_list(al_sym("bcond"), "ne", ".La_try_nested_err"),
    al_list(al_sym("lbl"), ".La_try_mok"),
    al_list(al_sym("and-bm"), int64_t{16}, int64_t{0}, int64_t{0}, int64_t{2}),
    al_list(al_sym("cmp-i"), int64_t{16}, int64_t{4}),
    al_list(al_sym("bcond"), "ne", ".La_try_notfn"),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
    al_list(al_sym("cmp-sp"), int64_t{31}, int64_t{16}),
    al_list(al_sym("bcond"), "ls", "rt_sb_stack_err"),
    al_list(al_sym("stp-pre"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{-2}),
    al_list(al_sym("mov-rr"), int64_t{29}, int64_t{31}),
    al_list(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{320}),
    al_list(al_sym("movz"), int64_t{16}, int64_t{6}, int64_t{0}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-8}),
    al_list(al_sym("stur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    al_list(al_sym("stur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
    al_list(al_sym("stur-x"), int64_t{21}, int64_t{29}, int64_t{-32}),
    al_list(al_sym("stur-x"), int64_t{22}, int64_t{29}, int64_t{-40}),
    al_list(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-48}),
    al_list(al_sym("movz"), int64_t{16}, int64_t{7}, int64_t{0}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-56}),
    al_list(al_sym("stur-x"), int64_t{23}, int64_t{29}, int64_t{-64}),
    al_list(al_sym("stur-x"), int64_t{24}, int64_t{29}, int64_t{-72}),
    al_list(al_sym("stur-x"), int64_t{25}, int64_t{29}, int64_t{-80}),
    al_list(al_sym("stur-d"), int64_t{8}, int64_t{29}, int64_t{-88}),
    al_list(al_sym("stur-d"), int64_t{9}, int64_t{29}, int64_t{-96}),
    al_list(al_sym("stur-d"), int64_t{10}, int64_t{29}, int64_t{-104}),
    al_list(al_sym("stur-d"), int64_t{11}, int64_t{29}, int64_t{-112}),
    al_list(al_sym("stur-d"), int64_t{12}, int64_t{29}, int64_t{-120}),
    al_list(al_sym("stur-d"), int64_t{13}, int64_t{29}, int64_t{-128}),
    al_list(al_sym("stur-d"), int64_t{14}, int64_t{29}, int64_t{-136}),
    al_list(al_sym("stur-d"), int64_t{15}, int64_t{29}, int64_t{-144}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{320}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-152}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{344}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-160}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{352}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-168}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{360}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-176}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{376}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-184}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{384}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-192}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{392}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-200}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{208}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-208}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{224}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-216}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{504}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-224}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{496}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-240}),
    al_list(al_sym("add-i12"), int64_t{17}, int64_t{28}, int64_t{15}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{17}, int64_t{4056}),
    al_list(al_sym("stur-x"), int64_t{16}, int64_t{29}, int64_t{-232})
  );
}

/// Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
/// rt_try_catch TC restore.
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_b() {
  return xa_append_fast(xa_be_a64_tramp_try_ir_b_p1(), xa_be_a64_tramp_try_ir_b_p2());
}

/// Part 1 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), continuing into: Install catch barrier record on [x28+208] BEFORE publishing new unwin...
// local
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_b_p1() {
  return xa_std_parse_lisp("(ldr-x 16 17 1960)(str-x 16 31 0)(ldr-x 16 17 4088)(str-x 16 31 8)(ldr-x 16 17 1968)(str-x 16 31 24)(add-i12 17 28 17)(ldr-x 16 17 64)(str-x 16 31 16)(ldr-x 16 17 24)(str-x 16 31 32)(ldr-x 16 17 32)(str-x 16 31 40)(ldr-x 16 17 40)(str-x 16 31 48)(ldr-x 16 17 48)(str-x 16 31 56)(ldr-x 16 17 56)(str-x 16 31 64)(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_try_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_try_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_try_cb_push\")(lbl\".La_try_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_try_cb_push\")(lbl\".La_try_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_try_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_try_catch\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(add-i12 17 28 17)(str-x 31 17 24)(str-x 31 17 32)(str-x 31 17 40)(str-x 31 17 48)(str-x 31 17 56)(str-x 31 17 64)(ldr-x 16 28 400)(add-i12 17 28 15)(str-x 16 17 1968)(sub-i12 16 31 256)(mov-rr 17 31)(cmp-r 16 17)(bcond\"cc\"\".La_try_nw\")(movz 16 0 0)(lbl\".La_try_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_try_fok\")(cmp-r 16 17)(bcond\"cs\"\".La_try_fok\")(mov-rr 16 17)(lbl\".La_try_fok\")(str-x 16 28 504)(movz 16 3 0)(str-x 16 28 320)(ldur-x 0 29 -48)(movz 1 0 0)(mov-rr 2 31)(bl\"rt_call_clo\")");
}

/// Part 2 of 2 of the `xa-be-a64-tramp-try-ir-b` instruction list (concatenated in order), starting at: Normal return.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_b_p2() {
  return sexp(
    sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-48}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-152}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{320}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-160}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{344}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-168}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{352}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-176}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{360}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-184}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{376}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-192}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{384}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-200}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{392}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-208}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-216}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-224}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{504}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-240}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{496}),
    sexp(al_sym("add-i12"), int64_t{17}, int64_t{28}, int64_t{15}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{0}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{1960}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{8}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{4088}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{24}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{1968}),
    sexp(al_sym("add-i12"), int64_t{17}, int64_t{28}, int64_t{17}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{16}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{64}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{32}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{24}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{40}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{32}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{48}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{40}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{56}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{48}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{64}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{56}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{200}),
    sexp(al_sym("adr-lbl"), int64_t{0}, "a64_str_ok_raw"),
    sexp(al_sym("movz"), int64_t{1}, int64_t{2}, int64_t{0}),
    sexp(al_sym("bl"), "rt_intern_buf"),
    sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-56}),
    sexp(al_sym("b"), ".La_try_mkvec"),
    sexp(al_sym("lbl"), "rt_try_catch"),
    sexp(al_sym("ldr-x"), int64_t{29}, int64_t{28}, int64_t{344}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{352}),
    sexp(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
    sexp(al_sym("ldur-x"), int64_t{19}, int64_t{29}, int64_t{-16}),
    sexp(al_sym("ldur-x"), int64_t{20}, int64_t{29}, int64_t{-24}),
    sexp(al_sym("ldur-x"), int64_t{21}, int64_t{29}, int64_t{-32}),
    sexp(al_sym("ldur-x"), int64_t{22}, int64_t{29}, int64_t{-40}),
    sexp(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-48}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-152}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{320}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-160}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{344}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-168}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{352}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-176}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{360}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-184}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{376}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-192}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{384}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-200}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{392}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-208}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{208}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-216}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{224}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-224}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{504}),
    sexp(al_sym("ldur-x"), int64_t{16}, int64_t{29}, int64_t{-240}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{496}),
    sexp(al_sym("add-i12"), int64_t{17}, int64_t{28}, int64_t{15}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{0}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{1960}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{8}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{4088}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{24}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{1968}),
    sexp(al_sym("add-i12"), int64_t{17}, int64_t{28}, int64_t{17}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{16}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{64}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{32}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{24}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{40}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{32}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{48}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{40}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{56}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{48}),
    sexp(al_sym("ldr-x"), int64_t{16}, int64_t{31}, int64_t{64}),
    sexp(al_sym("str-x"), int64_t{16}, int64_t{17}, int64_t{56}),
    sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{200})
  );
}

/// Try trampoline segment C: arena unwind, result vector build, epilogue, rt_bad_ret, and rt_unwind_return.
[[nodiscard]] AlVal xa_be_a64_tramp_try_ir_c() {
  return al_list(
    al_list(al_sym("add-i12"), int64_t{16}, int64_t{28}, int64_t{15}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{4056}),
    al_list(al_sym("ldur-x"), int64_t{17}, int64_t{29}, int64_t{-232}),
    al_list(al_sym("cmp-r"), int64_t{16}, int64_t{17}),
    al_list(al_sym("bcond"), "ls", ".La_try_noar"),
    al_list(al_sym("mov-rr"), int64_t{0}, int64_t{29}),
    al_list(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}),
    al_list(al_sym("bl"), "rt_arena_unwind_to"),
    al_list(al_sym("lbl"), ".La_try_noar"),
    al_list(al_sym("adr-lbl"), int64_t{0}, "a64_str_err_raw"),
    al_list(al_sym("movz"), int64_t{1}, int64_t{3}, int64_t{0}),
    al_list(al_sym("bl"), "rt_intern_buf"),
    al_list(al_sym("stur-x"), int64_t{0}, int64_t{29}, int64_t{-56}),
    al_list(al_sym("lbl"), ".La_try_mkvec"),
    al_list(al_sym("movz"), int64_t{0}, int64_t{2}, int64_t{0}),
    al_list(al_sym("sub-i"), int64_t{1}, int64_t{29}, int64_t{56}),
    al_list(al_sym("bl"), "rt_b_vec"),
    al_list(al_sym("ldp-off"), int64_t{20}, int64_t{19}, int64_t{29}, int64_t{-3}),
    al_list(al_sym("ldp-off"), int64_t{22}, int64_t{21}, int64_t{29}, int64_t{-5}),
    al_list(al_sym("ldur-x"), int64_t{23}, int64_t{29}, int64_t{-64}),
    al_list(al_sym("ldp-off"), int64_t{25}, int64_t{24}, int64_t{29}, int64_t{-10}),
    al_list(al_sym("ldp-d-off"), int64_t{9}, int64_t{8}, int64_t{29}, int64_t{-12}),
    al_list(al_sym("ldp-d-off"), int64_t{11}, int64_t{10}, int64_t{29}, int64_t{-14}),
    al_list(al_sym("ldp-d-off"), int64_t{13}, int64_t{12}, int64_t{29}, int64_t{-16}),
    al_list(al_sym("ldp-d-off"), int64_t{15}, int64_t{14}, int64_t{29}, int64_t{-18}),
    al_list(al_sym("mov-rr"), int64_t{31}, int64_t{29}),
    al_list(al_sym("ldp-post"), int64_t{29}, int64_t{30}, int64_t{31}, int64_t{2}),
    al_list(al_sym("ret")),
    al_list(al_sym("lbl"), ".La_try_notfn"),
    al_list(al_sym("adr-lbl"), int64_t{0}, "a64_d_msg_bad_try"),
    al_list(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{2}),
    al_list(al_sym("b"), "rt_fatal_str"),
    al_list(al_sym("lbl"), ".La_try_nested_err"),
    al_list(al_sym("adr-lbl"), int64_t{0}, "a64_d_msg_sb_try"),
    al_list(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{2}),
    al_list(al_sym("b"), "rt_fatal_str"),
    al_list(al_sym("lbl"), "rt_bad_ret"),
    al_list(al_sym("adr-lbl"), int64_t{0}, "a64_d_msg_bad_ret"),
    al_list(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{2}),
    al_list(al_sym("b"), "rt_fatal_str"),
    al_list(al_sym("lbl"), "rt_unwind_return"),
    al_list(al_sym("ldr-x"), int64_t{9}, int64_t{28}, int64_t{208}),
    al_list(al_sym("cmp-i"), int64_t{9}, int64_t{0}),
    al_list(al_sym("bcond"), "eq", "rt_bad_ret"),
    al_list(al_sym("add-i12"), int64_t{16}, int64_t{28}, int64_t{15}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{16}, int64_t{4056}),
    al_list(al_sym("cmp-i"), int64_t{16}, int64_t{0}),
    al_list(al_sym("bcond"), "eq", ".La_ur_noarena"),
    al_list(al_sym("stp-pre"), int64_t{0}, int64_t{9}, int64_t{31}, int64_t{-2}),
    al_list(al_sym("ldr-x"), int64_t{0}, int64_t{9}, int64_t{8}),
    al_list(al_sym("mov-rr"), int64_t{1}, int64_t{9}),
    al_list(al_sym("bl"), "rt_arena_unwind_to"),
    al_list(al_sym("ldp-post"), int64_t{0}, int64_t{9}, int64_t{31}, int64_t{2}),
    al_list(al_sym("lbl"), ".La_ur_noarena"),
    al_list(al_sym("ldr-x"), int64_t{10}, int64_t{9}, int64_t{0}),
    al_list(al_sym("str-x"), int64_t{10}, int64_t{28}, int64_t{208}),
    al_list(al_sym("ldr-x"), int64_t{29}, int64_t{9}, int64_t{8}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{16}),
    al_list(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
    al_list(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}),
    al_list(al_sym("ldr-x"), int64_t{16}, int64_t{9}, int64_t{24}),
    al_list(al_sym("br"), int64_t{16})
  );
}

/// Compact non-JIT AArch64 `rt_sb_longjmp` + raw-mode `rt_jit_invoke_tramp` (omits 1.6 KB sandbox JIT handler).
[[nodiscard]] AlVal xa_be_a64_tramp_sb_raw_ir(auto sblj_p, auto shani_p, auto crc32c_p, auto cpu_det_p) {
  return xa_append_fast(
    [&]() -> AlVal {
      if (al_truthy(sblj_p)) {
        return al_list(
          al_list(al_sym("lbl"), "rt_jit_invoke_tramp"),
          al_list(al_sym("cbnz"), int64_t{3}, ".La_jit_raw_deny"),
          al_list(al_sym("mov-rr"), int64_t{10}, int64_t{0}),
          al_list(al_sym("movz"), int64_t{16}, int64_t{0}, int64_t{0}),
          al_list(al_sym("str-x"), int64_t{16}, int64_t{28}, int64_t{200}),
          al_list(al_sym("cmp-i"), int64_t{1}, int64_t{8}),
          al_list(al_sym("bcond"), "gt", "rt_err_arity"),
          al_list(al_sym("b"), ".La_cclo_regs"),
          al_list(al_sym("lbl"), ".La_jit_raw_deny"),
          al_list(al_sym("movz"), int64_t{0}, int64_t{7}, int64_t{0}),
          al_list(al_sym("ret")),
          al_list(al_sym("lbl"), "rt_sb_longjmp"),
          al_list(al_sym("ldr-x"), int64_t{29}, int64_t{28}, int64_t{344}),
          al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{352}),
          al_list(al_sym("mov-rr"), int64_t{31}, int64_t{16}),
          al_list(al_sym("ldr-x"), int64_t{23}, int64_t{28}, int64_t{376}),
          al_list(al_sym("ldr-x"), int64_t{24}, int64_t{28}, int64_t{384}),
          al_list(al_sym("ldr-x"), int64_t{25}, int64_t{28}, int64_t{392}),
          al_list(al_sym("ldr-x"), int64_t{16}, int64_t{28}, int64_t{360}),
          al_list(al_sym("br"), int64_t{16})
        );
      } else {
        return nullptr;
      }
    }(),
    xa_append_fast(
      al_if(al_truthy(shani_p), [&]() { return xa_be_a64_tramp_sha256_hw_ir(); }, [&]() { return nullptr; }),
      xa_append_fast(
        al_if(al_truthy(crc32c_p), [&]() { return xa_be_a64_tramp_crc32c_hw_ir(); }, [&]() { return nullptr; }),
        al_if(al_truthy(cpu_det_p), [&]() { return xa_be_a64_tramp_cpu_detect_ir(); }, [&]() { return nullptr; })
      )
    )
  );
}

/// Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256, CRC32C, and CPU detect.
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_opts_cpu(auto shani_p, auto crc32c_p, auto cpu_det_p) {
  return xa_append_fast(
    xa_be_a64_tramp_sb_ir_p1(),
    xa_append_fast(
      xa_be_a64_tramp_sb_ir_p2(),
      xa_append_fast(
        xa_be_a64_tramp_sb_ir_p3(),
        xa_append_fast(
          xa_be_a64_tramp_sb_ir_p4(),
          xa_append_fast(
            al_if(al_truthy(shani_p), [&]() { return xa_be_a64_tramp_sha256_hw_ir(); }, [&]() { return nullptr; }),
            xa_append_fast(
              al_if(al_truthy(crc32c_p), [&]() { return xa_be_a64_tramp_crc32c_hw_ir(); }, [&]() { return nullptr; }),
              al_if(al_truthy(cpu_det_p), [&]() { return xa_be_a64_tramp_cpu_detect_ir(); }, [&]() { return nullptr; })
            )
          )
        )
      )
    )
  );
}

/// Emit AArch64 JIT/sandbox invocation and unwind trampolines plus optional hardware SHA-256 and CRC32C leaves.
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_opts(auto shani_p, auto crc32c_p) {
  return xa_be_a64_tramp_sb_ir_opts_cpu(shani_p, crc32c_p, true);
}

/// Part 1 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: rt_jit_invoke_tramp(x0=entry, x1=argc, x2=argv_i, x3=sb_mode, x4=fuel...
// local
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p1() {
  return xa_std_parse_lisp("(lbl\"rt_jit_invoke_tramp\")(cmp-i 3 0)(bcond\"ne\"\".La_jit_sb\")(mov-rr 9 0)(mov-rr 13 1)(mov-rr 12 2)(cmp-i 13 8)(bcond\"le\"\".La_jit0_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit0_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit0_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit0_xlp\")(lbl\".La_jit0_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit0_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit0_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit0_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit0_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit0_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit0_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit0_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit0_go\")(ldr-x 7 12 56)(lbl\".La_jit0_go\")(br 9)(lbl\".La_jit_sb\")(ldr-x 16 28 504)(cmp-sp 31 16)(bcond\"ls\"\"rt_sb_stack_err\")(stp-pre 29 30 31 -2)(mov-rr 29 31)(sub-i 31 31 336)(movz 16 6 0)(stp-off 19 16 29 -2)(stp-off 21 20 29 -4)(movz 16 7 0)(stp-off 16 22 29 -6)(stp-off 23 16 29 -8)(stp-off 25 24 29 -10)(stp-d-off 9 8 29 -12)(stp-d-off 11 10 29 -14)(stp-d-off 13 12 29 -16)(stp-d-off 15 14 29 -18)(ldr-x 16 28 320)(stur-x 16 29 -152)(ldr-x 16 28 344)(stur-x 16 29 -160)(ldr-x 16 28 352)(stur-x 16 29 -168)(ldr-x 16 28 360)(stur-x 16 29 -176)(ldr-x 16 28 376)(stur-x 16 29 -184)(ldr-x 16 28 384)(stur-x 16 29 -192)(ldr-x 16 28 392)(stur-x 16 29 -200)(ldr-x 16 28 208)(stur-x 16 29 -208)(ldr-x 16 28 224)(stur-x 16 29 -216)(ldr-x 16 28 496)(stur-x 16 29 -224)(ldr-x 16 28 504)(stur-x 16 29 -232)(add-i12 16 28 15)(ldr-x 16 16 4056)(stur-x 16 29 -240)(ldr-x 16 28 368)(stur-x 16 29 -248)(str-x 0 31 0)(str-x 1 31 8)(str-x 2 31 16)(str-x 3 31 24)(ldr-x 16 28 408)(str-x 16 31 32)(ldr-x 16 28 416)(str-x 16 31 40)(ldr-x 16 28 424)(str-x 16 31 48)(str-x 4 31 56)(str-x 5 31 64)(str-x 6 31 72)");
}

/// Part 2 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Push catch barrier on [x28+208] (continues into overflow segment TC+6...
// local
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p2() {
  return xa_std_parse_lisp("(ldr-x 9 28 208)(cmp-i 9 0)(bcond\"eq\"\".La_jit_cb_zero\")(add-i 10 9 32)(add-i12 11 28 15)(add-i 11 11 1952)(cmp-r 10 11)(bcond\"ne\"\".La_jit_cb_nj\")(add-i12 10 28 16)(add-i 10 10 1088)(b\".La_jit_cb_push\")(lbl\".La_jit_cb_nj\")(add-i12 11 28 17)(cmp-r 10 11)(bcond\"cs\"\"rt_err_catch_depth\")(b\".La_jit_cb_push\")(lbl\".La_jit_cb_zero\")(add-i12 10 28 2)(add-i 10 10 512)(lbl\".La_jit_cb_push\")(str-x 9 10 0)(str-x 29 10 8)(mov-rr 16 31)(str-x 16 10 16)(adr-lbl 16\"rt_bad_ret\")(str-x 16 10 24)(str-x 10 28 208)(str-x 29 28 344)(mov-rr 16 31)(str-x 16 28 352)(adr-lbl 16\"rt_sb_catch_a64\")(str-x 16 28 360)(str-x 23 28 376)(str-x 24 28 384)(str-x 25 28 392)(ldr-x 16 31 56)(str-x 16 28 328)(ldr-x 16 31 64)(str-x 16 28 336)(ldr-x 16 31 72)(str-x 16 28 496)(ldr-x 16 31 24)(str-x 16 28 320)(cmp-i 16 2)(bcond\"ne\"\".La_jit_no_m2\")(str-x 27 28 408)(str-x 26 28 368)(str-x 31 28 416)(str-x 31 28 424)(ldr-x 16 31 64)(add-r 17 27 16)(cmp-r 17 27)(bcond\"cc\"\".La_jit_no_m2\")(cmp-r 17 26)(bcond\"cs\"\".La_jit_no_m2\")(mov-rr 26 17)(lbl\".La_jit_no_m2\")(ldr-x 9 31 0)(ldr-x 13 31 8)(ldr-x 12 31 16)(add-i12 16 28 15)(ldr-x 16 16 4032)(cmp-i 16 0)(bcond\"eq\"\".La_jit_nosbstk\")(str-x 16 28 504)(movz 17 65520 0)(movk 17 253 1)(add-r 16 16 17)(mov-rr 31 16)(b\".La_jit_stk_ok\")(lbl\".La_jit_nosbstk\")(mov-rr 16 31)(sub-i12 16 16 256)(cmp-sp 31 16)(bcond\"hi\"\".La_jit_nw\")(movz 16 0 0)(lbl\".La_jit_nw\")(ldr-x 17 28 504)(cmp-i 17 0)(bcond\"eq\"\".La_jit_set_sg\")(cmp-r 16 17)(bcond\"ls\"\".La_jit_stk_ok\")(lbl\".La_jit_set_sg\")(str-x 16 28 504)(lbl\".La_jit_stk_ok\")");
}

/// Part 3 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Unpack args from x12/x13 and invoke x9.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p3() {
  return xa_std_parse_lisp("(cmp-i 13 8)(bcond\"le\"\".La_jit_regs\")(sub-i 14 13 8)(cmp-i 14 1024)(bcond\"hi\"\"rt_err_arity\")(str-x 14 28 200)(add-i 15 28 512)(add-i 16 12 64)(movz 17 0 0)(lbl\".La_jit_xlp\")(cmp-r 17 14)(bcond\"cs\"\".La_jit_regs\")(add-r-lsl 0 16 17 3)(ldr-x 1 0 0)(add-r-lsl 0 15 17 3)(str-x 1 0 0)(add-i 17 17 1)(b\".La_jit_xlp\")(lbl\".La_jit_regs\")(cmp-i 13 1)(bcond\"lt\"\".La_jit_go\")(ldr-x 0 12 0)(cmp-i 13 2)(bcond\"lt\"\".La_jit_go\")(ldr-x 1 12 8)(cmp-i 13 3)(bcond\"lt\"\".La_jit_go\")(ldr-x 2 12 16)(cmp-i 13 4)(bcond\"lt\"\".La_jit_go\")(ldr-x 3 12 24)(cmp-i 13 5)(bcond\"lt\"\".La_jit_go\")(ldr-x 4 12 32)(cmp-i 13 6)(bcond\"lt\"\".La_jit_go\")(ldr-x 5 12 40)(cmp-i 13 7)(bcond\"lt\"\".La_jit_go\")(ldr-x 6 12 48)(cmp-i 13 8)(bcond\"lt\"\".La_jit_go\")(ldr-x 7 12 56)(lbl\".La_jit_go\")(blr 9)(ldr-x 16 28 352)(mov-rr 31 16)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_n2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_n2\")(mov-rr 26 16)(lbl\".La_jit_n2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar1\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar1\")(adr-lbl 0\"a64_str_ok_raw\")(movz 1 2 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(b\".La_jit_mkvec\")(lbl\"rt_sb_catch_a64\")");
}

/// Part 4 of 4 of the `xa-be-a64-tramp-sb-ir` instruction list (concatenated in order), starting at: Reload GC-updated callee-saved roots from our counted frame BEFORE an...
// local
[[nodiscard]] AlVal xa_be_a64_tramp_sb_ir_p4() {
  return xa_std_parse_lisp("(ldur-x 19 29 -16)(ldur-x 20 29 -24)(ldur-x 21 29 -32)(ldur-x 22 29 -40)(stur-x 0 29 -48)(ldr-x 16 31 24)(cmp-i 16 2)(bcond\"ne\"\".La_jit_c2\")(ldr-x 16 28 368)(cmp-i 16 0)(bcond\"eq\"\".La_jit_c2\")(mov-rr 26 16)(lbl\".La_jit_c2\")(ldur-x 16 29 -152)(str-x 16 28 320)(ldur-x 16 29 -160)(str-x 16 28 344)(ldur-x 16 29 -168)(str-x 16 28 352)(ldur-x 16 29 -176)(str-x 16 28 360)(ldur-x 16 29 -184)(str-x 16 28 376)(ldur-x 16 29 -192)(str-x 16 28 384)(ldur-x 16 29 -200)(str-x 16 28 392)(ldur-x 16 29 -208)(str-x 16 28 208)(ldur-x 16 29 -216)(str-x 16 28 224)(ldur-x 16 29 -224)(str-x 16 28 496)(ldur-x 16 29 -232)(str-x 16 28 504)(ldur-x 16 29 -248)(str-x 16 28 368)(str-x 31 28 200)(add-i12 16 28 15)(ldr-x 16 16 4056)(ldur-x 17 29 -240)(cmp-r 16 17)(bcond\"ls\"\".La_jit_noar2\")(ldur-x 0 29 -240)(movz 1 0 0)(bl\"rt_arena_unwind_to_depth\")(lbl\".La_jit_noar2\")(adr-lbl 0\"a64_str_err_raw\")(movz 1 3 0)(bl\"rt_intern_buf\")(stur-x 0 29 -56)(lbl\".La_jit_mkvec\")(movz 0 2 0)(sub-i 1 29 56)(bl\"rt_b_vec\")(ldp-off 20 19 29 -3)(ldp-off 22 21 29 -5)(ldur-x 23 29 -64)(ldp-off 25 24 29 -10)(ldp-d-off 9 8 29 -12)(ldp-d-off 11 10 29 -14)(ldp-d-off 13 12 29 -16)(ldp-d-off 15 14 29 -18)(mov-rr 31 29)(ldp-post 29 30 31 2)(ret)(lbl\"rt_sb_longjmp\")(ldr-x 29 28 344)(ldr-x 16 28 352)(mov-rr 31 16)(ldr-x 23 28 376)(ldr-x 24 28 384)(ldr-x 25 28 392)(ldr-x 16 28 360)(br 16)");
}

/// Emit the 16 unrolled 4-round groups (64 rounds) of ARMv8 hardware SHA-256 compression.
// local
[[nodiscard]] AlVal xa_be_a64_sha256_rounds_ir(auto g, auto acc) {
  if (g >= int64_t{16}) {
    return al_reverse(acc);
  } else {
    const auto vm = al_fx_add(int64_t{4}, (g & int64_t{3}));
    const auto a1 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-q"), int64_t{18}, int64_t{3}, al_fx_mul(g, int64_t{16})), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("v-add"), al_sym("s4"), int64_t{16}, vm, int64_t{18}), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("v-mov"), int64_t{17}, int64_t{0}), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("v-sha256h"), int64_t{0}, int64_t{1}, int64_t{16}), _x_th_4);
      return al_cons(al_list(al_sym("v-sha256h2"), int64_t{1}, int64_t{17}, int64_t{16}), _x_th_5);
    }();
    const auto a2 = [&]() -> AlVal {
      if (g < int64_t{12}) {
        const auto vm1 = al_fx_add(int64_t{4}, (al_fx_add(g, int64_t{1}) & int64_t{3}));
        const auto vm2 = al_fx_add(int64_t{4}, (al_fx_add(g, int64_t{2}) & int64_t{3}));
        const auto vm3 = al_fx_add(int64_t{4}, (al_fx_add(g, int64_t{3}) & int64_t{3}));
        return al_cons(al_list(al_sym("v-sha256su1"), vm, vm2, vm3), al_cons(al_list(al_sym("v-sha256su0"), vm, vm1), a1));
      } else {
        return a1;
      }
    }();
    return xa_be_a64_sha256_rounds_ir(al_fx_add(g, int64_t{1}), a2);
  }
}

/// Emit the frameless ARMv8 hardware SHA-256 multi-block compressor `rt_sha256_blocks_shani(x0=st, x1=blk, x2=nblocks)`;
/// the state, message and scratch vector registers are zeroed before return.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_sha256_hw_ir() {
  return xa_append_fast(
    al_list(
      al_list(al_sym("lbl"), "rt_sha256_blocks_shani"),
      al_list(al_sym("cmp-i"), int64_t{2}, int64_t{0}),
      al_list(al_sym("bcond"), "le", ".La_sha256_done"),
      al_list(al_sym("adr-lbl"), int64_t{3}, "a64_sha256_k64"),
      al_list(al_sym("ldr-q"), int64_t{0}, int64_t{0}, int64_t{0}),
      al_list(al_sym("ldr-q"), int64_t{1}, int64_t{0}, int64_t{16}),
      al_list(al_sym("lbl"), ".La_sha256_blk"),
      al_list(al_sym("v-mov"), int64_t{2}, int64_t{0}),
      al_list(al_sym("v-mov"), int64_t{3}, int64_t{1}),
      al_list(al_sym("ldr-q"), int64_t{4}, int64_t{1}, int64_t{0}),
      al_list(al_sym("v-rev32"), int64_t{4}, int64_t{4}),
      al_list(al_sym("ldr-q"), int64_t{5}, int64_t{1}, int64_t{16}),
      al_list(al_sym("v-rev32"), int64_t{5}, int64_t{5}),
      al_list(al_sym("ldr-q"), int64_t{6}, int64_t{1}, int64_t{32}),
      al_list(al_sym("v-rev32"), int64_t{6}, int64_t{6}),
      al_list(al_sym("ldr-q"), int64_t{7}, int64_t{1}, int64_t{48}),
      al_list(al_sym("v-rev32"), int64_t{7}, int64_t{7}),
      al_list(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{64})
    ),
    xa_append_fast(
      xa_be_a64_sha256_rounds_ir(int64_t{0}, nullptr),
      al_list(
        al_list(al_sym("v-add"), al_sym("s4"), int64_t{0}, int64_t{0}, int64_t{2}),
        al_list(al_sym("v-add"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{3}),
        al_list(al_sym("subs-i"), int64_t{2}, int64_t{2}, int64_t{1}),
        al_list(al_sym("bcond"), "ne", ".La_sha256_blk"),
        al_list(al_sym("str-q"), int64_t{0}, int64_t{0}, int64_t{0}),
        al_list(al_sym("str-q"), int64_t{1}, int64_t{0}, int64_t{16}),
        al_list(al_sym("v-movi0"), int64_t{0}),
        al_list(al_sym("v-movi0"), int64_t{1}),
        al_list(al_sym("v-movi0"), int64_t{2}),
        al_list(al_sym("v-movi0"), int64_t{3}),
        al_list(al_sym("v-movi0"), int64_t{4}),
        al_list(al_sym("v-movi0"), int64_t{5}),
        al_list(al_sym("v-movi0"), int64_t{6}),
        al_list(al_sym("v-movi0"), int64_t{7}),
        al_list(al_sym("v-movi0"), int64_t{16}),
        al_list(al_sym("v-movi0"), int64_t{17}),
        al_list(al_sym("v-movi0"), int64_t{18}),
        al_list(al_sym("lbl"), ".La_sha256_done"),
        al_list(al_sym("ret"))
      )
    )
  );
}

/// Emit the frameless ARMv8.0 optional / ARMv8.1 mandatory CRC32C leaf `rt_crc32c_hw(x0=seed_u32, x1=ptr, x2=len) -> x0=crc_u32`.
// local
[[nodiscard]] AlVal xa_be_a64_tramp_crc32c_hw_ir() {
  return xa_std_parse_lisp("(lbl\"rt_crc32c_hw\")(tbnz 2 63\".La_crc32c_probe\")(mvn-r 0 0)(cmp-i 2 8)(bcond\"lo\"\".La_crc32c_t4\")(lbl\".La_crc32c_q\")(ldr-x 3 1 0)(crc32cx 0 0 3)(add-i 1 1 8)(sub-i 2 2 8)(cmp-i 2 8)(bcond\"hs\"\".La_crc32c_q\")(lbl\".La_crc32c_t4\")(tbz 2 2\".La_crc32c_t2\")(ldr-w 3 1 0)(crc32cw 0 0 3)(add-i 1 1 4)(lbl\".La_crc32c_t2\")(tbz 2 1\".La_crc32c_t1\")(ldr-h 3 1 0)(crc32ch 0 0 3)(add-i 1 1 2)(lbl\".La_crc32c_t1\")(tbz 2 0\".La_crc32c_done\")(ldr-b 3 1 0)(crc32cb 0 0 3)(lbl\".La_crc32c_done\")(mvn-r 0 0)(ubfm 0 0 0 31)(ret)(lbl\".La_crc32c_probe\")(adr-lbl 16\"rt_has_sse42\")(ldr-x 0 16 0)(cbnz 0\".La_crc32c_pret\")(movz 0 2 0)(str-x 0 16 0)(lbl\".La_crc32c_pret\")(ret)");
}

/// Emit `a64_env_prefix_val(x0=entry, x1=prefix) -> x0` (0 for '0', 1 for '1', -1 otherwise) and
/// `a64_detect_cpu_features(x0=envp)` for Linux/Android executables: probes `AT_HWCAP` CRC32/SHA2 bits and
/// honors `ALIEN_A64_CRC32=0/1`, `ALIEN_A64_SHA2=0/1` (gated by `AT_HWCAP`), and `ALIEN_NO_SHA_NI=1` (always wins).
// local
[[nodiscard]] AlVal xa_be_a64_tramp_cpu_detect_ir() {
  return xa_std_parse_lisp("(lbl\"a64_env_prefix_val\")(lbl\".La_epv_lp\")(ldr-b 2 1 0)(cbz 2\".La_epv_val\")(ldr-b 3 0 0)(cmp-r 3 2)(bcond\"ne\"\".La_epv_no\")(add-i 0 0 1)(add-i 1 1 1)(b\".La_epv_lp\")(lbl\".La_epv_val\")(ldr-b 2 0 0)(cbz 2\".La_epv_no\")(ldr-b 3 0 1)(cbnz 3\".La_epv_no\")(cmp-i 2 48)(bcond\"eq\"\".La_epv_z\")(cmp-i 2 49)(bcond\"eq\"\".La_epv_o\")(lbl\".La_epv_no\")(movn 0 0 0)(ret)(lbl\".La_epv_z\")(movz 0 0 0)(ret)(lbl\".La_epv_o\")(movz 0 1 0)(ret)(lbl\"a64_detect_cpu_features\")(cbz 0\".La_cpu_ret_imm\")(mov-rr 4 0)(movn 5 0 0)(movn 6 0 0)(movz 9 0 0)(mov-rr 7 30)(lbl\".La_cpu_env_lp\")(ldr-x 8 4 0)(add-i 4 4 8)(cbz 8\".La_cpu_auxv\")(mov-rr 0 8)(adr-lbl 1\"a64_env_crc32\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_sha\")(movz 5 1 0)(cbnz 0\".La_cpu_env_lp\")(movz 5 2 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_sha\")(mov-rr 0 8)(adr-lbl 1\"a64_env_sha2\")(bl\"a64_env_prefix_val\")(cmp-i 0 0)(bcond\"lt\"\".La_cpu_chk_noshani\")(mov-rr 6 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_chk_noshani\")(mov-rr 0 8)(adr-lbl 1\"a64_env_noshani\")(bl\"a64_env_prefix_val\")(cmp-i 0 1)(bcond\"ne\"\".La_cpu_env_lp\")(movz 9 1 0)(b\".La_cpu_env_lp\")(lbl\".La_cpu_auxv\")(movz 8 0 0)(lbl\".La_cpu_aux_lp\")(ldr-x 0 4 0)(ldr-x 1 4 8)(add-i 4 4 16)(cbz 0\".La_cpu_apply\")(cmp-i 0 16)(bcond\"ne\"\".La_cpu_aux_lp\")(mov-rr 8 1)(b\".La_cpu_aux_lp\")(lbl\".La_cpu_apply\")(cmp-i 5 2)(bcond\"eq\"\".La_cpu_crc_st\")(movz 5 2 0)(tbz 8 7\".La_cpu_crc_st\")(movz 5 1 0)(lbl\".La_cpu_crc_st\")(adr-lbl 16\"rt_has_sse42\")(str-x 5 16 0)(cbnz 9\".La_cpu_sha_off\")(cbz 6\".La_cpu_sha_st\")(tbz 8 6\".La_cpu_sha_off\")(movz 6 2 0)(tbz 8 5\".La_cpu_sha_st\")(movz 6 1 0)(b\".La_cpu_sha_st\")(lbl\".La_cpu_sha_off\")(movz 6 0 0)(lbl\".La_cpu_sha_st\")(adr-lbl 16\"rt_has_sha_ni\")(str-x 6 16 0)(mov-rr 30 7)(lbl\".La_cpu_ret_imm\")(ret)");
}

