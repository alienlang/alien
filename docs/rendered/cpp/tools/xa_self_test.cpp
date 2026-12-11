// [Alien pure view (cpp) | 53 fns, 0 structs | 24 effectful]
// effects: sys-exec=7, spawn=1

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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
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
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
inline AlVal al_unquote_splice(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline AlVal al_print(const AlVal&) { return nullptr; }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline int64_t al_sys_time_ns() { return 0; }
inline std::vector<std::string> al_sys_argv() { return {}; }
inline AlPid<> al_self() { return 0; }
template <typename... Args> inline AlPid<> al_spawn(Args&&...) { return 0; }
inline AlVal al_send(const AlVal&, const AlVal&) { return nullptr; }
inline AlVal al_monitor(const AlVal&) { return nullptr; }

[[nodiscard]] AlVal xat_aggregate_buckets(auto idx, auto specs, auto td, auto res_map, auto npass, auto fails_rev, auto nws, auto nps);

/// Strict --only parsing: decimal digits only, 1-2 chars, and < total phases (24).
/// Check that a CLI argument string consists solely of ASCII decimal digits.
[[nodiscard]] AlVal xat_all_digits(auto s, auto idx, auto n) {
  if (idx >= n) {
    return true;
  } else if ((al_at(s, idx) >= int64_t{48}) && (al_at(s, idx) <= int64_t{57})) {
    return xat_all_digits(s, al_fx_add(idx, int64_t{1}), n);
  } else {
    return nullptr;
  }
}

/// Validate and store `--only N` (strictly 0..23).
[[nodiscard]] AlVal xat_parse_only(auto cfg, auto v) {
  if ((al_len(v) > int64_t{0}) &&
    (al_len(v) <= int64_t{2}) &&
    al_truthy(xat_all_digits(v, int64_t{0}, al_len(v))) &&
    (al_int(v) < int64_t{24})) {
    return al_put(cfg, "only", al_int(v));
  } else {
    return al_put(cfg, "bad-arg", al_cat("--only expects a phase number 0..23, got '", xat_trunc(v, int64_t{40}), "'"));
  }
}

/// Validate and store `--jobs N` (strictly 1..64).
[[nodiscard]] AlVal xat_parse_jobs(auto cfg, auto v) {
  if ((al_len(v) > int64_t{0}) &&
    (al_len(v) <= int64_t{2}) &&
    al_truthy(xat_all_digits(v, int64_t{0}, al_len(v)))) {
    const auto n = al_int(v);
    if ((n >= int64_t{1}) && (n <= int64_t{64})) {
      return al_put(cfg, "jobs", n);
    } else {
      return al_put(cfg, "bad-arg", al_cat("--jobs expects an integer 1..64, got '", xat_trunc(v, int64_t{40}), "'"));
    }
  } else {
    return al_put(cfg, "bad-arg", al_cat("--jobs expects an integer 1..64, got '", xat_trunc(v, int64_t{40}), "'"));
  }
}

/// Check integer membership in a phase-number list (for duplicate detection and Phase 6 cookie checks).
[[nodiscard]] AlVal xat_int_in_list(auto x, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (x == al_head(xs)) {
    return true;
  } else {
    return xat_int_in_list(x, al_tail(xs));
  }
}

/// Parse a comma-separated `--phases` list, rejecting out-of-range or duplicate phase numbers.
[[nodiscard]] AlVal xat_parse_phases_loop(auto s, auto acc) {
  const auto c = al_string_find(s, ",", int64_t{0});
  const auto tok = al_if((c < int64_t{0}), [&]() { return s; }, [&]() { return al_sub(s, int64_t{0}, c); });
  if (!((al_len(tok) > int64_t{0}) &&
    (al_len(tok) <= int64_t{2}) &&
    al_truthy(xat_all_digits(tok, int64_t{0}, al_len(tok))) &&
    (al_int(tok) < int64_t{24}))) {
    return al_cons(al_cat("--phases expects comma-separated numbers 0..23, got '", xat_trunc(s, int64_t{40}), "'"), nullptr);
  } else {
    const auto p = al_int(tok);
    if (al_truthy(xat_int_in_list(p, acc))) {
      return al_cons(al_cat("--phases contains duplicate phase ", al_str(p)), nullptr);
    } else if (c < int64_t{0}) {
      return al_cons(nullptr, al_reverse(al_cons(p, acc)));
    } else {
      return xat_parse_phases_loop(al_sub(s, al_fx_add(c, int64_t{1}), al_len(s)), al_cons(p, acc));
    }
  }
}

/// Parse `--phases LIST` into the config map or record a `bad-arg` usage error.
[[nodiscard]] AlVal xat_parse_phases(auto cfg, auto v) {
  const auto res = xat_parse_phases_loop(v, nullptr);
  if (!al_is_null(al_head(res))) {
    return al_put(cfg, "bad-arg", al_head(res));
  } else {
    return al_put(cfg, "phases", al_tail(res));
  }
}

/// Parse all CLI flags (`--dir`, `--compiler`, `--eval`, `--linker`, `--cli`, `--only`, `--phases`, `--jobs`, `--worker`, etc.).
[[nodiscard]] AlVal xat_parse_args_loop(auto args, auto cfg) {
  if (al_is_null(args) || al_truthy(al_get(cfg, "bad-arg"))) {
    return cfg;
  } else {
    const auto a = al_head(args);
    const auto rem = al_tail(args);
    if (al_truthy(al_member(a, al_list(
        "--dir",
        "--compiler",
        "--eval",
        "--linker",
        "--cli",
        "--only",
        "--phases",
        "--jobs",
        "--skip-out",
        "--summary-out",
        "--work-dir",
        "--regress-dir"
      ))) &&
      (al_is_null(rem) ||
        al_equal(al_head(rem), "") ||
        al_truthy(xat_startswith(al_head(rem), "--")) ||
        al_equal(al_head(rem), "-h"))) {
      return al_put(cfg, "bad-arg", al_cat("missing value for ", a));
    } else if (al_equal(a, "--dir") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "dir", al_head(rem)));
    } else if (al_equal(a, "--compiler") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "compiler", al_head(rem)));
    } else if (al_equal(a, "--eval") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "eval", al_head(rem)));
    } else if (al_equal(a, "--linker") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "linker", al_head(rem)));
    } else if (al_equal(a, "--cli") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "cli", al_head(rem)));
    } else if (al_equal(a, "--only") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), xat_parse_only(cfg, al_head(rem)));
    } else if (al_equal(a, "--jobs") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), xat_parse_jobs(cfg, al_head(rem)));
    } else if (al_equal(a, "--phases") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), xat_parse_phases(cfg, al_head(rem)));
    } else if (al_equal(a, "--worker")) {
      return xat_parse_args_loop(rem, al_put(cfg, "worker", true));
    } else if (al_equal(a, "--skip-bootstrap")) {
      return xat_parse_args_loop(rem, al_put(cfg, "skip-bootstrap", true));
    } else if (al_equal(a, "--skip-out") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "skip-out", al_head(rem)));
    } else if (al_equal(a, "--summary-out") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "summary-out", al_head(rem)));
    } else if (al_equal(a, "--work-dir") && al_is_pair(rem)) {
      return xat_parse_args_loop(
        al_tail(rem),
        al_if(((al_len(al_head(rem)) > int64_t{1}) && (al_at_c<0>(al_head(rem)) == int64_t{47})), [&]() { return al_put(cfg, "work-dir", al_head(rem)); }, [&]() { return al_put(cfg, "bad-arg", al_cat("--work-dir expects an absolute path, got '", xat_trunc(al_head(rem), int64_t{60}), "'")); })
      );
    } else if (al_equal(a, "--regress-dir") && al_is_pair(rem)) {
      return xat_parse_args_loop(al_tail(rem), al_put(cfg, "regress-dir", al_head(rem)));
    } else if (al_equal(a, "--help") || al_equal(a, "-h")) {
      return xat_parse_args_loop(rem, al_put(cfg, "help", true));
    } else {
      return xat_parse_args_loop(
        rem,
        al_put(cfg, "bad-arg", al_cat("unknown or incomplete argument '", xat_trunc(a, int64_t{60}), "'"))
      );
    }
  }
}

/// Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`.
[[nodiscard]] AlVal xat_parse_args(auto args) {
  const auto cfg = xat_parse_args_loop(args, xat_default_cfg());
  if (!(al_is_null(al_get(cfg, "bad-arg")))) {
    return cfg;
  } else if ((al_get(cfg, "only") >= int64_t{0}) && (!(al_is_null(al_get(cfg, "phases"))))) {
    return al_put(cfg, "bad-arg", "--only and --phases cannot be combined");
  } else if ((!(al_is_null(al_get(cfg, "skip-bootstrap")))) && (al_get(cfg, "only") == int64_t{2})) {
    return al_put(cfg, "bad-arg", "--skip-bootstrap cannot be combined with --only 2");
  } else {
    return cfg;
  }
}

/// Create a private 0700 run directory under the requested parent or the system temp root.
// effects: !exec
[[nodiscard]] AlVal xat_mktemp_dir(auto parent) {
  const auto ex = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    al_cat("PATH=/usr/bin:/bin; umask 077; d=$1; ", "if [ -n \"$d\" ]; then mkdir -p \"$d\" || exit 1; else d=${TMPDIR:-/tmp}; fi; ", "case $d in /*) ;; *) d=$PWD/$d ;; esac; mktemp -d \"$d/xa_self_test.XXXXXXXX\""),
    "sh",
    parent
  ), "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto td = xat_rstrip_nl(al_nth(int64_t{1}, ex));
  if ((rc == int64_t{0}) && (al_len(td) > int64_t{0}) && (al_at_c<0>(td) == int64_t{47})) {
    return al_cons(true, td);
  } else {
    return al_cons(nullptr, al_cat("Could not create private temp dir: ", xat_trim(al_nth(int64_t{2}, ex))));
  }
}

/// Run the native phase subset and mark Linux-only or otherwise unported coverage separately.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_darwin_phase(auto n, auto cfg, auto td) {
  const auto phase = al_str(n);
  const auto label = al_cat("Phase ", phase, ": Linux ELF/kernel or unported fixtures");
  (void)(append_file(xat_path_join(td, "skips.log"), al_cat("Darwin|", label, "\n")));
  if (!(al_truthy(xat_int_in_list(
    n,
    al_list(
      int64_t{1},
      int64_t{6},
      int64_t{7},
      int64_t{8},
      int64_t{9},
      int64_t{17},
      int64_t{18},
      int64_t{19},
      int64_t{21}
    )
  )))) {
    return al_sym("xat-skipped");
  } else {
    const auto root = xat_sl_root(al_get(cfg, "dir"));
    const auto cwd = sys_getcwd();
    const auto r = al_sys_exec(al_list(
      "/bin/sh",
      "-c",
      "cd \"$1\" || exit; shift; exec \"$@\"",
      "sh",
      root,
      "build/alien-run",
      "--lib-dir",
      "lib",
      "tests/multi_target/darwin_portable_test.aln",
      "--",
      phase,
      td,
      xat_dm_abs(al_get(cfg, "compiler"), cwd),
      xat_dm_abs(al_get(cfg, "eval"), cwd),
      xat_dm_abs(al_get(cfg, "cli"), cwd)
    ), "");
    if (al_equal(al_head(al_tail(r)), "")) {
      (void)(nullptr);
    } else {
      (void)(al_print(xat_rstrip_nl(al_head(al_tail(r)))));
    }
    if (al_head(r) == int64_t{0}) {
      return nullptr;
    } else {
      return al_cat("Darwin Phase ", phase, " failed (rc=", al_str(al_head(r)), "): ", al_nth(int64_t{2}, r));
    }
  }
}

/// Dispatch phase index 0..23, using the native Mach-O subset instead of executing Linux ELF fixtures on Darwin.
// effects: (!io !fs !net !exec !actors !try)
[[nodiscard]] std::tuple<AlVal, AlVal> xat_run_phase_n(auto n, auto cfg, auto td, auto pexp) {
  if (n == int64_t{0}) {
    return std::make_tuple(xat_run_phase0(cfg), pexp);
  } else if (al_truthy(al_get(cfg, "darwin"))) {
    return std::make_tuple(xat_darwin_phase(n, cfg, td), pexp);
  } else if (n == int64_t{1}) {
    return xat_run_phase1(cfg, td);
  } else if (n == int64_t{2}) {
    return std::make_tuple(xat_run_phase2(cfg, td), pexp);
  } else if (n == int64_t{3}) {
    if (al_equal(pexp, "")) {
      return std::make_tuple([&]() -> AlVal {
        (void)(xat_skip("Phase 1 parity result", "Phase 3 (depends on a passing Phase 1)", td));
        return al_sym("xat-skipped");
      }(), pexp);
    } else {
      return std::make_tuple(xat_run_phase3(cfg, td, pexp), pexp);
    }
  } else if (n == int64_t{4}) {
    return std::make_tuple(xat_run_phase4(cfg, td), pexp);
  } else if (n == int64_t{5}) {
    return std::make_tuple(xat_run_phase5(cfg, td), pexp);
  } else if (n == int64_t{6}) {
    return std::make_tuple(xat_run_phase6(cfg, td), pexp);
  } else if (n == int64_t{7}) {
    return std::make_tuple(xat_run_phase7(cfg, td), pexp);
  } else if (n == int64_t{8}) {
    return std::make_tuple(xat_run_phase8(cfg, td), pexp);
  } else if (n == int64_t{9}) {
    return std::make_tuple(xat_run_phase9(cfg, td), pexp);
  } else if (n == int64_t{10}) {
    return std::make_tuple(xat_run_phase10(cfg, td), pexp);
  } else if (n == int64_t{11}) {
    return std::make_tuple(xat_run_phase11(cfg, td), pexp);
  } else if (n == int64_t{12}) {
    return std::make_tuple(xat_run_phase12(cfg, td), pexp);
  } else if (n == int64_t{13}) {
    return std::make_tuple(xat_run_phase13(cfg, td), pexp);
  } else if (n == int64_t{14}) {
    return std::make_tuple(xat_run_phase14(cfg, td), pexp);
  } else if (n == int64_t{15}) {
    return std::make_tuple(xat_run_phase15(cfg, td), pexp);
  } else if (n == int64_t{16}) {
    return std::make_tuple(xat_run_phase16(cfg, td), pexp);
  } else if (n == int64_t{17}) {
    return std::make_tuple(xat_run_phase17(cfg, td), pexp);
  } else if (n == int64_t{18}) {
    return std::make_tuple(xat_run_phase18(cfg, td), pexp);
  } else if (n == int64_t{19}) {
    return std::make_tuple(xat_run_phase19(cfg, td), pexp);
  } else if (n == int64_t{20}) {
    return std::make_tuple(xat_run_phase20(cfg, td), pexp);
  } else if (n == int64_t{21}) {
    return std::make_tuple(xat_run_phase21(cfg, td), pexp);
  } else if (n == int64_t{22}) {
    return std::make_tuple(xat_run_sec_toolchain(cfg, td), pexp);
  } else {
    return std::make_tuple(xat_run_regress(cfg, td), pexp);
  }
}

/// Return the total number of self-test phases (24: Phases 0..23).
[[nodiscard]] AlVal xat_total_phases() {
  return int64_t{24};
}

/// Return the ordered list of all phase numbers `0..23`.
[[nodiscard]] AlVal xat_all_phase_nums() {
  return al_list(
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7},
    int64_t{8},
    int64_t{9},
    int64_t{10},
    int64_t{11},
    int64_t{12},
    int64_t{13},
    int64_t{14},
    int64_t{15},
    int64_t{16},
    int64_t{17},
    int64_t{18},
    int64_t{19},
    int64_t{20},
    int64_t{21},
    int64_t{22},
    int64_t{23}
  );
}

