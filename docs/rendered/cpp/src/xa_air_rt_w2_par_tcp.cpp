// [Alien pure view (cpp) | 28 fns, 0 structs | 0 effectful]

#include <any>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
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
template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}

/// Compact Wave 2 parallel transfer routines (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_1() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_zero_qwords",
      sexp(sexp(al_sym("$x7"), al_sym("base"), al_sym("nbytes"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("p"),
          al_sym("base"),
          al_sym("e"),
          sexp(al_sym("+"), al_sym("base"), al_sym("nbytes"))
        ),
        sexp(
          al_sym("impl"),
          sexp(
            al_sym("x86-64"),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("z"),
                  sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                  sexp(al_sym("vzero"), sexp(al_sym("vec"), al_sym("i64"), int64_t{2}))
                )
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("u<"), al_sym("p"), al_sym("e")),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{0},
                    al_sym("z")
                  ),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{16},
                    al_sym("z")
                  ),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{32},
                    al_sym("z")
                  ),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{48},
                    al_sym("z")
                  )
                ),
                sexp(al_sym("$x23"), al_sym("p"), int64_t{64})
              )
            )
          ),
          sexp(
            al_sym("aarch64"),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("z"),
                  sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                  sexp(al_sym("vzero"), sexp(al_sym("vec"), al_sym("i64"), int64_t{2}))
                )
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("u<"), al_sym("p"), al_sym("e")),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{0},
                    al_sym("z")
                  ),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{16},
                    al_sym("z")
                  ),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{32},
                    al_sym("z")
                  ),
                  sexp(
                    al_sym("vstore"),
                    sexp(al_sym("vec"), al_sym("i64"), int64_t{2}),
                    al_sym("pp"),
                    int64_t{48},
                    al_sym("z")
                  )
                ),
                sexp(al_sym("$x23"), al_sym("p"), int64_t{64})
              )
            )
          ),
          sexp(
            al_sym("portable"),
            sexp(
              al_sym("while"),
              sexp(al_sym("u<"), al_sym("p"), al_sym("e")),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p")))),
                sexp(
                  al_sym("$x3"),
                  al_sym("pp"),
                  int64_t{0},
                  int64_t{0},
                  int64_t{8},
                  int64_t{0},
                  int64_t{16},
                  int64_t{0},
                  int64_t{24},
                  int64_t{0},
                  int64_t{32},
                  int64_t{0},
                  int64_t{40},
                  int64_t{0},
                  int64_t{48},
                  int64_t{0},
                  int64_t{56},
                  int64_t{0}
                )
              ),
              sexp(al_sym("$x23"), al_sym("p"), int64_t{64})
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_fields",
      sexp(sexp(al_sym("obj"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("hdr"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{0}),
          al_sym("sub"),
          sexp(al_sym("and"), al_sym("hdr"), int64_t{248}),
          al_sym("totb"),
          sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}),
          al_sym("fs"),
          int64_t{0},
          al_sym("fe"),
          int64_t{0}
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("sub"), int64_t{8}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("$x10"), al_sym("fs"), int64_t{8}, al_sym("fe"), int64_t{24})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("sub"), int64_t{24}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{40}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{64}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{120}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{152}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{176}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{200})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("$x10"), al_sym("fs"), int64_t{8}, al_sym("fe"), int64_t{16})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("sub"), int64_t{32}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("$x10"), al_sym("fs"), int64_t{32}, al_sym("fe"), al_sym("totb"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("sub"), int64_t{104}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("$x10"),
                    al_sym("fs"),
                    int64_t{16},
                    al_sym("fe"),
                    sexp(
                      al_sym("+"),
                      int64_t{16},
                      sexp(
                        al_sym("shl"),
                        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{8}),
                        int64_t{3}
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("sub"), int64_t{168}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("$x10"), al_sym("fs"), int64_t{16}, al_sym("fe"), int64_t{24})
                  ),
                  sexp(
                    al_sym("$x11"),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{232}),
                    sexp(al_sym("$x10"), al_sym("fs"), int64_t{16}, al_sym("fe"), al_sym("totb"))
                  )
                )
              )
            )
          )
        ),
        sexp(
          al_sym("$x15"),
          sexp(al_sym("u>"), al_sym("fe"), al_sym("totb")),
          al_sym("fe"),
          al_sym("totb")
        ),
        sexp(al_sym("ret"), al_sym("fs"), al_sym("fe"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_blk_cls",
      sexp(sexp(al_sym("bytes"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("bytes"), int64_t{65536}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("bytes"), int64_t{262144}),
        sexp(al_sym("ret"), int64_t{1})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("bytes"), int64_t{1048576}),
        sexp(al_sym("ret"), int64_t{2})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("bytes"), int64_t{4194304}),
        sexp(al_sym("ret"), int64_t{3})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("bytes"), int64_t{16777216}),
        sexp(al_sym("ret"), int64_t{4})
      ),
      sexp(al_sym("ret"), int64_t{-1})
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_blk_get",
      sexp(sexp(al_sym("bytes"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("cls"), sexp(al_sym("call"), "rt_w2p_xf_blk_cls", al_sym("bytes"))),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("cls"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "rt_xf_blk_lock")),
            sexp(al_sym("lkp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("lk"))),
            sexp(al_sym("off"), al_sym("i64"), sexp(al_sym("shl"), al_sym("cls"), int64_t{3})),
            sexp(
              al_sym("hd_a"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_xf_blk_head"), al_sym("off"))
              )
            ),
            sexp(
              al_sym("cnt_a"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_xf_blk_cnt"), al_sym("off"))
              )
            )
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("xchg"), al_sym("i64"), al_sym("lkp"), int64_t{0}, int64_t{1}),
            sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk"))
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("b"), sexp(al_sym("load"), al_sym("i64"), al_sym("hd_a"), int64_t{0})),
            sexp(
              al_sym("$x11"),
              sexp(al_sym("!="), al_sym("b"), int64_t{0}),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("hd_a"),
                int64_t{0},
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("b")), int64_t{0})
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("cnt_a"),
                int64_t{0},
                sexp(
                  al_sym("-"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("cnt_a"), int64_t{0}),
                  int64_t{1}
                )
              )
            ),
            sexp(al_sym("store-rel"), al_sym("i64"), al_sym("lkp"), int64_t{0}, int64_t{0}),
            sexp(al_sym("ret"), al_sym("b"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_blk_cap4m",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("impl"),
        sexp(al_sym("static"), sexp(al_sym("ret"), int64_t{24})),
        sexp(al_sym("portable"), sexp(al_sym("ret"), int64_t{8}))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_blk_release",
      sexp(sexp(al_sym("$x7"), al_sym("m"), al_sym("bytes"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("cls"), sexp(al_sym("call"), "rt_w2p_xf_blk_cls", al_sym("bytes"))),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("cls"), int64_t{0}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("$x2"),
                al_sym("cap"),
                sexp(
                  al_sym("$x13"),
                  al_sym("cls"),
                  int64_t{32},
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("cls"), int64_t{3}),
                    sexp(al_sym("call"), "rt_w2p_xf_blk_cap4m"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("cls"), int64_t{4}),
                      int64_t{4},
                      int64_t{16}
                    )
                  )
                ),
                al_sym("lk"),
                sexp(al_sym("sym-addr"), "rt_xf_blk_lock")
              ),
              sexp(al_sym("lkp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("lk"))),
              sexp(al_sym("off"), al_sym("i64"), sexp(al_sym("shl"), al_sym("cls"), int64_t{3})),
              sexp(
                al_sym("hd_a"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_xf_blk_head"), al_sym("off"))
                )
              ),
              sexp(
                al_sym("cnt_a"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_xf_blk_cnt"), al_sym("off"))
                )
              )
            ),
            sexp(
              al_sym("$x12"),
              sexp(al_sym("xchg"), al_sym("i64"), al_sym("lkp"), int64_t{0}, int64_t{1}),
              sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk"))
            ),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("cnt"), sexp(al_sym("load"), al_sym("i64"), al_sym("cnt_a"), int64_t{0})),
              sexp(
                al_sym("$x11"),
                sexp(al_sym("<"), al_sym("cnt"), al_sym("cap")),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("m")),
                  int64_t{0},
                  sexp(al_sym("load"), al_sym("i64"), al_sym("hd_a"), int64_t{0})
                ),
                sexp(al_sym("store"), al_sym("i64"), al_sym("hd_a"), int64_t{0}, al_sym("m")),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  al_sym("cnt_a"),
                  int64_t{0},
                  sexp(al_sym("+"), al_sym("cnt"), int64_t{1})
                ),
                sexp(al_sym("store-rel"), al_sym("i64"), al_sym("lkp"), int64_t{0}, int64_t{0}),
                sexp(al_sym("ret"))
              )
            ),
            sexp(al_sym("store-rel"), al_sym("i64"), al_sym("lkp"), int64_t{0}, int64_t{0})
          )
        )
      ),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("apple"),
          sexp(al_sym("call-void"), "rt_pal_munmap_raw", al_sym("m"), al_sym("bytes"))
        ),
        sexp(
          al_sym("portable"),
          sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("m"), al_sym("bytes"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_reserve",
      sexp(sexp(al_sym("$x7"), al_sym("st"), al_sym("need"))),
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("used"),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{16}),
          al_sym("total"),
          sexp(al_sym("+"), al_sym("used"), al_sym("need")),
          al_sym("cap"),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{8})
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u<"), al_sym("total"), al_sym("used")),
            sexp(
              al_sym("u>"),
              sexp(al_sym("+"), al_sym("total"), sexp(al_sym("$x6"), al_sym("st"), int64_t{112})),
              int64_t{536870912}
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("st")),
            int64_t{48},
            int64_t{3}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<="), sexp(al_sym("+"), al_sym("total"), int64_t{48}), al_sym("cap")),
          sexp(al_sym("ret"), int64_t{1})
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("ncap0"),
            sexp(al_sym("and"), sexp(al_sym("+"), al_sym("total"), int64_t{4143}), int64_t{-4096}),
            al_sym("grown"),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("cap"), int64_t{16777216}),
              sexp(al_sym("shl"), al_sym("cap"), int64_t{2}),
              sexp(al_sym("shl"), al_sym("cap"), int64_t{1})
            ),
            al_sym("ncap1"),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>"), al_sym("grown"), int64_t{65536}),
              al_sym("grown"),
              int64_t{65536}
            ),
            al_sym("ncap2"),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>"), al_sym("ncap1"), int64_t{536875008}),
              int64_t{536875008},
              al_sym("ncap1")
            ),
            al_sym("ncap"),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>"), al_sym("ncap2"), al_sym("ncap0")),
              al_sym("ncap2"),
              al_sym("ncap0")
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<="), al_sym("ncap"), int64_t{16777216}),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<="), al_sym("ncap"), int64_t{65536}),
              sexp(al_sym("set!"), al_sym("ncap"), int64_t{65536}),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<="), al_sym("ncap"), int64_t{262144}),
                sexp(al_sym("set!"), al_sym("ncap"), int64_t{262144}),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u<="), al_sym("ncap"), int64_t{1048576}),
                  sexp(al_sym("set!"), al_sym("ncap"), int64_t{1048576}),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("u<="), al_sym("ncap"), int64_t{4194304}),
                    sexp(
                      al_sym("$x10"),
                      al_sym("ncap"),
                      int64_t{4194304},
                      al_sym("ncap"),
                      int64_t{16777216}
                    )
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("nb0"),
              sexp(al_sym("call"), "rt_w2p_xf_blk_get", al_sym("ncap")),
              al_sym("nb"),
              sexp(
                al_sym("$x12"),
                al_sym("nb0"),
                al_sym("nb0"),
                sexp(
                  al_sym("sys"),
                  al_sym("mmap"),
                  int64_t{0},
                  al_sym("ncap"),
                  int64_t{3},
                  int64_t{34},
                  int64_t{-1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("nb"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("nb"), int64_t{-4096})
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("st")),
                int64_t{48},
                int64_t{2}
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), al_sym("nb")),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0})
              ),
              sexp(al_sym("+"), al_sym("used"), int64_t{48})
            ),
            sexp(
              al_sym("$x12"),
              sexp(al_sym("$x6"), al_sym("st"), int64_t{56}),
              sexp(
                al_sym("call-void"),
                "rt_w2p_xf_blk_release",
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}),
                al_sym("cap")
              )
            ),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("st")),
              int64_t{0},
              al_sym("nb"),
              int64_t{8},
              al_sym("ncap"),
              int64_t{56},
              int64_t{1}
            ),
            sexp(al_sym("ret"), int64_t{1})
          )
        )
      )
    )
  );
}

/// Compact Wave 2 parallel transfer routines (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_2() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_htgrow",
      sexp(sexp(al_sym("st"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("stp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st"))),
          sexp(
            al_sym("$x2"),
            al_sym("ht"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{24}),
            al_sym("cap"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{32})
          ),
          sexp(
            al_sym("old_vals"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), al_sym("ht"), sexp(al_sym("shl"), al_sym("cap"), int64_t{3}))
            )
          ),
          sexp(al_sym("old_keys"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("ht"))),
          sexp(
            al_sym("$x2"),
            al_sym("ncap"),
            int64_t{0},
            al_sym("nt"),
            int64_t{0},
            al_sym("nt_mmap"),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), al_sym("cap"), int64_t{32}),
            sexp(
              al_sym("!="),
              sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{104}),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("$x10"),
              al_sym("ncap"),
              int64_t{512},
              al_sym("nt"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{104})
            ),
            sexp(al_sym("call-void"), "rt_w2p_zero_qwords", al_sym("nt"), int64_t{4096})
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("ncap0"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u>"), sexp(al_sym("shl"), al_sym("cap"), int64_t{2}), int64_t{4096}),
                sexp(al_sym("shl"), al_sym("cap"), int64_t{2}),
                int64_t{4096}
              ),
              al_sym("nbytes"),
              sexp(al_sym("shl"), al_sym("ncap0"), int64_t{4}),
              al_sym("kbytes"),
              sexp(al_sym("shl"), al_sym("ncap0"), int64_t{3}),
              al_sym("nt0"),
              sexp(al_sym("call"), "rt_w2p_xf_blk_get", al_sym("nbytes")),
              al_sym("nt1"),
              sexp(
                al_sym("$x12"),
                al_sym("nt0"),
                al_sym("nt0"),
                sexp(
                  al_sym("sys"),
                  al_sym("mmap"),
                  int64_t{0},
                  al_sym("nbytes"),
                  int64_t{3},
                  int64_t{34},
                  int64_t{-1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("nt1"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("nt1"), int64_t{-4096})
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("st")),
                int64_t{48},
                int64_t{2}
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("$x12"),
              al_sym("nt0"),
              sexp(al_sym("call-void"), "rt_w2p_zero_qwords", al_sym("nt1"), al_sym("kbytes")),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("poff"), int64_t{0}),
                sexp(
                  al_sym("while"),
                  sexp(al_sym("u<"), al_sym("poff"), al_sym("kbytes")),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("nt1"), al_sym("poff"))),
                    int64_t{0},
                    int64_t{0}
                  ),
                  sexp(al_sym("$x23"), al_sym("poff"), int64_t{4096})
                )
              )
            ),
            sexp(
              al_sym("$x10"),
              al_sym("ncap"),
              al_sym("ncap0"),
              al_sym("nt"),
              al_sym("nt1"),
              al_sym("nt_mmap"),
              int64_t{1}
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("mask"), al_sym("i64"), sexp(al_sym("-"), al_sym("ncap"), int64_t{1})),
            sexp(al_sym("new_keys"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("nt"))),
            sexp(
              al_sym("new_vals"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), al_sym("nt"), sexp(al_sym("shl"), al_sym("ncap"), int64_t{3}))
              )
            ),
            sexp(al_sym("i"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("cap")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("k"),
                sexp(
                  al_sym("loadx"),
                  al_sym("i64"),
                  al_sym("old_keys"),
                  al_sym("i"),
                  int64_t{8},
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x12"),
                al_sym("k"),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("j"),
                    sexp(
                      al_sym("$x21"),
                      sexp(
                        al_sym("*"),
                        sexp(al_sym("shr"), al_sym("k"), int64_t{3}),
                        int64_t{-7046029254386353131LL}
                      ),
                      int64_t{32},
                      al_sym("mask")
                    )
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(
                      al_sym("!="),
                      sexp(
                        al_sym("loadx"),
                        al_sym("i64"),
                        al_sym("new_keys"),
                        al_sym("j"),
                        int64_t{8},
                        int64_t{0}
                      ),
                      int64_t{0}
                    ),
                    sexp(
                      al_sym("set!"),
                      al_sym("j"),
                      sexp(al_sym("and"), sexp(al_sym("+"), al_sym("j"), int64_t{1}), al_sym("mask"))
                    )
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    al_sym("new_keys"),
                    al_sym("j"),
                    int64_t{8},
                    int64_t{0},
                    al_sym("k")
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    al_sym("new_vals"),
                    al_sym("j"),
                    int64_t{8},
                    int64_t{0},
                    sexp(
                      al_sym("loadx"),
                      al_sym("i64"),
                      al_sym("old_vals"),
                      al_sym("i"),
                      int64_t{8},
                      int64_t{0}
                    )
                  )
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        ),
        sexp(
          al_sym("$x12"),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{64}),
          sexp(
            al_sym("call-void"),
            "rt_w2p_xf_blk_release",
            al_sym("ht"),
            sexp(al_sym("shl"), al_sym("cap"), int64_t{4})
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("stp2"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st")))),
          sexp(
            al_sym("$x3"),
            al_sym("stp2"),
            int64_t{24},
            al_sym("nt"),
            int64_t{32},
            al_sym("ncap"),
            int64_t{64},
            al_sym("nt_mmap")
          ),
          sexp(al_sym("ret"), int64_t{1})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_addref",
      sexp(sexp(al_sym("$x7"), al_sym("st"), al_sym("r"))),
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("n"),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{88}),
          al_sym("cap"),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{80})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("n"), al_sym("cap")),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("ncap"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u>"), sexp(al_sym("shl"), al_sym("cap"), int64_t{1}), int64_t{512}),
                sexp(al_sym("shl"), al_sym("cap"), int64_t{1}),
                int64_t{512}
              ),
              al_sym("nr"),
              sexp(
                al_sym("sys"),
                al_sym("mmap"),
                int64_t{0},
                sexp(al_sym("shl"), al_sym("ncap"), int64_t{3}),
                int64_t{3},
                int64_t{34},
                int64_t{-1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("nr"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("nr"), int64_t{-4096})
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("st")),
                int64_t{48},
                int64_t{2}
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), al_sym("nr")),
              sexp(al_sym("i64->ptr"), sexp(al_sym("$x6"), al_sym("st"), int64_t{72})),
              sexp(al_sym("shl"), al_sym("n"), int64_t{3})
            ),
            sexp(
              al_sym("$x12"),
              sexp(al_sym("$x6"), al_sym("st"), int64_t{96}),
              sexp(
                al_sym("sys-void"),
                al_sym("munmap"),
                sexp(al_sym("$x6"), al_sym("st"), int64_t{72}),
                sexp(al_sym("shl"), al_sym("cap"), int64_t{3})
              )
            ),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("st")),
              int64_t{72},
              al_sym("nr"),
              int64_t{80},
              al_sym("ncap"),
              int64_t{96},
              int64_t{1}
            )
          )
        ),
        sexp(
          al_sym("storex"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("$x6"), al_sym("st"), int64_t{72})),
          al_sym("n"),
          int64_t{8},
          int64_t{0},
          al_sym("r")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("st")),
          int64_t{88},
          sexp(al_sym("+"), al_sym("n"), int64_t{1})
        ),
        sexp(al_sym("ret"), int64_t{1})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_release_refs",
      sexp(sexp(al_sym("$x7"), al_sym("refs"), al_sym("n"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("i"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("n")),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("e"),
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("refs")),
                al_sym("i"),
                int64_t{8},
                int64_t{0}
              ),
              al_sym("k"),
              sexp(al_sym("and"), al_sym("e"), int64_t{7}),
              al_sym("p"),
              sexp(al_sym("-"), al_sym("e"), al_sym("k"))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("k"), int64_t{1}),
                sexp(al_sym("=="), al_sym("k"), int64_t{3})
              ),
              sexp(al_sym("call-void"), "rt_w2p_sbin_drop", al_sym("p")),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("k"), int64_t{2}),
                sexp(al_sym("call-void"), "rt_w2p_fut_release_blk", al_sym("p"))
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_map_bytes",
      sexp(sexp(al_sym("need"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("bytes"), int64_t{65536}),
        sexp(
          al_sym("while"),
          sexp(
            al_sym("and"),
            sexp(al_sym("u<"), al_sym("bytes"), al_sym("need")),
            sexp(al_sym("u<"), al_sym("bytes"), int64_t{16777216})
          ),
          sexp(al_sym("set!"), al_sym("bytes"), sexp(al_sym("shl"), al_sym("bytes"), int64_t{2}))
        ),
        sexp(
          al_sym("$x14"),
          sexp(al_sym("u>="), al_sym("bytes"), al_sym("need")),
          al_sym("bytes")
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("mask"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
                int64_t{16383},
                int64_t{4095}
              )
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("and"),
              sexp(al_sym("+"), al_sym("need"), al_sym("mask")),
              sexp(al_sym("xor"), al_sym("mask"), int64_t{-1})
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_leaf_snapshot",
      sexp(sexp(al_sym("$x7"), al_sym("st"), al_sym("obj"), al_sym("hdr"))),
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("totb"),
          sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}),
          al_sym("sub"),
          sexp(al_sym("and"), al_sym("hdr"), int64_t{248}),
          al_sym("sb"),
          sexp(al_sym("tc-load"), al_sym("sandbox")),
          al_sym("out"),
          int64_t{0}
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("u>="), al_sym("totb"), int64_t{1048576}),
            sexp(al_sym("u<="), al_sym("totb"), int64_t{536870912}),
            sexp(al_sym("u>="), sexp(al_sym("-"), al_sym("sb"), int64_t{1}), int64_t{2}),
            sexp(al_sym("=="), sexp(al_sym("call"), "rt_w1s_max_heap_cap"), int64_t{0}),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("sub"), int64_t{16}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{56}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{88}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{136}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{184}),
              sexp(al_sym("=="), al_sym("sub"), int64_t{248})
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("sp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st"))),
              sexp(
                al_sym("total"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), int64_t{112}),
                  al_sym("totb")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("u<="),
                sexp(
                  al_sym("+"),
                  al_sym("total"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), int64_t{16})
                ),
                int64_t{536870912}
              ),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("bytes"),
                  sexp(
                    al_sym("call"),
                    "rt_w1s_slab_leaf_bytes",
                    sexp(al_sym("+"), al_sym("totb"), int64_t{24})
                  ),
                  al_sym("m"),
                  sexp(al_sym("call"), "rt_w1s_slab_pool_op", int64_t{0}, al_sym("bytes"), int64_t{1})
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("m"), int64_t{0}),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("mp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("m")))),
                    sexp(
                      al_sym("$x3"),
                      al_sym("mp"),
                      int64_t{0},
                      al_sym("bytes"),
                      int64_t{8},
                      int64_t{1},
                      int64_t{16},
                      sexp(al_sym("or"), al_sym("hdr"), int64_t{4})
                    ),
                    sexp(
                      al_sym("memcpy"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("m"), int64_t{24})),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("obj"), int64_t{8})),
                      sexp(al_sym("-"), al_sym("totb"), int64_t{8})
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      al_sym("mp"),
                      sexp(al_sym("+"), al_sym("totb"), int64_t{16}),
                      int64_t{0}
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("st")),
                      int64_t{112},
                      al_sym("total")
                    ),
                    sexp(al_sym("set!"), al_sym("out"), al_sym("m"))
                  )
                )
              )
            )
          )
        ),
        sexp(al_sym("ret"), al_sym("out"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_leaf_valid",
      sexp(sexp(al_sym("$x7"), al_sym("obj"), al_sym("hdr"))),
      al_sym("b1"),
      sexp(
        al_sym("$x14"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("obj"), int64_t{4095}), int64_t{16}),
          sexp(
            al_sym("u<"),
            sexp(al_sym("-"), al_sym("obj"), sexp(al_sym("tc-load"), al_sym("nursery-start"))),
            sexp(
              al_sym("-"),
              sexp(al_sym("hp-get")),
              sexp(al_sym("tc-load"), al_sym("nursery-start"))
            )
          ),
          sexp(
            al_sym("u<"),
            sexp(al_sym("-"), al_sym("obj"), sexp(al_sym("tc-load"), al_sym("old-start"))),
            sexp(
              al_sym("-"),
              sexp(al_sym("tc-load"), al_sym("old-bump")),
              sexp(al_sym("tc-load"), al_sym("old-start"))
            )
          )
        ),
        sexp(al_sym("=="), int64_t{0}, int64_t{1})
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("got"),
          sexp(al_sym("$x6"), al_sym("obj"), int64_t{-16}),
          al_sym("need"),
          sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}), int64_t{24}),
          al_sym("mask"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
            int64_t{16383},
            int64_t{4095}
          ),
          al_sym("pg_bytes"),
          sexp(
            al_sym("and"),
            sexp(al_sym("+"), al_sym("need"), al_sym("mask")),
            sexp(al_sym("xor"), al_sym("mask"), int64_t{-1})
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("got"), al_sym("pg_bytes")),
            sexp(
              al_sym("=="),
              al_sym("got"),
              sexp(al_sym("call"), "rt_w1s_slab_leaf_bytes", al_sym("need"))
            )
          )
        )
      )
    )
  );
}

