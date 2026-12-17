// [Alien pure view (cpp) | 31 fns, 0 structs | 0 effectful]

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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

/// Typed Alien-S raw byte-scan leaf (`rt_w1d_find_byte_raw`, flattened slice + start + target -> i64, noguard).
/// Scans from `max(0, start)` 8 bytes at a time (SWAR zero-byte test of `word xor target*0x01..01`: borrows
/// only mark lanes above a match, so the lowest marked lane is the first match), then byte by byte; a target
/// outside 0..255 can never match a byte, so it returns -1 at once. All reads are checked and proven in bounds.
[[nodiscard]] AlVal xa_air_rt_w1d_find_byte_raw_routine() {
  return xa_air_rt_s_expand(
    sexp(
      al_sym("def"),
      al_sym("rt_w1d_find_byte_raw"),
      sexp(
        sexp(al_sym("bytes"), sexp(al_sym("slice"), al_sym("u8"))),
        sexp(al_sym("start"), al_sym("i64")),
        sexp(al_sym("target"), al_sym("i64"))
      ),
      al_sym("->"),
      al_sym("i64"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("len"), al_sym("bytes"))),
          sexp(
            al_sym("i"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("start"), int64_t{0}),
              int64_t{0},
              al_sym("start")
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>"), al_sym("target"), int64_t{255}),
          sexp(al_sym("return"), int64_t{-1})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("n"), int64_t{8}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("last"), al_sym("i64"), sexp(al_sym("-"), al_sym("n"), int64_t{8})),
              sexp(al_sym("ones"), al_sym("i64"), int64_t{72340172838076673LL}),
              sexp(al_sym("highs"), al_sym("i64"), int64_t{-9187201950435737472LL}),
              sexp(al_sym("pat"), al_sym("i64"), sexp(al_sym("*"), al_sym("target"), al_sym("ones")))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<="), al_sym("i"), al_sym("last")),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("x"),
                    al_sym("i64"),
                    sexp(
                      al_sym("bit-xor"),
                      sexp(al_sym("load-u64"), al_sym("bytes"), al_sym("i")),
                      al_sym("pat")
                    )
                  ),
                  sexp(
                    al_sym("hit"),
                    al_sym("i64"),
                    sexp(
                      al_sym("bit-and"),
                      sexp(
                        al_sym("bit-and"),
                        sexp(al_sym("-"), al_sym("x"), al_sym("ones")),
                        sexp(al_sym("bit-xor"), al_sym("x"), int64_t{-1})
                      ),
                      al_sym("highs")
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("hit"), int64_t{0}),
                  sexp(
                    al_sym("return"),
                    sexp(
                      al_sym("+"),
                      al_sym("i"),
                      sexp(al_sym("shr"), sexp(al_sym("ctz"), al_sym("hit")), int64_t{3})
                    )
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8}))
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("n")),
          sexp(
            al_sym("if"),
            sexp(al_sym("="), sexp(al_sym("at"), al_sym("bytes"), al_sym("i")), al_sym("target")),
            sexp(al_sym("return"), al_sym("i"))
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(al_sym("return"), int64_t{-1})
      )
    )
  );
}

/// Static quoted AIR routine template tables (Part A and Part B) expanded by xa-air-rt-w1d-pvec-expand.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_tmpls_a() {
  return sexp(
    sexp(
      al_sym("vecp"),
      sexp(al_sym("__name__"), al_sym("__sub__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("x")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                    int64_t{0}
                  ),
                  int64_t{248}
                ),
                al_sym("__sub__")
              ),
              sexp(al_sym("true")),
              sexp(nullptr)
            )
          )
        )
      )
    ),
    sexp(
      al_sym("len"),
      sexp(al_sym("__name__"), al_sym("__sub__"), al_sym("__err__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("v"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("vp"),
                al_sym("ptr"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("vp"), int64_t{0}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              ),
              sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("fix-word"),
                sexp(
                  al_sym("shl"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("vp"), int64_t{8}),
                  int64_t{3}
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("from-list"),
      sexp(
        al_sym("__name__"),
        al_sym("__max__"),
        al_sym("__totb__"),
        al_sym("__sub__"),
        al_sym("__ev__"),
        al_sym("__et__"),
        al_sym("__ee__"),
        al_sym("__sc__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("lst"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("cur"), al_sym("val"), al_sym("lst")),
            sexp(al_sym("n"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(
              al_sym("=="),
              sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{7}),
              int64_t{1}
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(al_sym("call-void"), "rt_w1d_sb_charge", int64_t{1})
            ),
            sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("+"), al_sym("n"), int64_t{1})),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("n"), al_sym("__max__")),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_prim_oob"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("cur"),
              sexp(
                al_sym("load"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{1})
                ),
                int64_t{16}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{7}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_err_pair"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("totb"), al_sym("i64"), al_sym("__totb__")),
              sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
              sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
              sexp(al_sym("c2"), al_sym("val"), al_sym("lst")),
              sexp(al_sym("i"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), al_sym("__sub__"))
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n")),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("cp"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c2")), int64_t{1})
                    )
                  ),
                  sexp(
                    al_sym("el"),
                    al_sym("val"),
                    sexp(al_sym("load"), al_sym("val"), al_sym("cp"), int64_t{8})
                  ),
                  sexp(
                    al_sym("tl"),
                    al_sym("val"),
                    sexp(al_sym("load"), al_sym("val"), al_sym("cp"), int64_t{16})
                  ),
                  sexp(al_sym("__ev__"), al_sym("__et__"), al_sym("__ee__"))
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("__et__"),
                  sexp(al_sym("i64->ptr"), al_sym("p")),
                  al_sym("i"),
                  al_sym("__sc__"),
                  int64_t{16},
                  al_sym("__ev__")
                ),
                sexp(al_sym("set!"), al_sym("c2"), al_sym("tl")),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("from-list-z"),
      sexp(
        al_sym("__name__"),
        al_sym("__max__"),
        al_sym("__totb__"),
        al_sym("__sub__"),
        al_sym("__ev__"),
        al_sym("__et__"),
        al_sym("__ee__"),
        al_sym("__sc__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("lst"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("cur"), al_sym("val"), al_sym("lst")),
            sexp(al_sym("n"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(
              al_sym("=="),
              sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{7}),
              int64_t{1}
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(al_sym("call-void"), "rt_w1d_sb_charge", int64_t{1})
            ),
            sexp(al_sym("set!"), al_sym("n"), sexp(al_sym("+"), al_sym("n"), int64_t{1})),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("n"), al_sym("__max__")),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_prim_oob"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("cur"),
              sexp(
                al_sym("load"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{1})
                ),
                int64_t{16}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{7}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_err_pair"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("totb"), al_sym("i64"), al_sym("__totb__")),
              sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
              sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
              sexp(al_sym("c2"), al_sym("val"), al_sym("lst")),
              sexp(al_sym("i"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), al_sym("__sub__"))
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("n"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("pp"),
                sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n")),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("cp"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c2")), int64_t{1})
                    )
                  ),
                  sexp(
                    al_sym("el"),
                    al_sym("val"),
                    sexp(al_sym("load"), al_sym("val"), al_sym("cp"), int64_t{8})
                  ),
                  sexp(
                    al_sym("tl"),
                    al_sym("val"),
                    sexp(al_sym("load"), al_sym("val"), al_sym("cp"), int64_t{16})
                  ),
                  sexp(al_sym("__ev__"), al_sym("__et__"), al_sym("__ee__"))
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("__et__"),
                  sexp(al_sym("i64->ptr"), al_sym("p")),
                  al_sym("i"),
                  al_sym("__sc__"),
                  int64_t{16},
                  al_sym("__ev__")
                ),
                sexp(al_sym("set!"), al_sym("c2"), al_sym("tl")),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("ref"),
      sexp(al_sym("__name__"), al_sym("__err__"), al_sym("__sub__"), al_sym("__tail__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("idx"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ov"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("w")))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("ov"), int64_t{-5}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              ),
              sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx")))),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
                sexp(al_sym("tailcall"), "rt_prim_oob_val")
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("n"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("ov"), int64_t{3})
                  ),
                  sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("n")))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                      sexp(al_sym("tailcall"), "rt_prim_oob_val")
                    )
                  )
                ),
                al_sym("__tail__")
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("set-slow"),
      sexp(
        al_sym("__name__"),
        al_sym("__p3__"),
        al_sym("__let__"),
        al_sym("__binds__"),
        al_sym("__totb__"),
        al_sym("__sub__"),
        al_sym("__st__"),
        al_sym("__sc__"),
        al_sym("__sv__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("i"), al_sym("i64")),
          al_sym("__p3__")
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("__let__"),
          al_sym("__binds__"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sb_charge",
              sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("n"), int64_t{6}), int64_t{1})
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("totb"), al_sym("i64"), al_sym("__totb__")),
              sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
              sexp(
                al_sym("ov"),
                al_sym("i64"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
              )
            ),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{8})),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("ov"), int64_t{8})),
              sexp(al_sym("-"), al_sym("totb"), int64_t{8})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("p")),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), al_sym("__sub__"))
            ),
            sexp(
              al_sym("storex"),
              al_sym("__st__"),
              sexp(al_sym("i64->ptr"), al_sym("p")),
              al_sym("i"),
              al_sym("__sc__"),
              int64_t{16},
              al_sym("__sv__")
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("set"),
      sexp(al_sym("__name__"), al_sym("__err__"), al_sym("__sub__"), al_sym("__body__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              ),
              sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx")))),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
                sexp(al_sym("tailcall"), "rt_prim_oob_val")
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("n"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
                  ),
                  sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("n")))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                      sexp(al_sym("tailcall"), "rt_prim_oob_val")
                    )
                  )
                ),
                al_sym("__body__")
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("set-int"),
      sexp(
        al_sym("__name__"),
        al_sym("__err__"),
        al_sym("__sub__"),
        al_sym("__rng__"),
        al_sym("__v__"),
        al_sym("__chk__"),
        al_sym("__totb__"),
        al_sym("__st__"),
        al_sym("__sc__"),
        al_sym("__slow__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              ),
              sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx")))),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
                sexp(al_sym("tailcall"), "rt_prim_oob_val")
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("n"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
                  ),
                  sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("n")))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                      sexp(al_sym("tailcall"), "rt_prim_oob_val")
                    )
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v")))),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{0}),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{6}),
                      sexp(al_sym("tailcall"), al_sym("__rng__")),
                      sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
                    )
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("__v__"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wv"), int64_t{3}))),
                    sexp(al_sym("if"), al_sym("__chk__"), sexp(al_sym("tailcall"), al_sym("__rng__"))),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
                      sexp(
                        al_sym("let*"),
                        sexp(
                          sexp(al_sym("totb"), al_sym("i64"), al_sym("__totb__")),
                          sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                          sexp(al_sym("lim"), al_sym("i64"), sexp(al_sym("hl-get"))),
                          sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
                        ),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("and"),
                            sexp(al_sym("u>="), al_sym("nxt"), al_sym("cur")),
                            sexp(al_sym("u<="), al_sym("nxt"), al_sym("lim"))
                          ),
                          sexp(
                            al_sym("progn"),
                            sexp(al_sym("hp-set"), al_sym("nxt")),
                            sexp(
                              al_sym("memcpy"),
                              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{8})),
                              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("ov"), int64_t{8})),
                              sexp(al_sym("-"), al_sym("totb"), int64_t{8})
                            ),
                            sexp(
                              al_sym("store"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("cur")),
                              int64_t{0},
                              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), al_sym("__sub__"))
                            ),
                            sexp(
                              al_sym("storex"),
                              al_sym("__st__"),
                              sexp(al_sym("i64->ptr"), al_sym("cur")),
                              al_sym("i"),
                              al_sym("__sc__"),
                              int64_t{16},
                              sexp(al_sym("trunc"), al_sym("__st__"), al_sym("__v__"))
                            ),
                            sexp(
                              al_sym("ret"),
                              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                            )
                          )
                        )
                      )
                    ),
                    sexp(
                      al_sym("tailcall"),
                      al_sym("__slow__"),
                      al_sym("v"),
                      al_sym("i"),
                      sexp(al_sym("trunc"), al_sym("__st__"), al_sym("__v__"))
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_tmpls_b() {
  return sexp(
    sexp(
      al_sym("fbip-slow"),
      sexp(
        al_sym("__name__"),
        al_sym("__v__"),
        al_sym("__t__"),
        al_sym("__fn__"),
        al_sym("__sc__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("i"), al_sym("i64")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("__v__"),
              al_sym("__t__"),
              sexp(al_sym("call"), al_sym("__fn__"), al_sym("val_v"))
            )
          ),
          sexp(
            al_sym("storex"),
            al_sym("__t__"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
            ),
            al_sym("i"),
            al_sym("__sc__"),
            int64_t{16},
            al_sym("__v__")
          ),
          sexp(al_sym("ret"), al_sym("v"))
        )
      )
    ),
    sexp(
      al_sym("fbip"),
      sexp(
        al_sym("__name__"),
        al_sym("__bset__"),
        al_sym("__err__"),
        al_sym("__sub__"),
        al_sym("__body__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("tailcall"),
            al_sym("__bset__"),
            al_sym("v"),
            al_sym("idx"),
            al_sym("val_v")
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              ),
              sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("ns"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-start"))),
                sexp(al_sym("ab"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("arena-base"))),
                sexp(al_sym("ne"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-end"))),
                sexp(
                  al_sym("lo"),
                  al_sym("i64"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("u<"), al_sym("ns"), al_sym("ab")),
                    al_sym("ab"),
                    al_sym("ns")
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u<"), al_sym("ov"), al_sym("lo")),
                    sexp(al_sym("u>="), al_sym("ov"), al_sym("ne"))
                  ),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("!="), al_sym("ab"), int64_t{0}),
                    sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{0}),
                      sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{3})
                    ),
                    sexp(al_sym("u<"), al_sym("ov"), sexp(al_sym("tc-load"), al_sym("old-start"))),
                    sexp(al_sym("u>="), al_sym("ov"), sexp(al_sym("tc-load"), al_sym("old-bump")))
                  )
                ),
                sexp(
                  al_sym("tailcall"),
                  al_sym("__bset__"),
                  al_sym("v"),
                  al_sym("idx"),
                  al_sym("val_v")
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx")))),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
                  sexp(al_sym("tailcall"), "rt_prim_oob_val")
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("n"),
                      al_sym("i64"),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
                    ),
                    sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                    sexp(
                      al_sym("progn"),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("n")))
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                        sexp(al_sym("tailcall"), "rt_prim_oob_val")
                      )
                    )
                  ),
                  al_sym("__body__")
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("fbip-int"),
      sexp(
        al_sym("__name__"),
        al_sym("__bset__"),
        al_sym("__err__"),
        al_sym("__sub__"),
        al_sym("__rng__"),
        al_sym("__v__"),
        al_sym("__chk__"),
        al_sym("__st__"),
        al_sym("__sc__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("tailcall"),
            al_sym("__bset__"),
            al_sym("v"),
            al_sym("idx"),
            al_sym("val_v")
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              ),
              sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("ns"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-start"))),
                sexp(al_sym("ab"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("arena-base"))),
                sexp(al_sym("ne"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-end"))),
                sexp(
                  al_sym("lo"),
                  al_sym("i64"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("u<"), al_sym("ns"), al_sym("ab")),
                    al_sym("ab"),
                    al_sym("ns")
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u<"), al_sym("ov"), al_sym("lo")),
                    sexp(al_sym("u>="), al_sym("ov"), al_sym("ne"))
                  ),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("!="), al_sym("ab"), int64_t{0}),
                    sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{0}),
                      sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{3})
                    ),
                    sexp(al_sym("u<"), al_sym("ov"), sexp(al_sym("tc-load"), al_sym("old-start"))),
                    sexp(al_sym("u>="), al_sym("ov"), sexp(al_sym("tc-load"), al_sym("old-bump")))
                  )
                ),
                sexp(
                  al_sym("tailcall"),
                  al_sym("__bset__"),
                  al_sym("v"),
                  al_sym("idx"),
                  al_sym("val_v")
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx")))),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
                  sexp(al_sym("tailcall"), "rt_prim_oob_val")
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("n"),
                      al_sym("i64"),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
                    ),
                    sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                    sexp(
                      al_sym("progn"),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("n")))
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                        sexp(al_sym("tailcall"), "rt_prim_oob_val")
                      )
                    )
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v")))),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{0}),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{6}),
                        sexp(al_sym("tailcall"), al_sym("__rng__")),
                        sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
                      )
                    ),
                    sexp(
                      al_sym("let"),
                      sexp(sexp(al_sym("__v__"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wv"), int64_t{3}))),
                      sexp(al_sym("if"), al_sym("__chk__"), sexp(al_sym("tailcall"), al_sym("__rng__"))),
                      sexp(
                        al_sym("storex"),
                        al_sym("__st__"),
                        sexp(al_sym("i64->ptr"), al_sym("ov")),
                        al_sym("i"),
                        al_sym("__sc__"),
                        int64_t{16},
                        sexp(al_sym("trunc"), al_sym("__st__"), al_sym("__v__"))
                      ),
                      sexp(al_sym("ret"), al_sym("v"))
                    )
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("ew-lanes"),
      sexp(
        al_sym("__name__"),
        al_sym("__sse__"),
        al_sym("__avx__"),
        al_sym("__ty__"),
        al_sym("__op__"),
        al_sym("__s1__"),
        al_sym("__s2__"),
        al_sym("__s3__"),
        al_sym("__s4__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(
          sexp(al_sym("dp"), al_sym("i64")),
          sexp(al_sym("pa"), al_sym("i64")),
          sexp(al_sym("pb"), al_sym("i64")),
          sexp(al_sym("n"), al_sym("i64")),
          sexp(al_sym("res"), al_sym("val"))
        ),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("impl"),
          sexp(
            al_sym("x86-64"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                  int64_t{0}
                ),
                int64_t{0}
              ),
              sexp(
                al_sym("tailcall"),
                al_sym("__sse__"),
                al_sym("dp"),
                al_sym("pa"),
                al_sym("pb"),
                al_sym("n"),
                al_sym("res")
              )
            ),
            sexp(
              al_sym("tailcall"),
              al_sym("__avx__"),
              al_sym("dp"),
              al_sym("pa"),
              al_sym("pb"),
              al_sym("n"),
              al_sym("res")
            )
          ),
          sexp(
            al_sym("aarch64"),
            sexp(
              al_sym("tailcall"),
              al_sym("__sse__"),
              al_sym("dp"),
              al_sym("pa"),
              al_sym("pb"),
              al_sym("n"),
              al_sym("res")
            )
          ),
          sexp(
            al_sym("portable"),
            sexp(
              al_sym("let"),
              sexp(
                sexp(al_sym("d"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("dp"))),
                sexp(al_sym("x"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pa"))),
                sexp(al_sym("y"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pb"))),
                sexp(al_sym("k"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{2}))
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym(">"), al_sym("k"), int64_t{0}),
                sexp(
                  al_sym("store"),
                  al_sym("__ty__"),
                  al_sym("d"),
                  int64_t{0},
                  sexp(
                    al_sym("__op__"),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("x"), int64_t{0}),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("y"), int64_t{0})
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("__ty__"),
                  al_sym("d"),
                  al_sym("__s1__"),
                  sexp(
                    al_sym("__op__"),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("x"), al_sym("__s1__")),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("y"), al_sym("__s1__"))
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("__ty__"),
                  al_sym("d"),
                  al_sym("__s2__"),
                  sexp(
                    al_sym("__op__"),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("x"), al_sym("__s2__")),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("y"), al_sym("__s2__"))
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("__ty__"),
                  al_sym("d"),
                  al_sym("__s3__"),
                  sexp(
                    al_sym("__op__"),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("x"), al_sym("__s3__")),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("y"), al_sym("__s3__"))
                  )
                ),
                sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), al_sym("__s4__"))),
                sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), al_sym("__s4__"))),
                sexp(al_sym("set!"), al_sym("y"), sexp(al_sym("ptr+"), al_sym("y"), al_sym("__s4__"))),
                sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("and"), al_sym("n"), int64_t{3})),
              sexp(
                al_sym("while"),
                sexp(al_sym(">"), al_sym("k"), int64_t{0}),
                sexp(
                  al_sym("store"),
                  al_sym("__ty__"),
                  al_sym("d"),
                  int64_t{0},
                  sexp(
                    al_sym("__op__"),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("x"), int64_t{0}),
                    sexp(al_sym("load"), al_sym("__ty__"), al_sym("y"), int64_t{0})
                  )
                ),
                sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), al_sym("__s1__"))),
                sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), al_sym("__s1__"))),
                sexp(al_sym("set!"), al_sym("y"), sexp(al_sym("ptr+"), al_sym("y"), al_sym("__s1__"))),
                sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
              ),
              sexp(al_sym("ret"), al_sym("res"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("add32-slow"),
      sexp(al_sym("__name__"), al_sym("__lerr__"), al_sym("__sub__"), al_sym("__lanes__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("na"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("a"))),
                int64_t{3}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              al_sym("na"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("b"))),
                int64_t{3}
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), al_sym("__lerr__")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sb_charge",
              sexp(al_sym("+"), al_sym("na"), int64_t{1})
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("totb"),
                al_sym("i64"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("na"), int64_t{2})),
                    int64_t{7}
                  ),
                  int64_t{-8}
                )
              ),
              sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
              sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), al_sym("__sub__"))
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("na")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("na"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("pp"),
                sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("tailcall"),
              al_sym("__lanes__"),
              sexp(al_sym("+"), al_sym("p"), int64_t{16}),
              sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{11}),
              sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{11}),
              al_sym("na"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("ew-fast-32"),
      sexp(
        al_sym("__name__"),
        al_sym("__sub__"),
        al_sym("__err__"),
        al_sym("__slow__"),
        al_sym("__lanes__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("a"))),
            sexp(al_sym("wb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("b")))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{5}),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wa")), int64_t{-5}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              )
            ),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("wa"))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{5}),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wb")), int64_t{-5}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              )
            ),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("wb"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("na"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wa")), int64_t{3})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(
                  al_sym("!="),
                  al_sym("na"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wb")), int64_t{3})
                ),
                sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
              ),
              sexp(al_sym("tailcall"), al_sym("__slow__"), al_sym("a"), al_sym("b"))
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("totb"),
                  al_sym("i64"),
                  sexp(
                    al_sym("and"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("na"), int64_t{2})),
                      int64_t{7}
                    ),
                    int64_t{-8}
                  )
                ),
                sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
                  sexp(al_sym("u>"), al_sym("nxt"), sexp(al_sym("hl-get")))
                ),
                sexp(al_sym("tailcall"), al_sym("__slow__"), al_sym("a"), al_sym("b"))
              ),
              sexp(al_sym("hp-set"), al_sym("nxt")),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur")))),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  al_sym("pp"),
                  int64_t{0},
                  sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), al_sym("__sub__"))
                ),
                sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("na")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">"), al_sym("na"), int64_t{0}),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("pp"),
                    sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("tailcall"),
                al_sym("__lanes__"),
                sexp(al_sym("+"), al_sym("cur"), int64_t{16}),
                sexp(al_sym("+"), al_sym("wa"), int64_t{11}),
                sexp(al_sym("+"), al_sym("wb"), int64_t{11}),
                al_sym("na"),
                sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("ew-fast-64"),
      sexp(
        al_sym("__name__"),
        al_sym("__sub__"),
        al_sym("__err__"),
        al_sym("__slow__"),
        al_sym("__lanes__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("a"))),
            sexp(al_sym("wb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("b")))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{5}),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wa")), int64_t{-5}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              )
            ),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("wa"))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{5}),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wb")), int64_t{-5}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              )
            ),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("wb"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("na"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wa")), int64_t{3})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                al_sym("na"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wb")), int64_t{3})
              ),
              sexp(al_sym("tailcall"), "rt_prim_oob_val")
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("tailcall"),
                "rt_w1d_f64_ew_slow",
                al_sym("a"),
                al_sym("b"),
                al_sym("na"),
                al_sym("__slow__")
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("totb"),
                  al_sym("i64"),
                  sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("na"), int64_t{3}))
                ),
                sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
                  sexp(al_sym("u>"), al_sym("nxt"), sexp(al_sym("hl-get")))
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1d_f64_ew_slow",
                  al_sym("a"),
                  al_sym("b"),
                  al_sym("na"),
                  al_sym("__slow__")
                )
              ),
              sexp(al_sym("hp-set"), al_sym("nxt")),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("cur")),
                int64_t{0},
                sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{56})
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("cur")),
                int64_t{8},
                al_sym("na")
              ),
              sexp(
                al_sym("tailcall"),
                al_sym("__lanes__"),
                sexp(al_sym("+"), al_sym("cur"), int64_t{16}),
                sexp(al_sym("+"), al_sym("wa"), int64_t{11}),
                sexp(al_sym("+"), al_sym("wb"), int64_t{11}),
                al_sym("na"),
                sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("make32-slow"),
      sexp(al_sym("__name__"), al_sym("__u32__"), al_sym("__sub__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("init"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(al_sym("+"), al_sym("n"), int64_t{1})
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("u32"), al_sym("i64"), al_sym("__u32__")),
            sexp(
              al_sym("totb"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
                  int64_t{7}
                ),
                int64_t{-8}
              )
            ),
            sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
            sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
            sexp(al_sym("nw"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{1}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("pp"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), al_sym("__sub__"))
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("n"), int64_t{1}), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("nw"), int64_t{3})),
              al_sym("u32")
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_fill64",
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16})),
            al_sym("nw"),
            sexp(al_sym("or"), al_sym("u32"), sexp(al_sym("shl"), al_sym("u32"), int64_t{32})),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
          )
        )
      )
    ),
    sexp(
      al_sym("sum-sb"),
      sexp(al_sym("__name__"), al_sym("__chg__"), al_sym("__lanes__")),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("v"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("n"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("v"))),
                int64_t{3}
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_w1d_sb_charge", al_sym("__chg__")),
          sexp(
            al_sym("tailcall"),
            al_sym("__lanes__"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11}),
            al_sym("n")
          )
        )
      )
    ),
    sexp(
      al_sym("vec-sum-fast"),
      sexp(
        al_sym("__name__"),
        al_sym("__sub__"),
        al_sym("__err__"),
        al_sym("__sb__"),
        al_sym("__lanes__")
      ),
      sexp(
        al_sym("routine"),
        al_sym("__name__"),
        sexp(sexp(al_sym("v"), al_sym("val"))),
        al_sym("->"),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("w")), int64_t{-5}),
                  int64_t{248}
                ),
                al_sym("__sub__")
              )
            ),
            sexp(al_sym("tailcall"), al_sym("__err__"), al_sym("w"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(al_sym("tailcall"), al_sym("__sb__"), al_sym("v"))
          ),
          sexp(
            al_sym("tailcall"),
            al_sym("__lanes__"),
            sexp(al_sym("+"), al_sym("w"), int64_t{11}),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("w")), int64_t{3})
          )
        )
      )
    )
  );
}

/// Linear symbol-key lookup in the static quoted pvec template table.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_find(auto k, auto ts) {
  if (al_is_null(ts)) {
    throw std::runtime_error(al_str("xa-air-rt-w1d-pvec-find: unknown template"));
  } else if (al_eq(al_head(al_head(ts)), k)) {
    return al_head(ts);
  } else {
    return xa_air_rt_w1d_pvec_find(k, al_tail(ts));
  }
}

/// Expand a list of static quoted pvec part lists into verbatim AIR routines in a single pass.
/// Items with `->` at index 3 are verbatim `(routine ...)` forms; other items are `(routine name kind args...)`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_expand(auto parts, auto items, auto tmpls, auto acc) {
  if (!al_is_null(items)) {
    const auto it = al_head(items);
    const auto r = [&]() -> AlVal {
      if (al_eq(al_nth(int64_t{3}, it), al_sym("->"))) {
        return it;
      } else {
        const auto e = xa_air_rt_w1d_pvec_find(al_nth(int64_t{2}, it), tmpls);
        return al_head(xa_air_rt_sub_rows(
          al_nth(int64_t{2}, e),
          al_nth(int64_t{1}, e),
          al_list(al_cons(al_nth(int64_t{1}, it), al_tail(al_tail(al_tail(it))))),
          nullptr
        ));
      }
    }();
    return xa_air_rt_w1d_pvec_expand(parts, al_tail(items), tmpls, al_cons(r, acc));
  } else if (al_is_null(parts)) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1d_pvec_expand(al_tail(parts), al_head(parts), tmpls, acc);
  }
}

