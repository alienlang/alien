// [Alien pure view (cpp) | 10 fns, 0 structs | 1 effectful]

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

inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }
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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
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

/// The 32-bit word at offset `i` of `s`.
[[nodiscard]] AlVal xa_dwa_word(auto s, auto i) {
  return (al_at(s, i) | (al_shl(al_at(s, al_fx_add(i, int64_t{1})), int64_t{8}) | (al_shl(al_at(s, al_fx_add(i, int64_t{2})), int64_t{16}) | al_shl(al_at(s, al_fx_add(i, int64_t{3})), int64_t{24}))));
}

/// Sign-extend the low `n` bits of `v`.
[[nodiscard]] AlVal xa_dwa_sext(auto v, auto n) {
  const auto m = al_shl(int64_t{1}, al_fx_sub(n, int64_t{1}));
  if ((v & m) == int64_t{0}) {
    return v;
  } else {
    return al_fx_sub(v, al_shl(m, int64_t{1}));
  }
}

/// Branch record of kind `k` whose `n`-bit word offset field starts at bit `lo` of `w`.
[[nodiscard]] AlVal xa_dwa_branch(auto w, auto k, auto lo, auto n) {
  return xa_dwc_pk(
    int64_t{4},
    k,
    al_fx_sub(al_fx_mul(int64_t{4}, xa_dwa_sext((al_shr(w, lo) & al_fx_sub(al_shl(int64_t{1}, n), int64_t{1})), n)), int64_t{4})
  );
}

/// Amount of an `add`/`sub` (immediate) word: imm12, shifted left 12 when bit 22 is set.
[[nodiscard]] AlVal xa_dwa_addsub_imm(auto w) {
  const auto imm = (al_shr(w, int64_t{10}) & int64_t{4095});
  if ((w & int64_t{4194304}) == int64_t{0}) {
    return imm;
  } else {
    return al_shl(imm, int64_t{12});
  }
}

/// Classify a branch, exception or system word, or nil when it is none of them.
[[nodiscard]] AlVal xa_dwa_cls_branch(auto w) {
  if ((w & int64_t{4227858432LL}) == int64_t{335544320}) {
    return xa_dwa_branch(w, int64_t{9}, int64_t{0}, int64_t{26});
  } else if ((w & int64_t{4227858432LL}) == int64_t{2483027968LL}) {
    return xa_dwa_branch(w, int64_t{18}, int64_t{0}, int64_t{26});
  } else if ((w & int64_t{4278190096LL}) == int64_t{1409286144}) {
    return xa_dwa_branch(w, int64_t{10}, int64_t{5}, int64_t{19});
  } else if ((w & int64_t{2113929216}) == int64_t{872415232}) {
    return xa_dwa_branch(w, int64_t{10}, int64_t{5}, int64_t{19});
  } else if ((w & int64_t{2113929216}) == int64_t{905969664}) {
    return xa_dwa_branch(w, int64_t{10}, int64_t{5}, int64_t{14});
  } else if ((w & int64_t{4294966303LL}) == int64_t{3592355840LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{11}, int64_t{0});
  } else if ((w & int64_t{4294966303LL}) == int64_t{3594452992LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{18}, xa_dwc_no_target());
  } else if ((w & int64_t{4294966303LL}) == int64_t{3596550144LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{8}, int64_t{0});
  } else if ((w & int64_t{4292870175LL}) == int64_t{3558866944LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{12}, int64_t{0});
  } else if (al_shr(w, int64_t{16}) == int64_t{0}) {
    return xa_dwc_pk(int64_t{4}, int64_t{12}, int64_t{0});
  } else {
    return nullptr;
  }
}