/// Compact Wave 2 parallel transfer routines (part 3).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_3() {
  return sexp(sexp(al_sym("routine"), "rt_w2p_xf_val_slow", sexp(sexp(al_sym("$x7"), al_sym("st"), al_sym("w"))), al_sym("i64"), sexp(al_sym("let"), sexp(sexp(al_sym("tg"), al_sym("i64"), sexp(al_sym("and"), al_sym("w"), int64_t{7}))), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("=="), al_sym("tg"), int64_t{0}),
      sexp(al_sym("=="), al_sym("tg"), int64_t{7}),
      sexp(al_sym("=="), al_sym("tg"), int64_t{3})
    ),
    sexp(al_sym("ret"), al_sym("w"))
  ), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("$x2"),
      al_sym("obj"),
      sexp(al_sym("-"), al_sym("w"), al_sym("tg")),
      al_sym("hdr"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{0}),
      al_sym("sub"),
      sexp(al_sym("and"), al_sym("hdr"), int64_t{248})
    ),
    sexp(
      al_sym("is_leaf"),
      al_sym("b1"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hdr"), int64_t{4}), int64_t{0})
    ),
    sexp(
      al_sym("is_sbin"),
      al_sym("b1"),
      sexp(
        al_sym("or"),
        al_sym("is_leaf"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), al_sym("tg"), int64_t{2}),
          sexp(al_sym("=="), al_sym("sub"), int64_t{144})
        )
      )
    )
  ), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("and"),
      al_sym("is_leaf"),
      sexp(
        al_sym("not"),
        sexp(al_sym("call"), "rt_w2p_xf_leaf_valid", al_sym("obj"), al_sym("hdr"))
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("st")),
      int64_t{48},
      int64_t{4}
    ),
    sexp(al_sym("ret"), int64_t{0})
  ), sexp(
    al_sym("$x11"),
    sexp(al_sym("=="), al_sym("sub"), int64_t{40}),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("st")),
      int64_t{48},
      int64_t{1}
    ),
    sexp(al_sym("ret"), int64_t{0})
  ), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("and"),
      sexp(al_sym("=="), al_sym("sub"), int64_t{64}),
      sexp(
        al_sym("=="),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{8}),
        int64_t{7}
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("st")),
      int64_t{48},
      int64_t{1}
    ),
    sexp(al_sym("ret"), int64_t{0})
  ), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("and"),
      sexp(al_sym("not"), al_sym("is_sbin")),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hdr"), int64_t{1799}), int64_t{0})
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("st")),
      int64_t{48},
      int64_t{4}
    ),
    sexp(al_sym("ret"), int64_t{0})
  ), sexp(al_sym("while"), sexp(al_sym("=="), int64_t{1}, int64_t{1}), sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("stp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st"))),
      sexp(
        al_sym("$x2"),
        al_sym("ht"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{24}),
        al_sym("cap"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{32})
      ),
      sexp(al_sym("keys"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("ht"))),
      sexp(
        al_sym("vals"),
        al_sym("ptr"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("+"), al_sym("ht"), sexp(al_sym("shl"), al_sym("cap"), int64_t{3}))
        )
      ),
      sexp(
        al_sym("$x2"),
        al_sym("mask"),
        sexp(al_sym("-"), al_sym("cap"), int64_t{1}),
        al_sym("j"),
        sexp(
          al_sym("and"),
          sexp(
            al_sym("shr"),
            sexp(
              al_sym("*"),
              sexp(al_sym("shr"), al_sym("obj"), int64_t{3}),
              int64_t{-7046029254386353131LL}
            ),
            int64_t{32}
          ),
          al_sym("mask")
        ),
        al_sym("k"),
        sexp(
          al_sym("loadx"),
          al_sym("i64"),
          al_sym("keys"),
          al_sym("j"),
          int64_t{8},
          int64_t{0}
        )
      )
    ),
    sexp(
      al_sym("while"),
      sexp(
        al_sym("and"),
        sexp(al_sym("!="), al_sym("k"), int64_t{0}),
        sexp(al_sym("!="), al_sym("k"), al_sym("obj"))
      ),
      sexp(
        al_sym("$x10"),
        al_sym("j"),
        sexp(al_sym("and"), sexp(al_sym("+"), al_sym("j"), int64_t{1}), al_sym("mask")),
        al_sym("k"),
        sexp(
          al_sym("loadx"),
          al_sym("i64"),
          al_sym("keys"),
          al_sym("j"),
          int64_t{8},
          int64_t{0}
        )
      )
    ),
    sexp(
      al_sym("$x14"),
      sexp(al_sym("=="), al_sym("k"), al_sym("obj")),
      sexp(
        al_sym("loadx"),
        al_sym("i64"),
        al_sym("vals"),
        al_sym("j"),
        int64_t{8},
        int64_t{0}
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("u<="),
        sexp(
          al_sym("shl"),
          sexp(
            al_sym("+"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{40}),
            int64_t{1}
          ),
          int64_t{1}
        ),
        al_sym("cap")
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("totb"),
          sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}),
          al_sym("snap"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("not"), al_sym("is_sbin")),
              sexp(al_sym("u>="), al_sym("totb"), int64_t{1048576})
            ),
            sexp(
              al_sym("call"),
              "rt_w2p_xf_leaf_snapshot",
              al_sym("st"),
              al_sym("obj"),
              al_sym("hdr")
            ),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("or"), al_sym("is_sbin"), sexp(al_sym("!="), al_sym("snap"), int64_t{0})),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("m"),
              sexp(
                al_sym("if"),
                al_sym("is_sbin"),
                sexp(al_sym("-"), al_sym("obj"), int64_t{16}),
                al_sym("snap")
              ),
              al_sym("xw"),
              sexp(al_sym("or"), sexp(al_sym("+"), al_sym("m"), int64_t{16}), al_sym("tg")),
              al_sym("rk"),
              sexp(
                al_sym("if"),
                sexp(al_sym("and"), al_sym("is_sbin"), sexp(al_sym("not"), al_sym("is_leaf"))),
                int64_t{1},
                int64_t{3}
              )
            ),
            sexp(
              al_sym("if"),
              al_sym("is_leaf"),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("st")),
                int64_t{112},
                sexp(al_sym("+"), sexp(al_sym("$x6"), al_sym("st"), int64_t{112}), al_sym("totb"))
              )
            ),
            sexp(
              al_sym("$x13"),
              sexp(
                al_sym("call"),
                "rt_w2p_xf_addref",
                al_sym("st"),
                sexp(al_sym("or"), al_sym("m"), al_sym("rk"))
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("$x12"),
                  al_sym("snap"),
                  sexp(al_sym("call-void"), "rt_w2p_sbin_drop", al_sym("snap"))
                ),
                sexp(al_sym("ret"), int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              al_sym("is_sbin"),
              sexp(
                al_sym("xadd"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("m")),
                int64_t{8},
                int64_t{1}
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i64"),
              al_sym("keys"),
              al_sym("j"),
              int64_t{8},
              int64_t{0},
              al_sym("obj")
            ),
            sexp(
              al_sym("storex"),
              al_sym("i64"),
              al_sym("vals"),
              al_sym("j"),
              int64_t{8},
              int64_t{0},
              al_sym("xw")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("st")),
              int64_t{40},
              sexp(al_sym("+"), sexp(al_sym("$x6"), al_sym("st"), int64_t{40}), int64_t{1})
            ),
            sexp(al_sym("ret"), al_sym("xw"))
          )
        ),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("u<"), al_sym("totb"), int64_t{16}),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("st")),
            int64_t{48},
            int64_t{4}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("$x13"),
          sexp(al_sym("call"), "rt_w2p_xf_reserve", al_sym("st"), al_sym("totb")),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("stp2"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st"))),
            sexp(
              al_sym("$x2"),
              al_sym("off"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("stp2"), int64_t{16}),
              al_sym("ref"),
              sexp(
                al_sym("or"),
                sexp(al_sym("or"), al_sym("off"), al_sym("tg")),
                int64_t{-9223372036854775807LL-1}
              )
            )
          ),
          sexp(
            al_sym("memcpy"),
            sexp(
              al_sym("i64->ptr"),
              sexp(
                al_sym("$x40"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("stp2"), int64_t{0}),
                int64_t{48},
                al_sym("off")
              )
            ),
            sexp(al_sym("i64->ptr"), al_sym("obj")),
            al_sym("totb")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("stp2"),
            int64_t{16},
            sexp(al_sym("+"), al_sym("off"), al_sym("totb"))
          ),
          sexp(
            al_sym("storex"),
            al_sym("i64"),
            al_sym("keys"),
            al_sym("j"),
            int64_t{8},
            int64_t{0},
            al_sym("obj")
          ),
          sexp(
            al_sym("storex"),
            al_sym("i64"),
            al_sym("vals"),
            al_sym("j"),
            int64_t{8},
            int64_t{0},
            al_sym("ref")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("stp2"),
            int64_t{40},
            sexp(
              al_sym("+"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("stp2"), int64_t{40}),
              int64_t{1}
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("sub"), int64_t{176}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("pend"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("obj")),
                    int64_t{16}
                  )
                )
              ),
              sexp(
                al_sym("$x11"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), al_sym("pend"), int64_t{0}),
                  sexp(al_sym("!="), al_sym("pend"), int64_t{1}),
                  sexp(al_sym("!="), al_sym("pend"), int64_t{2})
                ),
                sexp(
                  al_sym("$x13"),
                  sexp(
                    al_sym("call"),
                    "rt_w2p_xf_addref",
                    al_sym("st"),
                    sexp(al_sym("or"), al_sym("pend"), int64_t{2})
                  ),
                  sexp(al_sym("ret"), int64_t{0})
                ),
                sexp(
                  al_sym("store-rel"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("pend"), int64_t{64})),
                  int64_t{0},
                  int64_t{1}
                ),
                sexp(
                  al_sym("xadd"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("pend"), int64_t{56})),
                  int64_t{0},
                  int64_t{1}
                )
              )
            )
          ),
          sexp(al_sym("ret"), al_sym("ref"))
        )
      )
    ),
    sexp(
      al_sym("$x13"),
      sexp(al_sym("call"), "rt_w2p_xf_htgrow", al_sym("st")),
      sexp(al_sym("ret"), int64_t{0})
    )
  )), sexp(al_sym("ret"), int64_t{0})))), sexp(
    al_sym("routine"),
    "rt_w2p_xf_val",
    sexp(sexp(al_sym("$x7"), al_sym("st"), al_sym("w"))),
    al_sym("i64"),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{0}),
        sexp(al_sym("=="), sexp(al_sym("and"), al_sym("w"), int64_t{3}), int64_t{3})
      ),
      sexp(al_sym("ret"), al_sym("w"))
    ),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("obj"),
        sexp(al_sym("and"), al_sym("w"), int64_t{-8}),
        al_sym("hdr"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{0}),
        al_sym("sub"),
        sexp(al_sym("and"), al_sym("hdr"), int64_t{248})
      ),
      sexp(
        al_sym("$x16"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("sub"), int64_t{40}),
          sexp(al_sym("=="), al_sym("sub"), int64_t{64}),
          sexp(al_sym("=="), al_sym("sub"), int64_t{144}),
          sexp(al_sym("=="), al_sym("sub"), int64_t{176}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hdr"), int64_t{1799}), int64_t{0})
        ),
        "rt_w2p_xf_val_slow",
        al_sym("st"),
        al_sym("w")
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("stp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st"))),
          sexp(
            al_sym("keys"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{24})
            )
          ),
          sexp(
            al_sym("$x2"),
            al_sym("cap"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{32}),
            al_sym("mask"),
            sexp(al_sym("-"), al_sym("cap"), int64_t{1}),
            al_sym("j"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("shr"),
                sexp(
                  al_sym("*"),
                  sexp(al_sym("shr"), al_sym("obj"), int64_t{3}),
                  int64_t{-7046029254386353131LL}
                ),
                int64_t{32}
              ),
              al_sym("mask")
            ),
            al_sym("k"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              al_sym("keys"),
              al_sym("j"),
              int64_t{8},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("k"), int64_t{0}),
            sexp(al_sym("!="), al_sym("k"), al_sym("obj"))
          ),
          sexp(
            al_sym("$x10"),
            al_sym("j"),
            sexp(al_sym("and"), sexp(al_sym("+"), al_sym("j"), int64_t{1}), al_sym("mask")),
            al_sym("k"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              al_sym("keys"),
              al_sym("j"),
              int64_t{8},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("$x14"),
          sexp(al_sym("=="), al_sym("k"), al_sym("obj")),
          sexp(
            al_sym("loadx"),
            al_sym("i64"),
            al_sym("keys"),
            sexp(al_sym("+"), al_sym("j"), al_sym("cap")),
            int64_t{8},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("cnt"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{40}),
            al_sym("totb"),
            sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}),
            al_sym("used"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{16}),
            al_sym("bcap"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{8})
          ),
          sexp(
            al_sym("$x16"),
            sexp(
              al_sym("or"),
              sexp(al_sym("u>="), al_sym("cnt"), sexp(al_sym("shr"), al_sym("cap"), int64_t{1})),
              sexp(al_sym("u<"), al_sym("totb"), int64_t{16}),
              sexp(al_sym("u>"), al_sym("totb"), int64_t{64}),
              sexp(
                al_sym("u>"),
                sexp(al_sym("$x40"), al_sym("used"), al_sym("totb"), int64_t{48}),
                al_sym("bcap")
              )
            ),
            "rt_w2p_xf_val_slow",
            al_sym("st"),
            al_sym("w")
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("dst"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(
                    al_sym("$x40"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{0}),
                    int64_t{48},
                    al_sym("used")
                  )
                )
              ),
              sexp(al_sym("src"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("obj"))),
              sexp(
                al_sym("ref"),
                al_sym("i64"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("or"), al_sym("used"), sexp(al_sym("and"), al_sym("w"), int64_t{7})),
                  int64_t{-9223372036854775807LL-1}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("totb"), int64_t{24}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("$x3"),
                  al_sym("dst"),
                  int64_t{0},
                  sexp(al_sym("load"), al_sym("i64"), al_sym("src"), int64_t{0}),
                  int64_t{8},
                  sexp(al_sym("load"), al_sym("i64"), al_sym("src"), int64_t{8}),
                  int64_t{16},
                  sexp(al_sym("load"), al_sym("i64"), al_sym("src"), int64_t{16})
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("off"), al_sym("i64"), int64_t{0})),
                sexp(
                  al_sym("while"),
                  sexp(al_sym("u<"), al_sym("off"), al_sym("totb")),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("dst"),
                    al_sym("off"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("src"), al_sym("off"))
                  ),
                  sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), int64_t{8}))
                )
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("stp"),
              int64_t{16},
              sexp(al_sym("+"), al_sym("used"), al_sym("totb"))
            ),
            sexp(
              al_sym("storex"),
              al_sym("i64"),
              al_sym("keys"),
              al_sym("j"),
              int64_t{8},
              int64_t{0},
              al_sym("obj")
            ),
            sexp(
              al_sym("storex"),
              al_sym("i64"),
              al_sym("keys"),
              sexp(al_sym("+"), al_sym("j"), al_sym("cap")),
              int64_t{8},
              int64_t{0},
              al_sym("ref")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("stp"),
              int64_t{40},
              sexp(al_sym("+"), al_sym("cnt"), int64_t{1})
            ),
            sexp(al_sym("ret"), al_sym("ref"))
          )
        )
      )
    )
  ));
}

/// Compact Wave 2 parallel transfer routines (part 4).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_4() {
  return sexp(sexp(al_sym("routine"), "rt_w2p_xf_pack_loop", sexp(sexp(al_sym("$x7"), al_sym("st"), al_sym("scan_in"))), al_sym("->"), sexp(al_sym("i64"), al_sym("i64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("let*"), sexp(
    sexp(al_sym("stp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st"))),
    sexp(
      al_sym("$x2"),
      al_sym("buf_base"),
      sexp(
        al_sym("+"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{0}),
        int64_t{48}
      ),
      al_sym("used"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{16})
    ),
    sexp(
      al_sym("keys"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{24})
      )
    ),
    sexp(
      al_sym("$x2"),
      al_sym("cap"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{32}),
      al_sym("cnt"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{40}),
      al_sym("mask"),
      sexp(al_sym("-"), al_sym("cap"), int64_t{1}),
      al_sym("scan"),
      al_sym("scan_in")
    )
  ), sexp(al_sym("while"), sexp(al_sym("u<"), al_sym("scan"), al_sym("used")), sexp(
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("obj_p"),
        al_sym("ptr"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("buf_base"), al_sym("scan")))
      ),
      sexp(
        al_sym("$x2"),
        al_sym("hdr"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("obj_p"), int64_t{0}),
        al_sym("sub"),
        sexp(al_sym("and"), al_sym("hdr"), int64_t{248}),
        al_sym("totb"),
        sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}),
        al_sym("fs"),
        int64_t{0},
        al_sym("fe"),
        int64_t{0}
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("sub"), int64_t{8}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("$x10"), al_sym("fs"), int64_t{8}, al_sym("fe"), int64_t{24})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("sub"), int64_t{16}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("set!"), al_sym("scan"), sexp(al_sym("+"), al_sym("scan"), al_sym("totb"))),
          sexp(al_sym("continue"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("sub"), int64_t{104}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("$x10"),
              al_sym("fs"),
              int64_t{16},
              al_sym("fe"),
              sexp(
                al_sym("+"),
                int64_t{16},
                sexp(
                  al_sym("shl"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("obj_p"), int64_t{8}),
                  int64_t{3}
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("sub"), int64_t{232}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("$x10"), al_sym("fs"), int64_t{16}, al_sym("fe"), al_sym("totb"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("sub"), int64_t{168}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("$x10"), al_sym("fs"), int64_t{16}, al_sym("fe"), int64_t{24})
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("sub"), int64_t{32}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("$x10"), al_sym("fs"), int64_t{32}, al_sym("fe"), al_sym("totb"))
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{24}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{40}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{64}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{120}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{152}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{176}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{200})
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("$x10"), al_sym("fs"), int64_t{8}, al_sym("fe"), int64_t{16})
                  ),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("set!"), al_sym("scan"), sexp(al_sym("+"), al_sym("scan"), al_sym("totb"))),
                    sexp(al_sym("continue"))
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("$x15"),
      sexp(al_sym("u>"), al_sym("fe"), al_sym("totb")),
      al_sym("fe"),
      al_sym("totb")
    ),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("f"), al_sym("fs")),
      sexp(
        al_sym("while"),
        sexp(al_sym("u<"), al_sym("f"), al_sym("fe")),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("fw"), sexp(al_sym("load"), al_sym("i64"), al_sym("obj_p"), al_sym("f"))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">"), al_sym("fw"), int64_t{0}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fw"), int64_t{7}), int64_t{0}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fw"), int64_t{3}), int64_t{3})
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("cobj"),
                sexp(al_sym("and"), al_sym("fw"), int64_t{-8}),
                al_sym("chdr"),
                sexp(al_sym("$x6"), al_sym("cobj"), int64_t{0}),
                al_sym("csub"),
                sexp(al_sym("and"), al_sym("chdr"), int64_t{248})
              ),
              sexp(
                al_sym("$x11"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("=="), al_sym("csub"), int64_t{40}),
                  sexp(al_sym("=="), al_sym("csub"), int64_t{64}),
                  sexp(al_sym("=="), al_sym("csub"), int64_t{144}),
                  sexp(al_sym("=="), al_sym("csub"), int64_t{176}),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("chdr"), int64_t{1799}), int64_t{0})
                ),
                sexp(
                  al_sym("$x3"),
                  al_sym("stp"),
                  int64_t{16},
                  al_sym("used"),
                  int64_t{40},
                  al_sym("cnt")
                ),
                sexp(al_sym("ret"), al_sym("scan"), al_sym("f"))
              ),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("j"),
                  sexp(
                    al_sym("$x21"),
                    sexp(
                      al_sym("*"),
                      sexp(al_sym("shr"), al_sym("cobj"), int64_t{3}),
                      int64_t{-7046029254386353131LL}
                    ),
                    int64_t{32},
                    al_sym("mask")
                  ),
                  al_sym("k"),
                  int64_t{0}
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("k"),
                  sexp(
                    al_sym("loadx"),
                    al_sym("i64"),
                    al_sym("keys"),
                    al_sym("j"),
                    int64_t{8},
                    int64_t{0}
                  )
                ),
                sexp(
                  al_sym("while"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("!="), al_sym("k"), int64_t{0}),
                    sexp(al_sym("!="), al_sym("k"), al_sym("cobj"))
                  ),
                  sexp(
                    al_sym("$x10"),
                    al_sym("j"),
                    sexp(al_sym("and"), sexp(al_sym("+"), al_sym("j"), int64_t{1}), al_sym("mask")),
                    al_sym("k"),
                    sexp(
                      al_sym("loadx"),
                      al_sym("i64"),
                      al_sym("keys"),
                      al_sym("j"),
                      int64_t{8},
                      int64_t{0}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("k"), al_sym("cobj")),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("obj_p"),
                    al_sym("f"),
                    sexp(
                      al_sym("loadx"),
                      al_sym("i64"),
                      al_sym("keys"),
                      sexp(al_sym("+"), al_sym("j"), al_sym("cap")),
                      int64_t{8},
                      int64_t{0}
                    )
                  ),
                  sexp(
                    al_sym("$x9"),
                    sexp(al_sym("ctotb"), sexp(al_sym("shr"), al_sym("chdr"), int64_t{8})),
                    sexp(
                      al_sym("$x11"),
                      sexp(
                        al_sym("or"),
                        sexp(al_sym("u>="), al_sym("cnt"), sexp(al_sym("shr"), al_sym("cap"), int64_t{1})),
                        sexp(al_sym("u<"), al_sym("ctotb"), int64_t{16}),
                        sexp(al_sym("u>"), al_sym("ctotb"), int64_t{64}),
                        sexp(
                          al_sym("u>"),
                          sexp(al_sym("$x40"), al_sym("used"), al_sym("ctotb"), int64_t{48}),
                          sexp(al_sym("load"), al_sym("i64"), al_sym("stp"), int64_t{8})
                        )
                      ),
                      sexp(
                        al_sym("$x3"),
                        al_sym("stp"),
                        int64_t{16},
                        al_sym("used"),
                        int64_t{40},
                        al_sym("cnt")
                      ),
                      sexp(al_sym("ret"), al_sym("scan"), al_sym("f"))
                    ),
                    sexp(
                      al_sym("let*"),
                      sexp(
                        sexp(
                          al_sym("dst"),
                          al_sym("ptr"),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("buf_base"), al_sym("used")))
                        ),
                        sexp(al_sym("src"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cobj"))),
                        sexp(
                          al_sym("ref"),
                          al_sym("i64"),
                          sexp(al_sym("or"), sexp(al_sym("or"), al_sym("used"), sexp(al_sym("and"), al_sym("fw"), int64_t{7})), int64_t{-9223372036854775807LL-1})
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("=="), al_sym("ctotb"), int64_t{24}),
                        sexp(
                          al_sym("progn"),
                          sexp(al_sym("$x3"), al_sym("dst"), int64_t{0}, sexp(al_sym("load"), al_sym("i64"), al_sym("src"), int64_t{0}), int64_t{8}, sexp(al_sym("load"), al_sym("i64"), al_sym("src"), int64_t{8}), int64_t{16}, sexp(al_sym("load"), al_sym("i64"), al_sym("src"), int64_t{16}))
                        ),
                        sexp(
                          al_sym("let"),
                          sexp(sexp(al_sym("off"), al_sym("i64"), int64_t{0})),
                          sexp(al_sym("while"), sexp(al_sym("u<"), al_sym("off"), al_sym("ctotb")), sexp(al_sym("store"), al_sym("i64"), al_sym("dst"), al_sym("off"), sexp(al_sym("load"), al_sym("i64"), al_sym("src"), al_sym("off"))), sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), int64_t{8})))
                        )
                      ),
                      sexp(
                        al_sym("storex"),
                        al_sym("i64"),
                        al_sym("keys"),
                        al_sym("j"),
                        int64_t{8},
                        int64_t{0},
                        al_sym("cobj")
                      ),
                      sexp(
                        al_sym("storex"),
                        al_sym("i64"),
                        al_sym("keys"),
                        sexp(al_sym("+"), al_sym("j"), al_sym("cap")),
                        int64_t{8},
                        int64_t{0},
                        al_sym("ref")
                      ),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("obj_p"), al_sym("f"), al_sym("ref")),
                      sexp(al_sym("$x23"), al_sym("used"), al_sym("ctotb")),
                      sexp(al_sym("set!"), al_sym("cnt"), sexp(al_sym("+"), al_sym("cnt"), int64_t{1}))
                    )
                  )
                )
              )
            )
          )
        ),
        sexp(al_sym("$x23"), al_sym("f"), int64_t{8})
      )
    ),
    sexp(al_sym("set!"), al_sym("scan"), sexp(al_sym("+"), al_sym("scan"), al_sym("totb")))
  )), sexp(
    al_sym("$x3"),
    al_sym("stp"),
    int64_t{16},
    al_sym("used"),
    int64_t{40},
    al_sym("cnt")
  ), sexp(al_sym("ret"), al_sym("scan"), int64_t{0}))), sexp(
    al_sym("routine"),
    "rt_w2p_poa_state",
    nullptr,
    al_sym("i64"),
    sexp(
      al_sym("if"),
      sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("non-main")), int64_t{2}),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("tc"),
        sexp(al_sym("tc-load"), al_sym("base")),
        al_sym("sb"),
        sexp(al_sym("$x6"), sexp(al_sym("+"), al_sym("tc"), int64_t{69632}), int64_t{0})
      ),
      sexp(
        al_sym("$x14"),
        sexp(al_sym("=="), al_sym("sb"), int64_t{0}),
        sexp(al_sym("+"), al_sym("tc"), int64_t{69952})
      ),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("$x6"), al_sym("sb"), int64_t{2376}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("+"), sexp(al_sym("$x6"), al_sym("sb"), int64_t{200}), int64_t{2672})
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_poa_unref",
    sexp(sexp(al_sym("ch"), al_sym("i64"))),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
    sexp(
      al_sym("$x16"),
      sexp(
        al_sym("=="),
        sexp(
          al_sym("xadd"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("ch")),
          int64_t{0},
          int64_t{-1}
        ),
        int64_t{1}
      ),
      "rt_w2p_xf_blk_release",
      al_sym("ch"),
      sexp(al_sym("$x6"), al_sym("ch"), int64_t{8})
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_poa_drop",
    sexp(sexp(al_sym("st"), al_sym("i64"))),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("ch"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0})
      ),
      sexp(
        al_sym("$x3"),
        sexp(al_sym("i64->ptr"), al_sym("st")),
        int64_t{0},
        int64_t{0},
        int64_t{8},
        int64_t{0}
      ),
      sexp(
        al_sym("$x16"),
        sexp(al_sym("!="), al_sym("ch"), int64_t{0}),
        "rt_w2p_poa_unref",
        al_sym("ch")
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_poa_alloc",
    sexp(sexp(al_sym("$x7"), al_sym("st"), al_sym("need"))),
    al_sym("i64"),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("sz"),
        sexp(al_sym("and"), sexp(al_sym("+"), al_sym("need"), int64_t{63}), int64_t{-64})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("st"), int64_t{0}),
          sexp(al_sym("u>"), al_sym("sz"), int64_t{1398080})
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("ch"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}),
          al_sym("top"),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{8})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("ch"), int64_t{0}),
            sexp(
              al_sym("u>"),
              sexp(al_sym("+"), al_sym("top"), al_sym("sz")),
              sexp(al_sym("$x6"), al_sym("ch"), int64_t{8})
            )
          ),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("cb"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<="), al_sym("sz"), int64_t{349504}),
                int64_t{1048576},
                int64_t{4194304}
              ),
              al_sym("c0"),
              sexp(al_sym("call"), "rt_w2p_xf_blk_get", al_sym("cb")),
              al_sym("c"),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("c0"), int64_t{0}),
                al_sym("c0"),
                sexp(
                  al_sym("sys"),
                  al_sym("mmap"),
                  int64_t{0},
                  al_sym("cb"),
                  int64_t{3},
                  int64_t{34},
                  int64_t{-1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("c"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("c"), int64_t{-4096})
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("call-void"), "rt_w2p_poa_drop", al_sym("st")),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("c")),
              int64_t{0},
              int64_t{1},
              int64_t{8},
              al_sym("cb")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("st")),
              int64_t{0},
              al_sym("c")
            ),
            sexp(al_sym("$x10"), al_sym("ch"), al_sym("c"), al_sym("top"), int64_t{64})
          )
        ),
        sexp(
          al_sym("xadd"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("ch")),
          int64_t{0},
          int64_t{1}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("st")),
          int64_t{8},
          sexp(al_sym("+"), al_sym("top"), al_sym("sz"))
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("m"), sexp(al_sym("+"), al_sym("ch"), al_sym("top"))),
          sexp(
            al_sym("$x3"),
            sexp(al_sym("i64->ptr"), al_sym("m")),
            int64_t{0},
            al_sym("ch"),
            int64_t{8},
            int64_t{1},
            int64_t{16},
            int64_t{0}
          ),
          sexp(al_sym("ret"), al_sym("m"))
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_xf_small_msg",
    sexp(sexp(al_sym("$x7"), al_sym("poa"), al_sym("allow_small"), al_sym("plen"))),
    al_sym("i64"),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("am"),
        sexp(
          al_sym("call"),
          "rt_w2p_poa_alloc",
          al_sym("poa"),
          sexp(al_sym("+"), int64_t{24}, al_sym("plen"))
        )
      ),
      sexp(al_sym("$x12"), al_sym("am"), sexp(al_sym("ret"), al_sym("am")))
    ),
    sexp(
      al_sym("$x16"),
      sexp(
        al_sym("and"),
        sexp(al_sym("!="), al_sym("allow_small"), int64_t{0}),
        sexp(al_sym("u<="), al_sym("plen"), int64_t{232})
      ),
      "rt_w2p_smsg_alloc"
    ),
    sexp(al_sym("tailcall"), "rt_w2p_msg_alloc", al_sym("plen"))
  ));
}