/// Part 1 of Group D packed vector routines: `rt_b_i64_vecp` .. `rt_w1d_f64_vec_set_slow` (18 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p01() {
  return sexp(
    sexp(al_sym("routine"), "rt_b_i64_vecp", al_sym("vecp"), int64_t{136}),
    sexp(
      al_sym("routine"),
      "rt_b_i64_vec_len",
      al_sym("len"),
      int64_t{136},
      "rt_w1d_err_not_i64v_val"
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i64_vec_make_slow",
      sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("init"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(
          al_sym("call-void"),
          "rt_w1d_sb_charge",
          sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("n"), int64_t{6}), int64_t{1})
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("iv"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_w1d_val_to_i64", al_sym("init"))
          ),
          sexp(
            al_sym("totb"),
            al_sym("i64"),
            sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
          ),
          sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
          sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("pp"),
          int64_t{0},
          sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{136})
        ),
        sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
        sexp(
          al_sym("tailcall"),
          "rt_w1x_fill64",
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16})),
          al_sym("n"),
          al_sym("iv"),
          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i64_vec_make",
      sexp(sexp(al_sym("n_v"), al_sym("val")), sexp(al_sym("init"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("n_v")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wn"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>"), al_sym("n"), int64_t{33554432}),
            sexp(al_sym("tailcall"), "rt_w1d_err_vsz_val", int64_t{33554432})
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("init")))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
                sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
              ),
              sexp(al_sym("tailcall"), "rt_w1d_i64_vec_make_slow", al_sym("n"), al_sym("init"))
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("totb"),
                  al_sym("i64"),
                  sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
                ),
                sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                sexp(al_sym("lim"), al_sym("i64"), sexp(al_sym("hl-get"))),
                sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
                  sexp(al_sym("u>"), al_sym("nxt"), al_sym("lim"))
                ),
                sexp(al_sym("tailcall"), "rt_w1d_i64_vec_make_slow", al_sym("n"), al_sym("init"))
              ),
              sexp(al_sym("hp-set"), al_sym("nxt")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur"))),
                  sexp(al_sym("iv"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3})),
                  sexp(
                    al_sym("dp"),
                    al_sym("ptr"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{16}))
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  al_sym("pp"),
                  int64_t{0},
                  sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{136})
                ),
                sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("n"), int64_t{24}),
                  sexp(
                    al_sym("tailcall"),
                    "rt_w1x_fill64",
                    al_sym("dp"),
                    al_sym("n"),
                    al_sym("iv"),
                    sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("k"), al_sym("i64"), al_sym("n"))),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">="), al_sym("k"), int64_t{8}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("iv")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{8}, al_sym("iv")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{16}, al_sym("iv")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{24}, al_sym("iv")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{32}, al_sym("iv")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{40}, al_sym("iv")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{48}, al_sym("iv")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{56}, al_sym("iv")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{64})),
                    sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{8}))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">="), al_sym("k"), int64_t{4}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("iv")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{8}, al_sym("iv")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{16}, al_sym("iv")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{24}, al_sym("iv")),
                      sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{32})),
                      sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{4}))
                    )
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">"), al_sym("k"), int64_t{0}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("iv")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{8})),
                    sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
                  )
                ),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i64_vec_from_list",
      al_sym("from-list"),
      int64_t{33554432},
      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("n"), int64_t{8})),
      int64_t{136},
      al_sym("ev"),
      al_sym("i64"),
      sexp(al_sym("call"), "rt_w1d_val_to_i64", al_sym("el")),
      int64_t{8}
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i64_vec_ref",
      al_sym("ref"),
      "rt_w1d_err_not_i64v_val",
      int64_t{136},
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("x"),
            al_sym("i64"),
            sexp(al_sym("loadx"), al_sym("i64"), al_sym("ov"), al_sym("i"), int64_t{8}, int64_t{11})
          ),
          sexp(al_sym("sx"), al_sym("i64"), sexp(al_sym("shl"), al_sym("x"), int64_t{3}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("sar"), al_sym("sx"), int64_t{3}), al_sym("x")),
          sexp(al_sym("ret"), sexp(al_sym("fix-word"), al_sym("sx")))
        ),
        sexp(al_sym("tailcall"), "rt_w1d_i64_to_val", al_sym("x"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i64_vec_set_slow",
      al_sym("set-slow"),
      sexp(al_sym("val_v"), al_sym("val")),
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("n"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
            ),
            int64_t{8}
          )
        ),
        sexp(
          al_sym("nv"),
          al_sym("i64"),
          sexp(al_sym("call"), "rt_w1d_val_to_i64", al_sym("val_v"))
        )
      ),
      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3})),
      int64_t{136},
      al_sym("i64"),
      int64_t{8},
      al_sym("nv")
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i64_vec_set",
      al_sym("set"),
      "rt_w1d_err_not_i64v_val",
      int64_t{136},
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v")))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("totb"),
                al_sym("i64"),
                sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
              ),
              sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
              sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("u>="), al_sym("nxt"), al_sym("cur")),
                sexp(al_sym("u<="), al_sym("nxt"), sexp(al_sym("hl-get")))
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("hp-set"), al_sym("nxt")),
                sexp(
                  al_sym("memcpy"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{8})),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("ov"), int64_t{8})),
                  sexp(al_sym("-"), al_sym("totb"), int64_t{8})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("cur")),
                  int64_t{0},
                  sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{136})
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("cur")),
                  al_sym("i"),
                  int64_t{8},
                  int64_t{16},
                  sexp(al_sym("sar"), al_sym("wv"), int64_t{3})
                ),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                )
              )
            )
          )
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1d_i64_vec_set_slow",
          al_sym("v"),
          al_sym("i"),
          al_sym("val_v")
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_fbip_i64_vec_set_slow",
      al_sym("fbip-slow"),
      al_sym("nv"),
      al_sym("i64"),
      "rt_w1d_val_to_i64",
      int64_t{8}
    ),
    sexp(
      al_sym("routine"),
      "rt_fbip_i64_vec_set",
      al_sym("fbip"),
      "rt_b_i64_vec_set",
      "rt_w1d_err_not_i64v_val",
      int64_t{136},
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("storex"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("ov")),
              al_sym("i"),
              int64_t{8},
              int64_t{16},
              sexp(al_sym("sar"), al_sym("wv"), int64_t{3})
            ),
            sexp(al_sym("ret"), al_sym("v"))
          )
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1d_fbip_i64_vec_set_slow",
          al_sym("v"),
          al_sym("i"),
          al_sym("val_v")
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i64_sum_lanes",
      sexp(sexp(al_sym("p"), al_sym("i64")), sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("x86-64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">="), al_sym("n"), int64_t{8}),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                  int64_t{0}
                ),
                int64_t{0}
              )
            ),
            sexp(al_sym("tailcall"), "rt_w1x_i64_sum_avx", al_sym("p"), al_sym("n"))
          )
        ),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("if"),
            sexp(al_sym(">="), al_sym("n"), int64_t{8}),
            sexp(al_sym("tailcall"), "rt_w1x_i64_sum_avx", al_sym("p"), al_sym("n"))
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("c"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
          sexp(al_sym("k"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{2})),
          sexp(al_sym("sh"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("sl"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("k"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("sl"),
            sexp(
              al_sym("+"),
              al_sym("sl"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("+"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{0})
                  ),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{8})
                  )
                ),
                sexp(
                  al_sym("+"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{16})
                  ),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{24})
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("sh"),
            sexp(
              al_sym("+"),
              al_sym("sh"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("+"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{4})
                  ),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{12})
                  )
                ),
                sexp(
                  al_sym("+"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{20})
                  ),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{28})
                  )
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("ptr+"), al_sym("c"), int64_t{32})),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("and"), al_sym("n"), int64_t{3})),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("k"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("sl"),
            sexp(
              al_sym("+"),
              al_sym("sl"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{0})
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("sh"),
            sexp(
              al_sym("+"),
              al_sym("sh"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("c"), int64_t{4})
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("ptr+"), al_sym("c"), int64_t{8})),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("l1"), al_sym("i64"), sexp(al_sym("shl"), al_sym("sh"), int64_t{32})),
            sexp(al_sym("lo"), al_sym("i64"), sexp(al_sym("+"), al_sym("l1"), al_sym("sl"))),
            sexp(
              al_sym("hi"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("sar"), al_sym("sh"), int64_t{32}),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u<"), al_sym("lo"), al_sym("l1")),
                  int64_t{1},
                  int64_t{0}
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("hi"), sexp(al_sym("sar"), al_sym("lo"), int64_t{63})),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("sx"), al_sym("i64"), sexp(al_sym("shl"), al_sym("lo"), int64_t{3}))),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("sar"), al_sym("sx"), int64_t{3}), al_sym("lo")),
                sexp(al_sym("ret"), sexp(al_sym("fix-word"), al_sym("sx")))
              )
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1d_i128_to_val", al_sym("lo"), al_sym("hi"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i64_vec_sum_sb",
      al_sym("sum-sb"),
      sexp(al_sym("+"), al_sym("n"), int64_t{1}),
      "rt_w1d_i64_sum_lanes"
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i64_vec_sum",
      al_sym("vec-sum-fast"),
      int64_t{136},
      "rt_w1d_err_not_i64v_val",
      "rt_w1d_i64_vec_sum_sb",
      "rt_w1d_i64_sum_lanes"
    ),
    sexp(al_sym("routine"), "rt_b_f64_vecp", al_sym("vecp"), int64_t{56}),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_len",
      al_sym("len"),
      int64_t{56},
      "rt_w1d_err_not_f64v_val"
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_from_list",
      al_sym("from-list"),
      int64_t{33554432},
      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("n"), int64_t{8})),
      int64_t{56},
      al_sym("fv"),
      al_sym("f64"),
      sexp(al_sym("call"), "rt_w1d_val_to_f64", al_sym("el")),
      int64_t{8}
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_ref",
      al_sym("ref"),
      "rt_w1d_err_not_f64v_val",
      int64_t{56},
      sexp(
        al_sym("tailcall"),
        "rt_f64_box",
        sexp(al_sym("loadx"), al_sym("f64"), al_sym("ov"), al_sym("i"), int64_t{8}, int64_t{11})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f64_vec_set_slow",
      al_sym("set-slow"),
      sexp(al_sym("val_v"), al_sym("val")),
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("n"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
            ),
            int64_t{8}
          )
        ),
        sexp(
          al_sym("fv"),
          al_sym("f64"),
          sexp(al_sym("call"), "rt_w1d_val_to_f64", al_sym("val_v"))
        )
      ),
      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3})),
      int64_t{56},
      al_sym("f64"),
      int64_t{8},
      al_sym("fv")
    )
  );
}

/// Part 2 of Group D packed vector routines: `rt_b_f64_vec_set` .. `rt_fbip_f64_vec_set` (3 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p02() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_b_f64_vec_set",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("idx"), al_sym("val")),
      sexp(al_sym("val_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("w"))
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
              int64_t{248}
            ),
            int64_t{56}
          ),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("w"))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx")))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
            sexp(al_sym("tailcall"), "rt_prim_oob_val")
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("n"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
              ),
              sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("n")))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                  sexp(al_sym("tailcall"), "rt_prim_oob_val")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v"))),
                  sexp(al_sym("tg"), al_sym("i64"), sexp(al_sym("and"), al_sym("wv"), int64_t{7}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
                      sexp(
                        al_sym("=="),
                        sexp(
                          al_sym("and"),
                          sexp(
                            al_sym("load"),
                            al_sym("i64"),
                            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                            int64_t{0}
                          ),
                          int64_t{248}
                        ),
                        int64_t{216}
                      )
                    )
                  ),
                  sexp(
                    al_sym("let*"),
                    sexp(
                      sexp(
                        al_sym("fv"),
                        al_sym("f64"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
                          sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("wv"), int64_t{3})),
                          sexp(
                            al_sym("load"),
                            al_sym("f64"),
                            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                            int64_t{8}
                          )
                        )
                      ),
                      sexp(
                        al_sym("totb"),
                        al_sym("i64"),
                        sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
                      ),
                      sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                      sexp(al_sym("lim"), al_sym("i64"), sexp(al_sym("hl-get"))),
                      sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym("u>="), al_sym("nxt"), al_sym("cur")),
                        sexp(al_sym("u<="), al_sym("nxt"), al_sym("lim"))
                      ),
                      sexp(
                        al_sym("progn"),
                        sexp(al_sym("hp-set"), al_sym("nxt")),
                        sexp(
                          al_sym("memcpy"),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{8})),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("ov"), int64_t{8})),
                          sexp(al_sym("-"), al_sym("totb"), int64_t{8})
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("cur")),
                          int64_t{0},
                          sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{56})
                        ),
                        sexp(
                          al_sym("storex"),
                          al_sym("f64"),
                          sexp(al_sym("i64->ptr"), al_sym("cur")),
                          al_sym("i"),
                          int64_t{8},
                          int64_t{16},
                          al_sym("fv")
                        ),
                        sexp(
                          al_sym("ret"),
                          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                        )
                      )
                    )
                  )
                )
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1d_f64_vec_set_slow",
              al_sym("v"),
              al_sym("i"),
              al_sym("val_v")
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_fbip_f64_vec_set_slow",
    al_sym("fbip-slow"),
    al_sym("fv"),
    al_sym("f64"),
    "rt_w1d_val_to_f64",
    int64_t{8}
  ), sexp(
    al_sym("routine"),
    "rt_fbip_f64_vec_set",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("idx"), al_sym("val")),
      sexp(al_sym("val_v"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
      sexp(
        al_sym("tailcall"),
        "rt_b_f64_vec_set",
        al_sym("v"),
        al_sym("idx"),
        al_sym("val_v")
      )
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("w"))
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
              int64_t{248}
            ),
            int64_t{56}
          ),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("w"))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("oh"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0})
            ),
            sexp(al_sym("ns"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-start"))),
            sexp(al_sym("ab"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("arena-base"))),
            sexp(al_sym("ne"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-end"))),
            sexp(
              al_sym("lo"),
              al_sym("i64"),
              sexp(
                al_sym("select"),
                sexp(al_sym("u<"), al_sym("ns"), al_sym("ab")),
                al_sym("ab"),
                al_sym("ns")
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u<"), al_sym("ov"), al_sym("lo")),
                sexp(al_sym("u>="), al_sym("ov"), al_sym("ne"))
              ),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), al_sym("ab"), int64_t{0}),
                sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{0}),
                  sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{3})
                ),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u<"), al_sym("ov"), sexp(al_sym("tc-load"), al_sym("old-start"))),
                    sexp(al_sym("u>="), al_sym("ov"), sexp(al_sym("tc-load"), al_sym("old-bump")))
                  ),
                  sexp(
                    al_sym("not"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("=="), sexp(al_sym("and"), al_sym("ov"), int64_t{4095}), int64_t{16}),
                      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("oh"), int64_t{4}), int64_t{0}),
                      sexp(
                        al_sym("=="),
                        sexp(
                          al_sym("load-acq"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("ov")),
                          int64_t{-8}
                        ),
                        int64_t{1}
                      ),
                      sexp(
                        al_sym("=="),
                        sexp(
                          al_sym("load"),
                          al_sym("i64"),
                          sexp(
                            al_sym("i64->ptr"),
                            sexp(al_sym("+"), al_sym("ov"), sexp(al_sym("shr"), al_sym("oh"), int64_t{8}))
                          ),
                          int64_t{0}
                        ),
                        int64_t{0}
                      )
                    )
                  )
                )
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_b_f64_vec_set",
              al_sym("v"),
              al_sym("idx"),
              al_sym("val_v")
            )
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx")))),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
              sexp(al_sym("tailcall"), "rt_prim_oob_val")
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("n"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
                ),
                sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("i"), int64_t{0}),
                    sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("n")))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
                    sexp(al_sym("tailcall"), "rt_prim_oob_val")
                  )
                )
              ),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v"))),
                  sexp(al_sym("tg"), al_sym("i64"), sexp(al_sym("and"), al_sym("wv"), int64_t{7}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
                    sexp(
                      al_sym("=="),
                      sexp(
                        al_sym("and"),
                        sexp(
                          al_sym("load"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                          int64_t{0}
                        ),
                        int64_t{248}
                      ),
                      int64_t{216}
                    )
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("storex"),
                      al_sym("f64"),
                      sexp(al_sym("i64->ptr"), al_sym("ov")),
                      al_sym("i"),
                      int64_t{8},
                      int64_t{16},
                      sexp(
                        al_sym("load"),
                        al_sym("f64"),
                        sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                        int64_t{8}
                      )
                    ),
                    sexp(al_sym("ret"), al_sym("v"))
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("storex"),
                      al_sym("f64"),
                      sexp(al_sym("i64->ptr"), al_sym("ov")),
                      al_sym("i"),
                      int64_t{8},
                      int64_t{16},
                      sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("wv"), int64_t{3}))
                    ),
                    sexp(al_sym("ret"), al_sym("v"))
                  )
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1d_fbip_f64_vec_set_slow",
                  al_sym("v"),
                  al_sym("i"),
                  al_sym("val_v")
                )
              )
            )
          )
        )
      )
    )
  ));
}

/// Part 3 of Group D packed vector routines: `rt_w1d_f64_sum_chunk` .. `rt_w1d_f64_sum_chunk` (1 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p03() {
  return sexp(sexp(al_sym("routine"), "rt_w1d_f64_sum_chunk", sexp(
    sexp(al_sym("v"), al_sym("val")),
    sexp(al_sym("start"), al_sym("i64")),
    sexp(al_sym("m"), al_sym("i64")),
    sexp(al_sym("has_avx"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("f64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("impl"), sexp(
    al_sym("x86-64"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("cur"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5}),
                int64_t{16}
              ),
              sexp(al_sym("shl"), al_sym("start"), int64_t{3})
            )
          )
        ),
        sexp(
          al_sym("avx"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("!="), al_sym("avx"), int64_t{0}),
          sexp(al_sym(">="), al_sym("m"), int64_t{4})
        ),
        sexp(al_sym("tailcall"), "rt_w1x_f64_sum_avx", al_sym("cur"), al_sym("m"))
      ),
      sexp(al_sym("tailcall"), "rt_w1x_f64_sum_sse", al_sym("cur"), al_sym("m"))
    )
  ), sexp(
    al_sym("aarch64"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("cur"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5}),
                int64_t{16}
              ),
              sexp(al_sym("shl"), al_sym("start"), int64_t{3})
            )
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("has_avx"), int64_t{0}),
          sexp(al_sym("<"), al_sym("m"), int64_t{4})
        ),
        sexp(al_sym("tailcall"), "rt_w1x_f64_sum_sse", al_sym("cur"), al_sym("m"))
      ),
      sexp(al_sym("tailcall"), "rt_w1x_f64_sum_avx", al_sym("cur"), al_sym("m"))
    )
  ), sexp(al_sym("portable"), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("cur"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5}),
            int64_t{16}
          ),
          sexp(al_sym("shl"), al_sym("start"), int64_t{3})
        )
      )
    ),
    sexp(al_sym("k"), al_sym("i64"), int64_t{0}),
    sexp(al_sym("res"), al_sym("f64"), sexp(al_sym("f"), 0.0))
  ), sexp(
    al_sym("if"),
    sexp(al_sym(">="), al_sym("m"), int64_t{4}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("y00"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y01"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y02"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y03"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y10"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y11"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y12"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y13"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y20"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y21"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y22"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y23"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y30"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y31"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y32"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("y33"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("lim16"), al_sym("i64"), sexp(al_sym("and"), al_sym("m"), int64_t{-16}))
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("k"), al_sym("lim16")),
        sexp(
          al_sym("set!"),
          al_sym("y00"),
          sexp(
            al_sym("fadd"),
            al_sym("y00"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{0})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y01"),
          sexp(
            al_sym("fadd"),
            al_sym("y01"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{8})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y02"),
          sexp(
            al_sym("fadd"),
            al_sym("y02"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{16})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y03"),
          sexp(
            al_sym("fadd"),
            al_sym("y03"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{24})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y10"),
          sexp(
            al_sym("fadd"),
            al_sym("y10"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{32})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y11"),
          sexp(
            al_sym("fadd"),
            al_sym("y11"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{40})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y12"),
          sexp(
            al_sym("fadd"),
            al_sym("y12"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{48})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y13"),
          sexp(
            al_sym("fadd"),
            al_sym("y13"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{56})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y20"),
          sexp(
            al_sym("fadd"),
            al_sym("y20"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{64})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y21"),
          sexp(
            al_sym("fadd"),
            al_sym("y21"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{72})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y22"),
          sexp(
            al_sym("fadd"),
            al_sym("y22"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{80})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y23"),
          sexp(
            al_sym("fadd"),
            al_sym("y23"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{88})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y30"),
          sexp(
            al_sym("fadd"),
            al_sym("y30"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{96})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y31"),
          sexp(
            al_sym("fadd"),
            al_sym("y31"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{104})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y32"),
          sexp(
            al_sym("fadd"),
            al_sym("y32"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{112})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y33"),
          sexp(
            al_sym("fadd"),
            al_sym("y33"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{120})
          )
        ),
        sexp(al_sym("set!"), al_sym("cur"), sexp(al_sym("ptr+"), al_sym("cur"), int64_t{128})),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{16}))
      ),
      sexp(al_sym("set!"), al_sym("y00"), sexp(al_sym("fadd"), al_sym("y00"), al_sym("y10"))),
      sexp(al_sym("set!"), al_sym("y01"), sexp(al_sym("fadd"), al_sym("y01"), al_sym("y11"))),
      sexp(al_sym("set!"), al_sym("y02"), sexp(al_sym("fadd"), al_sym("y02"), al_sym("y12"))),
      sexp(al_sym("set!"), al_sym("y03"), sexp(al_sym("fadd"), al_sym("y03"), al_sym("y13"))),
      sexp(al_sym("set!"), al_sym("y20"), sexp(al_sym("fadd"), al_sym("y20"), al_sym("y30"))),
      sexp(al_sym("set!"), al_sym("y21"), sexp(al_sym("fadd"), al_sym("y21"), al_sym("y31"))),
      sexp(al_sym("set!"), al_sym("y22"), sexp(al_sym("fadd"), al_sym("y22"), al_sym("y32"))),
      sexp(al_sym("set!"), al_sym("y23"), sexp(al_sym("fadd"), al_sym("y23"), al_sym("y33"))),
      sexp(al_sym("set!"), al_sym("y00"), sexp(al_sym("fadd"), al_sym("y00"), al_sym("y20"))),
      sexp(al_sym("set!"), al_sym("y01"), sexp(al_sym("fadd"), al_sym("y01"), al_sym("y21"))),
      sexp(al_sym("set!"), al_sym("y02"), sexp(al_sym("fadd"), al_sym("y02"), al_sym("y22"))),
      sexp(al_sym("set!"), al_sym("y03"), sexp(al_sym("fadd"), al_sym("y03"), al_sym("y23"))),
      sexp(
        al_sym("while"),
        sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{4}), al_sym("m")),
        sexp(
          al_sym("set!"),
          al_sym("y00"),
          sexp(
            al_sym("fadd"),
            al_sym("y00"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{0})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y01"),
          sexp(
            al_sym("fadd"),
            al_sym("y01"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{8})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y02"),
          sexp(
            al_sym("fadd"),
            al_sym("y02"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{16})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("y03"),
          sexp(
            al_sym("fadd"),
            al_sym("y03"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{24})
          )
        ),
        sexp(al_sym("set!"), al_sym("cur"), sexp(al_sym("ptr+"), al_sym("cur"), int64_t{32})),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{4}))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("x0"), al_sym("f64"), sexp(al_sym("fadd"), al_sym("y00"), al_sym("y02"))),
          sexp(al_sym("x1"), al_sym("f64"), sexp(al_sym("fadd"), al_sym("y01"), al_sym("y03")))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{2}), al_sym("m")),
          sexp(
            al_sym("set!"),
            al_sym("x0"),
            sexp(
              al_sym("fadd"),
              al_sym("x0"),
              sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{0})
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("x1"),
            sexp(
              al_sym("fadd"),
              al_sym("x1"),
              sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{8})
            )
          ),
          sexp(al_sym("set!"), al_sym("cur"), sexp(al_sym("ptr+"), al_sym("cur"), int64_t{16})),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{2}))
        ),
        sexp(al_sym("set!"), al_sym("res"), sexp(al_sym("fadd"), al_sym("x0"), al_sym("x1"))),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("k"), al_sym("m")),
          sexp(
            al_sym("set!"),
            al_sym("res"),
            sexp(
              al_sym("fadd"),
              al_sym("res"),
              sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{0})
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("x00"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
        sexp(al_sym("x01"), al_sym("f64"), sexp(al_sym("f"), 0.0))
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{2}), al_sym("m")),
        sexp(
          al_sym("set!"),
          al_sym("x00"),
          sexp(
            al_sym("fadd"),
            al_sym("x00"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{0})
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("x01"),
          sexp(
            al_sym("fadd"),
            al_sym("x01"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{8})
          )
        ),
        sexp(al_sym("set!"), al_sym("cur"), sexp(al_sym("ptr+"), al_sym("cur"), int64_t{16})),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{2}))
      ),
      sexp(al_sym("set!"), al_sym("res"), sexp(al_sym("fadd"), al_sym("x00"), al_sym("x01"))),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("k"), al_sym("m")),
        sexp(
          al_sym("set!"),
          al_sym("res"),
          sexp(
            al_sym("fadd"),
            al_sym("res"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cur"), int64_t{0})
          )
        )
      )
    )
  ), sexp(al_sym("ret"), al_sym("res")))))));
}

/// Part 4 of Group D packed vector routines: `rt_w1d_f64_dot_chunk` .. `rt_w1d_f64_scale_lanes` (8 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p04() {
  return sexp(sexp(al_sym("routine"), "rt_w1d_f64_dot_chunk", sexp(
    sexp(al_sym("a"), al_sym("val")),
    sexp(al_sym("b"), al_sym("val")),
    sexp(al_sym("start"), al_sym("i64")),
    sexp(al_sym("m"), al_sym("i64")),
    sexp(al_sym("has_avx"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("f64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("impl"), sexp(
    al_sym("x86-64"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("ca"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{5}),
                int64_t{16}
              ),
              sexp(al_sym("shl"), al_sym("start"), int64_t{3})
            )
          )
        ),
        sexp(
          al_sym("cb"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{5}),
                int64_t{16}
              ),
              sexp(al_sym("shl"), al_sym("start"), int64_t{3})
            )
          )
        ),
        sexp(
          al_sym("avx"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("avx"), int64_t{0}),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("m"), int64_t{4}),
          sexp(al_sym("tailcall"), "rt_w1x_f64_dot_avx", al_sym("ca"), al_sym("cb"), al_sym("m"))
        )
      ),
      sexp(al_sym("tailcall"), "rt_w1x_f64_dot_sse", al_sym("ca"), al_sym("cb"), al_sym("m"))
    )
  ), sexp(
    al_sym("aarch64"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("ca"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{5}),
                int64_t{16}
              ),
              sexp(al_sym("shl"), al_sym("start"), int64_t{3})
            )
          )
        ),
        sexp(
          al_sym("cb"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{5}),
                int64_t{16}
              ),
              sexp(al_sym("shl"), al_sym("start"), int64_t{3})
            )
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("has_avx"), int64_t{0}),
          sexp(al_sym("<"), al_sym("m"), int64_t{4})
        ),
        sexp(al_sym("tailcall"), "rt_w1x_f64_dot_sse", al_sym("ca"), al_sym("cb"), al_sym("m"))
      ),
      sexp(al_sym("tailcall"), "rt_w1x_f64_dot_avx", al_sym("ca"), al_sym("cb"), al_sym("m"))
    )
  ), sexp(al_sym("portable"), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("ca"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{5}),
            int64_t{16}
          ),
          sexp(al_sym("shl"), al_sym("start"), int64_t{3})
        )
      )
    ),
    sexp(
      al_sym("cb"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{5}),
            int64_t{16}
          ),
          sexp(al_sym("shl"), al_sym("start"), int64_t{3})
        )
      )
    ),
    sexp(al_sym("k"), al_sym("i64"), int64_t{0}),
    sexp(al_sym("res"), al_sym("f64"), sexp(al_sym("f"), 0.0))
  ), sexp(al_sym("if"), sexp(al_sym(">="), al_sym("m"), int64_t{4}), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("y00"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y01"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y02"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y03"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y10"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y11"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y12"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y13"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y20"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y21"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y22"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y23"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y30"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y31"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y32"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("y33"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("lim16"), al_sym("i64"), sexp(al_sym("and"), al_sym("m"), int64_t{-16}))
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("k"), al_sym("lim16")),
      sexp(
        al_sym("set!"),
        al_sym("y00"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{0}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{0}),
          al_sym("y00")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y01"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{8}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{8}),
          al_sym("y01")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y02"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{16}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{16}),
          al_sym("y02")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y03"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{24}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{24}),
          al_sym("y03")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y10"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{32}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{32}),
          al_sym("y10")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y11"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{40}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{40}),
          al_sym("y11")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y12"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{48}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{48}),
          al_sym("y12")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y13"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{56}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{56}),
          al_sym("y13")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y20"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{64}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{64}),
          al_sym("y20")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y21"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{72}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{72}),
          al_sym("y21")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y22"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{80}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{80}),
          al_sym("y22")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y23"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{88}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{88}),
          al_sym("y23")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y30"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{96}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{96}),
          al_sym("y30")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y31"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{104}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{104}),
          al_sym("y31")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y32"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{112}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{112}),
          al_sym("y32")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y33"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{120}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{120}),
          al_sym("y33")
        )
      ),
      sexp(al_sym("set!"), al_sym("ca"), sexp(al_sym("ptr+"), al_sym("ca"), int64_t{128})),
      sexp(al_sym("set!"), al_sym("cb"), sexp(al_sym("ptr+"), al_sym("cb"), int64_t{128})),
      sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{16}))
    ),
    sexp(al_sym("set!"), al_sym("y00"), sexp(al_sym("fadd"), al_sym("y00"), al_sym("y10"))),
    sexp(al_sym("set!"), al_sym("y01"), sexp(al_sym("fadd"), al_sym("y01"), al_sym("y11"))),
    sexp(al_sym("set!"), al_sym("y02"), sexp(al_sym("fadd"), al_sym("y02"), al_sym("y12"))),
    sexp(al_sym("set!"), al_sym("y03"), sexp(al_sym("fadd"), al_sym("y03"), al_sym("y13"))),
    sexp(al_sym("set!"), al_sym("y20"), sexp(al_sym("fadd"), al_sym("y20"), al_sym("y30"))),
    sexp(al_sym("set!"), al_sym("y21"), sexp(al_sym("fadd"), al_sym("y21"), al_sym("y31"))),
    sexp(al_sym("set!"), al_sym("y22"), sexp(al_sym("fadd"), al_sym("y22"), al_sym("y32"))),
    sexp(al_sym("set!"), al_sym("y23"), sexp(al_sym("fadd"), al_sym("y23"), al_sym("y33"))),
    sexp(al_sym("set!"), al_sym("y00"), sexp(al_sym("fadd"), al_sym("y00"), al_sym("y20"))),
    sexp(al_sym("set!"), al_sym("y01"), sexp(al_sym("fadd"), al_sym("y01"), al_sym("y21"))),
    sexp(al_sym("set!"), al_sym("y02"), sexp(al_sym("fadd"), al_sym("y02"), al_sym("y22"))),
    sexp(al_sym("set!"), al_sym("y03"), sexp(al_sym("fadd"), al_sym("y03"), al_sym("y23"))),
    sexp(
      al_sym("while"),
      sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{4}), al_sym("m")),
      sexp(
        al_sym("set!"),
        al_sym("y00"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{0}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{0}),
          al_sym("y00")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y01"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{8}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{8}),
          al_sym("y01")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y02"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{16}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{16}),
          al_sym("y02")
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("y03"),
        sexp(
          al_sym("fma"),
          sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{24}),
          sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{24}),
          al_sym("y03")
        )
      ),
      sexp(al_sym("set!"), al_sym("ca"), sexp(al_sym("ptr+"), al_sym("ca"), int64_t{32})),
      sexp(al_sym("set!"), al_sym("cb"), sexp(al_sym("ptr+"), al_sym("cb"), int64_t{32})),
      sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{4}))
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("x0"), al_sym("f64"), sexp(al_sym("fadd"), al_sym("y00"), al_sym("y02"))),
        sexp(al_sym("x1"), al_sym("f64"), sexp(al_sym("fadd"), al_sym("y01"), al_sym("y03")))
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{2}), al_sym("m")),
        sexp(
          al_sym("set!"),
          al_sym("x0"),
          sexp(
            al_sym("fadd"),
            al_sym("x0"),
            sexp(
              al_sym("fmul"),
              sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{0}),
              sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{0})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("x1"),
          sexp(
            al_sym("fadd"),
            al_sym("x1"),
            sexp(
              al_sym("fmul"),
              sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{8}),
              sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{8})
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("ca"), sexp(al_sym("ptr+"), al_sym("ca"), int64_t{16})),
        sexp(al_sym("set!"), al_sym("cb"), sexp(al_sym("ptr+"), al_sym("cb"), int64_t{16})),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{2}))
      ),
      sexp(al_sym("set!"), al_sym("res"), sexp(al_sym("fadd"), al_sym("x0"), al_sym("x1"))),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("k"), al_sym("m")),
        sexp(
          al_sym("set!"),
          al_sym("res"),
          sexp(
            al_sym("fadd"),
            al_sym("res"),
            sexp(
              al_sym("fmul"),
              sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{0}),
              sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{0})
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("x00"), al_sym("f64"), sexp(al_sym("f"), 0.0)),
      sexp(al_sym("x01"), al_sym("f64"), sexp(al_sym("f"), 0.0))
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{2}), al_sym("m")),
      sexp(
        al_sym("set!"),
        al_sym("x00"),
        sexp(
          al_sym("fadd"),
          al_sym("x00"),
          sexp(
            al_sym("fmul"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{0}),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{0})
          )
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("x01"),
        sexp(
          al_sym("fadd"),
          al_sym("x01"),
          sexp(
            al_sym("fmul"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{8}),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{8})
          )
        )
      ),
      sexp(al_sym("set!"), al_sym("ca"), sexp(al_sym("ptr+"), al_sym("ca"), int64_t{16})),
      sexp(al_sym("set!"), al_sym("cb"), sexp(al_sym("ptr+"), al_sym("cb"), int64_t{16})),
      sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{2}))
    ),
    sexp(al_sym("set!"), al_sym("res"), sexp(al_sym("fadd"), al_sym("x00"), al_sym("x01"))),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("k"), al_sym("m")),
      sexp(
        al_sym("set!"),
        al_sym("res"),
        sexp(
          al_sym("fadd"),
          al_sym("res"),
          sexp(
            al_sym("fmul"),
            sexp(al_sym("load"), al_sym("f64"), al_sym("ca"), int64_t{0}),
            sexp(al_sym("load"), al_sym("f64"), al_sym("cb"), int64_t{0})
          )
        )
      )
    )
  )), sexp(al_sym("ret"), al_sym("res")))))), sexp(
    al_sym("routine"),
    "rt_b_f64_vec_sum",
    sexp(sexp(al_sym("v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("s"),
          al_sym("f64"),
          sexp(al_sym("call"), "rt_b_f64_vec_sum_u", al_sym("v"))
        )
      ),
      sexp(al_sym("tailcall"), "rt_f64_box", al_sym("s"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_f64_add_lanes",
    al_sym("ew-lanes"),
    "rt_w1x_f64_add_sse",
    "rt_w1x_f64_add_avx",
    al_sym("f64"),
    al_sym("fadd"),
    int64_t{8},
    int64_t{16},
    int64_t{24},
    int64_t{32}
  ), sexp(
    al_sym("routine"),
    "rt_w1d_f64_ew_slow",
    sexp(
      sexp(al_sym("a"), al_sym("val")),
      sexp(al_sym("b"), al_sym("val")),
      sexp(al_sym("na"), al_sym("i64")),
      sexp(al_sym("is_mul"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
      sexp(
        al_sym("call-void"),
        "rt_w1d_sb_charge",
        sexp(al_sym("+"), al_sym("na"), int64_t{1})
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("totb"),
          al_sym("i64"),
          sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("na"), int64_t{3}))
        ),
        sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
        sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        al_sym("pp"),
        int64_t{0},
        sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{56})
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("na")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("is_mul"), int64_t{0}),
        sexp(
          al_sym("tailcall"),
          "rt_w1d_f64_add_lanes",
          sexp(al_sym("+"), al_sym("p"), int64_t{16}),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{11}),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{11}),
          al_sym("na"),
          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1d_f64_mul_lanes",
          sexp(al_sym("+"), al_sym("p"), int64_t{16}),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{11}),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{11}),
          al_sym("na"),
          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_b_f64_vec_add",
    al_sym("ew-fast-64"),
    int64_t{56},
    "rt_w1d_err_not_f64v_val",
    int64_t{0},
    "rt_w1d_f64_add_lanes"
  ), sexp(
    al_sym("routine"),
    "rt_w1d_f64_mul_lanes",
    al_sym("ew-lanes"),
    "rt_w1x_f64_mul_sse",
    "rt_w1x_f64_mul_avx",
    al_sym("f64"),
    al_sym("fmul"),
    int64_t{8},
    int64_t{16},
    int64_t{24},
    int64_t{32}
  ), sexp(
    al_sym("routine"),
    "rt_b_f64_vec_mul",
    al_sym("ew-fast-64"),
    int64_t{56},
    "rt_w1d_err_not_f64v_val",
    int64_t{1},
    "rt_w1d_f64_mul_lanes"
  ), sexp(
    al_sym("routine"),
    "rt_w1d_f64_scale_lanes",
    sexp(
      sexp(al_sym("dp"), al_sym("i64")),
      sexp(al_sym("pv"), al_sym("i64")),
      sexp(al_sym("n"), al_sym("i64")),
      sexp(al_sym("sc"), al_sym("f64"))
    ),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("impl"),
      sexp(
        al_sym("x86-64"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_f64_scale_sse",
            al_sym("dp"),
            al_sym("pv"),
            al_sym("n"),
            al_sym("sc")
          )
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1x_f64_scale_avx",
          al_sym("dp"),
          al_sym("pv"),
          al_sym("n"),
          al_sym("sc")
        )
      ),
      sexp(
        al_sym("aarch64"),
        sexp(
          al_sym("tailcall"),
          "rt_w1x_f64_scale_sse",
          al_sym("dp"),
          al_sym("pv"),
          al_sym("n"),
          al_sym("sc")
        )
      ),
      sexp(
        al_sym("portable"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("d"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("dp"))),
            sexp(al_sym("x"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pv"))),
            sexp(al_sym("k"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{2}))
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym(">"), al_sym("k"), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("f64"),
              al_sym("d"),
              int64_t{0},
              sexp(
                al_sym("fmul"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{0}),
                al_sym("sc")
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("f64"),
              al_sym("d"),
              int64_t{8},
              sexp(
                al_sym("fmul"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{8}),
                al_sym("sc")
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("f64"),
              al_sym("d"),
              int64_t{16},
              sexp(
                al_sym("fmul"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{16}),
                al_sym("sc")
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("f64"),
              al_sym("d"),
              int64_t{24},
              sexp(
                al_sym("fmul"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{24}),
                al_sym("sc")
              )
            ),
            sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), int64_t{32})),
            sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), int64_t{32})),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
          ),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("and"), al_sym("n"), int64_t{3})),
          sexp(
            al_sym("while"),
            sexp(al_sym(">"), al_sym("k"), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("f64"),
              al_sym("d"),
              int64_t{0},
              sexp(
                al_sym("fmul"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{0}),
                al_sym("sc")
              )
            ),
            sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), int64_t{8})),
            sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), int64_t{8})),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
          ),
          sexp(al_sym("ret"))
        )
      )
    )
  ));
}

