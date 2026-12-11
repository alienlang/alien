// [Alien pure view (cpp) | 99 fns, 0 structs | 34 effectful]
// effects: sys-exec=9, spawn=1

#include <any>
#include <concepts>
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

template <typename M = void>
struct AlPid {
  int64_t id{};
  AlPid() = default;
  AlPid(int64_t v) : id(v) {}
  template <typename U, std::enable_if_t<!std::is_same_v<U, M> && (std::is_void_v<U> || std::is_void_v<M>), int> = 0>
  AlPid(const AlPid<U>& o) : id(o.id) {}
  operator int64_t() const { return id; }
  bool operator==(const AlPid&) const = default;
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
template <typename M, typename K> inline auto al_del(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_del(*mp, k);
    return AlMap{};
  } else { (void)m; (void)k; return AlMap{}; }
}
inline AlVal al_recv() { return nullptr; }
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline AlVal al_print(const AlVal&) { return nullptr; }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline std::vector<std::string> al_sys_argv() { return {}; }
inline int64_t al_sys_mkdir(const std::string&) { return 0; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
inline AlVal al_monitor(const AlVal&) { return nullptr; }

[[nodiscard]] AlVal xar_st_t9c_mod_traits(auto td);

/// Type-only Wave-T9B source whose Rust view is self-contained, so `rustc` type-checks the erased
/// effect parameters and the `[T; N]` length-indexed arrays for real.
[[nodiscard]] AlVal xar_st_t9b_rs_src() {
  return al_cat("(struct (Router !e) (id i64))\n", "(struct (Route v w !e) (k v) (val w))\n", "(data (Res a !e) (Ok (v a)) (Err (m str)))\n", "(type RouterIo (Router !io))\n", "(type RouterPure (Router ()))\n", "(type RouteIo (Route str i64 !io))\n", "(type RouteFs (Route str i64 (!io !fs)))\n", "(type ResIo (Res i64 !io))\n", "(type Cells (f64-vec 4))\n", "(type Mask (u8-vec 8))\n", "(type Counts (i64-vec 5))\n", "(type Mixf (f32-vec 6))\n", "(type Idx (i32-vec 7))\n", "(type Tags (vec str 3))\n", "(type Grid (vec (vec i64 2) 3))\n", "(def t9b-rs-cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n", "(def t9b-rs-mask ((m (u8-vec 8))) -> (u8-vec 8) m)\n", "(def t9b-rs-counts ((c (i64-vec 5))) -> (i64-vec 5) c)\n", "(def t9b-rs-mix ((m (f32-vec 6))) -> (f32-vec 6) m)\n", "(def t9b-rs-idx ((i (i32-vec 7))) -> (i32-vec 7) i)\n", "(def t9b-rs-tags ((ts (vec str 3))) -> (vec str 3) ts)\n", "(def t9b-rs-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3) g)\n", "(def t9b-rs-router ((r (Router !io))) -> (Router !io) r)\n", "(def t9b-rs-route ((r (Route str i64 !io))) -> (Route str i64 !io) r)\n", "(def t9b-rs-res ((r (Res i64 !io))) -> (Res i64 !io) r)\n");
}

/// Python tail invoking the rendered demo so the length-indexed view runs end to end under python3.
[[nodiscard]] AlVal xar_st_t9b_py_tail() {
  return "print(t9b_demo())\n";
}

/// Node tail invoking the rendered demo so the JSDoc view runs end to end under node.
[[nodiscard]] AlVal xar_st_t9b_js_tail() {
  return "console.log(String(t9bDemo()));\n";
}

/// Assert the Python view erases `!e`/`!io` from class and alias type parameters and spells every
/// length-indexed vector as an imported `Annotated[list[T], N]`.
[[nodiscard]] AlVal xar_st_t9b_py_ok(auto py) {
  return xar_st_m_chk(
    py,
    _has(
      "from typing import Annotated",
      "class Route(Generic[V, W]):",
      "type RouterIo = Router",
      "type RouterPure = Router",
      "type RouteIo = Route[str, int]",
      "type RouteFs = Route[str, int]",
      "type ResIo = Res[int]",
      "type Cells = Annotated[list[float], 4]",
      "type Tags = Annotated[list[str], 3]",
      "type Mask = Annotated[list[int], 8]",
      "type Counts = Annotated[list[int], 5]",
      "type Mixf = Annotated[list[float], 6]",
      "type Idx = Annotated[list[int], 7]",
      "type Grid = Annotated[list[Annotated[list[int], 2]], 3]",
      "    cells: Annotated[list[float], 4]",
      "    tags: Annotated[list[str], 3]",
      "def t9b_router_id(r: Router) -> int:",
      "def t9b_route_key(r: Route[str, int]) -> str:",
      "def t9b_board_cells(b: Board) -> Annotated[list[float], 4]:",
      "def t9b_grid_rows(g: Annotated[list[Annotated[list[int], 2]], 3]) -> int:"
    ),
    _no("Io]", "class Router(Generic")
  );
}

/// Assert the JSDoc view drops effect arguments from `@typedef` applications and spells a
/// length-indexed `(vec T N)` as `Array<T>` (JSDoc types carry no comments) with typed arrays intact.
[[nodiscard]] AlVal xar_st_t9b_js_ok(auto js) {
  return xar_st_m_chk(
    js,
    _has(
      "/** @typedef {Router} RouterIo */",
      "/** @typedef {Route<string, bigint>} RouteIo */",
      "/** @typedef {Res<bigint>} ResIo */",
      "/** @typedef {Float64Array} Cells */",
      "/** @typedef {Array<string>} Tags */",
      "/** @typedef {Uint8Array} Mask */",
      "/** @typedef {bigint[]} Counts */",
      "/** @typedef {Float32Array} Mixf */",
      "/** @typedef {Int32Array} Idx */",
      "/** @typedef {Array<Array<bigint>>} Grid */",
      "@param {Router} r",
      "@param {Route<string, bigint>} r"
    ),
    _no("<Io>", "Io>")
  );
}

/// Assert the TypeScript view erases effect arguments and carries every vector length in a
/// `/* len=N */` comment, parenthesizing a commented element before the array suffix.
[[nodiscard]] AlVal xar_st_t9b_ts_ok(auto ts) {
  return xar_st_m_chk(
    ts,
    _has(
      "export interface Route<V, W> {",
      "export type RouterIo = Router;",
      "export type RouterPure = Router;",
      "export type RouteIo = Route<string, bigint>;",
      "export type RouteFs = Route<string, bigint>;",
      "export type ResIo = Res<bigint>;",
      "export type Cells = Float64Array /* len=4 */;",
      "export type Tags = readonly string[] /* len=3 */;",
      "export type Mask = Uint8Array /* len=8 */;",
      "export type Counts = bigint[] /* len=5 */;",
      "export type Mixf = Float32Array /* len=6 */;",
      "export type Idx = Int32Array /* len=7 */;",
      "export type Grid = readonly (readonly bigint[] /* len=2 */)[] /* len=3 */;",
      "  readonly cells: Float64Array /* len=4 */;",
      "  readonly tags: readonly string[] /* len=3 */;",
      "export function t9bRouterId(r: Router): bigint {",
      "export function t9bTagCount(ts: readonly string[] /* len=3 */): bigint {"
    ),
    _no("<Io>")
  );
}

/// Assert the Rust view erases effect parameters from struct and alias generics and lowers every
/// length-indexed vector to a native fixed-size array `[T; N]`.
[[nodiscard]] AlVal xar_st_t9b_rs_ok(auto rs, auto rs_live) {
  return al_and(
    xar_st_m_chk(
      rs,
      _has(
        "pub struct Route<V, W> {",
        "pub type RouterIo = Router;",
        "pub type RouteIo = Route<String, i64>;",
        "pub type ResIo = Res<i64>;",
        "pub type Cells = [f64; 4];",
        "pub type Tags = [String; 3];",
        "pub type Grid = [[i64; 2]; 3];",
        "    pub cells: [f64; 4],"
      ),
      _no("<Io>")
    ),
    [&]() -> AlVal {
      return xar_has_all(
        rs_live,
        "pub type RouterPure = Router;",
        "pub type RouteFs = Route<String, i64>;",
        "pub type Mask = [u8; 8];",
        "pub type Counts = [i64; 5];",
        "pub type Mixf = [f32; 6];",
        "pub type Idx = [i32; 7];",
        "pub fn t9b_rs_cells(c: [f64; 4]) -> [f64; 4] {",
        "pub fn t9b_rs_mask(m: [u8; 8]) -> [u8; 8] {",
        "pub fn t9b_rs_grid(g: [[i64; 2]; 3]) -> [[i64; 2]; 3] {",
        "pub fn t9b_rs_router(r: Router) -> Router {",
        "pub fn t9b_rs_route(r: Route<String, i64>) -> Route<String, i64> {",
        "pub fn t9b_rs_res(r: Res<i64>) -> Res<i64> {"
      );
    }
  );
}

/// Assert the Go view erases effect arguments from instantiations and documents each slice length in
/// a `/* len=N */` comment, keeping a nested length with its own `[]`.
[[nodiscard]] AlVal xar_st_t9b_go_ok(auto go_out) {
  return xar_st_m_chk(
    go_out,
    _has(
      "type Route[V any, W any] struct {",
      "type RouterIo = Router",
      "type RouterPure = Router",
      "type RouteIo = Route[string, int64]",
      "type RouteFs = Route[string, int64]",
      "type ResIo = Res[int64]",
      "type Cells = []float64 /* len=4 */",
      "type Tags = []string /* len=3 */",
      "type Mask = []uint8 /* len=8 */",
      "type Counts = []int64 /* len=5 */",
      "type Mixf = []float32 /* len=6 */",
      "type Idx = []int32 /* len=7 */",
      "type Grid = [] /* len=3 */ []int64 /* len=2 */",
      "\tCells []float64 /* len=4 */",
      "func t9bRouterId(r Router) int64 {",
      "func t9bCellsLen(cs []float64 /* len=4 */) int64 {"
    ),
    _no("[Io]")
  );
}

/// Assert the Erlang view erases the effect argument of a record-backed type and emits real `-type`
/// attributes for the length-indexed vectors, whose lists carry no length.
[[nodiscard]] AlVal xar_st_t9b_erl_ok(auto erl_out) {
  return xar_st_m_chk(
    erl_out,
    _has(
      "-export_type([cells/0, tags/0, mask/0, counts/0, mixf/0, idx/0, grid/0]).",
      "-type cells() :: list(float()).",
      "-type tags() :: list(string()).",
      "-type mask() :: list(integer()).",
      "-type counts() :: list(integer()).",
      "-type mixf() :: list(float()).",
      "-type idx() :: list(integer()).",
      "-type grid() :: list(list(integer())).",
      "%% -type routerio() :: router().",
      "%% -type routerpure() :: router().",
      "%% -type routeio() :: route(string(), integer()).",
      "%% -type routefs() :: route(string(), integer()).",
      "%% -type resio() :: res(integer()).",
      "% -spec t9b_router_id(router()) -> integer().",
      "% -spec t9b_cells_len(list(float())) -> integer()."
    ),
    _no("router(io())", "f64_vec(", "%% -type cells")
  );
}

/// Assert the C++20 view erases effect arguments from alias templates and documents each
/// `std::vector` length in a non-nesting `/* len=N */` comment.
[[nodiscard]] AlVal xar_st_t9b_cpp_ok(auto cpp_out) {
  return xar_st_m_chk(
    cpp_out,
    _has(
      "using RouterIo = Router;",
      "using RouterPure = Router;",
      "using RouteIo = Route<std::string, int64_t>;",
      "using RouteFs = Route<std::string, int64_t>;",
      "using ResIo = Res<int64_t>;",
      "using Cells = std::vector<double> /* len=4 */;",
      "using Tags = std::vector<std::string> /* len=3 */;",
      "using Mask = std::vector<uint8_t> /* len=8 */;",
      "using Counts = std::vector<int64_t> /* len=5 */;",
      "using Mixf = std::vector<float> /* len=6 */;",
      "using Idx = std::vector<int32_t> /* len=7 */;",
      "using Grid = std::vector<std::vector<int64_t> /* len=2 */> /* len=3 */;",
      "  std::vector<double> /* len=4 */ cells;",
      "[[nodiscard]] int64_t t9b_router_id(Router r) {"
    ),
    _no("Router<")
  );
}

/// Assert both compact rewriters round-trip every Wave-T9B form verbatim (effect parameters and
/// vector lengths preserved) and still re-read as Alien.
[[nodiscard]] AlVal xar_st_t9b_cmp_ok(auto cmp_src, auto cmp_ast) {
  return al_and(
    (!al_is_null(al_head(xar_parse_lisp(cmp_src)))),
    [&]() -> AlVal {
      return al_and(
        (!al_is_null(al_head(xar_parse_lisp(cmp_ast)))),
        [&]() -> AlVal {
          return al_and(
            xar_has_all(
              cmp_src,
              "(struct (Router !e) (id i64))",
              "(struct (Route v w !e) (k v) (val w))",
              "(data (Res a !e) (Ok (v a)) (Err (m str)))",
              "(type RouterIo (Router !io))",
              "(type RouterPure (Router ()))",
              "(type RouteIo (Route str i64 !io))",
              "(type RouteFs (Route str i64 (!io !fs)))",
              "(type Cells (f64-vec 4))",
              "(type Grid (vec (vec i64 2) 3))",
              "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))",
              "(def t9b-tag-count ((ts (vec str 3))) -> i64"
            ),
            [&]() -> AlVal {
              return xar_has_all(
                cmp_ast,
                "(struct (router !e) (id i64))",
                "(struct (route v w !e) (k v) (val w))",
                "(type routerio (router !io))",
                "(type routerpure (router nil))",
                "(type routeio (route str i64 !io))",
                "(type routefs (route str i64 (!io !fs)))",
                "(type cells (f64-vec 4))",
                "(type grid (vec (vec i64 2) 3))",
                "(def t9b-tag-count ((ts (vec str 3))) -> i64"
              );
            }
          );
        }
      );
    }
  );
}

/// Wave-T9B external-constructor fixture: `ExtRouter` and `ExtBox` are imported, so the renderer cannot resolve
/// their headers and must still erase a declared `!e`, a concrete capability `!io`, `!pure`, and `()` across
/// functions AND `struct`/`data`/`type` declarations (including single-field structs), while keeping `!Node`
/// uniqueness arguments, real value type parameters, and Python's `Annotated` import for generic `(vec a 4)`.
[[nodiscard]] AlVal xar_st_t9b_ext_src() {
  return al_cat("(struct (ExtBox1 !e) (r (ExtRouter !e)))\n", "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))\n", "(type (ExtAlias !e) (ExtRouter !e))\n", "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))\n", "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))\n", "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))\n", "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))\n", "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)\n", "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)\n", "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)\n");
}

/// Render the external-constructor fixture into one target view, so the erasure assertions cover all 8 targets
/// with no external toolchain and therefore no optional-tool skips.
[[nodiscard]] AlVal xar_st_t9b_ext_view(auto src, auto forms, auto lang) {
  if (al_equal(lang, "go")) {
    const auto o = xar_st_m_rgo(src, forms, nullptr);
    return o;
  } else if (al_equal(lang, "compact")) {
    const auto o = xar_st_m_rcmp_src(src, forms, AlMap{});
    return o;
  } else {
    const auto o = xar_st_m_rs(src, forms, lang, nullptr);
    return o;
  }
}

/// Assert that an imported or external type constructor erases its effect argument on every target (across functions,
/// single-field structs, data variants, and type aliases), and that generic `(vec a 4)` imports `Annotated` in Python.
[[nodiscard]] AlVal xar_st_t9b_ext_ok() {
  const auto src = xar_st_t9b_ext_src();
  const auto pres = xar_parse_lisp(src);
  const auto poly_src = "(def (t9b-poly-vec a) ((v (vec a 4))) -> i64 (len v))\n";
  const auto poly_pres = xar_parse_lisp(poly_src);
  if (al_is_null(al_head(pres)) || al_is_null(al_head(poly_pres))) {
    return nullptr;
  } else {
    const auto forms = al_tail(pres);
    const auto py = xar_st_t9b_ext_view(src, forms, "py");
    const auto py_poly = xar_st_t9b_ext_view(poly_src, al_tail(poly_pres), "py");
    const auto js = xar_st_t9b_ext_view(src, forms, "js");
    const auto ts = xar_st_t9b_ext_view(src, forms, "ts");
    const auto rs = xar_st_t9b_ext_view(src, forms, "rust");
    const auto go_out = xar_st_t9b_ext_view(src, forms, "go");
    const auto erl_out = xar_st_t9b_ext_view(src, forms, "erl");
    const auto cpp_out = xar_st_t9b_ext_view(src, forms, "cpp");
    const auto cmp = xar_st_t9b_ext_view(src, forms, "compact");
    return al_and(
      xar_st_m_has_none(py, "Extrouter[E]", "Extrouter[Any]", "Extbox[A, E]"),
      [&]() -> AlVal {
        return al_and(
          xar_st_m_has_none(js, "Extrouter<E>", "Extrouter<unknown>", "Extbox<A, E>"),
          [&]() -> AlVal {
            return al_and(
              xar_st_m_has_none(ts, "Extrouter<E>", "Extrouter<unknown>", "<A, E>"),
              [&]() -> AlVal {
                return al_and(
                  xar_st_m_has_none(rs, "Extrouter<E>", "Extrouter<Val>", "<A, E>"),
                  [&]() -> AlVal {
                    return al_and(
                      xar_st_m_has_none(go_out, "Extrouter[E]", "Extrouter[any]", "[A any, E any]"),
                      [&]() -> AlVal {
                        return al_and(
                          xar_st_m_has_none(erl_out, "extrouter(e())", "extrouter(any())"),
                          [&]() -> AlVal {
                            return al_and(
                              xar_st_m_has_none(cpp_out, "Extrouter<E>", "Extrouter<AlVal>", "typename A, typename E"),
                              [&]() -> AlVal {
                                return al_and(
                                  xar_has_all(
                                    py_poly,
                                    "from typing import Annotated",
                                    "def t9b_poly_vec[A](v: Annotated[list[A], 4]) -> int:"
                                  ),
                                  [&]() -> AlVal {
                                    return al_and(
                                      xar_has_all(
                                        py,
                                        "class ExtBox1:\n    r: Extrouter",
                                        "type ExtAlias = Extrouter",
                                        "def t9b_ext_var(r: Extrouter) -> int:",
                                        "def t9b_ext_io(r: Extrouter) -> int:",
                                        "def t9b_ext_pure(r: Extrouter) -> int:",
                                        "def t9b_ext_empty(r: Extrouter) -> int:",
                                        "def t9b_ext_ret(r: Extrouter) -> Extrouter:",
                                        "def t9b_ext_val[A](r: Extbox[A]) -> Extbox[A]:",
                                        "def t9b_ext_uniq(r: Extrouter[Node]) -> int:"
                                      ),
                                      [&]() -> AlVal {
                                        return al_and(
                                          xar_has_all(
                                            js,
                                            "/** @typedef {{ tag: \"MkW\", r: Extrouter }} ExtWrap */",
                                            "/** @typedef {Extrouter} ExtAlias */",
                                            "/** @param {Extrouter} r @caps !e @returns {bigint} */",
                                            "/** @param {Extrouter} r @caps !io @returns {bigint} */",
                                            "/** @param {Extrouter} r @returns {bigint} */",
                                            "/** @param {Extrouter} r @caps !e @returns {Extrouter} */",
                                            "/** @template A @param {Extbox<A>} r @caps !e @returns {Extbox<A>} */",
                                            "/** @param {Extrouter<Node>} r @caps !e @returns {bigint} */"
                                          ),
                                          [&]() -> AlVal {
                                            return al_and(
                                              xar_has_all(
                                                ts,
                                                "export interface ExtBox1 {\n  readonly r: Extrouter;\n}",
                                                "export type ExtWrap = { tag: \"MkW\"; r: Extrouter };",
                                                "export type ExtAlias = Extrouter;",
                                                "export function t9bExtVar(r: Extrouter): bigint {",
                                                "export function t9bExtIo(r: Extrouter): bigint {",
                                                "export function t9bExtPure(r: Extrouter): bigint {",
                                                "export function t9bExtEmpty(r: Extrouter): bigint {",
                                                "export function t9bExtRet(r: Extrouter): Extrouter {",
                                                "export function t9bExtVal<A>(r: Extbox<A>): Extbox<A> {",
                                                "export function t9bExtUniq(r: Extrouter<Node>): bigint {"
                                              ),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  xar_has_all(
                                                    rs,
                                                    "pub struct ExtBox1 {\n    pub r: Extrouter,\n}",
                                                    "pub fn make_extbox1(r: Extrouter) -> ExtBox1 {",
                                                    "pub enum ExtWrap {\n    MkW(Extrouter),\n}",
                                                    "pub type ExtAlias = Extrouter;",
                                                    "pub fn t9b_ext_var(r: Extrouter) -> i64 {",
                                                    "pub fn t9b_ext_io(r: Extrouter) -> i64 {",
                                                    "pub fn t9b_ext_pure(r: Extrouter) -> i64 {",
                                                    "pub fn t9b_ext_empty(r: Extrouter) -> i64 {",
                                                    "pub fn t9b_ext_ret(r: Extrouter) -> Extrouter {",
                                                    "pub fn t9b_ext_val<A>(r: Extbox<A>) -> Extbox<A> {",
                                                    "pub fn t9b_ext_uniq(r: Extrouter<Node>) -> i64 {"
                                                  ),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      xar_has_all(
                                                        go_out,
                                                        "type ExtBox1 struct {\n\tR Extrouter\n}",
                                                        "func makeExtbox1(r Extrouter) ExtBox1 {",
                                                        "type ExtAlias = Extrouter",
                                                        "func t9bExtVar(r Extrouter) int64 {",
                                                        "func t9bExtIo(r Extrouter) int64 {",
                                                        "func t9bExtPure(r Extrouter) int64 {",
                                                        "func t9bExtEmpty(r Extrouter) int64 {",
                                                        "func t9bExtRet(r Extrouter) Extrouter {",
                                                        "func t9bExtVal[A any](r Extbox[A]) Extbox[A] {",
                                                        "func t9bExtUniq(r Extrouter[Node]) int64 {"
                                                      ),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          xar_has_all(
                                                            erl_out,
                                                            "make_extbox1(R) -> #extbox1{r = R}.",
                                                            "%% -type extwrap() :: {mkw, extrouter()}.",
                                                            "%% -type extalias() :: extrouter().",
                                                            "% -spec t9b_ext_var(extrouter()) -> integer().",
                                                            "% -spec t9b_ext_io(extrouter()) -> integer().",
                                                            "% -spec t9b_ext_pure(extrouter()) -> integer().",
                                                            "% -spec t9b_ext_empty(extrouter()) -> integer().",
                                                            "% -spec t9b_ext_ret(extrouter()) -> extrouter().",
                                                            "% -spec t9b_ext_val(extbox(A)) -> extbox(A).",
                                                            "% -spec t9b_ext_uniq(extrouter(node())) -> integer()."
                                                          ),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              xar_has_all(
                                                                cpp_out,
                                                                "struct ExtBox1 {\n  Extrouter r;\n};",
                                                                "[[nodiscard]] inline ExtBox1 make_extbox1(Extrouter r) {",
                                                                "using ExtAlias = Extrouter;",
                                                                "[[nodiscard]] int64_t t9b_ext_var(Extrouter r) {",
                                                                "[[nodiscard]] int64_t t9b_ext_io(Extrouter r) {",
                                                                "[[nodiscard]] int64_t t9b_ext_pure(Extrouter r) {",
                                                                "[[nodiscard]] int64_t t9b_ext_empty(Extrouter r) {",
                                                                "[[nodiscard]] Extrouter t9b_ext_ret(Extrouter r) {",
                                                                "[[nodiscard]] Extbox<A> t9b_ext_val(Extbox<A> r) {",
                                                                "[[nodiscard]] int64_t t9b_ext_uniq([[maybe_unused]] Extrouter<Node> r) {"
                                                              ),
                                                              [&]() -> AlVal {
                                                                return xar_has_all(
                                                                  cmp,
                                                                  "(struct (ExtBox1 !e) (r (ExtRouter !e)))",
                                                                  "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))",
                                                                  "(type (ExtAlias !e) (ExtRouter !e))",
                                                                  "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))",
                                                                  "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))",
                                                                  "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))",
                                                                  "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))",
                                                                  "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)",
                                                                  "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)",
                                                                  "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)"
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
}

/// Check Wave-T9B length-indexed vectors and declared or imported effect-parameterized types.
/// Verify effect erasure in target type lists, preservation in compact and host execution where supported.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t9b_types_all_langs(auto td) {
  const auto src = xar_st_t9b_src();
  const auto rs_src = xar_st_t9b_rs_src();
  const auto pres = xar_parse_lisp(src);
  const auto rs_pres = xar_parse_lisp(rs_src);
  if (al_is_null(al_head(pres)) || al_is_null(al_head(rs_pres))) {
    return xar_st_report(
      "t9b-types-all-langs",
      nullptr,
      "parse error in t9b-types-all-langs fixtures"
    );
  } else {
    const auto forms = al_tail(pres);
    const auto rs_forms = al_tail(rs_pres);
    return xar_st_m_render_src(
      src,
      forms,
      py("py")(js("js"), ts("ts"), rs("rust"), go_out(al_sym(":go")), erl_out("erl"), cmp_src(al_sym(":cmp-src")), cmp_ast(al_sym(":cmp"))),
      [&]() -> AlVal {
        const auto rs_live = xar_st_m_rs(rs_src, rs_forms, "rust", nullptr);
        const auto cpp_out = xar_st_m_rs(src, forms, "cpp", nullptr);
        return xar_with_py_js_check(
          td,
          "t9bty",
          py,
          js,
          py_syn_ok,
          py_syn_err,
          js_syn_ok,
          js_syn_err,
          xar_st_m_with_val(
            td,
            (ts_ok(ts_err, "t9b_typing.ts", ts, "ts"))(go_ok(go_err, "t9b_typing.go", go_out, "go"), rs_ok(rs_err, "t9b_typing.rs", rs_live, "rust"), erl_ok(erl_err, "alien_mod.erl", erl_out, "erl"), cpp_ok(cpp_err, "t9b_cpp.cpp", cpp_out, "cpp")),
            [&]() -> AlVal {
              const auto nodeb = xar_which_cached("node", td);
              const auto js_run = xar_exec_expect_ok(
                "node",
                nodeb,
                al_list(nodeb, "-"),
                al_cat(js, "\n", xar_st_t9b_js_tail()),
                "15",
                "t9b-types node",
                al_cat(td, "/x")
              );
              const auto py_run = xar_st_run_py(td, "t9b-types python", py, xar_st_t9b_py_tail(), "15");
              const auto py_chk = xar_st_t9b_py_ok(py);
              const auto js_chk = xar_st_t9b_js_ok(js);
              const auto ts_chk = xar_st_t9b_ts_ok(ts);
              const auto rs_chk = xar_st_t9b_rs_ok(rs, rs_live);
              const auto go_chk = xar_st_t9b_go_ok(go_out);
              const auto erl_chk = xar_st_t9b_erl_ok(erl_out);
              const auto cpp_chk = xar_st_t9b_cpp_ok(cpp_out);
              const auto cmp_ok = xar_st_t9b_cmp_ok(cmp_src, cmp_ast);
              const auto ext_ok = xar_st_t9b_ext_ok();
              const auto ok = al_and(
                py_syn_ok,
                [&]() -> AlVal {
                  return al_and(
                    js_syn_ok,
                    [&]() -> AlVal {
                      return al_and(
                        ts_ok,
                        [&]() -> AlVal {
                          return al_and(
                            go_ok,
                            [&]() -> AlVal {
                              return al_and(
                                rs_ok,
                                [&]() -> AlVal {
                                  return al_and(
                                    erl_ok,
                                    [&]() -> AlVal {
                                      return al_and(
                                        cpp_ok,
                                        [&]() -> AlVal {
                                          return al_and(
                                            py_run,
                                            [&]() -> AlVal {
                                              return al_and(
                                                js_run,
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    py_chk,
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        js_chk,
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            ts_chk,
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                rs_chk,
                                                                [&]() -> AlVal {
                                                                  return al_and(
                                                                    go_chk,
                                                                    [&]() -> AlVal {
                                                                      return al_and(
                                                                        erl_chk,
                                                                        [&]() -> AlVal {
                                                                          return al_and(
                                                                            cpp_chk,
                                                                            [&]() -> AlVal {
                                                                              return al_and(cmp_ok, [&]() -> AlVal { return ext_ok; });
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
              return xar_st_report(
                "t9b-types-all-langs",
                ok,
                [&]() -> AlVal {
                  if (al_truthy(ok)) {
                    return "effect-parameterized struct/data/type (declared and imported) and length-indexed vectors across all 8 targets + py/js run=15 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok";
                  } else {
                    return al_cat(xar_st_m_okstrs(
                      "py-syn"(py_syn_ok, py_syn_err),
                      "js-syn"(js_syn_ok, js_syn_err),
                      "ts"(ts_ok, ts_err),
                      "go"(go_ok, go_err),
                      "rs"(rs_ok, rs_err),
                      "erl"(erl_ok, erl_err),
                      "cpp"(cpp_ok, cpp_err)
                    ), " py-run=", xar_st_m_tf(py_run), " js-run=", xar_st_m_tf(js_run), xar_st_m_flags(
                      "py"(py_chk),
                      "js"(js_chk),
                      "ts-c"(ts_chk),
                      "rs-c"(rs_chk),
                      "go-c"(go_chk),
                      "erl-c"(erl_chk),
                      "cpp-c"(cpp_chk),
                      "ext"(ext_ok),
                      "cmp"(cmp_ok)
                    ));
                  }
                }()
              );
            }()
          )
        );
      }()
    );
  }
}

/// Alien source exercising every Wave-T9C trait form: trait declarations with method headers, impls
/// for several concrete types, and constrained generic headers (single, multiple and effect-variable).
[[nodiscard]] AlVal xar_st_t9c_src() {
  return al_cat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", "(trait (Eq a)\n", "  (same ((x a) (y a)) -> bool))\n", "\n", "(trait (Show a)\n", "  (show ((x a)) -> str))\n", "\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n", "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", "(impl (Ord str)\n", "  (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1))\n", "  (def eqv ((x str) (y str)) -> bool (equal x y)))\n", "\n", "(impl (Eq i64)\n", "  (def same ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", "(impl (Show i64)\n", "  (def show ((x i64)) -> str (str x)))\n", "\n", "(def (max-of (a Ord)) ((x a) (y a)) -> a\n", "  (if (fx> (cmp x y) 0) x y))\n", "\n", "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64\n", "  (cmp x y))\n", "\n", "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e\n", "  (cmp x y))\n", "\n", "(def main () -> i64 (fx+ (max-of 3 9) (rank 1 2)))\n");
}

/// Python tail running the monomorphic forwarders of both `Ord` impls end to end.
[[nodiscard]] AlVal xar_st_t9c_py_tail() {
  return "print(str(main()) + \":\" + str(cmp(\"a\", \"b\")))\n";
}

/// Node tail running the monomorphic forwarders of both `Ord` impls end to end.
[[nodiscard]] AlVal xar_st_t9c_js_tail() {
  return "console.log(String(main()) + \":\" + String(cmp(\"a\", \"b\")));\n";
}

/// Assert the Python view renders traits as `Protocol` classes, impls as static-method bundles and a
/// constrained header as a PEP 695 bound, with a type dispatch across the two `Ord` impls.
[[nodiscard]] AlVal xar_st_t9c_py_ok(auto py) {
  return xar_st_m_chk(
    py,
    _has(
      "from typing import Protocol",
      "class Ord[A](Protocol):",
      "    def cmp(self, x: A, y: A) -> int: ...",
      "    def eqv(self, x: A, y: A) -> bool: ...",
      "class Show[A](Protocol):",
      "def ord_i64_cmp(x: int, y: int) -> int:",
      "class Ord_i64:",
      "    cmp = staticmethod(ord_i64_cmp)",
      "class Ord_str:",
      "    cmp = staticmethod(ord_str_cmp)",
      "def cmp(x, y):",
      "    if isinstance(x, int) and not isinstance(x, bool):",
      "        return ord_i64_cmp(x, y)",
      "    return ord_str_cmp(x, y)",
      "def max_of[A: Ord](x: A, y: A) -> A:",
      "# requires: A: Eq + Ord",
      "def rank[A](x: A, y: A) -> int:",
      "def tagged[A: Ord, B: Show](x: A, y: A, tag: B) -> int:"
    ),
    _no("trait(", "impl(")
  );
}

/// Assert the JavaScript view renders a trait as a JSDoc typedef, an impl as a frozen dictionary and
/// a bare trait-method call as a `typeof` dispatch.
[[nodiscard]] AlVal xar_st_t9c_js_ok(auto js) {
  return xar_st_m_chk(
    js,
    _has(
      " * @typedef {Object} Ord",
      " * @property {(x: A, y: A) => bigint} cmp",
      " * @property {(x: A) => string} show",
      "const Ord_i64 = Object.freeze({ cmp: ordI64Cmp, eqv: ordI64Eqv });",
      "const Ord_str = Object.freeze({ cmp: ordStrCmp, eqv: ordStrEqv });",
      "function cmp(x, y) {",
      "  if (typeof x === \"bigint\") {",
      "    return ordI64Cmp(x, y);",
      "@requires A: Ord",
      "const show = showI64Show;"
    ),
    _no("trait(")
  );
}

/// Assert the TypeScript view renders a trait as an exported interface, an impl as a typed dictionary
/// and constrained headers as `extends` bounds (intersection for several constraints).
[[nodiscard]] AlVal xar_st_t9c_ts_ok(auto ts) {
  return xar_st_m_chk(
    ts,
    _has(
      "export interface Ord<A = unknown> {",
      "  cmp(x: A, y: A): bigint;",
      "  eqv(x: A, y: A): boolean;",
      "export interface Show<A = unknown> {",
      "  show(x: A): string;",
      "const Ord_i64: Ord<bigint> = { cmp: ordI64Cmp, eqv: ordI64Eqv };",
      "const Ord_str: Ord<string> = { cmp: ordStrCmp, eqv: ordStrEqv };",
      "export function maxOf<A extends Ord>(x: A, y: A): A {",
      "export function rank<A extends Eq & Ord>(x: A, y: A): bigint {",
      "export function tagged<A extends Ord, B extends Show>(x: A, y: A, tag: B): bigint {"
    ),
    _no("impl(")
  );
}

/// Assert the Rust view renders a real `trait`, real `impl` blocks and trait-bounded generics whose
/// method calls resolve through the bound.
[[nodiscard]] AlVal xar_st_t9c_rs_ok(auto rs) {
  return xar_st_m_chk(
    rs,
    _has(
      "pub trait Ord {",
      "    fn cmp(x: Self, y: Self) -> i64;",
      "    fn eqv(x: Self, y: Self) -> bool;",
      "pub trait Show {",
      "    fn show(x: Self) -> String;",
      "impl Ord for i64 {",
      "    fn cmp(x: i64, y: i64) -> i64 {",
      "impl Ord for String {",
      "impl Eq for i64 {",
      "pub fn max_of<A: Ord + Clone>(x: A, y: A) -> A {",
      "    if (A::cmp(x.clone(), y.clone()) > 0) {",
      "pub fn rank<A: Eq + Ord + Clone>(x: A, y: A) -> i64 {",
      "pub fn tagged<A: Ord + Clone, B: Show + Clone>(x: A, y: A, tag: B) -> i64 {"
    ),
    _no("pub fn al_toplevel", "pub fn cmp(x: i64")
  );
}

/// Assert the Go view renders a trait as a constraint interface, an impl as a dictionary type with a
/// conformance check, and constrained generics as bounded type parameters.
[[nodiscard]] AlVal xar_st_t9c_go_ok(auto go) {
  return xar_st_m_chk(
    go,
    _has(
      "type Ord[A any] interface {",
      "\tcmp(x A, y A) int64",
      "\teqv(x A, y A) bool",
      "type Show[A any] interface {",
      "type OrdI64 struct{}",
      "func (OrdI64) cmp(x int64, y int64) int64 {",
      "\treturn ordI64Cmp(x, y)",
      "var _ Ord[int64] = OrdI64{}",
      "var _ Ord[string] = OrdStr{}",
      "// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)\nfunc maxOf[A any](x A, y A) A {",
      "func rank[A any](x A, y A) int64 {",
      "func tagged[A any, B any](x A, y A, tag B) int64 {",
      "func show(x any) string {"
    ),
    _no("func init() {\n\ttrait")
  );
}

/// Assert the Erlang view documents the trait as callbacks, emits per-impl functions, dispatches a
/// multi-impl method with guards and forwards a single-impl one directly.
[[nodiscard]] AlVal xar_st_t9c_erl_ok(auto erl) {
  return xar_st_m_chk(
    erl,
    _has(
      "% -callback cmp(A, A) -> integer().",
      "% -callback show(A) -> string().",
      "ord_i64_cmp(X, Y) ->",
      "ord_str_cmp(X, Y) ->",
      "cmp(X, Y) when is_integer(X) ->",
      "    ord_i64_cmp(X, Y);",
      "    ord_str_cmp(X, Y).",
      "show(X) ->",
      "% requires: A: Ord",
      "% requires: A: Eq + Ord"
    ),
    _no("al_toplevel")
  );
}

/// Assert the C++20 view renders a trait as a concept over the impls' overload set, hoists the impl
/// prototypes above it and spells constrained generics as terse or `requires` template headers.
[[nodiscard]] AlVal xar_st_t9c_cpp_ok(auto cpp) {
  return xar_st_m_chk(
    cpp,
    _has(
      "#include <concepts>",
      "concept Ord = requires(A cmp_x, A cmp_y, A eqv_x, A eqv_y) {",
      "  { cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
      "  { eqv(eqv_x, eqv_y) } -> std::convertible_to<bool>;",
      "concept Show = requires(A show_x) {",
      "[[nodiscard]] int64_t cmp(int64_t x, int64_t y);",
      "[[nodiscard]] int64_t cmp(int64_t x, int64_t y) {",
      "template <Ord A>",
      "requires (Eq<A> && Ord<A>)",
      "[[nodiscard]] int64_t rank(A x, A y) {"
    ),
    _no("xar_init_")
  );
}

/// Assert both compact paths round-trip the trait, impl and constrained generic headers unchanged,
/// the source-backed path keeping the declaration casing and the AST path the parsed lowercase names.
[[nodiscard]] AlVal xar_st_t9c_cmp_ok(auto cmp_src, auto cmp_ast) {
  return al_and(
    xar_has_all(
      cmp_src,
      "(trait (Ord a)",
      "  (cmp ((x a) (y a)) -> i64)",
      "(impl (Ord i64)",
      "(impl (Ord str)",
      "(def (max-of (a Ord)) ((x a) (y a)) -> a",
      "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64",
      "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e"
    ),
    [&]() -> AlVal {
      return xar_has_all(
        cmp_ast,
        "(trait (ord a) (cmp ((x a) (y a)) -> i64)",
        "(impl (ord i64)",
        "(def cmp ((x i64) (y i64)) -> i64",
        "(def (max-of (a ord)) ((x a) (y a)) -> a",
        "(def (rank (a eq ord)) ((x a) (y a)) -> i64",
        "(def (tagged (a ord) (b show) !e)"
      );
    }
  );
}

/// Alien source for the Wave-T9C edge battery: a method-free trait, an empty impl, a trait method
/// whose bare name an ordinary function already owns, an impl declared before its trait, and a
/// single-impl method reached by a bare call.
[[nodiscard]] AlVal xar_st_t9c_edge_src() {
  return al_cat("(trait (Empty a))\n", "(impl (Empty i64))\n", "(impl (Late i64)\n", "  (def tick ((x i64)) -> i64 (fx+ x 1)))\n", "(trait (Late a)\n", "  (tick ((x a)) -> i64))\n", "(def cmp ((a i64) (b i64)) -> i64 (fx- a b))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(trait (Show a)\n", "  (show ((x a)) -> str))\n", "(impl (Show i64)\n", "  (def show ((x i64)) -> str (str x)))\n", "(def main () -> i64 (fx+ (cmp 5 2) (tick 1)))\n");
}

/// Assert the edge battery renders a method-free trait as a satisfiable concept, keeps an ordinary
/// function that owns a trait method's name as the only holder of that name, and still reaches a
/// single-impl method from a bare call.
[[nodiscard]] AlVal xar_st_t9c_edge_ok(auto py, auto rs, auto go_out, auto cpp) {
  return al_and(
    xar_has_all(
      cpp,
      "concept Empty = true;",
      "[[nodiscard]] int64_t ord_cmp(int64_t x, int64_t y);",
      "{ ord_cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
      "[[nodiscard]] int64_t cmp(int64_t a, int64_t b) {",
      "[[nodiscard]] int64_t tick(int64_t x) {"
    ),
    [&]() -> AlVal {
      return al_and(
        xar_st_m_chk(
          rs,
          _has(
            "pub trait Empty {",
            "pub fn cmp(a: i64, b: i64) -> i64 {",
            "impl Ord for i64 {",
            "pub fn tick<A: Late>(x: A) -> i64 {",
            "    A::tick(x)"
          ),
          _no("pub fn cmp(x: i64, y: i64)")
        ),
        [&]() -> AlVal {
          return al_and(
            xar_st_m_chk(
              py,
              _has(
                "class Empty[A](Protocol):",
                "    pass",
                "class Empty_i64:",
                "def cmp(a: int, b: int) -> int:",
                "tick = late_i64_tick"
              ),
              _no("cmp = ord_i64_cmp")
            ),
            [&]() -> AlVal {
              return xar_st_m_chk(
                go_out,
                _has(
                  "type Empty[A any] interface {",
                  "var _ Empty[int64] = EmptyI64{}",
                  "func tick(x any) int64 {"
                ),
                _no("func cmp(x int64, y int64) int64 {")
              );
            }
          );
        }
      );
    }
  );
}

/// Render and live-validate the Wave-T9C edge battery, the shapes a trait with no methods, a name
/// already owned by an ordinary function, and an impl preceding its trait would otherwise break.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t9c_edge_check(auto td) {
  const auto src = xar_st_t9c_edge_src();
  const auto pres = xar_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return std::vector<AlVal>{nullptr, "parse error in t9c edge battery"};
  } else {
    const auto forms = al_tail(pres);
    return xar_st_m_render_src(
      src,
      forms,
      py("py")(rs("rust"), go_out(al_sym(":go")), cpp("cpp")),
      xar_st_m_with_val(
        td,
        (rs_ok(rs_err, "t9c_edge.rs", rs, "rust"))(go_ok(go_err, "t9c_edge.go", go_out, "go"), cpp_ok(cpp_err, "t9c_edge_cpp.cpp", cpp, "cpp")),
        [&]() -> AlVal {
          const auto txt_ok = xar_st_t9c_edge_ok(py, rs, go_out, cpp);
          const auto ok = al_and(
            rs_ok,
            [&]() -> AlVal {
              return al_and(go_ok, [&]() -> AlVal { return al_and(cpp_ok, [&]() -> AlVal { return txt_ok; }); });
            }
          );
          return std::vector<AlVal>{
            ok,
            al_cat(xar_st_m_okstrs(
              "edge-rs"(rs_ok, rs_err),
              "edge-go"(go_ok, go_err),
              "edge-cpp"(cpp_ok, cpp_err)
            ), " edge-txt=", xar_st_m_tf(txt_ok)),
          };
        }()
      )
    );
  }
}

/// Wave-T9C trait parity: lightweight traits, impls for several concrete types and constrained
/// generic headers rendered idiomatically across all 8 targets, with live python3 and node runs
/// (`8:1`), Node TS stripping, `rustc`, `gofmt`, `erlc` and `g++ -std=c++20` checks.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t9c_traits_all_langs(auto td) {
  const auto src = xar_st_t9c_src();
  const auto pres = xar_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return xar_st_report(
      "t9c-traits-all-langs",
      nullptr,
      "parse error in t9c-traits-all-langs fixture"
    );
  } else {
    const auto forms = al_tail(pres);
    return xar_st_m_render_src(
      src,
      forms,
      py("py")(js("js"), ts("ts"), rs("rust"), go_out(al_sym(":go")), erl_out("erl"), cmp_src(al_sym(":cmp-src")), cmp_ast(al_sym(":cmp")), cpp_out("cpp")),
      xar_with_py_js_check(
        td,
        "t9ctr",
        py,
        js,
        py_syn_ok,
        py_syn_err,
        js_syn_ok,
        js_syn_err,
        xar_st_m_with_val(
          td,
          (ts_ok(ts_err, "t9c_traits.ts", ts, "ts"))(go_ok(go_err, "t9c_traits.go", go_out, "go"), rs_ok(rs_err, "t9c_traits.rs", rs, "rust"), erl_ok(erl_err, "alien_mod.erl", erl_out, "erl"), cpp_ok(cpp_err, "t9c_cpp.cpp", cpp_out, "cpp")),
          [&]() -> AlVal {
            const auto nodeb = xar_which_cached("node", td);
            const auto js_run = xar_exec_expect_ok(
              "node",
              nodeb,
              al_list(nodeb, "-"),
              al_cat(js, "\n", xar_st_t9c_js_tail()),
              "8:1",
              "t9c-traits node",
              al_cat(td, "/x")
            );
            const auto py_run = xar_st_run_py(td, "t9c-traits python", py, xar_st_t9c_py_tail(), "8:1");
            const auto py_chk = xar_st_t9c_py_ok(py);
            const auto js_chk = xar_st_t9c_js_ok(js);
            const auto ts_chk = xar_st_t9c_ts_ok(ts);
            const auto rs_chk = xar_st_t9c_rs_ok(rs);
            const auto go_chk = xar_st_t9c_go_ok(go_out);
            const auto erl_chk = xar_st_t9c_erl_ok(erl_out);
            const auto cpp_chk = xar_st_t9c_cpp_ok(cpp_out);
            const auto cmp_ok = xar_st_t9c_cmp_ok(cmp_src, cmp_ast);
            const auto edge = xar_st_t9c_edge_check(td);
            const auto edge_ok = al_at_c<0>(edge);
            const auto ok = al_and(
              py_syn_ok,
              [&]() -> AlVal {
                return al_and(
                  js_syn_ok,
                  [&]() -> AlVal {
                    return al_and(
                      ts_ok,
                      [&]() -> AlVal {
                        return al_and(
                          go_ok,
                          [&]() -> AlVal {
                            return al_and(
                              rs_ok,
                              [&]() -> AlVal {
                                return al_and(
                                  erl_ok,
                                  [&]() -> AlVal {
                                    return al_and(
                                      cpp_ok,
                                      [&]() -> AlVal {
                                        return al_and(
                                          py_run,
                                          [&]() -> AlVal {
                                            return al_and(
                                              js_run,
                                              [&]() -> AlVal {
                                                return al_and(
                                                  py_chk,
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      js_chk,
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          ts_chk,
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              rs_chk,
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  go_chk,
                                                                  [&]() -> AlVal {
                                                                    return al_and(
                                                                      erl_chk,
                                                                      [&]() -> AlVal {
                                                                        return al_and(
                                                                          cpp_chk,
                                                                          [&]() -> AlVal {
                                                                            return al_and(cmp_ok, [&]() -> AlVal { return edge_ok; });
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
            return xar_st_report(
              "t9c-traits-all-langs",
              ok,
              [&]() -> AlVal {
                if (al_truthy(ok)) {
                  return "lightweight traits, impls and constrained generics across all 8 targets + py/js run=8:1 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact + edge battery ok";
                } else {
                  return al_cat(xar_st_m_okstrs(
                    "py-syn"(py_syn_ok, py_syn_err),
                    "js-syn"(js_syn_ok, js_syn_err),
                    "ts"(ts_ok, ts_err),
                    "go"(go_ok, go_err),
                    "rs"(rs_ok, rs_err),
                    "erl"(erl_ok, erl_err),
                    "cpp"(cpp_ok, cpp_err)
                  ), xar_st_m_flags(
                    "py-run"(py_run),
                    "js-run"(js_run),
                    "py"(py_chk),
                    "js"(js_chk),
                    "ts-c"(ts_chk),
                    "rs-c"(rs_chk),
                    "go-c"(go_chk),
                    "erl-c"(erl_chk),
                    "cpp-c"(cpp_chk),
                    "cmp"(cmp_ok)
                  ), " ", al_at_c<1>(edge));
                }
              }()
            );
          }()
        )
      )
    );
  }
}

/// Alien fixture for W10-Render gap (a): multi-type-param same-trait calls, non-zero dispatch index,
/// local let aliasing and shadowing, local method shadowing, concrete args, and 3-param + `!e`.
[[nodiscard]] AlVal xar_st_w10_a_src() {
  return al_cat("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(trait (Tag a) (tag-it ((k i64) (v a)) -> i64))\n", "(trait (Size a) (size ((x a)) -> i64))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if (equal x y) 0 1)))\n", "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n", "(impl (Tag i64) (def tag-it ((k i64) (v i64)) -> i64 (fx+ k v)))\n", "(impl (Tag bool) (def tag-it ((k i64) (v bool)) -> i64 (if (equal v t) k 0)))\n", "(impl (Size i64) (def size ((x i64)) -> i64 x))\n", "(data OptI64 (OptNone) (OptSome (v i64)))\n", "(def (both (a Ord) (b Ord)) ((x a) (y b)) -> i64\n", "  (let ((z y))\n", "    (fx+ (cmp x x) (fx+ (cmp y y) (fx+ (cmp z y) (cmp 5 2))))))\n", "(def (both-tag (a Tag) (b Tag)) ((x a) (y b)) -> i64\n", "  (fx+ (tag-it 1 x) (tag-it 2 y)))\n", "(def (shadow-var (a Ord) (b Ord)) ((x a) (y b)) -> i64\n", "  (let ((x y)) (cmp x x)))\n", "(def (shadow-method (a Ord)) ((x a)) -> i64\n", "  (let ((cmp (lambda ((u i64)) -> i64 (fx+ u 1)))) (cmp 5)))\n", "(def (concrete-let (a Ord)) ((x a)) -> i64\n", "  (let ((k 5) (s \"a\")) (fx+ (cmp x x) (fx+ (cmp k 2) (fx+ (cmp (fx+ 1 2) 3) (cmp s \"b\"))))))\n", "(def (shadow-bind-match (a Size)) ((x a) (o OptI64)) -> i64\n", "  (fx+ (size x) (fx+ (bind (x y) (values 5 6) (fx+ (size x) y)) (match o ((OptSome x) (size x)) (OptNone 0)))))\n", "(def (three-eff (a Ord) (b Ord) (c Ord) !e) ((x a) (y b) (z c)) -> i64 !e\n", "  (fx+ (cmp x x) (fx+ (cmp y y) (cmp z z))))\n", "(def main () -> i64\n", "  (fx+ (both 10 t) (fx+ (both-tag 5 t) (fx+ (shadow-var 1 t) (fx+ (shadow-method 2) (fx+ (concrete-let 3) (fx+ (shadow-bind-match 4 (OptSome 7)) (three-eff 1 t 2))))))))\n");
}

/// Alien fixture for W10-Render gap (b1): impl for an undeclared trait must never invent `impl Ghost`.
[[nodiscard]] AlVal xar_st_w10_b1_src() {
  return al_cat("(impl (Ghost i64) (def boo ((x i64)) -> i64 (fx+ x 1)))\n", "(def main () -> i64 (boo 5))\n");
}

/// Alien fixture for W10-Render gap (b2): function-typed trait params (including Self-referencing fn
/// types and repeated calls through a constrained generic) across Rust, C++20, Go, TS, Py, and Erl.
[[nodiscard]] AlVal xar_st_w10_b2_src() {
  return al_cat("(trait (Fold a)\n", "  (fold1 ((x a) (f (fn (a i64) i64))) -> i64)\n", "  (fold2 ((x a) (g (fn (i64) i64))) -> i64))\n", "(impl (Fold i64)\n", "  (def fold1 ((x i64) (f (fn (i64 i64) i64))) -> i64 (f x 1))\n", "  (def fold2 ((x i64) (g (fn (i64) i64))) -> i64 (g x)))\n", "(def (run-fold (a Fold)) ((x a) (f (fn (a i64) i64)) (g (fn (i64) i64))) -> i64\n", "  (fx+ (fold1 x f) (fx+ (fold1 x f) (fold2 x g))))\n", "(def main () -> i64\n", "  (run-fold 5 (lambda ((a i64) (b i64)) -> i64 (fx+ a b)) (lambda ((n i64)) -> i64 (fx* n 2))))\n");
}

/// Alien fixture for W10-Render gap (c1): multi-method trait with different impl parameter names,
/// polymorphic `-> a` return, and zero-arg method across C++20, Go, TS, Py, and Erl.
[[nodiscard]] AlVal xar_st_w10_c1_src() {
  return al_cat("(trait (Pick a)\n", "  (choose ((a1 a) (a2 a)) -> a)\n", "  (tag ((k i64) (v a)) -> i64)\n", "  (zero () -> i64))\n", "(impl (Pick i64)\n", "  (def choose ((x i64) (y i64)) -> i64 (if (fx> x y) x y))\n", "  (def tag ((k i64) (n i64)) -> i64 (fx+ k n))\n", "  (def zero () -> i64 0))\n", "(impl (Pick str)\n", "  (def choose ((s1 str) (s2 str)) -> str s1)\n", "  (def tag ((k i64) (s str)) -> i64 (fx+ k (len s)))\n", "  (def zero () -> i64 1))\n", "(def main () -> i64 (fx+ (choose 3 7) (fx+ (tag 1 \"hi\") (zero))))\n");
}

/// Alien fixture for W10-Render gap (c2): length-indexed vectors `(vec i64 4)`, `(f64-vec 4)`,
/// `(f64-vec 8)`, and `i64` (with `(vec i64 4)` declared before `(f64-vec 4)`) plus constrained
/// generic with `!e` and sized-vector parameters.
[[nodiscard]] AlVal xar_st_w10_c2_src() {
  return al_cat("(trait (Score a)\n", "  (score ((x a)) -> i64)\n", "  (pair-up ((x a) (v (f64-vec 4))) -> (vec a 2)))\n", "(impl (Score (vec i64 4))\n", "  (def score ((x (vec i64 4))) -> i64 (fx+ (at x 0) 100))\n", "  (def pair-up ((x (vec i64 4)) (v (f64-vec 4))) -> (vec (vec i64 4) 2) (vec x x)))\n", "(impl (Score (f64-vec 4))\n", "  (def score ((x (f64-vec 4))) -> i64 (int (f64-vec-ref x 0)))\n", "  (def pair-up ((x (f64-vec 4)) (v (f64-vec 4))) -> (vec (f64-vec 4) 2) (vec x v)))\n", "(impl (Score (f64-vec 8))\n", "  (def score ((x (f64-vec 8))) -> i64 (fx+ (int (f64-vec-ref x 0)) 10))\n", "  (def pair-up ((x (f64-vec 8)) (v (f64-vec 4))) -> (vec (f64-vec 8) 2) (vec x x)))\n", "(impl (Score i64)\n", "  (def score ((x i64)) -> i64 (fx+ x 1000))\n", "  (def pair-up ((x i64) (v (f64-vec 4))) -> (vec i64 2) (vec x x)))\n", "(def (combo (a Score) !e) ((x a) (ws (f64-vec 4)) (xs (vec a 3))) -> i64 !e\n", "  (fx+ (score x) (int (f64-vec-ref ws 0))))\n", "(def main () -> i64\n", "  (let ((v4 (f64-vec-from-list (list 1.0 2.0 3.0 4.0)))\n", "        (v8 (f64-vec-from-list (list 2.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0)))\n", "        ((vi (vec i64 4)) (vec 3 4 5 6)))\n", "    (fx+ (score v4) (fx+ (score v8) (fx+ (score vi) (score 4))))))\n");
}

/// Alien fixture for W10-Render gap (c3): inline module containing a trait, impl, and constrained def.
[[nodiscard]] AlVal xar_st_w10_c3_src() {
  return al_cat("(module m\n", "  (export Ord cmp use-cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "  (def (use-cmp (a Ord)) ((x a) (y a)) -> i64 (cmp x y)))\n", "(def main () -> i64 (m/use-cmp 5 3))\n");
}

/// Validate W10-Render gap (a) and (b1)/(b2) in Rust plus cross-backend checks on (b1)/(b2).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_w10_ab_check(auto td) {
  const auto sa = xar_st_w10_a_src();
  const auto sb1 = xar_st_w10_b1_src();
  const auto sb2 = xar_st_w10_b2_src();
  const auto pa = xar_parse_lisp(sa);
  const auto pb1 = xar_parse_lisp(sb1);
  const auto pb2 = xar_parse_lisp(sb2);
  if (al_is_null(al_head(pa)) || al_is_null(al_head(pb1)) || al_is_null(al_head(pb2))) {
    return std::vector<AlVal>{nullptr, "parse error in w10 ab fixtures"};
  } else {
    const auto rsa = xar_st_m_rs(sa, al_tail(pa), "rust", nullptr);
    return xar_st_m_render_src(
      sb1,
      al_tail(pb1),
      rsb1("rust")(gob1(al_sym(":go")), tsb1("ts"), pyb1("py")),
      xar_st_m_render_src(
        sb2,
        al_tail(pb2),
        rsb2("rust")(cppb2("cpp")),
        xar_st_m_with_val(
          td,
          (oka(ea, "w10_a.rs", rsa, "rust"))(okb1(eb1, "w10_b1.rs", rsb1, "rust"), okb2(eb2, "w10_b2.rs", rsb2, "rust"), okcb2(ecb2, "w10_b2_cpp.cpp", cppb2, "cpp"), okgb1(egb1, "w10_b1.go", gob1, "go"), oktb1(etb1, "w10_b1.ts", tsb1, "ts")),
          [&]() -> AlVal {
            const auto a_txt = xar_has_all(
              rsa,
              "A::cmp(x.clone(), x.clone())",
              "B::cmp(y.clone(), y.clone())",
              "B::cmp(z.clone(), y.clone())",
              "cmp(5, 2)",
              "A::tag_it(1, x.clone())",
              "B::tag_it(2, y.clone())",
              "B::cmp(x_2.clone(), x_2.clone())",
              "cmp(5)",
              "cmp(k, 2)",
              "cmp(al_wrap((1 + 2)), 3)",
              "cmp(s.to_string(), \"b\".to_string())",
              "A::size(x.clone())",
              "size(x_2)",
              "C::cmp(z.clone(), z.clone())"
            );
            const auto b1_txt = al_and(
              xar_st_m_chk(rsb1, _has("pub fn ghost_i64_boo"), _no("impl Ghost", "as Ghost")),
              [&]() -> AlVal {
                return ((!(al_truthy(xar_str_contains_p(gob1, "var _ Ghost")))) &&
                  (!(al_truthy(xar_str_contains_p(tsb1, ": Ghost<")))) &&
                  (!(al_truthy(xar_str_contains_p(pyb1, "from typing import Protocol")))));
              }
            );
            const auto b2_txt = al_and(
              xar_st_m_chk(
                rsb2,
                _has(
                  "fn fold1(x: Self, f: impl Fn(Self, i64) -> i64) -> i64 where Self: Sized;",
                  "fn fold2(x: Self, g: impl Fn(i64) -> i64) -> i64;",
                  "A::fold1(x.clone(), &f)",
                  "A::fold2(x.clone(), &g)"
                ),
                _no("f.clone()")
              ),
              [&]() -> AlVal {
                return xar_str_contains_p(cppb2, "std::type_identity_t<std::function<int64_t(A, int64_t)>>");
              }
            );
            const auto ok = al_and(
              oka,
              [&]() -> AlVal {
                return al_and(
                  okb1,
                  [&]() -> AlVal {
                    return al_and(
                      okb2,
                      [&]() -> AlVal {
                        return al_and(
                          okcb2,
                          [&]() -> AlVal {
                            return al_and(
                              okgb1,
                              [&]() -> AlVal {
                                return al_and(
                                  oktb1,
                                  [&]() -> AlVal {
                                    return al_and(a_txt, [&]() -> AlVal { return al_and(b1_txt, [&]() -> AlVal { return b2_txt; }); });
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
            return std::vector<AlVal>{
              ok,
              al_cat(xar_st_m_okstrs(
                "a-rs"(oka, ea),
                "b1-rs"(okb1, eb1),
                "b2-rs"(okb2, eb2),
                "b2-cpp"(okcb2, ecb2),
                "b1-go"(okgb1, egb1),
                "b1-ts"(oktb1, etb1)
              ), xar_st_m_flags("a-txt"(a_txt), "b1-txt"(b1_txt), "b2-txt"(b2_txt))),
            };
          }()
        )
      )
    );
  }
}

/// Validate W10-Render gap (c) across C++20, Go, TS, Py, JS, and Erlang including live 1120 runs.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_w10_c_check(auto td) {
  const auto sc1 = xar_st_w10_c1_src();
  const auto sc2 = xar_st_w10_c2_src();
  const auto sc3 = xar_st_w10_c3_src();
  const auto pc1 = xar_parse_lisp(sc1);
  const auto pc2 = xar_parse_lisp(sc2);
  const auto pc3 = xar_parse_lisp(sc3);
  if (al_is_null(al_head(pc1)) || al_is_null(al_head(pc2)) || al_is_null(al_head(pc3))) {
    return std::vector<AlVal>{nullptr, "parse error in w10 c fixtures"};
  } else {
    return xar_st_m_render_src(
      sc1,
      al_tail(pc1),
      c1_cpp("cpp")(c1_go(al_sym(":go"))),
      xar_st_m_render_src(
        sc2,
        al_tail(pc2),
        c2_cpp("cpp")(c2_go(al_sym(":go")), c2_ts("ts"), c2_py("py"), c2_js("js"), c2_erl("erl")),
        xar_st_m_render_src(
          sc3,
          al_tail(pc3),
          c3_erl("erl")(c3_go(al_sym(":go"))),
          [&]() -> AlVal {
            const auto fg1 = xar_path_join(td, "w10_c1.go");
            const auto fg2 = xar_path_join(td, "w10_c2.go");
            const auto fg3 = xar_path_join(td, "w10_c3.go");
            const auto ft2 = xar_path_join(td, "w10_c2.ts");
            const auto fe2 = xar_path_join(td, "alien_mod.erl");
            (void)(al_write_file(fg1, c1_go));
            (void)(al_write_file(fg2, c2_go));
            (void)(al_write_file(fg3, c3_go));
            (void)(al_write_file(ft2, c2_ts));
            (void)(al_write_file(fe2, c2_erl));
            const auto [okc1, ec1] = xar_st_cpp_check_one(td, "w10_c1_cpp", c1_cpp);
            const auto [okc2, ec2] = xar_st_cpp_check_one(td, "w10_c2_cpp", c2_cpp);
            const auto [okg1, eg1] = xar_validate_go(fg1);
            const auto [okg2, eg2] = xar_validate_go(fg2);
            const auto [okg3, eg3] = xar_validate_go(fg3);
            const auto [okt2, et2] = xar_validate_ts(ft2);
            const auto [oke2, ee2] = xar_validate_erl(fe2, td);
            (void)(xar_safe_unlink(fe2));
            (void)(xar_safe_unlink(xar_path_join(td, "alien_mod.beam")));
            (void)(al_write_file(fe2, c3_erl));
            const auto [oke3, ee3] = xar_validate_erl(fe2, td);
            (void)(xar_safe_unlink(fg1));
            (void)(xar_safe_unlink(fg2));
            (void)(xar_safe_unlink(fg3));
            (void)(xar_safe_unlink(ft2));
            (void)(xar_safe_unlink(fe2));
            (void)(xar_safe_unlink(xar_path_join(td, "alien_mod.beam")));
            const auto nodeb = xar_which_cached("node", td);
            const auto js_run = xar_exec_expect_ok(
              "node",
              nodeb,
              al_list(nodeb, "-"),
              al_cat(c2_js, "\nconsole.log(String(main()));\n"),
              "1120",
              "w10-c2 node",
              al_cat(td, "/x")
            );
            const auto py_run = xar_st_run_py(td, "w10-c2 python", c2_py, "print(main())\n", "1120");
            const auto c1_txt = al_and(
              xar_st_m_chk(
                c1_go,
                _has(
                  "func choose(x any, y any) any {",
                  "return pickStrChoose(x.(string), y.(string))",
                  "return pickStrTag(k.(int64), n.(string))"
                ),
                _no("s1.(string)")
              ),
              [&]() -> AlVal {
                return xar_str_contains_p(c1_cpp, "pick_str_zero()");
              }
            );
            const auto c2_txt = al_and(
              xar_has_all(
                c2_ts,
                "x instanceof Float64Array && x.length === 4",
                "x instanceof Float64Array && x.length === 8",
                "Array.isArray(x) && x.length === 4"
              ),
              [&]() -> AlVal {
                return al_and(
                  xar_has_all(
                    c2_go,
                    "len(x.([]float64 /* len=4 */)) == 4",
                    "len(x.([]float64 /* len=8 */)) == 8",
                    "func pairUp(x any, v any) any {"
                  ),
                  [&]() -> AlVal {
                    return al_and(
                      xar_has_all(
                        c2_erl,
                        "element(1, X) =:= al_vec",
                        "length(element(2, X)) =:= 4",
                        "length(element(2, X)) =:= 8",
                        "is_float(hd(element(2, X)))"
                      ),
                      [&]() -> AlVal {
                        return xar_str_contains_p(c2_cpp, "score_f64_vec_8_score");
                      }
                    );
                  }
                );
              }
            );
            const auto c3_txt = al_and(
              xar_str_contains_p(c3_erl, "m__cmp(X, Y)."),
              [&]() -> AlVal {
                return xar_str_contains_p(c3_go, "return m__ordI64Cmp(x, y)");
              }
            );
            const auto ok = al_and(
              okc1,
              [&]() -> AlVal {
                return al_and(
                  okc2,
                  [&]() -> AlVal {
                    return al_and(
                      okg1,
                      [&]() -> AlVal {
                        return al_and(
                          okg2,
                          [&]() -> AlVal {
                            return al_and(
                              okg3,
                              [&]() -> AlVal {
                                return al_and(
                                  okt2,
                                  [&]() -> AlVal {
                                    return al_and(
                                      oke2,
                                      [&]() -> AlVal {
                                        return al_and(
                                          oke3,
                                          [&]() -> AlVal {
                                            return al_and(
                                              py_run,
                                              [&]() -> AlVal {
                                                return al_and(
                                                  js_run,
                                                  [&]() -> AlVal {
                                                    return al_and(c1_txt, [&]() -> AlVal { return al_and(c2_txt, [&]() -> AlVal { return c3_txt; }); });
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
            );
            return std::vector<AlVal>{
              ok,
              al_cat(xar_st_m_okstrs("c1-cpp"(okc1, ec1), "c2-cpp"(okc2, ec2), "g"(okg1, eg1)), "/", xar_okstr(okg2, eg2), "/", xar_okstr(okg3, eg3), " ts=", xar_okstr(okt2, et2), " erl=", xar_okstr(oke2, ee2), "/", xar_okstr(oke3, ee3), xar_st_m_flags("py-run"(py_run), "js-run"(js_run), "txt"(c1_txt)), "/", xar_st_m_tf(c2_txt), "/", xar_st_m_tf(c3_txt)),
            };
          }()
        )
      )
    );
  }
}

/// Self-test case 44: W10-Render gaps (a) Rust multi-type-param same-trait qualification, (b) no
/// invented Rust impls for undeclared traits and `(fn ...)` trait params, and (c) multi-method,
/// effect + trait, sized-vector dispatch, and module-scoped trait fixes across all backends.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_w10_render_gaps(auto td) {
  const auto ab = xar_st_w10_ab_check(td);
  const auto cc = xar_st_w10_c_check(td);
  const auto ok = al_and(al_at_c<0>(ab), [&]() -> AlVal { return al_at_c<0>(cc); });
  return xar_st_report(
    "w10-render-gaps",
    ok,
    al_if(al_truthy(ok), [&]() { return "Rust multi-tp same-trait + undeclared-trait + fn-param + C++20/Go/TS/Py/Erl multi-method/eff/sized-vec/module ok (py/js run=1120)"; }, [&]() { return al_cat(al_at_c<1>(ab), " ", al_at_c<1>(cc)); })
  );
}

/// Execute rendered JavaScript plus a driver tail under `node` (skipping cleanly when absent) and
/// compare trimmed stdout against `want`.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_run_js(auto td, auto label, auto js, auto tail, auto want) {
  const auto nodeb = xar_which_cached("node", td);
  if (al_equal(nodeb, "")) {
    (void)(xar_skip("node", label, al_cat(td, "/x")));
    return true;
  } else {
    const auto r = al_sys_exec(al_list(nodeb, "-"), al_cat(js, "\n", tail, "\n"));
    return ((al_head(r) == int64_t{0}) && al_equal(xar_trim(al_head(al_tail(r))), want));
  }
}

/// Strip TypeScript annotations via Node `stripTypeScriptTypes` and execute under ESM Node,
/// comparing trimmed stdout against `want` (skipping cleanly when unavailable).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_run_ts(auto td, auto label, auto ts, auto tail, auto want) {
  const auto nodeb = xar_which_cached("node", td);
  if (al_equal(nodeb, "")) {
    (void)(xar_skip("node", label, al_cat(td, "/x")));
    return true;
  } else {
    const auto tp = xar_path_join(td, al_cat("run_", label, ".ts"));
    [[maybe_unused]] const auto _w = al_write_file(tp, al_cat(ts, "\n", tail, "\n"));
    const auto js_cmd = al_cat("const fs=require('fs'), m=require('module'), cp=require('child_process');", "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}", "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});", "const r=cp.spawnSync(process.execPath,['--input-type=module'],{input:out,encoding:'utf8'});", "if(r.status!==0){process.stderr.write(r.stderr||'ts exec failed');process.exit(r.status||1);}", "process.stdout.write(r.stdout||'');");
    const auto r = al_sys_exec(al_list(nodeb, "-e", js_cmd, tp), "");
    (void)(xar_safe_unlink(tp));
    if ((al_head(r) == int64_t{0}) && al_equal(al_nth(int64_t{1}, r), "NO_STRIP_TS")) {
      (void)(xar_skip("node(stripTypeScriptTypes)", label, al_cat(td, "/x")));
      return true;
    } else {
      return ((al_head(r) == int64_t{0}) && al_equal(xar_trim(al_head(al_tail(r))), want));
    }
  }
}

/// Compile and execute a rendered C++20 program plus a `main()` driver under `g++ -std=c++20 -Werror`.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_run_cpp_one(auto td, auto stem, auto cpp, auto tail, auto want) {
  const auto cp = xar_path_join(td, al_cat(stem, ".cpp"));
  (void)(al_write_file(cp, al_cat(cpp, "\n", tail, "\n")));
  const auto [ok, _err] = xar_compile_run_cpp("g++", cp, td, al_cat(want, "\n"));
  (void)(xar_safe_unlink(cp));
  return ok;
}

/// Render one multi-impl trait fixture to py/js/ts/erl/cpp and execute all 5 targets, asserting exact
/// Alien parity on every target.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t10_run5(auto td, auto stem, auto src, auto py_tail, auto js_tail, auto ts_tail, auto cpp_tail, auto py_want, auto js_want, auto erl_want, auto cpp_want) {
  const auto pres = xar_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return std::vector<AlVal>{nullptr, al_cat(stem, ":parse-err")};
  } else {
    const auto forms = al_tail(pres);
    return xar_st_m_render_src(
      src,
      forms,
      py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
      [&]() -> AlVal {
        const auto ok_py = xar_st_run_py(td, al_cat(stem, "-py"), py, py_tail, py_want);
        const auto ok_js = xar_st_run_js(td, al_cat(stem, "-js"), js, js_tail, js_want);
        const auto ok_ts = xar_st_run_ts(td, al_cat(stem, "-ts"), ts, ts_tail, js_want);
        const auto ok_erl = xar_st_run_erl(td, al_cat(stem, "-erl"), erl, "alien_mod:main()", erl_want);
        const auto ok_cpp = xar_st_run_cpp_one(td, al_cat(stem, "_cpp"), cpp, cpp_tail, cpp_want);
        const auto ok = al_and(
          ok_py,
          [&]() -> AlVal {
            return al_and(
              ok_js,
              [&]() -> AlVal {
                return al_and(ok_ts, [&]() -> AlVal { return al_and(ok_erl, [&]() -> AlVal { return ok_cpp; }); });
              }
            );
          }
        );
        return std::vector<AlVal>{
          ok,
          al_cat(stem, "=", (al_truthy(ok_py) ? "P" : "p"), (al_truthy(ok_js) ? "J" : "j"), (al_truthy(ok_ts) ? "T" : "t"), (al_truthy(ok_erl) ? "E" : "e"), (al_truthy(ok_cpp) ? "C" : "c")),
        };
      }()
    );
  }
}

/// Self-test case 45: M4 multi-impl trait dispatch parity across Python, JS, TS, Erlang, and C++20
/// covering `sym`+`bool`, multi-`struct` (`Point`+`Box`), multi-ADT (`Color`+`Shape`+`i64`), `bool`+`str`,
/// module-scoped ADT (`geo/Color`+`i64`, M-C), and fail-closed TS dispatch on identical-field structs (M-D).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t10_multi_impl_traits(auto td) {
  const auto s_sb = al_cat("(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank sym) (def rank ((x sym)) -> i64 (len (str x))))\n", "(impl (Rank bool) (def rank ((x bool)) -> i64 (if x 1 0)))\n", "(def main () -> (list i64)\n", "  (let (((f bool) nil))\n", "    (list (rank 'abc) (rank 'z) (rank t) (rank f) (rank (equal 1 2)))))\n");
  const auto s_st = al_cat("(struct Point (px i64) (py i64))\n", "(struct Box (w i64) (h i64))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (- (+ (Point-px x) (Point-py x)) (+ (Point-px y) (Point-py y)))))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (* (Box-w x) (Box-h x)) (* (Box-w y) (Box-h y)))))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (b1 (make-Box 2 3)) (b2 (make-Box 1 1)))\n", "    (list (cmp p1 p2) (cmp p2 p1) (cmp b1 b2) (cmp b2 b2))))\n");
  const auto s_adt = al_cat("(data Color (Red (shade i64)) (Blue (shade i64)))\n", "(data Shape Zero (Circle (r i64)) (Square (s i64)))\n", "(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank Color) (def rank ((x Color)) -> i64 (match x ((Red s) s) ((Blue s) (+ 100 s)))))\n", "(impl (Rank Shape) (def rank ((x Shape)) -> i64 (match x (Zero 0) ((Circle r) (* 3 r)) ((Square s) (* s s)))))\n", "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n", "(def (twice (a Rank)) ((x a)) -> i64 (* 2 (rank x)))\n", "(def main () -> (list i64)\n", "  (list (rank (Red 3)) (rank (Blue 3)) (rank (Zero)) (rank (Circle 4)) (rank (Square 5)) (rank 7) (twice (Red 4)) (twice (Blue 4))))\n");
  const auto s_bs = al_cat("(trait (Show a) (sh ((x a)) -> str))\n", "(impl (Show bool) (def sh ((x bool)) -> str (if x \"TRUE\" \"FALSE\")))\n", "(impl (Show str) (def sh ((x str)) -> str (cat \"S:\" x)))\n", "(def (wrap (a Show)) ((x a)) -> str (sh x))\n", "(def main () -> (list str)\n", "  (let (((f bool) nil))\n", "    (list (sh t) (sh f) (sh (equal 1 2)) (sh \"abc\") (wrap t) (wrap f) (wrap \"hi\"))))\n");
  const auto s_mod = al_cat("(module geo\n", "  (export Color Red Blue)\n", "  (data Color (Red (shade i64)) (Blue (shade i64))))\n", "(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank geo/Color) (def rank ((x geo/Color)) -> i64 (match x ((geo/Red s) s) ((geo/Blue s) (+ 100 s)))))\n", "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n", "(def main () -> (list i64) (list (rank (geo/Red 5)) (rank (geo/Blue -3)) (rank 7)))\n");
  const auto s_dup = al_cat("(struct Point (x i64) (y i64))\n", "(struct Vec2 (x i64) (y i64))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (+ (- (Point-x x) (Point-x y)) (- (Point-y x) (Point-y y)))))\n", "(impl (Ord Vec2) (def cmp ((x Vec2) (y Vec2)) -> i64 (- (* (Vec2-x x) (Vec2-y x)) (* (Vec2-x y) (Vec2-y y)))))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (v1 (make-Vec2 2 3)) (v2 (make-Vec2 1 1)))\n", "    (list (cmp p1 p2) (cmp v1 v2) (cmp 10 3))))\n");
  const auto cpp_vec_i64 = al_cat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }");
  const auto cpp_vec_str = cpp_vec_i64;
  const auto r1 = xar_st_t10_run5(
    td,
    "t10_sb",
    s_sb,
    "print(main())",
    "console.log(main().map(String).join(','));",
    "console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[3, 1, 1, 0, 0]",
    "3,1,1,0,0",
    "[3,1,1,0,0]",
    "3,1,1,0,0"
  );
  const auto r2 = xar_st_t10_run5(
    td,
    "t10_st",
    s_st,
    "make_point = Point\nmake_box = Box\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nbox_w = lambda b: b.w\nbox_h = lambda b: b.h\nprint(main())",
    "const makePoint=(px,py)=>new Point(px,py), makeBox=(w,h)=>new Box(w,h), pointPx=p=>p.px, pointPy=p=>p.py, boxW=b=>b.w, boxH=b=>b.h; console.log(main().map(String).join(','));",
    "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), makeBox=(w:bigint,h:bigint):Box=>({w,h}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py, boxW=(b:Box)=>b.w, boxH=(b:Box)=>b.h; console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[-7, 7, 5, 0]",
    "-7,7,5,0",
    "[-7,7,5,0]",
    "-7,7,5,0"
  );
  const auto r3 = xar_st_t10_run5(
    td,
    "t10_adt",
    s_adt,
    "print(main())",
    "console.log(main().map(String).join(','));",
    "console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[3, 103, 0, 12, 25, 1007, 8, 208]",
    "3,103,0,12,25,1007,8,208",
    "[3,103,0,12,25,1007,8,208]",
    "3,103,0,12,25,1007,8,208"
  );
  const auto r4 = xar_st_t10_run5(
    td,
    "t10_bs",
    s_bs,
    "print(main())",
    "console.log(main().join(','));",
    "console.log(main().join(','));",
    cpp_vec_str,
    "['TRUE', 'FALSE', 'FALSE', 'S:abc', 'TRUE', 'FALSE', 'S:hi']",
    "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi",
    "[\"TRUE\",\"FALSE\",\"FALSE\",\"S:abc\",\"TRUE\",\"FALSE\",\"S:hi\"]",
    "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi"
  );
  const auto r5 = xar_st_t10_run5(
    td,
    "t10_mod",
    s_mod,
    "print(main())",
    "console.log(main().map(String).join(','));",
    "console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[5, 97, 1007]",
    "5,97,1007",
    "[5,97,1007]",
    "5,97,1007"
  );
  const auto p_dup = xar_parse_lisp(s_dup);
  const auto r6 = [&]() -> AlVal {
    if (al_is_null(al_head(p_dup))) {
      return std::vector<AlVal>{nullptr, "t10_dup:parse-err"};
    } else {
      const auto fs = al_tail(p_dup);
      return xar_st_m_render_src(
        s_dup,
        fs,
        py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
        [&]() -> AlVal {
          const auto ok_py = xar_st_run_py(
            td,
            "t10_dup-py",
            py,
            "make_point = Point\nmake_vec2 = Vec2\npoint_x = lambda p: p.x\npoint_y = lambda p: p.y\nvec2_x = lambda v: v.x\nvec2_y = lambda v: v.y\nprint(main())",
            "[-7, 5, 7]"
          );
          const auto ok_js = xar_st_run_js(
            td,
            "t10_dup-js",
            js,
            "const makePoint=(x,y)=>new Point(x,y), makeVec2=(x,y)=>new Vec2(x,y), pointX=p=>p.x, pointY=p=>p.y, vec2X=v=>v.x, vec2Y=v=>v.y; console.log(main().map(String).join(','));",
            "-7,5,7"
          );
          const auto ok_ts_txt = xar_st_m_chk(
            ts,
            _has("ambiguous TypeScript struct dispatch for cmp: Point, Vec2"),
            _no("export const cmp =")
          );
          const auto ok_ts_run = xar_st_run_ts(
            td,
            "t10_dup-ts",
            ts,
            al_cat("const makePoint=(x:bigint,y:bigint):Point=>({x,y}), makeVec2=(x:bigint,y:bigint):Vec2=>({x,y}), pointX=(p:Point)=>p.x, pointY=(p:Point)=>p.y, vec2X=(v:Vec2)=>v.x, vec2Y=(v:Vec2)=>v.y;\n", "let e1='', e2='';\n", "try { cmp(makePoint(1n,2n), makePoint(5n,5n)); } catch (e: any) { e1 = e.message; }\n", "try { cmp(makeVec2(2n,3n), makeVec2(1n,1n)); } catch (e: any) { e2 = e.message; }\n", "console.log(String(cmp(10n,3n)) + '|' + String(e1.includes('ambiguous')) + '|' + String(e2.includes('ambiguous')));\n"),
            "7|true|true"
          );
          const auto ok_erl = xar_st_run_erl(td, "t10_dup-erl", erl, "alien_mod:main()", "[-7,5,7]");
          const auto ok_cpp = xar_st_run_cpp_one(td, "t10_dup_cpp", cpp, cpp_vec_i64, "-7,5,7");
          const auto ok6 = al_and(
            ok_py,
            [&]() -> AlVal {
              return al_and(
                ok_js,
                [&]() -> AlVal {
                  return al_and(
                    ok_ts_txt,
                    [&]() -> AlVal {
                      return al_and(
                        ok_ts_run,
                        [&]() -> AlVal {
                          return al_and(ok_erl, [&]() -> AlVal { return ok_cpp; });
                        }
                      );
                    }
                  );
                }
              );
            }
          );
          return std::vector<AlVal>{
            ok6,
            al_cat("t10_dup=", (al_truthy(ok_py) ? "P" : "p"), (al_truthy(ok_js) ? "J" : "j"), ((al_truthy(ok_ts_txt) && al_truthy(ok_ts_run)) ? "T" : "t"), (al_truthy(ok_erl) ? "E" : "e"), (al_truthy(ok_cpp) ? "C" : "c")),
          };
        }()
      );
    }
  }();
  const auto ok = al_and(
    al_at_c<0>(r1),
    [&]() -> AlVal {
      return al_and(
        al_at_c<0>(r2),
        [&]() -> AlVal {
          return al_and(
            al_at_c<0>(r3),
            [&]() -> AlVal {
              return al_and(
                al_at_c<0>(r4),
                [&]() -> AlVal {
                  return al_and(al_at_c<0>(r5), [&]() -> AlVal { return al_at_c<0>(r6); });
                }
              );
            }
          );
        }
      );
    }
  );
  const auto ok_t10 = xar_st_report(
    "t10-multi-impl-traits",
    ok,
    al_if(al_truthy(ok), [&]() { return "sym+bool, struct+struct, multi-ADT+i64, bool+str, module-ADT, and TS identical-field fail-closed dispatch verified across Py/JS/TS/Erl/C++20"; }, [&]() { return al_cat(al_at_c<1>(r1), " ", al_at_c<1>(r2), " ", al_at_c<1>(r3), " ", al_at_c<1>(r4), " ", al_at_c<1>(r5), " ", al_at_c<1>(r6)); })
  );
  const auto ok_mod = xar_st_t9c_mod_traits(td);
  return al_and(ok_t10, [&]() -> AlVal { return ok_mod; });
}

/// Validate and execute a rendered Go program with `go build` (printing `goCheck(7, 2)`), reporting `[SKIP]` if `go` is absent.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_run_go_ex(auto td, std::string tag, std::string src, std::string tail, std::string want) {
  const auto gob = xar_which_cached("go", al_cat(td, "/x"));
  if (al_equal(gob, "")) {
    (void)(xar_skip("go", al_cat(tag, " go build"), al_cat(td, "/x")));
    return true;
  } else {
    const auto pkg_line = "package alien\n";
    const auto pos = al_string_find(src, pkg_line, int64_t{0});
    const auto main_hdr = "package main\nimport \"fmt\"\nfunc main() { fmt.Println(goCheck(7, 2)) }\n";
    const auto full0 = al_if((pos >= int64_t{0}), [&]() { return al_cat(al_sub(src, int64_t{0}, pos), main_hdr, al_sub(src, al_fx_add(pos, al_len(pkg_line)), al_len(src))); }, [&]() { return src; });
    const auto full = al_if((al_len(tail) > int64_t{0}), [&]() { return al_cat(full0, "\n", tail, "\n"); }, [&]() { return full0; });
    const auto gp = xar_path_join(td, al_cat(tag, "_main.go"));
    const auto bin = xar_path_join(td, al_cat(tag, "_bin"));
    (void)(al_write_file(gp, full));
    const auto bres = al_sys_exec(al_list(gob, "build", "-o", bin, gp), "");
    (void)(xar_safe_unlink(gp));
    if (!(al_head(bres) == int64_t{0})) {
      (void)(xar_safe_unlink(bin));
      return nullptr;
    } else {
      const auto rres = al_sys_exec(al_list(bin), "");
      (void)(xar_safe_unlink(bin));
      return ((al_head(rres) == int64_t{0}) && al_equal(xar_trim(al_head(al_tail(rres))), want));
    }
  }
}

/// Validate and execute a rendered Go program without extra helper shims.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_run_go(auto td, std::string tag, std::string src, std::string want) {
  return xar_st_run_go_ex(td, tag, src, "", want);
}

/// Verify same-named struct impls across modules (`m/Pt` and `n/Pt` implementing `a/Show`) across
/// Python, JS, TS, Erlang, and Go with live execution and zero impl-record label collisions.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t9c_same_struct(auto td) {
  const auto s_same_st = al_cat("(module a\n", "  (export Show show)\n", "  (trait (Show a) (show ((x a)) -> i64)))\n", "(module m\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (x i64))\n", "  (def mk ((x i64)) -> Pt (make-pt x))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n", "(module n\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (u i64) (v i64))\n", "  (def mk ((y i64)) -> Pt (make-pt y y))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n", "(import a)\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def main () -> (list i64) (list (show (mm/mk 3)) (show (nn/mk 4))))\n");
  const auto s_go_st = al_cat("(module a\n", "  (export Show show)\n", "  (trait (Show a) (show ((x a)) -> i64)))\n", "(module m\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (x i64))\n", "  (def mk ((x i64)) -> Pt (make-pt x))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n", "(module n\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (u i64) (v i64))\n", "  (def mk ((y i64)) -> Pt (make-pt y y))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n", "(import a)\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def go-check ((a i64) (b i64)) -> i64 (+ (* 1000 (show (mm/mk a))) (show (nn/mk b))))\n");
  const auto p_st = xar_parse_lisp(s_same_st);
  const auto p_go = xar_parse_lisp(s_go_st);
  if (al_is_null(al_head(p_st)) || al_is_null(al_head(p_go))) {
    return std::vector<AlVal>{nullptr, "same_struct=parse-err"};
  } else {
    return xar_st_m_render_src(
      s_same_st,
      al_tail(p_st),
      py("py")(js("js"), ts("ts"), erl("erl")),
      [&]() -> AlVal {
        const auto [go_src, _a, _b, _c, _d] = xar_render_go_program_src(s_go_st, al_tail(p_go), nullptr);
        const auto fg = xar_path_join(td, "t9c_same_struct.go");
        (void)(al_write_file(fg, go_src));
        const auto [ok_gf, _e_gf] = xar_validate_go(fg);
        (void)(xar_safe_unlink(fg));
        const auto ok_py_txt = xar_has_all(py, "class A__Show_m_pt:", "class A__Show_n_pt:");
        const auto ok_py_run = xar_st_run_py(
          td,
          "t9c_st_py",
          py,
          "m__make_pt = M__Pt\nn__make_pt = N__Pt\nm__pt_x = lambda p: p.x\nn__pt_u = lambda p: p.u\nn__pt_v = lambda p: p.v\nprint(main())",
          "[1003, 108]"
        );
        const auto ok_js_txt = xar_has_all(js, "const A__Show_m_pt =", "const A__Show_n_pt =");
        const auto ok_js_run = xar_st_run_js(
          td,
          "t9c_st_js",
          js,
          "const m__makePt=x=>new M__Pt(x), n__makePt=(u,v)=>new N__Pt(u,v), m__ptX=p=>p.x, n__ptU=p=>p.u, n__ptV=p=>p.v; console.log(main().map(String).join(','));",
          "1003,108"
        );
        const auto ok_ts_run = xar_st_run_ts(
          td,
          "t9c_st_ts",
          ts,
          "const makePt=(a:bigint,b?:bigint):any=>b===undefined?{x:a}:{u:a,v:b}, ptX=(p:any)=>p.x, ptU=(p:any)=>p.u, ptV=(p:any)=>p.v; console.log(main().map(String).join(','));",
          "1003,108"
        );
        const auto ok_erl_run = xar_st_run_erl(td, "t9c_st_erl", erl, "alien_mod:main()", "[1003,108]");
        const auto ok_go_txt = xar_has_all(go_src, "type A__ShowMPt struct{}", "type A__ShowNPt struct{}");
        const auto ok_go_run = xar_st_run_go_ex(
          td,
          "t9c_st_go",
          go_src,
          "func m__ptX(p M__Pt) int64 { return p.X }\nfunc n__ptU(p N__Pt) int64 { return p.U }\nfunc n__ptV(p N__Pt) int64 { return p.V }",
          "1007104"
        );
        const auto ok = al_and(
          ok_py_txt,
          [&]() -> AlVal {
            return al_and(
              ok_py_run,
              [&]() -> AlVal {
                return al_and(
                  ok_js_txt,
                  [&]() -> AlVal {
                    return al_and(
                      ok_js_run,
                      [&]() -> AlVal {
                        return al_and(
                          ok_ts_run,
                          [&]() -> AlVal {
                            return al_and(
                              ok_erl_run,
                              [&]() -> AlVal {
                                return al_and(
                                  ok_gf,
                                  [&]() -> AlVal {
                                    return al_and(ok_go_txt, [&]() -> AlVal { return ok_go_run; });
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
        return std::vector<AlVal>{
          ok,
          al_cat("same_struct=", ((al_truthy(ok_py_txt) && al_truthy(ok_py_run)) ? "P" : "p"), ((al_truthy(ok_js_txt) && al_truthy(ok_js_run)) ? "J" : "j"), (al_truthy(ok_ts_run) ? "T" : "t"), (al_truthy(ok_erl_run) ? "E" : "e"), ((al_truthy(ok_gf) && al_truthy(ok_go_txt) && al_truthy(ok_go_run)) ? "G" : "g")),
        };
      }()
    );
  }
}

/// Self-test case 46: module-scoped traits, same-name traits across modules, cross-module caller impls
/// through constrained generics (C++20 prototype hoisting), and same-named struct impls across modules
/// across all 7 targets (Python, JS, TS, Rust, Go, C++20, and Erlang) with live execution checks.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t9c_mod_traits(auto td) {
  const auto s_exp = al_cat("(module m\n", "  (export Ord)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n", "(import m)\n", "(def main () -> (list i64) (list (cmp 7 2) (m/cmp 2 7) (cmp \"abc\" \"z\")))\n");
  const auto s_same = al_cat("(module m\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n", "(module n\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def main () -> (list i64) (list (mm/cmp 7 2) (nn/cmp 7 2)))\n");
  const auto s_cross = al_cat("(module m\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n", "(import m :only (Ord cmp))\n", "(struct Box (w i64))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n", "(def main () -> (list i64) (list (cmp 9 4) (m/cmp 1 3) (cmp (make-box 7) (make-box 2))))\n");
  const auto s_caller_gen = al_cat("(module m\n", "  (export Ord twice)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (def (twice (a Ord)) ((x a) (y a)) -> i64 (+ (cmp x y) (cmp x y))))\n", "(import m)\n", "(struct Box (w i64))\n", "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n", "(def main () -> (list i64) (list (twice 5 2) (twice \"abcd\" \"z\") (twice (make-box 7) (make-box 2))))\n");
  const auto s_go = al_cat("(module m\n", "  (export Ord)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n", "(module n\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n", "(import m)\n", "(import n :as nn)\n", "(def go-check ((a i64) (b i64)) -> i64 (+ (* 100 (cmp a b)) (+ (* 10 (m/cmp b a)) (+ (cmp \"abc\" \"z\") (nn/cmp a b)))))\n");
  const auto cpp_vec_i64 = al_cat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }");
  const auto r1 = xar_st_t10_run5(
    td,
    "t9c_mod_exp",
    s_exp,
    "print(main())",
    "console.log(main().map(String).join(','));",
    "console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[5, -5, 2]",
    "5,-5,2",
    "[5,-5,2]",
    "5,-5,2"
  );
  const auto r2 = xar_st_t10_run5(
    td,
    "t9c_mod_same",
    s_same,
    "print(main())",
    "console.log(main().map(String).join(','));",
    "console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[5, 9]",
    "5,9",
    "[5,9]",
    "5,9"
  );
  const auto r3 = xar_st_t10_run5(
    td,
    "t9c_mod_cross",
    s_cross,
    "make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
    "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
    "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[5, -2, 5]",
    "5,-2,5",
    "[5,-2,5]",
    "5,-2,5"
  );
  const auto r4 = xar_st_t10_run5(
    td,
    "t9c_mod_caller_gen",
    s_caller_gen,
    "make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
    "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
    "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
    cpp_vec_i64,
    "[6, 6, 10]",
    "6,6,10",
    "[6,6,10]",
    "6,6,10"
  );
  const auto r5 = xar_st_t9c_same_struct(td);
  const auto p_same = xar_parse_lisp(s_same);
  const auto p_cross = xar_parse_lisp(s_cross);
  const auto p_go = xar_parse_lisp(s_go);
  if (al_is_null(al_head(p_same)) || al_is_null(al_head(p_cross)) || al_is_null(al_head(p_go))) {
    return xar_st_report("t9c-mod-traits", nullptr, "parse error in t9c-mod-traits fixtures");
  } else {
    const auto [rs_same, _a1, _b1, _c1, _d1] = xar_render_program_src(s_same, al_tail(p_same), "rust", nullptr);
    const auto [rs_cross, _a2, _b2, _c2, _d2] = xar_render_program_src(s_cross, al_tail(p_cross), "rust", nullptr);
    const auto [go_src, _a3, _b3, _c3, _d3] = xar_render_go_program_src(s_go, al_tail(p_go), nullptr);
    const auto fr = xar_path_join(td, "t9c_mod_same.rs");
    const auto fg = xar_path_join(td, "t9c_mod_traits.go");
    (void)(al_write_file(fr, rs_same));
    (void)(al_write_file(fg, go_src));
    const auto [ok_rs, e_rs] = xar_validate_rust(fr, td);
    const auto [ok_gf, e_gf] = xar_validate_go(fg);
    (void)(xar_safe_unlink(fr));
    (void)(xar_safe_unlink(fg));
    const auto ok_go_run = xar_st_run_go(td, "t9c_mod_go", go_src, "461");
    const auto ok_rs_txt = xar_has_all(rs_cross, "use crate::m::{Ord, cmp};", "impl crate::m::Ord for Box {");
    const auto ok_go_txt = xar_has_all(
      go_src,
      "type M__Ord[A any] interface {",
      "type N__Ord[A any] interface {",
      "type M__OrdI64 struct{}",
      "type N__OrdI64 struct{}",
      "func m__cmp(",
      "func n__cmp("
    );
    const auto ok = al_and(
      al_at_c<0>(r1),
      [&]() -> AlVal {
        return al_and(
          al_at_c<0>(r2),
          [&]() -> AlVal {
            return al_and(
              al_at_c<0>(r3),
              [&]() -> AlVal {
                return al_and(
                  al_at_c<0>(r4),
                  [&]() -> AlVal {
                    return al_and(
                      al_at_c<0>(r5),
                      [&]() -> AlVal {
                        return al_and(
                          ok_rs,
                          [&]() -> AlVal {
                            return al_and(
                              ok_gf,
                              [&]() -> AlVal {
                                return al_and(
                                  ok_go_run,
                                  [&]() -> AlVal {
                                    return al_and(ok_rs_txt, [&]() -> AlVal { return ok_go_txt; });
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
    return xar_st_report(
      "t9c-mod-traits",
      ok,
      al_if(al_truthy(ok), [&]() { return "module-scoped traits (export, same-name m/n, cross-module impl, caller-side generic C++20, same-named struct impls) verified live across Py/JS/TS/Erl/C++20 + rustc + gofmt + go build"; }, [&]() { return al_cat(al_at_c<1>(r1), " ", al_at_c<1>(r2), " ", al_at_c<1>(r3), " ", al_at_c<1>(r4), " ", al_at_c<1>(r5), " rs=", xar_okstr(ok_rs, e_rs), " gofmt=", xar_okstr(ok_gf, e_gf), " go-run=", (al_truthy(ok_go_run) ? "t" : "nil"), " rs-txt=", (al_truthy(ok_rs_txt) ? "t" : "nil"), " go-txt=", (al_truthy(ok_go_txt) ? "t" : "nil")); })
    );
  }
}

/// Executable Wave-T11 fixture: `int`/`number`/`num` signatures, single, multiple and 3-deep
/// supertraits, defaults inherited and overridden (one written with `defun`, one returning the type
/// variable from no argument), and parameterized impls over `(list a)`, nested lists and `(pair a b)`.
[[nodiscard]] AlVal xar_st_t11_run_src() {
  return al_cat("(struct Point (px i64) (py i64))\n", "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Show a) (shw ((x a)) -> str))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(trait (Pretty a) :super ((Eq a) (Show a))\n", "  (def pretty ((x a)) -> str (cat \"<\" (shw x) \">\"))\n", "  (defun twice ((x a)) -> str (cat (shw x) (shw x))))\n", "(trait (Top a) :super (Pretty a)\n", "  (def top ((x a)) -> str (cat (pretty x) (twice x))))\n", "(trait (Zero a)\n", "  (zero () -> a)\n", "  (def dup-zero () -> a (zero)))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Eq Point) (def eqv ((x Point) (y Point)) -> bool (and (= (Point-px x) (Point-px y)) (= (Point-py x) (Point-py y)))))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (and (= (len x) (len y)) (eqv (list-head-or x 0) (list-head-or y 0)))))\n", "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n", "(impl (Show i64) (def shw ((x i64)) -> str (str x)))\n", "(impl (Show Point) (def shw ((x Point)) -> str (cat \"P\" (str (Point-px x)))))\n", "(impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> str (cat \"L\" (str (len x)))))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(impl (Ord Point)\n", "  (def lt ((x Point) (y Point)) -> bool (< (Point-px x) (Point-px y)))\n", "  (def le ((x Point) (y Point)) -> bool (<= (Point-py x) (Point-py y))))\n", "(impl (Pretty i64))\n", "(impl (Pretty Point) (def pretty ((x Point)) -> str (cat \"[\" (shw x) \"]\")))\n", "(impl (Top i64))\n", "(trait (Tag a) (tag ((x a)) -> str))\n", "(impl (Tag num) (def tag ((x num)) -> str \"num\"))\n", "(impl (Tag f64) (def tag ((x f64)) -> str \"f64\"))\n", "(impl (Tag int) (def tag ((x int)) -> str \"int\"))\n", "(impl (Zero i64) (def zero () -> i64 0))\n", "(def (le3 (a Ord)) ((x a) (y a) (z a)) -> bool (and (le x y) (le y z)))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def keep ((k number)) -> number k)\n", "(def add-num ((a num) (b num)) -> num (+ a b))\n", "(def sq ((n int)) -> int (* n n))\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 5 1)) (p2 (make-Point 1 2)) (p3 (make-Point 1 9)) (p4 (make-Point 5 2))\n", "         ((l12 (list i64)) (list 1 2)) ((l15 (list i64)) (list 1 5)) ((l22 (list i64)) (list 2 2))\n", "         ((n1 (list (list i64))) (list (list 1 2) (list 3))) ((n2 (list (list i64))) (list (list 9 9) (list 4))))\n", "    (list (b2i (le 1 2)) (b2i (le 2 1)) (b2i (le 2 2)) (b2i (le p1 p2)) (b2i (le p3 p4))\n", "          (b2i (le3 1 2 3)) (b2i (eqv l12 l15)) (b2i (eqv l12 l22)) (bump 41) (keep 7) (b2i (eqv n1 n2)) (dup-zero) (add-num 30 12))))\n", "(def strs () -> (list str)\n", "  (let (((l3 (list i64)) (list 1 2 3)))\n", "    (list (pretty 7) (pretty (make-Point 3 4)) (twice 7) (twice (make-Point 3 4)) (shw l3) (top 5) (tag 42) (tag 3.5) (str (sq 3037000500)))))\n");
}

/// Typed Wave-T11 fixture whose Rust, Go and C++20 views are complete programs: every rendered
/// signature (defaults, parameterized impls, `int`, `num`, `number`) is called, and `big` / `bad`
/// must fail loudly (int overflow, int mixed with f64) instead of answering wrongly.
[[nodiscard]] AlVal xar_st_t11_typed_src() {
  return al_cat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Show a) (shw ((x a)) -> i64))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(trait (Pretty a) :super ((Eq a) (Show a))\n", "  (def pretty ((x a)) -> i64 (+ 1 (shw x)))\n", "  (defun twice ((x a)) -> i64 (* 2 (shw x))))\n", "(trait (Top a) :super (Pretty a)\n", "  (def top ((x a)) -> i64 (+ (shw x) (pretty x))))\n", "(trait (Zero a)\n", "  (zero () -> a)\n", "  (def unit () -> a)\n", "  (def dup-zero () -> a (zero)))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Show i64) (def shw ((x i64)) -> i64 x))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(impl (Pretty i64) (def twice ((x i64)) -> i64 (* 3 x)))\n", "(impl (Top i64))\n", "(impl (Zero i64) (def zero () -> i64 0) (def unit () -> i64 1))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (= (len x) (len y))))\n", "(impl ((a Ord)) (Ord (list a)) (def lt ((x (list a)) (y (list a))) -> bool (< (len x) (len y))))\n", "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n", "(def (ge (a Ord)) ((x a) (y a)) -> bool (le y x))\n", "(def sq ((n int)) -> int (* n n))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def add-num ((a num) (b number)) -> num (+ a b))\n", "(def keep ((k number)) -> number k)\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def drive ((l1 (list i64)) (l2 (list i64)) (l3 (list i64)) (l4 (list i64))) -> i64\n", "  (+ (b2i (le 1 2)) (* 10 (b2i (le 2 1))) (* 100 (b2i (eqv l1 l2))) (* 1000 (b2i (le l3 l4)))\n", "     (pretty 7) (twice 7) (top 7) (b2i (ge 2 1)) (dup-zero) (unit)))\n", "(def dint () -> int (bump (sq 1000)))\n", "(def dnum () -> num (add-num (keep 30) 12))\n", "(def big () -> int (sq (sq (sq 3037000500))))\n", "(def bad () -> num (add-num 1 2.5))\n");
}

/// Module-scoped Wave-T11 fixture: a top-level defaulting trait implemented inside one module, and a
/// defaulting trait declared, implemented and called inside another.
[[nodiscard]] AlVal xar_st_t11_mod_src() {
  return al_cat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(module m1\n", "  (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "  (impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "  (def run1 () -> bool (le 1 2)))\n", "(module m2\n", "  (trait (Area a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl-area ((x a)) -> i64 (* 2 (area x))))\n", "  (impl (Area i64) (def area ((x i64)) -> i64 (* x x)))\n", "  (def run2 () -> i64 (dbl-area 3)))\n", "(def main () -> i64 (if (m1/run1) (m2/run2) 0))\n");
}

/// Name-collision Wave-T11 fixture: user declarations already named like every synthesized name
/// (`AlienInt`, `AlienNum`, `AlInt`, `OrdDefaults`, `Ord_i64`, `ord-default-le`).
[[nodiscard]] AlVal xar_st_t11_col_src() {
  return al_cat("(struct AlienInt (v i64))\n", "(struct AlienNum (v i64))\n", "(struct AlInt (v i64))\n", "(struct OrdDefaults (v i64))\n", "(struct Ord_i64 (v i64))\n", "(def ord-default-le ((x i64) (y i64)) -> bool (= x y))\n", "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(trait (Tag a) (def tag ((x a)) -> str (str \"AlienSelfTy fn foo<T>(x)\")))\n", "(impl (Tag i64))\n", "(impl ((a Tag)) (Tag (list a)) (def tag ((x (list a))) -> str (str \"fn bar<U>(y)\")))\n", "(trait (Fmt a) (fmt ((x a)) -> i64))\n", "(impl (Fmt int) (def fmt ((x int)) -> i64 1))\n", "(impl (Fmt i64) (def fmt ((x i64)) -> i64 2))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def fmt1 () -> i64 (fmt (bump 0)))\n", "(def keep ((k num)) -> num k)\n", "(def main () -> i64 (if (le 1 2) (if (ord-default-le 5 5) 2 1) 0))\n");
}

/// Rust driver for the typed fixture: a `main` printing every result and catching the two expected
/// panics (the view defines `al_truthy` itself).
[[nodiscard]] AlVal xar_st_t11_rs_tail() {
  return al_cat("fn main() {\n", "    println!(\"{}|{}|{}\", drive(vec![1, 2], vec![3, 4], vec![1, 2], vec![5, 6, 7]), dint(), dnum());\n", "    std::panic::set_hook(Box::new(|_| {}));\n", "    println!(\"{}|{}\", if std::panic::catch_unwind(|| big()).is_err() { \"overflow\" } else { \"wrapped\" },\n", "             if std::panic::catch_unwind(|| bad()).is_err() { \"mixed\" } else { \"silent\" });\n", "}\n");
}

/// C++20 driver for the typed fixture, catching the two expected exceptions.
[[nodiscard]] AlVal xar_st_t11_cpp_tail() {
  return al_cat("#include <iostream>\n", "int main() {\n", "  std::cout << drive({1, 2}, {3, 4}, {1, 2}, {5, 6, 7}) << \"|\" << dint() << \"|\" << dnum().iv << \"\\n\";\n", "  const char* a = \"wrapped\"; const char* b = \"silent\";\n", "  try { (void)big(); } catch (const std::overflow_error&) { a = \"overflow\"; }\n", "  try { (void)bad(); } catch (const std::domain_error&) { b = \"mixed\"; }\n", "  std::cout << a << \"|\" << b << \"\\n\";\n", "  return 0;\n", "}\n");
}

/// Compile a rendered Rust program plus `tail` into a binary with `rustc` and compare its stdout with
/// `want` (reporting `[SKIP]` when `rustc` is absent).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_run_rust(auto td, auto stem, auto rs, auto tail, auto want) {
  const auto rc = xar_which_cached("rustc", td);
  if (al_equal(rc, "")) {
    (void)(xar_skip("rustc", al_cat(stem, " rust run"), al_cat(td, "/x")));
    return true;
  } else {
    const auto src = xar_path_join(td, al_cat(stem, ".rs"));
    const auto exe = xar_path_join(td, al_cat(stem, "_bin"));
    [[maybe_unused]] const auto _w = al_write_file(src, al_cat(rs, "\n", tail));
    const auto cr = al_sys_exec(al_list(rc, "--edition=2021", "-o", exe, src), "");
    (void)(xar_safe_unlink(src));
    if (!(al_head(cr) == int64_t{0})) {
      (void)(al_print(al_cat("  ", stem, " rustc: ", xar_trim(al_nth(int64_t{2}, cr)))));
      return nullptr;
    } else {
      const auto rr = al_sys_exec(al_list(exe), "");
      (void)(xar_safe_unlink(exe));
      return ((al_head(rr) == int64_t{0}) && al_equal(xar_trim(al_head(al_tail(rr))), want));
    }
  }
}

/// Type-check a rendered Go file as a real module with `go build` and `go vet` (offline, local
/// toolchain), reporting `[SKIP]` when `go` is absent.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_go_build(auto td, auto stem, auto go_src) {
  const auto gob = xar_which_cached("go", td);
  if (al_equal(gob, "")) {
    (void)(xar_skip("go", al_cat(stem, " go build"), al_cat(td, "/x")));
    return true;
  } else {
    const auto dir = xar_path_join(td, al_cat(stem, "_go"));
    [[maybe_unused]] const auto _m = al_sys_mkdir(dir);
    [[maybe_unused]] const auto _a = al_write_file(xar_path_join(dir, "go.mod"), al_cat("module ", stem, "\n\ngo 1.21\n"));
    [[maybe_unused]] const auto _b = al_write_file(xar_path_join(dir, "view.go"), go_src);
    const auto sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" build ./... && \"$1\" vet ./...";
    const auto r = al_sys_exec(al_list("/bin/sh", "-c", sh, "_", gob, dir), "");
    (void)(al_sys_exec(al_list("/bin/rm", "-rf", "--", dir), ""));
    if (al_head(r) == int64_t{0}) {
      return true;
    } else {
      (void)(al_print(al_cat("  ", stem, " go build/vet: ", xar_trim(al_cat(al_nth(int64_t{1}, r), al_nth(int64_t{2}, r))))));
      return nullptr;
    }
  }
}

/// Assert the Python view: `Protocol` supertrait bases, concrete default methods, inherited-default
/// stubs, a monomorphized return-only default, PEP 695 constrained impl classes, checked `num` math.
[[nodiscard]] AlVal xar_st_t11_py_ok(auto py) {
  return xar_st_m_chk(
    py,
    _has(
      "class Ord[A](Eq[A], Protocol):",
      "    def le(self, x: A, y: A) -> bool:\n        return ord_default_le(x, y)",
      "class Pretty[A](Eq[A], Show[A], Protocol):",
      "class Top[A](Pretty[A], Protocol):",
      "    def twice(self, x: A) -> str:\n        return pretty_default_twice(x)",
      "def ord_i64_le(x: int, y: int) -> bool:\n    return ord_default_le(x, y)",
      "def zero_i64_dup_zero() -> int:\n    return zero()",
      "def ord_default_le[A: Ord](x: A, y: A) -> bool:",
      "class Eq_list_a[A: Eq]:",
      "class Eq_pair_a_b[A: Eq, B: Eq]:",
      "def bump(n: int) -> int:",
      "def keep(k: int | float) -> int | float:",
      "    return al_num_add(a, b)",
      "raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")"
    ),
    _no(":super", ":alien")
  );
}

/// Assert the JavaScript view: JSDoc `@see` supertrait links, frozen defaults companions and stubs.
[[nodiscard]] AlVal xar_st_t11_js_ok(auto js) {
  return xar_st_m_chk(
    js,
    _has(
      " * @see Eq supertrait: every Ord impl also implements Eq<A>",
      " * @see Show supertrait: every Pretty impl also implements Show<A>",
      "const OrdDefaults = Object.freeze({ le: ordDefaultLe });",
      "const PrettyDefaults = Object.freeze({ pretty: prettyDefaultPretty, twice: prettyDefaultTwice });",
      "function ordI64Le(x, y) {\n  return ordDefaultLe(x, y);",
      "@template A @type {Eq<readonly A[]>} */",
      "/** @param {(bigint | number)} k @returns {(bigint | number)} */"
    ),
    _no(":super", ":alien")
  );
}

/// Assert the TypeScript view: `extends` interfaces, impl objects that also expose their supertrait
/// methods through lazy getters (plain and in generic factories), defaults companions, exact types.
[[nodiscard]] AlVal xar_st_t11_ts_ok(auto ts) {
  return xar_st_m_chk(
    ts,
    _has(
      "export interface Ord<A = unknown> extends Eq<A> {",
      "export interface Pretty<A = unknown> extends Eq<A>, Show<A> {",
      "export interface Top<A = unknown> extends Pretty<A> {",
      "export const OrdDefaults = { le: ordDefaultLe } as const;",
      "const Ord_i64: Ord<bigint> = { get eqv() { return Eq_i64.eqv; }, lt: ordI64Lt, le: ordI64Le };",
      "const Pretty_i64: Pretty<bigint> = { get eqv() { return Eq_i64.eqv; }, get shw() { return Show_i64.shw; }, ",
      "const Top_i64: Top<bigint> = { get pretty() { return Pretty_i64.pretty; }, ",
      "const Eq_list_a = <A extends Eq>(): Eq<readonly A[]> => ({ eqv: eqListAEqv });",
      "export function bump(n: bigint): bigint {",
      "export function keep(k: (bigint | number)): (bigint | number) {"
    ),
    _no(":super", ":alien")
  );
}

/// Assert the Rust typed view: checked `int` / `num` preamble stating the i128 limit, transitive
/// supertrait calls through `Self::`, a concrete forwarder for a non-dispatching method, and
/// `impl<...>` blocks that never strip a method's own generics or touch string literals.
[[nodiscard]] AlVal xar_st_t11_rs_ok(auto rs) {
  return xar_st_m_chk(
    rs,
    _has(
      "// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and",
      "pub type AlienInt = i128;",
      "pub enum AlienNum {\n    Int(AlienInt),\n    F64(f64),\n}",
      "    a.into().checked_mul(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")",
      "pub trait Ord: Eq {",
      "pub trait Pretty: Eq + Show {",
      "pub trait Top: Pretty {",
      "    fn top(x: Self) -> i64 where Self: Sized + Clone {\n        (Self::shw(x.clone()) + Self::pretty(x.clone()))",
      "impl Pretty for i64 {\n    fn twice(x: i64) -> i64 {",
      "impl<A: Eq + Clone> Eq for Vec<A> {\n    fn eqv(x: Vec<A>, y: Vec<A>) -> bool {",
      "impl<A: Eq + Clone, B: Eq + Clone> Eq for (A, B) {",
      "pub fn dup_zero() -> i64 {\n    <i64 as Zero>::dup_zero()",
      "    fn unit() -> Self;",
      "pub fn sq(n: AlienInt) -> AlienInt {\n    al_int_mul(n, n)",
      "pub fn add_num(a: AlienNum, b: AlienNum) -> AlienNum {\n    al_num_add(a, b)",
      "    add_num(keep(al_num_from(30)), al_num_from(12))"
    ),
    _no("AlienSelfTy", "default_", "bigint(")
  );
}

/// Assert the Go typed view: checked 64-bit `AlInt`, embedded supertrait interfaces, the embeddable
/// defaults struct, impl structs embedding supertrait impls (with type arguments) and defaults,
/// `any` forwarders and unconstrained generics with a requires note.
[[nodiscard]] AlVal xar_st_t11_go_ok(auto go) {
  return xar_st_m_chk(
    go,
    _has(
      "type AlInt = int64",
      "func alIntMul(a, b AlInt) AlInt {",
      "func sq(n AlInt) AlInt {\n\treturn alIntMul(n, n)",
      "func addNum(a any, b any) any {\n\treturn alNumAdd(a, b)",
      "type Ord[A any] interface {\n\tEq[A]\n\tlt(x A, y A) bool\n\tle(x A, y A) bool\n}",
      "type Top[A any] interface {\n\tPretty[A]\n",
      "type OrdDefaults[A any] struct{}",
      "func (OrdDefaults[A]) le(x A, y A) bool {\n\treturn ordDefaultLe(x, y)",
      "type OrdI64 struct {\n\tEqI64\n\tOrdDefaults[int64]\n}",
      "type TopI64 struct {\n\tPrettyI64\n\tTopDefaults[int64]\n}",
      "type OrdListA[A any] struct {\n\tEqListA[A]\n\tOrdDefaults[[]A]\n}",
      "func (ZeroI64) dupZero() int64 {",
      "func ordDefaultLe[A any](x A, y A) bool {",
      "func ge[A any](x A, y A) bool {"
    ),
    _no("math/big", "*big.Int", "func (OrdI64) le(")
  );
}

/// Assert the Erlang view: supertrait and optional-callback notes, stub forwarding, `number()` specs.
[[nodiscard]] AlVal xar_st_t11_erl_ok(auto erl) {
  return xar_st_m_chk(
    erl,
    _has(
      "% Supertraits: Eq (every Ord impl also implements each).",
      "% Supertraits: Eq, Show (every Pretty impl also implements each).",
      "% -optional_callbacks([le/2]).",
      "% Defaults: an impl omitting a method falls back to ord_default_le/2.",
      "ord_i64_le(X, Y) ->\n    ord_default_le(X, Y).",
      "% -spec keep(number()) -> number().",
      "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}})."
    ),
    _no(":super", ":alien")
  );
}

/// Assert the C++20 typed view: the checked `AlInt` preamble, supertrait-conjoined concepts, and
/// parameterized impl overloads declared unconstrained above the concept that must see them.
[[nodiscard]] AlVal xar_st_t11_cpp_ok(auto cpp) {
  return al_and(
    xar_st_m_chk(
      cpp,
      _has(
        "using AlInt = int64_t;",
        "throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");",
        "throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");",
        "[[nodiscard]] AlInt sq(AlInt n) {\n  return al_int_mul(n, n);",
        "concept Ord = Eq<A> && requires(A lt_x, A lt_y, A le_x, A le_y) {",
        "concept Top = Pretty<A> && requires(A top_x) {",
        "template <typename A = AlVal>\n[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);\n",
        "// requires: Eq<A> (checked by Alien; these overloads are declared unconstrained above the concept so it can see them)",
        "[[nodiscard]] bool le(int64_t x, int64_t y) {\n  return ord_default_le(x, y);",
        "[[nodiscard]] int64_t dup_zero() {\n  return zero();",
        "[[nodiscard]] int64_t unit();"
      ),
      _no(":super")
    ),
    [&]() -> AlVal {
      return (al_string_find(cpp, "[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);", int64_t{0}) < al_string_find(cpp, "concept Eq = ", int64_t{0}));
    }
  );
}

/// Assert both compact paths keep `:super`, `defun` defaults and parameterized impl headers verbatim.
[[nodiscard]] AlVal xar_st_t11_cmp_ok(auto cmp_src, auto cmp_ast) {
  return al_and(
    xar_has_all(
      cmp_src,
      "(trait (Ord a) :super (Eq a)",
      "(trait (Pretty a) :super ((Eq a) (Show a))",
      "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))",
      "twice ((x a)) -> str (cat (shw x) (shw x))))",
      "(impl ((a Eq)) (Eq (list a))",
      "(impl ((a Eq) (b Eq)) (Eq (pair a b))",
      "(def keep ((k number)) -> number k)"
    ),
    [&]() -> AlVal {
      return xar_has_all(
        cmp_ast,
        "(trait (ord a) :super (eq a)",
        "(trait (pretty a) :super ((eq a) (show a))",
        "(impl ((a eq)) (eq (list a))",
        "(def bump ((n int)) -> int"
      );
    }
  );
}

/// Render one source to a target, returning only the output text.
// local
[[nodiscard]] AlVal xar_st_t11_r(auto src, std::string lang) {
  const auto pres = xar_parse_lisp(src);
  if (al_is_null(al_head(pres))) {
    return "";
  } else {
    return xar_st_m_rs(src, al_tail(pres), lang, nullptr);
  }
}

/// Run the executable fixture on Python, JavaScript, TypeScript, Erlang and C++20 (C++20's 64-bit
/// view must throw on the exact 2^63-scale square that the other targets print).
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t11_run_check(auto td) {
  const auto src = xar_st_t11_run_src();
  const auto want = "1,0,1,1,0,1,1,0,42,7,0,0,42|<7>,[P3],77,P3P3,L3,<5>55,int,f64,9223372037000250000";
  const auto py = xar_st_t11_r(src, "py");
  const auto js = xar_st_t11_r(src, "js");
  const auto ts = xar_st_t11_r(src, "ts");
  const auto erl = xar_st_t11_r(src, "erl");
  const auto cpp = xar_st_t11_r(src, "cpp");
  const auto ok_py = xar_st_run_py(
    td,
    "t11v2-py",
    py,
    "make_point = Point\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nprint(','.join(map(str, main())) + '|' + ','.join(strs()))",
    want
  );
  const auto ok_js = xar_st_run_js(
    td,
    "t11v2-js",
    js,
    "const makePoint=(px,py)=>new Point(px,py), pointPx=p=>p.px, pointPy=p=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
    want
  );
  const auto ok_ts = xar_st_run_ts(
    td,
    "t11v2-ts",
    ts,
    "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
    want
  );
  const auto ok_erl1 = xar_st_run_erl(
    td,
    "t11v2-erl1",
    erl,
    "alien_mod:main()",
    "[1,0,1,1,0,1,1,0,42,7,0,0,42]"
  );
  const auto ok_erl2 = xar_st_run_erl(
    td,
    "t11v2-erl2",
    erl,
    "alien_mod:strs()",
    "[\"<7>\",\"[P3]\",\"77\",\"P3P3\",\"L3\",\"<5>55\",\"int\",\"f64\",\"9223372037000250000\"]"
  );
  const auto ok_cpp = xar_st_run_cpp_one(
    td,
    "t11v2_run",
    cpp,
    al_cat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"|\"; try { (void)strs(); std::cout << \"wrapped\"; } catch (const std::overflow_error&) { std::cout << \"overflow\"; } std::cout << \"\\n\"; return 0; }"),
    "1,0,1,1,0,1,1,0,42,7,0,0,42|overflow"
  );
  const auto txt = al_and(
    xar_st_t11_py_ok(py),
    [&]() -> AlVal {
      return al_and(
        xar_st_t11_js_ok(js),
        [&]() -> AlVal {
          return al_and(xar_st_t11_ts_ok(ts), [&]() -> AlVal { return xar_st_t11_erl_ok(erl); });
        }
      );
    }
  );
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_ts,
            [&]() -> AlVal {
              return al_and(
                ok_erl1,
                [&]() -> AlVal {
                  return al_and(ok_erl2, [&]() -> AlVal { return al_and(ok_cpp, [&]() -> AlVal { return txt; }); });
                }
              );
            }
          );
        }
      );
    }
  );
  return std::vector<AlVal>{
    ok,
    al_cat("run:", xar_st_m_flags(
      "py"(ok_py),
      "js"(ok_js),
      "ts"(ok_ts),
      "erl"(al_and(ok_erl1, [&]() -> AlVal { return ok_erl2; })),
      "cpp"(ok_cpp),
      "txt"(txt)
    )),
  };
}

/// Compile and run the typed fixture's Rust and C++20 views (every signature called; overflow and
/// mixed arithmetic caught) and `go build` + `go vet` its Go view.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t11_typed_check(auto td) {
  const auto src = xar_st_t11_typed_src();
  const auto want = "1147|1000001|42\noverflow|mixed";
  const auto rs = xar_st_t11_r(src, "rust");
  const auto go = xar_st_t11_r(src, "go");
  const auto cpp = xar_st_t11_r(src, "cpp");
  const auto ok_rs = xar_st_run_rust(td, "t11v2_typed", rs, xar_st_t11_rs_tail(), want);
  const auto ok_go = xar_st_go_build(td, "t11v2typed", go);
  const auto ok_cpp = xar_st_run_cpp_one(td, "t11v2_typed_cpp", cpp, xar_st_t11_cpp_tail(), want);
  const auto txt = al_and(
    xar_st_t11_rs_ok(rs),
    [&]() -> AlVal {
      return al_and(xar_st_t11_go_ok(go), [&]() -> AlVal { return xar_st_t11_cpp_ok(cpp); });
    }
  );
  const auto ok = al_and(
    ok_rs,
    [&]() -> AlVal {
      return al_and(ok_go, [&]() -> AlVal { return al_and(ok_cpp, [&]() -> AlVal { return txt; }); });
    }
  );
  return std::vector<AlVal>{
    ok,
    al_cat(" typed:", xar_st_m_flags(
      "rs"(ok_rs),
      "go"(ok_go),
      "cpp"(ok_cpp),
      "rs-c"(xar_st_t11_rs_ok(rs)),
      "go-c"(xar_st_t11_go_ok(go)),
      "cpp-c"(xar_st_t11_cpp_ok(cpp))
    )),
  };
}

/// Run the module-scoped fixture on Python, JavaScript, Erlang and C++20 (`18`), `go build` its Go
/// view, and check that the TypeScript view homes the shared default beside the module's impls.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t11_mod_check(auto td) {
  const auto src = xar_st_t11_mod_src();
  const auto py = xar_st_t11_r(src, "py");
  const auto js = xar_st_t11_r(src, "js");
  const auto ts = xar_st_t11_r(src, "ts");
  const auto erl = xar_st_t11_r(src, "erl");
  const auto cpp = xar_st_t11_r(src, "cpp");
  const auto go = xar_st_t11_r(src, "go");
  const auto ok_py = xar_st_run_py(td, "t11v2-mod-py", py, "print(main())", "18");
  const auto ok_js = xar_st_run_js(td, "t11v2-mod-js", js, "console.log(String(main()));", "18");
  const auto ok_erl = xar_st_run_erl(td, "t11v2-mod-erl", erl, "alien_mod:main()", "18");
  const auto ok_cpp = xar_st_run_cpp_one(
    td,
    "t11v2_mod_cpp",
    cpp,
    "#include <iostream>\nint main() { std::cout << main_() << \"\\n\"; return 0; }",
    "18"
  );
  const auto ok_go = xar_st_go_build(td, "t11v2mod", go);
  const auto ok_ts = xar_st_m_chk(
    ts,
    _has(
      "export namespace m1 {",
      "    return ordDefaultLe(x, y);",
      "  function ordDefaultLe<A extends Ord>(x: A, y: A): boolean {",
      "export namespace m2 {",
      "  export const AreaDefaults = { dblArea: areaDefaultDblArea } as const;"
    ),
    _no("m1.ordDefaultLe")
  );
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_erl,
            [&]() -> AlVal {
              return al_and(ok_cpp, [&]() -> AlVal { return al_and(ok_go, [&]() -> AlVal { return ok_ts; }); });
            }
          );
        }
      );
    }
  );
  return std::vector<AlVal>{
    ok,
    al_cat(" mod:", xar_st_m_flags(
      "py"(ok_py),
      "js"(ok_js),
      "erl"(ok_erl),
      "cpp"(ok_cpp),
      "go"(ok_go),
      "ts-c"(ok_ts)
    )),
  };
}

/// Check that every synthesized name steps around the user's declarations in all 7 targets (fresh
/// `AlienInt2`, `AlInt2`, `OrdDefaults2`, `Ord_i642`, `ord-default-le2`), running or compiling each
/// view, that `--annotate` shows user source only, and that names merely mentioned in a string or
/// comment emit no alias, helper or import.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t11_col_check(auto td) {
  const auto src = xar_st_t11_col_src();
  const auto forms = al_tail(xar_parse_lisp(src));
  const auto py = xar_st_t11_r(src, "py");
  const auto js = xar_st_t11_r(src, "js");
  const auto ts = xar_st_t11_r(src, "ts");
  const auto erl = xar_st_t11_r(src, "erl");
  const auto cpp = xar_st_t11_r(src, "cpp");
  const auto go = xar_st_t11_r(src, "go");
  const auto rs = xar_st_t11_r(src, "rust");
  const auto py_ann = xar_st_m_rs(src, forms, "py", true);
  const auto ok_py = xar_st_run_py(td, "t11v2-col-py", py, "print(str(main()) + ' ' + str(fmt1()))", "2 1");
  const auto ok_js = xar_st_run_js(
    td,
    "t11v2-col-js",
    js,
    "console.log(String(main()) + ' ' + String(fmt1()));",
    "2 1"
  );
  const auto ok_ts = xar_st_run_ts(
    td,
    "t11v2-col-ts",
    ts,
    "console.log(String(main()) + ' ' + String(fmt1()));",
    "2 1"
  );
  const auto ok_erl = xar_st_run_erl(
    td,
    "t11v2-col-erl",
    erl,
    "{alien_mod:main(), alien_mod:fmt1()}",
    "{2,1}"
  );
  const auto ok_cpp = xar_st_run_cpp_one(
    td,
    "t11v2_col_cpp",
    cpp,
    "#include <iostream>\nint main() { std::cout << main_() << \" \" << fmt1() << \"\\n\"; return 0; }",
    "2 1"
  );
  const auto ok_go = xar_st_go_build(td, "t11v2col", go);
  const auto ok_rs = [&]() -> AlVal {
    const auto [ok, _e] = xar_st_m_val(td, "t11v2_col.rs", rs, "rust");
    return ok;
  }();
  const auto txt = al_and(
    xar_has_all(
      rs,
      "pub type AlienInt2 = i128;",
      "pub enum AlienNum2 {",
      "pub struct AlienInt {",
      "        (\"AlienSelfTy fn foo<T>(x)\").to_string()",
      "        (\"fn bar<U>(y)\").to_string()",
      "impl Fmt for AlienInt2 {"
    ),
    [&]() -> AlVal {
      return al_and(
        xar_has_all(
          go,
          "type AlInt2 = int64",
          "type OrdDefaults2[A any] struct{}",
          "func bump(n AlInt2) AlInt2 {"
        ),
        [&]() -> AlVal {
          return al_and(
            xar_has_all(cpp, "using AlInt2 = int64_t;", "struct AlInt {"),
            [&]() -> AlVal {
              return al_and(
                xar_has_all(
                  ts,
                  "export const OrdDefaults2 = { le: ordDefaultLe2 } as const;",
                  "const Ord_i642: Ord<bigint> = {"
                ),
                [&]() -> AlVal {
                  return al_and(
                    xar_has_all(
                      py,
                      "class Ord_i642:",
                      "def ord_default_le2[A: Ord](x: A, y: A) -> bool:",
                      "def ord_default_le(x: int, y: int) -> bool:"
                    ),
                    [&]() -> AlVal {
                      return xar_has_all(erl, "ord_default_le2(X, Y) ->", "ord_default_le(X, Y) ->");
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
  const auto m1src = al_cat(";; *big.Int AlienInt AlienNum AlInt\n", "(def s () -> str \"*big.Int AlienInt AlienNum AlInt al_int_add( alIntAdd( al_num_add(\")\n");
  const auto m1 = al_and(
    xar_st_m_has_none(
      xar_st_t11_r(m1src, "rust"),
      "pub type AlienInt",
      "pub enum AlienNum",
      "pub fn al_int_add"
    ),
    [&]() -> AlVal {
      return al_and(
        xar_st_m_has_none(xar_st_t11_r(m1src, "cpp"), "using AlInt", "inline AlInt al_int_add"),
        [&]() -> AlVal {
          return al_and(
            xar_st_m_has_none(xar_st_t11_r(m1src, "go"), "type AlInt", "math/big", "func alIntAdd"),
            [&]() -> AlVal {
              return xar_st_m_has_none(xar_st_t11_r(m1src, "py"), "def al_num_add");
            }
          );
        }
      );
    }
  );
  const auto ann = xar_st_m_chk(
    py_ann,
    _has(
      "# Alien: (def bump ((n int)) -> int (+ n 1))",
      "# Alien: (impl (ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))"
    ),
    _no("Alien: (def- ", ":alien", "al-int")
  );
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_ts,
            [&]() -> AlVal {
              return al_and(
                ok_erl,
                [&]() -> AlVal {
                  return al_and(
                    ok_cpp,
                    [&]() -> AlVal {
                      return al_and(
                        ok_go,
                        [&]() -> AlVal {
                          return al_and(
                            ok_rs,
                            [&]() -> AlVal {
                              return al_and(txt, [&]() -> AlVal { return al_and(ann, [&]() -> AlVal { return m1; }); });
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
  return std::vector<AlVal>{
    ok,
    al_cat(" col:", xar_st_m_flags(
      "py"(ok_py),
      "js"(ok_js),
      "ts"(ok_ts),
      "erl"(ok_erl),
      "cpp"(ok_cpp),
      "go"(ok_go),
      "rs"(ok_rs),
      "txt"(txt),
      "ann"(ann),
      "ast-only"(m1)
    )),
  };
}

/// Self-test case 46 (check 50): Wave-T11 exact numerics (`int`, `num`, `number`), `:super`
/// supertraits (single, multiple, 3-deep), default trait methods inherited and overridden (`def` and
/// `defun`), and parameterized impls (list, nested list, pair) across all 8 targets. Executable
/// views run to identical values under python3, node, Node TS stripping, erl and g++ -std=c++20;
/// the typed Rust view is compiled and run with every signature called, the Go views pass `go build`
/// and `go vet`, int overflow and int/f64 mixing fail loudly, module-scoped traits and name collisions
/// are rendered correctly, and both compact paths round-trip.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t11_int_num_traits_v2(auto td) {
  const auto r1 = xar_st_t11_run_check(td);
  const auto r2 = xar_st_t11_typed_check(td);
  const auto r3 = xar_st_t11_mod_check(td);
  const auto r4 = xar_st_t11_col_check(td);
  const auto src = xar_st_t11_run_src();
  const auto forms = al_tail(xar_parse_lisp(src));
  const auto cmp_ok = xar_st_m_render_src(
    src,
    forms,
    cmp_src(al_sym(":cmp-src"))(cmp_ast(al_sym(":cmp"))),
    xar_st_t11_cmp_ok(cmp_src, cmp_ast)
  );
  const auto ok = al_and(
    al_at_c<0>(r1),
    [&]() -> AlVal {
      return al_and(
        al_at_c<0>(r2),
        [&]() -> AlVal {
          return al_and(
            al_at_c<0>(r3),
            [&]() -> AlVal {
              return al_and(al_at_c<0>(r4), [&]() -> AlVal { return cmp_ok; });
            }
          );
        }
      );
    }
  );
  return xar_st_report(
    "t11-int-num-traits-v2",
    ok,
    al_if(al_truthy(ok), [&]() { return "int/num/number, :super (single, multiple, 3-deep), def+defun defaults inherited/overridden, list/nested/pair parameterized impls: py/js/ts/erl/c++20 run=1,0,1,1,0,1,1,0,42,7,0,0,42|..., rust+c++20 typed run=1147|1000001|42 with overflow|mixed caught, go build+vet, modules, name collisions, annotate and compact ok"; }, [&]() { return al_cat(al_at_c<1>(r1), al_at_c<1>(r2), al_at_c<1>(r3), al_at_c<1>(r4), " cmp=", (al_truthy(cmp_ok) ? "t" : "nil")); })
  );
}

/// Wave-T11 review fixture [Tools-C1]: two modules each declaring a same-name defaulting trait
/// (`Ord`, whose `le` default returns a different constant) and a same-labelled impl target
/// (`Point`, whose `Shape` impls carry different method sets), the two shapes a trait table keyed by
/// bare trait name bound to the wrong module.
[[nodiscard]] AlVal xar_st_t11_fix_scope_src() {
  return al_cat("(module ma\n", "  (struct Point (px i64))\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64)\n", "    (def le ((x a) (y a)) -> i64 111))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n", "  (trait (Shape a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl ((x a)) -> i64 (* 2 (area x))))\n", "  (impl (Shape Point) (def area ((x Point)) -> i64 7))\n", "  (def run () -> i64 (le 1 2)))\n", "(module mb\n", "  (struct Point (px i64))\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64)\n", "    (def le ((x a) (y a)) -> i64 999))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n", "  (trait (Shape a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl ((x a)) -> i64 (* 3 (area x)))\n", "    (def trip ((x a)) -> i64 (* 30 (area x))))\n", "  (impl (Shape Point) (def area ((x Point)) -> i64 5))\n", "  (def run () -> i64 (le 1 2)))\n", "(def main () -> i64 (ma/run))\n", "(def main2 () -> i64 (mb/run))\n");
}

/// Assert every code target binds each module's impl to that module's own default and leaves `ma`'s
/// same-labelled `Point` impl without `mb`'s extra `trip` method.
// local
[[nodiscard]] bool xar_st_t11_fix_scope_text(auto py, auto js, auto ts, auto go, auto rs, auto erl, auto cpp) {
  return (al_truthy(xar_st_m_chk(
      py,
      _has(
        "def ma__ord_default_le[A: Ma__Ord](x: A, y: A) -> int:\n    return 111",
        "def mb__ord_default_le[A: Mb__Ord](x: A, y: A) -> int:\n    return 999",
        "def ma__ord_i64_le(x: int, y: int) -> int:\n    return ma__ord_default_le(x, y)",
        "def mb__ord_i64_le(x: int, y: int) -> int:\n    return mb__ord_default_le(x, y)"
      ),
      _no("ma__shape_default_trip", "ma__shape_point_trip", "ma__ord_default_le2")
    )) &&
    al_truthy(xar_st_m_chk(
      js,
      _has(
        "function ma__ordDefaultLe(x, y) {\n  return 111n;",
        "function mb__ordDefaultLe(x, y) {\n  return 999n;",
        "const Ma__ShapeDefaults = Object.freeze({ dbl: ma__shapeDefaultDbl });",
        "const Mb__ShapeDefaults = Object.freeze({ dbl: mb__shapeDefaultDbl, trip: mb__shapeDefaultTrip });"
      ),
      _no("ma__shapeDefaultTrip", "ma__shapePointTrip")
    )) &&
    al_truthy(xar_st_m_chk(
      ts,
      _has(
        "export namespace ma {",
        "export namespace mb {",
        "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 111n;",
        "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 999n;",
        "  export const ShapeDefaults = { dbl: shapeDefaultDbl } as const;",
        "  export const ShapeDefaults = { dbl: shapeDefaultDbl, trip: shapeDefaultTrip } as const;"
      ),
      _no("ma.ordDefaultLe", "mb.ordDefaultLe")
    )) &&
    al_truthy(xar_st_m_chk(
      go,
      _has(
        "func ma__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 111",
        "func mb__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 999",
        "func (Ma__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn ma__ordDefaultLe(x, y)",
        "func (Mb__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn mb__ordDefaultLe(x, y)",
        "\tMa__ShapeDefaults[Ma__Point]",
        "\tMb__ShapeDefaults[Mb__Point]"
      ),
      _no("func (Ma__ShapeDefaults[A]) trip(", "ma__shapeDefaultTrip")
    )) &&
    al_truthy(xar_st_m_chk(
      rs,
      _has(
        "pub mod ma {",
        "pub mod mb {",
        "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            111",
        "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            999",
        "            (2 * Self::area(x.clone()))",
        "            (3 * Self::area(x.clone()))"
      ),
      _no("ma::ord_default_le")
    )) &&
    al_truthy(xar_st_m_chk(
      erl,
      _has(
        "ma__ord_default_le(X, Y) ->\n    111.",
        "mb__ord_default_le(X, Y) ->\n    999.",
        "ma__ord_i64_le(X, Y) ->\n    ma__ord_default_le(X, Y).",
        "mb__ord_i64_le(X, Y) ->\n    mb__ord_default_le(X, Y)."
      ),
      _no("ma__shape_default_trip", "ma__shape_point_trip")
    )) &&
    al_truthy(xar_st_m_chk(
      cpp,
      _has(
        "namespace ma {",
        "namespace mb {",
        "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{111};",
        "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{999};",
        "[[nodiscard]] int64_t shape_default_trip(A x);"
      ),
      _no("}  // namespace ma\n\nnamespace mb {\n\n[[nodiscard]] int64_t trip(Point x);\n[[nodiscard]] int64_t quad(")
    )));
}

/// Self-test case 47 (check 50): Wave-T11 adversarial review finding Tools-C1. Two modules declaring
/// same-name traits and same-labelled impl targets must bind each module to its own default and its
/// own method set across all 7 code targets; Python, JavaScript, Erlang and C++20 run `111,999` and
/// the Go and Rust views build.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t11_fix_mod_trait_scope(auto td) {
  const auto src = xar_st_t11_fix_scope_src();
  const auto py = xar_st_t11_r(src, "py");
  const auto js = xar_st_t11_r(src, "js");
  const auto ts = xar_st_t11_r(src, "ts");
  const auto go = xar_st_t11_r(src, "go");
  const auto rs = xar_st_t11_r(src, "rust");
  const auto erl = xar_st_t11_r(src, "erl");
  const auto cpp = xar_st_t11_r(src, "cpp");
  const auto ok_py = xar_st_run_py(
    td,
    "t11fix-scope-py",
    py,
    "print(str(main()) + ',' + str(main2()))",
    "111,999"
  );
  const auto ok_js = xar_st_run_js(
    td,
    "t11fix-scope-js",
    js,
    "console.log(String(main()) + ',' + String(main2()));",
    "111,999"
  );
  const auto ok_erl = xar_st_run_erl(
    td,
    "t11fix-scope-erl",
    erl,
    "{alien_mod:main(), alien_mod:main2()}",
    "{111,999}"
  );
  const auto ok_cpp = xar_st_run_cpp_one(
    td,
    "t11fix_scope_cpp",
    cpp,
    "#include <iostream>\nint main() { std::cout << main_() << \",\" << main2() << \"\\n\"; return 0; }",
    "111,999"
  );
  const auto ok_go = xar_st_go_build(td, "t11fixscope", go);
  const auto ok_rs = [&]() -> AlVal {
    const auto [ok, _e] = xar_st_m_val(td, "t11fix_scope.rs", rs, "rust");
    return ok;
  }();
  const auto txt = xar_st_t11_fix_scope_text(py, js, ts, go, rs, erl, cpp);
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_erl,
            [&]() -> AlVal {
              return al_and(
                ok_cpp,
                [&]() -> AlVal {
                  return al_and(ok_go, [&]() -> AlVal { return al_and(ok_rs, [&]() -> AlVal { return txt; }); });
                }
              );
            }
          );
        }
      );
    }
  );
  return xar_st_report(
    "t11-fix-mod-trait-scope",
    ok,
    [&]() -> AlVal {
      if (al_truthy(ok)) {
        return "same-name module traits and same-labelled impl targets bind per module across py/js/ts/go/rust/erl/c++20: py/js/erl/c++20 run=111,999, go build+vet, rustc ok";
      } else {
        return al_cat("scope:", xar_st_m_flags(
          "py"(ok_py),
          "js"(ok_js),
          "erl"(ok_erl),
          "cpp"(ok_cpp),
          "go"(ok_go),
          "rs"(ok_rs),
          "txt"(txt)
        ));
      }
    }()
  );
}

/// Wave-T11 review fixture [Tools-H6]: a trait default method whose body is an `(or ...)` over
/// non-boolean-headed calls, plus a parameterized impl body doing the same, the shapes whose Go view
/// returned the `any`-typed `alOr` thunk from a `bool` function and whose Rust view called `al_or`
/// with no helper defined.
[[nodiscard]] AlVal xar_st_t11_fix_or_src() {
  return al_cat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def le ((x a) (y a)) -> bool (or (eqv x y) (< (cmp x y) 0))))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "(def same ((p i64) (q i64)) -> bool (= p q))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (or (same 7 7) (same 1 2))))\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def drive () -> i64 (+ (b2i (le 1 2)) (* 10 (b2i (le 2 2))) (* 100 (b2i (le 3 2)))))\n");
}

/// Self-test case 48 (check 51): Wave-T11 adversarial review finding Tools-H6. A trait default and a
/// parameterized impl whose bodies are `(or ...)` over non-boolean-headed calls must compile on every
/// target: Go returns a native `bool` (never the `any`-typed `alOr` thunk) and the Rust preamble
/// defines the `al_or` its default-method and parameterized-impl bodies call.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t11_fix_or_defaults(auto td) {
  const auto src = xar_st_t11_fix_or_src();
  const auto py = xar_st_t11_r(src, "py");
  const auto js = xar_st_t11_r(src, "js");
  const auto ts = xar_st_t11_r(src, "ts");
  const auto go = xar_st_t11_r(src, "go");
  const auto rs = xar_st_t11_r(src, "rust");
  const auto erl = xar_st_t11_r(src, "erl");
  const auto cpp = xar_st_t11_r(src, "cpp");
  const auto ok_py = xar_st_run_py(td, "t11fix-or-py", py, "print(drive())", "11");
  const auto ok_js = xar_st_run_js(td, "t11fix-or-js", js, "console.log(String(drive()));", "11");
  const auto ok_ts = xar_st_run_ts(td, "t11fix-or-ts", ts, "console.log(String(drive()));", "11");
  const auto ok_erl = xar_st_run_erl(td, "t11fix-or-erl", erl, "alien_mod:drive()", "11");
  const auto ok_cpp = xar_st_run_cpp_one(
    td,
    "t11fix_or_cpp",
    cpp,
    "#include <iostream>\nint main() { std::cout << drive() << \"\\n\"; return 0; }",
    "11"
  );
  const auto ok_go = xar_st_go_build(td, "t11fixor", go);
  const auto ok_rs = xar_st_run_rust(td, "t11fix_or", rs, "fn main() { println!(\"{}\", drive()); }\n", "11");
  const auto txt = al_and(
    xar_st_m_chk(
      go,
      _has(
        "func ordDefaultLe[A any](x A, y A) bool {\n\treturn (alTruthy(eqv(x, y)) || (cmp(x, y) < 0))",
        "func eqListAEqv[A any](x []A, y []A) bool {\n\treturn (alTruthy(same(7, 7)) || alTruthy(same(1, 2)))"
      ),
      _no("alOr(", "alAnd(")
    ),
    [&]() -> AlVal {
      return al_and(
        xar_st_m_chk(
          rs,
          _has(
            "fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } }",
            "pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; }",
            "        al_or(Self::eqv(x.clone(), y.clone()), || (Self::cmp(x.clone(), y.clone()) < 0))",
            "        al_or(same(7, 7), || same(1, 2))"
          ),
          _no("pub fn al_or")
        ),
        [&]() -> AlVal {
          return al_and(
            xar_st_m_chk(
              py,
              _has(
                "def al_or(a, b): return a if al_truthy(a) else b()",
                "    return al_or(eqv(x, y), lambda: al_bool((cmp(x, y) < 0)))",
                "    return al_or(same(7, 7), lambda: same(1, 2))"
              ),
              _no(":alien")
            ),
            [&]() -> AlVal {
              return al_and(
                xar_st_m_chk(
                  js,
                  _has(
                    "const al_or = (a, b) => (al_truthy(a) ? a : b());",
                    "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                  ),
                  _no(":alien")
                ),
                [&]() -> AlVal {
                  return al_and(
                    xar_st_m_chk(
                      ts,
                      _has(
                        "const al_or = (a: any, b: any) => (al_truthy(a) ? a : b());",
                        "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                      ),
                      _no(":alien")
                    ),
                    [&]() -> AlVal {
                      return al_and(
                        xar_st_m_chk(erl, _has("ord_default_le(X, Y) ->\n    case eqv(X, Y) of"), _no(":alien")),
                        [&]() -> AlVal {
                          return xar_st_m_chk(
                            cpp,
                            _has("[[nodiscard]] bool ord_default_le(A x, A y) {\n  return (al_truthy(eqv(x, y)) || (cmp(x, y) < int64_t{0}));"),
                            _no(":alien")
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
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_ts,
            [&]() -> AlVal {
              return al_and(
                ok_erl,
                [&]() -> AlVal {
                  return al_and(
                    ok_cpp,
                    [&]() -> AlVal {
                      return al_and(ok_go, [&]() -> AlVal { return al_and(ok_rs, [&]() -> AlVal { return txt; }); });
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
  return xar_st_report(
    "t11-fix-or-defaults",
    ok,
    [&]() -> AlVal {
      if (al_truthy(ok)) {
        return "trait default and parameterized impl bodies using (or ...) compile and run on all 7 targets: py/js/ts/erl/c++20/rust run=11, go build+vet with native bool ||, rust preamble defines al_or";
      } else {
        return al_cat("or:", xar_st_m_flags(
          "py"(ok_py),
          "js"(ok_js),
          "ts"(ok_ts),
          "erl"(ok_erl),
          "cpp"(ok_cpp),
          "go"(ok_go),
          "rs"(ok_rs),
          "txt"(txt)
        ));
      }
    }()
  );
}

/// Wave-T12 executable fixture: a closed singleton-symbol union with an exhaustive bare-key `case`,
/// a length-indexed `(f64-vec N)` kernel, and refinement aliases on parameters, struct fields and a
/// `data` variant field, all exercised by `run`, `tag` and `dot-ok`.
[[nodiscard]] AlVal xar_st_t12_src() {
  return al_cat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type PrivPort (Port p (<= p 1023)))\n", "(type Even (i64 n (>= n 0) (= (mod n 2) 0)))\n", "(type NonEmptyStr (str s (> (len s) 0)))\n", "(type Method (or 'get 'post 'put 'delete))\n", "(type Status 'ok)\n", "(struct Endpoint (host NonEmptyStr) (port Port))\n", "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data Reply (Done (st Status) (num (i64 c (>= c 100)))) (Fail (msg NonEmptyStr)))\n", "(def code ((m Method)) -> i64\n", "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n", "(def tag ((s Status)) -> i64 (case s ((ok) 1) (else 0)))\n", "(def cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n", "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64\n", "  (f64+ (f64* (f64-vec-ref a 0) (f64-vec-ref b 0)) (f64* (f64-vec-ref a 1) (f64-vec-ref b 1))))\n", "(def (dot-ok N) ((a (f64-vec N)) (b (f64-vec N))) -> i64\n", "  (if (f64= (dot a b) 7.0) 1 0))\n", "(def ep-port ((e Endpoint)) -> Port (Endpoint-port e))\n", "(def hi-of ((iv Interval)) -> i64 (Interval-hi iv))\n", "(def drive ((e Endpoint) (iv Interval)) -> i64\n", "  (+ (+ (code 'get) (code 'delete)) (+ (ep-port e) (hi-of iv))))\n", "(def run ((h NonEmptyStr)) -> i64 (drive (make-Endpoint h 8080) (make-Interval 3 10)))\n");
}

/// Wave-T12 fixture for the Go view, whose `at` helper and struct field readers are untyped: the
/// same three features live in the signatures, with bodies `go build` and `go vet` accept, and
/// `(pick T N)` proves only the length variable is erased from a target's generic parameter list.
[[nodiscard]] AlVal xar_st_t12_go_src() {
  return al_cat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type NonEmptyStr (str s (> (len s) 0)))\n", "(type Method (or 'get 'post 'put 'delete))\n", "(type Status 'ok)\n", "(struct Endpoint (host NonEmptyStr) (port Port))\n", "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n", "(def code ((m Method)) -> i64\n", "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n", "(def tag ((s Status)) -> i64 (case s ((ok) 1) (else 0)))\n", "(def cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n", "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> (f64-vec N) a)\n", "(def (pick T N) ((xs (vec T N))) -> (vec T N) xs)\n", "(def mk-ep () -> Endpoint (make-Endpoint \"h\" 8080))\n", "(def mk-iv () -> Interval (make-Interval 3 10))\n", "(def drive2 () -> i64 (+ (code 'get) (tag 'ok)))\n");
}

/// Rust driver for the Wave-T12 fixture: the Rust view ships no prelude, so the harness supplies the
/// symbol type and the struct field readers it calls, then prints every result.
[[nodiscard]] AlVal xar_st_t12_rs_tail() {
  return al_cat("#[derive(Clone, PartialEq, Eq, Debug)]\n", "pub struct Symbol(String);\n", "fn sym(s: &str) -> Symbol { Symbol(s.to_string()) }\n", "fn endpoint_port(e: Endpoint) -> Port { e.port }\n", "fn interval_hi(i: Interval) -> i64 { i.hi }\n", "fn main() {\n", "    println!(\"{}|{}|{}\", run(\"h\".to_string()), tag(sym(\"ok\")), dot_ok(vec![1.5, 2.0], vec![4.0, 0.5]));\n", "}\n");
}

/// C++20 driver for the Wave-T12 fixture.
[[nodiscard]] AlVal xar_st_t12_cpp_tail() {
  return al_cat("#include <iostream>\n", "int main() {\n", "  std::cout << run(\"h\") << \"|\" << tag(al_sym(\"ok\")) << \"|\" << dot_ok({1.5, 2.0}, {4.0, 0.5}) << \"\\n\";\n", "  return 0;\n", "}\n");
}

/// Assert the Python view: `Literal` and `Annotated` imports, singleton unions as `Literal[...]`,
/// refinements as `Annotated` tags (chained alias included), and a length variable that annotates
/// the vector without ever becoming a PEP 695 type parameter.
[[nodiscard]] AlVal xar_st_t12_py_ok(auto py) {
  return xar_st_m_chk(
    py,
    _has(
      "from typing import Annotated",
      "from typing import Literal",
      "type Port = Annotated[int, \"refine p: (and (>= p 1) (<= p 65535))\"]",
      "type PrivPort = Annotated[Port, \"refine p: (<= p 1023)\"]",
      "type Even = Annotated[int, \"refine n: (>= n 0), (= (mod n 2) 0)\"]",
      "type Method = Literal[\"get\", \"post\", \"put\", \"delete\"]",
      "type Status = Literal[\"ok\"]",
      "    hi: Annotated[int, \"refine h: (>= h 0)\"]",
      "def dot(a: Annotated[list[float], \"N\"], b: Annotated[list[float], \"N\"]) -> float:",
      "def cells(c: Annotated[list[float], 4]) -> Annotated[list[float], 4]:"
    ),
    _no("def dot[N]", "def dot_ok[N]")
  );
}

/// Assert the JavaScript view: singleton unions as JSDoc literal unions, and no block comment inside
/// a JSDoc type (a nested `*/` would close the doc comment and break the file).
[[nodiscard]] AlVal xar_st_t12_js_ok(auto js) {
  return xar_st_m_chk(
    js,
    _has(
      "/** @typedef {(\"get\" | \"post\" | \"put\" | \"delete\")} Method */",
      "/** @typedef {\"ok\"} Status */",
      "/** @typedef {bigint} Port */",
      "/** @param {Float64Array} a @param {Float64Array} b @returns {number} */"
    ),
    _no("refine ", "len=", "@template N")
  );
}

/// Assert the TypeScript view: literal-union singleton types, refinement block comments on aliases
/// and fields, `/* len=N */` on the packed vectors, and no erased length type parameter.
[[nodiscard]] AlVal xar_st_t12_ts_ok(auto ts) {
  return xar_st_m_chk(
    ts,
    _has(
      "export type Method = \"get\" | \"post\" | \"put\" | \"delete\";",
      "export type Status = \"ok\";",
      "export type Port = bigint /* refine p: (and (>= p 1) (<= p 65535)) */;",
      "export type PrivPort = Port /* refine p: (<= p 1023) */;",
      "readonly hi: bigint /* refine h: (>= h 0) */;",
      "export function dot(a: Float64Array /* len=N */, b: Float64Array /* len=N */): number {",
      "export function cells(c: Float64Array /* len=4 */): Float64Array /* len=4 */ {"
    ),
    _no("export function dot<N>", "export function dotOk<N>")
  );
}

/// Assert the Rust view: `Symbol` plus the closed member list for singleton unions, refinement
/// comments on aliases, struct and ADT fields, the literal-length array path preserved beside the
/// symbolic `Vec<f64> /* len=N */` one, and a diverging arm closing the exhaustive `case`.
[[nodiscard]] AlVal xar_st_t12_rs_ok(auto rs) {
  return xar_st_m_chk(
    rs,
    _has(
      "pub type Method = Symbol /* 'get | 'post | 'put | 'delete */;",
      "pub type Status = Symbol /* 'ok */;",
      "pub type Port = i64 /* refine p: (and (>= p 1) (<= p 65535)) */;",
      "pub hi: i64 /* refine h: (>= h 0) */,",
      "    Done(Status, i64 /* refine c: (>= c 100) */),",
      "pub fn dot(a: Vec<f64> /* len=N */, b: Vec<f64> /* len=N */) -> f64 {",
      "pub fn cells(c: [f64; 4]) -> [f64; 4] {",
      "        unreachable!(\"non-exhaustive case\")"
    ),
    _no("pub fn dot<N>", "pub fn dot_ok<N>")
  );
}

/// Assert the Go view: `AlSym` plus the member comment for singleton unions, refinement comments,
/// `/* len=N */` on both the parameter and the return type, and `(pick T N)` keeping `T` as a Go
/// type parameter while the length variable is gone.
[[nodiscard]] AlVal xar_st_t12_go_ok(auto go) {
  return xar_st_m_chk(
    go,
    _has(
      "type Method = AlSym /* 'get | 'post | 'put | 'delete */",
      "type Status = AlSym /* 'ok */",
      "type Port = int64 /* refine p: (and (>= p 1) (<= p 65535)) */",
      "\tHi int64 /* refine h: (>= h 0) */",
      "func dot(a []float64 /* len=N */, b []float64 /* len=N */) []float64 /* len=N */ {",
      "func pick[T any](xs []T /* len=N */) []T /* len=N */ {",
      "\tcase alSym(\"get\"):"
    ),
    _no("func dot[N any]", "func pick[T any, N any]")
  );
}

/// Assert the Erlang view: atom unions carry singletons natively, a refinement alias states its
/// predicate on its own `%` line (Erlang has no block comment), and the `case` is a native one.
[[nodiscard]] AlVal xar_st_t12_erl_ok(auto erl) {
  return xar_st_m_chk(
    erl,
    _has(
      "%% -type method() :: get | post | put | delete.",
      "%% -type status() :: ok.",
      "% refine p: (and (>= p 1) (<= p 65535))\n%% -type port() :: integer().",
      "% refine p: (<= p 1023)\n%% -type privport() :: port().",
      "% refine n: (>= n 0), (= (mod n 2) 0)\n%% -type even() :: integer().",
      "        get -> 200;"
    ),
    _no("/*", "*/")
  );
}

/// Assert the C++20 view: `AlSym` singleton unions, refinement comments on aliases, struct fields and
/// parameters, and `/* len=N */` beside the literal-length vectors.
[[nodiscard]] AlVal xar_st_t12_cpp_ok(auto cpp) {
  return xar_st_m_chk(
    cpp,
    _has(
      "using Method = AlSym /* 'get | 'post | 'put | 'delete */;",
      "using Status = AlSym /* 'ok */;",
      "using Port = int64_t /* refine p: (and (>= p 1) (<= p 65535)) */;",
      "  int64_t /* refine h: (>= h 0) */ hi;",
      "[[nodiscard]] double dot(std::vector<double> /* len=N */ a, std::vector<double> /* len=N */ b) {",
      "[[nodiscard]] std::vector<double> /* len=4 */ cells(std::vector<double> /* len=4 */ c) {"
    ),
    _no("template <typename N", "typename N = AlVal")
  );
}

/// Assert that both compact paths keep every Wave-T12 spelling verbatim: quoted singletons, the
/// symbolic vector length and the refinement binder with its predicates.
[[nodiscard]] AlVal xar_st_t12_cmp_ok(auto cmp_src, auto cmp_ast) {
  return al_and(
    xar_has_all(
      cmp_src,
      "(type Port (i64 p (and (>= p 1) (<= p 65535))))",
      "(type PrivPort (Port p (<= p 1023)))",
      "(type Even (i64 n (>= n 0) (= (mod n 2) 0)))",
      "(type Method (or 'get 'post 'put 'delete))",
      "(type Status 'ok)",
      "(struct Interval (lo i64) (hi (i64 h (>= h 0))))",
      "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64"
    ),
    [&]() -> AlVal {
      return xar_has_all(
        cmp_ast,
        "(type port (i64 p (and (>= p 1) (<= p 65535))))",
        "(type method (or 'get 'post 'put 'delete))",
        "(type status 'ok)",
        "(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64"
      );
    }
  );
}

/// Run the Wave-T12 fixture on Python, JavaScript, TypeScript, Erlang, C++20 and Rust: every view
/// must answer `8494|1|1` (the exhaustive singleton dispatch, the refined struct field, and the
/// length-indexed kernel) with no toolchain skipped.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t12_run_check(auto td) {
  const auto src = xar_st_t12_src();
  const auto want = "8494|1|1";
  const auto py = xar_st_t11_r(src, "py");
  const auto js = xar_st_t11_r(src, "js");
  const auto ts = xar_st_t11_r(src, "ts");
  const auto rs = xar_st_t11_r(src, "rust");
  const auto erl = xar_st_t11_r(src, "erl");
  const auto cpp = xar_st_t11_r(src, "cpp");
  const auto shim_py = al_cat("make_endpoint = Endpoint\nmake_interval = Interval\n", "endpoint_port = lambda e: e.port\ninterval_hi = lambda i: i.hi\n", "print(str(run(\"h\")) + \"|\" + str(tag(sym(\"ok\"))) + \"|\" + str(dot_ok([1.5, 2.0], [4.0, 0.5])))");
  const auto shim_js = al_cat("const makeEndpoint = (h, p) => new Endpoint(h, p), makeInterval = (a, b) => new Interval(a, b);\n", "const endpointPort = (e) => e.port, intervalHi = (i) => i.hi;\n", "console.log(String(run(\"h\")) + \"|\" + String(tag(sym(\"ok\"))) + \"|\" + String(dotOk(new Float64Array([1.5, 2.0]), new Float64Array([4.0, 0.5]))));");
  const auto shim_ts = al_cat("const makeEndpoint = (h: NonEmptyStr, p: Port): Endpoint => ({ host: h, port: p }), makeInterval = (a: bigint, b: bigint): Interval => ({ lo: a, hi: b });\n", "const endpointPort = (e: Endpoint) => e.port, intervalHi = (i: Interval) => i.hi;\n", "console.log(String(run(\"h\")) + \"|\" + String(tag(sym(\"ok\"))) + \"|\" + String(dotOk(new Float64Array([1.5, 2.0]), new Float64Array([4.0, 0.5]))));");
  const auto ok_py = xar_st_run_py(td, "t12-py", py, shim_py, want);
  const auto ok_js = xar_st_run_js(td, "t12-js", js, shim_js, want);
  const auto ok_ts = xar_st_run_ts(td, "t12-ts", ts, shim_ts, want);
  const auto ok_erl = xar_st_run_erl(
    td,
    "t12-erl",
    erl,
    "{alien_mod:run(\"h\"), alien_mod:tag(ok), alien_mod:dot_ok([1.5, 2.0], [4.0, 0.5])}",
    "{8494,1,1}"
  );
  const auto ok_cpp = xar_st_run_cpp_one(td, "t12_cpp", cpp, xar_st_t12_cpp_tail(), want);
  const auto ok_rs = xar_st_run_rust(td, "t12_rust", rs, xar_st_t12_rs_tail(), want);
  const auto txt = al_and(
    xar_st_t12_py_ok(py),
    [&]() -> AlVal {
      return al_and(
        xar_st_t12_js_ok(js),
        [&]() -> AlVal {
          return al_and(
            xar_st_t12_ts_ok(ts),
            [&]() -> AlVal {
              return al_and(
                xar_st_t12_rs_ok(rs),
                [&]() -> AlVal {
                  return al_and(xar_st_t12_erl_ok(erl), [&]() -> AlVal { return xar_st_t12_cpp_ok(cpp); });
                }
              );
            }
          );
        }
      );
    }
  );
  const auto ok = al_and(
    ok_py,
    [&]() -> AlVal {
      return al_and(
        ok_js,
        [&]() -> AlVal {
          return al_and(
            ok_ts,
            [&]() -> AlVal {
              return al_and(
                ok_erl,
                [&]() -> AlVal {
                  return al_and(ok_cpp, [&]() -> AlVal { return al_and(ok_rs, [&]() -> AlVal { return txt; }); });
                }
              );
            }
          );
        }
      );
    }
  );
  return std::vector<AlVal>{
    ok,
    al_cat("run:", xar_st_m_flags(
      "py"(ok_py),
      "js"(ok_js),
      "ts"(ok_ts),
      "erl"(ok_erl),
      "cpp"(ok_cpp),
      "rs"(ok_rs),
      "txt"(txt)
    )),
  };
}

/// Self-test case 49 (check 53): Wave-T12 singleton symbol literal types, polymorphic length-indexed
/// vectors and refinement types across all 8 targets. Six views run to `8494|1|1` under python3,
/// node, Node TS stripping, erl, g++ -std=c++20 and rustc; the Go view passes `go build` and `go vet`
/// with its length variable erased and its ordinary type parameter kept; both compact paths keep the
/// source spelling.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xar_st_t12_sym_vecn_refine(auto td) {
  const auto r1 = xar_st_t12_run_check(td);
  const auto gsrc = xar_st_t12_go_src();
  const auto go = xar_st_t11_r(gsrc, "go");
  const auto ok_go = xar_st_go_build(td, "t12go", go);
  const auto go_txt = xar_st_t12_go_ok(go);
  const auto src = xar_st_t12_src();
  const auto forms = al_tail(xar_parse_lisp(src));
  const auto cmp_ok = xar_st_m_render_src(
    src,
    forms,
    cmp_src(al_sym(":cmp-src"))(cmp_ast(al_sym(":cmp"))),
    xar_st_t12_cmp_ok(cmp_src, cmp_ast)
  );
  const auto ok = al_and(
    al_at_c<0>(r1),
    [&]() -> AlVal {
      return al_and(ok_go, [&]() -> AlVal { return al_and(go_txt, [&]() -> AlVal { return cmp_ok; }); });
    }
  );
  return xar_st_report(
    "t12-sym-vecn-refine",
    ok,
    al_if(al_truthy(ok), [&]() { return "singleton symbol literal types, (f64-vec N) length variables and refinement types render on py/js/ts/rust/go/erlang/c++20/compact: six views run=8494|1|1, go build+vet with N erased and T kept, compact round-trips"; }, [&]() { return al_cat(al_at_c<1>(r1), xar_st_m_flags("go"(ok_go), "go-txt"(go_txt), "cmp"(cmp_ok))); })
  );
}

/// Create and return a `sub` directory under the case dir so a co-scheduled multi-tool suite never collides with the
/// sibling case's fixture files; `[SKIP]` entries still land in the enclosing `c_<idx>/skips.log`.
// effects: !fs
[[nodiscard]] AlVal xar_st_subdir(auto td, auto sub) {
  const auto d = al_cat(td, "/", sub);
  (void)(al_sys_mkdir(d));
  return d;
}

/// Dispatch one numbered self-test case (1..52) in an isolated temp directory for `--st-case` worker subprocesses.
/// Cases 50 and 51 also carry the multi-tool t21c and t21b borrow suites so they run in the worker pool.
// effects: (!io !fs !exec !try)
[[nodiscard]] AlVal xar_st_run_one(auto idx, auto td) {
  const auto xar_case_k = idx;
  if (al_is_int(xar_case_k)) {
    switch (al_int(xar_case_k)) {
      case int64_t{1}:
      {
        return xar_st_synthetic(td);
      }
      case int64_t{2}:
      {
        return xar_st_effects_pure_by_default(td);
      }
      case int64_t{3}:
      {
        return xar_st_mini_alien(td);
      }
      case int64_t{4}:
      {
        return xar_st_typed_hints(td);
      }
      case int64_t{5}:
      {
        return xar_st_compact();
      }
      case int64_t{6}:
      {
        return xar_st_contracts(td);
      }
      case int64_t{7}:
      {
        return xar_st_adt_and_decreases(td);
      }
      case int64_t{8}:
      {
        return xar_st_security_fixes(td);
      }
      case int64_t{9}:
      {
        return xar_st_sprint234(td);
      }
      case int64_t{10}:
      {
        return xar_st_fidelity(td);
      }
      case int64_t{11}:
      {
        return xar_st_compact_fidelity();
      }
      case int64_t{12}:
      {
        return xar_st_mod_scope_and_refinements(td);
      }
      case int64_t{13}:
      {
        return xar_st_bytes_case(td);
      }
      case int64_t{14}:
      {
        return xar_st_shadowing(td);
      }
      case int64_t{15}:
      {
        return xar_st_float_literals(td);
      }
      case int64_t{16}:
      {
        return xar_st_reader_parity(td);
      }
      case int64_t{17}:
      {
        return xar_st_fix3(td);
      }
      case int64_t{18}:
      {
        return xar_st_thread_last(td);
      }
      case int64_t{19}:
      {
        return xar_st_js_ints(td);
      }
      case int64_t{20}:
      {
        return xar_st_sym_case(td);
      }
      case int64_t{21}:
      {
        return xar_st_docblocks(td);
      }
      case int64_t{22}:
      {
        return xar_st_go(td);
      }
      case int64_t{23}:
      {
        return xar_st_erl(td);
      }
      case int64_t{24}:
      {
        return xar_st_r4_10_match(td);
      }
      case int64_t{25}:
      {
        return xar_st_r4_11_sem(td);
      }
      case int64_t{26}:
      {
        const auto a = xar_st_rev_parity(td);
        const auto b = xar_st_audit_len_nan(td);
        const auto c = xar_st_render_esc_inject(td);
        const auto d = xar_st_render_malformed();
        return al_and(
          a,
          [&]() -> AlVal {
            return al_and(b, [&]() -> AlVal { return al_and(c, [&]() -> AlVal { return d; }); });
          }
        );
      }
      case int64_t{27}:
      {
        return xar_st_sol_5_compact();
      }
      case int64_t{28}:
      {
        return xar_st_containers_and_helpers(td);
      }
      case int64_t{29}:
      {
        return xar_st_wave2_typing(td);
      }
      case int64_t{30}:
      {
        return xar_st_sol_1_shebang_eof(td);
      }
      case int64_t{31}:
      {
        return xar_st_neon_n23_n24_n25(td);
      }
      case int64_t{32}:
      {
        return xar_st_else_or_patterns(td);
      }
      case int64_t{33}:
      {
        return xar_st_t7_types_all_langs(td);
      }
      case int64_t{34}:
      {
        return xar_st_readable_multiline(td);
      }
      case int64_t{35}:
      {
        return xar_st_neon_r1_r17(td);
      }
      case int64_t{36}:
      {
        return xar_st_neon_adv_12(td);
      }
      case int64_t{37}:
      {
        return xar_st_w8_bug_render(td);
      }
      case int64_t{38}:
      {
        return xar_st_cpp(td);
      }
      case int64_t{39}:
      {
        return xar_st_t9a_types_all_langs(td);
      }
      case int64_t{40}:
      {
        return xar_st_t9a_fixes(td);
      }
      case int64_t{41}:
      {
        return xar_st_cpp_regress(td);
      }
      case int64_t{42}:
      {
        return xar_st_t9b_types_all_langs(td);
      }
      case int64_t{43}:
      {
        return xar_st_t9c_traits_all_langs(td);
      }
      case int64_t{44}:
      {
        return xar_st_w10_render_gaps(td);
      }
      case int64_t{45}:
      {
        return xar_st_t10_multi_impl_traits(td);
      }
      case int64_t{46}:
      {
        return xar_st_t11_int_num_traits_v2(td);
      }
      case int64_t{47}:
      {
        return xar_st_t11_fix_mod_trait_scope(td);
      }
      case int64_t{48}:
      {
        return xar_st_t11_fix_or_defaults(td);
      }
      case int64_t{49}:
      {
        return xar_st_t12_sym_vecn_refine(td);
      }
      case int64_t{50}:
      {
        const auto a = xar_st_swift(td);
        const auto b = xar_st_t21c(xar_st_subdir(td, "t21c"));
        return al_and(a, [&]() -> AlVal { return b; });
      }
      case int64_t{51}:
      {
        const auto a = xar_st_kotlin(td);
        const auto b = xar_st_t18c_borrows(xar_st_subdir(td, "t18c"));
        return al_and(a, [&]() -> AlVal { return b; });
      }
      case int64_t{52}:
      {
        return xar_st_t18(td);
      }
      default: break;
    }
  }
  return nullptr;
}

/// Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
// effects: (!actors !fs !exec !try)
[[nodiscard]] AlVal xar_st_worker(auto parent, auto self_exe, auto td) {
  const auto idx = al_recv();
  if (al_is_null(idx)) {
    return nullptr;
  } else {
    const auto subd = al_cat(td, "/c_", al_str(idx));
    [[maybe_unused]] const auto _mk = al_sys_mkdir(subd);
    const auto tr = al_try([=]() -> AlVal {
      return al_sys_exec(al_list(self_exe, "--st-case", al_str(idx), subd), "");
    });
    const auto res = al_if((al_is_vec(tr) && al_eq(al_at_c<0>(tr), al_sym("ok"))), [&]() { return al_at_c<1>(tr); }, [&]() { return al_list(int64_t{-1}, "", al_cat("self-test worker exception: ", al_str(al_at_c<1>(tr)))); });
    (void)(al_send(parent, std::vector<AlVal>{
      al_sym("ok"),
      al_self(),
      idx,
      al_head(res),
      al_head(al_tail(res)),
      al_nth(int64_t{2}, res),
    }));
    return xar_st_worker(parent, self_exe, td);
  }
}

/// Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
// effects: (!actors !fs !exec !try)
[[nodiscard]] AlVal xar_st_spawn_workers(auto parent, auto self_exe, auto td, auto n, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    const auto pid = al_spawn(xar_st_worker, al_list(parent, self_exe, td));
    (void)(al_monitor(pid));
    return xar_st_spawn_workers(parent, self_exe, td, al_fx_sub(n, int64_t{1}), al_cons(pid, acc));
  }
}

/// Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
// effects: !actors
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xar_st_dispatch_init(auto pids, auto jobs, auto pend, auto active) {
  if (al_is_null(pids)) {
    return std::make_tuple(jobs, pend, active);
  } else if (al_is_null(jobs)) {
    (void)(al_send(al_head(pids), nullptr));
    return xar_st_dispatch_init(al_tail(pids), nullptr, pend, active);
  } else {
    (void)(al_send(al_head(pids), al_head(jobs)));
    return xar_st_dispatch_init(
      al_tail(pids),
      al_tail(jobs),
      al_fx_add(pend, int64_t{1}),
      al_put(active, al_head(pids), al_head(jobs))
    );
  }
}

/// Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
// effects: !actors
[[nodiscard]] AlVal xar_st_pool_loop(auto rem, auto pend, auto alive, auto rmap, auto active) {
  if ((pend <= int64_t{0}) && (alive <= int64_t{0})) {
    return rmap;
  } else {
    const auto msg = al_recv();
    if (al_is_pair(msg) && al_eq(al_head(msg), al_sym("down"))) {
      const auto wpid = al_nth(int64_t{1}, msg);
      const auto cur = al_get(active, wpid);
      const auto nalive = al_fx_sub(alive, int64_t{1});
      if (al_is_null(cur)) {
        return xar_st_pool_loop(rem, pend, nalive, rmap, active);
      } else {
        return xar_st_pool_loop(
          rem,
          al_fx_sub(pend, int64_t{1}),
          nalive,
          al_put(rmap, cur, std::vector<AlVal>{
            al_sym("ok"),
            nullptr,
            cur,
            int64_t{-1},
            "",
            al_cat("[FAIL] self-test case ", al_str(cur), " crashed"),
          }),
          al_del(active, wpid)
        );
      }
    } else if (al_is_vec(msg) && (al_len(msg) == int64_t{6}) && al_eq(al_at_c<0>(msg), al_sym("ok"))) {
      const auto wpid = al_at_c<1>(msg);
      const auto idx = al_at_c<2>(msg);
      const auto nmap = al_put(rmap, idx, msg);
      const auto nact = al_if(al_has(active, wpid), [&]() { return al_del(active, wpid); }, [&]() { return active; });
      if (al_is_null(rem)) {
        (void)(al_send(wpid, nullptr));
        return xar_st_pool_loop(nullptr, al_fx_sub(pend, int64_t{1}), alive, nmap, nact);
      } else {
        (void)(al_send(wpid, al_head(rem)));
        return xar_st_pool_loop(al_tail(rem), pend, alive, nmap, al_put(nact, wpid, al_head(rem)));
      }
    } else {
      return xar_st_pool_loop(rem, pend, alive, rmap, active);
    }
  }
}

/// Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
[[nodiscard]] std::string xar_strip_nl1(std::string s) {
  const auto n = al_len(s);
  if ((n > int64_t{0}) && (al_at(s, al_fx_sub(n, int64_t{1})) == int64_t{10})) {
    return al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{1}));
  } else {
    return s;
  }
}

/// Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
// effects: (!io !fs)
[[nodiscard]] std::tuple<AlVal, AlVal> xar_st_collect(auto i, auto n, auto td, auto rmap, auto all_ok, auto nskip) {
  if (i > n) {
    return std::make_tuple(all_ok, nskip);
  } else {
    const auto m = al_get(rmap, i);
    const auto subd = al_cat(td, "/c_", al_str(i));
    const auto skp = xar_skip_count(subd);
    if (al_is_null(m)) {
      (void)(al_print(al_cat("[FAIL] self-test case ", al_str(i), " missing result")));
      return xar_st_collect(al_fx_add(i, int64_t{1}), n, td, rmap, nullptr, al_fx_add(nskip, skp));
    } else {
      const auto rc = al_at_c<3>(m);
      const auto out = al_at_c<4>(m);
      const auto err = al_at_c<5>(m);
      if (al_len(out) > int64_t{0}) {
        (void)(al_print(xar_strip_nl1(out)));
      }
      if (al_len(err) > int64_t{0}) {
        (void)(al_print(xar_strip_nl1(err)));
      }
      if ((!(rc == int64_t{0})) && (al_len(out) == int64_t{0}) && (al_len(err) == int64_t{0})) {
        (void)(al_print(al_cat("[FAIL] self-test case ", al_str(i), " exited rc=", al_str(rc))));
      }
      return xar_st_collect(
        al_fx_add(i, int64_t{1}),
        n,
        td,
        rmap,
        al_and(all_ok, [&]() -> AlVal { return (rc == int64_t{0}); }),
        al_fx_add(nskip, skp)
      );
    }
  }
}

/// Final verdict line: `ALL PASSED` only with zero skips, `PASSED WITH N SKIP(S)` when optional tools were absent,
/// else `FAILED`; skipped checks are never folded into the pass count.
[[nodiscard]] AlVal xar_st_verdict(auto all_ok, auto nskip) {
  if (!al_truthy(all_ok)) {
    return "FAILED";
  } else if (nskip == int64_t{0}) {
    return "ALL PASSED";
  } else {
    return al_cat("PASSED WITH ", al_str(nskip), ((nskip == int64_t{1}) ? " SKIP" : " SKIPS"));
  }
}

/// Orchestrate all 52 `--self-test` pool cases on 6 `--st-case` workers, merge the root and per-case skip logs,
/// print the summary and elapsed time, clean up the temp dir, and return exit code 0 (no failures) or 1.
// effects: (!io !fs !exec !actors !try)
[[nodiscard]] AlVal xar_run_self_test() {
  const auto td = xar_make_temp_dir();
  if (al_is_null(td)) {
    (void)(xar_preflight());
    (void)(xar_st_report("mktemp-dir", nullptr, "failed to create private temp dir"));
    return int64_t{1};
  } else {
    [[maybe_unused]] const auto _pf = xar_preflight_td(td);
    const auto t0 = al_sys_time_ns();
    const auto argv0 = al_head(al_sys_argv());
    const auto self_exe = al_if((al_is_str(argv0) && (al_string_find(argv0, "/", int64_t{0}) >= int64_t{0})), [&]() { return argv0; }, [&]() { return "/proc/self/exe"; });
    const auto order = al_list(
      int64_t{52},
      int64_t{51},
      int64_t{50},
      int64_t{15},
      int64_t{46},
      int64_t{49},
      int64_t{45},
      int64_t{41},
      int64_t{40},
      int64_t{42},
      int64_t{43},
      int64_t{44},
      int64_t{38},
      int64_t{39},
      int64_t{37},
      int64_t{35},
      int64_t{36},
      int64_t{48},
      int64_t{47},
      int64_t{32},
      int64_t{33},
      int64_t{34},
      int64_t{6},
      int64_t{10},
      int64_t{12},
      int64_t{16},
      int64_t{21},
      int64_t{22},
      int64_t{28},
      int64_t{29},
      int64_t{30},
      int64_t{31},
      int64_t{3},
      int64_t{2},
      int64_t{20},
      int64_t{14},
      int64_t{8},
      int64_t{9},
      int64_t{4},
      int64_t{19},
      int64_t{1},
      int64_t{7},
      int64_t{13},
      int64_t{17},
      int64_t{18},
      int64_t{23},
      int64_t{24},
      int64_t{25},
      int64_t{26},
      int64_t{27},
      int64_t{5},
      int64_t{11}
    );
    const auto pids = xar_st_spawn_workers(al_self(), self_exe, td, int64_t{6}, nullptr);
    const auto [rem, pend, active] = xar_st_dispatch_init(pids, order, int64_t{0}, AlMap{});
    const auto rmap = xar_st_pool_loop(rem, pend, int64_t{6}, AlMap{}, active);
    const auto [all_ok, nskip0] = xar_st_collect(int64_t{1}, int64_t{52}, td, rmap, true, int64_t{0});
    const auto ms = xar_format_ms((al_sys_time_ns() - t0));
    const auto nskip = al_fx_add(nskip0, xar_skip_count(td));
    (void)(al_print(al_cat("SUMMARY: ", (al_truthy(all_ok) ? "all checks PASS" : "FAIL present"), "; SKIP=", al_str(nskip), " optional-tool checks skipped (not counted as PASS)")));
    (void)(xar_rm_temp_dir(td));
    (void)(al_print(al_cat("SELF-TEST ", xar_st_verdict(all_ok, nskip), " in ", ms, " ms")));
    if (al_truthy(all_ok)) {
      return int64_t{0};
    } else {
      return int64_t{1};
    }
  }
}