/// Compact Wave 2 parallel transfer routines (part 5).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_5() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_smsg_alloc",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("sc"),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l0_scratch")),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("$x16"),
          sexp(al_sym("=="), al_sym("sc"), int64_t{0}),
          "rt_w2p_msg_alloc",
          int64_t{232}
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("slk"), al_sym("i64"), sexp(al_sym("+"), al_sym("sc"), int64_t{2128})),
            sexp(al_sym("slkp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("slk"))),
            sexp(
              al_sym("shd_a"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("sc"), int64_t{2136}))
            ),
            sexp(
              al_sym("stot_a"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("sc"), int64_t{2144}))
            )
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("xchg"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{1}),
            sexp(al_sym("call-void"), "rt_spin_lock", al_sym("slk"))
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("n"), sexp(al_sym("load"), al_sym("i64"), al_sym("shd_a"), int64_t{0})),
            sexp(
              al_sym("$x12"),
              al_sym("n"),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  al_sym("shd_a"),
                  int64_t{0},
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("n")), int64_t{0})
                ),
                sexp(al_sym("store-rel"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{0}),
                sexp(
                  al_sym("$x3"),
                  sexp(al_sym("i64->ptr"), al_sym("n")),
                  int64_t{0},
                  int64_t{0},
                  int64_t{8},
                  int64_t{256},
                  int64_t{16},
                  int64_t{0}
                ),
                sexp(al_sym("ret"), al_sym("n"))
              )
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("tot"), sexp(al_sym("load"), al_sym("i64"), al_sym("stot_a"), int64_t{0})),
            sexp(
              al_sym("$x11"),
              sexp(al_sym(">="), al_sym("tot"), int64_t{4096}),
              sexp(al_sym("store-rel"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{0}),
              sexp(al_sym("tailcall"), "rt_w2p_msg_alloc", int64_t{232})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("stot_a"),
              int64_t{0},
              sexp(al_sym("+"), al_sym("tot"), int64_t{64})
            ),
            sexp(al_sym("store-rel"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{0})
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("bm"),
              sexp(
                al_sym("sys"),
                al_sym("mmap"),
                int64_t{0},
                int64_t{16384},
                int64_t{3},
                int64_t{34},
                int64_t{-1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("bm"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("bm"), int64_t{-4096})
              ),
              sexp(
                al_sym("$x12"),
                sexp(al_sym("xchg"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{1}),
                sexp(al_sym("call-void"), "rt_spin_lock", al_sym("slk"))
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("stot_a"),
                int64_t{0},
                sexp(
                  al_sym("-"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("stot_a"), int64_t{0}),
                  int64_t{64}
                )
              ),
              sexp(al_sym("store-rel"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{0}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{1})),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("k"), int64_t{63}),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("bm"), sexp(al_sym("shl"), al_sym("k"), int64_t{8}))
                  ),
                  int64_t{0},
                  sexp(
                    al_sym("+"),
                    al_sym("bm"),
                    sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("k"), int64_t{1}), int64_t{8})
                  )
                ),
                sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
              )
            ),
            sexp(
              al_sym("$x12"),
              sexp(al_sym("xchg"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{1}),
              sexp(al_sym("call-void"), "rt_spin_lock", al_sym("slk"))
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("ci"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("sc"), int64_t{2152})),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x11"),
                sexp(al_sym("<"), al_sym("ci"), int64_t{64}),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("+"), al_sym("sc"), int64_t{2160}),
                      sexp(al_sym("shl"), al_sym("ci"), int64_t{3})
                    )
                  ),
                  int64_t{0},
                  al_sym("bm")
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("sc"), int64_t{2152})),
                  int64_t{0},
                  sexp(al_sym("+"), al_sym("ci"), int64_t{1})
                )
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("bm"), int64_t{16128})),
              int64_t{0},
              sexp(al_sym("load"), al_sym("i64"), al_sym("shd_a"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("shd_a"),
              int64_t{0},
              sexp(al_sym("+"), al_sym("bm"), int64_t{256})
            ),
            sexp(al_sym("store-rel"), al_sym("i64"), al_sym("slkp"), int64_t{0}, int64_t{0}),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("bm")),
              int64_t{0},
              int64_t{0},
              int64_t{8},
              int64_t{256},
              int64_t{16},
              int64_t{0}
            ),
            sexp(al_sym("ret"), al_sym("bm"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_xf_pack_medium",
      sexp(sexp(al_sym("$x7"), al_sym("obj"), al_sym("tg"), al_sym("totb"), al_sym("poa"))),
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("am"),
          sexp(
            al_sym("call"),
            "rt_w2p_poa_alloc",
            al_sym("poa"),
            sexp(al_sym("+"), int64_t{48}, al_sym("totb"))
          )
        ),
        sexp(
          al_sym("$x12"),
          al_sym("am"),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ap"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("am")))),
            sexp(
              al_sym("$x3"),
              al_sym("ap"),
              int64_t{16},
              sexp(al_sym("+"), int64_t{24}, al_sym("totb")),
              int64_t{24},
              sexp(al_sym("or"), al_sym("tg"), int64_t{-9223372036854775807LL-1}),
              int64_t{32},
              al_sym("totb"),
              int64_t{40},
              int64_t{0}
            ),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("am"), int64_t{48})),
              sexp(al_sym("i64->ptr"), al_sym("obj")),
              al_sym("totb")
            ),
            sexp(al_sym("ret"), al_sym("am"), int64_t{0})
          )
        )
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("bytes"),
          sexp(
            al_sym("call"),
            "rt_w2p_xf_map_bytes",
            sexp(al_sym("+"), int64_t{48}, al_sym("totb"))
          ),
          al_sym("cached"),
          sexp(al_sym("call"), "rt_w2p_xf_blk_get", al_sym("bytes")),
          al_sym("msg"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("cached"), int64_t{0}),
            al_sym("cached"),
            sexp(
              al_sym("sys"),
              al_sym("mmap"),
              int64_t{0},
              al_sym("bytes"),
              int64_t{3},
              int64_t{34},
              int64_t{-1},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<="), al_sym("msg"), int64_t{0}),
            sexp(al_sym("u>"), al_sym("msg"), int64_t{-4096})
          ),
          sexp(al_sym("ret"), int64_t{0}, int64_t{2})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("mp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("msg")))),
          sexp(
            al_sym("$x3"),
            al_sym("mp"),
            int64_t{0},
            int64_t{0},
            int64_t{8},
            al_sym("bytes"),
            int64_t{16},
            sexp(al_sym("+"), int64_t{24}, al_sym("totb")),
            int64_t{24},
            sexp(al_sym("or"), al_sym("tg"), int64_t{-9223372036854775807LL-1}),
            int64_t{32},
            al_sym("totb"),
            int64_t{40},
            int64_t{0}
          ),
          sexp(
            al_sym("memcpy"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("msg"), int64_t{48})),
            sexp(al_sym("i64->ptr"), al_sym("obj")),
            al_sym("totb")
          ),
          sexp(al_sym("ret"), al_sym("msg"), int64_t{0})
        )
      )
    )
  );
}

/// Compact Wave 2 parallel transfer routines (part 6).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_6() {
  return sexp(sexp(al_sym("routine"), "rt_w2p_xfer_pack_opt", sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("allow_small"), al_sym("i64"))), al_sym("->"), sexp(al_sym("i64"), al_sym("i64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(
        al_sym("call"),
        "rt_ext_bytes_prescan_no_host_chk",
        sexp(al_sym("val->i64"), al_sym("v"))
      ),
      int64_t{0}
    ),
    sexp(al_sym("ret"), int64_t{0}, int64_t{4})
  ), sexp(
    al_sym("$x8"),
    sexp(
      al_sym("vw"),
      sexp(al_sym("val->i64"), al_sym("v")),
      al_sym("vtg"),
      sexp(al_sym("and"), al_sym("vw"), int64_t{7}),
      al_sym("poa"),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("allow_small"), int64_t{0}),
        sexp(al_sym("call"), "rt_w2p_poa_state"),
        int64_t{0}
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("vtg"), int64_t{0}),
        sexp(al_sym("=="), sexp(al_sym("and"), al_sym("vtg"), int64_t{3}), int64_t{3})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("msg0"),
          sexp(
            al_sym("call"),
            "rt_w2p_xf_small_msg",
            al_sym("poa"),
            al_sym("allow_small"),
            int64_t{24}
          )
        ),
        sexp(al_sym("$x13"), al_sym("msg0"), sexp(al_sym("ret"), int64_t{0}, int64_t{2})),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("mp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("msg0")))),
          sexp(
            al_sym("$x3"),
            al_sym("mp"),
            int64_t{16},
            int64_t{24},
            int64_t{24},
            al_sym("vw"),
            int64_t{32},
            int64_t{0},
            int64_t{40},
            int64_t{0}
          ),
          sexp(al_sym("ret"), al_sym("msg0"), int64_t{0})
        )
      )
    ),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("vobj"),
        sexp(al_sym("-"), al_sym("vw"), al_sym("vtg")),
        al_sym("vhdr"),
        sexp(
          al_sym("load"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("vobj")),
          int64_t{0}
        ),
        al_sym("vsub"),
        sexp(al_sym("and"), al_sym("vhdr"), int64_t{248}),
        al_sym("vtotb"),
        sexp(al_sym("shr"), al_sym("vhdr"), int64_t{8})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("vhdr"), int64_t{1799}), int64_t{0}),
          sexp(al_sym("u>="), al_sym("vtotb"), int64_t{16}),
          sexp(al_sym("u<="), al_sym("vtotb"), int64_t{4048}),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{16}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{72}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{216}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{48}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{56}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{88}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{136}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{184}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{248})
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("msg1"),
            sexp(
              al_sym("call"),
              "rt_w2p_xf_small_msg",
              al_sym("poa"),
              al_sym("allow_small"),
              sexp(al_sym("+"), int64_t{24}, al_sym("vtotb"))
            )
          ),
          sexp(al_sym("$x13"), al_sym("msg1"), sexp(al_sym("ret"), int64_t{0}, int64_t{2})),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("mp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("msg1")))),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("msg1"), int64_t{48})),
              sexp(al_sym("i64->ptr"), al_sym("vobj")),
              al_sym("vtotb")
            ),
            sexp(
              al_sym("$x3"),
              al_sym("mp"),
              int64_t{16},
              sexp(al_sym("+"), int64_t{24}, al_sym("vtotb")),
              int64_t{24},
              sexp(al_sym("or"), al_sym("vtg"), int64_t{-9223372036854775807LL-1}),
              int64_t{32},
              al_sym("vtotb"),
              int64_t{40},
              int64_t{0}
            ),
            sexp(al_sym("ret"), al_sym("msg1"), int64_t{0})
          )
        )
      ),
      sexp(
        al_sym("$x16"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("vhdr"), int64_t{1799}), int64_t{0}),
          sexp(al_sym("u>"), al_sym("vtotb"), int64_t{4048}),
          sexp(al_sym("u<"), al_sym("vtotb"), int64_t{1048576}),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{16}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{56}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{88}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{136}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{184}),
            sexp(al_sym("=="), al_sym("vsub"), int64_t{248})
          )
        ),
        "rt_w2p_xf_pack_medium",
        al_sym("vobj"),
        al_sym("vtg"),
        al_sym("vtotb"),
        al_sym("poa")
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("=="), al_sym("vtg"), int64_t{5}),
          sexp(al_sym("=="), al_sym("vsub"), int64_t{104}),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("vhdr"), int64_t{1799}), int64_t{0}),
          sexp(al_sym("u>="), al_sym("vtotb"), int64_t{16}),
          sexp(al_sym("u<="), al_sym("vtotb"), int64_t{4048})
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("vlen"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("vobj")),
              int64_t{8}
            ),
            al_sym("fe"),
            sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("vlen"), int64_t{3}))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u<="), al_sym("fe"), al_sym("vtotb")),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("f"), int64_t{16}, al_sym("all_imm"), int64_t{1}),
              sexp(
                al_sym("while"),
                sexp(al_sym("u<"), al_sym("f"), al_sym("fe")),
                sexp(
                  al_sym("$x9"),
                  sexp(al_sym("el"), sexp(al_sym("$x6"), al_sym("vobj"), al_sym("f"))),
                  sexp(
                    al_sym("$x11"),
                    sexp(
                      al_sym("not"),
                      sexp(
                        al_sym("or"),
                        sexp(al_sym("=="), sexp(al_sym("and"), al_sym("el"), int64_t{7}), int64_t{0}),
                        sexp(
                          al_sym("and"),
                          sexp(al_sym(">="), al_sym("el"), int64_t{0}),
                          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("el"), int64_t{3}), int64_t{3})
                        )
                      )
                    ),
                    sexp(al_sym("set!"), al_sym("all_imm"), int64_t{0}),
                    sexp(al_sym("break"))
                  )
                ),
                sexp(al_sym("$x23"), al_sym("f"), int64_t{8})
              ),
              sexp(
                al_sym("$x12"),
                al_sym("all_imm"),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("msg2"),
                    sexp(
                      al_sym("call"),
                      "rt_w2p_xf_small_msg",
                      al_sym("poa"),
                      al_sym("allow_small"),
                      sexp(al_sym("+"), int64_t{24}, al_sym("vtotb"))
                    )
                  ),
                  sexp(al_sym("$x13"), al_sym("msg2"), sexp(al_sym("ret"), int64_t{0}, int64_t{2})),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("mp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("msg2")))),
                    sexp(
                      al_sym("memcpy"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("msg2"), int64_t{48})),
                      sexp(al_sym("i64->ptr"), al_sym("vobj")),
                      al_sym("vtotb")
                    ),
                    sexp(
                      al_sym("$x3"),
                      al_sym("mp"),
                      int64_t{16},
                      sexp(al_sym("+"), int64_t{24}, al_sym("vtotb")),
                      int64_t{24},
                      sexp(al_sym("or"), al_sym("vtg"), int64_t{-9223372036854775807LL-1}),
                      int64_t{32},
                      al_sym("vtotb"),
                      int64_t{40},
                      int64_t{0}
                    ),
                    sexp(al_sym("ret"), al_sym("msg2"), int64_t{0})
                  )
                )
              )
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("let"),
    sexp(sexp(al_sym("slim"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("stack-limit")))),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("slim"), int64_t{0}),
        sexp(
          al_sym("and"),
          sexp(al_sym("u<="), al_sym("slim"), int64_t{-20481}),
          sexp(
            al_sym("u>"),
            sexp(al_sym("fp-get")),
            sexp(al_sym("+"), al_sym("slim"), int64_t{20480})
          )
        )
      ),
      sexp(al_sym("tailcall"), "rt_w2p_xf_pack_graph_big", al_sym("v"), al_sym("allow_small")),
      sexp(
        al_sym("tailcall"),
        "rt_w2p_xf_pack_graph_small",
        al_sym("v"),
        al_sym("allow_small")
      )
    )
  )), sexp(
    al_sym("routine"),
    "rt_w2p_xf_pack_graph_big",
    sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("allow_small"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64"), al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("$x2"),
          al_sym("st"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{120})),
          al_sym("sbuf"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096})),
          al_sym("sht0"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{512})),
          al_sym("sht1"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8192})),
          al_sym("sref"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{256}))
        ),
        sexp(al_sym("stp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st")))
      ),
      sexp(
        al_sym("$x3"),
        al_sym("stp"),
        int64_t{0},
        al_sym("sbuf"),
        int64_t{8},
        int64_t{4096},
        int64_t{16},
        int64_t{0},
        int64_t{24},
        al_sym("sht0"),
        int64_t{32},
        int64_t{32},
        int64_t{40},
        int64_t{0},
        int64_t{48},
        int64_t{0},
        int64_t{56},
        int64_t{0},
        int64_t{64},
        int64_t{0},
        int64_t{72},
        al_sym("sref"),
        int64_t{80},
        int64_t{32},
        int64_t{88},
        int64_t{0},
        int64_t{96},
        int64_t{0},
        int64_t{104},
        al_sym("sht1"),
        int64_t{112},
        int64_t{0}
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("msg"), al_sym("i64")), sexp(al_sym("status"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_w2p_xf_pack_graph_run",
          al_sym("v"),
          al_sym("allow_small"),
          al_sym("st")
        ),
        sexp(al_sym("ret"), al_sym("msg"), al_sym("status"))
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_xf_pack_graph_small",
    sexp(sexp(al_sym("v"), al_sym("val")), sexp(al_sym("allow_small"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("i64"), al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("$x2"),
          al_sym("st"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{120})),
          al_sym("sbuf"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{1024})),
          al_sym("sht0"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{512})),
          al_sym("sref"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{256}))
        ),
        sexp(al_sym("stp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("st")))
      ),
      sexp(
        al_sym("$x3"),
        al_sym("stp"),
        int64_t{0},
        al_sym("sbuf"),
        int64_t{8},
        int64_t{1024},
        int64_t{16},
        int64_t{0},
        int64_t{24},
        al_sym("sht0"),
        int64_t{32},
        int64_t{32},
        int64_t{40},
        int64_t{0},
        int64_t{48},
        int64_t{0},
        int64_t{56},
        int64_t{0},
        int64_t{64},
        int64_t{0},
        int64_t{72},
        al_sym("sref"),
        int64_t{80},
        int64_t{32},
        int64_t{88},
        int64_t{0},
        int64_t{96},
        int64_t{0},
        int64_t{104},
        int64_t{0},
        int64_t{112},
        int64_t{0}
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("msg"), al_sym("i64")), sexp(al_sym("status"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_w2p_xf_pack_graph_run",
          al_sym("v"),
          al_sym("allow_small"),
          al_sym("st")
        ),
        sexp(al_sym("ret"), al_sym("msg"), al_sym("status"))
      )
    )
  ), sexp(al_sym("routine"), "rt_w2p_xf_pack_graph_run", sexp(
    sexp(al_sym("v"), al_sym("val")),
    sexp(al_sym("$x7"), al_sym("allow_small"), al_sym("st"))
  ), al_sym("->"), sexp(al_sym("i64"), al_sym("i64")), sexp(al_sym("attrs"), al_sym("noguard")), sexp(
    al_sym("let*"),
    sexp(sexp(al_sym("$x2"), al_sym("root"), int64_t{0}, al_sym("scan"), int64_t{0})),
    sexp(
      al_sym("call-void"),
      "rt_w2p_zero_qwords",
      sexp(al_sym("$x6"), al_sym("st"), int64_t{24}),
      int64_t{256}
    ),
    sexp(
      al_sym("set!"),
      al_sym("root"),
      sexp(
        al_sym("call"),
        "rt_w2p_xf_val",
        al_sym("st"),
        sexp(al_sym("val->i64"), al_sym("v"))
      )
    ),
    sexp(
      al_sym("while"),
      sexp(
        al_sym("and"),
        sexp(al_sym("=="), sexp(al_sym("$x6"), al_sym("st"), int64_t{48}), int64_t{0}),
        sexp(al_sym("u<"), al_sym("scan"), sexp(al_sym("$x6"), al_sym("st"), int64_t{16}))
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("next_scan"), al_sym("i64")), sexp(al_sym("field"), al_sym("i64"))),
        sexp(al_sym("call"), "rt_w2p_xf_pack_loop", al_sym("st"), al_sym("scan")),
        sexp(al_sym("set!"), al_sym("scan"), al_sym("next_scan")),
        sexp(
          al_sym("$x12"),
          al_sym("field"),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("obj_p"),
              sexp(
                al_sym("$x40"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}),
                int64_t{48},
                al_sym("scan")
              ),
              al_sym("totb"),
              sexp(al_sym("shr"), sexp(al_sym("$x6"), al_sym("obj_p"), int64_t{0}), int64_t{8})
            ),
            sexp(
              al_sym("let-mv"),
              sexp(sexp(al_sym("fs"), al_sym("i64")), sexp(al_sym("fe"), al_sym("i64"))),
              sexp(al_sym("call"), "rt_w2p_xf_fields", al_sym("obj_p")),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("f"), al_sym("field")),
                sexp(
                  al_sym("while"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("=="), sexp(al_sym("$x6"), al_sym("st"), int64_t{48}), int64_t{0}),
                    sexp(al_sym("u<"), al_sym("f"), al_sym("fe"))
                  ),
                  sexp(
                    al_sym("$x8"),
                    sexp(
                      al_sym("fa"),
                      sexp(
                        al_sym("$x40"),
                        sexp(
                          al_sym("+"),
                          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}),
                          int64_t{48}
                        ),
                        al_sym("scan"),
                        al_sym("f")
                      ),
                      al_sym("fw"),
                      sexp(al_sym("$x6"), al_sym("fa"), int64_t{0})
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym(">"), al_sym("fw"), int64_t{0}),
                        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fw"), int64_t{7}), int64_t{0}),
                        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("fw"), int64_t{3}), int64_t{3})
                      ),
                      sexp(
                        al_sym("$x9"),
                        sexp(al_sym("nw"), sexp(al_sym("call"), "rt_w2p_xf_val", al_sym("st"), al_sym("fw"))),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          sexp(
                            al_sym("i64->ptr"),
                            sexp(
                              al_sym("$x40"),
                              sexp(al_sym("+"), sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}), int64_t{48}),
                              al_sym("scan"),
                              al_sym("f")
                            )
                          ),
                          int64_t{0},
                          al_sym("nw")
                        )
                      )
                    )
                  ),
                  sexp(al_sym("$x23"), al_sym("f"), int64_t{8})
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("scan"), sexp(al_sym("+"), al_sym("scan"), al_sym("totb")))
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("and"),
        sexp(al_sym("=="), sexp(al_sym("$x6"), al_sym("st"), int64_t{48}), int64_t{0}),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("$x6"), al_sym("st"), int64_t{56}), int64_t{0}),
          sexp(al_sym("!="), sexp(al_sym("$x6"), al_sym("st"), int64_t{112}), int64_t{0})
        )
      ),
      sexp(
        al_sym("call"),
        "rt_w2p_xf_reserve",
        al_sym("st"),
        sexp(al_sym("shl"), sexp(al_sym("$x6"), al_sym("st"), int64_t{88}), int64_t{3})
      )
    ),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("status"),
        sexp(al_sym("$x6"), al_sym("st"), int64_t{48}),
        al_sym("used"),
        sexp(al_sym("$x6"), al_sym("st"), int64_t{16}),
        al_sym("nref"),
        sexp(al_sym("$x6"), al_sym("st"), int64_t{88}),
        al_sym("plen"),
        sexp(
          al_sym("+"),
          sexp(al_sym("+"), int64_t{24}, al_sym("used")),
          sexp(al_sym("shl"), al_sym("nref"), int64_t{3})
        ),
        al_sym("need"),
        sexp(al_sym("and"), sexp(al_sym("+"), al_sym("plen"), int64_t{4119}), int64_t{-4096}),
        al_sym("msg"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), al_sym("status"), int64_t{0}),
            sexp(al_sym("=="), al_sym("nref"), int64_t{0}),
            sexp(al_sym("!="), al_sym("allow_small"), int64_t{0}),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), sexp(al_sym("$x6"), al_sym("st"), int64_t{56}), int64_t{0}),
              sexp(al_sym("u<="), al_sym("plen"), int64_t{262144})
            )
          ),
          sexp(
            al_sym("call"),
            "rt_w2p_poa_alloc",
            sexp(al_sym("call"), "rt_w2p_poa_state"),
            sexp(al_sym("+"), int64_t{24}, al_sym("plen"))
          ),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("$x12"),
        al_sym("msg"),
        sexp(
          al_sym("memcpy"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("msg"), int64_t{48})),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}),
              int64_t{48}
            )
          ),
          al_sym("used")
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), al_sym("status"), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("$x6"), al_sym("st"), int64_t{56}), int64_t{0})
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("cap"), sexp(al_sym("$x6"), al_sym("st"), int64_t{8})),
            sexp(
              al_sym("set!"),
              al_sym("msg"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("st")),
              int64_t{56},
              int64_t{0}
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("keep"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
                  sexp(al_sym("and"), sexp(al_sym("+"), al_sym("need"), int64_t{16383}), int64_t{-16384}),
                  al_sym("need")
                )
              ),
              sexp(
                al_sym("$x11"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("<"), sexp(al_sym("call"), "rt_w2p_xf_blk_cls", al_sym("cap")), int64_t{0}),
                  sexp(al_sym(">="), sexp(al_sym("-"), al_sym("cap"), al_sym("keep")), int64_t{65536})
                ),
                sexp(
                  al_sym("sys-void"),
                  al_sym("munmap"),
                  sexp(al_sym("+"), al_sym("msg"), al_sym("keep")),
                  sexp(al_sym("-"), al_sym("cap"), al_sym("keep"))
                ),
                sexp(al_sym("set!"), al_sym("cap"), al_sym("keep"))
              )
            ),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("msg")),
              int64_t{0},
              int64_t{0},
              int64_t{8},
              al_sym("cap")
            )
          ),
          sexp(
            al_sym("$x13"),
            al_sym("status"),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("set!"),
                al_sym("msg"),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("!="), al_sym("allow_small"), int64_t{0}),
                    sexp(al_sym("u<="), al_sym("plen"), int64_t{232})
                  ),
                  sexp(al_sym("call"), "rt_w2p_smsg_alloc"),
                  sexp(al_sym("call"), "rt_w2p_msg_alloc", al_sym("plen"))
                )
              ),
              sexp(
                al_sym("$x13"),
                al_sym("msg"),
                sexp(al_sym("set!"), al_sym("status"), int64_t{2}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("$x11"),
                    sexp(
                      al_sym(">"),
                      al_sym("need"),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
                        int64_t{16384},
                        int64_t{4096}
                      )
                    ),
                    sexp(
                      al_sym("$x3"),
                      sexp(al_sym("i64->ptr"), al_sym("msg")),
                      int64_t{0},
                      int64_t{0},
                      int64_t{8},
                      al_sym("need")
                    )
                  ),
                  sexp(
                    al_sym("memcpy"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("msg"), int64_t{48})),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(
                        al_sym("+"),
                        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}),
                        int64_t{48}
                      )
                    ),
                    al_sym("used")
                  )
                )
              )
            )
          )
        )
      ),
      sexp(
        al_sym("$x13"),
        al_sym("status"),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("$x3"),
            sexp(al_sym("i64->ptr"), al_sym("msg")),
            int64_t{16},
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("nref"), int64_t{0}),
              sexp(al_sym("or"), al_sym("plen"), int64_t{288230376151711744LL}),
              al_sym("plen")
            ),
            int64_t{24},
            al_sym("root"),
            int64_t{32},
            al_sym("used"),
            int64_t{40},
            al_sym("nref")
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("nref"), int64_t{0}),
            sexp(
              al_sym("memcpy"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("+"), al_sym("msg"), int64_t{48}), al_sym("used"))
              ),
              sexp(al_sym("i64->ptr"), sexp(al_sym("$x6"), al_sym("st"), int64_t{72})),
              sexp(al_sym("shl"), al_sym("nref"), int64_t{3})
            )
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_w2p_xf_release_refs",
          sexp(al_sym("$x6"), al_sym("st"), int64_t{72}),
          al_sym("nref")
        )
      ),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("$x6"), al_sym("st"), int64_t{56}),
        sexp(
          al_sym("call-void"),
          "rt_w2p_xf_blk_release",
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("st")), int64_t{0}),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{8})
        )
      ),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("$x6"), al_sym("st"), int64_t{64}),
        sexp(
          al_sym("call-void"),
          "rt_w2p_xf_blk_release",
          sexp(al_sym("$x6"), al_sym("st"), int64_t{24}),
          sexp(al_sym("shl"), sexp(al_sym("$x6"), al_sym("st"), int64_t{32}), int64_t{4})
        )
      ),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("$x6"), al_sym("st"), int64_t{96}),
        sexp(
          al_sym("sys-void"),
          al_sym("munmap"),
          sexp(al_sym("$x6"), al_sym("st"), int64_t{72}),
          sexp(al_sym("shl"), sexp(al_sym("$x6"), al_sym("st"), int64_t{80}), int64_t{3})
        )
      ),
      sexp(al_sym("ret"), al_sym("msg"), al_sym("status"))
    )
  )));
}