/// Ensure phase 1 produces its parity data before phase 3 when both are requested.
[[nodiscard]] AlVal xat_order_phase_deps(auto phases, auto defer_3) {
  if (al_is_null(phases)) {
    return nullptr;
  } else if (al_head(phases) == int64_t{1}) {
    if (al_truthy(defer_3)) {
      return al_cons(int64_t{1}, al_cons(int64_t{3}, al_tail(phases)));
    } else {
      return phases;
    }
  } else if ((al_head(phases) == int64_t{3}) && al_truthy(xat_int_in_list(int64_t{1}, al_tail(phases)))) {
    return xat_order_phase_deps(al_tail(phases), true);
  } else {
    return al_cons(al_head(phases), xat_order_phase_deps(al_tail(phases), defer_3));
  }
}

/// Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
[[nodiscard]] AlVal xat_selected_phases(auto cfg) {
  if (al_get(cfg, "only") >= int64_t{0}) {
    return al_list(al_get(cfg, "only"));
  } else if (!(al_is_null(al_get(cfg, "phases")))) {
    return xat_order_phase_deps(al_get(cfg, "phases"), nullptr);
  } else {
    return xat_all_phase_nums();
  }
}

/// Pretty-print each `tool|label` record from `skips.log` in the final test summary (tool "=": a forwarded child skip,
/// printed verbatim).
// effects: (!io)
[[nodiscard]] AlVal xat_print_skips_loop(auto s, auto idx, auto n) {
  if (idx >= n) {
    return nullptr;
  } else {
    const auto nl = al_string_find(s, "\n", idx);
    const auto end = al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return nl; });
    const auto line = al_sub(s, idx, end);
    const auto bar = al_string_find(line, "|", int64_t{0});
    if (bar < int64_t{0}) {
      (void)(nullptr);
    } else {
      const auto tool = al_sub(line, int64_t{0}, bar);
      const auto label = al_sub(line, al_fx_add(bar, int64_t{1}), al_len(line));
      (void)(al_print(al_cat("  [SKIP] ", label, [&]() -> AlVal {
        if (al_equal(tool, "Darwin")) {
          return " on Darwin";
        } else if (al_equal(tool, "=")) {
          return "";
        } else {
          return al_cat(": ", tool, " not found");
        }
      }())));
    }
    return xat_print_skips_loop(s, al_fx_add(end, int64_t{1}), n);
  }
}

/// Runs selected phases sequentially, threading Phase 1 parity output into Phase 3.
/// A phase that returns the symbol xat-skipped (never a list/string, which are failure values) executed nothing: it counts as SKIPPED, never as passed.
/// A passing phase during which skips.log grew counts as passed-with-skips.
/// Returns (list npass fail-list nphase-with-skips nphase-skipped).
/// Count the total number of `[SKIP]` entries logged so far in a temp directory.
// effects: !fs
[[nodiscard]] AlVal xat_skip_count(auto td) {
  const auto sk = xat_read_skips(td);
  return xat_count_lines_loop(sk, int64_t{0}, al_len(sk), int64_t{0});
}

/// Execute a selected list of phases sequentially, threading Phase 1 parity output into Phase 3 and tracking skips/failures.
// effects: (!io !fs !net !exec !actors !try)
[[nodiscard]] AlVal xat_run_phase_list(auto phases, auto cfg, auto td, auto pexp, auto npass, auto fails, auto nws, auto nps) {
  if (al_is_null(phases)) {
    return al_list(npass, al_reverse(fails), nws, nps);
  } else {
    const auto n = al_head(phases);
    const auto sk0 = xat_skip_count(td);
    const auto [e, pe2] = [&]() -> std::tuple<AlVal, AlVal> {
      if ((n == int64_t{2}) && (!(al_is_null(al_get(cfg, "skip-bootstrap"))))) {
        (void)(xat_skip("=", "Phase 2: omitted via --skip-bootstrap", td));
        return std::make_tuple(al_sym("xat-skipped"), pexp);
      } else {
        return xat_run_phase_n(n, cfg, td, pexp);
      }
    }();
    const auto pexp2 = al_if((n == int64_t{1}), [&]() { return pe2; }, [&]() { return pexp; });
    if (al_is_null(e)) {
      return xat_run_phase_list(
        al_tail(phases),
        cfg,
        td,
        pexp2,
        al_fx_add(npass, int64_t{1}),
        fails,
        al_if((xat_skip_count(td) > sk0), [&]() { return al_fx_add(nws, int64_t{1}); }, [&]() { return nws; }),
        nps
      );
    } else if (al_eq(e, al_sym("xat-skipped"))) {
      (void)(al_print(al_cat("  [SKIP] Phase ", al_str(n), " executed nothing")));
      return xat_run_phase_list(
        al_tail(phases),
        cfg,
        td,
        pexp2,
        npass,
        fails,
        nws,
        al_fx_add(nps, int64_t{1})
      );
    } else {
      (void)(al_print(al_cat("  [FAIL] ", e)));
      return xat_run_phase_list(al_tail(phases), cfg, td, pexp2, npass, al_cons(e, fails), nws, nps);
    }
  }
}

/// Print each accumulated failure message under the final `Failed phases:` summary.
// effects: !io
[[nodiscard]] AlVal xat_print_fails(auto fails) {
  if (al_is_null(fails)) {
    return nullptr;
  } else {
    (void)(al_print(al_cat("  [FAIL] ", al_head(fails))));
    return xat_print_fails(al_tail(fails));
  }
}

/// Replace newlines with spaces so multi-line failure diagnostics fit one line per entry in worker summary files.
[[nodiscard]] AlVal xat_flatten_str_loop(auto s, auto idx, auto n, auto acc) {
  if (idx >= n) {
    return al_string_join(al_reverse(acc), " ");
  } else {
    const auto nl = al_string_find(s, "\n", idx);
    if (nl < int64_t{0}) {
      return al_string_join(al_reverse(al_cons(al_sub(s, idx, n), acc)), " ");
    } else {
      return xat_flatten_str_loop(s, al_fx_add(nl, int64_t{1}), n, al_cons(al_sub(s, idx, nl), acc));
    }
  }
}

/// Remove CR bytes before flattening a failure string for single-line summary serialization.
[[nodiscard]] AlVal xat_strip_cr_loop(auto s, auto idx, auto n, auto acc) {
  if (idx >= n) {
    return al_string_join(al_reverse(acc), "");
  } else {
    const auto cr = al_string_find(s, "\r", idx);
    if (cr < int64_t{0}) {
      return al_string_join(al_reverse(al_cons(al_sub(s, idx, n), acc)), "");
    } else {
      return xat_strip_cr_loop(s, al_fx_add(cr, int64_t{1}), n, al_cons(al_sub(s, idx, cr), acc));
    }
  }
}

/// Normalize a failure message to a single non-empty trimmed line for worker summary handoff.
[[nodiscard]] AlVal xat_flatten_fail(auto s) {
  const auto s2 = xat_strip_cr_loop(s, int64_t{0}, al_len(s), nullptr);
  const auto flat = xat_trim(xat_flatten_str_loop(s2, int64_t{0}, al_len(s2), nullptr));
  if (al_equal(flat, "")) {
    return "(empty failure)";
  } else {
    return flat;
  }
}

/// Flatten every failure string in a list for writing to `--summary-out`.
[[nodiscard]] AlVal xat_map_flatten_fails(auto fails, auto acc) {
  if (al_is_null(fails)) {
    return al_reverse(acc);
  } else {
    return xat_map_flatten_fails(al_tail(fails), al_cons(xat_flatten_fail(al_head(fails)), acc));
  }
}

/// Persist a parallel phase worker's skips and pass/skip/fail summary to `--skip-out` and `--summary-out`.
// effects: !fs
[[nodiscard]] AlVal xat_write_worker_outs(auto cfg, auto skips, auto npass, auto nws, auto nps, auto fails) {
  const auto skip_out = al_get(cfg, "skip-out");
  const auto sum_out = al_get(cfg, "summary-out");
  if ((!al_is_null(skip_out)) && (!(al_equal(skip_out, "")))) {
    (void)(al_write_file(skip_out, skips));
  }
  if ((!al_is_null(sum_out)) && (!(al_equal(sum_out, "")))) {
    const auto hdr = al_list(al_str(npass), al_str(nws), al_str(nps));
    const auto lines = xat_append_list(hdr, xat_map_flatten_fails(fails, nullptr));
    return al_write_file(sum_out, al_cat(al_string_join(lines, "\n"), "\n"));
  } else {
    return nullptr;
  }
}