/// Classify an `add`/`sub` (immediate) or logical (immediate) word that may name sp: the tracked frame forms, any
/// other write to sp (kind 13) or to x29 (kind 14), or nil.
[[nodiscard]] AlVal xa_dwa_cls_imm(auto w) {
  const auto rd = (w & int64_t{31});
  if (w == int64_t{2432697341LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{5}, int64_t{0});
  } else if (w == int64_t{2432697279LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{6}, int64_t{0});
  } else if ((w & int64_t{4286579711LL}) == int64_t{3506439167LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{3}, xa_dwa_addsub_imm(w));
  } else if ((w & int64_t{4286579711LL}) == int64_t{2432697343LL}) {
    return xa_dwc_pk(int64_t{4}, int64_t{4}, xa_dwa_addsub_imm(w));
  } else if (((w & int64_t{520093696}) == int64_t{285212672}) &&
    ((w & int64_t{536870912}) == int64_t{0}) &&
    (rd == int64_t{31})) {
    return xa_dwc_pk(int64_t{4}, int64_t{13}, int64_t{0});
  } else if (((w & int64_t{528482304}) == int64_t{301989888}) &&
    (!((w & int64_t{1610612736}) == int64_t{1610612736})) &&
    (rd == int64_t{31})) {
    return xa_dwc_pk(int64_t{4}, int64_t{13}, int64_t{0});
  } else if (((w & int64_t{469762048}) == int64_t{268435456}) && (rd == int64_t{29})) {
    return xa_dwc_pk(int64_t{4}, int64_t{14}, int64_t{0});
  } else {
    return nullptr;
  }
}

/// Classify a load/store word: the frame-record pair forms, any load into x29 (kind 14), any write-back to sp
/// (kind 13), or nil (plain).
[[nodiscard]] AlVal xa_dwa_cls_ldst(auto w) {
  const auto rt = (w & int64_t{31});
  const auto rn = (al_shr(w, int64_t{5}) & int64_t{31});
  const auto rt2 = (al_shr(w, int64_t{10}) & int64_t{31});
  const auto pair = ((w & int64_t{973078528}) == int64_t{671088640});
  const auto load = (!((w & int64_t{4194304}) == int64_t{0}));
  if ((w & int64_t{4290805759LL}) == int64_t{2843769853LL}) {
    return xa_dwc_pk(
      int64_t{4},
      int64_t{19},
      al_fx_mul(int64_t{-8}, xa_dwa_sext((al_shr(w, int64_t{15}) & int64_t{127}), int64_t{7}))
    );
  } else if ((w & int64_t{4290805759LL}) == int64_t{2831186941LL}) {
    return xa_dwc_pk(
      int64_t{4},
      int64_t{20},
      al_fx_mul(int64_t{8}, xa_dwa_sext((al_shr(w, int64_t{15}) & int64_t{127}), int64_t{7}))
    );
  } else if (al_truthy(pair) && al_truthy(load) && ((rt == int64_t{29}) || (rt2 == int64_t{29}))) {
    return xa_dwc_pk(int64_t{4}, int64_t{14}, int64_t{0});
  } else if ((!al_truthy(pair)) &&
    al_truthy(load) &&
    (rt == int64_t{29}) &&
    ((w & int64_t{1006632960}) == int64_t{939524096})) {
    return xa_dwc_pk(int64_t{4}, int64_t{14}, int64_t{0});
  } else if ((rn == int64_t{31}) &&
    al_truthy(pair) &&
    (!((w & int64_t{25165824}) == int64_t{16777216})) &&
    (!((w & int64_t{25165824}) == int64_t{0}))) {
    return xa_dwc_pk(int64_t{4}, int64_t{13}, int64_t{0});
  } else if ((rn == int64_t{31}) &&
    (!al_truthy(pair)) &&
    ((w & int64_t{1006632960}) == int64_t{939524096}) &&
    ((w & int64_t{16777216}) == int64_t{0}) &&
    ((w & int64_t{2097152}) == int64_t{0}) &&
    ((w & int64_t{1024}) == int64_t{1024})) {
    return xa_dwc_pk(int64_t{4}, int64_t{13}, int64_t{0});
  } else {
    return nullptr;
  }
}