/// Part 5 of Group D packed vector routines: `rt_b_f64_vec_scale` .. `rt_w1d_f64_vec_make_slow` (11 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p05() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_scale",
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("s"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v"))),
          sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("s")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{56}
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("wv"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("ws"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{216}
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1n_err_not_f64_val", al_sym("ws"))
        ),
        sexp(
          al_sym("tailcall"),
          "rt_b_f64_vec_scale_u",
          al_sym("v"),
          sexp(
            al_sym("load"),
            al_sym("f64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("ws"), int64_t{5})),
            int64_t{8}
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_dot",
      sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("s"),
            al_sym("f64"),
            sexp(al_sym("call"), "rt_b_f64_vec_dot_u", al_sym("a"), al_sym("b"))
          )
        ),
        sexp(al_sym("tailcall"), "rt_f64_box", al_sym("s"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f64_axpy_lanes",
      sexp(
        sexp(al_sym("dp"), al_sym("i64")),
        sexp(al_sym("px"), al_sym("i64")),
        sexp(al_sym("py"), al_sym("i64")),
        sexp(al_sym("nf"), al_sym("i64")),
        sexp(al_sym("nu"), al_sym("i64")),
        sexp(al_sym("sc"), al_sym("f64")),
        sexp(al_sym("res"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("x86-64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                int64_t{0}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("nf"), int64_t{0}),
              sexp(
                al_sym("tailcall"),
                "rt_w1x_f64_axpy_avx",
                al_sym("dp"),
                al_sym("px"),
                al_sym("py"),
                al_sym("nf"),
                al_sym("nu"),
                al_sym("sc"),
                al_sym("res")
              )
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_f64_axpy_sse",
            al_sym("dp"),
            al_sym("px"),
            al_sym("py"),
            sexp(al_sym("+"), sexp(al_sym("shl"), al_sym("nf"), int64_t{2}), al_sym("nu")),
            al_sym("sc"),
            al_sym("res")
          )
        ),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("nf"), int64_t{0}),
            sexp(
              al_sym("tailcall"),
              "rt_w1x_f64_axpy_avx",
              al_sym("dp"),
              al_sym("px"),
              al_sym("py"),
              al_sym("nf"),
              al_sym("nu"),
              al_sym("sc"),
              al_sym("res")
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_f64_axpy_sse",
            al_sym("dp"),
            al_sym("px"),
            al_sym("py"),
            al_sym("nu"),
            al_sym("sc"),
            al_sym("res")
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("d"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("dp"))),
              sexp(al_sym("x"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("px"))),
              sexp(al_sym("y"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("py"))),
              sexp(
                al_sym("tot"),
                al_sym("i64"),
                sexp(al_sym("+"), sexp(al_sym("shl"), al_sym("nf"), int64_t{2}), al_sym("nu"))
              ),
              sexp(al_sym("k"), al_sym("i64"), sexp(al_sym("shr"), al_sym("tot"), int64_t{2}))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym(">"), al_sym("k"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("f64"),
                al_sym("d"),
                int64_t{0},
                sexp(
                  al_sym("fma"),
                  al_sym("sc"),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{0}),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("y"), int64_t{0})
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("f64"),
                al_sym("d"),
                int64_t{8},
                sexp(
                  al_sym("fma"),
                  al_sym("sc"),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{8}),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("y"), int64_t{8})
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("f64"),
                al_sym("d"),
                int64_t{16},
                sexp(
                  al_sym("fma"),
                  al_sym("sc"),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{16}),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("y"), int64_t{16})
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("f64"),
                al_sym("d"),
                int64_t{24},
                sexp(
                  al_sym("fma"),
                  al_sym("sc"),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{24}),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("y"), int64_t{24})
                )
              ),
              sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), int64_t{32})),
              sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), int64_t{32})),
              sexp(al_sym("set!"), al_sym("y"), sexp(al_sym("ptr+"), al_sym("y"), int64_t{32})),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
            ),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("and"), al_sym("tot"), int64_t{3})),
            sexp(
              al_sym("while"),
              sexp(al_sym(">"), al_sym("k"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("f64"),
                al_sym("d"),
                int64_t{0},
                sexp(
                  al_sym("fadd"),
                  sexp(
                    al_sym("fmul"),
                    sexp(al_sym("load"), al_sym("f64"), al_sym("x"), int64_t{0}),
                    al_sym("sc")
                  ),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("y"), int64_t{0})
                )
              ),
              sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), int64_t{8})),
              sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), int64_t{8})),
              sexp(al_sym("set!"), al_sym("y"), sexp(al_sym("ptr+"), al_sym("y"), int64_t{8})),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
            ),
            sexp(al_sym("ret"), al_sym("res"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f64_vec_axpy",
      sexp(
        sexp(al_sym("a"), al_sym("val")),
        sexp(al_sym("x"), al_sym("val")),
        sexp(al_sym("y"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("a")))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{216}
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1n_err_not_f64_val", al_sym("wa"))
        ),
        sexp(
          al_sym("tailcall"),
          "rt_b_f64_vec_axpy_u",
          sexp(
            al_sym("load"),
            al_sym("f64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
            int64_t{8}
          ),
          al_sym("x"),
          al_sym("y")
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_fbip_f64_vec_axpy",
      sexp(
        sexp(al_sym("a"), al_sym("val")),
        sexp(al_sym("x"), al_sym("val")),
        sexp(al_sym("y"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("a")))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{216}
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1n_err_not_f64_val", al_sym("wa"))
        ),
        sexp(
          al_sym("tailcall"),
          "rt_fbip_f64_vec_axpy_u",
          sexp(
            al_sym("load"),
            al_sym("f64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
            int64_t{8}
          ),
          al_sym("x"),
          al_sym("y")
        )
      )
    ),
    sexp(al_sym("routine"), "rt_b_f32_vecp", al_sym("vecp"), int64_t{88}),
    sexp(
      al_sym("routine"),
      "rt_b_f32_vec_len",
      al_sym("len"),
      int64_t{88},
      "rt_w1d_err_not_f32v_val"
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f32_vec_make_slow",
      al_sym("make32-slow"),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(al_sym("call"), "rt_w1d_val_to_f32_bits", al_sym("init"))
      ),
      int64_t{88}
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f32_vec_make",
      sexp(sexp(al_sym("n_v"), al_sym("val")), sexp(al_sym("init"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("n_v")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wn"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>"), al_sym("n"), int64_t{134217724}),
            sexp(al_sym("tailcall"), "rt_w1d_err_vsz_val", int64_t{134217724})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(al_sym("tailcall"), "rt_w1d_f32_vec_make_slow", al_sym("n"), al_sym("init"))
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("init"))),
              sexp(al_sym("tg"), al_sym("i64"), sexp(al_sym("and"), al_sym("wi"), int64_t{7})),
              sexp(al_sym("u32"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{-5}),
                    int64_t{248}
                  ),
                  int64_t{216}
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("u32"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("f32->bits"),
                    sexp(
                      al_sym("f64->f32"),
                      sexp(al_sym("load"), al_sym("f64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{3})
                    )
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("iv"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("u>"),
                      sexp(al_sym("+"), al_sym("iv"), int64_t{16777216}),
                      int64_t{33554432}
                    ),
                    sexp(
                      al_sym("tailcall"),
                      "rt_w1d_f32_vec_make_slow",
                      al_sym("n"),
                      sexp(al_sym("i64->val"), al_sym("wi"))
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("u32"),
                    sexp(
                      al_sym("zext"),
                      al_sym("i64"),
                      sexp(
                        al_sym("f32->bits"),
                        sexp(al_sym("f64->f32"), sexp(al_sym("i64->f64"), al_sym("iv")))
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1d_f32_vec_make_slow",
                  al_sym("n"),
                  sexp(al_sym("i64->val"), al_sym("wi"))
                )
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("totb"),
                  al_sym("i64"),
                  sexp(
                    al_sym("and"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
                      int64_t{7}
                    ),
                    int64_t{-8}
                  )
                ),
                sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                sexp(al_sym("lim"), al_sym("i64"), sexp(al_sym("hl-get"))),
                sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
                  sexp(al_sym("u>"), al_sym("nxt"), al_sym("lim"))
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1d_f32_vec_make_slow",
                  al_sym("n"),
                  sexp(al_sym("i64->val"), al_sym("wi"))
                )
              ),
              sexp(al_sym("hp-set"), al_sym("nxt")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur"))),
                  sexp(
                    al_sym("w64"),
                    al_sym("i64"),
                    sexp(al_sym("or"), al_sym("u32"), sexp(al_sym("shl"), al_sym("u32"), int64_t{32}))
                  ),
                  sexp(
                    al_sym("dp"),
                    al_sym("ptr"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{16}))
                  ),
                  sexp(al_sym("nw"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{1}))
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  al_sym("pp"),
                  int64_t{0},
                  sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{88})
                ),
                sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("n"), int64_t{1}), int64_t{0}),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("dp"),
                    sexp(al_sym("shl"), al_sym("nw"), int64_t{3}),
                    al_sym("u32")
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("nw"), int64_t{24}),
                  sexp(
                    al_sym("tailcall"),
                    "rt_w1x_fill64",
                    al_sym("dp"),
                    al_sym("nw"),
                    al_sym("w64"),
                    sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("q"), al_sym("i64"), al_sym("nw"))),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">="), al_sym("q"), int64_t{4}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("w64")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{8}, al_sym("w64")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{16}, al_sym("w64")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{24}, al_sym("w64")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{32})),
                    sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("-"), al_sym("q"), int64_t{4}))
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">"), al_sym("q"), int64_t{0}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("w64")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{8})),
                    sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("-"), al_sym("q"), int64_t{1}))
                  )
                ),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f32_vec_from_list",
      al_sym("from-list-z"),
      int64_t{134217724},
      sexp(
        al_sym("and"),
        sexp(
          al_sym("+"),
          sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("n"), int64_t{4})),
          int64_t{7}
        ),
        int64_t{-8}
      ),
      int64_t{88},
      al_sym("fb"),
      al_sym("i32"),
      sexp(al_sym("call"), "rt_w1d_val_to_f32_bits", al_sym("el")),
      int64_t{4}
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f64_vec_make_slow",
      sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("init"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(
          al_sym("call-void"),
          "rt_w1d_sb_charge",
          sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("n"), int64_t{6}), int64_t{1})
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("bits"),
            al_sym("i64"),
            sexp(al_sym("f64->bits"), sexp(al_sym("call"), "rt_w1d_val_to_f64", al_sym("init")))
          ),
          sexp(
            al_sym("totb"),
            al_sym("i64"),
            sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
          ),
          sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
          sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
          sexp(
            al_sym("dp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16}))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("pp"),
          int64_t{0},
          sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{56})
        ),
        sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("bits"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("memset"),
              al_sym("dp"),
              sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
              sexp(al_sym("shl"), al_sym("n"), int64_t{3})
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
            )
          )
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1x_fill64",
          al_sym("dp"),
          al_sym("n"),
          al_sym("bits"),
          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
        )
      )
    )
  );
}

/// Part 6 of Group D packed vector routines: `rt_b_f64_vec_make` .. `rt_w1d_f32_dot4_lanes` (8 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p06() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_b_f64_vec_make",
    sexp(sexp(al_sym("n_v"), al_sym("val")), sexp(al_sym("init"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("n_v")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wn"), int64_t{3}))),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>"), al_sym("n"), int64_t{33554432}),
          sexp(al_sym("tailcall"), "rt_w1d_err_vsz_val", int64_t{33554432})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(al_sym("tailcall"), "rt_w1d_f64_vec_make_slow", al_sym("n"), al_sym("init"))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("init"))),
            sexp(al_sym("tg"), al_sym("i64"), sexp(al_sym("and"), al_sym("wi"), int64_t{7})),
            sexp(al_sym("bits"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("tg"), int64_t{5}),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{-5}),
                  int64_t{248}
                ),
                int64_t{216}
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("bits"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{3})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
              sexp(
                al_sym("set!"),
                al_sym("bits"),
                sexp(
                  al_sym("f64->bits"),
                  sexp(al_sym("i64->f64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))
                )
              ),
              sexp(
                al_sym("tailcall"),
                "rt_w1d_f64_vec_make_slow",
                al_sym("n"),
                sexp(al_sym("i64->val"), al_sym("wi"))
              )
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("totb"),
                al_sym("i64"),
                sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("u>="), al_sym("totb"), int64_t{1048576}),
                sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("non-main")), int64_t{2})
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("sp"),
                    al_sym("i64"),
                    sexp(
                      al_sym("call"),
                      "rt_w1s_worker_slab_alloc",
                      al_sym("totb"),
                      int64_t{56},
                      al_sym("n")
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("sp"), int64_t{0}),
                  sexp(
                    al_sym("tailcall"),
                    "rt_w1x_fill64",
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("sp"), int64_t{16})),
                    al_sym("n"),
                    al_sym("bits"),
                    sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("sp"), int64_t{5}))
                  )
                )
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
                  sexp(al_sym("u>"), al_sym("nxt"), sexp(al_sym("hl-get")))
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1d_f64_vec_make_slow",
                  al_sym("n"),
                  sexp(al_sym("i64->val"), al_sym("wi"))
                )
              ),
              sexp(al_sym("hp-set"), al_sym("nxt")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur"))),
                  sexp(
                    al_sym("dp"),
                    al_sym("ptr"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{16}))
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  al_sym("pp"),
                  int64_t{0},
                  sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{56})
                ),
                sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("n"), int64_t{24}),
                  sexp(
                    al_sym("tailcall"),
                    "rt_w1x_fill64",
                    al_sym("dp"),
                    al_sym("n"),
                    al_sym("bits"),
                    sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("k"), al_sym("i64"), al_sym("n"))),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">="), al_sym("k"), int64_t{8}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("bits")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{8}, al_sym("bits")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{16}, al_sym("bits")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{24}, al_sym("bits")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{32}, al_sym("bits")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{40}, al_sym("bits")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{48}, al_sym("bits")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{56}, al_sym("bits")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{64})),
                    sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{8}))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">="), al_sym("k"), int64_t{4}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("bits")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{8}, al_sym("bits")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{16}, al_sym("bits")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{24}, al_sym("bits")),
                      sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{32})),
                      sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{4}))
                    )
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">"), al_sym("k"), int64_t{0}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("bits")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{8})),
                    sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
                  )
                ),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                )
              )
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_b_f32_vec_ref",
    al_sym("ref"),
    "rt_w1d_err_not_f32v_val",
    int64_t{88},
    sexp(
      al_sym("tailcall"),
      "rt_f64_box",
      sexp(
        al_sym("f32->f64"),
        sexp(al_sym("loadx"), al_sym("f32"), al_sym("ov"), al_sym("i"), int64_t{4}, int64_t{11})
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_f32_vec_set_slow",
    al_sym("set-slow"),
    sexp(al_sym("val_v"), al_sym("val")),
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("n"),
        al_sym("i64"),
        sexp(
          al_sym("load"),
          al_sym("i64"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
          ),
          int64_t{8}
        )
      ),
      sexp(
        al_sym("fb"),
        al_sym("i32"),
        sexp(al_sym("call"), "rt_w1d_val_to_f32_bits", al_sym("val_v"))
      )
    ),
    sexp(
      al_sym("and"),
      sexp(
        al_sym("+"),
        sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
        int64_t{7}
      ),
      int64_t{-8}
    ),
    int64_t{88},
    al_sym("i32"),
    int64_t{4},
    al_sym("fb")
  ), sexp(
    al_sym("routine"),
    "rt_b_f32_vec_set",
    al_sym("set"),
    "rt_w1d_err_not_f32v_val",
    int64_t{88},
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v")))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                int64_t{0}
              ),
              int64_t{248}
            ),
            int64_t{216}
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("fb"),
              al_sym("i32"),
              sexp(
                al_sym("f32->bits"),
                sexp(
                  al_sym("f64->f32"),
                  sexp(
                    al_sym("load"),
                    al_sym("f64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                    int64_t{8}
                  )
                )
              )
            ),
            sexp(
              al_sym("totb"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
                  int64_t{7}
                ),
                int64_t{-8}
              )
            ),
            sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
            sexp(al_sym("lim"), al_sym("i64"), sexp(al_sym("hl-get"))),
            sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("u>="), al_sym("nxt"), al_sym("cur")),
              sexp(al_sym("u<="), al_sym("nxt"), al_sym("lim"))
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("hp-set"), al_sym("nxt")),
              sexp(
                al_sym("memcpy"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{8})),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("ov"), int64_t{8})),
                sexp(al_sym("-"), al_sym("totb"), int64_t{8})
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("cur")),
                int64_t{0},
                sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{88})
              ),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("cur")),
                al_sym("i"),
                int64_t{4},
                int64_t{16},
                al_sym("fb")
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
              )
            )
          )
        )
      ),
      sexp(
        al_sym("tailcall"),
        "rt_w1d_f32_vec_set_slow",
        al_sym("v"),
        al_sym("i"),
        al_sym("val_v")
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_fbip_f32_vec_set_slow",
    al_sym("fbip-slow"),
    al_sym("fb"),
    al_sym("i32"),
    "rt_w1d_val_to_f32_bits",
    int64_t{4}
  ), sexp(
    al_sym("routine"),
    "rt_fbip_f32_vec_set",
    al_sym("fbip"),
    "rt_b_f32_vec_set",
    "rt_w1d_err_not_f32v_val",
    int64_t{88},
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("val_v")))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                int64_t{0}
              ),
              int64_t{248}
            ),
            int64_t{216}
          )
        ),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("storex"),
            al_sym("i32"),
            sexp(al_sym("i64->ptr"), al_sym("ov")),
            al_sym("i"),
            int64_t{4},
            int64_t{16},
            sexp(
              al_sym("f32->bits"),
              sexp(
                al_sym("f64->f32"),
                sexp(
                  al_sym("load"),
                  al_sym("f64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
                  int64_t{8}
                )
              )
            )
          ),
          sexp(al_sym("ret"), al_sym("v"))
        )
      ),
      sexp(
        al_sym("tailcall"),
        "rt_w1d_fbip_f32_vec_set_slow",
        al_sym("v"),
        al_sym("i"),
        al_sym("val_v")
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_f32_sum4_lanes",
    sexp(
      sexp(al_sym("p"), al_sym("i64")),
      sexp(al_sym("nb"), al_sym("i64")),
      sexp(al_sym("out"), al_sym("i64"))
    ),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("c"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
        sexp(al_sym("k"), al_sym("i64"), al_sym("nb")),
        sexp(
          al_sym("s0"),
          al_sym("f64"),
          sexp(al_sym("load"), al_sym("f64"), sexp(al_sym("i64->ptr"), al_sym("out")), int64_t{0})
        ),
        sexp(
          al_sym("s1"),
          al_sym("f64"),
          sexp(al_sym("load"), al_sym("f64"), sexp(al_sym("i64->ptr"), al_sym("out")), int64_t{8})
        ),
        sexp(
          al_sym("s2"),
          al_sym("f64"),
          sexp(
            al_sym("load"),
            al_sym("f64"),
            sexp(al_sym("i64->ptr"), al_sym("out")),
            int64_t{16}
          )
        ),
        sexp(
          al_sym("s3"),
          al_sym("f64"),
          sexp(
            al_sym("load"),
            al_sym("f64"),
            sexp(al_sym("i64->ptr"), al_sym("out")),
            int64_t{24}
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym(">"), al_sym("k"), int64_t{0}),
        sexp(
          al_sym("set!"),
          al_sym("s0"),
          sexp(
            al_sym("fadd"),
            al_sym("s0"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("c"), int64_t{0}))
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("s1"),
          sexp(
            al_sym("fadd"),
            al_sym("s1"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("c"), int64_t{4}))
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("s2"),
          sexp(
            al_sym("fadd"),
            al_sym("s2"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("c"), int64_t{8}))
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("s3"),
          sexp(
            al_sym("fadd"),
            al_sym("s3"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("c"), int64_t{12}))
          )
        ),
        sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("ptr+"), al_sym("c"), int64_t{64})),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("o"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("out")))),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{0}, al_sym("s0")),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{8}, al_sym("s1")),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{16}, al_sym("s2")),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{24}, al_sym("s3"))
      ),
      sexp(al_sym("ret"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_f32_dot4_lanes",
    sexp(
      sexp(al_sym("pa"), al_sym("i64")),
      sexp(al_sym("pb"), al_sym("i64")),
      sexp(al_sym("nb"), al_sym("i64")),
      sexp(al_sym("out"), al_sym("i64"))
    ),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("ca"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pa"))),
        sexp(al_sym("cb"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pb"))),
        sexp(al_sym("k"), al_sym("i64"), al_sym("nb")),
        sexp(
          al_sym("s0"),
          al_sym("f64"),
          sexp(al_sym("load"), al_sym("f64"), sexp(al_sym("i64->ptr"), al_sym("out")), int64_t{0})
        ),
        sexp(
          al_sym("s1"),
          al_sym("f64"),
          sexp(al_sym("load"), al_sym("f64"), sexp(al_sym("i64->ptr"), al_sym("out")), int64_t{8})
        ),
        sexp(
          al_sym("s2"),
          al_sym("f64"),
          sexp(
            al_sym("load"),
            al_sym("f64"),
            sexp(al_sym("i64->ptr"), al_sym("out")),
            int64_t{16}
          )
        ),
        sexp(
          al_sym("s3"),
          al_sym("f64"),
          sexp(
            al_sym("load"),
            al_sym("f64"),
            sexp(al_sym("i64->ptr"), al_sym("out")),
            int64_t{24}
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym(">"), al_sym("k"), int64_t{0}),
        sexp(
          al_sym("set!"),
          al_sym("s0"),
          sexp(
            al_sym("fma"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("ca"), int64_t{0})),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("cb"), int64_t{0})),
            al_sym("s0")
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("s1"),
          sexp(
            al_sym("fma"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("ca"), int64_t{4})),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("cb"), int64_t{4})),
            al_sym("s1")
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("s2"),
          sexp(
            al_sym("fma"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("ca"), int64_t{8})),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("cb"), int64_t{8})),
            al_sym("s2")
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("s3"),
          sexp(
            al_sym("fma"),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("ca"), int64_t{12})),
            sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("cb"), int64_t{12})),
            al_sym("s3")
          )
        ),
        sexp(al_sym("set!"), al_sym("ca"), sexp(al_sym("ptr+"), al_sym("ca"), int64_t{64})),
        sexp(al_sym("set!"), al_sym("cb"), sexp(al_sym("ptr+"), al_sym("cb"), int64_t{64})),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("o"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("out")))),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{0}, al_sym("s0")),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{8}, al_sym("s1")),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{16}, al_sym("s2")),
        sexp(al_sym("store"), al_sym("f64"), al_sym("o"), int64_t{24}, al_sym("s3"))
      ),
      sexp(al_sym("ret"))
    )
  ));
}