/// Write worker outputs or print the top-level summary banner, clean up the temp dir, and return exit code 0 or 1.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_cleanup_and_finish_cfg(auto cfg, auto td, auto t0, auto res) {
  const auto skips = xat_read_skips(td);
  const auto nskip = xat_count_lines_loop(skips, int64_t{0}, al_len(skips), int64_t{0});
  const auto npass = al_head(res);
  const auto fails = al_head(al_tail(res));
  const auto nws = al_nth(int64_t{2}, res);
  const auto nps = al_nth(int64_t{3}, res);
  const auto nfail = xat_list_len(fails);
  const auto tot_ms = xat_ms_since(t0);
  const auto worker_p = (!(al_is_null(al_get(cfg, "worker"))));
  (void)(xat_write_worker_outs(cfg, skips, npass, nws, nps, fails));
  if (!al_truthy(worker_p)) {
    (void)(al_print(al_cat("=== SUMMARY: PASS=", al_str(al_fx_sub(npass, nws)), " PASS-WITH-SKIPS=", al_str(nws), " SKIPPED-PHASES=", al_str(nps), " FAIL=", al_str(nfail), " SKIP=", al_str(nskip), " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ===")));
    if (nskip > int64_t{0}) {
      (void)(al_print("Skipped checks (NOT counted as PASS):"));
      (void)(xat_print_skips_loop(skips, int64_t{0}, al_len(skips)));
    }
    if (nfail > int64_t{0}) {
      (void)(al_print("Failed phases:"));
      (void)(xat_print_fails(fails));
    }
  }
  (void)(xat_dm_kill_leftovers(td));
  (void)(al_sys_exec(al_list("/bin/rm", "-rf", "--", td), ""));
  if (al_fx_add(npass, nfail) == int64_t{0}) {
    if (!al_truthy(worker_p)) {
      (void)(al_print(((nps > int64_t{0}) ? "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)" : "FAILED: zero phases executed (nothing was verified)")));
    }
    return int64_t{1};
  } else if (nfail == int64_t{0}) {
    if (!al_truthy(worker_p)) {
      if ((nskip > int64_t{0}) || (nps > int64_t{0})) {
        (void)(al_print(al_cat("PASSED WITH ", al_str(nskip), " SKIPPED CHECKS: ", al_str(al_fx_sub(npass, nws)), " phases fully passed, ", al_str(nws), " passed with skipped sub-checks, ", al_str(nps), " phases skipped entirely (see [SKIP] lines; skipped checks are NOT verified) (", al_str(tot_ms), " ms total)")));
      } else {
        (void)(al_print(al_cat("ALL ", al_str(npass), " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (", al_str(tot_ms), " ms total, 0 optional-tool checks SKIPPED)!")));
      }
    }
    return int64_t{0};
  } else {
    if (!al_truthy(worker_p)) {
      (void)(al_print(al_cat("FAILED: ", al_str(nfail), " phase(s) after ", al_str(tot_ms), " ms")));
    }
    return int64_t{1};
  }
}

/// Convenience wrapper around `xat-cleanup-and-finish-cfg` using default configuration.
// effects: (!io !fs !exec)
[[nodiscard]] AlVal xat_cleanup_and_finish(auto td, auto t0, auto res) {
  return xat_cleanup_and_finish_cfg(xat_default_cfg(), td, t0, res);
}

/// Assemble the shared path flags forwarded to every parallel `--worker` child process.
[[nodiscard]] AlVal xat_build_worker_base_args(auto cfg) {
  const auto base = al_list(
    "--dir",
    al_get(cfg, "dir"),
    "--compiler",
    al_get(cfg, "compiler"),
    "--eval",
    al_get(cfg, "eval"),
    "--linker",
    al_get(cfg, "linker"),
    "--cli",
    al_get(cfg, "cli"),
    "--regress-dir",
    al_get(cfg, "regress-dir")
  );
  return base;
}

/// Canonical indices 0..21 correspond to Phases 0..22 display order:
/// 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
/// Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
/// Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
[[nodiscard]] AlVal xat_lpt_phase_buckets() {
  return al_list(
    std::vector<AlVal>{al_sym("phase"), int64_t{5}, "6"},
    std::vector<AlVal>{al_sym("phase"), int64_t{16}, "17"},
    std::vector<AlVal>{al_sym("phase"), int64_t{17}, "18"},
    std::vector<AlVal>{al_sym("phase"), int64_t{20}, "21"},
    std::vector<AlVal>{al_sym("phase"), int64_t{2}, "2"},
    std::vector<AlVal>{al_sym("phase"), int64_t{21}, "22"},
    std::vector<AlVal>{al_sym("phase"), int64_t{14}, "15"},
    std::vector<AlVal>{al_sym("phase"), int64_t{12}, "13"},
    std::vector<AlVal>{al_sym("phase"), int64_t{4}, "5"},
    std::vector<AlVal>{al_sym("phase"), int64_t{10}, "11"},
    std::vector<AlVal>{al_sym("phase"), int64_t{11}, "12"},
    std::vector<AlVal>{al_sym("phase"), int64_t{8}, "9"},
    std::vector<AlVal>{al_sym("phase"), int64_t{18}, "19"},
    std::vector<AlVal>{al_sym("phase"), int64_t{9}, "10"},
    std::vector<AlVal>{al_sym("phase"), int64_t{13}, "14"},
    std::vector<AlVal>{al_sym("phase"), int64_t{0}, "0"},
    std::vector<AlVal>{al_sym("phase"), int64_t{15}, "16"},
    std::vector<AlVal>{al_sym("phase"), int64_t{19}, "20"},
    std::vector<AlVal>{al_sym("phase"), int64_t{3}, "4"},
    std::vector<AlVal>{al_sym("phase"), int64_t{1}, "1,3"},
    std::vector<AlVal>{al_sym("phase"), int64_t{6}, "7"},
    std::vector<AlVal>{al_sym("phase"), int64_t{7}, "8"}
  );
}

/// Filter Phase 2 bucket out of LPT list when --skip-bootstrap is set.
[[nodiscard]] AlVal xat_filter_lpt_buckets(auto buckets, auto skip_boot) {
  if (al_is_null(buckets)) {
    return nullptr;
  } else if (al_truthy(skip_boot) && al_equal(al_at_c<2>(al_head(buckets)), "2")) {
    return xat_filter_lpt_buckets(al_tail(buckets), skip_boot);
  } else {
    return al_cons(al_head(buckets), xat_filter_lpt_buckets(al_tail(buckets), skip_boot));
  }
}

/// Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
[[nodiscard]] AlVal xat_canonical_specs_22() {
  return al_list(
    "0",
    "1,3",
    "2",
    "4",
    "5",
    "6",
    "7",
    "8",
    "9",
    "10",
    "11",
    "12",
    "13",
    "14",
    "15",
    "16",
    "17",
    "18",
    "19",
    "20",
    "21",
    "22"
  );
}