/// Compact Wave 2 parallel transfer routines (part 7).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_7() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_w2p_xfer_pack",
    sexp(sexp(al_sym("v"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("i64"), al_sym("i64")),
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(al_sym("tailcall"), "rt_w2p_xfer_pack_opt", al_sym("v"), int64_t{0})
  ), sexp(
    al_sym("routine"),
    "rt_w2p_xfer_fail_msg",
    sexp(sexp(al_sym("status"), al_sym("i64"))),
    al_sym("val"),
    sexp(
      al_sym("$x14"),
      sexp(al_sym("=="), al_sym("status"), int64_t{4}),
      sexp(al_sym("data"), "rt_d_w2p_eb_escape")
    ),
    sexp(
      al_sym("$x14"),
      sexp(al_sym("=="), al_sym("status"), int64_t{3}),
      sexp(al_sym("data"), "rt_d_w2p_msg_xfer_big")
    ),
    sexp(
      al_sym("$x14"),
      sexp(al_sym("=="), al_sym("status"), int64_t{1}),
      sexp(al_sym("data"), "rt_d_w2p_msg_xfer_cell")
    ),
    sexp(al_sym("ret"), sexp(al_sym("data"), "rt_d_w2p_msg_xfer_bad"))
  ), sexp(
    al_sym("routine"),
    "rt_w2p_xfer_raise",
    sexp(sexp(al_sym("status"), al_sym("i64"))),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noreturn")),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("status"), int64_t{2}),
      sexp(al_sym("call-void"), "rt_gc_oom")
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("m"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w2p_xfer_fail_msg", al_sym("status"))
        )
      ),
      sexp(al_sym("tailcall"), "rt_fatal_str", al_sym("m"))
    )
  ), sexp(al_sym("routine"), "rt_w2p_xf_reloc_range", sexp(sexp(al_sym("$x7"), al_sym("dst"), al_sym("n"))), al_sym("i64"), sexp(al_sym("$x9"), sexp(
    al_sym("p"),
    al_sym("dst"),
    al_sym("end"),
    sexp(al_sym("+"), al_sym("dst"), al_sym("n")),
    al_sym("bias"),
    sexp(al_sym("xor"), al_sym("dst"), int64_t{-9223372036854775807LL-1}),
    al_sym("has_fut"),
    int64_t{0}
  ), sexp(al_sym("while"), sexp(al_sym("u<"), al_sym("p"), al_sym("end")), sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("pp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("p"))),
      sexp(
        al_sym("$x2"),
        al_sym("hdr"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), int64_t{0}),
        al_sym("sub"),
        sexp(al_sym("and"), al_sym("hdr"), int64_t{248}),
        al_sym("totb"),
        sexp(al_sym("shr"), al_sym("hdr"), int64_t{8})
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("sub"), int64_t{8}),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("w0"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), int64_t{8}),
          al_sym("w1"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), int64_t{16})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<"), al_sym("w0"), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w0"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("pp"),
            int64_t{8},
            sexp(al_sym("+"), al_sym("w0"), al_sym("bias"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<"), al_sym("w1"), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w1"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("pp"),
            int64_t{16},
            sexp(al_sym("+"), al_sym("w1"), al_sym("bias"))
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("sub"), int64_t{16}),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("sub"), int64_t{104}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("fe0"),
              sexp(
                al_sym("+"),
                int64_t{16},
                sexp(
                  al_sym("shl"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), int64_t{8}),
                  int64_t{3}
                )
              ),
              al_sym("fe"),
              sexp(
                al_sym("if"),
                sexp(al_sym("u>"), al_sym("fe0"), al_sym("totb")),
                al_sym("totb"),
                al_sym("fe0")
              ),
              al_sym("f"),
              int64_t{16}
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("u<"), al_sym("f"), al_sym("fe")),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("w"), sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), al_sym("f"))),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("<"), al_sym("w"), int64_t{0}),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{0})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("pp"),
                    al_sym("f"),
                    sexp(al_sym("+"), al_sym("w"), al_sym("bias"))
                  )
                )
              ),
              sexp(al_sym("$x23"), al_sym("f"), int64_t{8})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("sub"), int64_t{232}),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("f"), int64_t{16}),
              sexp(
                al_sym("while"),
                sexp(al_sym("u<"), al_sym("f"), al_sym("totb")),
                sexp(
                  al_sym("$x9"),
                  sexp(al_sym("w"), sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), al_sym("f"))),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("<"), al_sym("w"), int64_t{0}),
                      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{0})
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      al_sym("pp"),
                      al_sym("f"),
                      sexp(al_sym("+"), al_sym("w"), al_sym("bias"))
                    )
                  )
                ),
                sexp(al_sym("$x23"), al_sym("f"), int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("sub"), int64_t{168}),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("w"), sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), int64_t{16})),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("<"), al_sym("w"), int64_t{0}),
                    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{0})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("pp"),
                    int64_t{16},
                    sexp(al_sym("+"), al_sym("w"), al_sym("bias"))
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("sub"), int64_t{32}),
                sexp(
                  al_sym("$x9"),
                  sexp(al_sym("f"), int64_t{32}),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym("u<"), al_sym("f"), al_sym("totb")),
                    sexp(
                      al_sym("$x9"),
                      sexp(al_sym("w"), sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), al_sym("f"))),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("and"),
                          sexp(al_sym("<"), al_sym("w"), int64_t{0}),
                          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{0})
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          al_sym("pp"),
                          al_sym("f"),
                          sexp(al_sym("+"), al_sym("w"), al_sym("bias"))
                        )
                      )
                    ),
                    sexp(al_sym("$x23"), al_sym("f"), int64_t{8})
                  )
                ),
                sexp(
                  al_sym("$x11"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{24}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{40}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{64}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{120}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{152}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{176}),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{200})
                  ),
                  sexp(
                    al_sym("$x9"),
                    sexp(al_sym("w"), sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), int64_t{8})),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym("<"), al_sym("w"), int64_t{0}),
                        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{0})
                      ),
                      sexp(
                        al_sym("store"),
                        al_sym("i64"),
                        al_sym("pp"),
                        int64_t{8},
                        sexp(al_sym("+"), al_sym("w"), al_sym("bias"))
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("sub"), int64_t{176}),
                    sexp(
                      al_sym("$x9"),
                      sexp(al_sym("pend"), sexp(al_sym("load"), al_sym("i64"), al_sym("pp"), int64_t{16})),
                      sexp(
                        al_sym("$x15"),
                        sexp(
                          al_sym("and"),
                          sexp(al_sym("!="), al_sym("pend"), int64_t{0}),
                          sexp(al_sym("!="), al_sym("pend"), int64_t{1}),
                          sexp(al_sym("!="), al_sym("pend"), int64_t{2})
                        ),
                        al_sym("has_fut"),
                        int64_t{1}
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    ),
    sexp(al_sym("$x23"), al_sym("p"), al_sym("totb"))
  )), sexp(al_sym("ret"), al_sym("has_fut")))), sexp(
    al_sym("routine"),
    "rt_w2p_xf_leaf_sum",
    sexp(sexp(al_sym("$x7"), al_sym("refs"), al_sym("nref"))),
    al_sym("i64"),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("sum"), int64_t{0}, al_sym("i"), int64_t{0}),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("nref")),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("r"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("refs")),
              al_sym("i"),
              int64_t{8},
              int64_t{0}
            ),
            al_sym("rk"),
            sexp(al_sym("and"), al_sym("r"), int64_t{7})
          ),
          sexp(
            al_sym("$x15"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("rk"), int64_t{1}),
              sexp(al_sym("=="), al_sym("rk"), int64_t{3})
            ),
            al_sym("sum"),
            sexp(
              al_sym("+"),
              al_sym("sum"),
              sexp(
                al_sym("shr"),
                sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("r"), al_sym("rk")), int64_t{16}),
                int64_t{8}
              )
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(al_sym("ret"), al_sym("sum"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_xf_leaf_rebase",
    sexp(sexp(al_sym("$x7"), al_sym("w"), al_sym("refs"), al_sym("nref"), al_sym("start"))),
    al_sym("i64"),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("tg"), al_sym("i64"), sexp(al_sym("and"), al_sym("w"), int64_t{7}))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<="), al_sym("w"), int64_t{0}),
          sexp(
            al_sym("not"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("tg"), int64_t{2}),
              sexp(al_sym("=="), al_sym("tg"), int64_t{5})
            )
          )
        ),
        sexp(al_sym("ret"), al_sym("w"))
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("obj"),
          sexp(al_sym("-"), al_sym("w"), al_sym("tg")),
          al_sym("hdr"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), sexp(al_sym("and"), al_sym("hdr"), int64_t{4}), int64_t{0}),
            sexp(
              al_sym("not"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("tg"), int64_t{2}),
                sexp(al_sym("=="), sexp(al_sym("and"), al_sym("hdr"), int64_t{248}), int64_t{144})
              )
            )
          ),
          sexp(al_sym("ret"), al_sym("w"))
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("i"), int64_t{0}, al_sym("p"), al_sym("start")),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("nref")),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("r"),
                sexp(
                  al_sym("loadx"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("refs")),
                  al_sym("i"),
                  int64_t{8},
                  int64_t{0}
                ),
                al_sym("rk"),
                sexp(al_sym("and"), al_sym("r"), int64_t{7})
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("=="), al_sym("rk"), int64_t{1}),
                  sexp(al_sym("=="), al_sym("rk"), int64_t{3})
                ),
                sexp(
                  al_sym("$x9"),
                  sexp(al_sym("m"), sexp(al_sym("-"), al_sym("r"), al_sym("rk"))),
                  sexp(
                    al_sym("$x14"),
                    sexp(al_sym("=="), sexp(al_sym("+"), al_sym("m"), int64_t{16}), al_sym("obj")),
                    sexp(al_sym("or"), al_sym("p"), al_sym("tg"))
                  ),
                  sexp(
                    al_sym("$x23"),
                    al_sym("p"),
                    sexp(
                      al_sym("shr"),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("m")), int64_t{16}),
                      int64_t{8}
                    )
                  )
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        )
      ),
      sexp(al_sym("ret"), al_sym("w"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_xf_leaf_copy",
    sexp(sexp(al_sym("$x7"), al_sym("dst"), al_sym("n"), al_sym("refs"), al_sym("nref"))),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("end"),
        sexp(al_sym("+"), al_sym("dst"), al_sym("n")),
        al_sym("p"),
        al_sym("end"),
        al_sym("i"),
        int64_t{0}
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("nref")),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("r"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("refs")),
              al_sym("i"),
              int64_t{8},
              int64_t{0}
            ),
            al_sym("rk"),
            sexp(al_sym("and"), al_sym("r"), int64_t{7})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("rk"), int64_t{1}),
              sexp(al_sym("=="), al_sym("rk"), int64_t{3})
            ),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("obj"),
                sexp(al_sym("+"), sexp(al_sym("-"), al_sym("r"), al_sym("rk")), int64_t{16}),
                al_sym("hdr"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{0}),
                al_sym("sz"),
                sexp(al_sym("shr"), al_sym("hdr"), int64_t{8})
              ),
              sexp(
                al_sym("memcpy"),
                sexp(al_sym("i64->ptr"), al_sym("p")),
                sexp(al_sym("i64->ptr"), al_sym("obj")),
                al_sym("sz")
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("p")),
                int64_t{0},
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("rk"), int64_t{1}),
                  sexp(al_sym("or"), sexp(al_sym("and"), al_sym("hdr"), int64_t{-249}), int64_t{16}),
                  sexp(al_sym("and"), al_sym("hdr"), int64_t{-5})
                )
              ),
              sexp(al_sym("$x23"), al_sym("p"), al_sym("sz"))
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(al_sym("set!"), al_sym("p"), al_sym("dst")),
      sexp(
        al_sym("while"),
        sexp(al_sym("u<"), al_sym("p"), al_sym("end")),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("fs"), al_sym("i64")), sexp(al_sym("fe"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_w2p_xf_fields", al_sym("p")),
          sexp(
            al_sym("while"),
            sexp(al_sym("u<"), al_sym("fs"), al_sym("fe")),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("slot"),
                sexp(al_sym("+"), al_sym("p"), al_sym("fs")),
                al_sym("w"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("slot")),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("slot")),
                int64_t{0},
                sexp(
                  al_sym("call"),
                  "rt_w2p_xf_leaf_rebase",
                  al_sym("w"),
                  al_sym("refs"),
                  al_sym("nref"),
                  al_sym("end")
                )
              )
            ),
            sexp(al_sym("$x23"), al_sym("fs"), int64_t{8})
          )
        ),
        sexp(
          al_sym("$x23"),
          al_sym("p"),
          sexp(
            al_sym("shr"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("p")), int64_t{0}),
            int64_t{8}
          )
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_xfer_unpack",
    sexp(sexp(al_sym("msg"), al_sym("i64"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("msg"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_gc_oom"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("mp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("msg"))),
        sexp(
          al_sym("nref"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("mp"), int64_t{40})
        )
      ),
      sexp(
        al_sym("$x12"),
        al_sym("nref"),
        sexp(al_sym("tailcall"), "rt_w2p_xfer_unpack_refs", al_sym("msg"))
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("root"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("mp"), int64_t{24}),
          al_sym("n"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("mp"), int64_t{32})
        ),
        sexp(
          al_sym("$x14"),
          sexp(al_sym("=="), al_sym("n"), int64_t{0}),
          sexp(al_sym("i64->val"), al_sym("root"))
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("dst"), sexp(al_sym("call"), "rt_alloc", al_sym("n"))),
          sexp(
            al_sym("memcpy"),
            sexp(al_sym("i64->ptr"), al_sym("dst")),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("msg"), int64_t{48})),
            al_sym("n")
          ),
          sexp(al_sym("call"), "rt_w2p_xf_reloc_range", al_sym("dst"), al_sym("n")),
          sexp(
            al_sym("$x14"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<"), al_sym("root"), int64_t{0}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("root"), int64_t{7}), int64_t{0})
            ),
            sexp(
              al_sym("i64->val"),
              sexp(
                al_sym("+"),
                al_sym("root"),
                sexp(al_sym("xor"), al_sym("dst"), int64_t{-9223372036854775807LL-1})
              )
            )
          ),
          sexp(al_sym("ret"), sexp(al_sym("i64->val"), al_sym("root")))
        )
      )
    )
  ));
}

/// Compact Wave 2 parallel transfer routines (part 8).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_g_8() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_xfer_unpack_refs",
      sexp(sexp(al_sym("msg"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("mp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("msg"))),
          sexp(
            al_sym("$x2"),
            al_sym("root"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("mp"), int64_t{24}),
            al_sym("n"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("mp"), int64_t{32}),
            al_sym("nref"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("mp"), int64_t{40}),
            al_sym("refs"),
            sexp(al_sym("+"), sexp(al_sym("+"), al_sym("msg"), int64_t{48}), al_sym("n")),
            al_sym("sb"),
            sexp(al_sym("tc-load"), al_sym("sandbox"))
          ),
          sexp(
            al_sym("capped"),
            al_sym("b1"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("sb"), int64_t{1}),
              sexp(al_sym("=="), al_sym("sb"), int64_t{2}),
              sexp(al_sym(">"), sexp(al_sym("call"), "rt_w1s_max_heap_cap"), int64_t{0})
            )
          ),
          sexp(
            al_sym("$x2"),
            al_sym("extra"),
            sexp(
              al_sym("if"),
              sexp(al_sym("and"), al_sym("capped"), sexp(al_sym(">"), al_sym("nref"), int64_t{0})),
              sexp(al_sym("call"), "rt_w2p_xf_leaf_sum", al_sym("refs"), al_sym("nref")),
              int64_t{0}
            ),
            al_sym("i"),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">"), al_sym("nref"), int64_t{0}),
            sexp(al_sym("not"), al_sym("capped"))
          ),
          sexp(al_sym("call-void"), "rt_w2p_hold_gc_pressure")
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("total"),
            sexp(al_sym("+"), al_sym("n"), al_sym("extra")),
            al_sym("dst"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("total"), int64_t{0}),
              int64_t{0},
              sexp(al_sym("call"), "rt_alloc", al_sym("total"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("n"), int64_t{0}),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), al_sym("dst")),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("msg"), int64_t{48})),
              al_sym("n")
            )
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym(">"), al_sym("extra"), int64_t{0}),
            sexp(
              al_sym("call-void"),
              "rt_w2p_xf_leaf_copy",
              al_sym("dst"),
              al_sym("n"),
              al_sym("refs"),
              al_sym("nref")
            ),
            sexp(
              al_sym("set!"),
              al_sym("root"),
              sexp(
                al_sym("call"),
                "rt_w2p_xf_leaf_rebase",
                al_sym("root"),
                al_sym("refs"),
                al_sym("nref"),
                sexp(al_sym("+"), al_sym("dst"), al_sym("n"))
              )
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("nref")),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("e"),
                sexp(
                  al_sym("loadx"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("refs")),
                  al_sym("i"),
                  int64_t{8},
                  int64_t{0}
                ),
                al_sym("k"),
                sexp(al_sym("and"), al_sym("e"), int64_t{7})
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("not"), al_sym("capped")),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("k"), int64_t{1}),
                    sexp(al_sym("=="), al_sym("k"), int64_t{3})
                  )
                ),
                sexp(
                  al_sym("$x13"),
                  sexp(
                    al_sym("call"),
                    "rt_w2p_sbin_register",
                    sexp(al_sym("-"), al_sym("e"), al_sym("k"))
                  ),
                  sexp(al_sym("call-void"), "rt_gc_oom")
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(
            al_sym("$x14"),
            sexp(al_sym("=="), al_sym("n"), int64_t{0}),
            sexp(al_sym("i64->val"), al_sym("root"))
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("call"), "rt_w2p_xf_reloc_range", al_sym("dst"), al_sym("n")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("p"),
                al_sym("dst"),
                al_sym("end"),
                sexp(al_sym("+"), al_sym("dst"), al_sym("n"))
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("u<"), al_sym("p"), al_sym("end")),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("hdr"),
                      al_sym("i64"),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("p")), int64_t{0})
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), sexp(al_sym("and"), al_sym("hdr"), int64_t{248}), int64_t{176}),
                    sexp(
                      al_sym("$x9"),
                      sexp(
                        al_sym("pend"),
                        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("p")), int64_t{16})
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("and"),
                          sexp(al_sym("!="), al_sym("pend"), int64_t{0}),
                          sexp(al_sym("!="), al_sym("pend"), int64_t{1}),
                          sexp(al_sym("!="), al_sym("pend"), int64_t{2})
                        ),
                        sexp(
                          al_sym("$x13"),
                          sexp(al_sym("call"), "rt_w1s_fut_weak_reg", al_sym("p"), al_sym("pend"), int64_t{0}),
                          sexp(al_sym("call-void"), "rt_gc_oom"),
                          sexp(
                            al_sym("xadd"),
                            al_sym("i64"),
                            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("pend"), int64_t{56})),
                            int64_t{0},
                            int64_t{1}
                          )
                        )
                      )
                    )
                  ),
                  sexp(al_sym("$x23"), al_sym("p"), sexp(al_sym("shr"), al_sym("hdr"), int64_t{8}))
                )
              )
            )
          ),
          sexp(
            al_sym("$x14"),
            sexp(
              al_sym("and"),
              sexp(al_sym("<"), al_sym("root"), int64_t{0}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("root"), int64_t{7}), int64_t{0})
            ),
            sexp(
              al_sym("i64->val"),
              sexp(
                al_sym("+"),
                al_sym("root"),
                sexp(al_sym("xor"), al_sym("dst"), int64_t{-9223372036854775807LL-1})
              )
            )
          ),
          sexp(al_sym("ret"), sexp(al_sym("i64->val"), al_sym("root")))
        )
      )
    )
  );
}