/// Part 7 of Group D packed vector routines: `rt_w1d_f32_red_tiled` .. `rt_w1d_f32_red_chunk` (2 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p07() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_w1d_f32_red_tiled",
    sexp(
      sexp(al_sym("ca"), al_sym("i64")),
      sexp(al_sym("cb"), al_sym("i64")),
      sexp(al_sym("nb"), al_sym("i64")),
      sexp(al_sym("dot"), al_sym("i64")),
      sexp(al_sym("yi"), al_sym("i64"))
    ),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("y"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("yi"))),
        sexp(al_sym("j"), al_sym("i64"), int64_t{0}),
        sexp(true, al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("j"), int64_t{16}),
        sexp(
          al_sym("storex"),
          al_sym("i64"),
          al_sym("y"),
          al_sym("j"),
          int64_t{8},
          int64_t{0},
          int64_t{0}
        ),
        sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), true, al_sym("nb")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("tb"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), sexp(al_sym("-"), al_sym("nb"), true), int64_t{128}),
                sexp(al_sym("-"), al_sym("nb"), true),
                int64_t{128}
              )
            ),
            sexp(al_sym("off"), al_sym("i64"), sexp(al_sym("shl"), true, int64_t{6}))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("dot"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_dot4_lanes",
                sexp(al_sym("+"), al_sym("ca"), al_sym("off")),
                sexp(al_sym("+"), al_sym("cb"), al_sym("off")),
                al_sym("tb"),
                al_sym("yi")
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_dot4_lanes",
                sexp(al_sym("+"), al_sym("ca"), sexp(al_sym("+"), al_sym("off"), int64_t{16})),
                sexp(al_sym("+"), al_sym("cb"), sexp(al_sym("+"), al_sym("off"), int64_t{16})),
                al_sym("tb"),
                sexp(al_sym("+"), al_sym("yi"), int64_t{32})
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_dot4_lanes",
                sexp(al_sym("+"), al_sym("ca"), sexp(al_sym("+"), al_sym("off"), int64_t{32})),
                sexp(al_sym("+"), al_sym("cb"), sexp(al_sym("+"), al_sym("off"), int64_t{32})),
                al_sym("tb"),
                sexp(al_sym("+"), al_sym("yi"), int64_t{64})
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_dot4_lanes",
                sexp(al_sym("+"), al_sym("ca"), sexp(al_sym("+"), al_sym("off"), int64_t{48})),
                sexp(al_sym("+"), al_sym("cb"), sexp(al_sym("+"), al_sym("off"), int64_t{48})),
                al_sym("tb"),
                sexp(al_sym("+"), al_sym("yi"), int64_t{96})
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_sum4_lanes",
                sexp(al_sym("+"), al_sym("ca"), al_sym("off")),
                al_sym("tb"),
                al_sym("yi")
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_sum4_lanes",
                sexp(al_sym("+"), al_sym("ca"), sexp(al_sym("+"), al_sym("off"), int64_t{16})),
                al_sym("tb"),
                sexp(al_sym("+"), al_sym("yi"), int64_t{32})
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_sum4_lanes",
                sexp(al_sym("+"), al_sym("ca"), sexp(al_sym("+"), al_sym("off"), int64_t{32})),
                al_sym("tb"),
                sexp(al_sym("+"), al_sym("yi"), int64_t{64})
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_f32_sum4_lanes",
                sexp(al_sym("+"), al_sym("ca"), sexp(al_sym("+"), al_sym("off"), int64_t{48})),
                al_sym("tb"),
                sexp(al_sym("+"), al_sym("yi"), int64_t{96})
              )
            )
          ),
          sexp(al_sym("set!"), true, sexp(al_sym("+"), true, al_sym("tb")))
        )
      ),
      sexp(al_sym("ret"))
    )
  ), sexp(al_sym("routine"), "rt_w1d_f32_red_chunk", sexp(
    sexp(al_sym("a"), al_sym("val")),
    sexp(al_sym("b"), al_sym("val")),
    sexp(al_sym("start"), al_sym("i64")),
    sexp(al_sym("m"), al_sym("i64")),
    sexp(al_sym("has_avx"), al_sym("i64")),
    sexp(al_sym("dot"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("f64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("impl"), sexp(
    al_sym("x86-64"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("ca"),
          al_sym("i64"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{5}),
              int64_t{16}
            ),
            sexp(al_sym("shl"), al_sym("start"), int64_t{2})
          )
        ),
        sexp(
          al_sym("cb"),
          al_sym("i64"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{5}),
              int64_t{16}
            ),
            sexp(al_sym("shl"), al_sym("start"), int64_t{2})
          )
        ),
        sexp(
          al_sym("avx"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("avx"), int64_t{0}),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("m"), int64_t{8}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("dot"), int64_t{0}),
              sexp(al_sym("tailcall"), "rt_w1x_f32_dot_avx", al_sym("ca"), al_sym("cb"), al_sym("m"))
            ),
            sexp(al_sym("tailcall"), "rt_w1x_f32_sum_avx", al_sym("ca"), al_sym("m"))
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("pa"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("ca"))),
          sexp(al_sym("pb"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cb"))),
          sexp(al_sym("k"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("acc"), al_sym("f64"), sexp(al_sym("f"), 0.0))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("dot"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("m")),
            sexp(
              al_sym("set!"),
              al_sym("acc"),
              sexp(
                al_sym("fadd"),
                al_sym("acc"),
                sexp(
                  al_sym("fmul"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0})),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pb"), int64_t{0}))
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{4})),
            sexp(al_sym("set!"), al_sym("pb"), sexp(al_sym("ptr+"), al_sym("pb"), int64_t{4})),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("m")),
            sexp(
              al_sym("set!"),
              al_sym("acc"),
              sexp(
                al_sym("fadd"),
                al_sym("acc"),
                sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0}))
              )
            ),
            sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{4})),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          )
        ),
        sexp(al_sym("ret"), al_sym("acc"))
      )
    )
  ), sexp(
    al_sym("aarch64"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("ca"),
          al_sym("i64"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{5}),
              int64_t{16}
            ),
            sexp(al_sym("shl"), al_sym("start"), int64_t{2})
          )
        ),
        sexp(
          al_sym("cb"),
          al_sym("i64"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{5}),
              int64_t{16}
            ),
            sexp(al_sym("shl"), al_sym("start"), int64_t{2})
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
          sexp(al_sym(">="), al_sym("m"), int64_t{8})
        ),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("dot"), int64_t{0}),
            sexp(al_sym("tailcall"), "rt_w1x_f32_dot_avx", al_sym("ca"), al_sym("cb"), al_sym("m"))
          ),
          sexp(al_sym("tailcall"), "rt_w1x_f32_sum_avx", al_sym("ca"), al_sym("m"))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("pa"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("ca"))),
          sexp(al_sym("pb"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cb"))),
          sexp(al_sym("k"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("acc"), al_sym("f64"), sexp(al_sym("f"), 0.0))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("dot"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("m")),
            sexp(
              al_sym("set!"),
              al_sym("acc"),
              sexp(
                al_sym("fadd"),
                al_sym("acc"),
                sexp(
                  al_sym("fmul"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0})),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pb"), int64_t{0}))
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{4})),
            sexp(al_sym("set!"), al_sym("pb"), sexp(al_sym("ptr+"), al_sym("pb"), int64_t{4})),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("m")),
            sexp(
              al_sym("set!"),
              al_sym("acc"),
              sexp(
                al_sym("fadd"),
                al_sym("acc"),
                sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0}))
              )
            ),
            sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{4})),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          )
        ),
        sexp(al_sym("ret"), al_sym("acc"))
      )
    )
  ), sexp(al_sym("portable"), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("ca"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{5}),
            int64_t{16}
          ),
          sexp(al_sym("shl"), al_sym("start"), int64_t{2})
        )
      ),
      sexp(
        al_sym("cb"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{5}),
            int64_t{16}
          ),
          sexp(al_sym("shl"), al_sym("start"), int64_t{2})
        )
      ),
      sexp(al_sym("k"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("acc"), al_sym("f64"), sexp(al_sym("f"), 0.0))
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("and"),
        sexp(al_sym("!="), al_sym("has_avx"), int64_t{0}),
        sexp(al_sym(">="), al_sym("m"), int64_t{8})
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("ys"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{128})),
          sexp(al_sym("nb"), al_sym("i64"), sexp(al_sym("shr"), al_sym("m"), int64_t{4}))
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_f32_red_tiled",
          al_sym("ca"),
          al_sym("cb"),
          al_sym("nb"),
          al_sym("dot"),
          sexp(al_sym("ptr->i64"), al_sym("ys"))
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("and"), al_sym("m"), int64_t{-16})),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("pa"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), al_sym("ca"), sexp(al_sym("shl"), al_sym("k"), int64_t{2}))
              )
            ),
            sexp(
              al_sym("pb"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), al_sym("cb"), sexp(al_sym("shl"), al_sym("k"), int64_t{2}))
              )
            ),
            sexp(
              al_sym("y0"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{0}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{32})
              )
            ),
            sexp(
              al_sym("y1"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{8}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{40})
              )
            ),
            sexp(
              al_sym("y2"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{16}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{48})
              )
            ),
            sexp(
              al_sym("y3"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{24}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{56})
              )
            ),
            sexp(
              al_sym("z0"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{64}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{96})
              )
            ),
            sexp(
              al_sym("z1"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{72}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{104})
              )
            ),
            sexp(
              al_sym("z2"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{80}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{112})
              )
            ),
            sexp(
              al_sym("z3"),
              al_sym("f64"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{88}),
                sexp(al_sym("load"), al_sym("f64"), al_sym("ys"), int64_t{120})
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("y0"), sexp(al_sym("fadd"), al_sym("y0"), al_sym("z0"))),
          sexp(al_sym("set!"), al_sym("y1"), sexp(al_sym("fadd"), al_sym("y1"), al_sym("z1"))),
          sexp(al_sym("set!"), al_sym("y2"), sexp(al_sym("fadd"), al_sym("y2"), al_sym("z2"))),
          sexp(al_sym("set!"), al_sym("y3"), sexp(al_sym("fadd"), al_sym("y3"), al_sym("z3"))),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("dot"), int64_t{0}),
            sexp(
              al_sym("while"),
              sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{4}), al_sym("m")),
              sexp(
                al_sym("set!"),
                al_sym("y0"),
                sexp(
                  al_sym("fma"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0})),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pb"), int64_t{0})),
                  al_sym("y0")
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("y1"),
                sexp(
                  al_sym("fma"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{4})),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pb"), int64_t{4})),
                  al_sym("y1")
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("y2"),
                sexp(
                  al_sym("fma"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{8})),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pb"), int64_t{8})),
                  al_sym("y2")
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("y3"),
                sexp(
                  al_sym("fma"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{12})),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pb"), int64_t{12})),
                  al_sym("y3")
                )
              ),
              sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{16})),
              sexp(al_sym("set!"), al_sym("pb"), sexp(al_sym("ptr+"), al_sym("pb"), int64_t{16})),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{4}))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<="), sexp(al_sym("+"), al_sym("k"), int64_t{4}), al_sym("m")),
              sexp(
                al_sym("set!"),
                al_sym("y0"),
                sexp(
                  al_sym("fadd"),
                  al_sym("y0"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0}))
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("y1"),
                sexp(
                  al_sym("fadd"),
                  al_sym("y1"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{4}))
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("y2"),
                sexp(
                  al_sym("fadd"),
                  al_sym("y2"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{8}))
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("y3"),
                sexp(
                  al_sym("fadd"),
                  al_sym("y3"),
                  sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{12}))
                )
              ),
              sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{16})),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{4}))
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("acc"),
            sexp(
              al_sym("fadd"),
              sexp(
                al_sym("fadd"),
                sexp(al_sym("fadd"), sexp(al_sym("fadd"), al_sym("acc"), al_sym("y0")), al_sym("y1")),
                al_sym("y2")
              ),
              al_sym("y3")
            )
          ),
          sexp(al_sym("set!"), al_sym("ca"), sexp(al_sym("ptr->i64"), al_sym("pa"))),
          sexp(al_sym("set!"), al_sym("cb"), sexp(al_sym("ptr->i64"), al_sym("pb")))
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("pa"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("ca"))),
        sexp(al_sym("pb"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cb")))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("dot"), int64_t{0}),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("k"), al_sym("m")),
          sexp(
            al_sym("set!"),
            al_sym("acc"),
            sexp(
              al_sym("fadd"),
              al_sym("acc"),
              sexp(
                al_sym("fmul"),
                sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0})),
                sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pb"), int64_t{0}))
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{4})),
          sexp(al_sym("set!"), al_sym("pb"), sexp(al_sym("ptr+"), al_sym("pb"), int64_t{4})),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("k"), al_sym("m")),
          sexp(
            al_sym("set!"),
            al_sym("acc"),
            sexp(
              al_sym("fadd"),
              al_sym("acc"),
              sexp(al_sym("f32->f64"), sexp(al_sym("load"), al_sym("f32"), al_sym("pa"), int64_t{0}))
            )
          ),
          sexp(al_sym("set!"), al_sym("pa"), sexp(al_sym("ptr+"), al_sym("pa"), int64_t{4})),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        )
      )
    ),
    sexp(al_sym("ret"), al_sym("acc"))
  )))));
}

/// Part 8 of Group D packed vector routines: `rt_b_f32_vec_sum` .. `rt_w1d_i32_vec_make_slow` (11 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p08() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_f32_vec_sum",
      sexp(sexp(al_sym("v"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_f32v_val", al_sym("w"))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
                int64_t{248}
              ),
              int64_t{88}
            ),
            sexp(al_sym("tailcall"), "rt_w1d_err_not_f32v_val", al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("n"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
              ),
              sexp(al_sym("acc"), al_sym("f64"), sexp(al_sym("f"), 0.0))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sb_charge",
                sexp(al_sym("+"), al_sym("n"), int64_t{1})
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("has_avx"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym(">="), al_sym("n"), int64_t{32768}),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(
                      al_sym("ch"),
                      al_sym("i64"),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("n"), int64_t{2}), int64_t{-16})
                    ),
                    sexp(
                      al_sym("c0"),
                      al_sym("f64"),
                      sexp(
                        al_sym("call"),
                        "rt_w1d_f32_red_chunk",
                        al_sym("v"),
                        al_sym("v"),
                        int64_t{0},
                        al_sym("ch"),
                        al_sym("has_avx"),
                        int64_t{0}
                      )
                    ),
                    sexp(
                      al_sym("c1"),
                      al_sym("f64"),
                      sexp(
                        al_sym("call"),
                        "rt_w1d_f32_red_chunk",
                        al_sym("v"),
                        al_sym("v"),
                        al_sym("ch"),
                        al_sym("ch"),
                        al_sym("has_avx"),
                        int64_t{0}
                      )
                    ),
                    sexp(
                      al_sym("c2"),
                      al_sym("f64"),
                      sexp(
                        al_sym("call"),
                        "rt_w1d_f32_red_chunk",
                        al_sym("v"),
                        al_sym("v"),
                        sexp(al_sym("*"), al_sym("ch"), int64_t{2}),
                        al_sym("ch"),
                        al_sym("has_avx"),
                        int64_t{0}
                      )
                    ),
                    sexp(al_sym("s3"), al_sym("i64"), sexp(al_sym("*"), al_sym("ch"), int64_t{3})),
                    sexp(
                      al_sym("c3"),
                      al_sym("f64"),
                      sexp(
                        al_sym("call"),
                        "rt_w1d_f32_red_chunk",
                        al_sym("v"),
                        al_sym("v"),
                        al_sym("s3"),
                        sexp(al_sym("-"), al_sym("n"), al_sym("s3")),
                        al_sym("has_avx"),
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("acc"),
                    sexp(
                      al_sym("fadd"),
                      sexp(al_sym("fadd"), al_sym("c0"), al_sym("c1")),
                      sexp(al_sym("fadd"), al_sym("c2"), al_sym("c3"))
                    )
                  )
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("acc"),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_f32_red_chunk",
                    al_sym("v"),
                    al_sym("v"),
                    int64_t{0},
                    al_sym("n"),
                    al_sym("has_avx"),
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(al_sym("tailcall"), "rt_f64_box", al_sym("acc"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f32_add_lanes",
      al_sym("ew-lanes"),
      "rt_w1x_f32_add_sse",
      "rt_w1x_f32_add_avx",
      al_sym("f32"),
      al_sym("f32-add"),
      int64_t{4},
      int64_t{8},
      int64_t{12},
      int64_t{16}
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f32_vec_add_slow",
      al_sym("add32-slow"),
      "rt_err_f32add_len",
      int64_t{88},
      "rt_w1d_f32_add_lanes"
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f32_vec_add",
      al_sym("ew-fast-32"),
      int64_t{88},
      "rt_w1d_err_not_f32v_val",
      "rt_w1d_f32_vec_add_slow",
      "rt_w1d_f32_add_lanes"
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f32_scale_lanes",
      sexp(
        sexp(al_sym("dp"), al_sym("i64")),
        sexp(al_sym("pv"), al_sym("i64")),
        sexp(al_sym("n"), al_sym("i64")),
        sexp(al_sym("sc64"), al_sym("f64")),
        sexp(al_sym("res"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("x86-64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                int64_t{0}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1x_f32_scale_sse",
              al_sym("dp"),
              al_sym("pv"),
              al_sym("n"),
              al_sym("sc64"),
              al_sym("res")
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_f32_scale_avx",
            al_sym("dp"),
            al_sym("pv"),
            al_sym("n"),
            al_sym("sc64"),
            al_sym("res")
          )
        ),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_f32_scale_sse",
            al_sym("dp"),
            al_sym("pv"),
            al_sym("n"),
            al_sym("sc64"),
            al_sym("res")
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("d"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("dp"))),
              sexp(al_sym("x"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pv"))),
              sexp(al_sym("sc"), al_sym("f32"), sexp(al_sym("f64->f32"), al_sym("sc64"))),
              sexp(al_sym("k"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{2}))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym(">"), al_sym("k"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("f32"),
                al_sym("d"),
                int64_t{0},
                sexp(
                  al_sym("f32-mul"),
                  sexp(al_sym("load"), al_sym("f32"), al_sym("x"), int64_t{0}),
                  al_sym("sc")
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("f32"),
                al_sym("d"),
                int64_t{4},
                sexp(
                  al_sym("f32-mul"),
                  sexp(al_sym("load"), al_sym("f32"), al_sym("x"), int64_t{4}),
                  al_sym("sc")
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("f32"),
                al_sym("d"),
                int64_t{8},
                sexp(
                  al_sym("f32-mul"),
                  sexp(al_sym("load"), al_sym("f32"), al_sym("x"), int64_t{8}),
                  al_sym("sc")
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("f32"),
                al_sym("d"),
                int64_t{12},
                sexp(
                  al_sym("f32-mul"),
                  sexp(al_sym("load"), al_sym("f32"), al_sym("x"), int64_t{12}),
                  al_sym("sc")
                )
              ),
              sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), int64_t{16})),
              sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), int64_t{16})),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
            ),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("and"), al_sym("n"), int64_t{3})),
            sexp(
              al_sym("while"),
              sexp(al_sym(">"), al_sym("k"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("f32"),
                al_sym("d"),
                int64_t{0},
                sexp(
                  al_sym("f32-mul"),
                  sexp(al_sym("load"), al_sym("f32"), al_sym("x"), int64_t{0}),
                  al_sym("sc")
                )
              ),
              sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("ptr+"), al_sym("d"), int64_t{4})),
              sexp(al_sym("set!"), al_sym("x"), sexp(al_sym("ptr+"), al_sym("x"), int64_t{4})),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
            ),
            sexp(al_sym("ret"), al_sym("res"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_f32_vec_scale_slow",
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("s"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("sc"),
            al_sym("f32"),
            sexp(al_sym("bits->f32"), sexp(al_sym("call"), "rt_w1d_val_to_f32_bits", al_sym("s")))
          ),
          sexp(
            al_sym("n"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("v"))),
              int64_t{3}
            )
          ),
          sexp(
            al_sym("totb"),
            al_sym("i64"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("+"),
                sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
                int64_t{7}
              ),
              int64_t{-8}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(al_sym("+"), al_sym("n"), int64_t{1})
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
            sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("pp"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{88})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("n"), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1d_f32_scale_lanes",
            sexp(al_sym("+"), al_sym("p"), int64_t{16}),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11}),
            al_sym("n"),
            sexp(al_sym("f32->f64"), al_sym("sc")),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f32_vec_scale",
      sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("s"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v"))),
          sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("s")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{-5}),
                int64_t{248}
              ),
              int64_t{88}
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_f32v_val", al_sym("wv"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ws")), int64_t{-5}),
                int64_t{248}
              ),
              int64_t{216}
            ),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
          ),
          sexp(al_sym("tailcall"), "rt_w1d_f32_vec_scale_slow", al_sym("v"), al_sym("s"))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("n"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{3})
            ),
            sexp(
              al_sym("totb"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
                  int64_t{7}
                ),
                int64_t{-8}
              )
            ),
            sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
            sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
              sexp(al_sym("u>"), al_sym("nxt"), sexp(al_sym("hl-get")))
            ),
            sexp(al_sym("tailcall"), "rt_w1d_f32_vec_scale_slow", al_sym("v"), al_sym("s"))
          ),
          sexp(al_sym("hp-set"), al_sym("nxt")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur"))),
              sexp(
                al_sym("sc64"),
                al_sym("f64"),
                sexp(
                  al_sym("f32->f64"),
                  sexp(
                    al_sym("f64->f32"),
                    sexp(al_sym("load"), al_sym("f64"), sexp(al_sym("i64->ptr"), al_sym("ws")), int64_t{3})
                  )
                )
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{88})
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("n"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("pp"),
                sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1d_f32_scale_lanes",
              sexp(al_sym("+"), al_sym("cur"), int64_t{16}),
              sexp(al_sym("+"), al_sym("wv"), int64_t{11}),
              al_sym("n"),
              al_sym("sc64"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_f32_vec_dot",
      sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("a"))),
          sexp(al_sym("wb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("b")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{88}
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_f32v_val", al_sym("wa"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wb"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{88}
            )
          ),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_f32v_val", al_sym("wb"))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("na"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("nb"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wb"), int64_t{5})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("na"), al_sym("nb")),
            sexp(al_sym("tailcall"), "rt_prim_oob_val")
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sb_charge",
              sexp(al_sym("+"), al_sym("na"), int64_t{1})
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("has_avx"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                  int64_t{0}
                )
              ),
              sexp(al_sym("acc"), al_sym("f64"), sexp(al_sym("f"), 0.0))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("na"), int64_t{32768}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("ch"),
                    al_sym("i64"),
                    sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("na"), int64_t{2}), int64_t{-16})
                  ),
                  sexp(
                    al_sym("c0"),
                    al_sym("f64"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_f32_red_chunk",
                      al_sym("a"),
                      al_sym("b"),
                      int64_t{0},
                      al_sym("ch"),
                      al_sym("has_avx"),
                      int64_t{1}
                    )
                  ),
                  sexp(
                    al_sym("c1"),
                    al_sym("f64"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_f32_red_chunk",
                      al_sym("a"),
                      al_sym("b"),
                      al_sym("ch"),
                      al_sym("ch"),
                      al_sym("has_avx"),
                      int64_t{1}
                    )
                  ),
                  sexp(
                    al_sym("c2"),
                    al_sym("f64"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_f32_red_chunk",
                      al_sym("a"),
                      al_sym("b"),
                      sexp(al_sym("*"), al_sym("ch"), int64_t{2}),
                      al_sym("ch"),
                      al_sym("has_avx"),
                      int64_t{1}
                    )
                  ),
                  sexp(al_sym("s3"), al_sym("i64"), sexp(al_sym("*"), al_sym("ch"), int64_t{3})),
                  sexp(
                    al_sym("c3"),
                    al_sym("f64"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_f32_red_chunk",
                      al_sym("a"),
                      al_sym("b"),
                      al_sym("s3"),
                      sexp(al_sym("-"), al_sym("na"), al_sym("s3")),
                      al_sym("has_avx"),
                      int64_t{1}
                    )
                  )
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("acc"),
                  sexp(
                    al_sym("fadd"),
                    sexp(al_sym("fadd"), al_sym("c0"), al_sym("c1")),
                    sexp(al_sym("fadd"), al_sym("c2"), al_sym("c3"))
                  )
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("acc"),
                sexp(
                  al_sym("call"),
                  "rt_w1d_f32_red_chunk",
                  al_sym("a"),
                  al_sym("b"),
                  int64_t{0},
                  al_sym("na"),
                  al_sym("has_avx"),
                  int64_t{1}
                )
              )
            ),
            sexp(al_sym("tailcall"), "rt_f64_box", al_sym("acc"))
          )
        )
      )
    ),
    sexp(al_sym("routine"), "rt_b_i32_vecp", al_sym("vecp"), int64_t{184}),
    sexp(
      al_sym("routine"),
      "rt_b_i32_vec_len",
      al_sym("len"),
      int64_t{184},
      "rt_w1d_err_not_i32v_val"
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i32_vec_make_slow",
      al_sym("make32-slow"),
      sexp(
        al_sym("and"),
        sexp(al_sym("call"), "rt_w1d_val_to_i32", al_sym("init")),
        int64_t{4294967295LL}
      ),
      int64_t{184}
    )
  );
}

/// Part 9 of Group D packed vector routines: `rt_b_i32_vec_make` .. `rt_b_i32_vec_add` (11 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p09() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_i32_vec_make",
      sexp(sexp(al_sym("n_v"), al_sym("val")), sexp(al_sym("init"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("n_v")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wn"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>"), al_sym("n"), int64_t{134217724}),
            sexp(al_sym("tailcall"), "rt_w1d_err_vsz_val", int64_t{134217724})
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("init")))),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("tailcall"),
                "rt_w1d_i32_vec_make_slow",
                al_sym("n"),
                sexp(al_sym("i64->val"), al_sym("wi"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{6}),
                sexp(al_sym("tailcall"), "rt_w1d_err_i32_rng_val"),
                sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
              )
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("iv"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<"), al_sym("iv"), int64_t{-2147483648}),
                  sexp(al_sym(">"), al_sym("iv"), int64_t{2147483647})
                ),
                sexp(al_sym("tailcall"), "rt_w1d_err_i32_rng_val")
              ),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("totb"),
                    al_sym("i64"),
                    sexp(
                      al_sym("and"),
                      sexp(
                        al_sym("+"),
                        sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
                        int64_t{7}
                      ),
                      int64_t{-8}
                    )
                  ),
                  sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("hp-get"))),
                  sexp(al_sym("lim"), al_sym("i64"), sexp(al_sym("hl-get"))),
                  sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
                    sexp(al_sym("u>"), al_sym("nxt"), al_sym("lim"))
                  ),
                  sexp(
                    al_sym("tailcall"),
                    "rt_w1d_i32_vec_make_slow",
                    al_sym("n"),
                    sexp(al_sym("i64->val"), al_sym("wi"))
                  )
                ),
                sexp(al_sym("hp-set"), al_sym("nxt")),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur"))),
                    sexp(
                      al_sym("u32"),
                      al_sym("i64"),
                      sexp(al_sym("and"), al_sym("iv"), int64_t{4294967295LL})
                    ),
                    sexp(
                      al_sym("w64"),
                      al_sym("i64"),
                      sexp(al_sym("or"), al_sym("u32"), sexp(al_sym("shl"), al_sym("u32"), int64_t{32}))
                    ),
                    sexp(
                      al_sym("dp"),
                      al_sym("ptr"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{16}))
                    ),
                    sexp(al_sym("nw"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{1}))
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("pp"),
                    int64_t{0},
                    sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{184})
                  ),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("n"), int64_t{1}), int64_t{0}),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      al_sym("dp"),
                      sexp(al_sym("shl"), al_sym("nw"), int64_t{3}),
                      al_sym("u32")
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">="), al_sym("nw"), int64_t{24}),
                    sexp(
                      al_sym("tailcall"),
                      "rt_w1x_fill64",
                      al_sym("dp"),
                      al_sym("nw"),
                      al_sym("w64"),
                      sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                    )
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("q"), al_sym("i64"), al_sym("nw"))),
                    sexp(
                      al_sym("while"),
                      sexp(al_sym(">="), al_sym("q"), int64_t{4}),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("w64")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{8}, al_sym("w64")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{16}, al_sym("w64")),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{24}, al_sym("w64")),
                      sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{32})),
                      sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("-"), al_sym("q"), int64_t{4}))
                    ),
                    sexp(
                      al_sym("while"),
                      sexp(al_sym(">"), al_sym("q"), int64_t{0}),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("w64")),
                      sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{8})),
                      sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("-"), al_sym("q"), int64_t{1}))
                    )
                  ),
                  sexp(
                    al_sym("ret"),
                    sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i32_vec_from_list",
      al_sym("from-list-z"),
      int64_t{134217724},
      sexp(
        al_sym("and"),
        sexp(
          al_sym("+"),
          sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("n"), int64_t{4})),
          int64_t{7}
        ),
        int64_t{-8}
      ),
      int64_t{184},
      al_sym("iv"),
      al_sym("i32"),
      sexp(
        al_sym("trunc"),
        al_sym("i32"),
        sexp(al_sym("call"), "rt_w1d_val_to_i32", al_sym("el"))
      ),
      int64_t{4}
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i32_vec_ref",
      al_sym("ref"),
      "rt_w1d_err_not_i32v_val",
      int64_t{184},
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("fix-word"),
          sexp(
            al_sym("shl"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("ov"), al_sym("i"), int64_t{4}, int64_t{11})
            ),
            int64_t{3}
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i32_vec_set_slow",
      al_sym("set-slow"),
      sexp(al_sym("iv"), al_sym("i32")),
      al_sym("let"),
      sexp(
        sexp(
          al_sym("n"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
            ),
            int64_t{8}
          )
        )
      ),
      sexp(
        al_sym("and"),
        sexp(
          al_sym("+"),
          sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
          int64_t{7}
        ),
        int64_t{-8}
      ),
      int64_t{184},
      al_sym("i32"),
      int64_t{4},
      al_sym("iv")
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i32_vec_set",
      al_sym("set-int"),
      "rt_w1d_err_not_i32v_val",
      int64_t{184},
      "rt_w1d_err_i32_rng_val",
      al_sym("iv"),
      sexp(
        al_sym("!="),
        sexp(al_sym("sext"), al_sym("i64"), sexp(al_sym("trunc"), al_sym("i32"), al_sym("iv"))),
        al_sym("iv")
      ),
      sexp(
        al_sym("and"),
        sexp(
          al_sym("+"),
          sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
          int64_t{7}
        ),
        int64_t{-8}
      ),
      al_sym("i32"),
      int64_t{4},
      "rt_w1d_i32_vec_set_slow"
    ),
    sexp(
      al_sym("routine"),
      "rt_fbip_i32_vec_set",
      al_sym("fbip-int"),
      "rt_b_i32_vec_set",
      "rt_w1d_err_not_i32v_val",
      int64_t{184},
      "rt_w1d_err_i32_rng_val",
      al_sym("iv"),
      sexp(
        al_sym("!="),
        sexp(al_sym("sext"), al_sym("i64"), sexp(al_sym("trunc"), al_sym("i32"), al_sym("iv"))),
        al_sym("iv")
      ),
      al_sym("i32"),
      int64_t{4}
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i32_sum_lanes",
      sexp(sexp(al_sym("p"), al_sym("i64")), sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("x86-64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                int64_t{0}
              ),
              int64_t{0}
            ),
            sexp(al_sym("tailcall"), "rt_w1x_i32_sum_avx", al_sym("p"), al_sym("n"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("c"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
              sexp(al_sym("i"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("n4"), al_sym("i64"), sexp(al_sym("and"), al_sym("n"), int64_t{-4})),
              sexp(al_sym("s"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n4")),
              sexp(
                al_sym("set!"),
                al_sym("s"),
                sexp(
                  al_sym("+"),
                  al_sym("s"),
                  sexp(
                    al_sym("+"),
                    sexp(
                      al_sym("+"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{0})
                      ),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{4})
                      )
                    ),
                    sexp(
                      al_sym("+"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{8})
                      ),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{12})
                      )
                    )
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{4}))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n")),
              sexp(
                al_sym("set!"),
                al_sym("s"),
                sexp(
                  al_sym("+"),
                  al_sym("s"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{0})
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            ),
            sexp(al_sym("ret"), al_sym("s"))
          )
        ),
        sexp(
          al_sym("aarch64"),
          sexp(al_sym("tailcall"), "rt_w1x_i32_sum_avx", al_sym("p"), al_sym("n"))
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("c"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
              sexp(al_sym("i"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("n4"), al_sym("i64"), sexp(al_sym("and"), al_sym("n"), int64_t{-4})),
              sexp(al_sym("s"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n4")),
              sexp(
                al_sym("set!"),
                al_sym("s"),
                sexp(
                  al_sym("+"),
                  al_sym("s"),
                  sexp(
                    al_sym("+"),
                    sexp(
                      al_sym("+"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{0})
                      ),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{4})
                      )
                    ),
                    sexp(
                      al_sym("+"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{8})
                      ),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{12})
                      )
                    )
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{4}))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n")),
              sexp(
                al_sym("set!"),
                al_sym("s"),
                sexp(
                  al_sym("+"),
                  al_sym("s"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("c"), al_sym("i"), int64_t{4}, int64_t{0})
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            ),
            sexp(al_sym("ret"), al_sym("s"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i32_vec_sum",
      sexp(sexp(al_sym("v"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("w"))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
                int64_t{248}
              ),
              int64_t{184}
            ),
            sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("w"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("n"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sb_charge",
                sexp(al_sym("+"), al_sym("n"), int64_t{1})
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1d_i64_to_val",
              sexp(
                al_sym("call"),
                "rt_w1d_i32_sum_lanes",
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11}),
                al_sym("n")
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i32_add_lanes",
      sexp(
        sexp(al_sym("dp"), al_sym("i64")),
        sexp(al_sym("pa"), al_sym("i64")),
        sexp(al_sym("pb"), al_sym("i64")),
        sexp(al_sym("n"), al_sym("i64")),
        sexp(al_sym("res"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("x86-64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
                int64_t{0}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1x_i32_add_sse",
              al_sym("dp"),
              al_sym("pa"),
              al_sym("pb"),
              al_sym("n"),
              al_sym("res")
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_i32_add_avx",
            al_sym("dp"),
            al_sym("pa"),
            al_sym("pb"),
            al_sym("n"),
            al_sym("res")
          )
        ),
        sexp(
          al_sym("aarch64"),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_i32_add_sse",
            al_sym("dp"),
            al_sym("pa"),
            al_sym("pb"),
            al_sym("n"),
            al_sym("res")
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("d"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("dp"))),
              sexp(al_sym("x"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pa"))),
              sexp(al_sym("y"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pb"))),
              sexp(al_sym("i"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("n2"), al_sym("i64"), sexp(al_sym("and"), al_sym("n"), int64_t{-2}))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n2")),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("d"),
                al_sym("i"),
                int64_t{4},
                int64_t{0},
                sexp(
                  al_sym("trunc"),
                  al_sym("i32"),
                  sexp(
                    al_sym("+"),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{0})
                    ),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{0})
                    )
                  )
                )
              ),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("d"),
                al_sym("i"),
                int64_t{4},
                int64_t{4},
                sexp(
                  al_sym("trunc"),
                  al_sym("i32"),
                  sexp(
                    al_sym("+"),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{4})
                    ),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{4})
                    )
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{2}))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("i"), al_sym("n")),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("d"),
                al_sym("i"),
                int64_t{4},
                int64_t{0},
                sexp(
                  al_sym("trunc"),
                  al_sym("i32"),
                  sexp(
                    al_sym("+"),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{0})
                    ),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{0})
                    )
                  )
                )
              )
            ),
            sexp(al_sym("ret"), al_sym("res"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_i32_vec_add_slow",
      al_sym("add32-slow"),
      "rt_err_i32add_len",
      int64_t{184},
      "rt_w1d_i32_add_lanes"
    ),
    sexp(
      al_sym("routine"),
      "rt_b_i32_vec_add",
      al_sym("ew-fast-32"),
      int64_t{184},
      "rt_w1d_err_not_i32v_val",
      "rt_w1d_i32_vec_add_slow",
      "rt_w1d_i32_add_lanes"
    )
  );
}