/// Unified worker actor: handles both Phase 0..22 subprocess buckets and Phase 23 regress units
/// in the same pool of `jobs` workers so zero cores sit idle on the tail!
// effects: (!actors !fs !net !exec !try)
[[nodiscard]] AlVal xat_unified_worker(auto parent, auto wid, auto self_exe, auto base_args, auto comp, auto eval_bin, auto qemu, auto td, auto dm, auto dm_tried) {
  const auto job = al_recv();
  if (al_is_null(job)) {
    (void)(xat_dm_stop(dm));
    return nullptr;
  } else if (al_eq(al_at_c<0>(job), al_sym("phase"))) {
    const auto idx = al_at_c<1>(job);
    const auto spec = al_at_c<2>(job);
    const auto skip_p = al_cat(td, "/w_", al_str(idx), ".skips");
    const auto sum_p = al_cat(td, "/w_", al_str(idx), ".sum");
    const auto w_args = al_list(
      "--phases",
      spec,
      "--jobs",
      "1",
      "--worker",
      "--work-dir",
      al_cat(td, "/c_", al_str(idx)),
      "--skip-out",
      skip_p,
      "--summary-out",
      sum_p
    );
    const auto argv = al_cons(self_exe, xat_append_list(base_args, w_args));
    const auto tr = al_try([=]() -> AlVal {
      return al_sys_exec(argv, "");
    });
    const auto res = al_if((al_is_vec(tr) && al_eq(al_at_c<0>(tr), al_sym("ok"))), [&]() { return al_at_c<1>(tr); }, [&]() { return al_list(int64_t{-1}, "", al_cat("phase worker exception: ", al_str(al_at_c<1>(tr)))); });
    (void)(al_send(parent, std::vector<AlVal>{
      al_sym("ph-ok"),
      al_self(),
      idx,
      spec,
      al_head(res),
      al_head(al_tail(res)),
      al_nth(int64_t{2}, res),
    }));
    return xat_unified_worker(
      parent,
      wid,
      self_exe,
      base_args,
      comp,
      eval_bin,
      qemu,
      td,
      dm,
      dm_tried
    );
  } else {
    const auto need_dm = al_and(
      al_is_null(dm),
      [&]() -> AlVal {
        return al_and((!al_truthy(dm_tried)), [&]() -> AlVal { return xat_rg_unit_needs_dm_p(job); });
      }
    );
    const auto dm2 = al_if(al_truthy(need_dm), [&]() { return xat_dm_start(comp, td, al_cat("u", al_str(wid))); }, [&]() { return dm; });
    const auto tried2 = al_if(al_truthy(need_dm), [&]() { return true; }, [&]() { return dm_tried; });
    const auto name = al_at_c<3>(job);
    const auto tr = al_try([=]() -> AlVal {
      return xat_rg_exec_unit(dm2, comp, eval_bin, qemu, td, job);
    });
    const auto ok_p = (al_is_vec(tr) && al_eq(al_at_c<0>(tr), al_sym("ok")));
    const auto pairs = [&]() -> AlVal {
      if (al_truthy(ok_p)) {
        return al_head(al_at_c<1>(tr));
      } else {
        return xat_rg_unit_fail_pairs(
          job,
          al_cat("regress ", name, ": worker exception: ", al_str(al_at_c<1>(tr)))
        );
      }
    }();
    const auto dm3 = [&]() -> AlVal {
      if (al_truthy(ok_p) && al_truthy(al_tail(al_at_c<1>(tr)))) {
        return dm2;
      } else {
        if (!al_truthy(ok_p)) {
          (void)(xat_dm_stop(dm2));
        }
        return nullptr;
      }
    }();
    (void)(al_send(parent, std::vector<AlVal>{al_sym("rg-ok"), al_self(), name, pairs}));
    return xat_unified_worker(
      parent,
      wid,
      self_exe,
      base_args,
      comp,
      eval_bin,
      qemu,
      td,
      dm3,
      tried2
    );
  }
}

/// Spawn and monitor `n` unified pool workers that run both self-test phase buckets and regression units.
// effects: (!actors !fs !net !exec !try)
[[nodiscard]] AlVal xat_unified_spawn_workers(auto parent, auto self_exe, auto base_args, auto comp, auto eval_bin, auto qemu, auto td, auto n, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    const auto pid = al_spawn(xat_unified_worker, al_list(parent, n, self_exe, base_args, comp, eval_bin, qemu, td, nullptr, nullptr));
    (void)(al_monitor(pid));
    return xat_unified_spawn_workers(
      parent,
      self_exe,
      base_args,
      comp,
      eval_bin,
      qemu,
      td,
      al_fx_sub(n, int64_t{1}),
      al_cons(pid, acc)
    );
  }
}

/// Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died.
[[nodiscard]] AlVal xat_phase_crash_msg(auto job, auto reason) {
  return std::vector<AlVal>{
    al_sym("ph-ok"),
    nullptr,
    al_at_c<1>(job),
    al_at_c<2>(job),
    int64_t{-1},
    "",
    al_cat("phase worker crashed (", al_str(reason), ")"),
  };
}

/// Synthesize crash failures for all remaining queued phase and regression jobs when every unified-pool worker dies.
[[nodiscard]] std::tuple<AlVal, AlVal> xat_unified_fail_queued(auto rem_jobs, auto reason, auto ph_map, auto rg_map) {
  if (al_is_null(rem_jobs)) {
    return std::make_tuple(ph_map, rg_map);
  } else {
    const auto job = al_head(rem_jobs);
    if (al_eq(al_at_c<0>(job), al_sym("phase"))) {
      return xat_unified_fail_queued(
        al_tail(rem_jobs),
        reason,
        al_put(ph_map, al_at_c<1>(job), xat_phase_crash_msg(job, reason)),
        rg_map
      );
    } else {
      const auto name = al_at_c<3>(job);
      const auto msg = al_cat("regress ", name, ": not run (all pool workers crashed: ", al_str(reason), ")");
      return xat_unified_fail_queued(
        al_tail(rem_jobs),
        reason,
        ph_map,
        xat_rg_store_pairs(rg_map, name, xat_rg_unit_fail_pairs(job, msg))
      );
    }
  }
}

/// Workers are monitored: a worker that dies without replying yields a (down pid reason)
/// message, its active job is recorded as failed, and the loop waits until both pending == 0
/// and alive == 0 so every worker finishes xat-dm-stop before parent cleans up td.
// effects: !actors
[[nodiscard]] std::tuple<AlVal, AlVal> xat_unified_pool_loop(auto rem_jobs, auto pending, auto alive, auto ph_map, auto rg_map, auto active) {
  if ((pending <= int64_t{0}) && (alive <= int64_t{0})) {
    return std::make_tuple(ph_map, rg_map);
  } else {
    const auto msg = al_recv();
    if (al_is_pair(msg) && al_eq(al_head(msg), al_sym("down"))) {
      const auto wpid = al_nth(int64_t{1}, msg);
      const auto reason = al_nth(int64_t{2}, msg);
      const auto cur = al_get(active, wpid);
      const auto nalive = al_fx_sub(alive, int64_t{1});
      if (al_is_null(cur)) {
        return xat_unified_pool_loop(rem_jobs, pending, nalive, ph_map, rg_map, active);
      } else {
        const auto nactive = al_del(active, wpid);
        const auto npend = al_fx_sub(pending, int64_t{1});
        if (al_eq(al_at_c<0>(cur), al_sym("phase"))) {
          const auto nph = al_put(ph_map, al_at_c<1>(cur), xat_phase_crash_msg(cur, reason));
          if ((npend <= int64_t{0}) && al_is_pair(rem_jobs)) {
            const auto [fph, frg] = xat_unified_fail_queued(rem_jobs, reason, nph, rg_map);
            return xat_unified_pool_loop(nullptr, int64_t{0}, nalive, fph, frg, nactive);
          } else {
            return xat_unified_pool_loop(rem_jobs, npend, nalive, nph, rg_map, nactive);
          }
        } else {
          const auto name = al_at_c<3>(cur);
          const auto cmsg = al_cat("regress ", name, ": worker crashed (", al_str(reason), ")");
          const auto nrg = xat_rg_store_pairs(rg_map, name, xat_rg_unit_fail_pairs(cur, cmsg));
          if ((npend <= int64_t{0}) && al_is_pair(rem_jobs)) {
            const auto [fph, frg] = xat_unified_fail_queued(rem_jobs, reason, ph_map, nrg);
            return xat_unified_pool_loop(nullptr, int64_t{0}, nalive, fph, frg, nactive);
          } else {
            return xat_unified_pool_loop(rem_jobs, npend, nalive, ph_map, nrg, nactive);
          }
        }
      }
    } else if (al_is_vec(msg) && (al_len(msg) == int64_t{7}) && al_eq(al_at_c<0>(msg), al_sym("ph-ok"))) {
      const auto wpid = al_at_c<1>(msg);
      const auto nph = al_put(ph_map, al_at_c<2>(msg), msg);
      const auto nactive = al_if(al_has(active, wpid), [&]() { return al_del(active, wpid); }, [&]() { return active; });
      if (al_is_null(rem_jobs)) {
        (void)(al_send(wpid, nullptr));
        return xat_unified_pool_loop(
          nullptr,
          al_fx_sub(pending, int64_t{1}),
          alive,
          nph,
          rg_map,
          nactive
        );
      } else {
        (void)(al_send(wpid, al_head(rem_jobs)));
        return xat_unified_pool_loop(
          al_tail(rem_jobs),
          pending,
          alive,
          nph,
          rg_map,
          al_put(nactive, wpid, al_head(rem_jobs))
        );
      }
    } else if (al_is_vec(msg) && (al_len(msg) == int64_t{4}) && al_eq(al_at_c<0>(msg), al_sym("rg-ok"))) {
      const auto wpid = al_at_c<1>(msg);
      const auto name = al_at_c<2>(msg);
      const auto nrg = xat_rg_store_pairs(rg_map, name, al_at_c<3>(msg));
      if (al_is_null(rem_jobs)) {
        (void)(al_send(wpid, nullptr));
        return xat_unified_pool_loop(
          nullptr,
          al_fx_sub(pending, int64_t{1}),
          alive,
          ph_map,
          nrg,
          al_del(active, wpid)
        );
      } else {
        (void)(al_send(wpid, al_head(rem_jobs)));
        return xat_unified_pool_loop(
          al_tail(rem_jobs),
          pending,
          alive,
          ph_map,
          nrg,
          al_put(active, wpid, al_head(rem_jobs))
        );
      }
    } else {
      return xat_unified_pool_loop(rem_jobs, pending, alive, ph_map, rg_map, active);
    }
  }
}