/// Compact Wave 2 parallel TCP/socket routines (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_1() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_env_get",
      sexp(sexp(al_sym("$x7"), al_sym("key_ptr"), al_sym("key_len"))),
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("ep"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_cli_envp")),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("ep"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0}, int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("ent"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ep")), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("ent"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{0}, int64_t{0})
            ),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("match"), int64_t{1}, al_sym("i"), int64_t{0}),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("i"), al_sym("key_len")),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("ce"),
                    sexp(al_sym("$x5"), sexp(al_sym("i64->ptr"), al_sym("ent")), al_sym("i")),
                    al_sym("ck"),
                    sexp(al_sym("$x5"), sexp(al_sym("i64->ptr"), al_sym("key_ptr")), al_sym("i"))
                  ),
                  sexp(
                    al_sym("$x11"),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("=="), al_sym("ce"), int64_t{0}),
                      sexp(al_sym("!="), al_sym("ce"), al_sym("ck"))
                    ),
                    sexp(al_sym("set!"), al_sym("match"), int64_t{0}),
                    sexp(al_sym("break"))
                  )
                ),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              ),
              sexp(
                al_sym("$x12"),
                al_sym("match"),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("vptr"),
                    sexp(al_sym("+"), al_sym("ent"), al_sym("key_len")),
                    al_sym("vlen"),
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(
                      al_sym("!="),
                      sexp(al_sym("$x5"), sexp(al_sym("i64->ptr"), al_sym("vptr")), al_sym("vlen")),
                      int64_t{0}
                    ),
                    sexp(al_sym("$x23"), al_sym("vlen"), int64_t{1})
                  ),
                  sexp(al_sym("ret"), al_sym("vptr"), al_sym("vlen"))
                )
              )
            )
          ),
          sexp(al_sym("$x23"), al_sym("ep"), int64_t{8})
        ),
        sexp(al_sym("ret"), int64_t{0}, int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_cookie_get",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("vp"), al_sym("i64")), sexp(al_sym("vl"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_w2p_env_get",
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_env_cookie")),
          int64_t{18}
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("vp"), int64_t{0}),
            sexp(al_sym("<"), al_sym("vl"), int64_t{16}),
            sexp(al_sym(">"), al_sym("vl"), int64_t{256})
          ),
          sexp(al_sym("ret"), int64_t{0}, int64_t{0})
        ),
        sexp(al_sym("ret"), al_sym("vp"), al_sym("vl"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_parse_ipv4",
      sexp(sexp(al_sym("$x7"), al_sym("s_ptr"), al_sym("slen"))),
      al_sym("i64"),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("slen"), int64_t{9}),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("lc"),
            sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_localhost")),
            al_sym("eq_p"),
            int64_t{1},
            al_sym("k"),
            int64_t{0}
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), int64_t{9}),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                    al_sym("k")
                  )
                ),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("lc")), al_sym("k"))
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("set!"), al_sym("eq_p"), int64_t{0}),
                sexp(al_sym("break"))
              )
            ),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          ),
          sexp(al_sym("$x14"), sexp(al_sym("!="), al_sym("eq_p"), int64_t{0}), int64_t{16777343})
        )
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("out"),
          int64_t{0},
          al_sym("shift"),
          int64_t{0},
          al_sym("pos"),
          int64_t{0},
          al_sym("oct"),
          int64_t{0}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("oct"), int64_t{4}),
          sexp(
            al_sym("if"),
            sexp(al_sym(">="), al_sym("pos"), al_sym("slen")),
            sexp(al_sym("ret"), int64_t{-1})
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("d0"),
              sexp(
                al_sym("-"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                    al_sym("pos")
                  )
                ),
                int64_t{48}
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("d0"), int64_t{0}),
                sexp(al_sym(">"), al_sym("d0"), int64_t{9})
              ),
              sexp(al_sym("ret"), int64_t{-1})
            ),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("val_o"), al_sym("d0")),
              sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1})),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("pos"), al_sym("slen")),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("d"),
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                          al_sym("pos")
                        )
                      ),
                      int64_t{48}
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("<"), al_sym("d"), int64_t{0}),
                      sexp(al_sym(">"), al_sym("d"), int64_t{9})
                    ),
                    sexp(al_sym("break"))
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("val_o"),
                    sexp(al_sym("$x22"), al_sym("val_o"), int64_t{10}, al_sym("d"))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), al_sym("val_o"), int64_t{255}),
                    sexp(al_sym("ret"), int64_t{-1})
                  ),
                  sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1}))
                )
              ),
              sexp(
                al_sym("set!"),
                al_sym("out"),
                sexp(al_sym("$x20"), al_sym("out"), al_sym("val_o"), al_sym("shift"))
              ),
              sexp(al_sym("$x23"), al_sym("shift"), int64_t{8}),
              sexp(al_sym("set!"), al_sym("oct"), sexp(al_sym("+"), al_sym("oct"), int64_t{1})),
              sexp(
                al_sym("$x11"),
                sexp(al_sym("<"), al_sym("oct"), int64_t{4}),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym(">="), al_sym("pos"), al_sym("slen")),
                    sexp(
                      al_sym("!="),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(al_sym("i64->ptr"), al_sym("s_ptr")),
                          al_sym("pos")
                        )
                      ),
                      int64_t{46}
                    )
                  ),
                  sexp(al_sym("ret"), int64_t{-1})
                ),
                sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), int64_t{1}))
              )
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("pos"), al_sym("slen")),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(al_sym("ret"), al_sym("out"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_bind_addr",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("vp"), al_sym("i64")), sexp(al_sym("vl"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_w2p_env_get",
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_env_bind")),
          int64_t{16}
        ),
        sexp(
          al_sym("$x14"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("vp"), int64_t{0}),
            sexp(al_sym("=="), al_sym("vl"), int64_t{0})
          ),
          int64_t{16777343}
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("ip"),
            sexp(al_sym("call"), "rt_w2p_parse_ipv4", al_sym("vp"), al_sym("vl"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("ip"), int64_t{0}),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_bind"))
          ),
          sexp(al_sym("ret"), al_sym("ip"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_hmac_sha256_raw",
      sexp(
        sexp(
          al_sym("$x7"),
          al_sym("k_ptr"),
          al_sym("k_len"),
          al_sym("m_ptr"),
          al_sym("m_len"),
          al_sym("out32")
        )
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("tailcall"),
        "rt_hmac_sha256_raw",
        al_sym("k_ptr"),
        al_sym("k_len"),
        al_sym("m_ptr"),
        al_sym("m_len"),
        al_sym("out32")
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_mac",
      sexp(
        sexp(
          al_sym("$x7"),
          al_sym("lbl8_ptr"),
          al_sym("n1_ptr"),
          al_sym("n2_ptr"),
          al_sym("out32")
        )
      ),
      al_sym("i64"),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("ck_p"), al_sym("i64")), sexp(al_sym("ck_l"), al_sym("i64"))),
        sexp(al_sym("call"), "rt_w2p_cookie_get"),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("ck_p"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("buf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{72}))),
          sexp(
            al_sym("memcpy"),
            al_sym("buf"),
            sexp(al_sym("i64->ptr"), al_sym("lbl8_ptr")),
            int64_t{8}
          ),
          sexp(
            al_sym("memcpy"),
            sexp(al_sym("ptr+"), al_sym("buf"), int64_t{8}),
            sexp(al_sym("i64->ptr"), al_sym("n1_ptr")),
            int64_t{32}
          ),
          sexp(
            al_sym("memcpy"),
            sexp(al_sym("ptr+"), al_sym("buf"), int64_t{40}),
            sexp(al_sym("i64->ptr"), al_sym("n2_ptr")),
            int64_t{32}
          ),
          sexp(
            al_sym("call-void"),
            "rt_w2p_hmac_sha256_raw",
            al_sym("ck_p"),
            al_sym("ck_l"),
            sexp(al_sym("ptr->i64"), al_sym("buf")),
            int64_t{72},
            al_sym("out32")
          ),
          sexp(al_sym("ret"), int64_t{1})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_ct_eq",
      sexp(sexp(al_sym("$x7"), al_sym("a"), al_sym("b"), al_sym("n"))),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("acc"), int64_t{0}, al_sym("i"), int64_t{0}),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("n")),
          sexp(
            al_sym("set!"),
            al_sym("acc"),
            sexp(
              al_sym("or"),
              al_sym("acc"),
              sexp(
                al_sym("xor"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("a")), al_sym("i"))
                ),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("b")), al_sym("i"))
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("acc"), int64_t{0}),
            int64_t{1},
            int64_t{0}
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_hs_reg",
      sexp(sexp(al_sym("fd"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("slots"),
          sexp(al_sym("sym-addr"), "rt_hs_slots"),
          al_sym("v"),
          sexp(al_sym("+"), al_sym("fd"), int64_t{1}),
          al_sym("e_bit"),
          sexp(al_sym("shl"), int64_t{1}, int64_t{40})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("i"), al_sym("i64"), int64_t{0})),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), int64_t{32}),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("sp"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("+"), al_sym("slots"), sexp(al_sym("shl"), al_sym("i"), int64_t{3}))
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0}),
                    int64_t{0}
                  ),
                  sexp(
                    al_sym("let-mv"),
                    sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                    sexp(al_sym("cas"), al_sym("i64"), al_sym("sp"), int64_t{0}, int64_t{0}, al_sym("v")),
                    sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("ret"), int64_t{1}))
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("start"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("xadd"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_hs_next")),
                  int64_t{0},
                  int64_t{1}
                ),
                int64_t{31}
              ),
              al_sym("d"),
              int64_t{0},
              al_sym("ev_done"),
              int64_t{0}
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("d"), int64_t{32}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("idx"),
                    al_sym("i64"),
                    sexp(al_sym("and"), sexp(al_sym("+"), al_sym("start"), al_sym("d")), int64_t{31})
                  ),
                  sexp(
                    al_sym("sp"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("+"), al_sym("slots"), sexp(al_sym("shl"), al_sym("idx"), int64_t{3}))
                    )
                  ),
                  sexp(
                    al_sym("cur"),
                    al_sym("i64"),
                    sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0})
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
                    sexp(al_sym("u<"), al_sym("cur"), al_sym("e_bit"))
                  ),
                  sexp(
                    al_sym("let-mv"),
                    sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                    sexp(
                      al_sym("cas"),
                      al_sym("i64"),
                      al_sym("sp"),
                      int64_t{0},
                      al_sym("cur"),
                      sexp(al_sym("or"), al_sym("cur"), al_sym("e_bit"))
                    ),
                    sexp(
                      al_sym("$x11"),
                      al_sym("ok"),
                      sexp(
                        al_sym("sys-void"),
                        al_sym("shutdown"),
                        sexp(al_sym("-"), al_sym("cur"), int64_t{1}),
                        int64_t{2}
                      ),
                      sexp(
                        al_sym("store-rel"),
                        al_sym("i64"),
                        al_sym("sp"),
                        int64_t{0},
                        sexp(al_sym("or"), al_sym("cur"), sexp(al_sym("shl"), int64_t{1}, int64_t{41}))
                      ),
                      sexp(
                        al_sym("$x9"),
                        sexp(al_sym("wt"), int64_t{0}),
                        sexp(
                          al_sym("while"),
                          sexp(
                            al_sym("and"),
                            sexp(al_sym("<"), al_sym("wt"), int64_t{100000}),
                            sexp(
                              al_sym("!="),
                              sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0}),
                              int64_t{0}
                            )
                          ),
                          sexp(al_sym("sys-void"), al_sym("sched_yield")),
                          sexp(al_sym("$x23"), al_sym("wt"), int64_t{1})
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("=="),
                          sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0}),
                          int64_t{0}
                        ),
                        sexp(
                          al_sym("let-mv"),
                          sexp(sexp(al_sym("o2"), al_sym("i64")), sexp(al_sym("ok2"), al_sym("b1"))),
                          sexp(al_sym("cas"), al_sym("i64"), al_sym("sp"), int64_t{0}, int64_t{0}, al_sym("v")),
                          sexp(al_sym("if"), al_sym("ok2"), sexp(al_sym("ret"), int64_t{1}))
                        )
                      ),
                      sexp(al_sym("set!"), al_sym("ev_done"), int64_t{1}),
                      sexp(al_sym("break"))
                    )
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("+"), al_sym("d"), int64_t{1}))
            ),
            sexp(al_sym("$x13"), al_sym("ev_done"), sexp(al_sym("ret"), int64_t{0}))
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    )
  );
}

/// Compact Wave 2 parallel TCP/socket routines (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_2() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_hs_rel",
      sexp(sexp(al_sym("fd"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("slots"),
          sexp(al_sym("sym-addr"), "rt_hs_slots"),
          al_sym("v"),
          sexp(al_sym("+"), al_sym("fd"), int64_t{1}),
          al_sym("e_bit"),
          sexp(al_sym("shl"), int64_t{1}, int64_t{40}),
          al_sym("d_bit"),
          sexp(al_sym("shl"), int64_t{1}, int64_t{41}),
          al_sym("i"),
          int64_t{0}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), int64_t{32}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("sp"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), al_sym("slots"), sexp(al_sym("shl"), al_sym("i"), int64_t{3}))
                )
              ),
              sexp(
                al_sym("cur"),
                al_sym("i64"),
                sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("cur"), al_sym("v")),
                sexp(al_sym("=="), al_sym("cur"), sexp(al_sym("or"), al_sym("v"), al_sym("e_bit"))),
                sexp(al_sym("=="), al_sym("cur"), sexp(al_sym("or"), al_sym("v"), al_sym("d_bit")))
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("=="), int64_t{1}, int64_t{1}),
                sexp(
                  al_sym("set!"),
                  al_sym("cur"),
                  sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0})
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("cur"), al_sym("v")),
                  sexp(
                    al_sym("let-mv"),
                    sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                    sexp(al_sym("cas"), al_sym("i64"), al_sym("sp"), int64_t{0}, al_sym("v"), int64_t{0}),
                    sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("ret"), int64_t{1}))
                  )
                ),
                sexp(
                  al_sym("$x12"),
                  sexp(al_sym("and"), al_sym("cur"), al_sym("e_bit")),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("sys-void"), al_sym("sched_yield")),
                    sexp(al_sym("continue"))
                  )
                ),
                sexp(
                  al_sym("$x12"),
                  sexp(al_sym("and"), al_sym("cur"), al_sym("d_bit")),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("store-rel"), al_sym("i64"), al_sym("sp"), int64_t{0}, int64_t{0}),
                    sexp(al_sym("ret"), int64_t{0})
                  )
                ),
                sexp(al_sym("ret"), int64_t{0})
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_cpend_claim",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("tbl"),
          sexp(al_sym("sym-addr"), "rt_conn_pend"),
          al_sym("s0"),
          sexp(
            al_sym("and"),
            sexp(
              al_sym("xadd"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_cpend_next")),
              int64_t{0},
              int64_t{1}
            ),
            int64_t{255}
          ),
          al_sym("idx"),
          sexp(al_sym("$x13"), al_sym("s0"), int64_t{1}, al_sym("s0")),
          al_sym("d"),
          int64_t{0}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("d"), int64_t{255}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("sp"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), al_sym("tbl"), sexp(al_sym("shl"), al_sym("idx"), int64_t{3}))
                )
              ),
              sexp(
                al_sym("cur"),
                al_sym("i64"),
                sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0})
              )
            ),
            sexp(
              al_sym("$x13"),
              sexp(al_sym("$x21"), al_sym("cur"), int64_t{62}, int64_t{1}),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("ng"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("cur"), int64_t{48}), int64_t{1}),
                    int64_t{8191}
                  ),
                  al_sym("nv"),
                  sexp(
                    al_sym("$x28"),
                    al_sym("ng"),
                    int64_t{48},
                    sexp(al_sym("shl"), int64_t{1}, int64_t{62})
                  )
                ),
                sexp(
                  al_sym("let-mv"),
                  sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                  sexp(
                    al_sym("cas"),
                    al_sym("i64"),
                    al_sym("sp"),
                    int64_t{0},
                    al_sym("cur"),
                    al_sym("nv")
                  ),
                  sexp(
                    al_sym("$x14"),
                    al_sym("ok"),
                    sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("ng"), int64_t{8}), al_sym("idx"))
                  )
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("idx"), sexp(al_sym("+"), al_sym("idx"), int64_t{1})),
          sexp(
            al_sym("$x15"),
            sexp(al_sym(">="), al_sym("idx"), int64_t{256}),
            al_sym("idx"),
            int64_t{1}
          ),
          sexp(al_sym("set!"), al_sym("d"), sexp(al_sym("+"), al_sym("d"), int64_t{1}))
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_read_exact",
      sexp(sexp(al_sym("$x7"), al_sym("fd"), al_sym("buf"), al_sym("n"))),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("off"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("pfd"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8})),
          sexp(al_sym("ts"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(
            al_sym("$x2"),
            al_sym("apfd"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
            al_sym("ats"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("off"), al_sym("n")),
          sexp(
            al_sym("impl"),
            sexp(al_sym("static"), sexp(al_sym("progn"))),
            sexp(
              al_sym("linux"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("!="),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_lib_stopping")),
                    int64_t{0}
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("ret"), int64_t{0})
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                al_sym("pfd"),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("fd"))
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("pfd"),
                int64_t{4},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{1})
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("pfd"),
                int64_t{6},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
              ),
              sexp(
                al_sym("$x3"),
                al_sym("ts"),
                int64_t{0},
                int64_t{0},
                int64_t{8},
                int64_t{100000000}
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("prc"),
                    al_sym("i64"),
                    sexp(
                      al_sym("sys"),
                      al_sym("ppoll"),
                      sexp(al_sym("ptr->i64"), al_sym("pfd")),
                      int64_t{1},
                      sexp(al_sym("ptr->i64"), al_sym("ts")),
                      int64_t{0},
                      int64_t{8}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("prc"), int64_t{0}),
                    sexp(al_sym("=="), al_sym("prc"), int64_t{-4})
                  ),
                  sexp(al_sym("continue"))
                )
              )
            ),
            sexp(
              al_sym("android"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("!="),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_lib_stopping")),
                    int64_t{0}
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("ret"), int64_t{0})
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                al_sym("pfd"),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("fd"))
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("pfd"),
                int64_t{4},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{1})
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                al_sym("pfd"),
                int64_t{6},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
              ),
              sexp(
                al_sym("$x3"),
                al_sym("ts"),
                int64_t{0},
                int64_t{0},
                int64_t{8},
                int64_t{100000000}
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("prc"),
                    al_sym("i64"),
                    sexp(
                      al_sym("sys"),
                      al_sym("ppoll"),
                      sexp(al_sym("ptr->i64"), al_sym("pfd")),
                      int64_t{1},
                      sexp(al_sym("ptr->i64"), al_sym("ts")),
                      int64_t{0},
                      int64_t{8}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("prc"), int64_t{0}),
                    sexp(al_sym("=="), al_sym("prc"), int64_t{-4})
                  ),
                  sexp(al_sym("continue"))
                )
              )
            ),
            sexp(
              al_sym("apple"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("!="),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_lib_stopping")),
                    int64_t{0}
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("ret"), int64_t{0})
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("apfd")),
                int64_t{0},
                sexp(al_sym("trunc"), al_sym("i32"), al_sym("fd"))
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                sexp(al_sym("i64->ptr"), al_sym("apfd")),
                int64_t{4},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{1})
              ),
              sexp(
                al_sym("store"),
                al_sym("i16"),
                sexp(al_sym("i64->ptr"), al_sym("apfd")),
                int64_t{6},
                sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
              ),
              sexp(
                al_sym("$x3"),
                sexp(al_sym("i64->ptr"), al_sym("ats")),
                int64_t{0},
                int64_t{0},
                int64_t{8},
                int64_t{100000000}
              ),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("prc"),
                  sexp(
                    al_sym("sys"),
                    al_sym("ppoll"),
                    al_sym("apfd"),
                    int64_t{1},
                    al_sym("ats"),
                    int64_t{0},
                    int64_t{8}
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("prc"), int64_t{0}),
                    sexp(al_sym("=="), al_sym("prc"), int64_t{-4})
                  ),
                  sexp(al_sym("continue"))
                )
              )
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("rc"),
              sexp(
                al_sym("sys"),
                al_sym("read"),
                al_sym("fd"),
                sexp(al_sym("+"), al_sym("buf"), al_sym("off")),
                sexp(al_sym("-"), al_sym("n"), al_sym("off"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
              sexp(al_sym("continue"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<="), al_sym("rc"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), al_sym("rc")))
          )
        ),
        sexp(al_sym("ret"), int64_t{1})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_tcp_write_until",
      sexp(sexp(al_sym("$x7"), al_sym("fd"), al_sym("buf"), al_sym("cnt"), al_sym("dl_ns"))),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("off"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("pfd"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8})),
          sexp(al_sym("ts"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("off"), al_sym("cnt")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("rc"),
              sexp(
                al_sym("sys"),
                al_sym("sendto"),
                al_sym("fd"),
                sexp(al_sym("+"), al_sym("buf"), al_sym("off")),
                sexp(al_sym("-"), al_sym("cnt"), al_sym("off")),
                int64_t{16448},
                int64_t{0},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(al_sym(">"), al_sym("rc"), int64_t{0}),
              sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), al_sym("rc"))),
              sexp(al_sym("continue"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-4}),
              sexp(al_sym("continue"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("rc"), int64_t{-11}),
              sexp(al_sym("ret"), int64_t{-1})
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_w1s_now_ns"))),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<"), al_sym("now"), int64_t{0}),
                  sexp(al_sym(">="), al_sym("now"), al_sym("dl_ns"))
                ),
                sexp(al_sym("ret"), int64_t{-1})
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("-"), al_sym("dl_ns"), al_sym("now")))),
                sexp(
                  al_sym("$x3"),
                  al_sym("ts"),
                  int64_t{0},
                  sexp(al_sym("udiv"), al_sym("rem"), int64_t{1000000000}),
                  int64_t{8},
                  sexp(al_sym("urem"), al_sym("rem"), int64_t{1000000000})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i32"),
                  al_sym("pfd"),
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i32"), al_sym("fd"))
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i16"),
                  al_sym("pfd"),
                  int64_t{4},
                  sexp(al_sym("trunc"), al_sym("i16"), int64_t{4})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i16"),
                  al_sym("pfd"),
                  int64_t{6},
                  sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("prc"),
                      al_sym("i64"),
                      sexp(
                        al_sym("sys"),
                        al_sym("ppoll"),
                        sexp(al_sym("ptr->i64"), al_sym("pfd")),
                        int64_t{1},
                        sexp(al_sym("ptr->i64"), al_sym("ts")),
                        int64_t{0},
                        int64_t{8}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prc"), int64_t{-4}),
                    sexp(al_sym("continue"))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<="), al_sym("prc"), int64_t{0}),
                    sexp(al_sym("ret"), int64_t{-1})
                  ),
                  sexp(
                    al_sym("$x9"),
                    sexp(
                      al_sym("rev"),
                      sexp(
                        al_sym("and"),
                        sexp(
                          al_sym("zext"),
                          al_sym("i64"),
                          sexp(al_sym("load"), al_sym("i16"), al_sym("pfd"), int64_t{6})
                        ),
                        int64_t{65535}
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("rev"), int64_t{56}), int64_t{0}),
                      sexp(al_sym("ret"), int64_t{-1})
                    )
                  )
                )
              )
            )
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_tcp_lock_until",
      sexp(sexp(al_sym("$x7"), al_sym("lock_ptr"), al_sym("dl_ns"))),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("lock_ptr"))),
          sexp(al_sym("ts"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("$x13"),
            sexp(al_sym("load-acq"), al_sym("i64"), al_sym("lp"), int64_t{0}),
            sexp(
              al_sym("let-mv"),
              sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
              sexp(al_sym("cas"), al_sym("i64"), al_sym("lp"), int64_t{0}, int64_t{0}, int64_t{1}),
              sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("ret"), int64_t{0}))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_w1s_now_ns"))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("now"), int64_t{0}),
                sexp(al_sym(">="), al_sym("now"), al_sym("dl_ns"))
              ),
              sexp(al_sym("ret"), int64_t{-1})
            ),
            sexp(al_sym("$x3"), al_sym("ts"), int64_t{0}, int64_t{0}, int64_t{8}, int64_t{100000}),
            sexp(
              al_sym("sys-void"),
              al_sym("nanosleep"),
              sexp(al_sym("ptr->i64"), al_sym("ts")),
              int64_t{0}
            )
          )
        ),
        sexp(al_sym("ret"), int64_t{-1})
      )
    )
  );
}