/// Part 10 of Group D packed vector routines: `rt_w1d_i32_dot_lanes` .. `rt_w1d_u8_vec_set_slow` (9 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p10() {
  return sexp(sexp(al_sym("routine"), "rt_w1d_i32_dot_lanes", sexp(
    sexp(al_sym("pa"), al_sym("i64")),
    sexp(al_sym("pb"), al_sym("i64")),
    sexp(al_sym("n"), al_sym("i64"))
  ), al_sym("->"), sexp(al_sym("i64"), al_sym("i64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("x"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pa"))),
      sexp(al_sym("y"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pb"))),
      sexp(al_sym("i"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("n8"), al_sym("i64"), sexp(al_sym("and"), al_sym("n"), int64_t{-8})),
      sexp(al_sym("sh"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("sl"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("rsum"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("i"), al_sym("n8")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("q"), al_sym("i64"), int64_t{0}),
          sexp(
            al_sym("p"),
            al_sym("i64"),
            sexp(
              al_sym("*"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{0})
              ),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{0})
              )
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("p"),
          sexp(
            al_sym("*"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{4})
            ),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{4})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("p"),
          sexp(
            al_sym("*"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{8})
            ),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{8})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("p"),
          sexp(
            al_sym("*"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{12})
            ),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{12})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("p"),
          sexp(
            al_sym("*"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{16})
            ),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{16})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("p"),
          sexp(
            al_sym("*"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{20})
            ),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{20})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("p"),
          sexp(
            al_sym("*"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{24})
            ),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{24})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("p"),
          sexp(
            al_sym("*"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{28})
            ),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{28})
            )
          )
        ),
        sexp(
          al_sym("set!"),
          al_sym("q"),
          sexp(al_sym("+"), al_sym("q"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("rsum"),
          sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("sh"),
          sexp(al_sym("+"), al_sym("sh"), sexp(al_sym("sar"), al_sym("q"), int64_t{29}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("sl"),
          sexp(
            al_sym("+"),
            al_sym("sl"),
            sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("q"), int64_t{536870911}), int64_t{3})
          )
        )
      ),
      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8}))
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("qt"), al_sym("i64"), int64_t{0})),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("n")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("p"),
              al_sym("i64"),
              sexp(
                al_sym("*"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("x"), al_sym("i"), int64_t{4}, int64_t{0})
                ),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("y"), al_sym("i"), int64_t{4}, int64_t{0})
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("qt"),
            sexp(al_sym("+"), al_sym("qt"), sexp(al_sym("sar"), al_sym("p"), int64_t{3}))
          ),
          sexp(
            al_sym("set!"),
            al_sym("rsum"),
            sexp(al_sym("+"), al_sym("rsum"), sexp(al_sym("and"), al_sym("p"), int64_t{7}))
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(
        al_sym("set!"),
        al_sym("sh"),
        sexp(al_sym("+"), al_sym("sh"), sexp(al_sym("sar"), al_sym("qt"), int64_t{29}))
      ),
      sexp(
        al_sym("set!"),
        al_sym("sl"),
        sexp(
          al_sym("+"),
          al_sym("sl"),
          sexp(
            al_sym("+"),
            sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("qt"), int64_t{536870911}), int64_t{3}),
            al_sym("rsum")
          )
        )
      )
    ),
    sexp(al_sym("ret"), al_sym("sh"), al_sym("sl"))
  )), sexp(
    al_sym("routine"),
    "rt_b_i32_vec_dot",
    sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("a"))),
        sexp(al_sym("wb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("b")))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{5}),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
                int64_t{0}
              ),
              int64_t{248}
            ),
            int64_t{184}
          )
        ),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("wa"))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{5}),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wb"), int64_t{5})),
                int64_t{0}
              ),
              int64_t{248}
            ),
            int64_t{184}
          )
        ),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("wb"))
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("na"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{5})),
              int64_t{8}
            )
          ),
          sexp(
            al_sym("nb"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wb"), int64_t{5})),
              int64_t{8}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("na"), al_sym("nb")),
          sexp(al_sym("tailcall"), "rt_prim_oob_val")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(al_sym("+"), al_sym("na"), int64_t{1})
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("sh"), al_sym("i64")), sexp(al_sym("sl"), al_sym("i64"))),
          sexp(
            al_sym("call"),
            "rt_w1d_i32_dot_lanes",
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{11}),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{11}),
            al_sym("na")
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("lo"),
                al_sym("i64"),
                sexp(al_sym("+"), sexp(al_sym("shl"), al_sym("sh"), int64_t{32}), al_sym("sl"))
              ),
              sexp(
                al_sym("hi"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("sar"), al_sym("sh"), int64_t{32}),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("u<"), al_sym("lo"), al_sym("sl")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(al_sym("tailcall"), "rt_w1d_i128_to_val", al_sym("lo"), al_sym("hi"))
          )
        )
      )
    )
  ), sexp(al_sym("routine"), "rt_b_u8_vecp", al_sym("vecp"), int64_t{248}), sexp(
    al_sym("routine"),
    "rt_b_u8_vec_len",
    al_sym("len"),
    int64_t{248},
    "rt_w1d_err_not_u8v_val"
  ), sexp(
    al_sym("routine"),
    "rt_w1d_u8_vec_make_slow",
    sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("init"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
      sexp(
        al_sym("call-void"),
        "rt_w1d_sb_charge",
        sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("n"), int64_t{3}), int64_t{1})
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("bv"),
          al_sym("i8"),
          sexp(
            al_sym("trunc"),
            al_sym("i8"),
            sexp(al_sym("call"), "rt_w1d_val_to_u8", al_sym("init"))
          )
        ),
        sexp(
          al_sym("totb"),
          al_sym("i64"),
          sexp(
            al_sym("and"),
            sexp(al_sym("+"), sexp(al_sym("+"), int64_t{16}, al_sym("n")), int64_t{7}),
            int64_t{-8}
          )
        ),
        sexp(
          al_sym("a64"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">="), al_sym("n"), int64_t{512}),
              sexp(al_sym("<="), al_sym("n"), int64_t{65536}),
              sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
            ),
            int64_t{1},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("ap"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">="), al_sym("n"), int64_t{256}),
              sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
            ),
            int64_t{1},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("xtra"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("a64"), int64_t{0}),
            int64_t{72},
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("ap"), int64_t{0}),
              int64_t{40},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("p0"),
          al_sym("i64"),
          sexp(al_sym("call"), "rt_alloc", sexp(al_sym("+"), al_sym("totb"), al_sym("xtra")))
        ),
        sexp(
          al_sym("am"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("a64"), int64_t{0}),
            int64_t{64},
            int64_t{32}
          )
        ),
        sexp(
          al_sym("rem"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("ap"), int64_t{0}),
              sexp(al_sym("=="), sexp(al_sym("and"), al_sym("p0"), int64_t{7}), int64_t{0})
            ),
            sexp(
              al_sym("and"),
              sexp(al_sym("+"), al_sym("p0"), int64_t{16}),
              sexp(al_sym("-"), al_sym("am"), int64_t{1})
            ),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("pad"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("rem"), int64_t{0}),
            int64_t{0},
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rem"), sexp(al_sym("-"), al_sym("am"), int64_t{8})),
              sexp(al_sym("+"), al_sym("am"), int64_t{8}),
              sexp(al_sym("-"), al_sym("am"), al_sym("rem"))
            )
          )
        ),
        sexp(
          al_sym("tail"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("ap"), int64_t{0}),
            sexp(al_sym("-"), al_sym("xtra"), al_sym("pad")),
            int64_t{0}
          )
        ),
        sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("+"), al_sym("p0"), al_sym("pad"))),
        sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("pad"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("fp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p0")))),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("fp"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("pad"), int64_t{8}), int64_t{248})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("fp"), int64_t{8}, int64_t{0})
        )
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        al_sym("pp"),
        int64_t{0},
        sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{248})
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("tail"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("tp"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), al_sym("totb")))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("tp"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("tail"), int64_t{8}), int64_t{248})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("tp"), int64_t{8}, int64_t{0})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("n"), int64_t{0}),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("w64"),
              al_sym("i64"),
              sexp(
                al_sym("*"),
                sexp(al_sym("zext"), al_sym("i64"), al_sym("bv")),
                int64_t{72340172838076673LL}
              )
            ),
            sexp(
              al_sym("dp"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16}))
            ),
            sexp(al_sym("nw"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{3})),
            sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("and"), al_sym("n"), int64_t{7}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("pp"),
            sexp(al_sym("-"), al_sym("totb"), int64_t{8}),
            int64_t{0}
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("rem"), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("dp"),
              sexp(al_sym("shl"), al_sym("nw"), int64_t{3}),
              sexp(
                al_sym("and"),
                al_sym("w64"),
                sexp(
                  al_sym("-"),
                  sexp(al_sym("shl"), int64_t{1}, sexp(al_sym("shl"), al_sym("rem"), int64_t{3})),
                  int64_t{1}
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">="), al_sym("nw"), int64_t{24}),
            sexp(
              al_sym("tailcall"),
              "rt_w1x_fill64",
              al_sym("dp"),
              al_sym("nw"),
              al_sym("w64"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
            )
          ),
          sexp(al_sym("memset"), al_sym("dp"), al_sym("bv"), al_sym("n"))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
      )
    )
  ), sexp(al_sym("routine"), "rt_b_u8_vec_make", sexp(sexp(al_sym("n_v"), al_sym("val")), sexp(al_sym("init"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("let"), sexp(sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("n_v")))), sexp(
    al_sym("if"),
    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
  ), sexp(
    al_sym("let"),
    sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wn"), int64_t{3}))),
    sexp(
      al_sym("if"),
      sexp(al_sym("u>"), al_sym("n"), int64_t{268435456}),
      sexp(al_sym("tailcall"), "rt_w1d_err_vsz_val", int64_t{268435456})
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("init")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(
          al_sym("tailcall"),
          "rt_w1d_u8_vec_make_slow",
          al_sym("n"),
          sexp(al_sym("i64->val"), al_sym("wi"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{0}),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{6}),
          sexp(al_sym("tailcall"), "rt_w1d_err_u8_rng_val"),
          sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("bv"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wi"), int64_t{3}))),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>"), al_sym("bv"), int64_t{255}),
          sexp(al_sym("tailcall"), "rt_w1d_err_u8_rng_val")
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("totb"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(al_sym("+"), sexp(al_sym("+"), int64_t{16}, al_sym("n")), int64_t{7}),
                int64_t{-8}
              )
            ),
            sexp(al_sym("cur0"), al_sym("i64"), sexp(al_sym("hp-get"))),
            sexp(al_sym("lim"), al_sym("i64"), sexp(al_sym("hl-get"))),
            sexp(
              al_sym("a64"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym(">="), al_sym("n"), int64_t{512}),
                  sexp(al_sym("<="), al_sym("n"), int64_t{65536})
                ),
                int64_t{1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("am"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("a64"), int64_t{0}),
                int64_t{64},
                int64_t{32}
              )
            ),
            sexp(
              al_sym("rem"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym(">="), al_sym("n"), int64_t{256}),
                  sexp(al_sym("=="), sexp(al_sym("and"), al_sym("cur0"), int64_t{7}), int64_t{0})
                ),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("+"), al_sym("cur0"), int64_t{16}),
                  sexp(al_sym("-"), al_sym("am"), int64_t{1})
                ),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("pad"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("rem"), int64_t{0}),
                int64_t{0},
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("rem"), sexp(al_sym("-"), al_sym("am"), int64_t{8})),
                  sexp(al_sym("+"), al_sym("am"), int64_t{8}),
                  sexp(al_sym("-"), al_sym("am"), al_sym("rem"))
                )
              )
            ),
            sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur0"), al_sym("pad"))),
            sexp(al_sym("nxt"), al_sym("i64"), sexp(al_sym("+"), al_sym("cur"), al_sym("totb")))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("u<"), al_sym("cur"), al_sym("cur0")),
              sexp(al_sym("u<"), al_sym("nxt"), al_sym("cur")),
              sexp(al_sym("u>"), al_sym("nxt"), al_sym("lim"))
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1d_u8_vec_make_slow",
              al_sym("n"),
              sexp(al_sym("i64->val"), al_sym("wi"))
            )
          ),
          sexp(al_sym("hp-set"), al_sym("nxt")),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("pad"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("fp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur0")))),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("fp"),
                int64_t{0},
                sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("pad"), int64_t{8}), int64_t{248})
              ),
              sexp(al_sym("store"), al_sym("i64"), al_sym("fp"), int64_t{8}, int64_t{0})
            )
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur")))),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{248})
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("n"), int64_t{0}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("w64"),
                    al_sym("i64"),
                    sexp(al_sym("*"), al_sym("bv"), int64_t{72340172838076673LL})
                  ),
                  sexp(
                    al_sym("dp"),
                    al_sym("ptr"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{16}))
                  ),
                  sexp(al_sym("nw"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{3})),
                  sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("and"), al_sym("n"), int64_t{7}))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("rem"), int64_t{0}),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("dp"),
                    sexp(al_sym("shl"), al_sym("nw"), int64_t{3}),
                    sexp(
                      al_sym("and"),
                      al_sym("w64"),
                      sexp(
                        al_sym("-"),
                        sexp(al_sym("shl"), int64_t{1}, sexp(al_sym("shl"), al_sym("rem"), int64_t{3})),
                        int64_t{1}
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("nw"), int64_t{24}),
                  sexp(
                    al_sym("tailcall"),
                    "rt_w1x_fill64",
                    al_sym("dp"),
                    al_sym("nw"),
                    al_sym("w64"),
                    sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("q"), al_sym("i64"), al_sym("nw"))),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">="), al_sym("q"), int64_t{4}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("w64")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{8}, al_sym("w64")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{16}, al_sym("w64")),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{24}, al_sym("w64")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{32})),
                    sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("-"), al_sym("q"), int64_t{4}))
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym(">"), al_sym("q"), int64_t{0}),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("dp"), int64_t{0}, al_sym("w64")),
                    sexp(al_sym("set!"), al_sym("dp"), sexp(al_sym("ptr+"), al_sym("dp"), int64_t{8})),
                    sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("-"), al_sym("q"), int64_t{1}))
                  )
                )
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("cur"), int64_t{5}))
            )
          )
        )
      )
    )
  ))), sexp(
    al_sym("routine"),
    "rt_b_u8_vec_from_list",
    al_sym("from-list-z"),
    int64_t{268435456},
    sexp(
      al_sym("and"),
      sexp(al_sym("+"), sexp(al_sym("+"), int64_t{16}, al_sym("n")), int64_t{7}),
      int64_t{-8}
    ),
    int64_t{248},
    al_sym("bv"),
    al_sym("i8"),
    sexp(
      al_sym("trunc"),
      al_sym("i8"),
      sexp(al_sym("call"), "rt_w1d_val_to_u8", al_sym("el"))
    ),
    int64_t{1}
  ), sexp(
    al_sym("routine"),
    "rt_b_u8_vec_ref",
    al_sym("ref"),
    "rt_w1d_err_not_u8v_val",
    int64_t{248},
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("fix-word"),
        sexp(
          al_sym("shl"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("loadx"), al_sym("i8"), al_sym("ov"), al_sym("i"), int64_t{1}, int64_t{11})
          ),
          int64_t{3}
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_u8_vec_set_slow",
    al_sym("set-slow"),
    sexp(al_sym("bv"), al_sym("i8")),
    al_sym("let"),
    sexp(
      sexp(
        al_sym("n"),
        al_sym("i64"),
        sexp(
          al_sym("load"),
          al_sym("i64"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
          ),
          int64_t{8}
        )
      )
    ),
    sexp(
      al_sym("and"),
      sexp(al_sym("+"), sexp(al_sym("+"), int64_t{16}, al_sym("n")), int64_t{7}),
      int64_t{-8}
    ),
    int64_t{248},
    al_sym("i8"),
    int64_t{1},
    al_sym("bv")
  ));
}

/// Part 11 of Group D packed vector routines: `rt_b_u8_vec_set` .. `rt_w1d_u8_vec_find_full` (11 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p11() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_b_u8_vec_set",
    al_sym("set-int"),
    "rt_w1d_err_not_u8v_val",
    int64_t{248},
    "rt_w1d_err_u8_rng_val",
    al_sym("bv"),
    sexp(al_sym("u>"), al_sym("bv"), int64_t{255}),
    sexp(
      al_sym("and"),
      sexp(al_sym("+"), sexp(al_sym("+"), int64_t{16}, al_sym("n")), int64_t{7}),
      int64_t{-8}
    ),
    al_sym("i8"),
    int64_t{1},
    "rt_w1d_u8_vec_set_slow"
  ), sexp(
    al_sym("routine"),
    "rt_fbip_u8_vec_set",
    al_sym("fbip-int"),
    "rt_b_u8_vec_set",
    "rt_w1d_err_not_u8v_val",
    int64_t{248},
    "rt_w1d_err_u8_rng_val",
    al_sym("bv"),
    sexp(al_sym("u>"), al_sym("bv"), int64_t{255}),
    al_sym("i8"),
    int64_t{1}
  ), sexp(
    al_sym("routine"),
    "rt_w1d_u8_copy_str_alloc",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("i"), al_sym("i64")),
      sexp(al_sym("s"), al_sym("val")),
      sexp(al_sym("n"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("len"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("v"))),
            int64_t{3}
          )
        ),
        sexp(
          al_sym("total"),
          al_sym("i64"),
          sexp(al_sym("and"), sexp(al_sym("+"), al_sym("len"), int64_t{23}), int64_t{-8})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(
          al_sym("call-void"),
          "rt_w1d_sb_charge",
          sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("total"), int64_t{6}))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("obj"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("total"))),
          sexp(
            al_sym("src"),
            al_sym("i64"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
          )
        ),
        sexp(
          al_sym("memcpy"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("obj"), int64_t{8})),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("src"), int64_t{8})),
          sexp(al_sym("-"), al_sym("total"), int64_t{8})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("obj")),
          int64_t{0},
          sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("total"), int64_t{8}), int64_t{248})
        ),
        sexp(
          al_sym("memcpy"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("+"), al_sym("obj"), int64_t{16}), al_sym("i"))
          ),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("s")), int64_t{14})
          ),
          al_sym("n")
        ),
        sexp(
          al_sym("ret"),
          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("obj"), int64_t{5}))
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_u8_copy_str",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("off"), al_sym("val")),
      sexp(al_sym("s"), al_sym("val")),
      sexp(al_sym("affine"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("vw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v"))),
        sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("s"))),
        sexp(al_sym("wo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("off")))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("vw"), int64_t{7}), int64_t{5}),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("vw")), int64_t{-5}),
              int64_t{248}
            ),
            int64_t{248}
          )
        ),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_u8v_val", al_sym("vw"))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{2}),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_str_val")
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wo"), int64_t{7}), int64_t{0}),
        sexp(al_sym("tailcall"), "rt_prim_oob_val")
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wo"), int64_t{3})),
          sexp(
            al_sym("len"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("vw")), int64_t{3})
          ),
          sexp(
            al_sym("n"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ws")), int64_t{6})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u>"), al_sym("i"), al_sym("len")),
            sexp(al_sym("u>"), al_sym("n"), sexp(al_sym("-"), al_sym("len"), al_sym("i")))
          ),
          sexp(al_sym("tailcall"), "rt_prim_oob_val")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("n"), int64_t{0}),
          sexp(al_sym("ret"), sexp(al_sym("i64->val"), al_sym("vw")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("affine"), int64_t{0}),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1d_u8_copy_str_alloc",
            sexp(al_sym("i64->val"), al_sym("vw")),
            al_sym("i"),
            sexp(al_sym("i64->val"), al_sym("ws")),
            al_sym("n")
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("obj"), al_sym("i64"), sexp(al_sym("-"), al_sym("vw"), int64_t{5})),
            sexp(al_sym("ns"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-start"))),
            sexp(al_sym("ab"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("arena-base"))),
            sexp(
              al_sym("lo"),
              al_sym("i64"),
              sexp(
                al_sym("select"),
                sexp(al_sym("u<"), al_sym("ns"), al_sym("ab")),
                al_sym("ab"),
                al_sym("ns")
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u<"), al_sym("obj"), al_sym("lo")),
                sexp(al_sym("u>="), al_sym("obj"), sexp(al_sym("tc-load"), al_sym("nursery-end")))
              ),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), al_sym("ab"), int64_t{0}),
                sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{0}),
                  sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{3})
                ),
                sexp(al_sym("u<"), al_sym("obj"), sexp(al_sym("tc-load"), al_sym("old-start"))),
                sexp(al_sym("u>="), al_sym("obj"), sexp(al_sym("tc-load"), al_sym("old-bump")))
              )
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1d_u8_copy_str_alloc",
              sexp(al_sym("i64->val"), al_sym("vw")),
              al_sym("i"),
              sexp(al_sym("i64->val"), al_sym("ws")),
              al_sym("n")
            )
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("dp"),
              al_sym("i64"),
              sexp(al_sym("+"), sexp(al_sym("+"), al_sym("vw"), int64_t{11}), al_sym("i"))
            ),
            sexp(al_sym("sp"), al_sym("i64"), sexp(al_sym("+"), al_sym("ws"), int64_t{14}))
          ),
          sexp(
            al_sym("impl"),
            sexp(
              al_sym("x86-64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<="), al_sym("n"), int64_t{64}),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1f_u8_copy_short",
                  sexp(al_sym("i64->val"), al_sym("vw")),
                  al_sym("dp"),
                  al_sym("sp"),
                  al_sym("n")
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1f_u8_copy_avx_ret",
                  sexp(al_sym("i64->val"), al_sym("vw")),
                  al_sym("dp"),
                  al_sym("sp"),
                  al_sym("n")
                )
              )
            ),
            sexp(
              al_sym("aarch64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<="), al_sym("n"), int64_t{64}),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1f_u8_copy_short",
                  sexp(al_sym("i64->val"), al_sym("vw")),
                  al_sym("dp"),
                  al_sym("sp"),
                  al_sym("n")
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w1f_u8_copy_avx_ret",
                  sexp(al_sym("i64->val"), al_sym("vw")),
                  al_sym("dp"),
                  al_sym("sp"),
                  al_sym("n")
                )
              )
            ),
            sexp(
              al_sym("portable"),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("memcpy"),
                  sexp(al_sym("i64->ptr"), al_sym("dp")),
                  sexp(al_sym("i64->ptr"), al_sym("sp")),
                  al_sym("n")
                ),
                sexp(al_sym("ret"), sexp(al_sym("i64->val"), al_sym("vw")))
              )
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_b_u8_vec_copy_str",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("off"), al_sym("val")),
      sexp(al_sym("s"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("tailcall"),
      "rt_w1d_u8_copy_str",
      al_sym("v"),
      al_sym("off"),
      al_sym("s"),
      int64_t{0}
    )
  ), sexp(
    al_sym("routine"),
    "rt_fbip_u8_vec_copy_str",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("off"), al_sym("val")),
      sexp(al_sym("s"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("tailcall"),
      "rt_w1d_u8_copy_str",
      al_sym("v"),
      al_sym("off"),
      al_sym("s"),
      int64_t{1}
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_u8_sum_lanes",
    sexp(sexp(al_sym("p"), al_sym("i64")), sexp(al_sym("n"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("c"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
        sexp(
          al_sym("m0f"),
          al_sym("i64"),
          sexp(
            al_sym("or"),
            int64_t{71777214294589695LL},
            sexp(al_sym("and"), al_sym("n"), int64_t{0})
          )
        ),
        sexp(al_sym("nq"), al_sym("i64"), sexp(al_sym("shr"), al_sym("n"), int64_t{5})),
        sexp(al_sym("tot"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym(">"), al_sym("nq"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("blk"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("nq"), int64_t{64}),
                al_sym("nq"),
                int64_t{64}
              )
            ),
            sexp(al_sym("ln0"), al_sym("i64"), int64_t{0}),
            sexp(al_sym("ln1"), al_sym("i64"), int64_t{0})
          ),
          sexp(al_sym("set!"), al_sym("nq"), sexp(al_sym("-"), al_sym("nq"), al_sym("blk"))),
          sexp(
            al_sym("while"),
            sexp(al_sym(">"), al_sym("blk"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("w"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("c"), int64_t{0})
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("ln0"),
                sexp(
                  al_sym("+"),
                  al_sym("ln0"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("and"), al_sym("w"), al_sym("m0f")),
                    sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("w"), int64_t{8}), al_sym("m0f"))
                  )
                )
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("w"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("c"), int64_t{8})
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("ln0"),
                sexp(
                  al_sym("+"),
                  al_sym("ln0"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("and"), al_sym("w"), al_sym("m0f")),
                    sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("w"), int64_t{8}), al_sym("m0f"))
                  )
                )
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("w"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("c"), int64_t{16})
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("ln1"),
                sexp(
                  al_sym("+"),
                  al_sym("ln1"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("and"), al_sym("w"), al_sym("m0f")),
                    sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("w"), int64_t{8}), al_sym("m0f"))
                  )
                )
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("w"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("c"), int64_t{24})
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("ln1"),
                sexp(
                  al_sym("+"),
                  al_sym("ln1"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("and"), al_sym("w"), al_sym("m0f")),
                    sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("w"), int64_t{8}), al_sym("m0f"))
                  )
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("ptr+"), al_sym("c"), int64_t{32})),
            sexp(al_sym("set!"), al_sym("blk"), sexp(al_sym("-"), al_sym("blk"), int64_t{1}))
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("a0"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("and"), al_sym("ln0"), int64_t{281470681808895LL}),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), al_sym("ln0"), int64_t{16}),
                    int64_t{281470681808895LL}
                  )
                )
              ),
              sexp(
                al_sym("a1"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("and"), al_sym("ln1"), int64_t{281470681808895LL}),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("shr"), al_sym("ln1"), int64_t{16}),
                    int64_t{281470681808895LL}
                  )
                )
              ),
              sexp(al_sym("aa"), al_sym("i64"), sexp(al_sym("+"), al_sym("a0"), al_sym("a1")))
            ),
            sexp(
              al_sym("set!"),
              al_sym("tot"),
              sexp(
                al_sym("+"),
                al_sym("tot"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("and"), al_sym("aa"), int64_t{4294967295LL}),
                  sexp(al_sym("shr"), al_sym("aa"), int64_t{32})
                )
              )
            )
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("nw"),
            al_sym("i64"),
            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("n"), int64_t{3}), int64_t{3})
          ),
          sexp(al_sym("ln"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("nw"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("w"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("c"), int64_t{0})
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("ln"),
              sexp(
                al_sym("+"),
                al_sym("ln"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("and"), al_sym("w"), al_sym("m0f")),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("w"), int64_t{8}), al_sym("m0f"))
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("ptr+"), al_sym("c"), int64_t{8})),
          sexp(al_sym("set!"), al_sym("nw"), sexp(al_sym("-"), al_sym("nw"), int64_t{1}))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("l2"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("and"), al_sym("ln"), int64_t{281470681808895LL}),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("shr"), al_sym("ln"), int64_t{16}),
                  int64_t{281470681808895LL}
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("tot"),
            sexp(
              al_sym("+"),
              al_sym("tot"),
              sexp(
                al_sym("+"),
                sexp(al_sym("and"), al_sym("l2"), int64_t{4294967295LL}),
                sexp(al_sym("shr"), al_sym("l2"), int64_t{32})
              )
            )
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("r"), al_sym("i64"), sexp(al_sym("and"), al_sym("n"), int64_t{7}))),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("r"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("tot"),
            sexp(
              al_sym("+"),
              al_sym("tot"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("c"), int64_t{0})
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("ptr+"), al_sym("c"), int64_t{1})),
          sexp(al_sym("set!"), al_sym("r"), sexp(al_sym("-"), al_sym("r"), int64_t{1}))
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("tot"), int64_t{3}))
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_u8_vec_sum_sb",
    al_sym("sum-sb"),
    sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("n"), int64_t{3}), int64_t{1}),
    "rt_w1d_u8_sum_lanes"
  ), sexp(
    al_sym("routine"),
    "rt_b_u8_vec_sum",
    al_sym("vec-sum-fast"),
    int64_t{248},
    "rt_w1d_err_not_u8v_val",
    "rt_w1d_u8_vec_sum_sb",
    "rt_w1d_u8_sum_lanes"
  ), sexp(
    al_sym("routine"),
    "rt_b_u8_vec_find",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("bv"), al_sym("val")),
      sexp(al_sym("start"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v"))),
        sexp(al_sym("wb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("bv"))),
        sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("start")))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{0}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{0}),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
        ),
        sexp(
          al_sym("tailcall"),
          "rt_w1d_u8_vec_find_full",
          al_sym("v"),
          al_sym("bv"),
          al_sym("start")
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
          sexp(al_sym("target"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wb"), int64_t{3})),
          sexp(al_sym("si"), al_sym("i64"), sexp(al_sym("sar"), al_sym("ws"), int64_t{3}))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
                int64_t{248}
              ),
              int64_t{248}
            ),
            sexp(al_sym("u>"), al_sym("target"), int64_t{255})
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1d_u8_vec_find_full",
            al_sym("v"),
            al_sym("bv"),
            al_sym("start")
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("n"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{8})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("si"), int64_t{0}),
              sexp(al_sym(">"), al_sym("si"), al_sym("n"))
            ),
            sexp(
              al_sym("tailcall"),
              "rt_w1d_u8_vec_find_full",
              al_sym("v"),
              al_sym("bv"),
              al_sym("start")
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1d_find_byte_words",
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("ov"), int64_t{16})),
            al_sym("si"),
            al_sym("n"),
            al_sym("target")
          )
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_u8_vec_find_full",
    sexp(
      sexp(al_sym("v"), al_sym("val")),
      sexp(al_sym("bv"), al_sym("val")),
      sexp(al_sym("start"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_not_u8v", al_sym("w")),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ov"), al_sym("i64"), sexp(al_sym("-"), al_sym("w"), int64_t{5}))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ov")), int64_t{0}),
              int64_t{248}
            ),
            int64_t{248}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_u8v", al_sym("w")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("target"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_w1d_val_to_u8", al_sym("bv"))
            ),
            sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("start")))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_prim_oob"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("n"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
                  ),
                  int64_t{8}
                )
              ),
              sexp(al_sym("si"), al_sym("i64"), sexp(al_sym("sar"), al_sym("ws"), int64_t{3}))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("si"), int64_t{0}),
                sexp(al_sym(">"), al_sym("si"), al_sym("n"))
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_prim_oob"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sb_charge",
                sexp(
                  al_sym("+"),
                  sexp(al_sym("shr"), sexp(al_sym("-"), al_sym("n"), al_sym("si")), int64_t{3}),
                  int64_t{1}
                )
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("idx"),
                  al_sym("i64"),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_find_byte_raw",
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5}),
                      int64_t{16}
                    ),
                    al_sym("n"),
                    al_sym("si"),
                    al_sym("target")
                  )
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("idx"), int64_t{3}))
              )
            )
          )
        )
      )
    )
  ));
}