/// Strip a single trailing newline before re-printing captured worker stdout/stderr.
[[nodiscard]] AlVal xat_strip_one_nl(auto s) {
  const auto n = al_len(s);
  if ((n > int64_t{0}) && (al_at(s, al_fx_sub(n, int64_t{1})) == int64_t{10})) {
    return al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{1}));
  } else {
    return s;
  }
}

/// Merge a child worker's `.skips` file into the parent coordinator's `skips.log`.
// effects: !fs
[[nodiscard]] AlVal xat_append_skip_file(auto parent_td, auto skip_p) {
  if (al_truthy(xat_stat_exists(skip_p))) {
    const auto s = al_read_file(skip_p);
    if (al_equal(s, "")) {
      return nullptr;
    } else {
      const auto lp = al_cat(parent_td, "/skips.log");
      const auto old = al_if(al_truthy(xat_stat_exists(lp)), [&]() { return al_read_file(lp); }, [&]() { return ""; });
      return al_write_file(lp, al_cat(old, s));
    }
  } else {
    return nullptr;
  }
}

/// Split text on LF bytes into a list of line strings.
[[nodiscard]] AlVal xat_split_lines_loop(auto s, auto idx, auto n, auto acc) {
  if (idx >= n) {
    return al_reverse(acc);
  } else {
    const auto nl = al_string_find(s, "\n", idx);
    if (nl < int64_t{0}) {
      return al_reverse(al_cons(al_sub(s, idx, n), acc));
    } else {
      return xat_split_lines_loop(s, al_fx_add(nl, int64_t{1}), n, al_cons(al_sub(s, idx, nl), acc));
    }
  }
}

/// Validate a 1..9 digit unsigned decimal counter parsed from a worker summary file.
[[nodiscard]] AlVal xat_valid_uint_p(auto s) {
  return al_and(
    (al_len(s) > int64_t{0}),
    [&]() -> AlVal {
      return al_and(
        (al_len(s) <= int64_t{9}),
        [&]() -> AlVal {
          return xat_all_digits(s, int64_t{0}, al_len(s));
        }
      );
    }
  );
}

/// Drop empty lines from parsed worker summary failure lists.
[[nodiscard]] AlVal xat_filter_nonempty(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto x = al_head(xs);
    if (al_equal(x, "")) {
      return xat_filter_nonempty(al_tail(xs), acc);
    } else {
      return xat_filter_nonempty(al_tail(xs), al_cons(x, acc));
    }
  }
}

/// Parse a worker's `.sum` file into `(npass nws nps fail-lines)`, or nil if missing/corrupt.
// effects: !fs
[[nodiscard]] AlVal xat_parse_summary_file(auto sum_p) {
  if (!al_truthy(xat_stat_exists(sum_p))) {
    return nullptr;
  } else {
    const auto raw = al_read_file(sum_p);
    const auto lines = xat_split_lines_loop(raw, int64_t{0}, al_len(raw), nullptr);
    if (xat_list_len(lines) < int64_t{3}) {
      return nullptr;
    } else {
      const auto l0 = al_nth(int64_t{0}, lines);
      const auto l1 = al_nth(int64_t{1}, lines);
      const auto l2 = al_nth(int64_t{2}, lines);
      const auto rest = al_tail(al_tail(al_tail(lines)));
      if (al_truthy(xat_valid_uint_p(l0)) &&
        al_truthy(xat_valid_uint_p(l1)) &&
        al_truthy(xat_valid_uint_p(l2))) {
        return al_list(al_int(l0), al_int(l1), al_int(l2), xat_filter_nonempty(rest, nullptr));
      } else {
        return nullptr;
      }
    }
  }
}

/// Replay worker logs in canonical 0..23 order (honoring skip-boot for bucket 2), merge skip logs, and sum pass/skip/fail counts.
// effects: (!io !fs)
[[nodiscard]] AlVal xat_aggregate_buckets_sb(auto idx, auto specs, auto td, auto res_map, auto skip_boot, auto npass, auto fails_rev, auto nws, auto nps) {
  if (al_is_pair(specs) && al_truthy(skip_boot) && al_equal(al_head(specs), "2")) {
    (void)(al_print("  [SKIP] Phase 2 omitted via --skip-bootstrap"));
    (void)(xat_skip("=", "Phase 2: omitted via --skip-bootstrap", td));
    return xat_aggregate_buckets_sb(
      al_fx_add(idx, int64_t{1}),
      al_tail(specs),
      td,
      res_map,
      skip_boot,
      npass,
      fails_rev,
      nws,
      al_fx_add(nps, int64_t{1})
    );
  } else if (al_is_null(specs)) {
    return al_list(npass, al_reverse(fails_rev), nws, nps);
  } else {
    const auto one = xat_aggregate_buckets(
      idx,
      al_list(al_head(specs)),
      td,
      res_map,
      npass,
      fails_rev,
      nws,
      nps
    );
    return xat_aggregate_buckets_sb(
      al_fx_add(idx, int64_t{1}),
      al_tail(specs),
      td,
      res_map,
      skip_boot,
      al_head(one),
      al_reverse(al_head(al_tail(one))),
      al_nth(int64_t{2}, one),
      al_nth(int64_t{3}, one)
    );
  }
}