/// Compact Wave 2 parallel TCP/socket routines (part 3).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_3() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_nsec_server_hs",
      sexp(sexp(al_sym("fd"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("tv"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))),
        sexp(al_sym("$x3"), al_sym("tv"), int64_t{0}, int64_t{5}, int64_t{8}, int64_t{0}),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("<"),
            sexp(
              al_sym("sys"),
              al_sym("setsockopt"),
              al_sym("fd"),
              int64_t{1},
              int64_t{20},
              sexp(al_sym("ptr->i64"), al_sym("tv")),
              int64_t{16}
            ),
            int64_t{0}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("ck_p"), al_sym("i64")), sexp(al_sym("ck_l"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_w2p_cookie_get"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("ck_p"), int64_t{0}),
            sexp(al_sym("ret"), int64_t{0})
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("sbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40})),
            sexp(
              al_sym("ns_p"),
              al_sym("i64"),
              sexp(al_sym("+"), sexp(al_sym("ptr->i64"), al_sym("sbuf")), int64_t{8})
            ),
            sexp(al_sym("cbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
            sexp(
              al_sym("$x2"),
              al_sym("nc_p"),
              sexp(al_sym("ptr->i64"), al_sym("cbuf")),
              al_sym("cmac_p"),
              sexp(al_sym("+"), al_sym("nc_p"), int64_t{32}),
              al_sym("exp_p"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32})),
              al_sym("smac_p"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
            )
          ),
          sexp(
            al_sym("memcpy"),
            al_sym("sbuf"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_nsec_magic"))
            ),
            int64_t{8}
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(al_sym("sys"), al_sym("getrandom"), al_sym("ns_p"), int64_t{32}, int64_t{0}),
              int64_t{32}
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("wn1"), sexp(al_sym("call"), "rt_w1s_now_ns")),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("wn1"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("<"),
                sexp(
                  al_sym("call"),
                  "rt_w2p_tcp_write_until",
                  al_sym("fd"),
                  sexp(al_sym("ptr->i64"), al_sym("sbuf")),
                  int64_t{40},
                  sexp(al_sym("+"), al_sym("wn1"), int64_t{5000000000LL})
                ),
                int64_t{0}
              ),
              sexp(al_sym("ret"), int64_t{0})
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("rrc"), int64_t{-4}),
            sexp(
              al_sym("while"),
              sexp(al_sym("=="), al_sym("rrc"), int64_t{-4}),
              sexp(
                al_sym("set!"),
                al_sym("rrc"),
                sexp(
                  al_sym("sys"),
                  al_sym("recvfrom"),
                  al_sym("fd"),
                  al_sym("nc_p"),
                  int64_t{64},
                  int64_t{256},
                  int64_t{0},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("rrc"), int64_t{64}),
              sexp(al_sym("ret"), int64_t{0})
            )
          ),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("call"),
              "rt_w2p_mac",
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_nsec_lbl_c")),
              al_sym("ns_p"),
              al_sym("nc_p"),
              al_sym("exp_p")
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("$x13"),
            sexp(al_sym("call"), "rt_w2p_ct_eq", al_sym("exp_p"), al_sym("cmac_p"), int64_t{32}),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("call"),
              "rt_w2p_mac",
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_nsec_lbl_s")),
              al_sym("nc_p"),
              al_sym("ns_p"),
              al_sym("smac_p")
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("$x13"),
            sexp(al_sym("call"), "rt_w2p_hs_rel", al_sym("fd")),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("cnt_p"),
                al_sym("ptr"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_tcp_conn_cnt"))
              ),
              sexp(
                al_sym("prev"),
                al_sym("i64"),
                sexp(al_sym("xadd"), al_sym("i64"), al_sym("cnt_p"), int64_t{0}, int64_t{1})
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(al_sym("u>="), al_sym("prev"), int64_t{128}),
              sexp(al_sym("xadd"), al_sym("i64"), al_sym("cnt_p"), int64_t{0}, int64_t{-1}),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("wn_c"), sexp(al_sym("call"), "rt_w1s_now_ns")),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("wn_c"), int64_t{0}),
                  sexp(
                    al_sym("call"),
                    "rt_w2p_tcp_write_until",
                    al_sym("fd"),
                    sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_nsec_magic")),
                    int64_t{8},
                    sexp(al_sym("+"), al_sym("wn_c"), int64_t{5000000000LL})
                  )
                )
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("wn2"), sexp(al_sym("call"), "rt_w1s_now_ns")),
              sexp(
                al_sym("$x11"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<"), al_sym("wn2"), int64_t{0}),
                  sexp(
                    al_sym("<"),
                    sexp(
                      al_sym("call"),
                      "rt_w2p_tcp_write_until",
                      al_sym("fd"),
                      al_sym("smac_p"),
                      int64_t{32},
                      sexp(al_sym("+"), al_sym("wn2"), int64_t{5000000000LL})
                    ),
                    int64_t{0}
                  )
                ),
                sexp(al_sym("xadd"), al_sym("i64"), al_sym("cnt_p"), int64_t{0}, int64_t{-1}),
                sexp(al_sym("ret"), int64_t{0})
              )
            ),
            sexp(al_sym("$x3"), al_sym("tv"), int64_t{0}, int64_t{30}, int64_t{8}, int64_t{0}),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("<"),
                sexp(
                  al_sym("sys"),
                  al_sym("setsockopt"),
                  al_sym("fd"),
                  int64_t{1},
                  int64_t{20},
                  sexp(al_sym("ptr->i64"), al_sym("tv")),
                  int64_t{16}
                ),
                int64_t{0}
              ),
              sexp(al_sym("xadd"), al_sym("i64"), al_sym("cnt_p"), int64_t{0}, int64_t{-1}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("ret"), int64_t{1})
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_nsec_client_hs",
      sexp(sexp(al_sym("fd"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("tv"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))),
        sexp(al_sym("$x3"), al_sym("tv"), int64_t{0}, int64_t{5}, int64_t{8}, int64_t{0}),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("<"),
            sexp(
              al_sym("sys"),
              al_sym("setsockopt"),
              al_sym("fd"),
              int64_t{1},
              int64_t{20},
              sexp(al_sym("ptr->i64"), al_sym("tv")),
              int64_t{16}
            ),
            int64_t{0}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("ck_p"), al_sym("i64")), sexp(al_sym("ck_l"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_w2p_cookie_get"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("ck_p"), int64_t{0}),
            sexp(al_sym("ret"), int64_t{0})
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("sbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40})),
            sexp(
              al_sym("ns_p"),
              al_sym("i64"),
              sexp(al_sym("+"), sexp(al_sym("ptr->i64"), al_sym("sbuf")), int64_t{8})
            ),
            sexp(al_sym("cbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
            sexp(
              al_sym("$x2"),
              al_sym("nc_p"),
              sexp(al_sym("ptr->i64"), al_sym("cbuf")),
              al_sym("cmac_p"),
              sexp(al_sym("+"), al_sym("nc_p"), int64_t{32}),
              al_sym("smac_rx"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32})),
              al_sym("smac_exp"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{32}))
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("r1"), int64_t{-4}),
            sexp(
              al_sym("while"),
              sexp(al_sym("=="), al_sym("r1"), int64_t{-4}),
              sexp(
                al_sym("set!"),
                al_sym("r1"),
                sexp(
                  al_sym("sys"),
                  al_sym("recvfrom"),
                  al_sym("fd"),
                  sexp(al_sym("ptr->i64"), al_sym("sbuf")),
                  int64_t{40},
                  int64_t{256},
                  int64_t{0},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(al_sym("!="), al_sym("r1"), int64_t{40}),
              sexp(al_sym("$x13"), al_sym("r1"), sexp(al_sym("ret"), int64_t{2})),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("r1"), int64_t{0}),
                sexp(al_sym("ret"), int64_t{4})
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("r1"), int64_t{-11}),
                sexp(al_sym("ret"), int64_t{3})
              ),
              sexp(al_sym("ret"), int64_t{5})
            )
          ),
          sexp(
            al_sym("$x14"),
            sexp(
              al_sym("!="),
              sexp(al_sym("load"), al_sym("i64"), al_sym("sbuf"), int64_t{0}),
              sexp(
                al_sym("$x6"),
                sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_nsec_magic")),
                int64_t{0}
              )
            ),
            int64_t{0}
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(al_sym("sys"), al_sym("getrandom"), al_sym("nc_p"), int64_t{32}, int64_t{0}),
              int64_t{32}
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("call"),
              "rt_w2p_mac",
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_nsec_lbl_c")),
              al_sym("ns_p"),
              al_sym("nc_p"),
              al_sym("cmac_p")
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("wn3"), sexp(al_sym("call"), "rt_w1s_now_ns")),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("wn3"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("<"),
                sexp(
                  al_sym("call"),
                  "rt_w2p_tcp_write_until",
                  al_sym("fd"),
                  al_sym("nc_p"),
                  int64_t{64},
                  sexp(al_sym("+"), al_sym("wn3"), int64_t{5000000000LL})
                ),
                int64_t{0}
              ),
              sexp(al_sym("ret"), int64_t{0})
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("r2"), int64_t{-4}),
            sexp(
              al_sym("while"),
              sexp(al_sym("=="), al_sym("r2"), int64_t{-4}),
              sexp(
                al_sym("set!"),
                al_sym("r2"),
                sexp(
                  al_sym("sys"),
                  al_sym("recvfrom"),
                  al_sym("fd"),
                  al_sym("smac_rx"),
                  int64_t{32},
                  int64_t{256},
                  int64_t{0},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("$x14"),
              sexp(al_sym("!="), al_sym("r2"), int64_t{32}),
              sexp(al_sym("if"), sexp(al_sym(">"), al_sym("r2"), int64_t{0}), int64_t{2}, int64_t{0})
            )
          ),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("call"),
              "rt_w2p_mac",
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_nsec_lbl_s")),
              al_sym("nc_p"),
              al_sym("ns_p"),
              al_sym("smac_exp")
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(al_sym("call"), "rt_w2p_ct_eq", al_sym("smac_exp"), al_sym("smac_rx"), int64_t{32}),
              int64_t{0}
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(al_sym("$x3"), al_sym("tv"), int64_t{0}, int64_t{0}, int64_t{8}, int64_t{0}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("<"),
              sexp(
                al_sym("sys"),
                al_sym("setsockopt"),
                al_sym("fd"),
                int64_t{1},
                int64_t{20},
                sexp(al_sym("ptr->i64"), al_sym("tv")),
                int64_t{16}
              ),
              int64_t{0}
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(al_sym("ret"), int64_t{1})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_peer_lookup",
      sexp(sexp(al_sym("nid"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("plk"),
            sexp(al_sym("sym-addr"), "rt_peer_lock"),
            al_sym("bkt"),
            sexp(al_sym("and"), al_sym("nid"), int64_t{255})
          ),
          sexp(
            al_sym("bkts"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_peer_buckets"))
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("plk")),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("cur"),
            sexp(
              al_sym("loadx"),
              al_sym("i64"),
              al_sym("bkts"),
              al_sym("bkt"),
              int64_t{8},
              int64_t{0}
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("=="),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
                al_sym("nid")
              ),
              sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
              sexp(al_sym("ret"), al_sym("cur"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("cur"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("cur")),
                int64_t{24}
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
          sexp(al_sym("ret"), int64_t{0})
        )
      )
    )
  );
}

/// Compact Wave 2 parallel TCP/socket routines (part 4).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_4() {
  return sexp(sexp(al_sym("routine"), "rt_w2p_validate_wire", sexp(
    sexp(
      al_sym("$x7"),
      al_sym("cur"),
      al_sym("end"),
      al_sym("depth"),
      al_sym("sym_bgt_ptr")
    )
  ), al_sym("i64"), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym(">="), al_sym("depth"), int64_t{256}),
      sexp(al_sym("u>="), al_sym("cur"), al_sym("end"))
    ),
    sexp(al_sym("ret"), int64_t{0})
  ), sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("bp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("sym_bgt_ptr"))),
      sexp(
        al_sym("nb"),
        al_sym("i64"),
        sexp(
          al_sym("-"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("bp"), int64_t{8}),
          int64_t{1}
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("nb"), int64_t{0}),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(al_sym("store"), al_sym("i64"), al_sym("bp"), int64_t{8}, al_sym("nb"))
  ), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("op"),
      sexp(al_sym("$x5"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
    ),
    sexp(al_sym("set!"), al_sym("cur"), sexp(al_sym("+"), al_sym("cur"), int64_t{1})),
    sexp(
      al_sym("$x11"),
      sexp(al_sym("=="), al_sym("op"), int64_t{1}),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cur"), int64_t{8}), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("xv"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(al_sym("sar"), sexp(al_sym("shl"), al_sym("xv"), int64_t{3}), int64_t{3}),
            al_sym("xv")
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("cur"), int64_t{8}))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("op"), int64_t{0}),
      sexp(al_sym("ret"), al_sym("cur"))
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("op"), int64_t{5}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("c"), al_sym("i64"), al_sym("cur")),
          sexp(al_sym("bp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("sym_bgt_ptr"))),
          sexp(al_sym("d1"), al_sym("i64"), sexp(al_sym("+"), al_sym("depth"), int64_t{1}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("handled"), al_sym("i64"), int64_t{0})),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("<"), al_sym("d1"), int64_t{256}),
                sexp(al_sym("u<"), al_sym("c"), al_sym("end"))
              ),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("eop"),
                  sexp(al_sym("$x5"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{0})
                ),
                sexp(
                  al_sym("$x13"),
                  al_sym("eop"),
                  sexp(
                    al_sym("$x9"),
                    sexp(
                      al_sym("nb1"),
                      sexp(
                        al_sym("-"),
                        sexp(al_sym("load"), al_sym("i64"), al_sym("bp"), int64_t{8}),
                        int64_t{1}
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("<"), al_sym("nb1"), int64_t{0}),
                      sexp(al_sym("ret"), int64_t{0})
                    ),
                    sexp(al_sym("store"), al_sym("i64"), al_sym("bp"), int64_t{8}, al_sym("nb1")),
                    sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("+"), al_sym("c"), int64_t{1})),
                    sexp(al_sym("set!"), al_sym("handled"), int64_t{1})
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("=="), al_sym("eop"), int64_t{1}),
                      sexp(al_sym("u<="), sexp(al_sym("+"), al_sym("c"), int64_t{9}), al_sym("end"))
                    ),
                    sexp(
                      al_sym("$x9"),
                      sexp(
                        al_sym("nb1"),
                        sexp(
                          al_sym("-"),
                          sexp(al_sym("load"), al_sym("i64"), al_sym("bp"), int64_t{8}),
                          int64_t{1}
                        ),
                        al_sym("xv"),
                        sexp(al_sym("$x6"), al_sym("c"), int64_t{1})
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("or"),
                          sexp(al_sym("<"), al_sym("nb1"), int64_t{0}),
                          sexp(
                            al_sym("!="),
                            sexp(al_sym("sar"), sexp(al_sym("shl"), al_sym("xv"), int64_t{3}), int64_t{3}),
                            al_sym("xv")
                          )
                        ),
                        sexp(al_sym("ret"), int64_t{0})
                      ),
                      sexp(al_sym("store"), al_sym("i64"), al_sym("bp"), int64_t{8}, al_sym("nb1")),
                      sexp(al_sym("$x23"), al_sym("c"), int64_t{9}),
                      sexp(al_sym("set!"), al_sym("handled"), int64_t{1})
                    )
                  )
                )
              )
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("=="), al_sym("handled"), int64_t{0}),
              al_sym("c"),
              sexp(
                al_sym("call"),
                "rt_w2p_validate_wire",
                al_sym("c"),
                al_sym("end"),
                al_sym("d1"),
                al_sym("sym_bgt_ptr")
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("c"), int64_t{0}),
              sexp(al_sym("u>="), al_sym("c"), al_sym("end"))
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(al_sym("$x5"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{0}),
              int64_t{5}
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("nb2"),
                sexp(
                  al_sym("-"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("bp"), int64_t{8}),
                  int64_t{1}
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("nb2"), int64_t{0}),
                sexp(al_sym("ret"), int64_t{0})
              ),
              sexp(al_sym("store"), al_sym("i64"), al_sym("bp"), int64_t{8}, al_sym("nb2")),
              sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("+"), al_sym("c"), int64_t{1}))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("<"), al_sym("d1"), int64_t{256}),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("$x5"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{0}),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("nb3"),
                  sexp(
                    al_sym("-"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("bp"), int64_t{8}),
                    int64_t{1}
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("nb3"), int64_t{0}),
                  sexp(al_sym("ret"), int64_t{0})
                ),
                sexp(al_sym("store"), al_sym("i64"), al_sym("bp"), int64_t{8}, al_sym("nb3")),
                sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("c"), int64_t{1}))
              ),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("call"),
                  "rt_w2p_validate_wire",
                  al_sym("c"),
                  al_sym("end"),
                  al_sym("d1"),
                  al_sym("sym_bgt_ptr")
                )
              )
            )
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("op"), int64_t{3}),
        sexp(al_sym("=="), al_sym("op"), int64_t{22})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cur"), int64_t{4}), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("n"),
          sexp(al_sym("$x29"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
          al_sym("p0"),
          sexp(al_sym("+"), al_sym("cur"), int64_t{4})
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>"), al_sym("n"), sexp(al_sym("-"), al_sym("end"), al_sym("p0"))),
            int64_t{0},
            sexp(al_sym("+"), al_sym("p0"), al_sym("n"))
          )
        )
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(al_sym("=="), al_sym("op"), int64_t{4}),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("bgt"), sexp(al_sym("$x6"), al_sym("sym_bgt_ptr"), int64_t{0})),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("bgt"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("sym_bgt_ptr")),
          int64_t{0},
          sexp(al_sym("-"), al_sym("bgt"), int64_t{1})
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cur"), int64_t{4}), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("n"),
          sexp(al_sym("$x29"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
          al_sym("p0"),
          sexp(al_sym("+"), al_sym("cur"), int64_t{4})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u>"), al_sym("n"), int64_t{4096}),
            sexp(al_sym("u>"), al_sym("n"), sexp(al_sym("-"), al_sym("end"), al_sym("p0")))
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("p0"), al_sym("n")))
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("op"), int64_t{6}),
        sexp(al_sym("=="), al_sym("op"), int64_t{7})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cur"), int64_t{4}), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("cnt0"),
          sexp(al_sym("$x29"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
          al_sym("p0"),
          sexp(al_sym("+"), al_sym("cur"), int64_t{4}),
          al_sym("rem"),
          sexp(al_sym("-"), al_sym("end"), al_sym("p0"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("op"), int64_t{7}),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("mb"),
              sexp(
                al_sym("-"),
                sexp(al_sym("$x6"), al_sym("sym_bgt_ptr"), int64_t{16}),
                al_sym("cnt0")
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("mb"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("cnt0"), sexp(al_sym("shr"), al_sym("rem"), int64_t{1}))
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("sym_bgt_ptr")),
              int64_t{16},
              al_sym("mb")
            ),
            sexp(al_sym("set!"), al_sym("cnt0"), sexp(al_sym("shl"), al_sym("cnt0"), int64_t{1}))
          ),
          sexp(
            al_sym("$x14"),
            sexp(
              al_sym("or"),
              sexp(al_sym("u>"), al_sym("cnt0"), al_sym("rem")),
              sexp(
                al_sym("u>"),
                al_sym("cnt0"),
                sexp(al_sym("$x6"), al_sym("sym_bgt_ptr"), int64_t{8})
              )
            ),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("c"), al_sym("p0"), al_sym("i"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("cnt0")),
            sexp(
              al_sym("set!"),
              al_sym("c"),
              sexp(
                al_sym("call"),
                "rt_w2p_validate_wire",
                al_sym("c"),
                al_sym("end"),
                sexp(al_sym("+"), al_sym("depth"), int64_t{1}),
                al_sym("sym_bgt_ptr")
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("c"), int64_t{0}),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(al_sym("ret"), al_sym("c"))
        )
      )
    ),
    sexp(
      al_sym("$x14"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("op"), int64_t{8}),
        sexp(al_sym("=="), al_sym("op"), int64_t{11})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cur"), int64_t{8}), al_sym("end")),
        int64_t{0},
        sexp(al_sym("+"), al_sym("cur"), int64_t{8})
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(al_sym("=="), al_sym("op"), int64_t{2}),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cur"), int64_t{12}), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("sg"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
          al_sym("nl"),
          sexp(al_sym("$x29"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8}),
          al_sym("p0"),
          sexp(al_sym("+"), al_sym("cur"), int64_t{12}),
          al_sym("lb"),
          sexp(al_sym("shl"), al_sym("nl"), int64_t{2})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("sg"), int64_t{1}),
              sexp(al_sym("!="), al_sym("sg"), int64_t{-1})
            ),
            sexp(al_sym("=="), al_sym("nl"), int64_t{0}),
            sexp(al_sym("u>"), al_sym("nl"), int64_t{65536}),
            sexp(al_sym("u>"), al_sym("lb"), sexp(al_sym("-"), al_sym("end"), al_sym("p0")))
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("$x13"),
          sexp(
            al_sym("loadx"),
            al_sym("i32"),
            sexp(al_sym("i64->ptr"), al_sym("p0")),
            sexp(al_sym("-"), al_sym("nl"), int64_t{1}),
            int64_t{4},
            int64_t{0}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("p0"), al_sym("lb")))
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("op"), int64_t{12}),
        sexp(al_sym("=="), al_sym("op"), int64_t{21}),
        sexp(al_sym("=="), al_sym("op"), int64_t{15}),
        sexp(al_sym("=="), al_sym("op"), int64_t{16}),
        sexp(al_sym("=="), al_sym("op"), int64_t{17}),
        sexp(al_sym("=="), al_sym("op"), int64_t{18})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cur"), int64_t{4}), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("cnt"),
          sexp(al_sym("$x29"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
          al_sym("p0"),
          sexp(al_sym("+"), al_sym("cur"), int64_t{4}),
          al_sym("eb"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("op"), int64_t{12}),
              sexp(al_sym("=="), al_sym("op"), int64_t{21})
            ),
            int64_t{8},
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("op"), int64_t{16}),
                sexp(al_sym("=="), al_sym("op"), int64_t{17})
              ),
              int64_t{4},
              int64_t{1}
            )
          ),
          al_sym("maxc"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("op"), int64_t{12}),
              sexp(al_sym("=="), al_sym("op"), int64_t{21})
            ),
            int64_t{33554430},
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("op"), int64_t{16}),
                sexp(al_sym("=="), al_sym("op"), int64_t{17})
              ),
              int64_t{134217724},
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("op"), int64_t{15}),
                int64_t{67108864},
                int64_t{268435456}
              )
            )
          ),
          al_sym("db"),
          sexp(al_sym("*"), al_sym("cnt"), al_sym("eb"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u>"), al_sym("cnt"), al_sym("maxc")),
            sexp(al_sym("u>"), al_sym("db"), sexp(al_sym("-"), al_sym("end"), al_sym("p0")))
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("p0"), al_sym("db")))
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("or"),
        sexp(al_sym("=="), al_sym("op"), int64_t{13}),
        sexp(al_sym("=="), al_sym("op"), int64_t{14})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>="), sexp(al_sym("+"), al_sym("cur"), int64_t{4}), al_sym("end")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("nf"),
          sexp(al_sym("$x29"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
          al_sym("top"),
          sexp(
            al_sym("$x5"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("cur"), int64_t{4})),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u>"), al_sym("nf"), int64_t{33554432}),
            sexp(al_sym("!="), al_sym("top"), int64_t{4})
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("c"),
            sexp(
              al_sym("call"),
              "rt_w2p_validate_wire",
              sexp(al_sym("+"), al_sym("cur"), int64_t{4}),
              al_sym("end"),
              sexp(al_sym("+"), al_sym("depth"), int64_t{1}),
              al_sym("sym_bgt_ptr")
            ),
            al_sym("db"),
            sexp(al_sym("shl"), al_sym("nf"), int64_t{3})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("c"), int64_t{0}),
              sexp(al_sym("u>"), al_sym("db"), sexp(al_sym("-"), al_sym("end"), al_sym("c")))
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(al_sym("ret"), sexp(al_sym("+"), al_sym("c"), al_sym("db")))
        )
      )
    ),
    sexp(al_sym("ret"), int64_t{0})
  )));
}

/// Compact Wave 2 parallel TCP/socket routines (part 5).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_5() {
  return sexp(sexp(al_sym("routine"), "rt_w2p_tcl_reserve", sexp(sexp(al_sym("$x7"), al_sym("fd"), al_sym("tok"), al_sym("plen"))), al_sym("i64"), sexp(al_sym("let*"), sexp(
    sexp(
      al_sym("$x2"),
      al_sym("raw_ab"),
      sexp(al_sym("and"), sexp(al_sym("+"), al_sym("plen"), int64_t{4119}), int64_t{-4096}),
      al_sym("nsz"),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
        int64_t{16384},
        int64_t{4096}
      ),
      al_sym("ab"),
      sexp(
        al_sym("if"),
        sexp(al_sym("<="), al_sym("raw_ab"), al_sym("nsz")),
        al_sym("nsz"),
        al_sym("raw_ab")
      ),
      al_sym("idx"),
      sexp(al_sym("and"), al_sym("tok"), int64_t{255}),
      al_sym("gen"),
      sexp(al_sym("shr"), al_sym("tok"), int64_t{8})
    ),
    sexp(
      al_sym("cslot"),
      al_sym("ptr"),
      sexp(
        al_sym("i64->ptr"),
        sexp(
          al_sym("+"),
          sexp(al_sym("sym-addr"), "rt_conn_pend"),
          sexp(al_sym("shl"), al_sym("idx"), int64_t{3})
        )
      )
    ),
    sexp(
      al_sym("gptr"),
      al_sym("ptr"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_remote_pend"))
    ),
    sexp(
      al_sym("$x2"),
      al_sym("bms"),
      int64_t{1},
      al_sym("waited"),
      int64_t{0},
      al_sym("t0"),
      sexp(al_sym("call"), "rt_w1s_now_ns")
    ),
    sexp(al_sym("pfd"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8})),
    sexp(al_sym("ts"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
    sexp(al_sym("avail"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8}))
  ), sexp(al_sym("while"), sexp(al_sym("=="), int64_t{1}, int64_t{1}), sexp(
    al_sym("$x9"),
    sexp(al_sym("c_ok"), int64_t{0}, al_sym("after_c"), int64_t{0}),
    sexp(
      al_sym("$x13"),
      al_sym("idx"),
      sexp(al_sym("set!"), al_sym("c_ok"), int64_t{1}),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("cur"),
            sexp(al_sym("load-acq"), al_sym("i64"), al_sym("cslot"), int64_t{0}),
            al_sym("cgen"),
            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("cur"), int64_t{48}), int64_t{8191}),
            al_sym("cnt"),
            sexp(al_sym("and"), al_sym("cur"), int64_t{1099511627775LL})
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("!="), al_sym("cgen"), al_sym("gen")),
            sexp(al_sym("set!"), al_sym("c_ok"), int64_t{1}),
            sexp(al_sym("break"))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("cnt"), int64_t{0}),
              sexp(al_sym("u>"), sexp(al_sym("+"), al_sym("cnt"), al_sym("ab")), int64_t{16777216})
            ),
            sexp(al_sym("break"))
          ),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
            sexp(
              al_sym("cas"),
              al_sym("i64"),
              al_sym("cslot"),
              int64_t{0},
              al_sym("cur"),
              sexp(al_sym("+"), al_sym("cur"), al_sym("ab"))
            ),
            sexp(
              al_sym("$x11"),
              al_sym("ok"),
              sexp(
                al_sym("$x10"),
                al_sym("c_ok"),
                int64_t{1},
                al_sym("after_c"),
                sexp(al_sym("+"), al_sym("cnt"), al_sym("ab"))
              ),
              sexp(al_sym("break"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("$x12"),
      al_sym("c_ok"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("gp"),
          sexp(al_sym("xadd"), al_sym("i64"), al_sym("gptr"), int64_t{0}, al_sym("ab")),
          al_sym("gtot"),
          sexp(al_sym("+"), al_sym("gp"), al_sym("ab")),
          al_sym("cap"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("idx"), int64_t{0}),
              sexp(al_sym("u<="), al_sym("after_c"), int64_t{262144})
            ),
            int64_t{301989888},
            int64_t{268435456}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<="), al_sym("gtot"), al_sym("cap")),
          sexp(al_sym("ret"), int64_t{1})
        ),
        sexp(
          al_sym("xadd"),
          al_sym("i64"),
          al_sym("gptr"),
          int64_t{0},
          sexp(al_sym("-"), int64_t{0}, al_sym("ab"))
        ),
        sexp(
          al_sym("$x12"),
          al_sym("idx"),
          sexp(
            al_sym("while"),
            sexp(al_sym("=="), int64_t{1}, int64_t{1}),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("cur"),
                sexp(al_sym("load-acq"), al_sym("i64"), al_sym("cslot"), int64_t{0}),
                al_sym("cgen"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("cur"), int64_t{48}), int64_t{8191}),
                al_sym("cnt"),
                sexp(al_sym("and"), al_sym("cur"), int64_t{1099511627775LL})
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("!="), al_sym("cgen"), al_sym("gen")),
                  sexp(al_sym("u<"), al_sym("cnt"), al_sym("ab"))
                ),
                sexp(al_sym("break"))
              ),
              sexp(
                al_sym("let-mv"),
                sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                sexp(
                  al_sym("cas"),
                  al_sym("i64"),
                  al_sym("cslot"),
                  int64_t{0},
                  al_sym("cur"),
                  sexp(al_sym("-"), al_sym("cur"), al_sym("ab"))
                ),
                sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("break")))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("now"), al_sym("i64"), sexp(al_sym("call"), "rt_w1s_now_ns"))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym(">="), al_sym("t0"), int64_t{0}),
          sexp(al_sym(">="), al_sym("now"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym(">="),
            sexp(al_sym("-"), al_sym("now"), al_sym("t0")),
            int64_t{30000000000LL}
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("waited"), int64_t{30000}),
          sexp(al_sym("ret"), int64_t{0})
        )
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i32"),
      al_sym("pfd"),
      int64_t{0},
      sexp(al_sym("trunc"), al_sym("i32"), al_sym("fd"))
    ),
    sexp(
      al_sym("impl"),
      sexp(
        al_sym("apple"),
        sexp(
          al_sym("store"),
          al_sym("i16"),
          al_sym("pfd"),
          int64_t{4},
          sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
        )
      ),
      sexp(
        al_sym("portable"),
        sexp(
          al_sym("store"),
          al_sym("i16"),
          al_sym("pfd"),
          int64_t{4},
          sexp(al_sym("trunc"), al_sym("i16"), int64_t{8192})
        )
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i16"),
      al_sym("pfd"),
      int64_t{6},
      sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
    ),
    sexp(
      al_sym("$x3"),
      al_sym("ts"),
      int64_t{0},
      int64_t{0},
      int64_t{8},
      sexp(al_sym("*"), al_sym("bms"), int64_t{1000000})
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("prc"),
          al_sym("i64"),
          sexp(
            al_sym("sys"),
            al_sym("ppoll"),
            sexp(al_sym("ptr->i64"), al_sym("pfd")),
            int64_t{1},
            sexp(al_sym("ptr->i64"), al_sym("ts")),
            int64_t{0},
            int64_t{8}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("prc"), int64_t{-4}),
        sexp(al_sym("continue"))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("prc"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("prc"), int64_t{0}),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("rev"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i16"), al_sym("pfd"), int64_t{6})
              ),
              int64_t{65535}
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("rev"), int64_t{56}), int64_t{0}),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("and"), al_sym("rev"), int64_t{8192}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("store"), al_sym("i64"), al_sym("avail"), int64_t{0}, int64_t{0}),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("irc"),
                  sexp(
                    al_sym("sys"),
                    al_sym("ioctl"),
                    al_sym("fd"),
                    int64_t{21531},
                    sexp(al_sym("ptr->i64"), al_sym("avail"))
                  )
                ),
                sexp(
                  al_sym("$x14"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym(">="), al_sym("irc"), int64_t{0}),
                    sexp(al_sym("u<"), sexp(al_sym("$x29"), al_sym("avail"), int64_t{0}), al_sym("plen"))
                  ),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x3"),
                al_sym("ts"),
                int64_t{0},
                int64_t{0},
                int64_t{8},
                sexp(al_sym("*"), al_sym("bms"), int64_t{1000000})
              ),
              sexp(
                al_sym("sys-void"),
                al_sym("nanosleep"),
                sexp(al_sym("ptr->i64"), al_sym("ts")),
                int64_t{0}
              )
            )
          )
        )
      )
    ),
    sexp(al_sym("$x23"), al_sym("waited"), al_sym("bms")),
    sexp(al_sym("set!"), al_sym("bms"), sexp(al_sym("shl"), al_sym("bms"), int64_t{1})),
    sexp(
      al_sym("$x15"),
      sexp(al_sym(">"), al_sym("bms"), int64_t{50}),
      al_sym("bms"),
      int64_t{50}
    )
  )), sexp(al_sym("ret"), int64_t{0}))));
}