/// Part 12 of Group D packed vector routines: `rt_w1d_i32_filter_write` .. `rt_b_i32_vec_filter_range` (3 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p12() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_w1d_i32_filter_write",
    sexp(
      sexp(al_sym("vp"), al_sym("ptr")),
      sexp(al_sym("dst"), al_sym("ptr")),
      sexp(al_sym("lo"), al_sym("i64")),
      sexp(al_sym("hi"), al_sym("i64")),
      sexp(al_sym("min_v"), al_sym("i64")),
      sexp(al_sym("span"), al_sym("i64")),
      sexp(al_sym("k_lim"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("impl"),
      sexp(
        al_sym("x86-64"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_i32_filter_write_avx",
            al_sym("vp"),
            al_sym("dst"),
            al_sym("lo"),
            al_sym("hi"),
            al_sym("min_v"),
            sexp(al_sym("+"), al_sym("min_v"), al_sym("span")),
            al_sym("k_lim")
          )
        )
      ),
      sexp(
        al_sym("aarch64"),
        sexp(
          al_sym("tailcall"),
          "rt_w1x_i32_filter_write_avx",
          al_sym("vp"),
          al_sym("dst"),
          al_sym("lo"),
          al_sym("hi"),
          al_sym("min_v"),
          sexp(al_sym("+"), al_sym("min_v"), al_sym("span")),
          al_sym("k_lim")
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("i"), al_sym("i64"), al_sym("lo")),
        sexp(al_sym("lim4"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), int64_t{3})),
        sexp(al_sym("k"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("lim4")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("m0"),
              al_sym("i64"),
              sexp(
                al_sym("select"),
                sexp(
                  al_sym("u<="),
                  sexp(
                    al_sym("-"),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{0})
                    ),
                    al_sym("min_v")
                  ),
                  al_sym("span")
                ),
                int64_t{1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("m1"),
              al_sym("i64"),
              sexp(
                al_sym("select"),
                sexp(
                  al_sym("u<="),
                  sexp(
                    al_sym("-"),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{4})
                    ),
                    al_sym("min_v")
                  ),
                  al_sym("span")
                ),
                int64_t{1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("m2"),
              al_sym("i64"),
              sexp(
                al_sym("select"),
                sexp(
                  al_sym("u<="),
                  sexp(
                    al_sym("-"),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{8})
                    ),
                    al_sym("min_v")
                  ),
                  al_sym("span")
                ),
                int64_t{1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("m3"),
              al_sym("i64"),
              sexp(
                al_sym("select"),
                sexp(
                  al_sym("u<="),
                  sexp(
                    al_sym("-"),
                    sexp(
                      al_sym("sext"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{12})
                    ),
                    al_sym("min_v")
                  ),
                  al_sym("span")
                ),
                int64_t{1},
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<="), sexp(al_sym("+"), al_sym("k"), int64_t{4}), al_sym("k_lim")),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("dst"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("i"))
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), al_sym("m0"))),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("dst"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), al_sym("m1"))),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("dst"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), sexp(al_sym("+"), al_sym("i"), int64_t{2}))
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), al_sym("m2"))),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("dst"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), sexp(al_sym("+"), al_sym("i"), int64_t{3}))
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), al_sym("m3")))
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("m0"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("storex"),
                    al_sym("i32"),
                    al_sym("dst"),
                    al_sym("k"),
                    int64_t{4},
                    int64_t{0},
                    sexp(al_sym("trunc"), al_sym("i32"), al_sym("i"))
                  ),
                  sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("m1"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("storex"),
                    al_sym("i32"),
                    al_sym("dst"),
                    al_sym("k"),
                    int64_t{4},
                    int64_t{0},
                    sexp(al_sym("trunc"), al_sym("i32"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                  ),
                  sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("m2"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("storex"),
                    al_sym("i32"),
                    al_sym("dst"),
                    al_sym("k"),
                    int64_t{4},
                    int64_t{0},
                    sexp(al_sym("trunc"), al_sym("i32"), sexp(al_sym("+"), al_sym("i"), int64_t{2}))
                  ),
                  sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("m3"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("storex"),
                    al_sym("i32"),
                    al_sym("dst"),
                    al_sym("k"),
                    int64_t{4},
                    int64_t{0},
                    sexp(al_sym("trunc"), al_sym("i32"), sexp(al_sym("+"), al_sym("i"), int64_t{3}))
                  ),
                  sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{4}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("u<="),
            sexp(
              al_sym("-"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{0})
              ),
              al_sym("min_v")
            ),
            al_sym("span")
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("storex"),
              al_sym("i32"),
              al_sym("dst"),
              al_sym("k"),
              int64_t{4},
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("i"))
            ),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(al_sym("ret"), al_sym("k"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w1d_i32_filter_count",
    sexp(
      sexp(al_sym("vp"), al_sym("ptr")),
      sexp(al_sym("lo"), al_sym("i64")),
      sexp(al_sym("hi"), al_sym("i64")),
      sexp(al_sym("min_v"), al_sym("i64")),
      sexp(al_sym("span"), al_sym("i64"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("impl"),
      sexp(
        al_sym("x86-64"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_avx2_fma")),
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1x_i32_filter_count_avx",
            al_sym("vp"),
            al_sym("lo"),
            al_sym("hi"),
            al_sym("min_v"),
            sexp(al_sym("+"), al_sym("min_v"), al_sym("span"))
          )
        )
      ),
      sexp(
        al_sym("aarch64"),
        sexp(
          al_sym("tailcall"),
          "rt_w1x_i32_filter_count_avx",
          al_sym("vp"),
          al_sym("lo"),
          al_sym("hi"),
          al_sym("min_v"),
          sexp(al_sym("+"), al_sym("min_v"), al_sym("span"))
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("i"), al_sym("i64"), al_sym("lo")),
        sexp(al_sym("lim8"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), int64_t{7})),
        sexp(al_sym("k"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("lim8")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("c0"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{0})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                ),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{4})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("c1"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{8})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                ),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{12})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("c2"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{16})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                ),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{20})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("c3"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{24})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                ),
                sexp(
                  al_sym("select"),
                  sexp(
                    al_sym("u<="),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("sext"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{28})
                      ),
                      al_sym("min_v")
                    ),
                    al_sym("span")
                  ),
                  int64_t{1},
                  int64_t{0}
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("k"),
            sexp(
              al_sym("+"),
              al_sym("k"),
              sexp(
                al_sym("+"),
                sexp(al_sym("+"), al_sym("c0"), al_sym("c1")),
                sexp(al_sym("+"), al_sym("c2"), al_sym("c3"))
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{8}))
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("d0"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("vp"), al_sym("i"), int64_t{4}, int64_t{0})
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("k"),
            sexp(
              al_sym("+"),
              al_sym("k"),
              sexp(
                al_sym("select"),
                sexp(al_sym("u<="), sexp(al_sym("-"), al_sym("d0"), al_sym("min_v")), al_sym("span")),
                int64_t{1},
                int64_t{0}
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      ),
      sexp(al_sym("ret"), al_sym("k"))
    )
  ), sexp(al_sym("routine"), "rt_b_i32_vec_filter_range", sexp(
    sexp(al_sym("v"), al_sym("val")),
    sexp(al_sym("lo_v"), al_sym("val")),
    sexp(al_sym("hi_v"), al_sym("val")),
    sexp(al_sym("min_val"), al_sym("val")),
    sexp(al_sym("max_val"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let"), sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))), sexp(
    al_sym("if"),
    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("wv"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(
        al_sym("and"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{-5}),
        int64_t{248}
      ),
      int64_t{184}
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("wv"))
  ), sexp(al_sym("let"), sexp(
    sexp(al_sym("wlo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lo_v"))),
    sexp(al_sym("whi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hi_v"))),
    sexp(al_sym("wmn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("min_val"))),
    sexp(al_sym("wmx"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("max_val")))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wlo"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("whi"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wmn"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wmx"), int64_t{7}), int64_t{0})
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("n"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{3})
      ),
      sexp(al_sym("lo"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wlo"), int64_t{3})),
      sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("whi"), int64_t{3})),
      sexp(al_sym("mn"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wmn"), int64_t{3})),
      sexp(al_sym("mx"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wmx"), int64_t{3}))
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<"), al_sym("lo"), int64_t{0}),
        sexp(al_sym("<"), al_sym("hi"), al_sym("lo")),
        sexp(al_sym(">"), al_sym("hi"), al_sym("n"))
      ),
      sexp(al_sym("tailcall"), "rt_prim_oob_val")
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<"), al_sym("mn"), int64_t{-2147483648}),
        sexp(al_sym(">"), al_sym("mn"), int64_t{2147483647}),
        sexp(al_sym("<"), al_sym("mx"), int64_t{-2147483648}),
        sexp(al_sym(">"), al_sym("mx"), int64_t{2147483647})
      ),
      sexp(al_sym("tailcall"), "rt_w1d_err_i32_rng_val")
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("cnt"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), al_sym("lo")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(
          al_sym("call-void"),
          "rt_w1d_sb_charge",
          sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("cnt"), int64_t{5}))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("cnt"), int64_t{0}),
          sexp(al_sym(">"), al_sym("mn"), al_sym("mx"))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("p0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{16})),
            sexp(al_sym("pp0"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p0")))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("pp0"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), int64_t{16}, int64_t{8}), int64_t{184})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pp0"), int64_t{8}, int64_t{0}),
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p0"), int64_t{5}))
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("span"), al_sym("i64"), sexp(al_sym("-"), al_sym("mx"), al_sym("mn")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("cnt"), int64_t{4096}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("sbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16416})),
              sexp(al_sym("sbuf_i"), al_sym("i64"), sexp(al_sym("ptr->i64"), al_sym("sbuf"))),
              sexp(
                al_sym("k"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w1d_i32_filter_write",
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11})
                  ),
                  al_sym("sbuf"),
                  al_sym("lo"),
                  al_sym("hi"),
                  al_sym("mn"),
                  al_sym("span"),
                  int64_t{4104}
                )
              ),
              sexp(al_sym("nb"), al_sym("i64"), sexp(al_sym("shl"), al_sym("k"), int64_t{2})),
              sexp(
                al_sym("totb"),
                al_sym("i64"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("+"), sexp(al_sym("+"), int64_t{16}, al_sym("nb")), int64_t{7}),
                  int64_t{-8}
                )
              ),
              sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
              sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("pp"),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{184})
            ),
            sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("k")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("nb"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("p"), sexp(al_sym("-"), al_sym("totb"), int64_t{8}))
                  ),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("memcpy"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16})),
                  sexp(al_sym("i64->ptr"), al_sym("sbuf_i")),
                  al_sym("nb")
                )
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("k"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w1d_i32_filter_count",
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11})
                  ),
                  al_sym("lo"),
                  al_sym("hi"),
                  al_sym("mn"),
                  al_sym("span")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("k"), int64_t{0}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(al_sym("p0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{16})),
                  sexp(al_sym("pp0"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p0")))
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  al_sym("pp0"),
                  int64_t{0},
                  sexp(al_sym("or"), sexp(al_sym("shl"), int64_t{16}, int64_t{8}), int64_t{184})
                ),
                sexp(al_sym("store"), al_sym("i64"), al_sym("pp0"), int64_t{8}, int64_t{0}),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p0"), int64_t{5}))
                )
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("totb"),
                  al_sym("i64"),
                  sexp(
                    al_sym("and"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("k"), int64_t{2})),
                      int64_t{7}
                    ),
                    int64_t{-8}
                  )
                ),
                sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
                sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("pp"),
                int64_t{0},
                sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{184})
              ),
              sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("k")),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), al_sym("p"), sexp(al_sym("-"), al_sym("totb"), int64_t{8}))
                ),
                int64_t{0},
                int64_t{0}
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("_k2"),
                    al_sym("i64"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_i32_filter_write",
                      sexp(
                        al_sym("i64->ptr"),
                        sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11})
                      ),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16})),
                      al_sym("lo"),
                      al_sym("hi"),
                      al_sym("mn"),
                      al_sym("span"),
                      al_sym("k")
                    )
                  )
                ),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
                )
              )
            )
          )
        )
      )
    )
  )))));
}

/// Part 13 of Group D packed vector routines: `rt_b_f64_vec_filter_sel` .. `rt_b_f64_vec_filter_sel` (1 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p13() {
  return sexp(sexp(al_sym("routine"), "rt_b_f64_vec_filter_sel", sexp(
    sexp(al_sym("v"), al_sym("val")),
    sexp(al_sym("sel"), al_sym("val")),
    sexp(al_sym("op_v"), al_sym("val")),
    sexp(al_sym("lo_v"), al_sym("val")),
    sexp(al_sym("hi_v"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let"), sexp(
    sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v"))),
    sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("sel"))),
    sexp(al_sym("wo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("op_v")))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{56}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("wv"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ws")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{184}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("ws"))
  ), sexp(
    al_sym("if"),
    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wo"), int64_t{7}), int64_t{0}),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
  ), sexp(al_sym("let*"), sexp(sexp(al_sym("op"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wo"), int64_t{3}))), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("op"), int64_t{0}),
      sexp(al_sym(">"), al_sym("op"), int64_t{2})
    ),
    sexp(al_sym("tailcall"), "rt_prim_oob_val")
  ), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("lo"),
      al_sym("f64"),
      sexp(al_sym("call"), "rt_w1d_val_to_f64", al_sym("lo_v"))
    ),
    sexp(
      al_sym("hi"),
      al_sym("f64"),
      sexp(al_sym("call"), "rt_w1d_val_to_f64", al_sym("hi_v"))
    ),
    sexp(
      al_sym("vn"),
      al_sym("i64"),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("v"))),
        int64_t{3}
      )
    ),
    sexp(
      al_sym("sn"),
      al_sym("i64"),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), al_sym("sel"))),
        int64_t{3}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(
      al_sym("call-void"),
      "rt_w1d_sb_charge",
      sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("sn"), int64_t{5}))
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("sn"), int64_t{0}),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("p0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{16})),
        sexp(al_sym("pp0"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p0")))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        al_sym("pp0"),
        int64_t{0},
        sexp(al_sym("or"), sexp(al_sym("shl"), int64_t{16}, int64_t{8}), int64_t{184})
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("pp0"), int64_t{8}, int64_t{0}),
      sexp(
        al_sym("ret"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p0"), int64_t{5}))
      )
    )
  ), sexp(al_sym("if"), sexp(al_sym("<="), al_sym("sn"), int64_t{4096}), sexp(al_sym("let*"), sexp(
    sexp(al_sym("sbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16388})),
    sexp(al_sym("sbuf_i"), al_sym("i64"), sexp(al_sym("ptr->i64"), al_sym("sbuf"))),
    sexp(
      al_sym("vp"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11})
      )
    ),
    sexp(
      al_sym("sp"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("sel")), int64_t{11})
      )
    ),
    sexp(al_sym("j"), al_sym("i64"), int64_t{0}),
    sexp(al_sym("lim4"), al_sym("i64"), sexp(al_sym("-"), al_sym("sn"), int64_t{3})),
    sexp(al_sym("k"), al_sym("i64"), int64_t{0})
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("op"), int64_t{0}),
    sexp(
      al_sym("progn"),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("j"), al_sym("lim4")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("r0"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{0})
              )
            ),
            sexp(
              al_sym("r1"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{4})
              )
            ),
            sexp(
              al_sym("r2"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{8})
              )
            ),
            sexp(
              al_sym("r3"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{12})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("u>="), al_sym("r0"), al_sym("vn")),
              sexp(al_sym("u>="), al_sym("r1"), al_sym("vn")),
              sexp(al_sym("u>="), al_sym("r2"), al_sym("vn")),
              sexp(al_sym("u>="), al_sym("r3"), al_sym("vn"))
            ),
            sexp(al_sym("tailcall"), "rt_prim_oob_val")
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("x0"),
                al_sym("f64"),
                sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r0"), int64_t{8}, int64_t{0})
              ),
              sexp(
                al_sym("x1"),
                al_sym("f64"),
                sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r1"), int64_t{8}, int64_t{0})
              ),
              sexp(
                al_sym("x2"),
                al_sym("f64"),
                sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r2"), int64_t{8}, int64_t{0})
              ),
              sexp(
                al_sym("x3"),
                al_sym("f64"),
                sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r3"), int64_t{8}, int64_t{0})
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i32"),
              al_sym("sbuf"),
              al_sym("k"),
              int64_t{4},
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("r0"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("k"),
              sexp(
                al_sym("+"),
                al_sym("k"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>="), al_sym("x0"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<="), al_sym("x0"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i32"),
              al_sym("sbuf"),
              al_sym("k"),
              int64_t{4},
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("r1"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("k"),
              sexp(
                al_sym("+"),
                al_sym("k"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>="), al_sym("x1"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<="), al_sym("x1"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i32"),
              al_sym("sbuf"),
              al_sym("k"),
              int64_t{4},
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("r2"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("k"),
              sexp(
                al_sym("+"),
                al_sym("k"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>="), al_sym("x2"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<="), al_sym("x2"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i32"),
              al_sym("sbuf"),
              al_sym("k"),
              int64_t{4},
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("r3"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("k"),
              sexp(
                al_sym("+"),
                al_sym("k"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>="), al_sym("x3"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<="), al_sym("x3"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{4}))
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("j"), al_sym("sn")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("r"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{0})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>="), al_sym("r"), al_sym("vn")),
            sexp(al_sym("tailcall"), "rt_prim_oob_val")
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("x"),
                al_sym("f64"),
                sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r"), int64_t{8}, int64_t{0})
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i32"),
              al_sym("sbuf"),
              al_sym("k"),
              int64_t{4},
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("r"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("k"),
              sexp(
                al_sym("+"),
                al_sym("k"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>="), al_sym("x"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<="), al_sym("x"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("op"), int64_t{1}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("j"), al_sym("lim4")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("r0"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{0})
                )
              ),
              sexp(
                al_sym("r1"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{4})
                )
              ),
              sexp(
                al_sym("r2"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{8})
                )
              ),
              sexp(
                al_sym("r3"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{12})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u>="), al_sym("r0"), al_sym("vn")),
                sexp(al_sym("u>="), al_sym("r1"), al_sym("vn")),
                sexp(al_sym("u>="), al_sym("r2"), al_sym("vn")),
                sexp(al_sym("u>="), al_sym("r3"), al_sym("vn"))
              ),
              sexp(al_sym("tailcall"), "rt_prim_oob_val")
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("x0"),
                  al_sym("f64"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r0"), int64_t{8}, int64_t{0})
                ),
                sexp(
                  al_sym("x1"),
                  al_sym("f64"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r1"), int64_t{8}, int64_t{0})
                ),
                sexp(
                  al_sym("x2"),
                  al_sym("f64"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r2"), int64_t{8}, int64_t{0})
                ),
                sexp(
                  al_sym("x3"),
                  al_sym("f64"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r3"), int64_t{8}, int64_t{0})
                )
              ),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("sbuf"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("r0"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("k"),
                sexp(
                  al_sym("+"),
                  al_sym("k"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<"), al_sym("x0"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("sbuf"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("r1"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("k"),
                sexp(
                  al_sym("+"),
                  al_sym("k"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<"), al_sym("x1"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("sbuf"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("r2"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("k"),
                sexp(
                  al_sym("+"),
                  al_sym("k"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<"), al_sym("x2"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("sbuf"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("r3"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("k"),
                sexp(
                  al_sym("+"),
                  al_sym("k"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<"), al_sym("x3"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{4}))
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("j"), al_sym("sn")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("r"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{0})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>="), al_sym("r"), al_sym("vn")),
              sexp(al_sym("tailcall"), "rt_prim_oob_val")
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("x"),
                  al_sym("f64"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r"), int64_t{8}, int64_t{0})
                )
              ),
              sexp(
                al_sym("storex"),
                al_sym("i32"),
                al_sym("sbuf"),
                al_sym("k"),
                int64_t{4},
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("r"))
              ),
              sexp(
                al_sym("set!"),
                al_sym("k"),
                sexp(
                  al_sym("+"),
                  al_sym("k"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<"), al_sym("x"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
            )
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("j"), al_sym("sn")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("r"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{0})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>="), al_sym("r"), al_sym("vn")),
            sexp(al_sym("tailcall"), "rt_prim_oob_val")
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("x"),
                al_sym("f64"),
                sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r"), int64_t{8}, int64_t{0})
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i32"),
              al_sym("sbuf"),
              al_sym("k"),
              int64_t{4},
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("r"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("k"),
              sexp(
                al_sym("+"),
                al_sym("k"),
                sexp(
                  al_sym("select"),
                  sexp(al_sym("f>"), al_sym("x"), al_sym("lo")),
                  int64_t{1},
                  int64_t{0}
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
          )
        )
      )
    )
  ), sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("nb"), al_sym("i64"), sexp(al_sym("shl"), al_sym("k"), int64_t{2})),
      sexp(
        al_sym("totb"),
        al_sym("i64"),
        sexp(
          al_sym("and"),
          sexp(al_sym("+"), sexp(al_sym("+"), int64_t{16}, al_sym("nb")), int64_t{7}),
          int64_t{-8}
        )
      ),
      sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
      sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pp"),
      int64_t{0},
      sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{184})
    ),
    sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("k")),
    sexp(
      al_sym("if"),
      sexp(al_sym(">"), al_sym("nb"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), al_sym("p"), sexp(al_sym("-"), al_sym("totb"), int64_t{8}))
          ),
          int64_t{0},
          int64_t{0}
        ),
        sexp(
          al_sym("memcpy"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16})),
          sexp(al_sym("i64->ptr"), al_sym("sbuf_i")),
          al_sym("nb")
        )
      )
    ),
    sexp(
      al_sym("ret"),
      sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
    )
  ))), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("vp0"),
        al_sym("ptr"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11})
        )
      ),
      sexp(
        al_sym("sp0"),
        al_sym("ptr"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("sel")), int64_t{11})
        )
      ),
      sexp(al_sym("j"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("k_tot"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("j"), al_sym("sn")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("r"),
            al_sym("i64"),
            sexp(
              al_sym("sext"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp0"), al_sym("j"), int64_t{4}, int64_t{0})
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>="), al_sym("r"), al_sym("vn")),
          sexp(al_sym("tailcall"), "rt_prim_oob_val")
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("x"),
              al_sym("f64"),
              sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp0"), al_sym("r"), int64_t{8}, int64_t{0})
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("k_tot"),
            sexp(
              al_sym("+"),
              al_sym("k_tot"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("op"), int64_t{0}),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>="), al_sym("x"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<="), al_sym("x"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("op"), int64_t{1}),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<"), al_sym("x"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>"), al_sym("x"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            )
          )
        )
      ),
      sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("k_tot"), int64_t{0}),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("p0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{16})),
          sexp(al_sym("pp0"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p0")))
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("pp0"),
          int64_t{0},
          sexp(al_sym("or"), sexp(al_sym("shl"), int64_t{16}, int64_t{8}), int64_t{184})
        ),
        sexp(al_sym("store"), al_sym("i64"), al_sym("pp0"), int64_t{8}, int64_t{0}),
        sexp(
          al_sym("ret"),
          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p0"), int64_t{5}))
        )
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("totb"),
          al_sym("i64"),
          sexp(
            al_sym("and"),
            sexp(
              al_sym("+"),
              sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("k_tot"), int64_t{2})),
              int64_t{7}
            ),
            int64_t{-8}
          )
        ),
        sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
        sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
        sexp(
          al_sym("vp"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{11})
          )
        ),
        sexp(
          al_sym("sp"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("sel")), int64_t{11})
          )
        ),
        sexp(
          al_sym("dp"),
          al_sym("ptr"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16}))
        ),
        sexp(al_sym("k"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        al_sym("pp"),
        int64_t{0},
        sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{184})
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("k_tot")),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("+"), al_sym("p"), sexp(al_sym("-"), al_sym("totb"), int64_t{8}))
        ),
        int64_t{0},
        int64_t{0}
      ),
      sexp(al_sym("set!"), al_sym("j"), int64_t{0}),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("j"), al_sym("sn")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("r"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{0})
              )
            ),
            sexp(
              al_sym("x"),
              al_sym("f64"),
              sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("r"), int64_t{8}, int64_t{0})
            )
          ),
          sexp(
            al_sym("storex"),
            al_sym("i32"),
            al_sym("dp"),
            al_sym("k"),
            int64_t{4},
            int64_t{0},
            sexp(al_sym("trunc"), al_sym("i32"), al_sym("r"))
          ),
          sexp(
            al_sym("set!"),
            al_sym("k"),
            sexp(
              al_sym("+"),
              al_sym("k"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("op"), int64_t{0}),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>="), al_sym("x"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<="), al_sym("x"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("op"), int64_t{1}),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f<"), al_sym("x"), al_sym("hi")),
                    int64_t{1},
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("f>"), al_sym("x"), al_sym("lo")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("k"), al_sym("k_tot")),
            sexp(al_sym("break"))
          )
        ),
        sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
      )
    )
  ))))));
}

/// Part 14 of Group D packed vector routines: `rt_b_i32_vec_hist` .. `rt_b_f64_vec_scatter_add` (2 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p14() {
  return sexp(sexp(al_sym("routine"), "rt_b_i32_vec_hist", sexp(
    sexp(al_sym("idx"), al_sym("val")),
    sexp(al_sym("lo_v"), al_sym("val")),
    sexp(al_sym("hi_v"), al_sym("val")),
    sexp(al_sym("nb_v"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx"))),
      sexp(al_sym("wlo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lo_v"))),
      sexp(al_sym("whi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hi_v"))),
      sexp(al_sym("wnb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nb_v")))
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{5}),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("and"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{-5}),
            int64_t{248}
          ),
          int64_t{184}
        )
      ),
      sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("wi"))
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wlo"), int64_t{7}), int64_t{0}),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("whi"), int64_t{7}), int64_t{0}),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wnb"), int64_t{7}), int64_t{0})
      ),
      sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("n"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{3})
        ),
        sexp(al_sym("lo"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wlo"), int64_t{3})),
        sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("whi"), int64_t{3})),
        sexp(al_sym("nb"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wnb"), int64_t{3}))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("lo"), int64_t{0}),
          sexp(al_sym("<"), al_sym("hi"), al_sym("lo")),
          sexp(al_sym(">"), al_sym("hi"), al_sym("n")),
          sexp(al_sym("<"), al_sym("nb"), int64_t{0}),
          sexp(al_sym(">"), al_sym("nb"), int64_t{1048576})
        ),
        sexp(al_sym("tailcall"), "rt_prim_oob_val")
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(
          al_sym("call-void"),
          "rt_w1d_sb_charge",
          sexp(
            al_sym("+"),
            sexp(
              al_sym("+"),
              int64_t{1},
              sexp(al_sym("shr"), sexp(al_sym("-"), al_sym("hi"), al_sym("lo")), int64_t{5})
            ),
            sexp(al_sym("shr"), al_sym("nb"), int64_t{3})
          )
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("totb"),
            al_sym("i64"),
            sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("nb"), int64_t{3}))
          ),
          sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
          sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
          sexp(
            al_sym("dp"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16}))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("pp"),
          int64_t{0},
          sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{136})
        ),
        sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("nb")),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("nb"), int64_t{0}),
          sexp(
            al_sym("memset"),
            al_sym("dp"),
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
            sexp(al_sym("shl"), al_sym("nb"), int64_t{3})
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("ip"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("idx")), int64_t{11})
              )
            ),
            sexp(al_sym("i"), al_sym("i64"), al_sym("lo")),
            sexp(al_sym("lim4"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), int64_t{3}))
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("lim4")),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("g0"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{0})
                  )
                ),
                sexp(
                  al_sym("g1"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{4})
                  )
                ),
                sexp(
                  al_sym("g2"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{8})
                  )
                ),
                sexp(
                  al_sym("g3"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{12})
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("g0"), al_sym("nb")),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  al_sym("dp"),
                  al_sym("g0"),
                  int64_t{8},
                  int64_t{0},
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("loadx"), al_sym("i64"), al_sym("dp"), al_sym("g0"), int64_t{8}, int64_t{0}),
                    int64_t{1}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("g1"), al_sym("nb")),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  al_sym("dp"),
                  al_sym("g1"),
                  int64_t{8},
                  int64_t{0},
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("loadx"), al_sym("i64"), al_sym("dp"), al_sym("g1"), int64_t{8}, int64_t{0}),
                    int64_t{1}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("g2"), al_sym("nb")),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  al_sym("dp"),
                  al_sym("g2"),
                  int64_t{8},
                  int64_t{0},
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("loadx"), al_sym("i64"), al_sym("dp"), al_sym("g2"), int64_t{8}, int64_t{0}),
                    int64_t{1}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("g3"), al_sym("nb")),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  al_sym("dp"),
                  al_sym("g3"),
                  int64_t{8},
                  int64_t{0},
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("loadx"), al_sym("i64"), al_sym("dp"), al_sym("g3"), int64_t{8}, int64_t{0}),
                    int64_t{1}
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{4}))
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("g"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{0})
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("g"), al_sym("nb")),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  al_sym("dp"),
                  al_sym("g"),
                  int64_t{8},
                  int64_t{0},
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("loadx"), al_sym("i64"), al_sym("dp"), al_sym("g"), int64_t{8}, int64_t{0}),
                    int64_t{1}
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            )
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
        )
      )
    )
  )), sexp(al_sym("routine"), "rt_b_f64_vec_scatter_add", sexp(
    sexp(al_sym("idx"), al_sym("val")),
    sexp(al_sym("vals"), al_sym("val")),
    sexp(al_sym("lo_v"), al_sym("val")),
    sexp(al_sym("hi_v"), al_sym("val")),
    sexp(al_sym("nb_v"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let"), sexp(
    sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("idx"))),
    sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("vals"))),
    sexp(al_sym("wlo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lo_v"))),
    sexp(al_sym("whi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hi_v"))),
    sexp(al_sym("wnb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nb_v")))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{184}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("wi"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{56}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("wv"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wlo"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("whi"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wnb"), int64_t{7}), int64_t{0})
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("ni"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wi")), int64_t{3})
      ),
      sexp(
        al_sym("nv"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{3})
      ),
      sexp(al_sym("lo"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wlo"), int64_t{3})),
      sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("whi"), int64_t{3})),
      sexp(al_sym("nb"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wnb"), int64_t{3}))
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<"), al_sym("lo"), int64_t{0}),
        sexp(al_sym("<"), al_sym("hi"), al_sym("lo")),
        sexp(al_sym(">"), al_sym("hi"), al_sym("ni")),
        sexp(al_sym(">"), al_sym("hi"), al_sym("nv")),
        sexp(al_sym("<"), al_sym("nb"), int64_t{0}),
        sexp(al_sym(">"), al_sym("nb"), int64_t{1048576})
      ),
      sexp(al_sym("tailcall"), "rt_prim_oob_val")
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
      sexp(
        al_sym("call-void"),
        "rt_w1d_sb_charge",
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            int64_t{1},
            sexp(al_sym("shr"), sexp(al_sym("-"), al_sym("hi"), al_sym("lo")), int64_t{5})
          ),
          sexp(al_sym("shr"), al_sym("nb"), int64_t{3})
        )
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("totb"),
          al_sym("i64"),
          sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("nb"), int64_t{3}))
        ),
        sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
        sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
        sexp(
          al_sym("dp"),
          al_sym("ptr"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16}))
        )
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        al_sym("pp"),
        int64_t{0},
        sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{56})
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("nb")),
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("nb"), int64_t{0}),
        sexp(
          al_sym("memset"),
          al_sym("dp"),
          sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
          sexp(al_sym("shl"), al_sym("nb"), int64_t{3})
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("ip"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("idx")), int64_t{11})
            )
          ),
          sexp(
            al_sym("vp"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("vals")), int64_t{11})
            )
          ),
          sexp(al_sym("i"), al_sym("i64"), al_sym("lo")),
          sexp(al_sym("lim4"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), int64_t{3}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("lim4")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("g0"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{0})
                )
              ),
              sexp(
                al_sym("g1"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{4})
                )
              ),
              sexp(
                al_sym("g2"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{8})
                )
              ),
              sexp(
                al_sym("g3"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{12})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("g0"), al_sym("nb")),
              sexp(
                al_sym("storex"),
                al_sym("f64"),
                al_sym("dp"),
                al_sym("g0"),
                int64_t{8},
                int64_t{0},
                sexp(
                  al_sym("fadd"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("dp"), al_sym("g0"), int64_t{8}, int64_t{0}),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{0})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("g1"), al_sym("nb")),
              sexp(
                al_sym("storex"),
                al_sym("f64"),
                al_sym("dp"),
                al_sym("g1"),
                int64_t{8},
                int64_t{0},
                sexp(
                  al_sym("fadd"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("dp"), al_sym("g1"), int64_t{8}, int64_t{0}),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{8})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("g2"), al_sym("nb")),
              sexp(
                al_sym("storex"),
                al_sym("f64"),
                al_sym("dp"),
                al_sym("g2"),
                int64_t{8},
                int64_t{0},
                sexp(
                  al_sym("fadd"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("dp"), al_sym("g2"), int64_t{8}, int64_t{0}),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{16})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("g3"), al_sym("nb")),
              sexp(
                al_sym("storex"),
                al_sym("f64"),
                al_sym("dp"),
                al_sym("g3"),
                int64_t{8},
                int64_t{0},
                sexp(
                  al_sym("fadd"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("dp"), al_sym("g3"), int64_t{8}, int64_t{0}),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{24})
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{4}))
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("g"),
                al_sym("i64"),
                sexp(
                  al_sym("sext"),
                  al_sym("i64"),
                  sexp(al_sym("loadx"), al_sym("i32"), al_sym("ip"), al_sym("i"), int64_t{4}, int64_t{0})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("g"), al_sym("nb")),
              sexp(
                al_sym("storex"),
                al_sym("f64"),
                al_sym("dp"),
                al_sym("g"),
                int64_t{8},
                int64_t{0},
                sexp(
                  al_sym("fadd"),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("dp"), al_sym("g"), int64_t{8}, int64_t{0}),
                  sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{0})
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
      )
    )
  ))));
}