/// Replay worker logs in canonical 0..23 order, merge skip logs, and sum pass/skip/fail counts across all buckets.
// effects: (!io !fs)
[[nodiscard]] AlVal xat_aggregate_buckets(auto idx, auto specs, auto td, auto res_map, auto npass, auto fails_rev, auto nws, auto nps) {
  if (al_is_null(specs)) {
    return al_list(npass, al_reverse(fails_rev), nws, nps);
  } else {
    const auto spec = al_head(specs);
    const auto msg = al_get(res_map, idx);
    if (al_is_null(msg)) {
      const auto syn = al_cat("Phase bucket ", spec, " failed unexpectedly (rc=-1)");
      (void)(al_print(al_cat("  [FAIL] ", syn)));
      return xat_aggregate_buckets(
        al_fx_add(idx, int64_t{1}),
        al_tail(specs),
        td,
        res_map,
        npass,
        al_cons(syn, fails_rev),
        nws,
        nps
      );
    } else {
      const auto rc = al_at_c<4>(msg);
      const auto out = al_at_c<5>(msg);
      const auto err = al_at_c<6>(msg);
      const auto skip_p = al_cat(td, "/w_", al_str(idx), ".skips");
      const auto sum_p = al_cat(td, "/w_", al_str(idx), ".sum");
      [[maybe_unused]] const auto _po = al_if(al_equal(out, ""), [&]() { return nullptr; }, [&]() { return al_print(xat_strip_one_nl(out)); });
      [[maybe_unused]] const auto _pe = al_if(al_equal(err, ""), [&]() { return nullptr; }, [&]() { return al_print(xat_strip_one_nl(err)); });
      [[maybe_unused]] const auto _as = xat_append_skip_file(td, skip_p);
      const auto parsed = xat_parse_summary_file(sum_p);
      if (al_is_null(parsed)) {
        const auto syn = al_cat("Phase bucket ", spec, " failed unexpectedly (rc=", al_str(rc), ")");
        (void)(al_print(al_cat("  [FAIL] ", syn)));
        return xat_aggregate_buckets(
          al_fx_add(idx, int64_t{1}),
          al_tail(specs),
          td,
          res_map,
          npass,
          al_cons(syn, fails_rev),
          nws,
          nps
        );
      } else {
        const auto c_npass = al_nth(int64_t{0}, parsed);
        const auto c_nws = al_nth(int64_t{1}, parsed);
        const auto c_nps = al_nth(int64_t{2}, parsed);
        const auto c_fails = al_nth(int64_t{3}, parsed);
        const auto zero_run = ((c_npass == int64_t{0}) && (c_nps == int64_t{0}) && al_is_null(c_fails));
        const auto syn_needed = al_or(zero_run, [&]() -> AlVal { return ((!(rc == int64_t{0})) && al_is_null(c_fails)); });
        const auto syn = [&]() -> AlVal {
          if (al_truthy(syn_needed)) {
            if (al_truthy(zero_run)) {
              return al_cat("Phase bucket ", spec, " executed zero phases (rc=", al_str(rc), ")");
            } else {
              return al_cat("Phase bucket ", spec, " failed unexpectedly (rc=", al_str(rc), ")");
            }
          } else {
            return "";
          }
        }();
        [[maybe_unused]] const auto _psyn = al_if(al_truthy(syn_needed), [&]() { return al_print(al_cat("  [FAIL] ", syn)); }, [&]() { return nullptr; });
        const auto nfails = al_if(al_truthy(syn_needed), [&]() { return al_cons(syn, fails_rev); }, [&]() { return xat_rev_prepend(c_fails, fails_rev); });
        return xat_aggregate_buckets(
          al_fx_add(idx, int64_t{1}),
          al_tail(specs),
          td,
          res_map,
          al_fx_add(npass, c_npass),
          nfails,
          al_fx_add(nws, c_nws),
          al_fx_add(nps, c_nps)
        );
      }
    }
  }
}

/// Orchestrate parallel LPT-scheduled execution of all 23 phase buckets across child worker processes.
// effects: (!io !fs !net !exec !actors !try)
[[nodiscard]] AlVal xat_run_parallel_phases(auto cfg, auto td) {
  const auto t0_rg = al_sys_time_ns();
  const auto argv0 = al_head(al_sys_argv());
  const auto self_exe = al_if((al_is_str(argv0) && (al_string_find(argv0, "/", int64_t{0}) >= int64_t{0})), [&]() { return argv0; }, [&]() { return "/proc/self/exe"; });
  const auto base_args = xat_build_worker_base_args(cfg);
  const auto comp = al_get(cfg, "compiler");
  const auto eval_bin = al_get(cfg, "eval");
  const auto jobs = al_get(cfg, "jobs");
  const auto prep = xat_rg_prepare(cfg, td);
  const auto rg_ok = al_eq(al_at_c<0>(prep), al_sym("ok"));
  const auto rg_units = al_if(al_truthy(rg_ok), [&]() { return al_at_c<2>(prep); }, [&]() { return nullptr; });
  const auto rg_qemu = al_if(al_truthy(rg_ok), [&]() { return al_at_c<3>(prep); }, [&]() { return ""; });
  const auto skip_boot = (!(al_is_null(al_get(cfg, "skip-bootstrap"))));
  const auto all_jobs = xat_append_list(xat_filter_lpt_buckets(xat_lpt_phase_buckets(), skip_boot), rg_units);
  const auto nj = xat_list_len(all_jobs);
  const auto nw = al_if((jobs < nj), [&]() { return jobs; }, [&]() { return nj; });
  const auto pids = xat_unified_spawn_workers(
    al_self(),
    self_exe,
    base_args,
    comp,
    eval_bin,
    rg_qemu,
    td,
    nw,
    nullptr
  );
  const auto [rem, pend, active] = xat_rg_dispatch_init(pids, all_jobs, int64_t{0}, AlMap{});
  const auto [ph_map, rg_map] = xat_unified_pool_loop(rem, pend, nw, AlMap{}, AlMap{}, active);
  const auto base_res = xat_aggregate_buckets_sb(
    int64_t{0},
    xat_canonical_specs_22(),
    td,
    ph_map,
    skip_boot,
    int64_t{0},
    nullptr,
    int64_t{0},
    int64_t{0}
  );
  const auto npass0 = al_head(base_res);
  const auto fails0 = al_head(al_tail(base_res));
  const auto nws0 = al_nth(int64_t{2}, base_res);
  const auto nps0 = al_nth(int64_t{3}, base_res);
  const auto sk0 = xat_skip_count(td);
  const auto rg_err = al_if(al_truthy(rg_ok), [&]() { return xat_rg_aggregate(prep, rg_map, td, t0_rg); }, [&]() { return al_at_c<1>(prep); });
  if (al_is_null(rg_err)) {
    return al_list(
      al_fx_add(npass0, int64_t{1}),
      fails0,
      al_if((xat_skip_count(td) > sk0), [&]() { return al_fx_add(nws0, int64_t{1}); }, [&]() { return nws0; }),
      nps0
    );
  } else {
    (void)(al_print(al_cat("  [FAIL] ", rg_err)));
    return al_list(npass0, xat_append_list(fails0, al_list(rg_err)), nws0, nps0);
  }
}

/// Return the CLI usage and environment help text for `alien-test`.
[[nodiscard]] AlVal xat_usage_line() {
  return "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..64)] [--skip-bootstrap] [--work-dir ABS] [--help|-h]\n  --work-dir is a parent for per-run scratch; existing contents are preserved.\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test";
}

/// Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish.
// effects: (!io !fs !net !exec !actors !try)
[[nodiscard]] AlVal xat_main_run(auto t0, auto cfg) {
  const auto worker_p = (!(al_is_null(al_get(cfg, "worker"))));
  if (!al_truthy(worker_p)) {
    (void)(al_print(al_cat("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=", al_get(cfg, "compiler"), ") ===")));
    (void)(xat_preflight());
  }
  if (!(al_is_null(al_get(cfg, "bad-arg")))) {
    (void)(al_print(al_cat("usage error: ", al_get(cfg, "bad-arg"))));
    (void)(al_print(xat_usage_line()));
    return int64_t{2};
  } else {
    const auto td_res = xat_mktemp_dir(al_get(cfg, "work-dir"));
    if (al_is_null(al_head(td_res))) {
      (void)(al_print(al_cat("[FAIL] ", al_tail(td_res))));
      return int64_t{1};
    } else {
      const auto td = al_tail(td_res);
      if ((al_get(cfg, "only") < int64_t{0}) &&
        al_is_null(al_get(cfg, "phases")) &&
        (!al_truthy(worker_p)) &&
        (!(al_truthy(al_get(cfg, "darwin")))) &&
        (al_get(cfg, "jobs") > int64_t{1})) {
        return xat_cleanup_and_finish_cfg(cfg, td, t0, xat_run_parallel_phases(cfg, td));
      } else {
        return xat_cleanup_and_finish_cfg(
          cfg,
          td,
          t0,
          xat_run_phase_list(
            xat_selected_phases(cfg),
            cfg,
            td,
            "",
            int64_t{0},
            nullptr,
            int64_t{0},
            int64_t{0}
          )
        );
      }
    }
  }
}