/// Compact Wave 2 parallel TCP/socket routines (part 6).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_6() {
  return sexp(sexp(al_sym("routine"), "rt_w2p_tcp_conn_loop", sexp(sexp(al_sym("fd"), al_sym("i64"))), al_sym("->"), nullptr, sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("$x9"), sexp(
    al_sym("cnt_a_i"),
    sexp(al_sym("sym-addr"), "rt_tcp_conn_cnt"),
    al_sym("hs_ok"),
    int64_t{0},
    al_sym("tok"),
    int64_t{0},
    al_sym("claimed"),
    int64_t{0}
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("u<"),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("cnt_a_i")),
        int64_t{0}
      ),
      int64_t{128}
    ),
    sexp(
      al_sym("set!"),
      al_sym("hs_ok"),
      sexp(al_sym("call"), "rt_w2p_nsec_server_hs", al_sym("fd"))
    )
  ), sexp(al_sym("if"), sexp(al_sym("!="), al_sym("hs_ok"), int64_t{1}), sexp(al_sym("call"), "rt_w2p_hs_rel", al_sym("fd")), sexp(al_sym("progn"), sexp(
    al_sym("$x10"),
    al_sym("tok"),
    sexp(al_sym("call"), "rt_w2p_cpend_claim"),
    al_sym("claimed"),
    int64_t{1}
  ), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("hdr_i"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16})),
      al_sym("bgt_i"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{24}))
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), int64_t{1}, int64_t{1}),
      sexp(
        al_sym("$x13"),
        sexp(al_sym("call"), "rt_w2p_read_exact", al_sym("fd"), al_sym("hdr_i"), int64_t{12}),
        sexp(al_sym("break"))
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("hp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("hdr_i"))),
          sexp(
            al_sym("$x2"),
            al_sym("plen"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i32"), al_sym("hp"), int64_t{0})
            ),
            al_sym("dst_pid"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("hp"), int64_t{4})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>"), al_sym("plen"), int64_t{16777216}),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("=="),
            sexp(al_sym("call"), "rt_w2p_tcl_reserve", al_sym("fd"), al_sym("tok"), al_sym("plen")),
            int64_t{0}
          ),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("msg"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_w2p_msg_alloc", al_sym("plen"))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("msg"), int64_t{0}),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("raw_ab"),
                  al_sym("i64"),
                  sexp(al_sym("and"), sexp(al_sym("+"), al_sym("plen"), int64_t{4119}), int64_t{-4096})
                ),
                sexp(
                  al_sym("nsz"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
                    int64_t{16384},
                    int64_t{4096}
                  )
                ),
                sexp(
                  al_sym("ab"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<="), al_sym("raw_ab"), al_sym("nsz")),
                    al_sym("nsz"),
                    al_sym("raw_ab")
                  )
                ),
                sexp(al_sym("cidx"), al_sym("i64"), sexp(al_sym("and"), al_sym("tok"), int64_t{255})),
                sexp(al_sym("cgen0"), al_sym("i64"), sexp(al_sym("shr"), al_sym("tok"), int64_t{8}))
              ),
              sexp(
                al_sym("xadd"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_remote_pend")),
                int64_t{0},
                sexp(al_sym("-"), int64_t{0}, al_sym("ab"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("cidx"), int64_t{0}),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("csp"),
                      al_sym("ptr"),
                      sexp(
                        al_sym("i64->ptr"),
                        sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_conn_pend"), sexp(al_sym("shl"), al_sym("cidx"), int64_t{3}))
                      )
                    )
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym("=="), int64_t{1}, int64_t{1}),
                    sexp(
                      al_sym("let*"),
                      sexp(
                        sexp(al_sym("cur"), al_sym("i64"), sexp(al_sym("load-acq"), al_sym("i64"), al_sym("csp"), int64_t{0})),
                        sexp(al_sym("cg"), al_sym("i64"), sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("cur"), int64_t{48}), int64_t{8191})),
                        sexp(al_sym("cnt"), al_sym("i64"), sexp(al_sym("and"), al_sym("cur"), int64_t{1099511627775LL}))
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("or"), sexp(al_sym("!="), al_sym("cg"), al_sym("cgen0")), sexp(al_sym("u<"), al_sym("cnt"), al_sym("ab"))),
                        sexp(al_sym("break"))
                      ),
                      sexp(
                        al_sym("let-mv"),
                        sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                        sexp(al_sym("cas"), al_sym("i64"), al_sym("csp"), int64_t{0}, al_sym("cur"), sexp(al_sym("-"), al_sym("cur"), al_sym("ab"))),
                        sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("break")))
                      )
                    )
                  )
                )
              ),
              sexp(al_sym("break"))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("msg")),
            int64_t{16},
            sexp(
              al_sym("or"),
              sexp(al_sym("shl"), int64_t{1}, int64_t{62}),
              sexp(al_sym("shl"), int64_t{1}, int64_t{61}),
              sexp(al_sym("shl"), al_sym("tok"), int64_t{32}),
              al_sym("plen")
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">"), al_sym("plen"), int64_t{0}),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("call"),
                  "rt_w2p_read_exact",
                  al_sym("fd"),
                  sexp(al_sym("+"), al_sym("msg"), int64_t{24}),
                  al_sym("plen")
                ),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("msg")),
              sexp(al_sym("break"))
            )
          ),
          sexp(
            al_sym("$x3"),
            sexp(al_sym("i64->ptr"), al_sym("bgt_i")),
            int64_t{0},
            int64_t{1024},
            int64_t{8},
            int64_t{262144},
            int64_t{16},
            int64_t{65536}
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("vend"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w2p_validate_wire",
                  sexp(al_sym("+"), al_sym("msg"), int64_t{24}),
                  sexp(al_sym("+"), sexp(al_sym("+"), al_sym("msg"), int64_t{24}), al_sym("plen")),
                  int64_t{0},
                  al_sym("bgt_i")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                al_sym("vend"),
                sexp(al_sym("+"), sexp(al_sym("+"), al_sym("msg"), int64_t{24}), al_sym("plen"))
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("msg")),
                sexp(al_sym("break"))
              )
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("dst_node"),
              sexp(al_sym("shr"), al_sym("dst_pid"), int64_t{32}),
              al_sym("dst_local"),
              sexp(al_sym("and"), al_sym("dst_pid"), int64_t{4294967295LL}),
              al_sym("my_node"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("dst_node"), al_sym("my_node")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("act"),
                    al_sym("i64"),
                    sexp(al_sym("call"), "rt_w2p_actor_lookup", al_sym("dst_local"))
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("act"), int64_t{0}),
                    sexp(
                      al_sym("=="),
                      sexp(al_sym("call"), "rt_w2p_actor_send_if_alive", al_sym("act"), al_sym("msg")),
                      int64_t{0}
                    )
                  ),
                  sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("msg"))
                )
              ),
              sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("msg"))
            )
          )
        )
      )
    )
  ))), sexp(
    al_sym("if"),
    sexp(
      al_sym("and"),
      sexp(al_sym("!="), al_sym("claimed"), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("tok"), int64_t{255}), int64_t{0})
    ),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("idx"), al_sym("i64"), sexp(al_sym("and"), al_sym("tok"), int64_t{255})),
        sexp(
          al_sym("sp"),
          al_sym("ptr"),
          sexp(
            al_sym("i64->ptr"),
            sexp(
              al_sym("+"),
              sexp(al_sym("sym-addr"), "rt_conn_pend"),
              sexp(al_sym("shl"), al_sym("idx"), int64_t{3})
            )
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load-acq"), al_sym("i64"), al_sym("sp"), int64_t{0})
            )
          ),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
            sexp(
              al_sym("cas"),
              al_sym("i64"),
              al_sym("sp"),
              int64_t{0},
              al_sym("cur"),
              sexp(
                al_sym("and"),
                al_sym("cur"),
                sexp(al_sym("xor"), int64_t{-1}, sexp(al_sym("shl"), int64_t{1}, int64_t{62}))
              )
            ),
            sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("break")))
          )
        )
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("hs_ok"), int64_t{1}),
    sexp(
      al_sym("xadd"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("cnt_a_i")),
      int64_t{0},
      int64_t{-1}
    )
  ), sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")), sexp(
    al_sym("$x8"),
    sexp(
      al_sym("tc"),
      sexp(al_sym("tc-load"), al_sym("base")),
      al_sym("sb"),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("tc")),
        int64_t{584}
      ),
      al_sym("ssz"),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("tc")),
        int64_t{592}
      ),
      al_sym("tid"),
      sexp(al_sym("call"), "rt_pal_thread_handle")
    ),
    sexp(
      al_sym("call-void"),
      "rt_w2p_dead_push",
      al_sym("sb"),
      al_sym("ssz"),
      al_sym("tc"),
      al_sym("tid")
    )
  ))));
}

/// Compact Wave 2 parallel TCP/socket routines (part 7).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_7() {
  return sexp(sexp(al_sym("routine"), "rt_w2p_tcp_accept_loop", sexp(sexp(al_sym("lfd"), al_sym("i64"))), al_sym("->"), nullptr, sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("$x9"), sexp(
    al_sym("one_i"),
    sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4})),
    al_sym("ts_i"),
    sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16})),
    al_sym("pfd"),
    sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
    al_sym("pts"),
    sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{16}))
  ), sexp(
    al_sym("store"),
    al_sym("i32"),
    sexp(al_sym("i64->ptr"), al_sym("one_i")),
    int64_t{0},
    sexp(al_sym("trunc"), al_sym("i32"), int64_t{1})
  ), sexp(
    al_sym("$x3"),
    sexp(al_sym("i64->ptr"), al_sym("ts_i")),
    int64_t{0},
    int64_t{0},
    int64_t{8},
    int64_t{50000000}
  ), sexp(
    al_sym("impl"),
    sexp(
      al_sym("apple"),
      sexp(al_sym("call-void"), "rt_pal_fcntl_nonblock", al_sym("lfd"), int64_t{1})
    ),
    sexp(al_sym("portable"), sexp(al_sym("progn")))
  ), sexp(
    al_sym("while"),
    sexp(al_sym("=="), int64_t{1}, int64_t{1}),
    sexp(al_sym("call-void"), "rt_w2p_reap_dead_threads"),
    sexp(
      al_sym("impl"),
      sexp(
        al_sym("apple"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_lib_stopping")),
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(al_sym("break"))
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("pfd")),
          int64_t{0},
          sexp(al_sym("trunc"), al_sym("i32"), al_sym("lfd"))
        ),
        sexp(
          al_sym("store"),
          al_sym("i16"),
          sexp(al_sym("i64->ptr"), al_sym("pfd")),
          int64_t{4},
          sexp(al_sym("trunc"), al_sym("i16"), int64_t{1})
        ),
        sexp(
          al_sym("store"),
          al_sym("i16"),
          sexp(al_sym("i64->ptr"), al_sym("pfd")),
          int64_t{6},
          sexp(al_sym("trunc"), al_sym("i16"), int64_t{0})
        ),
        sexp(
          al_sym("$x3"),
          sexp(al_sym("i64->ptr"), al_sym("pts")),
          int64_t{0},
          int64_t{0},
          int64_t{8},
          int64_t{100000000}
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("prc"),
            sexp(
              al_sym("sys"),
              al_sym("ppoll"),
              al_sym("pfd"),
              int64_t{1},
              al_sym("pts"),
              int64_t{0},
              int64_t{8}
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("prc"), int64_t{0}),
              sexp(al_sym("=="), al_sym("prc"), int64_t{-4})
            ),
            sexp(al_sym("continue"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_lib_stopping")),
              int64_t{0}
            ),
            int64_t{0}
          ),
          sexp(al_sym("break"))
        )
      ),
      sexp(al_sym("portable"), sexp(al_sym("progn")))
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("cfd"),
          al_sym("i64"),
          sexp(
            al_sym("sys"),
            al_sym("accept4"),
            al_sym("lfd"),
            int64_t{0},
            int64_t{0},
            int64_t{524288}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("cfd"), int64_t{-4}),
        sexp(al_sym("continue"))
      ),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("apple"),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("cfd"), int64_t{-11}),
            sexp(al_sym("continue"))
          )
        ),
        sexp(al_sym("portable"), sexp(al_sym("progn")))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("<"), al_sym("cfd"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("cfd"), int64_t{-9}),
              sexp(al_sym("=="), al_sym("cfd"), int64_t{-22}),
              sexp(al_sym("=="), al_sym("cfd"), int64_t{-88})
            ),
            sexp(al_sym("break"))
          ),
          sexp(al_sym("sys-void"), al_sym("nanosleep"), al_sym("ts_i"), int64_t{0}),
          sexp(al_sym("continue"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("call"), "rt_w2p_hs_reg", al_sym("cfd")), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("sys-void"), al_sym("close"), al_sym("cfd")),
          sexp(al_sym("continue"))
        )
      ),
      sexp(
        al_sym("sys-void"),
        al_sym("setsockopt"),
        al_sym("cfd"),
        int64_t{6},
        int64_t{1},
        al_sym("one_i"),
        int64_t{4}
      ),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("apple"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("tc"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w2p_alloc_thread_tc",
                  int64_t{0},
                  int64_t{3},
                  int64_t{0},
                  int64_t{0},
                  int64_t{0},
                  int64_t{0},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("tc"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call"), "rt_w2p_hs_rel", al_sym("cfd")),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("cfd")),
                sexp(al_sym("continue"))
              )
            ),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("tc")),
              int64_t{584},
              int64_t{0},
              int64_t{592},
              int64_t{0}
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("tid"),
                sexp(
                  al_sym("call"),
                  "rt_pal_thread_spawn_tc_lib",
                  sexp(al_sym("sym-addr"), "rt_w2p_tcp_conn_loop"),
                  al_sym("cfd"),
                  al_sym("tc"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
                  int64_t{1}
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("tid"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("tc"), int64_t{131072}),
                  sexp(al_sym("call"), "rt_w2p_hs_rel", al_sym("cfd")),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("cfd"))
                )
              )
            )
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("stk"),
                al_sym("i64"),
                sexp(
                  al_sym("sys"),
                  al_sym("mmap"),
                  int64_t{0},
                  int64_t{2097152},
                  int64_t{3},
                  int64_t{34},
                  int64_t{-1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("stk"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("stk"), int64_t{-4096})
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call"), "rt_w2p_hs_rel", al_sym("cfd")),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("cfd")),
                sexp(al_sym("continue"))
              )
            ),
            sexp(al_sym("sys-void"), al_sym("mprotect"), al_sym("stk"), int64_t{4096}, int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("tc"),
                  al_sym("i64"),
                  sexp(
                    al_sym("call"),
                    "rt_w2p_alloc_thread_tc",
                    int64_t{0},
                    int64_t{3},
                    int64_t{0},
                    sexp(al_sym("+"), al_sym("stk"), int64_t{131072}),
                    int64_t{0},
                    int64_t{0},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("tc"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("stk"), int64_t{2097152}),
                  sexp(al_sym("call"), "rt_w2p_hs_rel", al_sym("cfd")),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("cfd")),
                  sexp(al_sym("continue"))
                )
              ),
              sexp(
                al_sym("$x3"),
                sexp(al_sym("i64->ptr"), al_sym("tc")),
                int64_t{584},
                al_sym("stk"),
                int64_t{592},
                int64_t{2097152}
              ),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("tid"),
                  sexp(
                    al_sym("call"),
                    "rt_pal_spawn_thread",
                    sexp(al_sym("sym-addr"), "rt_w2p_tcp_conn_loop"),
                    al_sym("cfd"),
                    al_sym("stk"),
                    int64_t{2097152},
                    al_sym("tc"),
                    int64_t{1}
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("u>"), al_sym("tid"), int64_t{-4096}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("tc"), int64_t{131072}),
                    sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("stk"), int64_t{2097152}),
                    sexp(al_sym("call"), "rt_w2p_hs_rel", al_sym("cfd")),
                    sexp(al_sym("sys-void"), al_sym("close"), al_sym("cfd"))
                  )
                )
              )
            )
          )
        )
      )
    )
  ), sexp(
    al_sym("let"),
    sexp(sexp(al_sym("tc"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
    sexp(
      al_sym("call-void"),
      "rt_w2p_dead_push",
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("tc")),
        int64_t{584}
      ),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("tc")),
        int64_t{592}
      ),
      al_sym("tc"),
      sexp(al_sym("call"), "rt_pal_thread_handle")
    )
  ))));
}

/// Compact Wave 2 parallel TCP/socket routines (part 8).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_8() {
  return sexp(sexp(al_sym("routine"), "rt_b_node_listen", sexp(sexp(al_sym("node_id"), al_sym("val")), sexp(al_sym("port"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(
      al_sym("progn"),
      sexp(
        al_sym("call-void"),
        "rt_fatal_str",
        sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
      ),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("$x9"), sexp(
    al_sym("wn"),
    sexp(al_sym("val->i64"), al_sym("node_id")),
    al_sym("wp"),
    sexp(al_sym("val->i64"), al_sym("port"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{0})
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_not_num"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("$x9"), sexp(
    al_sym("ni"),
    sexp(al_sym("sar"), al_sym("wn"), int64_t{3}),
    al_sym("pi"),
    sexp(al_sym("sar"), al_sym("wp"), int64_t{3})
  ), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("or"),
      sexp(al_sym("=="), al_sym("ni"), int64_t{0}),
      sexp(al_sym("=="), al_sym("ni"), int64_t{4294967295LL})
    ),
    sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_id0")),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("ni"), int64_t{0}),
      sexp(al_sym("u>"), al_sym("ni"), int64_t{4294967295LL}),
      sexp(al_sym("<"), al_sym("pi"), int64_t{0}),
      sexp(al_sym(">"), al_sym("pi"), int64_t{65535})
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_prim_oob"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("let-mv"),
    sexp(sexp(al_sym("ck_p"), al_sym("i64")), sexp(al_sym("ck_l"), al_sym("i64"))),
    sexp(al_sym("call"), "rt_w2p_cookie_get"),
    sexp(
      al_sym("$x11"),
      sexp(al_sym("=="), al_sym("ck_p"), int64_t{0}),
      sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_cookie")),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("let"), sexp(sexp(al_sym("baddr"), al_sym("i64"), sexp(al_sym("call"), "rt_w2p_bind_addr"))), sexp(al_sym("call-void"), "rt_w2p_enter_multicore"), sexp(al_sym("call"), "rt_w2p_actor_ensure_self"), sexp(
    al_sym("store-rel"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
    int64_t{0},
    al_sym("ni")
  ), sexp(
    al_sym("store-rel"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_listen_port")),
    int64_t{0},
    al_sym("pi")
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("lid"),
        al_sym("i64"),
        sexp(
          al_sym("and"),
          sexp(al_sym("tc-load"), al_sym("thread-kind")),
          int64_t{4294967295LL}
        )
      )
    ),
    sexp(
      al_sym("tc-store"),
      al_sym("thread-kind"),
      sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("ni"), int64_t{32}), al_sym("lid"))
    )
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("fd"),
        al_sym("i64"),
        sexp(al_sym("sys"), al_sym("socket"), int64_t{2}, int64_t{524289}, int64_t{0})
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_net_err")),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("one"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{4})),
        sexp(al_sym("sa"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))
      ),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        al_sym("one"),
        int64_t{0},
        sexp(al_sym("trunc"), al_sym("i32"), int64_t{1})
      ),
      sexp(
        al_sym("sys-void"),
        al_sym("setsockopt"),
        al_sym("fd"),
        int64_t{1},
        int64_t{2},
        sexp(al_sym("ptr->i64"), al_sym("one")),
        int64_t{4}
      ),
      sexp(
        al_sym("memset"),
        al_sym("sa"),
        sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
        int64_t{16}
      ),
      sexp(
        al_sym("store"),
        al_sym("i16"),
        al_sym("sa"),
        int64_t{0},
        sexp(al_sym("trunc"), al_sym("i16"), int64_t{2})
      ),
      sexp(
        al_sym("store"),
        al_sym("i8"),
        al_sym("sa"),
        int64_t{2},
        sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("shr"), al_sym("pi"), int64_t{8}))
      ),
      sexp(
        al_sym("store"),
        al_sym("i8"),
        al_sym("sa"),
        int64_t{3},
        sexp(al_sym("trunc"), al_sym("i8"), al_sym("pi"))
      ),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        al_sym("sa"),
        int64_t{4},
        sexp(al_sym("trunc"), al_sym("i32"), al_sym("baddr"))
      ),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("<"),
          sexp(
            al_sym("sys"),
            al_sym("bind"),
            al_sym("fd"),
            sexp(al_sym("ptr->i64"), al_sym("sa")),
            int64_t{16}
          ),
          int64_t{0}
        ),
        sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
        sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_net_err")),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("<"),
          sexp(al_sym("sys"), al_sym("listen"), al_sym("fd"), int64_t{64}),
          int64_t{0}
        ),
        sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
        sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_net_err")),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("store-rel"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_listen_fd")),
        int64_t{0},
        al_sym("fd")
      ),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("apple"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("tc"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w2p_alloc_thread_tc",
                  int64_t{0},
                  int64_t{3},
                  int64_t{0},
                  int64_t{0},
                  int64_t{0},
                  int64_t{0},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(al_sym("=="), al_sym("tc"), int64_t{0}),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
              ),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("tid"),
                sexp(
                  al_sym("call"),
                  "rt_pal_thread_spawn_tc_lib",
                  sexp(al_sym("sym-addr"), "rt_w2p_tcp_accept_loop"),
                  al_sym("fd"),
                  al_sym("tc"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
                  int64_t{1}
                )
              ),
              sexp(
                al_sym("$x11"),
                sexp(al_sym("<"), al_sym("tid"), int64_t{0}),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("tc"), int64_t{131072}),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
                sexp(
                  al_sym("call-void"),
                  "rt_fatal_str",
                  sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
                ),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            )
          ),
          sexp(al_sym("ret"), sexp(al_sym("true")))
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("stk"),
                al_sym("i64"),
                sexp(
                  al_sym("sys"),
                  al_sym("mmap"),
                  int64_t{0},
                  int64_t{2097152},
                  int64_t{3},
                  int64_t{34},
                  int64_t{-1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("stk"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("stk"), int64_t{-4096})
              ),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
              ),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(al_sym("sys-void"), al_sym("mprotect"), al_sym("stk"), int64_t{4096}, int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("tc"),
                  al_sym("i64"),
                  sexp(
                    al_sym("call"),
                    "rt_w2p_alloc_thread_tc",
                    int64_t{0},
                    int64_t{3},
                    int64_t{0},
                    sexp(al_sym("+"), al_sym("stk"), int64_t{131072}),
                    int64_t{0},
                    int64_t{0},
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("$x11"),
                sexp(al_sym("=="), al_sym("tc"), int64_t{0}),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("stk"), int64_t{2097152}),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
                sexp(
                  al_sym("call-void"),
                  "rt_fatal_str",
                  sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
                ),
                sexp(al_sym("ret"), sexp(nullptr))
              ),
              sexp(
                al_sym("$x3"),
                sexp(al_sym("i64->ptr"), al_sym("tc")),
                int64_t{584},
                al_sym("stk"),
                int64_t{592},
                int64_t{2097152}
              ),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("tid"),
                  sexp(
                    al_sym("call"),
                    "rt_pal_spawn_thread",
                    sexp(al_sym("sym-addr"), "rt_w2p_tcp_accept_loop"),
                    al_sym("fd"),
                    al_sym("stk"),
                    int64_t{2097152},
                    al_sym("tc"),
                    int64_t{1}
                  )
                ),
                sexp(
                  al_sym("$x11"),
                  sexp(al_sym("u>"), al_sym("tid"), int64_t{-4096}),
                  sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("tc"), int64_t{131072}),
                  sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("stk"), int64_t{2097152}),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
                  sexp(
                    al_sym("call-void"),
                    "rt_fatal_str",
                    sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
                  ),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              )
            ),
            sexp(al_sym("ret"), sexp(al_sym("true")))
          )
        )
      )
    )
  ))))));
}