/// Part 15 of Group D packed vector routines: `rt_b_i64_vec_radix_part8` .. `rt_b_i64_vec_radix_part8` (1 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p15() {
  return sexp(sexp(al_sym("routine"), "rt_b_i64_vec_radix_part8", sexp(
    sexp(al_sym("keys"), al_sym("val")),
    sexp(al_sym("vals"), al_sym("val")),
    sexp(al_sym("lo_v"), al_sym("val")),
    sexp(al_sym("hi_v"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let"), sexp(
    sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("keys"))),
    sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("vals"))),
    sexp(al_sym("wlo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lo_v"))),
    sexp(al_sym("whi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hi_v")))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wk")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{136}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i64v_val", al_sym("wk"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{56}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("wv"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wlo"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("whi"), int64_t{7}), int64_t{0})
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("nk"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wk")), int64_t{3})
    ),
    sexp(
      al_sym("nv"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{3})
    ),
    sexp(al_sym("lo"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wlo"), int64_t{3})),
    sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("whi"), int64_t{3}))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("lo"), int64_t{0}),
      sexp(al_sym("<"), al_sym("hi"), al_sym("lo")),
      sexp(al_sym(">"), al_sym("hi"), al_sym("nk")),
      sexp(al_sym(">"), al_sym("hi"), al_sym("nv")),
      sexp(al_sym(">"), sexp(al_sym("-"), al_sym("hi"), al_sym("lo")), int64_t{8388608})
    ),
    sexp(al_sym("tailcall"), "rt_prim_oob_val")
  ), sexp(al_sym("let"), sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), al_sym("lo")))), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(
      al_sym("call-void"),
      "rt_w1d_sb_charge",
      sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("n"), int64_t{4}))
    )
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("cnts_i"),
      al_sym("i64"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{64}))
    ),
    sexp(
      al_sym("cur_i"),
      al_sym("i64"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{64}))
    )
  ), sexp(
    al_sym("memset"),
    sexp(al_sym("i64->ptr"), al_sym("cnts_i")),
    sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
    int64_t{64}
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("kp0"),
        al_sym("ptr"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("keys")), int64_t{11})
        )
      ),
      sexp(al_sym("cnts0"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cnts_i"))),
      sexp(al_sym("i"), al_sym("i64"), al_sym("lo")),
      sexp(al_sym("lim2"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), int64_t{1}))
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("i"), al_sym("lim2")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("k0"),
            al_sym("i64"),
            sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp0"), al_sym("i"), int64_t{8}, int64_t{0})
          ),
          sexp(
            al_sym("k1"),
            al_sym("i64"),
            sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp0"), al_sym("i"), int64_t{8}, int64_t{8})
          ),
          sexp(
            al_sym("b0"),
            al_sym("i64"),
            sexp(
              al_sym("shr"),
              sexp(
                al_sym("*"),
                sexp(al_sym("xor"), al_sym("k0"), sexp(al_sym("shr"), al_sym("k0"), int64_t{32})),
                int64_t{-7046029254386353131LL}
              ),
              int64_t{61}
            )
          ),
          sexp(
            al_sym("b1"),
            al_sym("i64"),
            sexp(
              al_sym("shr"),
              sexp(
                al_sym("*"),
                sexp(al_sym("xor"), al_sym("k1"), sexp(al_sym("shr"), al_sym("k1"), int64_t{32})),
                int64_t{-7046029254386353131LL}
              ),
              int64_t{61}
            )
          )
        ),
        sexp(
          al_sym("storex"),
          al_sym("i64"),
          al_sym("cnts0"),
          al_sym("b0"),
          int64_t{8},
          int64_t{0},
          sexp(
            al_sym("+"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              al_sym("cnts0"),
              al_sym("b0"),
              int64_t{8},
              int64_t{0}
            ),
            int64_t{1}
          )
        ),
        sexp(
          al_sym("storex"),
          al_sym("i64"),
          al_sym("cnts0"),
          al_sym("b1"),
          int64_t{8},
          int64_t{0},
          sexp(
            al_sym("+"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              al_sym("cnts0"),
              al_sym("b1"),
              int64_t{8},
              int64_t{0}
            ),
            int64_t{1}
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{2}))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("k"),
            al_sym("i64"),
            sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp0"), al_sym("i"), int64_t{8}, int64_t{0})
          ),
          sexp(
            al_sym("b"),
            al_sym("i64"),
            sexp(
              al_sym("shr"),
              sexp(
                al_sym("*"),
                sexp(al_sym("xor"), al_sym("k"), sexp(al_sym("shr"), al_sym("k"), int64_t{32})),
                int64_t{-7046029254386353131LL}
              ),
              int64_t{61}
            )
          )
        ),
        sexp(
          al_sym("storex"),
          al_sym("i64"),
          al_sym("cnts0"),
          al_sym("b"),
          int64_t{8},
          int64_t{0},
          sexp(
            al_sym("+"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              al_sym("cnts0"),
              al_sym("b"),
              int64_t{8},
              int64_t{0}
            ),
            int64_t{1}
          )
        )
      )
    )
  ), sexp(al_sym("let*"), sexp(
    sexp(al_sym("po"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{88})),
    sexp(al_sym("ppo"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("po")))
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("ppo"),
    int64_t{0},
    sexp(al_sym("or"), sexp(al_sym("shl"), int64_t{88}, int64_t{8}), int64_t{136})
  ), sexp(al_sym("store"), al_sym("i64"), al_sym("ppo"), int64_t{8}, int64_t{9}), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("offs_v"),
        al_sym("val"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("po"), int64_t{5}))
      ),
      sexp(
        al_sym("tot_b"),
        al_sym("i64"),
        sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("acc"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("cnts1"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cnts_i"))),
        sexp(al_sym("cur1"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur_i"))),
        sexp(al_sym("b"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("b"), int64_t{8}),
        sexp(
          al_sym("storex"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("po"), int64_t{16})),
          al_sym("b"),
          int64_t{8},
          int64_t{0},
          al_sym("acc")
        ),
        sexp(
          al_sym("storex"),
          al_sym("i64"),
          al_sym("cur1"),
          al_sym("b"),
          int64_t{8},
          int64_t{0},
          al_sym("acc")
        ),
        sexp(
          al_sym("set!"),
          al_sym("acc"),
          sexp(
            al_sym("+"),
            al_sym("acc"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              al_sym("cnts1"),
              al_sym("b"),
              int64_t{8},
              int64_t{0}
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("b"), sexp(al_sym("+"), al_sym("b"), int64_t{1}))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("po"), int64_t{16})),
        int64_t{64},
        al_sym("acc")
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("pk"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("tot_b"))),
        sexp(al_sym("ppk"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pk")))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        al_sym("ppk"),
        int64_t{0},
        sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("tot_b"), int64_t{8}), int64_t{136})
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ppk"), int64_t{8}, al_sym("n")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("pks_v"),
            al_sym("val"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("pk"), int64_t{5}))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("pv"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("tot_b"))),
            sexp(al_sym("ppv"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("pv")))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("ppv"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("tot_b"), int64_t{8}), int64_t{56})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("ppv"), int64_t{8}, al_sym("n")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("pvs_v"),
                al_sym("val"),
                sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("pv"), int64_t{5}))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("kp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("keys")), int64_t{11})
                  )
                ),
                sexp(
                  al_sym("vp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("vals")), int64_t{11})
                  )
                ),
                sexp(
                  al_sym("dk"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("pks_v")), int64_t{11})
                  )
                ),
                sexp(
                  al_sym("dv"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("pvs_v")), int64_t{11})
                  )
                ),
                sexp(al_sym("cur2"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur_i"))),
                sexp(al_sym("i"), al_sym("i64"), al_sym("lo")),
                sexp(al_sym("lim2"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), int64_t{1}))
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("i"), al_sym("lim2")),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(al_sym("k0"), al_sym("i64"), sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp"), al_sym("i"), int64_t{8}, int64_t{0})),
                    sexp(al_sym("k1"), al_sym("i64"), sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp"), al_sym("i"), int64_t{8}, int64_t{8})),
                    sexp(al_sym("v0"), al_sym("f64"), sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{0})),
                    sexp(al_sym("v1"), al_sym("f64"), sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{8})),
                    sexp(al_sym("b0"), al_sym("i64"), sexp(al_sym("shr"), sexp(al_sym("*"), sexp(al_sym("xor"), al_sym("k0"), sexp(al_sym("shr"), al_sym("k0"), int64_t{32})), int64_t{-7046029254386353131LL}), int64_t{61})),
                    sexp(al_sym("b1"), al_sym("i64"), sexp(al_sym("shr"), sexp(al_sym("*"), sexp(al_sym("xor"), al_sym("k1"), sexp(al_sym("shr"), al_sym("k1"), int64_t{32})), int64_t{-7046029254386353131LL}), int64_t{61})),
                    sexp(al_sym("p0"), al_sym("i64"), sexp(al_sym("loadx"), al_sym("i64"), al_sym("cur2"), al_sym("b0"), int64_t{8}, int64_t{0}))
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    al_sym("cur2"),
                    al_sym("b0"),
                    int64_t{8},
                    int64_t{0},
                    sexp(al_sym("+"), al_sym("p0"), int64_t{1})
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    al_sym("dk"),
                    al_sym("p0"),
                    int64_t{8},
                    int64_t{0},
                    al_sym("k0")
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("f64"),
                    al_sym("dv"),
                    al_sym("p0"),
                    int64_t{8},
                    int64_t{0},
                    al_sym("v0")
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("p1"), al_sym("i64"), sexp(al_sym("loadx"), al_sym("i64"), al_sym("cur2"), al_sym("b1"), int64_t{8}, int64_t{0}))),
                    sexp(al_sym("storex"), al_sym("i64"), al_sym("cur2"), al_sym("b1"), int64_t{8}, int64_t{0}, sexp(al_sym("+"), al_sym("p1"), int64_t{1})),
                    sexp(al_sym("storex"), al_sym("i64"), al_sym("dk"), al_sym("p1"), int64_t{8}, int64_t{0}, al_sym("k1")),
                    sexp(al_sym("storex"), al_sym("f64"), al_sym("dv"), al_sym("p1"), int64_t{8}, int64_t{0}, al_sym("v1"))
                  ),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{2}))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(al_sym("k"), al_sym("i64"), sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp"), al_sym("i"), int64_t{8}, int64_t{0})),
                    sexp(al_sym("b"), al_sym("i64"), sexp(al_sym("shr"), sexp(al_sym("*"), sexp(al_sym("xor"), al_sym("k"), sexp(al_sym("shr"), al_sym("k"), int64_t{32})), int64_t{-7046029254386353131LL}), int64_t{61})),
                    sexp(al_sym("pos"), al_sym("i64"), sexp(al_sym("loadx"), al_sym("i64"), al_sym("cur2"), al_sym("b"), int64_t{8}, int64_t{0}))
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    al_sym("cur2"),
                    al_sym("b"),
                    int64_t{8},
                    int64_t{0},
                    sexp(al_sym("+"), al_sym("pos"), int64_t{1})
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    al_sym("dk"),
                    al_sym("pos"),
                    int64_t{8},
                    int64_t{0},
                    al_sym("k")
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("f64"),
                    al_sym("dv"),
                    al_sym("pos"),
                    int64_t{8},
                    int64_t{0},
                    sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{0})
                  )
                )
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("tail_v"),
                  al_sym("val"),
                  sexp(al_sym("call"), "rt_b_cons", al_sym("pks_v"), al_sym("pvs_v"))
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("call"), "rt_b_cons", al_sym("offs_v"), al_sym("tail_v"))
              )
            )
          )
        )
      )
    )
  ))))))));
}

/// Part 16 of Group D packed vector routines: `rt_b_i32_vec_pack_cond` .. `rt_b_i64_vec_count_distinct_sel` (3 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p16() {
  return sexp(sexp(al_sym("routine"), "rt_b_i32_vec_pack_cond", sexp(
    sexp(al_sym("a"), al_sym("val")),
    sexp(al_sym("b"), al_sym("val")),
    sexp(al_sym("sh_v"), al_sym("val")),
    sexp(al_sym("cv"), al_sym("val")),
    sexp(al_sym("lo_v"), al_sym("val")),
    sexp(al_sym("hi_v"), al_sym("val")),
    sexp(al_sym("disc_v"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("a"))),
      sexp(al_sym("wb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("b"))),
      sexp(al_sym("wc"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("cv")))
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{5}),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("and"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wa")), int64_t{-5}),
            int64_t{248}
          ),
          int64_t{184}
        ),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{5}),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("and"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wb")), int64_t{-5}),
            int64_t{248}
          ),
          int64_t{184}
        ),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wc"), int64_t{7}), int64_t{5}),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("and"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wc")), int64_t{-5}),
            int64_t{248}
          ),
          int64_t{184}
        )
      ),
      sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("wa"))
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("wsh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("sh_v"))),
        sexp(al_sym("wlo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lo_v"))),
        sexp(al_sym("whi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hi_v"))),
        sexp(al_sym("wds"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("disc_v")))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wsh"), int64_t{7}), int64_t{0}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wlo"), int64_t{7}), int64_t{0}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("whi"), int64_t{7}), int64_t{0}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wds"), int64_t{7}), int64_t{0})
        ),
        sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("n"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wa")), int64_t{3})
          ),
          sexp(
            al_sym("nb"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wb")), int64_t{3})
          ),
          sexp(
            al_sym("nc"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wc")), int64_t{3})
          ),
          sexp(al_sym("sh"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wsh"), int64_t{3})),
          sexp(al_sym("mn"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wlo"), int64_t{3})),
          sexp(al_sym("mx"), al_sym("i64"), sexp(al_sym("sar"), al_sym("whi"), int64_t{3})),
          sexp(al_sym("disc"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wds"), int64_t{3}))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), al_sym("n"), al_sym("nb")),
            sexp(al_sym("!="), al_sym("n"), al_sym("nc")),
            sexp(al_sym("<"), al_sym("sh"), int64_t{0}),
            sexp(al_sym(">"), al_sym("sh"), int64_t{30}),
            sexp(al_sym(">"), al_sym("mn"), al_sym("mx")),
            sexp(al_sym("<"), al_sym("disc"), int64_t{-2147483648}),
            sexp(al_sym(">"), al_sym("disc"), int64_t{2147483647})
          ),
          sexp(al_sym("tailcall"), "rt_prim_oob_val")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("n"), int64_t{5}))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("totb"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("n"), int64_t{2})),
                  int64_t{7}
                ),
                int64_t{-8}
              )
            ),
            sexp(al_sym("p"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("totb"))),
            sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
            sexp(
              al_sym("ap"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("a")), int64_t{11})
              )
            ),
            sexp(
              al_sym("bp"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("b")), int64_t{11})
              )
            ),
            sexp(
              al_sym("cp"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("cv")), int64_t{11})
              )
            ),
            sexp(
              al_sym("dp"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), int64_t{16}))
            ),
            sexp(al_sym("span"), al_sym("i64"), sexp(al_sym("-"), al_sym("mx"), al_sym("mn"))),
            sexp(
              al_sym("bmask"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("sh")), int64_t{1})
            ),
            sexp(
              al_sym("alim"),
              al_sym("i64"),
              sexp(al_sym("shl"), int64_t{1}, sexp(al_sym("-"), int64_t{31}, al_sym("sh")))
            ),
            sexp(al_sym("i"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("pp"),
            int64_t{0},
            sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("totb"), int64_t{8}), int64_t{184})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pp"), int64_t{8}, al_sym("n")),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("n"), int64_t{0}),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), al_sym("p"), sexp(al_sym("-"), al_sym("totb"), int64_t{8}))
              ),
              int64_t{0},
              int64_t{0}
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("n")),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("c"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("cp"), al_sym("i"), int64_t{4}, int64_t{0})
                  )
                ),
                sexp(
                  al_sym("av"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("ap"), al_sym("i"), int64_t{4}, int64_t{0})
                  )
                ),
                sexp(
                  al_sym("bv"),
                  al_sym("i64"),
                  sexp(
                    al_sym("sext"),
                    al_sym("i64"),
                    sexp(al_sym("loadx"), al_sym("i32"), al_sym("bp"), al_sym("i"), int64_t{4}, int64_t{0})
                  )
                ),
                sexp(
                  al_sym("in_r"),
                  al_sym("i64"),
                  sexp(
                    al_sym("select"),
                    sexp(al_sym("u<="), sexp(al_sym("-"), al_sym("c"), al_sym("mn")), al_sym("span")),
                    int64_t{1},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), al_sym("in_r"), int64_t{0}),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u>="), al_sym("av"), al_sym("alim")),
                    sexp(al_sym("u>"), al_sym("bv"), al_sym("bmask"))
                  )
                ),
                sexp(al_sym("tailcall"), "rt_prim_oob_val")
              ),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("pk"),
                    al_sym("i64"),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("shl"), al_sym("av"), al_sym("sh")),
                      sexp(al_sym("and"), al_sym("bv"), al_sym("bmask"))
                    )
                  ),
                  sexp(
                    al_sym("outv"),
                    al_sym("i64"),
                    sexp(
                      al_sym("select"),
                      sexp(al_sym("!="), al_sym("in_r"), int64_t{0}),
                      al_sym("pk"),
                      al_sym("disc")
                    )
                  )
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("i32"),
                  al_sym("dp"),
                  al_sym("i"),
                  int64_t{4},
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i32"), al_sym("outv"))
                ),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              )
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("p"), int64_t{5}))
          )
        )
      )
    )
  )), sexp(
    al_sym("routine"),
    "rt_w1d_cdist_run",
    sexp(
      sexp(al_sym("kp"), al_sym("ptr")),
      sexp(al_sym("sp"), al_sym("ptr")),
      sexp(al_sym("hkp"), al_sym("ptr")),
      sexp(al_sym("j_in"), al_sym("i64")),
      sexp(al_sym("ctx"), al_sym("ptr"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("j"), al_sym("i64"), al_sym("j_in")),
        sexp(
          al_sym("nk"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{0})
        ),
        sexp(
          al_sym("ns"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{8})
        ),
        sexp(
          al_sym("mask"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{16})
        ),
        sexp(
          al_sym("salt"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{24})
        ),
        sexp(
          al_sym("used"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{32})
        ),
        sexp(
          al_sym("lim"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("mask"), int64_t{33554431}),
            sexp(al_sym("+"), al_sym("mask"), int64_t{2}),
            sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("mask"), int64_t{1}), int64_t{1})
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("j"), al_sym("ns")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("r"),
              al_sym("i64"),
              sexp(
                al_sym("sext"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i32"), al_sym("sp"), al_sym("j"), int64_t{4}, int64_t{0})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>="), al_sym("r"), al_sym("nk")),
            sexp(al_sym("ret"), int64_t{-1})
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("k"),
                al_sym("i64"),
                sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp"), al_sym("r"), int64_t{8}, int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("k"), int64_t{0}),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{40}, int64_t{1}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(al_sym("x0"), al_sym("i64"), sexp(al_sym("xor"), al_sym("k"), al_sym("salt"))),
                  sexp(
                    al_sym("h"),
                    al_sym("i64"),
                    sexp(
                      al_sym("*"),
                      sexp(al_sym("xor"), al_sym("x0"), sexp(al_sym("shr"), al_sym("x0"), int64_t{32})),
                      int64_t{-7046029254386353131LL}
                    )
                  ),
                  sexp(
                    al_sym("s"),
                    al_sym("i64"),
                    sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("h"), int64_t{32}), al_sym("mask"))
                  )
                ),
                sexp(
                  al_sym("while"),
                  sexp(al_sym("=="), int64_t{0}, int64_t{0}),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("ek"),
                        al_sym("i64"),
                        sexp(al_sym("loadx"), al_sym("i64"), al_sym("hkp"), al_sym("s"), int64_t{8}, int64_t{0})
                      )
                    ),
                    sexp(al_sym("if"), sexp(al_sym("=="), al_sym("ek"), al_sym("k")), sexp(al_sym("break"))),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("ek"), int64_t{0}),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("storex"),
                          al_sym("i64"),
                          al_sym("hkp"),
                          al_sym("s"),
                          int64_t{8},
                          int64_t{0},
                          al_sym("k")
                        ),
                        sexp(al_sym("set!"), al_sym("used"), sexp(al_sym("+"), al_sym("used"), int64_t{1})),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym(">="), al_sym("used"), al_sym("lim")),
                          sexp(
                            al_sym("progn"),
                            sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("used")),
                            sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
                          )
                        ),
                        sexp(al_sym("break"))
                      )
                    ),
                    sexp(
                      al_sym("set!"),
                      al_sym("s"),
                      sexp(al_sym("and"), sexp(al_sym("+"), al_sym("s"), int64_t{1}), al_sym("mask"))
                    )
                  )
                )
              )
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{1}))
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("used")),
      sexp(al_sym("ret"), al_sym("j"))
    )
  ), sexp(al_sym("routine"), "rt_b_i64_vec_count_distinct_sel", sexp(sexp(al_sym("keys"), al_sym("val")), sexp(al_sym("sel"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let"), sexp(
    sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("keys"))),
    sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("sel")))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wk")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{136}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i64v_val", al_sym("wk"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ws")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{184}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i32v_val", al_sym("ws"))
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("nk"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wk")), int64_t{3})
    ),
    sexp(
      al_sym("ns"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ws")), int64_t{3})
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(
      al_sym("call-void"),
      "rt_w1d_sb_charge",
      sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("ns"), int64_t{4}))
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("ns"), int64_t{0}),
    sexp(al_sym("ret"), sexp(al_sym("fix-word"), int64_t{0}))
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("cap"), al_sym("i64"), int64_t{1024}),
      sexp(
        al_sym("cmax"),
        al_sym("i64"),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("ns"), int64_t{262144}),
          int64_t{1048576},
          int64_t{8192}
        )
      )
    ),
    sexp(
      al_sym("while"),
      sexp(
        al_sym("and"),
        sexp(al_sym("<"), al_sym("cap"), al_sym("cmax")),
        sexp(al_sym("<"), al_sym("cap"), sexp(al_sym("+"), al_sym("ns"), al_sym("ns")))
      ),
      sexp(al_sym("set!"), al_sym("cap"), sexp(al_sym("shl"), al_sym("cap"), int64_t{1}))
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("hk"),
          al_sym("val"),
          sexp(
            al_sym("call"),
            "rt_b_i64_vec_make",
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("cap"), int64_t{3})),
            sexp(al_sym("fix-word"), int64_t{0})
          )
        ),
        sexp(
          al_sym("ctx_i"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{48}))
        ),
        sexp(al_sym("salt"), al_sym("i64"), al_sym("ctx_i")),
        sexp(al_sym("used"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("j"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
        int64_t{0},
        al_sym("nk")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
        int64_t{8},
        al_sym("ns")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
        int64_t{24},
        al_sym("salt")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
        int64_t{32},
        int64_t{0}
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
        int64_t{40},
        int64_t{0}
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("j"), al_sym("ns")),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
          int64_t{16},
          sexp(al_sym("-"), al_sym("cap"), int64_t{1})
        ),
        sexp(
          al_sym("set!"),
          al_sym("j"),
          sexp(
            al_sym("call"),
            "rt_w1d_cdist_run",
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("keys")), int64_t{11})
            ),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("sel")), int64_t{11})
            ),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hk")), int64_t{11})
            ),
            al_sym("j"),
            sexp(al_sym("i64->ptr"), al_sym("ctx_i"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("j"), int64_t{0}),
          sexp(al_sym("tailcall"), "rt_prim_oob_val")
        ),
        sexp(
          al_sym("set!"),
          al_sym("used"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
            int64_t{32}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<"), al_sym("j"), al_sym("ns")),
            sexp(al_sym("<"), al_sym("cap"), int64_t{33554432}),
            sexp(al_sym(">="), sexp(al_sym("shl"), al_sym("used"), int64_t{1}), al_sym("cap"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("ncap"),
                al_sym("i64"),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("<"), al_sym("cap"), int64_t{16777216}),
                    sexp(
                      al_sym(">"),
                      sexp(al_sym("udiv"), sexp(al_sym("*"), al_sym("used"), al_sym("ns")), al_sym("j")),
                      al_sym("cap")
                    )
                  ),
                  sexp(al_sym("shl"), al_sym("cap"), int64_t{2}),
                  sexp(al_sym("shl"), al_sym("cap"), int64_t{1})
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sb_charge",
                sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("ncap"), int64_t{3}))
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("nmask"), al_sym("i64"), sexp(al_sym("-"), al_sym("ncap"), int64_t{1})),
                sexp(
                  al_sym("nhk"),
                  al_sym("val"),
                  sexp(
                    al_sym("call"),
                    "rt_b_i64_vec_make",
                    sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("ncap"), int64_t{3})),
                    sexp(al_sym("fix-word"), int64_t{0})
                  )
                ),
                sexp(
                  al_sym("nhkp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("nhk")), int64_t{11})
                  )
                ),
                sexp(
                  al_sym("ohkp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hk")), int64_t{11})
                  )
                ),
                sexp(al_sym("p"), al_sym("i64"), int64_t{0})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("p"), al_sym("cap")),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("ek"),
                      al_sym("i64"),
                      sexp(
                        al_sym("loadx"),
                        al_sym("i64"),
                        al_sym("ohkp"),
                        al_sym("p"),
                        int64_t{8},
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("ek"), int64_t{0}),
                    sexp(
                      al_sym("let*"),
                      sexp(
                        sexp(al_sym("ex0"), al_sym("i64"), sexp(al_sym("xor"), al_sym("ek"), al_sym("salt"))),
                        sexp(
                          al_sym("eh"),
                          al_sym("i64"),
                          sexp(al_sym("*"), sexp(al_sym("xor"), al_sym("ex0"), sexp(al_sym("shr"), al_sym("ex0"), int64_t{32})), int64_t{-7046029254386353131LL})
                        ),
                        sexp(
                          al_sym("es"),
                          al_sym("i64"),
                          sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("eh"), int64_t{32}), al_sym("nmask"))
                        )
                      ),
                      sexp(
                        al_sym("while"),
                        sexp(
                          al_sym("!="),
                          sexp(al_sym("loadx"), al_sym("i64"), al_sym("nhkp"), al_sym("es"), int64_t{8}, int64_t{0}),
                          int64_t{0}
                        ),
                        sexp(
                          al_sym("set!"),
                          al_sym("es"),
                          sexp(al_sym("and"), sexp(al_sym("+"), al_sym("es"), int64_t{1}), al_sym("nmask"))
                        )
                      ),
                      sexp(
                        al_sym("storex"),
                        al_sym("i64"),
                        al_sym("nhkp"),
                        al_sym("es"),
                        int64_t{8},
                        int64_t{0},
                        al_sym("ek")
                      )
                    )
                  )
                ),
                sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{1}))
              ),
              sexp(al_sym("set!"), al_sym("hk"), al_sym("nhk")),
              sexp(al_sym("set!"), al_sym("cap"), al_sym("ncap"))
            )
          )
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("fix-word"),
          sexp(
            al_sym("shl"),
            sexp(
              al_sym("+"),
              al_sym("used"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
                int64_t{40}
              )
            ),
            int64_t{3}
          )
        )
      )
    )
  )))));
}