/// Recursive macro helper chaining sequential phase calls and short-circuiting to cleanup on first error.
// macro
[[nodiscard]] AlVal xat_run_phases_step(auto td, auto t0, const std::vector<AlVal>& steps) {
  if (al_list_empty(steps)) {
    return al_quasiquote(sexp(al_sym("xat-cleanup-and-finish"), al_unquote(td), al_unquote(t0), nullptr));
  } else {
    const auto st = al_head(steps);
    if (al_is_pair(st) && al_eq(al_head(st), al_sym("bind"))) {
      return al_quasiquote(sexp(
        al_sym("bind"),
        al_unquote(al_nth(int64_t{1}, st)),
        al_unquote(al_nth(int64_t{2}, st)),
        sexp(
          al_sym("if"),
          sexp(al_sym("not"), sexp(al_sym("null"), al_unquote(al_head(al_nth(int64_t{1}, st))))),
          sexp(
            al_sym("xat-cleanup-and-finish"),
            al_unquote(td),
            al_unquote(t0),
            al_unquote(al_head(al_nth(int64_t{1}, st)))
          ),
          sexp(
            al_sym("xat-run-phases-step"),
            al_unquote(td),
            al_unquote(t0),
            al_unquote_splice(al_tail(steps))
          )
        )
      ));
    } else {
      return al_quasiquote(sexp(
        al_sym("let"),
        sexp(sexp(al_sym("err#"), al_unquote(st))),
        sexp(
          al_sym("if"),
          sexp(al_sym("not"), sexp(al_sym("null"), al_sym("err#"))),
          sexp(al_sym("xat-cleanup-and-finish"), al_unquote(td), al_unquote(t0), al_sym("err#")),
          sexp(
            al_sym("xat-run-phases-step"),
            al_unquote(td),
            al_unquote(t0),
            al_unquote_splice(al_tail(steps))
          )
        )
      ));
    }
  }
}

/// Macro wrapper sequencing phase steps with shared `td`/`t0` and early exit on failure.
// macro
[[nodiscard]] AlVal xat_run_phases(auto td, auto t0, const std::vector<AlVal>& steps) {
  return al_quasiquote(sexp(
    al_sym("let"),
    sexp(sexp(al_sym("td#"), al_unquote(td)), sexp(al_sym("t0#"), al_unquote(t0))),
    sexp(
      al_sym("xat-run-phases-step"),
      al_sym("td#"),
      al_sym("t0#"),
      al_unquote_splice(steps)
    )
  ));
}

/// Find the executable directory via Linux procfs, else argv/PATH and bounded BSD readlink resolution.
// effects: (!io !exec)
[[nodiscard]] AlVal xat_self_dir() {
  const auto ex = al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    al_cat("xat_path=$PATH; PATH=/usr/bin:/bin; p=$(readlink \"/proc/$PPID/exe\" 2>/dev/null); xat_proc=$p; ", "if [ -z \"$p\" ]; then p=$1; case $p in */*) ;; *) p=$(PATH=$xat_path command -v \"$p\") || exit 1 ;; esac; fi; case $p in /*) ;; *) p=$PWD/$p ;; esac; ", "i=0; while [ -L \"$p\" ]; do [ \"$i\" -lt 40 ] || exit 1; q=$(readlink \"$p\") || exit 1; case $q in /*) p=$q ;; *) p=${p%/*}/$q ;; esac; i=$((i+1)); done; ", "[ -n \"$xat_proc\" ] || { [ -f \"$p\" ] && [ -x \"$p\" ] || exit 1; }; CDPATH= cd -P \"${p%/*}/.\" && pwd -P"),
    "_",
    al_head(al_sys_argv())
  ), "");
  const auto out = xat_rstrip_nl(al_nth(int64_t{1}, ex));
  if ((al_nth(int64_t{0}, ex) == int64_t{0}) &&
    (al_len(out) > int64_t{0}) &&
    (al_at_c<0>(out) == int64_t{47})) {
    return out;
  } else {
    return "";
  }
}

/// <base>/<n>, or "" when base is unknown.
[[nodiscard]] AlVal xat_join_or_empty(auto base, auto n) {
  if (al_equal(base, "")) {
    return "";
  } else {
    return xat_path_join(base, n);
  }
}

/// Replace a still-default relative path by its executable-relative twin when that exists.
/// kind: "tool" => <selfdir>/<basename>, "root" => <dirname selfdir>/<default>.
// effects: (!fs-ro)
[[nodiscard]] AlVal xat_resolve_default(auto cfg, auto key, auto dflt, auto cand) {
  if (al_equal(al_get(cfg, key), dflt) &&
    (!(al_equal(cand, ""))) &&
    al_truthy(xat_stat_exists(cand))) {
    return al_put(cfg, key, cand);
  } else {
    return cfg;
  }
}

/// Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout.
// effects: (!io !fs-ro !exec)
[[nodiscard]] AlVal xat_resolve_defaults(auto cfg) {
  const auto sd = xat_self_dir();
  const auto root0 = al_if(al_equal(sd, ""), [&]() { return ""; }, [&]() { return xat_dirname(sd); });
  const auto root = [&]() -> AlVal {
    if ((!(al_equal(root0, ""))) &&
      al_truthy(xat_stat_exists(xat_path_join(root0, "src/xa_ir_asm.aln"))) &&
      al_truthy(xat_stat_exists(xat_path_join(root0, "tests/regress/README")))) {
      return root0;
    } else {
      return "";
    }
  }();
  const auto c = xat_resolve_default(
    cfg,
    "compiler",
    "build/alien-compiler",
    xat_join_or_empty(sd, "alien-compiler")
  );
  const auto c_2 = xat_resolve_default(c, "eval", "build/alien-eval", xat_join_or_empty(sd, "alien-eval"));
  const auto c_3 = xat_resolve_default(
    c_2,
    "linker",
    "build/alien-link",
    xat_join_or_empty(sd, "alien-link")
  );
  const auto c_4 = xat_resolve_default(c_3, "cli", "build/alien", xat_join_or_empty(sd, "alien"));
  const auto c_5 = xat_resolve_default(c_4, "dir", "src", xat_join_or_empty(root, "src"));
  const auto c_6 = xat_resolve_default(
    c_5,
    "regress-dir",
    "tests/regress",
    xat_join_or_empty(root, "tests/regress")
  );
  return c_6;
}

/// Phase 6 needs a 16..256 byte ALIEN_NODE_COOKIE: fail with a clear hint instead of a LispError.
// effects: !exec
[[nodiscard]] AlVal xat_cookie_ok() {
  return (al_head(al_sys_exec(al_list(
    "/bin/sh",
    "-c",
    "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"
  ), "")) == int64_t{0});
}

/// Check whether Phase 6 (which requires `ALIEN_NODE_COOKIE`) is included in the selected phases.
[[nodiscard]] AlVal xat_selected_has_6(auto cfg) {
  return xat_int_in_list(int64_t{6}, xat_selected_phases(cfg));
}

/// Exported standalone `alien-test` CLI entrypoint parsing args, checking `ALIEN_NODE_COOKIE`, and launching the suite.
// effects: (!io !fs !net !exec !actors !try)
[[nodiscard]] AlVal xa_cli_main() {
  const auto t0 = al_sys_time_ns();
  const auto cfg0 = xat_parse_args(al_tail(al_sys_argv()));
  const auto cfg = al_if(al_is_null(al_get(cfg0, "bad-arg")), [&]() { return al_put(xat_resolve_defaults(cfg0), "darwin", al_equal(al_head(al_tail(al_sys_exec(al_list("uname", "-sm"), ""))), "Darwin arm64\n")); }, [&]() { return cfg0; });
  if (!(al_is_null(al_get(cfg, "bad-arg")))) {
    (void)(al_print(al_cat("usage error: ", al_get(cfg, "bad-arg"))));
    (void)(al_print(xat_usage_line()));
    return int64_t{2};
  } else if (!(al_is_null(al_get(cfg, "help")))) {
    (void)(al_print(xat_usage_line()));
    return int64_t{0};
  } else if ((!(al_truthy(al_get(cfg, "darwin")))) &&
    al_is_null(al_get(cfg, "worker")) &&
    al_truthy(xat_selected_has_6(cfg)) &&
    (!al_truthy(xat_cookie_ok()))) {
    (void)(al_print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length."));
    (void)(al_print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)"));
    return int64_t{2};
  } else {
    return xat_main_run(t0, cfg);
  }
}