/// Compact Wave 2 parallel TCP/socket routines (part 9).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_g_9() {
  return sexp(sexp(al_sym("routine"), "rt_b_node_connect", sexp(
    sexp(al_sym("node_id"), al_sym("val")),
    sexp(al_sym("host"), al_sym("val")),
    sexp(al_sym("port"), al_sym("val"))
  ), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{8}), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(
      al_sym("progn"),
      sexp(
        al_sym("call-void"),
        "rt_fatal_str",
        sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
      ),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("$x9"), sexp(
    al_sym("wn"),
    sexp(al_sym("val->i64"), al_sym("node_id")),
    al_sym("wh"),
    sexp(al_sym("val->i64"), al_sym("host")),
    al_sym("wp"),
    sexp(al_sym("val->i64"), al_sym("port"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{0})
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_not_num"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{2}),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_not_str"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("$x9"), sexp(
    al_sym("ni"),
    sexp(al_sym("sar"), al_sym("wn"), int64_t{3}),
    al_sym("pi"),
    sexp(al_sym("sar"), al_sym("wp"), int64_t{3})
  ), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("or"),
      sexp(al_sym("=="), al_sym("ni"), int64_t{0}),
      sexp(al_sym("=="), al_sym("ni"), int64_t{4294967295LL})
    ),
    sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_id0")),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("<"), al_sym("ni"), int64_t{0}),
      sexp(al_sym("u>"), al_sym("ni"), int64_t{4294967295LL}),
      sexp(al_sym("<"), al_sym("pi"), int64_t{1}),
      sexp(al_sym(">"), al_sym("pi"), int64_t{65535})
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_prim_oob"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("let-mv"),
    sexp(sexp(al_sym("ck_p"), al_sym("i64")), sexp(al_sym("ck_l"), al_sym("i64"))),
    sexp(al_sym("call"), "rt_w2p_cookie_get"),
    sexp(
      al_sym("$x11"),
      sexp(al_sym("=="), al_sym("ck_p"), int64_t{0}),
      sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_cookie")),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("call-void"), "rt_w2p_enter_multicore"), sexp(al_sym("call"), "rt_w2p_actor_ensure_self"), sexp(al_sym("$x8"), sexp(
    al_sym("ho"),
    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("host")), int64_t{2}),
    al_sym("hlen"),
    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ho")), int64_t{8}),
    al_sym("ip"),
    sexp(
      al_sym("call"),
      "rt_w2p_parse_ipv4",
      sexp(al_sym("+"), al_sym("ho"), int64_t{16}),
      al_sym("hlen")
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("<"), al_sym("ip"), int64_t{0}),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_net_err")),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("fd"),
        al_sym("i64"),
        sexp(al_sym("sys"), al_sym("socket"), int64_t{2}, int64_t{524289}, int64_t{0})
      )
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_net_err")),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("one"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{4})),
        sexp(al_sym("sa"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))
      ),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        al_sym("one"),
        int64_t{0},
        sexp(al_sym("trunc"), al_sym("i32"), int64_t{1})
      ),
      sexp(
        al_sym("sys-void"),
        al_sym("setsockopt"),
        al_sym("fd"),
        int64_t{6},
        int64_t{1},
        sexp(al_sym("ptr->i64"), al_sym("one")),
        int64_t{4}
      ),
      sexp(
        al_sym("memset"),
        al_sym("sa"),
        sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
        int64_t{16}
      ),
      sexp(
        al_sym("store"),
        al_sym("i16"),
        al_sym("sa"),
        int64_t{0},
        sexp(al_sym("trunc"), al_sym("i16"), int64_t{2})
      ),
      sexp(
        al_sym("store"),
        al_sym("i8"),
        al_sym("sa"),
        int64_t{2},
        sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("shr"), al_sym("pi"), int64_t{8}))
      ),
      sexp(
        al_sym("store"),
        al_sym("i8"),
        al_sym("sa"),
        int64_t{3},
        sexp(al_sym("trunc"), al_sym("i8"), al_sym("pi"))
      ),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        al_sym("sa"),
        int64_t{4},
        sexp(al_sym("trunc"), al_sym("i32"), al_sym("ip"))
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("crc"),
            sexp(
              al_sym("sys"),
              al_sym("connect"),
              al_sym("fd"),
              sexp(al_sym("ptr->i64"), al_sym("sa")),
              int64_t{16}
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("crc"), int64_t{-4}),
            sexp(al_sym("continue"))
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("<"), al_sym("crc"), int64_t{0}),
            sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_net_err")),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(al_sym("break"))
        )
      ),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("hrc"), sexp(al_sym("call"), "rt_w2p_nsec_client_hs", al_sym("fd"))),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("!="), al_sym("hrc"), int64_t{1}),
          sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("emsg"), al_sym("val"), sexp(al_sym("data"), "rt_d_w2p_msg_auth"))),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("=="), al_sym("hrc"), int64_t{2}),
              al_sym("emsg"),
              sexp(al_sym("data"), "rt_d_w2p_msg_nc_cap")
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("=="), al_sym("hrc"), int64_t{3}),
              al_sym("emsg"),
              sexp(al_sym("data"), "rt_d_w2p_msg_nc_to")
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("=="), al_sym("hrc"), int64_t{4}),
              al_sym("emsg"),
              sexp(al_sym("data"), "rt_d_w2p_msg_nc_sh")
            ),
            sexp(
              al_sym("$x15"),
              sexp(al_sym("=="), al_sym("hrc"), int64_t{5}),
              al_sym("emsg"),
              sexp(al_sym("data"), "rt_d_w2p_msg_nc_rst")
            ),
            sexp(al_sym("call-void"), "rt_fatal_str", al_sym("emsg"))
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("plk"),
          sexp(al_sym("sym-addr"), "rt_peer_lock"),
          al_sym("bkt"),
          sexp(al_sym("and"), al_sym("ni"), int64_t{255}),
          al_sym("bkts_i"),
          sexp(al_sym("sym-addr"), "rt_peer_buckets"),
          al_sym("new_p"),
          int64_t{0}
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("plk")),
        sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{64}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("bkts_i")),
                al_sym("bkt"),
                int64_t{8},
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
                al_sym("ni")
              ),
              sexp(al_sym("break"))
            ),
            sexp(
              al_sym("set!"),
              al_sym("cur"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("cur")),
                int64_t{24}
              )
            )
          ),
          sexp(
            al_sym("$x12"),
            al_sym("cur"),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{64}),
              sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
              sexp(al_sym("call-void"), "rt_spin_lock", sexp(al_sym("+"), al_sym("cur"), int64_t{16})),
              sexp(
                al_sym("$x9"),
                sexp(
                  al_sym("old_fd"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cur")),
                    int64_t{8}
                  )
                ),
                sexp(
                  al_sym("store-rel"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("cur")),
                  int64_t{8},
                  al_sym("fd")
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("old_fd"), int64_t{0}),
                  sexp(al_sym("sys-void"), al_sym("close"), al_sym("old_fd"))
                )
              ),
              sexp(
                al_sym("call-void"),
                "rt_spin_unlock",
                sexp(al_sym("+"), al_sym("cur"), int64_t{16})
              ),
              sexp(al_sym("ret"), sexp(al_sym("true")))
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("new_p"),
            sexp(al_sym("call"), "rt_perm_alloc_try", int64_t{32})
          ),
          sexp(
            al_sym("$x13"),
            al_sym("new_p"),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{64}),
              sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
              sexp(al_sym("call-void"), "rt_gc_oom"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("np"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("new_p")))),
            sexp(al_sym("store"), al_sym("i64"), al_sym("np"), int64_t{0}, al_sym("ni")),
            sexp(al_sym("store-rel"), al_sym("i64"), al_sym("np"), int64_t{8}, al_sym("fd")),
            sexp(
              al_sym("$x3"),
              al_sym("np"),
              int64_t{16},
              int64_t{0},
              int64_t{24},
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("bkts_i")),
                al_sym("bkt"),
                int64_t{8},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("bkts_i")),
              al_sym("bkt"),
              int64_t{8},
              int64_t{0},
              al_sym("new_p")
            )
          ),
          sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{64}),
          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
          sexp(al_sym("ret"), sexp(al_sym("true")))
        )
      )
    )
  ))))));
}

/// Compact Wave 2 parallel pool-grow routines (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_grow_g_1() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_w2p_pool_cap_of",
    sexp(sexp(al_sym("ncpu"), al_sym("i64"))),
    al_sym("i64"),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("lim"), int64_t{7}),
      sexp(
        al_sym("impl"),
        sexp(al_sym("static"), sexp(al_sym("set!"), al_sym("lim"), int64_t{15})),
        sexp(al_sym("portable"), sexp(al_sym("progn")))
      ),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("if"),
          sexp(al_sym("<="), al_sym("ncpu"), int64_t{1}),
          int64_t{1},
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("ncpu"), al_sym("lim")),
            al_sym("lim"),
            sexp(al_sym("-"), al_sym("ncpu"), int64_t{1})
          )
        )
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_pool_chunk_workers",
    nullptr,
    al_sym("i64"),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("cap"),
        sexp(
          al_sym("shr"),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_inited")),
            int64_t{0}
          ),
          int64_t{8}
        )
      ),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("cap"), int64_t{15}),
          int64_t{15},
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("cap"), int64_t{1}),
            int64_t{1},
            al_sym("cap")
          )
        )
      )
    )
  ), sexp(al_sym("routine"), "rt_w2p_pool_grow", sexp(sexp(al_sym("want"), al_sym("i64"))), al_sym("->"), nullptr, sexp(al_sym("attrs"), al_sym("noguard")), sexp(al_sym("$x8"), sexp(
    al_sym("iv"),
    sexp(
      al_sym("load-acq"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_inited")),
      int64_t{0}
    ),
    al_sym("cap"),
    sexp(al_sym("shr"), al_sym("iv"), int64_t{8}),
    al_sym("tgt"),
    sexp(
      al_sym("if"),
      sexp(al_sym("<"), al_sym("want"), al_sym("cap")),
      al_sym("want"),
      al_sym("cap")
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("<="),
      al_sym("tgt"),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
        int64_t{0}
      )
    ),
    sexp(al_sym("ret"))
  ), sexp(al_sym("$x9"), sexp(al_sym("plk"), sexp(al_sym("sym-addr"), "rt_pool_lock")), sexp(al_sym("call-void"), "rt_spin_lock", al_sym("plk")), sexp(al_sym("let-mv"), sexp(sexp(al_sym("wsz0"), al_sym("i64")), sexp(al_sym("mfl0"), al_sym("i64"))), sexp(al_sym("call"), "rt_w2p_pool_nursery_sz"), sexp(al_sym("$x9"), sexp(
    al_sym("nw"),
    sexp(
      al_sym("load-acq"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
      int64_t{0}
    ),
    al_sym("nid"),
    sexp(
      al_sym("load-acq"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
      int64_t{0}
    ),
    al_sym("failed"),
    int64_t{0}
  ), sexp(al_sym("while"), sexp(al_sym("<"), al_sym("nw"), al_sym("tgt")), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("blk"),
      sexp(
        al_sym("sys"),
        al_sym("mmap"),
        int64_t{0},
        int64_t{2228224},
        int64_t{3},
        int64_t{34},
        int64_t{-1},
        int64_t{0}
      ),
      al_sym("ns"),
      int64_t{0},
      al_sym("wsz"),
      al_sym("wsz0"),
      al_sym("mfl"),
      al_sym("mfl0")
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<="), al_sym("blk"), int64_t{0}),
        sexp(al_sym("u>"), al_sym("blk"), int64_t{-4096})
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
        sexp(al_sym("break"))
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("<"),
        sexp(al_sym("sys"), al_sym("mprotect"), al_sym("blk"), int64_t{4096}, int64_t{0}),
        int64_t{0}
      ),
      sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("blk"), int64_t{2228224}),
      sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
      sexp(al_sym("break"))
    ),
    sexp(
      al_sym("set!"),
      al_sym("ns"),
      sexp(
        al_sym("sys"),
        al_sym("mmap"),
        int64_t{0},
        al_sym("wsz"),
        int64_t{3},
        al_sym("mfl"),
        int64_t{-1},
        int64_t{0}
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("and"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<="), al_sym("ns"), int64_t{0}),
          sexp(al_sym("u>"), al_sym("ns"), int64_t{-4096})
        ),
        sexp(al_sym("!="), al_sym("mfl"), int64_t{34})
      ),
      sexp(
        al_sym("$x10"),
        al_sym("wsz"),
        int64_t{16777216},
        al_sym("mfl"),
        int64_t{34},
        al_sym("ns"),
        sexp(
          al_sym("sys"),
          al_sym("mmap"),
          int64_t{0},
          al_sym("wsz"),
          int64_t{3},
          int64_t{34},
          int64_t{-1},
          int64_t{0}
        )
      )
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<="), al_sym("ns"), int64_t{0}),
        sexp(al_sym("u>"), al_sym("ns"), int64_t{-4096})
      ),
      sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("blk"), int64_t{2228224}),
      sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
      sexp(al_sym("break"))
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("mfl"), int64_t{16418}),
      sexp(al_sym("call-void"), "rt_w1s_thp_hint", al_sym("ns"), al_sym("wsz"), int64_t{0})
    ),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("os"), int64_t{0}, al_sym("oe"), int64_t{0}),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("mfl"), int64_t{16418}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("osz"),
            sexp(al_sym("shl"), al_sym("wsz"), int64_t{1}),
            al_sym("om"),
            sexp(
              al_sym("sys"),
              al_sym("mmap"),
              int64_t{0},
              al_sym("osz"),
              int64_t{3},
              int64_t{16418},
              int64_t{-1},
              int64_t{0}
            )
          ),
          sexp(
            al_sym("$x11"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">"), al_sym("om"), int64_t{0}),
              sexp(al_sym("u<="), al_sym("om"), int64_t{-4096})
            ),
            sexp(
              al_sym("$x10"),
              al_sym("os"),
              al_sym("om"),
              al_sym("oe"),
              sexp(al_sym("+"), al_sym("om"), al_sym("osz"))
            )
          )
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("lid"),
            sexp(al_sym("call"), "rt_w2p_alloc_local_id"),
            al_sym("tc"),
            sexp(al_sym("+"), al_sym("blk"), int64_t{2097152})
          ),
          sexp(al_sym("tp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("tc")))
        ),
        sexp(
          al_sym("$x3"),
          al_sym("tp"),
          int64_t{0},
          al_sym("tc"),
          int64_t{8},
          sexp(
            al_sym("or"),
            sexp(al_sym("shl"), al_sym("nid"), int64_t{32}),
            sexp(al_sym("and"), al_sym("lid"), int64_t{4294967295LL})
          ),
          int64_t{16},
          al_sym("ns"),
          int64_t{24},
          sexp(al_sym("+"), al_sym("ns"), al_sym("wsz")),
          int64_t{32},
          al_sym("wsz"),
          int64_t{40},
          al_sym("os"),
          int64_t{48},
          al_sym("oe"),
          int64_t{56},
          al_sym("os"),
          int64_t{64},
          int64_t{0},
          int64_t{72},
          int64_t{0},
          int64_t{80},
          al_sym("wsz"),
          int64_t{120},
          int64_t{0},
          int64_t{136},
          int64_t{0}
        ),
        sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{232}, sexp(nullptr)),
        sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{240}, sexp(nullptr)),
        sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{248}, sexp(nullptr)),
        sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{256}, sexp(nullptr)),
        sexp(
          al_sym("$x3"),
          al_sym("tp"),
          int64_t{272},
          int64_t{2},
          int64_t{504},
          sexp(al_sym("+"), al_sym("blk"), int64_t{131072})
        ),
        sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{65480}, sexp(nullptr)),
        sexp(al_sym("store"), al_sym("i64"), al_sym("tp"), int64_t{69648}, int64_t{0}),
        sexp(
          al_sym("store-rel"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
          int64_t{0},
          sexp(al_sym("+"), al_sym("nw"), int64_t{1})
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("tid"), int64_t{0}),
          sexp(
            al_sym("impl"),
            sexp(
              al_sym("apple"),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("hout"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
                  al_sym("rc"),
                  sexp(
                    al_sym("call"),
                    "rt_pal_thread_spawn_tc_lib",
                    sexp(al_sym("sym-addr"), "rt_pool_worker_entry"),
                    int64_t{0},
                    al_sym("tc"),
                    al_sym("hout"),
                    int64_t{0}
                  )
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("tid"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
                    al_sym("rc"),
                    sexp(al_sym("$x13"), sexp(al_sym("load-acq"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_lib_init_state")), int64_t{0}), int64_t{0}, sexp(al_sym("$x20"), sexp(al_sym("$x6"), al_sym("hout"), int64_t{0}), int64_t{1}, int64_t{63}))
                  )
                )
              )
            ),
            sexp(
              al_sym("android"),
              sexp(
                al_sym("$x8"),
                sexp(
                  al_sym("hout"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
                  al_sym("rc"),
                  sexp(
                    al_sym("call"),
                    "rt_pal_thread_spawn_tc",
                    sexp(al_sym("sym-addr"), "rt_pool_worker_entry"),
                    int64_t{0},
                    al_sym("tc"),
                    al_sym("hout")
                  )
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("tid"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
                    al_sym("rc"),
                    sexp(al_sym("$x6"), al_sym("hout"), int64_t{0})
                  )
                )
              )
            ),
            sexp(
              al_sym("portable"),
              sexp(
                al_sym("set!"),
                al_sym("tid"),
                sexp(
                  al_sym("call"),
                  "rt_pal_spawn_thread",
                  sexp(al_sym("sym-addr"), "rt_pool_worker_entry"),
                  int64_t{0},
                  al_sym("blk"),
                  int64_t{2097152},
                  al_sym("tc"),
                  int64_t{0}
                )
              )
            )
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("u>"), al_sym("tid"), int64_t{-4096}),
            sexp(
              al_sym("store-rel"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
              int64_t{0},
              al_sym("nw")
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("os"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("oe"), al_sym("os"))
              ),
              sexp(
                al_sym("sys-void"),
                al_sym("munmap"),
                al_sym("os"),
                sexp(al_sym("-"), al_sym("oe"), al_sym("os"))
              )
            ),
            sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("ns"), al_sym("wsz")),
            sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("blk"), int64_t{2228224}),
            sexp(al_sym("set!"), al_sym("failed"), int64_t{1}),
            sexp(al_sym("break"))
          ),
          sexp(
            al_sym("impl"),
            sexp(al_sym("static"), sexp(al_sym("progn"))),
            sexp(
              al_sym("linux"),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("ep"),
                    al_sym("ptr"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_lib_pool_thr"), sexp(al_sym("shl"), al_sym("nw"), int64_t{4})))
                  )
                ),
                sexp(al_sym("$x3"), al_sym("ep"), int64_t{0}, al_sym("tid"), int64_t{8}, al_sym("tc"))
              )
            ),
            sexp(
              al_sym("android"),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("ep"),
                    al_sym("ptr"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_lib_pool_thr"), sexp(al_sym("shl"), al_sym("nw"), int64_t{4})))
                  )
                ),
                sexp(al_sym("$x3"), al_sym("ep"), int64_t{0}, al_sym("tid"), int64_t{8}, al_sym("tc"))
              )
            ),
            sexp(
              al_sym("apple"),
              sexp(
                al_sym("$x12"),
                al_sym("tid"),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("ep"), al_sym("ptr"), sexp(al_sym("i64->ptr"), sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_lib_pool_thr"), sexp(al_sym("shl"), al_sym("nw"), int64_t{4}))))),
                  sexp(al_sym("$x3"), al_sym("ep"), int64_t{0}, al_sym("tid"), int64_t{8}, al_sym("tc"))
                )
              )
            )
          )
        )
      )
    ),
    sexp(al_sym("$x23"), al_sym("nw"), int64_t{1})
  )), sexp(
    al_sym("$x12"),
    al_sym("failed"),
    sexp(
      al_sym("store-rel"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_inited")),
      int64_t{0},
      sexp(al_sym("$x20"), int64_t{1}, al_sym("nw"), int64_t{8})
    )
  ), sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk"))))))));
}

/// Compact Wave 2 parallel pool-grow routines (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_grow_g_2() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_park_trim",
      sexp(sexp(al_sym("$x7"), al_sym("trim_gen"), al_sym("gen"))),
      al_sym("i64"),
      sexp(
        al_sym("impl"),
        sexp(al_sym("static"), sexp(al_sym("progn"))),
        sexp(al_sym("portable"), sexp(al_sym("ret"), int64_t{-1}))
      ),
      sexp(
        al_sym("$x14"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("trim_gen"), int64_t{0}),
          sexp(al_sym("=="), al_sym("trim_gen"), al_sym("gen"))
        ),
        al_sym("trim_gen")
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_opt_sbworker")),
            int64_t{0}
          ),
          int64_t{0}
        ),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("ns"),
          sexp(al_sym("tc-load"), al_sym("nursery-start")),
          al_sym("ne"),
          sexp(al_sym("tc-load"), al_sym("nursery-end")),
          al_sym("os"),
          sexp(al_sym("tc-load"), al_sym("old-start")),
          al_sym("oe"),
          sexp(al_sym("tc-load"), al_sym("old-end")),
          al_sym("ks"),
          sexp(
            al_sym("and"),
            sexp(al_sym("+"), al_sym("ns"), int64_t{3145727}),
            int64_t{-2097152}
          ),
          al_sym("nlen"),
          sexp(al_sym("and"), sexp(al_sym("-"), al_sym("ne"), al_sym("ks")), int64_t{-4096}),
          al_sym("olen"),
          sexp(al_sym("and"), sexp(al_sym("-"), al_sym("oe"), al_sym("os")), int64_t{-4096})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("ns"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("u>"), al_sym("ne"), al_sym("ks")),
            sexp(al_sym(">"), al_sym("nlen"), int64_t{0})
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("sys"), al_sym("madvise"), al_sym("ks"), al_sym("nlen"), int64_t{4}),
            sexp(al_sym("ret"), int64_t{-1})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("os"), int64_t{0}),
            sexp(al_sym("u>"), al_sym("oe"), al_sym("os")),
            sexp(al_sym(">"), al_sym("olen"), int64_t{0})
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("sys"), al_sym("madvise"), al_sym("os"), al_sym("olen"), int64_t{4}),
            sexp(al_sym("ret"), int64_t{-1})
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_w2p_poa_drop",
          sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{69952})
        ),
        sexp(al_sym("ret"), al_sym("gen"))
      )
    )
  );
}

/// Raw compact cross-thread transfer routine group for w2_par_tcp.
// local
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_raw() {
  return al_append(xa_air_rt_w2p_xfer_g_1(), al_append(xa_air_rt_w2p_xfer_g_2(), al_append(xa_air_rt_w2p_xfer_g_3(), al_append(xa_air_rt_w2p_xfer_g_4(), al_append(xa_air_rt_w2p_xfer_g_5(), al_append(xa_air_rt_w2p_xfer_g_6(), al_append(xa_air_rt_w2p_xfer_g_7(), xa_air_rt_w2p_xfer_g_8())))))));
}

/// Raw compact TCP/socket routine group for w2_par_tcp.
// local
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_raw() {
  return al_append(xa_air_rt_w2p_tcp_g_1(), al_append(xa_air_rt_w2p_tcp_g_2(), al_append(xa_air_rt_w2p_tcp_g_3(), al_append(xa_air_rt_w2p_tcp_g_4(), al_append(xa_air_rt_w2p_tcp_g_5(), al_append(xa_air_rt_w2p_tcp_g_6(), al_append(xa_air_rt_w2p_tcp_g_7(), al_append(xa_air_rt_w2p_tcp_g_8(), xa_air_rt_w2p_tcp_g_9()))))))));
}

/// Raw compact pool-grow routine group for w2_par_tcp.
// local
[[nodiscard]] AlVal xa_air_rt_w2p_grow_raw() {
  return al_append(xa_air_rt_w2p_grow_g_1(), xa_air_rt_w2p_grow_g_2());
}

/// Public export returning Wave 2 parallel cross-thread transfer Alien-S v2 routines (eagerly expanded).
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_routines() {
  return xa_air_rt_w1n_expand_list(
    xa_air_rt_w2p_xfer_raw(),
    nullptr,
    xa_air_rt_w1n_stmpl(),
    nullptr
  );
}

/// Lazy cross-thread transfer routines expanded on demand only when reachable.
[[nodiscard]] AlVal xa_air_rt_w2p_xfer_routines_lazy() {
  return xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_xfer_raw(), al_sym("w2p"), nullptr, nullptr);
}

/// Public export returning Wave 2 parallel TCP/socket Alien-S v2 routines (eagerly expanded).
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_routines() {
  return xa_air_rt_w1n_expand_list(
    xa_air_rt_w2p_tcp_raw(),
    nullptr,
    xa_air_rt_w1n_stmpl(),
    nullptr
  );
}

/// Lazy TCP/socket routines expanded on demand only when reachable.
[[nodiscard]] AlVal xa_air_rt_w2p_tcp_routines_lazy() {
  return xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_tcp_raw(), al_sym("w2p"), nullptr, nullptr);
}

/// Public export returning Wave 2 parallel pool-grow Alien-S v2 routines (eagerly expanded).
[[nodiscard]] AlVal xa_air_rt_w2p_pool_grow_routines() {
  return xa_air_rt_w1n_expand_list(
    xa_air_rt_w2p_grow_raw(),
    nullptr,
    xa_air_rt_w1n_stmpl(),
    nullptr
  );
}

/// Lazy pool-grow routines expanded on demand only when reachable.
[[nodiscard]] AlVal xa_air_rt_w2p_pool_grow_routines_lazy() {
  return xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_grow_raw(), al_sym("w2p"), nullptr, nullptr);
}