/// Part 17 of Group D packed vector routines: `rt_w1d_hash_sum_run` .. `rt_b_i64_vec_hash_sum` (2 routines).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_p17() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_w1d_hash_sum_run",
    sexp(
      sexp(al_sym("kp"), al_sym("ptr")),
      sexp(al_sym("vp"), al_sym("ptr")),
      sexp(al_sym("hkp"), al_sym("ptr")),
      sexp(al_sym("hsp"), al_sym("ptr")),
      sexp(al_sym("i_in"), al_sym("i64")),
      sexp(al_sym("ctx"), al_sym("ptr"))
    ),
    al_sym("->"),
    sexp(al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("i"), al_sym("i64"), al_sym("i_in")),
        sexp(
          al_sym("hi"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{0})
        ),
        sexp(
          al_sym("mask"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{8})
        ),
        sexp(
          al_sym("salt"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{16})
        ),
        sexp(
          al_sym("used"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{24})
        ),
        sexp(
          al_sym("lim"),
          al_sym("i64"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("mask"), int64_t{33554431}),
            sexp(al_sym("+"), al_sym("mask"), int64_t{2}),
            sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("mask"), int64_t{1}), int64_t{1})
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("k"),
              al_sym("i64"),
              sexp(al_sym("loadx"), al_sym("i64"), al_sym("kp"), al_sym("i"), int64_t{8}, int64_t{0})
            ),
            sexp(
              al_sym("xv"),
              al_sym("f64"),
              sexp(al_sym("loadx"), al_sym("f64"), al_sym("vp"), al_sym("i"), int64_t{8}, int64_t{0})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("k"), int64_t{0}),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{32}),
                int64_t{0}
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, int64_t{1}),
                sexp(al_sym("store"), al_sym("f64"), al_sym("ctx"), int64_t{40}, al_sym("xv"))
              ),
              sexp(
                al_sym("store"),
                al_sym("f64"),
                al_sym("ctx"),
                int64_t{40},
                sexp(
                  al_sym("fadd"),
                  sexp(al_sym("load"), al_sym("f64"), al_sym("ctx"), int64_t{40}),
                  al_sym("xv")
                )
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("x0"), al_sym("i64"), sexp(al_sym("xor"), al_sym("k"), al_sym("salt"))),
                sexp(
                  al_sym("h"),
                  al_sym("i64"),
                  sexp(
                    al_sym("*"),
                    sexp(al_sym("xor"), al_sym("x0"), sexp(al_sym("shr"), al_sym("x0"), int64_t{32})),
                    int64_t{-7046029254386353131LL}
                  )
                ),
                sexp(
                  al_sym("s"),
                  al_sym("i64"),
                  sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("h"), int64_t{32}), al_sym("mask"))
                )
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("=="), int64_t{0}, int64_t{0}),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("ek"),
                      al_sym("i64"),
                      sexp(al_sym("loadx"), al_sym("i64"), al_sym("hkp"), al_sym("s"), int64_t{8}, int64_t{0})
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("ek"), al_sym("k")),
                    sexp(
                      al_sym("progn"),
                      sexp(
                        al_sym("storex"),
                        al_sym("f64"),
                        al_sym("hsp"),
                        al_sym("s"),
                        int64_t{8},
                        int64_t{0},
                        sexp(
                          al_sym("fadd"),
                          sexp(al_sym("loadx"), al_sym("f64"), al_sym("hsp"), al_sym("s"), int64_t{8}, int64_t{0}),
                          al_sym("xv")
                        )
                      ),
                      sexp(al_sym("break"))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("ek"), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(
                        al_sym("storex"),
                        al_sym("i64"),
                        al_sym("hkp"),
                        al_sym("s"),
                        int64_t{8},
                        int64_t{0},
                        al_sym("k")
                      ),
                      sexp(
                        al_sym("storex"),
                        al_sym("f64"),
                        al_sym("hsp"),
                        al_sym("s"),
                        int64_t{8},
                        int64_t{0},
                        al_sym("xv")
                      ),
                      sexp(al_sym("set!"), al_sym("used"), sexp(al_sym("+"), al_sym("used"), int64_t{1})),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym(">="), al_sym("used"), al_sym("lim")),
                        sexp(
                          al_sym("progn"),
                          sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("used")),
                          sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                        )
                      ),
                      sexp(al_sym("break"))
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("s"),
                    sexp(al_sym("and"), sexp(al_sym("+"), al_sym("s"), int64_t{1}), al_sym("mask"))
                  )
                )
              )
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("used")),
      sexp(al_sym("ret"), al_sym("i"))
    )
  ), sexp(al_sym("routine"), "rt_b_i64_vec_hash_sum", sexp(
    sexp(al_sym("keys"), al_sym("val")),
    sexp(al_sym("vals"), al_sym("val")),
    sexp(al_sym("lo_v"), al_sym("val")),
    sexp(al_sym("hi_v"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let"), sexp(
    sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("keys"))),
    sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("vals"))),
    sexp(al_sym("wlo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("lo_v"))),
    sexp(al_sym("whi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hi_v")))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wk")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{136}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_i64v_val", al_sym("wk"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{-5}),
          int64_t{248}
        ),
        int64_t{56}
      )
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_f64v_val", al_sym("wv"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wlo"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("whi"), int64_t{7}), int64_t{0})
    ),
    sexp(al_sym("tailcall"), "rt_w1d_err_not_num_val")
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("nk"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wk")), int64_t{3})
    ),
    sexp(
      al_sym("nv"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("wv")), int64_t{3})
    ),
    sexp(al_sym("lo"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wlo"), int64_t{3})),
    sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("whi"), int64_t{3}))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("lo"), int64_t{0}),
      sexp(al_sym("<"), al_sym("hi"), al_sym("lo")),
      sexp(al_sym(">"), al_sym("hi"), al_sym("nk")),
      sexp(al_sym(">"), al_sym("hi"), al_sym("nv"))
    ),
    sexp(al_sym("tailcall"), "rt_prim_oob_val")
  ), sexp(al_sym("let"), sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("-"), al_sym("hi"), al_sym("lo")))), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(
      al_sym("call-void"),
      "rt_w1d_sb_charge",
      sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("n"), int64_t{4}))
    )
  ), sexp(al_sym("let"), sexp(
    sexp(al_sym("cap"), al_sym("i64"), int64_t{1024}),
    sexp(
      al_sym("cmax"),
      al_sym("i64"),
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("n"), int64_t{262144}),
        int64_t{524288},
        int64_t{8192}
      )
    )
  ), sexp(
    al_sym("while"),
    sexp(
      al_sym("and"),
      sexp(al_sym("<"), al_sym("cap"), al_sym("cmax")),
      sexp(al_sym("<"), al_sym("cap"), al_sym("n"))
    ),
    sexp(al_sym("set!"), al_sym("cap"), sexp(al_sym("shl"), al_sym("cap"), int64_t{1}))
  ), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("hk"),
      al_sym("val"),
      sexp(
        al_sym("call"),
        "rt_b_i64_vec_make",
        sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("cap"), int64_t{3})),
        sexp(al_sym("fix-word"), int64_t{0})
      )
    ),
    sexp(
      al_sym("htot"),
      al_sym("i64"),
      sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("cap"), int64_t{3}))
    ),
    sexp(al_sym("hsp0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("htot")))
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), al_sym("hsp0")),
    int64_t{0},
    sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("htot"), int64_t{8}), int64_t{56})
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), al_sym("hsp0")),
    int64_t{8},
    al_sym("cap")
  ), sexp(
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("hs"),
        al_sym("val"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("hsp0"), int64_t{5}))
      ),
      sexp(
        al_sym("ctx_i"),
        al_sym("i64"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{48}))
      ),
      sexp(al_sym("salt"), al_sym("i64"), al_sym("ctx_i")),
      sexp(al_sym("used"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("i"), al_sym("i64"), al_sym("lo"))
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
      int64_t{0},
      al_sym("hi")
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
      int64_t{16},
      al_sym("salt")
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
      int64_t{24},
      int64_t{0}
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
      int64_t{32},
      int64_t{0}
    ),
    sexp(
      al_sym("store"),
      al_sym("f64"),
      sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
      int64_t{40},
      sexp(al_sym("bits->f64"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
        int64_t{8},
        sexp(al_sym("-"), al_sym("cap"), int64_t{1})
      ),
      sexp(
        al_sym("set!"),
        al_sym("i"),
        sexp(
          al_sym("call"),
          "rt_w1d_hash_sum_run",
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("keys")), int64_t{11})
          ),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("vals")), int64_t{11})
          ),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hk")), int64_t{11})
          ),
          sexp(
            al_sym("i64->ptr"),
            sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hs")), int64_t{11})
          ),
          al_sym("i"),
          sexp(al_sym("i64->ptr"), al_sym("ctx_i"))
        )
      ),
      sexp(
        al_sym("set!"),
        al_sym("used"),
        sexp(
          al_sym("load"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
          int64_t{24}
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("<"), al_sym("i"), al_sym("hi")),
          sexp(al_sym("<"), al_sym("cap"), int64_t{33554432}),
          sexp(al_sym(">="), sexp(al_sym("shl"), al_sym("used"), int64_t{1}), al_sym("cap"))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("ncap"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("<"), al_sym("cap"), int64_t{16777216}),
                  sexp(
                    al_sym(">"),
                    sexp(al_sym("udiv"), sexp(al_sym("*"), al_sym("used"), al_sym("n")), sexp(al_sym("-"), al_sym("i"), al_sym("lo"))),
                    al_sym("cap")
                  )
                ),
                sexp(al_sym("shl"), al_sym("cap"), int64_t{2}),
                sexp(al_sym("shl"), al_sym("cap"), int64_t{1})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sb_charge",
              sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("ncap"), int64_t{3}))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("nmask"), al_sym("i64"), sexp(al_sym("-"), al_sym("ncap"), int64_t{1})),
              sexp(
                al_sym("nhk"),
                al_sym("val"),
                sexp(
                  al_sym("call"),
                  "rt_b_i64_vec_make",
                  sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("ncap"), int64_t{3})),
                  sexp(al_sym("fix-word"), int64_t{0})
                )
              ),
              sexp(
                al_sym("ntot"),
                al_sym("i64"),
                sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("ncap"), int64_t{3}))
              ),
              sexp(al_sym("np0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("ntot")))
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("np0")),
              int64_t{0},
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("ntot"), int64_t{8}), int64_t{56})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("np0")),
              int64_t{8},
              al_sym("ncap")
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("nhs"),
                  al_sym("val"),
                  sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("np0"), int64_t{5}))
                ),
                sexp(
                  al_sym("nhkp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("nhk")), int64_t{11})
                  )
                ),
                sexp(
                  al_sym("nhsp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("nhs")), int64_t{11})
                  )
                ),
                sexp(
                  al_sym("ohkp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hk")), int64_t{11})
                  )
                ),
                sexp(
                  al_sym("ohsp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hs")), int64_t{11})
                  )
                ),
                sexp(al_sym("p"), al_sym("i64"), int64_t{0})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("p"), al_sym("cap")),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("ek"), al_sym("i64"), sexp(al_sym("loadx"), al_sym("i64"), al_sym("ohkp"), al_sym("p"), int64_t{8}, int64_t{0}))),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("ek"), int64_t{0}),
                    sexp(al_sym("let*"), sexp(sexp(al_sym("ev"), al_sym("f64"), sexp(al_sym("loadx"), al_sym("f64"), al_sym("ohsp"), al_sym("p"), int64_t{8}, int64_t{0})), sexp(al_sym("ex0"), al_sym("i64"), sexp(al_sym("xor"), al_sym("ek"), al_sym("salt"))), sexp(al_sym("eh"), al_sym("i64"), sexp(al_sym("*"), sexp(al_sym("xor"), al_sym("ex0"), sexp(al_sym("shr"), al_sym("ex0"), int64_t{32})), int64_t{-7046029254386353131LL})), sexp(al_sym("es"), al_sym("i64"), sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("eh"), int64_t{32}), al_sym("nmask")))), sexp(al_sym("while"), sexp(al_sym("!="), sexp(al_sym("loadx"), al_sym("i64"), al_sym("nhkp"), al_sym("es"), int64_t{8}, int64_t{0}), int64_t{0}), sexp(al_sym("set!"), al_sym("es"), sexp(al_sym("and"), sexp(al_sym("+"), al_sym("es"), int64_t{1}), al_sym("nmask")))), sexp(al_sym("storex"), al_sym("i64"), al_sym("nhkp"), al_sym("es"), int64_t{8}, int64_t{0}, al_sym("ek")), sexp(al_sym("storex"), al_sym("f64"), al_sym("nhsp"), al_sym("es"), int64_t{8}, int64_t{0}, al_sym("ev")))
                  )
                ),
                sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{1}))
              ),
              sexp(al_sym("set!"), al_sym("hk"), al_sym("nhk")),
              sexp(al_sym("set!"), al_sym("hs"), al_sym("nhs")),
              sexp(al_sym("set!"), al_sym("cap"), al_sym("ncap"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("hz"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
            int64_t{32}
          )
        ),
        sexp(al_sym("total"), al_sym("i64"), sexp(al_sym("+"), al_sym("used"), al_sym("hz"))),
        sexp(
          al_sym("otot"),
          al_sym("i64"),
          sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("total"), int64_t{3}))
        ),
        sexp(al_sym("okp0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("otot")))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("okp0")),
        int64_t{0},
        sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("otot"), int64_t{8}), int64_t{136})
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("okp0")),
        int64_t{8},
        al_sym("total")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("ok"),
            al_sym("val"),
            sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("okp0"), int64_t{5}))
          ),
          sexp(al_sym("osp0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", al_sym("otot")))
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("osp0")),
          int64_t{0},
          sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("otot"), int64_t{8}), int64_t{56})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("osp0")),
          int64_t{8},
          al_sym("total")
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("os"),
              al_sym("val"),
              sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("osp0"), int64_t{5}))
            ),
            sexp(
              al_sym("okp"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("ok")), int64_t{11})
              )
            ),
            sexp(
              al_sym("osp"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("os")), int64_t{11})
              )
            ),
            sexp(
              al_sym("fhkp"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hk")), int64_t{11})
              )
            ),
            sexp(
              al_sym("fhsp"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("val->i64"), al_sym("hs")), int64_t{11})
              )
            ),
            sexp(al_sym("p"), al_sym("i64"), int64_t{0}),
            sexp(al_sym("dst"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("hz"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("storex"),
                al_sym("i64"),
                al_sym("okp"),
                int64_t{0},
                int64_t{8},
                int64_t{0},
                int64_t{0}
              ),
              sexp(
                al_sym("storex"),
                al_sym("f64"),
                al_sym("osp"),
                int64_t{0},
                int64_t{8},
                int64_t{0},
                sexp(
                  al_sym("load"),
                  al_sym("f64"),
                  sexp(al_sym("i64->ptr"), al_sym("ctx_i")),
                  int64_t{40}
                )
              ),
              sexp(al_sym("set!"), al_sym("dst"), int64_t{1})
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("p"), al_sym("cap")),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("ek"),
                  al_sym("i64"),
                  sexp(
                    al_sym("loadx"),
                    al_sym("i64"),
                    al_sym("fhkp"),
                    al_sym("p"),
                    int64_t{8},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("ek"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    al_sym("okp"),
                    al_sym("dst"),
                    int64_t{8},
                    int64_t{0},
                    al_sym("ek")
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("f64"),
                    al_sym("osp"),
                    al_sym("dst"),
                    int64_t{8},
                    int64_t{0},
                    sexp(al_sym("loadx"), al_sym("f64"), al_sym("fhsp"), al_sym("p"), int64_t{8}, int64_t{0})
                  ),
                  sexp(al_sym("set!"), al_sym("dst"), sexp(al_sym("+"), al_sym("dst"), int64_t{1}))
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("p"), sexp(al_sym("+"), al_sym("p"), int64_t{1}))
          ),
          sexp(al_sym("ret"), sexp(al_sym("call"), "rt_b_cons", al_sym("ok"), al_sym("os")))
        )
      )
    )
  ))))))));
}

/// Pure-OSS SIMD batch runtime builtins: `i32-vec-simd-batch`, `i32-vec-cms3-add`, `i32-vec-cms3-sum` + `rt_simd_batch_hw`.
/// Named SIMD batch / CMS3 specs `(name params rets attrs src)` parsed on demand in lazy mode.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_simd_batch_specs() {
  return sexp(
    sexp(
      "rt_simd_batch_hw",
      sexp(
        sexp(al_sym("o"), al_sym("i64")),
        sexp(al_sym("a"), al_sym("i64")),
        sexp(al_sym("b"), al_sym("i64")),
        sexp(al_sym("c"), al_sym("i64")),
        sexp(al_sym("d"), al_sym("i64")),
        sexp(al_sym("e"), al_sym("i64"))
      ),
      sexp(al_sym("i64")),
      sexp(
        al_sym("attrs"),
        al_sym("noguard"),
        al_sym("noinline"),
        al_sym("x64-hw-leaf"),
        al_sym("a64-media-hw")
      ),
      "(routine \"rt_simd_batch_hw\"((o i64)(a i64)(b i64)(c i64)(d i64)(e i64))->(i64)(attrs noguard noinline x64-hw-leaf a64-media-hw)(ret 0))"
    ),
    sexp(
      "rt_w1d_sb_pdate_ok",
      sexp(sexp(al_sym("p"), al_sym("i64"))),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_sb_pdate_ok\"((p i64))->(i64)(attrs noguard)(let*((y i64(sar p 9))(m i64(and(sar p 5)15))(d i64(and p 31)))(if(or(u>(+ y 3199)203199)(u>(- m 1)11)(u>(- d 1)30))(ret 0))(if(<= d 28)(ret 1))(let((k i64 30))(if(== m 2)(let*((s i64(+ y 3200))(c i64(shr(*(shr s 2)83887)21)))(set! k(+ 28(if(and(==(and s 3)0)(or(!=(* c 100)s)(==(and c 3)0)))1 0))))(set! k(+ 30(and(+ m(shr m 3))1))))(ret(if(<= d k)1 0)))))"
    ),
    sexp(
      "rt_w1d_sb_vec_sw",
      sexp(
        sexp(al_sym("o"), al_sym("i64")),
        sexp(al_sym("dp"), al_sym("i64")),
        sexp(al_sym("ap"), al_sym("i64")),
        sexp(al_sym("bp"), al_sym("i64")),
        sexp(al_sym("st"), al_sym("i64")),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_sb_vec_sw\"((o i64)(dp i64)(ap i64)(bp i64)(st i64)(n i64))->()(attrs noguard)(let((i i64 st))(while(< i n)(let((f i64(shl i 2))(va i64(sext i64(load i32(i64->ptr(+ ap(shl i 2)))0)))(r i64 0))(if(== o 0)(let*((n1 i64(+(shl(+ va 1888244)2)3))(c i64(shr(* n1 30103606)42))(n2 i64(or(- n1(* c 146097))3))(yc i64(shr(* n2 2939745)32))(n3 i64(+(*(shr(- n2(* yc 1461))2)2141)197913))(mm i64(shr n3 16))(d i64(+(shr(*(and n3 65535)31345)26)1))(j i64(shr(+ mm 3)4)))(set! r(or(shl(-(+(+(* c 100)yc)j)3200)9)(or(shl(- mm(* j 12))5)d))))(if(== o 1)(let*((y i64(sar va 9))(m i64(and(sar va 5)15))(d i64(and va 31))(j i64(if(<= m 2)1 0))(ym i64(+(- y j)3200))(q4 i64(shr ym 2))(c i64(shr(* q4 83887)21))(mp i64(+(- m 3)(* j 12))))(set! r(-(+(+(+(* ym 365)(+(- q4 c)(shr c 2)))(shr(*(+(* mp 153)2)13108)16))d)1888245)))(if(== o 2)(let((s i64(+ va(+(sext i64(load i32(i64->ptr(+ bp f))0))2147483648))))(set! r(if(> s 2147483647)2147483647 s)))(if(== o 3)(let((vb i64(sext i64(load i32(i64->ptr(+ bp f))0))))(set! r(if(< vb va)vb va)))(set! r(if(== o 4)(sar va 9)(if(== o 5)(and(sar va 5)15)(and va 31))))))))(store i32(i64->ptr(+ dp f))0(trunc i32 r))(set! i(+ i 1))))(ret)))"
    ),
    sexp(
      "rt_w1d_i32_simd_batch",
      sexp(
        sexp(al_sym("ov"), al_sym("val")),
        sexp(al_sym("dv"), al_sym("val")),
        sexp(al_sym("av"), al_sym("val")),
        sexp(al_sym("bv"), al_sym("val")),
        sexp(al_sym("nv"), al_sym("val")),
        sexp(al_sym("af"), al_sym("i64"))
      ),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_i32_simd_batch\"((ov val)(dv val)(av val)(bv val)(nv val)(af i64))->(val)(attrs noguard)(let*((ow i64(val->i64 ov))(dw i64(val->i64 dv))(aw i64(val->i64 av))(bw i64(val->i64 bv))(cw i64(val->i64 nv))(sb i64(tc-load sandbox)))(if(or(!=(and ow 7)0)(!=(and cw 7)0))(tailcall \"rt_prim_oob_val\"))(if(or(!=(and dw 7)5)(!=(and(load i64(i64->ptr dw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" dw))(if(or(!=(and aw 7)5)(!=(and(load i64(i64->ptr aw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" aw))(if(or(!=(and bw 7)5)(!=(and(load i64(i64->ptr bw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" bw))(let*((op i64(sar ow 3))(n i64(sar cw 3))(dl i64(load i64(i64->ptr dw)3))(al i64(load i64(i64->ptr aw)3))(bl i64(load i64(i64->ptr bw)3)))(if(or(u> op 6)(u> n dl)(u> n al)(and(or(== op 2)(== op 3))(u> n bl)))(tailcall \"rt_prim_oob_val\"))(if(== n 0)(ret dv))(if(== sb 2)(call-void \"rt_w1d_sb_charge\"(+ 1(shr n 4))))(let((hm i64 0)(nv2 i64 0))(impl(wasm32(progn))(windows(progn))(aarch64(if(!=(and(call \"rt_w1f_media_hw_flags\")4)0)(progn(set! hm 1)(set! nv2(and n -4)))))(portable(let((fl i64(call \"rt_w1f_media_hw_flags\")))(if(!=(and fl 32)0)(progn(set! hm 3)(set! nv2(and n -16)))(if(!=(and fl 4)0)(progn(set! hm 2)(set! nv2(and n -8))))))))(if(or(== op 0)(== op 1))(let((j i64 nv2)(ap0 i64(+ aw 11)))(while(< j n)(let((v0 i64(sext i64(load i32(i64->ptr(+ ap0(shl j 2)))0))))(if(== op 0)(if(u>(+ v0 1887938)74217275)(tailcall \"rt_w1d_err_i32_rng_val\"))(if(==(call \"rt_w1d_sb_pdate_ok\" v0)0)(tailcall \"rt_w1d_err_i32_rng_val\"))))(set! j(+ j 1)))))(let*((out val(if(and(!= af 0)(!= sb 2)(==(call \"rt_w1d_vec_writable\"(- dw 5))1))dv(call \"rt_w1f_clone_i32v\" dv dl sb)))(dp i64(+(val->i64 out)11))(ap i64(+(val->i64 av)11))(bp i64(+(val->i64 bv)11))(dn i64 0))(if(and(!= hm 0)(> nv2 0))(let((hd i64(call \"rt_simd_batch_hw\"(or op(shl hm 8))dp ap bp nv2 0)))(if(< hd 0)(tailcall \"rt_w1d_err_i32_rng_val\"))(set! dn hd)))(if(< dn n)(call-void \"rt_w1d_sb_vec_sw\" op dp ap bp dn n))(ret out))))))"
    ),
    sexp(
      "rt_b_i32_vec_simd_batch",
      sexp(
        sexp(al_sym("o"), al_sym("val")),
        sexp(al_sym("d"), al_sym("val")),
        sexp(al_sym("a"), al_sym("val")),
        sexp(al_sym("b"), al_sym("val")),
        sexp(al_sym("c"), al_sym("val"))
      ),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_b_i32_vec_simd_batch\"((o val)(d val)(a val)(b val)(c val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_simd_batch\" o d a b c 0))"
    ),
    sexp(
      "rt_fbip_i32_vec_simd_batch",
      sexp(
        sexp(al_sym("o"), al_sym("val")),
        sexp(al_sym("d"), al_sym("val")),
        sexp(al_sym("a"), al_sym("val")),
        sexp(al_sym("b"), al_sym("val")),
        sexp(al_sym("c"), al_sym("val"))
      ),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_fbip_i32_vec_simd_batch\"((o val)(d val)(a val)(b val)(c val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_simd_batch\" o d a b c 1))"
    ),
    sexp(
      "rt_w1d_sb_cms3_sw",
      sexp(
        sexp(al_sym("cp"), al_sym("i64")),
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("w"), al_sym("i64")),
        sexp(al_sym("sd"), al_sym("i64")),
        sexp(al_sym("wt"), al_sym("i64")),
        sexp(al_sym("st"), al_sym("i64")),
        sexp(al_sym("kn"), al_sym("i64")),
        sexp(al_sym("ap"), al_sym("i64"))
      ),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_sb_cms3_sw\"((cp i64)(kp i64)(w i64)(sd i64)(wt i64)(st i64)(kn i64)(ap i64))->(i64)(attrs noguard)(let((i i64 st)(ac i64 0)(m1 i64(+(shl 4283543511 32)3981806797))(m2 i64(+(shl 3301882366 32)444984403)))(while(< i kn)(let((h i64(xor(load i64(i64->ptr(+ kp(shl i 3)))0)sd)))(set! h(*(xor h(shr h 33))m1))(set! h(*(xor h(shr h 33))m2))(set! h(xor h(shr h 33)))(let((x i64(and h 4294967295))(s2 i64(or(shr h 32)1))(r i64 0)(bt i64 2147483647))(while(< r 3)(let*((a i64(and(*(xor x(shr x 16))2246822507)4294967295))(b i64(and(*(xor a(shr a 13))3266489909)4294967295))(ce ptr(i64->ptr(+ cp(shl(+(* r w)(shr(* w(xor b(shr b 16)))32))2))))(cu i64(sext i64(load i32 ce 0))))(if(!= ap 0)(let((nv i64(+ cu wt)))(store i32 ce 0(trunc i32(if(> nv 2147483647)2147483647 nv))))(if(< cu bt)(set! bt cu)))(set! x(and(+ x s2)4294967295))(set! r(+ r 1))))(if(== ap 0)(set! ac(+ ac(+ bt 2147483648))))))(set! i(+ i 1)))(ret ac)))"
    ),
    sexp(
      "rt_w1d_i32_cms3_add",
      sexp(
        sexp(al_sym("cv"), al_sym("val")),
        sexp(al_sym("kv"), al_sym("val")),
        sexp(al_sym("wv"), al_sym("val")),
        sexp(al_sym("sv"), al_sym("val")),
        sexp(al_sym("tv"), al_sym("val")),
        sexp(al_sym("md"), al_sym("i64"))
      ),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_i32_cms3_add\"((cv val)(kv val)(wv val)(sv val)(tv val)(md i64))->(val)(attrs noguard)(let*((cw i64(val->i64 cv))(kw i64(val->i64 kv))(ww i64(val->i64 wv))(sw i64(val->i64 sv))(tw i64(val->i64 tv))(sb i64(tc-load sandbox)))(if(or(!=(and cw 7)5)(!=(and(load i64(i64->ptr cw)-5)248)184))(tailcall \"rt_w1d_err_not_i32v_val\" cw))(if(or(!=(and kw 7)5)(!=(and(load i64(i64->ptr kw)-5)248)136))(tailcall \"rt_w1d_err_not_i64v_val\" kw))(if(or(!=(and ww 7)0)(!=(and sw 7)0)(!=(and tw 7)0))(tailcall \"rt_prim_oob_val\"))(let*((w i64(sar ww 3))(sd i64(sar sw 3))(wt i64(sar tw 3))(ap i64(if(< md 2)1 0))(cl i64(load i64(i64->ptr cw)3))(kn i64(load i64(i64->ptr kw)3)))(if(or(< w 1)(> w 1048576)(!= cl(* w 3))(and(!= ap 0)(u> wt 4294967295)))(tailcall \"rt_prim_oob_val\"))(if(or(== kn 0)(and(!= ap 0)(== wt 0)))(ret(if(!= ap 0)cv(fix-word 0))))(if(== sb 2)(call-void \"rt_w1d_sb_charge\"(+ 1(shr kn 3))))(let*((out val(if(or(== ap 0)(and(== md 1)(!= sb 2)(==(call \"rt_w1d_vec_writable\"(- cw 5))1)))cv(call \"rt_w1f_clone_i32v\" cv cl sb)))(cp i64(+(val->i64 out)11))(kp i64(+(val->i64 kv)11))(dn i64 0)(ac i64 0)(sp ptr(alloca 16)))(store i64 sp 0 sd)(store i64 sp 8 wt)(let((p4 i64(if(!= ap 0)(ptr->i64 sp)sd))(op i64(if(!= ap 0)7 8)))(impl(wasm32(progn))(windows(progn))(aarch64(if(and(!=(and(call \"rt_w1f_media_hw_flags\")4)0)(>= kn 4))(progn(set! dn(and kn -4))(set! ac(call \"rt_simd_batch_hw\"(or op 256)cp kp w dn p4)))))(portable(let((fl i64(call \"rt_w1f_media_hw_flags\")))(if(and(!=(and fl 4)0)(>= kn 8))(progn(set! dn(and kn -8))(set! ac(call \"rt_simd_batch_hw\"(or op(if(!=(and fl 64)0)1024 512))cp kp w dn p4))))))))(if(< dn kn)(set! ac(+ ac(call \"rt_w1d_sb_cms3_sw\" cp kp w sd wt dn kn ap))))(ret(if(!= ap 0)out(fix-word(shl ac 3))))))))"
    ),
    sexp(
      "rt_b_i32_vec_cms3_add",
      sexp(
        sexp(al_sym("c"), al_sym("val")),
        sexp(al_sym("k"), al_sym("val")),
        sexp(al_sym("w"), al_sym("val")),
        sexp(al_sym("s"), al_sym("val")),
        sexp(true, al_sym("val"))
      ),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_b_i32_vec_cms3_add\"((c val)(k val)(w val)(s val)(t val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s t 0))"
    ),
    sexp(
      "rt_fbip_i32_vec_cms3_add",
      sexp(
        sexp(al_sym("c"), al_sym("val")),
        sexp(al_sym("k"), al_sym("val")),
        sexp(al_sym("w"), al_sym("val")),
        sexp(al_sym("s"), al_sym("val")),
        sexp(true, al_sym("val"))
      ),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_fbip_i32_vec_cms3_add\"((c val)(k val)(w val)(s val)(t val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s t 1))"
    ),
    sexp(
      "rt_b_i32_vec_cms3_sum",
      sexp(
        sexp(al_sym("c"), al_sym("val")),
        sexp(al_sym("k"), al_sym("val")),
        sexp(al_sym("w"), al_sym("val")),
        sexp(al_sym("s"), al_sym("val"))
      ),
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_b_i32_vec_cms3_sum\"((c val)(k val)(w val)(s val))->(val)(attrs noguard)(tailcall \"rt_w1d_i32_cms3_add\" c k w s(fix-word 0)2))"
    )
  );
}

/// Eagerly parse all SIMD batch / CMS3 specs into AIR routine forms.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_simd_batch_loop(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_air_rt_w1d_simd_batch_loop(
      al_tail(xs),
      al_cons(al_head(xa_std_parse_lisp(al_nth(int64_t{4}, al_head(xs)))), acc)
    );
  }
}

/// Wrap SIMD batch / CMS3 specs as lazy `'parse-one` routine shells preserving exact ABI headers.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_simd_batch_lazy_loop(auto xs, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto s = al_head(xs);
    return xa_air_rt_w1d_simd_batch_lazy_loop(
      al_tail(xs),
      al_cons(al_list(
        al_sym("routine"),
        al_nth(int64_t{0}, s),
        al_nth(int64_t{1}, s),
        al_sym("->"),
        al_nth(int64_t{2}, s),
        al_nth(int64_t{3}, s),
        al_list(al_sym("xa-lazy-rt"), al_sym("parse-one"), al_nth(int64_t{4}, s))
      ), acc)
    );
  }
}

/// Exact ABI header map `{tmpl-sym -> (params rets attrs)}` for packed typed vector lazy shells.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_hdr_map() {
  return xa_air_rt_w1n_index_tmpls(
    sexp(
      sexp(
        al_sym("vecp"),
        sexp(sexp(al_sym("x"), al_sym("val"))),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("len"),
        sexp(sexp(al_sym("v"), al_sym("val"))),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("from-list"),
        sexp(sexp(al_sym("lst"), al_sym("val"))),
        sexp(al_sym("val")),
        nullptr
      ),
      sexp(
        al_sym("from-list-z"),
        sexp(sexp(al_sym("lst"), al_sym("val"))),
        sexp(al_sym("val")),
        nullptr
      ),
      sexp(
        al_sym("ref"),
        sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("idx"), al_sym("val"))),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("set-slow"),
        sexp(
          al_sym("app-p3"),
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("i"), al_sym("i64"))
        ),
        sexp(al_sym("val")),
        nullptr
      ),
      sexp(
        al_sym("set"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("set-int"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("fbip-slow"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("i"), al_sym("i64")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        sexp(al_sym("val")),
        nullptr
      ),
      sexp(
        al_sym("fbip"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("fbip-int"),
        sexp(
          sexp(al_sym("v"), al_sym("val")),
          sexp(al_sym("idx"), al_sym("val")),
          sexp(al_sym("val_v"), al_sym("val"))
        ),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("ew-lanes"),
        sexp(
          sexp(al_sym("dp"), al_sym("i64")),
          sexp(al_sym("pa"), al_sym("i64")),
          sexp(al_sym("pb"), al_sym("i64")),
          sexp(al_sym("n"), al_sym("i64")),
          sexp(al_sym("res"), al_sym("val"))
        ),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("add32-slow"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        sexp(al_sym("val")),
        nullptr
      ),
      sexp(
        al_sym("ew-fast-32"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("ew-fast-64"),
        sexp(sexp(al_sym("a"), al_sym("val")), sexp(al_sym("b"), al_sym("val"))),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      ),
      sexp(
        al_sym("make32-slow"),
        sexp(sexp(al_sym("n"), al_sym("i64")), sexp(al_sym("init"), al_sym("val"))),
        sexp(al_sym("val")),
        nullptr
      ),
      sexp(
        al_sym("sum-sb"),
        sexp(sexp(al_sym("v"), al_sym("val"))),
        sexp(al_sym("val")),
        nullptr
      ),
      sexp(
        al_sym("vec-sum-fast"),
        sexp(sexp(al_sym("v"), al_sym("val"))),
        sexp(al_sym("val")),
        sexp(al_sym("attrs"), al_sym("noguard"))
      )
    ),
    AlMap{}
  );
}

/// Public indexed template map for lazy packed typed vector routine expansion (expected O(1) lookup).
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_tmpls() {
  return xa_air_rt_w1n_index_tmpls(
    xa_append_fast(xa_air_rt_w1d_pvec_tmpls_a(), xa_air_rt_w1d_pvec_tmpls_b()),
    AlMap{}
  );
}

/// Public helper expanding a single packed typed vector template item on demand (expected O(1) map lookup).
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_expand_one(auto it, auto tmpls_m) {
  if (al_eq(al_nth(int64_t{3}, it), al_sym("->"))) {
    return it;
  } else {
    const auto e = al_get(tmpls_m, al_nth(int64_t{2}, it));
    if (al_is_null(e)) {
      throw std::runtime_error(al_str("xa-air-rt-w1d-pvec-find: unknown template"));
    }
    return al_head(xa_air_rt_sub_rows(
      al_nth(int64_t{2}, e),
      al_nth(int64_t{1}, e),
      al_list(al_cons(al_nth(int64_t{1}, it), al_tail(al_tail(al_tail(it))))),
      nullptr
    ));
  }
}

/// Raw list of Group D packed vector parts 01..17.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_parts() {
  return al_list(
    xa_air_rt_w1d_pvec_p01(),
    xa_air_rt_w1d_pvec_p02(),
    xa_air_rt_w1d_pvec_p03(),
    xa_air_rt_w1d_pvec_p04(),
    xa_air_rt_w1d_pvec_p05(),
    xa_air_rt_w1d_pvec_p06(),
    xa_air_rt_w1d_pvec_p07(),
    xa_air_rt_w1d_pvec_p08(),
    xa_air_rt_w1d_pvec_p09(),
    xa_air_rt_w1d_pvec_p10(),
    xa_air_rt_w1d_pvec_p11(),
    xa_air_rt_w1d_pvec_p12(),
    xa_air_rt_w1d_pvec_p13(),
    xa_air_rt_w1d_pvec_p14(),
    xa_air_rt_w1d_pvec_p15(),
    xa_air_rt_w1d_pvec_p16(),
    xa_air_rt_w1d_pvec_p17()
  );
}

/// Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
/// FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels (eagerly expanded).
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_routines() {
  return al_cons(xa_air_rt_w1d_find_byte_raw_routine(), xa_append_fast(
    xa_air_rt_w1d_pvec_expand(
      xa_air_rt_w1d_pvec_parts(),
      nullptr,
      xa_append_fast(xa_air_rt_w1d_pvec_tmpls_a(), xa_air_rt_w1d_pvec_tmpls_b()),
      nullptr
    ),
    xa_air_rt_w1d_simd_batch_loop(xa_air_rt_w1d_simd_batch_specs(), nullptr)
  ));
}

/// Lazy Wave 1 Data packed typed vector routines deferring template expansion and parse-lisp until reachable.
[[nodiscard]] AlVal xa_air_rt_w1d_pvec_routines_lazy() {
  return al_cons(xa_air_rt_w1d_find_byte_raw_routine(), xa_append_fast(
    xa_air_rt_w1n_lazy_tmpl_parts(
      xa_air_rt_w1d_pvec_parts(),
      nullptr,
      al_sym("pvec"),
      xa_air_rt_w1d_pvec_hdr_map(),
      nullptr
    ),
    xa_air_rt_w1d_simd_batch_lazy_loop(xa_air_rt_w1d_simd_batch_specs(), nullptr)
  ));
}