/// Decode the AArch64 instruction at offset `i` of `s` into a packed record (0 when it runs past `end`).
[[nodiscard]] AlVal xa_dwa_decode(auto s, auto i, auto end) {
  if (al_fx_add(i, int64_t{4}) > end) {
    return int64_t{0};
  } else {
    const auto w = xa_dwa_word(s, i);
    const auto op0 = (al_shr(w, int64_t{25}) & int64_t{15});
    if ((op0 & int64_t{14}) == int64_t{10}) {
      const auto b = xa_dwa_cls_branch(w);
      if (al_is_null(b)) {
        return xa_dwc_pk(int64_t{4}, int64_t{0}, int64_t{0});
      } else {
        return b;
      }
    } else if ((op0 & int64_t{14}) == int64_t{8}) {
      const auto b = xa_dwa_cls_imm(w);
      if (al_is_null(b)) {
        return xa_dwc_pk(int64_t{4}, int64_t{0}, int64_t{0});
      } else {
        return b;
      }
    } else if ((op0 & int64_t{5}) == int64_t{4}) {
      const auto b = xa_dwa_cls_ldst(w);
      if (al_is_null(b)) {
        return xa_dwc_pk(int64_t{4}, int64_t{0}, int64_t{0});
      } else {
        return b;
      }
    } else if (((op0 & int64_t{7}) == int64_t{5}) && ((w & int64_t{31}) == int64_t{29})) {
      return xa_dwc_pk(int64_t{4}, int64_t{14}, int64_t{0});
    } else {
      if (al_shr(w, int64_t{16}) == int64_t{0}) {
        return xa_dwc_pk(int64_t{4}, int64_t{12}, int64_t{0});
      } else {
        return xa_dwc_pk(int64_t{4}, int64_t{0}, int64_t{0});
      }
    }
  }
}

/// Final link of every AArch64 static ELF: an ordinary build gets `xa-be-a64-link-runtime-packed` unchanged; a module
/// flagged `:dbg` gets `#(xa-dwarf-capture parts funs)` instead, the linker parts having the x86-64 finisher's shape.
[[nodiscard]] AlVal xa_dwarf_a64_link(auto cmod, auto code_chunks, auto rt_data, auto udata, auto jit_note_p) {
  if (al_is_null(xa_cmod_xcmdbg(cmod))) {
    return xa_be_a64_link_runtime_packed(code_chunks, rt_data, udata, jit_note_p);
  } else {
    return std::vector<AlVal>{
      al_sym("xa-dwarf-capture"),
      xa_be_a64_link_runtime_parts(code_chunks, rt_data, udata, jit_note_p),
      xa_cmod_xcmfuns(cmod),
    };
  }
}

/// `-g` twin of `xa-compile-air-a64-to-elf-full-prof`: compiles exactly as it does with the module flagged `:dbg`, then
/// appends DWARF 4 debug info, AArch64 CFI and a symbol table to the unchanged image (`dbg` as for
/// `xa-compile-air-m4b-elf-dbg`). Returns the finished ELF as one byte string.
// effects: (!jit !io !fs-ro !try)
[[nodiscard]] AlVal xa_compile_air_a64_elf_dbg(auto forms, auto caps_str, auto shk, auto prof, auto pure, auto o2, auto contracts, auto trace_fn, auto dbg) {
  const auto cmod0 = xa_be_a64_cmod_with_lse(
    xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, true),
    xa_be_a64_cli_lse_p()
  );
  const auto cap = xa_be_a64_build_elf_from_cmod(xa_cmod_upd(cmod0, al_sym(":dbg"), true), prof);
  if (al_is_vec(cap) && al_eq(al_at_c<0>(cap), al_sym("xa-dwarf-capture"))) {
    return xa_dwarf_elf_from_capture(cap, dbg, true);
  } else {
    throw std::runtime_error(al_str("-g: internal error: the AArch64 pipeline dropped the debug-info request"));
  }
}

