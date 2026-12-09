// [Alien pure view (cpp) | 9 fns, 0 structs | 0 effectful]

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

/// Static data for AES-256-GCM-SIV and the lazily mapped non-moving SecretSlot table.
[[nodiscard]] AlVal xa_air_rt_w1d_siv_data() {
  return sexp(
    sexp(
      al_sym("data"),
      "rt_d_sslot_hdr",
      "raw",
      sexp(
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    sexp(
      al_sym("data"),
      "rt_d_sslot_bad",
      "string",
      "secret-slot: invalid handle, length, algorithm, or table full\n"
    )
  );
}

// local
[[nodiscard]] AlVal xa_air_rt_w1d_siv_core() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1d_siv_rev16",
      sexp(sexp(al_sym("src"), al_sym("i64")), sexp(al_sym("dst"), al_sym("ptr"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("sp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("src"))),
          sexp(al_sym("i"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), int64_t{16}),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("dst"),
            al_sym("i"),
            sexp(
              al_sym("load"),
              al_sym("i8"),
              al_sym("sp"),
              sexp(al_sym("-"), int64_t{15}, al_sym("i"))
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_siv_mulx_ghash",
      sexp(sexp(al_sym("h"), al_sym("ptr"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("lsb"),
            al_sym("i64"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("h"), int64_t{15})
              ),
              int64_t{1}
            )
          ),
          sexp(al_sym("mask"), al_sym("i64"), sexp(al_sym("-"), int64_t{0}, al_sym("lsb"))),
          sexp(al_sym("i"), al_sym("i64"), int64_t{15})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">"), al_sym("i"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("cur"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("h"), al_sym("i"))
                )
              ),
              sexp(
                al_sym("prev"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    al_sym("h"),
                    sexp(al_sym("-"), al_sym("i"), int64_t{1})
                  )
                )
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("h"),
              al_sym("i"),
              sexp(
                al_sym("trunc"),
                al_sym("i8"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("shr"), al_sym("cur"), int64_t{1}),
                  sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("prev"), int64_t{1}), int64_t{7})
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("-"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("b0"),
              al_sym("i64"),
              sexp(
                al_sym("shr"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("h"), int64_t{0})
                ),
                int64_t{1}
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("h"),
            int64_t{0},
            sexp(
              al_sym("trunc"),
              al_sym("i8"),
              sexp(al_sym("xor"), al_sym("b0"), sexp(al_sym("and"), int64_t{225}, al_sym("mask")))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_siv_pv_buf",
      sexp(
        sexp(al_sym("acc"), al_sym("ptr")),
        sexp(al_sym("h"), al_sym("ptr")),
        sexp(al_sym("p"), al_sym("i64")),
        sexp(al_sym("n"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("blk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("rev"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("off"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<="), sexp(al_sym("+"), al_sym("off"), int64_t{16}), al_sym("n")),
          sexp(
            al_sym("call-void"),
            "rt_w1d_siv_rev16",
            sexp(al_sym("+"), al_sym("p"), al_sym("off")),
            al_sym("rev")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("acc"),
            int64_t{0},
            sexp(
              al_sym("xor"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("acc"), int64_t{0}),
              sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("rev"), int64_t{0}))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("acc"),
            int64_t{8},
            sexp(
              al_sym("xor"),
              sexp(al_sym("load"), al_sym("i64"), al_sym("acc"), int64_t{8}),
              sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("rev"), int64_t{8}))
            )
          ),
          sexp(al_sym("call-void"), "rt_w1d_ghash_mul_sw", al_sym("acc"), al_sym("h")),
          sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), int64_t{16}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("off"), al_sym("n")),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("-"), al_sym("n"), al_sym("off")))),
            sexp(al_sym("store"), al_sym("i64"), al_sym("blk"), int64_t{0}, int64_t{0}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("blk"), int64_t{8}, int64_t{0}),
            sexp(
              al_sym("memcpy"),
              al_sym("blk"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("p"), al_sym("off"))),
              al_sym("rem")
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_siv_rev16",
              sexp(al_sym("ptr->i64"), al_sym("blk")),
              al_sym("rev")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("acc"),
              int64_t{0},
              sexp(
                al_sym("xor"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("acc"), int64_t{0}),
                sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("rev"), int64_t{0}))
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("acc"),
              int64_t{8},
              sexp(
                al_sym("xor"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("acc"), int64_t{8}),
                sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("rev"), int64_t{8}))
              )
            ),
            sexp(al_sym("call-void"), "rt_w1d_ghash_mul_sw", al_sym("acc"), al_sym("h"))
          )
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("blk"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rev"), int64_t{16})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_siv_ctr_sw",
      sexp(
        sexp(al_sym("rk"), al_sym("ptr")),
        sexp(al_sym("ctr"), al_sym("ptr")),
        sexp(al_sym("ip"), al_sym("i64")),
        sexp(al_sym("ilen"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("ks"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("off"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("off"), al_sym("ilen")),
          sexp(
            al_sym("call-void"),
            "rt_w1d_aes_enc_sw",
            al_sym("rk"),
            int64_t{14},
            sexp(al_sym("ptr->i64"), al_sym("ctr")),
            sexp(al_sym("ptr->i64"), al_sym("ks"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("c32"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i32"), al_sym("ctr"), int64_t{0})
                  ),
                  int64_t{1}
                )
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              al_sym("ctr"),
              int64_t{0},
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("c32"))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("-"), al_sym("ilen"), al_sym("off"))),
              sexp(al_sym("k"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("rem"), int64_t{16}),
              sexp(al_sym("set!"), al_sym("rem"), int64_t{16})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("k"), al_sym("rem")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("b"),
                    al_sym("i64"),
                    sexp(
                      al_sym("xor"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(
                            al_sym("i64->ptr"),
                            sexp(al_sym("+"), al_sym("ip"), sexp(al_sym("+"), al_sym("off"), al_sym("k")))
                          ),
                          int64_t{0}
                        )
                      ),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i8"), al_sym("ks"), al_sym("k"))
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("op"), sexp(al_sym("+"), al_sym("off"), al_sym("k")))
                  ),
                  int64_t{0},
                  sexp(al_sym("trunc"), al_sym("i8"), al_sym("b"))
                )
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
            )
          ),
          sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), int64_t{16}))
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ks"), int64_t{16})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_siv_tag_sw",
      sexp(
        sexp(al_sym("h"), al_sym("ptr")),
        sexp(al_sym("rk"), al_sym("ptr")),
        sexp(al_sym("np"), al_sym("i64")),
        sexp(al_sym("ap"), al_sym("i64")),
        sexp(al_sym("alen"), al_sym("i64")),
        sexp(al_sym("pp"), al_sym("i64")),
        sexp(al_sym("plen"), al_sym("i64")),
        sexp(al_sym("out_tag"), al_sym("ptr"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("acc"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("accb"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("lblk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("s"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))
        ),
        sexp(al_sym("store"), al_sym("i64"), al_sym("acc"), int64_t{0}, int64_t{0}),
        sexp(al_sym("store"), al_sym("i64"), al_sym("acc"), int64_t{8}, int64_t{0}),
        sexp(
          al_sym("call-void"),
          "rt_w1d_siv_pv_buf",
          al_sym("acc"),
          al_sym("h"),
          al_sym("ap"),
          al_sym("alen")
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_siv_pv_buf",
          al_sym("acc"),
          al_sym("h"),
          al_sym("pp"),
          al_sym("plen")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("lblk"),
          int64_t{0},
          sexp(al_sym("shl"), al_sym("alen"), int64_t{3})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("lblk"),
          int64_t{8},
          sexp(al_sym("shl"), al_sym("plen"), int64_t{3})
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_siv_pv_buf",
          al_sym("acc"),
          al_sym("h"),
          sexp(al_sym("ptr->i64"), al_sym("lblk")),
          int64_t{16}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("accb"),
          int64_t{0},
          sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("acc"), int64_t{0}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("accb"),
          int64_t{8},
          sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("acc"), int64_t{8}))
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_siv_rev16",
          sexp(al_sym("ptr->i64"), al_sym("accb")),
          al_sym("s")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("s"),
          int64_t{0},
          sexp(
            al_sym("xor"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("s"), int64_t{0}),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("np")), int64_t{0})
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("s"),
          int64_t{8},
          sexp(
            al_sym("trunc"),
            al_sym("i32"),
            sexp(
              al_sym("xor"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("s"), int64_t{8})
              ),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), sexp(al_sym("i64->ptr"), al_sym("np")), int64_t{8})
              )
            )
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          al_sym("s"),
          int64_t{15},
          sexp(
            al_sym("trunc"),
            al_sym("i8"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i8"), al_sym("s"), int64_t{15})
              ),
              int64_t{127}
            )
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes_enc_sw",
          al_sym("rk"),
          int64_t{14},
          sexp(al_sym("ptr->i64"), al_sym("s")),
          sexp(al_sym("ptr->i64"), al_sym("out_tag"))
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("acc"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("accb"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("lblk"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("s"), int64_t{16})
      )
    )
  );
}

// local
[[nodiscard]] AlVal xa_air_rt_w1d_siv_drivers() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1d_aes256_gcm_siv_sw",
      sexp(sexp(al_sym("ctx"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("kp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{0})
          ),
          sexp(
            al_sym("np"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{8})
          ),
          sexp(
            al_sym("ap"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{16})
          ),
          sexp(
            al_sym("alen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{24})
          ),
          sexp(
            al_sym("ip"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{32})
          ),
          sexp(
            al_sym("ilen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{40})
          ),
          sexp(
            al_sym("op"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{48})
          ),
          sexp(
            al_sym("tagp"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{56})
          ),
          sexp(
            al_sym("isdec"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("ctx"), int64_t{64})
          ),
          sexp(al_sym("rk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{240})),
          sexp(al_sym("blk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("tmp"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("akey"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("ekey"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{32})),
          sexp(al_sym("h"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("ctr"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("etag"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("bi"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("ok"), al_sym("i64"), int64_t{1})
        ),
        sexp(al_sym("call-void"), "rt_w1d_aes256_expand_sw", al_sym("kp"), al_sym("rk")),
        sexp(
          al_sym("memcpy"),
          sexp(al_sym("ptr+"), al_sym("blk"), int64_t{4}),
          sexp(al_sym("i64->ptr"), al_sym("np")),
          int64_t{12}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("bi"), int64_t{6}),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("blk"),
            int64_t{0},
            sexp(al_sym("trunc"), al_sym("i32"), al_sym("bi"))
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_aes_enc_sw",
            al_sym("rk"),
            int64_t{14},
            sexp(al_sym("ptr->i64"), al_sym("blk")),
            sexp(al_sym("ptr->i64"), al_sym("tmp"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("bi"), int64_t{2}),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("akey"),
              sexp(al_sym("shl"), al_sym("bi"), int64_t{3}),
              sexp(al_sym("load"), al_sym("i64"), al_sym("tmp"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("ekey"),
              sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("bi"), int64_t{2}), int64_t{3}),
              sexp(al_sym("load"), al_sym("i64"), al_sym("tmp"), int64_t{0})
            )
          ),
          sexp(al_sym("set!"), al_sym("bi"), sexp(al_sym("+"), al_sym("bi"), int64_t{1}))
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes256_expand_sw",
          sexp(al_sym("ptr->i64"), al_sym("ekey")),
          al_sym("rk")
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_siv_rev16",
          sexp(al_sym("ptr->i64"), al_sym("akey")),
          al_sym("h")
        ),
        sexp(al_sym("call-void"), "rt_w1d_siv_mulx_ghash", al_sym("h")),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("h"),
          int64_t{0},
          sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("h"), int64_t{0}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("h"),
          int64_t{8},
          sexp(al_sym("bswap64"), sexp(al_sym("load"), al_sym("i64"), al_sym("h"), int64_t{8}))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("isdec"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("call-void"),
              "rt_w1d_siv_tag_sw",
              al_sym("h"),
              al_sym("rk"),
              al_sym("np"),
              al_sym("ap"),
              al_sym("alen"),
              al_sym("ip"),
              al_sym("ilen"),
              al_sym("etag")
            ),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), al_sym("tagp")),
              al_sym("etag"),
              int64_t{16}
            ),
            sexp(al_sym("memcpy"), al_sym("ctr"), al_sym("etag"), int64_t{16}),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("ctr"),
              int64_t{15},
              sexp(
                al_sym("trunc"),
                al_sym("i8"),
                sexp(
                  al_sym("or"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), al_sym("ctr"), int64_t{15})
                  ),
                  int64_t{128}
                )
              )
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_siv_ctr_sw",
              al_sym("rk"),
              al_sym("ctr"),
              al_sym("ip"),
              al_sym("ilen"),
              al_sym("op")
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("memcpy"),
              al_sym("ctr"),
              sexp(al_sym("i64->ptr"), al_sym("tagp")),
              int64_t{16}
            ),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("ctr"),
              int64_t{15},
              sexp(
                al_sym("trunc"),
                al_sym("i8"),
                sexp(
                  al_sym("or"),
                  sexp(
                    al_sym("zext"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i8"), al_sym("ctr"), int64_t{15})
                  ),
                  int64_t{128}
                )
              )
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_siv_ctr_sw",
              al_sym("rk"),
              al_sym("ctr"),
              al_sym("ip"),
              al_sym("ilen"),
              al_sym("op")
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_siv_tag_sw",
              al_sym("h"),
              al_sym("rk"),
              al_sym("np"),
              al_sym("ap"),
              al_sym("alen"),
              al_sym("op"),
              al_sym("ilen"),
              al_sym("etag")
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("call"),
                  "rt_w1d_aead_tag_eq",
                  sexp(al_sym("ptr->i64"), al_sym("etag")),
                  al_sym("tagp")
                ),
                int64_t{1}
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">"), al_sym("ilen"), int64_t{0}),
                  sexp(
                    al_sym("memset"),
                    sexp(al_sym("i64->ptr"), al_sym("op")),
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
                    al_sym("ilen")
                  )
                ),
                sexp(al_sym("set!"), al_sym("ok"), int64_t{0})
              )
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rk"), int64_t{240}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("blk"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("tmp"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("akey"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ekey"), int64_t{32}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("h"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ctr"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("etag"), int64_t{16}),
        sexp(al_sym("ret"), al_sym("ok"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_aes256_gcm_siv_run",
      sexp(
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("np"), al_sym("i64")),
        sexp(al_sym("ap"), al_sym("i64")),
        sexp(al_sym("alen"), al_sym("i64")),
        sexp(al_sym("ip"), al_sym("i64")),
        sexp(al_sym("ilen"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64")),
        sexp(al_sym("tagp"), al_sym("i64")),
        sexp(al_sym("isdec"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("flags"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags")),
          sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{80}))
        ),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ap")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("alen")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("ip")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{40}, al_sym("ilen")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{48}, al_sym("op")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{56}, al_sym("tagp")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{64}, al_sym("isdec")),
        sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{72}, al_sym("flags")),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("flags"), int64_t{2}), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("r"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_aead_aes256_gcm_siv_hw",
                  sexp(al_sym("ptr->i64"), al_sym("ctx"))
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("r"), int64_t{0}),
              sexp(al_sym("ret"), al_sym("r"))
            )
          )
        ),
        sexp(al_sym("ret"), sexp(al_sym("call"), "rt_w1d_aes256_gcm_siv_sw", al_sym("ctx")))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes256_gcm_siv_seal",
      sexp(
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("nonce"), al_sym("val")),
        sexp(al_sym("aad"), al_sym("val")),
        sexp(al_sym("pt"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("key"))),
          sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nonce"))),
          sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("aad"))),
          sexp(al_sym("wp"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("pt")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{2}),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{2}),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{2})
              )
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wk"), int64_t{2})),
              int64_t{8}
            ),
            int64_t{32}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_key")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wn"), int64_t{2})),
              int64_t{8}
            ),
            int64_t{12}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_nonce")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("alen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{2})),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("plen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wp"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym(">"), al_sym("plen"), int64_t{68719476736LL}),
              sexp(al_sym(">"), al_sym("alen"), int64_t{68719476736LL})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_too_long")),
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
                int64_t{1},
                sexp(al_sym("shr"), sexp(al_sym("+"), al_sym("alen"), al_sym("plen")), int64_t{4})
              )
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("out"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_str_alloc", sexp(al_sym("+"), al_sym("plen"), int64_t{16}))
              ),
              sexp(
                al_sym("op"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                  int64_t{16}
                )
              )
            ),
            sexp(
              al_sym("call"),
              "rt_w1d_aes256_gcm_siv_run",
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
                int64_t{16}
              ),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("nonce")), int64_t{2}),
                int64_t{16}
              ),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("aad")), int64_t{2}),
                int64_t{16}
              ),
              al_sym("alen"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("pt")), int64_t{2}),
                int64_t{16}
              ),
              al_sym("plen"),
              al_sym("op"),
              sexp(al_sym("+"), al_sym("op"), al_sym("plen")),
              int64_t{0}
            ),
            sexp(al_sym("ret"), al_sym("out"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes256_gcm_siv_open",
      sexp(
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("nonce"), al_sym("val")),
        sexp(al_sym("aad"), al_sym("val")),
        sexp(al_sym("ct"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("key"))),
          sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nonce"))),
          sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("aad"))),
          sexp(al_sym("wc"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("ct")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{2}),
              sexp(
                al_sym("or"),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{2}),
                sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wc"), int64_t{7}), int64_t{2})
              )
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wk"), int64_t{2})),
              int64_t{8}
            ),
            int64_t{32}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_key")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wn"), int64_t{2})),
              int64_t{8}
            ),
            int64_t{12}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_nonce")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("alen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{2})),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("clen0"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wc"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("clen0"), int64_t{16}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("clen"), al_sym("i64"), sexp(al_sym("-"), al_sym("clen0"), int64_t{16}))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym(">"), al_sym("clen"), int64_t{68719476736LL}),
                sexp(al_sym(">"), al_sym("alen"), int64_t{68719476736LL})
              ),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sb_charge",
                sexp(
                  al_sym("+"),
                  int64_t{1},
                  sexp(al_sym("shr"), sexp(al_sym("+"), al_sym("alen"), al_sym("clen")), int64_t{4})
                )
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", al_sym("clen"))),
                sexp(
                  al_sym("cp"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("ct")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("op"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("ok"),
                  al_sym("i64"),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_aes256_gcm_siv_run",
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
                      int64_t{16}
                    ),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("nonce")), int64_t{2}),
                      int64_t{16}
                    ),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("aad")), int64_t{2}),
                      int64_t{16}
                    ),
                    al_sym("alen"),
                    al_sym("cp"),
                    al_sym("clen"),
                    al_sym("op"),
                    sexp(al_sym("+"), al_sym("cp"), al_sym("clen")),
                    int64_t{1}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("ok"), int64_t{1}),
                sexp(al_sym("ret"), al_sym("out")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            )
          )
        )
      )
    )
  );
}

// local
[[nodiscard]] AlVal xa_air_rt_w1d_sslot_core() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1d_sslot_hdr",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noinline")),
      sexp(al_sym("ret"), sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_sslot_hdr")))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sslot_lock",
      nullptr,
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(al_sym("wasm32"), sexp(al_sym("ret"))),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("lp"),
                al_sym("ptr"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("call"), "rt_w1d_sslot_hdr"))
              )
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("=="), int64_t{1}, int64_t{1}),
              sexp(
                al_sym("let-mv"),
                sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
                sexp(al_sym("cas"), al_sym("i64"), al_sym("lp"), int64_t{0}, int64_t{0}, int64_t{1}),
                sexp(al_sym("if"), al_sym("ok"), sexp(al_sym("break")))
              ),
              sexp(al_sym("spin-hint"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sslot_unlock",
      nullptr,
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("impl"),
        sexp(al_sym("wasm32"), sexp(al_sym("ret"))),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("store-rel"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("call"), "rt_w1d_sslot_hdr")),
            int64_t{0},
            int64_t{0}
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sslot_table",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("hdr"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("call"), "rt_w1d_sslot_hdr"))
          ),
          sexp(
            al_sym("tbl"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("hdr"), int64_t{8})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("tbl"), int64_t{0}),
          sexp(al_sym("ret"), al_sym("tbl"))
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("m"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_pal_mmap_anon", int64_t{524288})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<="), al_sym("m"), int64_t{0}),
              sexp(al_sym("u>"), al_sym("m"), int64_t{-4096})
            ),
            sexp(al_sym("ret"), int64_t{0})
          ),
          sexp(al_sym("call"), "rt_pal_madvise", al_sym("m"), int64_t{524288}, int64_t{16}),
          sexp(al_sym("call"), "rt_pal_madvise", al_sym("m"), int64_t{524288}, int64_t{18}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("hdr"), int64_t{8}, al_sym("m")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("hdr"), int64_t{16}, int64_t{1}),
          sexp(al_sym("store"), al_sym("i64"), al_sym("hdr"), int64_t{24}, int64_t{0}),
          sexp(al_sym("ret"), al_sym("m"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sslot_alloc_copy",
      sexp(sexp(al_sym("src"), al_sym("i64")), sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("call-void"), "rt_w1d_sslot_lock"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("hdr"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("call"), "rt_w1d_sslot_hdr"))
          ),
          sexp(al_sym("tbl"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_sslot_table")),
          sexp(
            al_sym("cur"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("hdr"), int64_t{24})
          ),
          sexp(al_sym("k"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("h"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("tbl"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), int64_t{4096}),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("idx"),
                  al_sym("i64"),
                  sexp(al_sym("and"), sexp(al_sym("+"), al_sym("cur"), al_sym("k")), int64_t{4095})
                ),
                sexp(
                  al_sym("sp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("tbl"), sexp(al_sym("shl"), al_sym("idx"), int64_t{7}))
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), int64_t{0}),
                  int64_t{0}
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("g"),
                      al_sym("i64"),
                      sexp(al_sym("load"), al_sym("i64"), al_sym("hdr"), int64_t{16})
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("hdr"),
                    int64_t{16},
                    sexp(al_sym("+"), al_sym("g"), int64_t{1})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("hdr"),
                    int64_t{24},
                    sexp(al_sym("and"), sexp(al_sym("+"), al_sym("idx"), int64_t{1}), int64_t{4095})
                  ),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("sp"), int64_t{0}, al_sym("g")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("sp"), int64_t{8}, al_sym("n")),
                  sexp(
                    al_sym("memcpy"),
                    sexp(al_sym("ptr+"), al_sym("sp"), int64_t{16}),
                    sexp(al_sym("i64->ptr"), al_sym("src")),
                    al_sym("n")
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("h"),
                    sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("g"), int64_t{12}), al_sym("idx"))
                  ),
                  sexp(al_sym("set!"), al_sym("k"), int64_t{4096})
                ),
                sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
              )
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_w1d_sslot_unlock"),
        sexp(al_sym("ret"), al_sym("h"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sslot_read",
      sexp(sexp(al_sym("h"), al_sym("i64")), sexp(al_sym("dst"), al_sym("ptr"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("<="), al_sym("h"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("idx"), al_sym("i64"), sexp(al_sym("and"), al_sym("h"), int64_t{4095})),
          sexp(al_sym("gen"), al_sym("i64"), sexp(al_sym("shr"), al_sym("h"), int64_t{12})),
          sexp(al_sym("n"), al_sym("i64"), int64_t{-1})
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym(">="), al_sym("idx"), int64_t{4096}),
            sexp(al_sym("<="), al_sym("gen"), int64_t{0})
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(al_sym("call-void"), "rt_w1d_sslot_lock"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("tbl"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("call"), "rt_w1d_sslot_hdr")),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("tbl"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("sp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("tbl"), sexp(al_sym("shl"), al_sym("idx"), int64_t{7}))
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), int64_t{0}),
                  al_sym("gen")
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("set!"),
                    al_sym("n"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), int64_t{8})
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym(">="), al_sym("n"), int64_t{1}),
                      sexp(al_sym("<="), al_sym("n"), int64_t{96})
                    ),
                    sexp(
                      al_sym("memcpy"),
                      al_sym("dst"),
                      sexp(al_sym("ptr+"), al_sym("sp"), int64_t{16}),
                      al_sym("n")
                    ),
                    sexp(al_sym("set!"), al_sym("n"), int64_t{-1})
                  )
                )
              )
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_w1d_sslot_unlock"),
        sexp(al_sym("ret"), al_sym("n"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sslot_hmac_raw",
      sexp(
        sexp(al_sym("alg"), al_sym("i64")),
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("klen"), al_sym("i64")),
        sexp(al_sym("mp"), al_sym("i64")),
        sexp(al_sym("mlen"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("call-void"),
            "rt_hmac_sha256_raw",
            al_sym("kp"),
            al_sym("klen"),
            al_sym("mp"),
            al_sym("mlen"),
            al_sym("op")
          ),
          sexp(al_sym("ret"), int64_t{32})
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("olen"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("alg"), int64_t{2}),
              int64_t{48},
              int64_t{64}
            )
          ),
          sexp(al_sym("kblk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{128})),
          sexp(al_sym("ipad"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{128})),
          sexp(al_sym("opad"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{128})),
          sexp(al_sym("inner"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
          sexp(al_sym("obuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{192})),
          sexp(al_sym("i"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("memset"),
          al_sym("kblk"),
          sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
          int64_t{128}
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("klen"), int64_t{128}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha512_raw",
            al_sym("kp"),
            al_sym("klen"),
            sexp(al_sym("ptr->i64"), al_sym("kblk")),
            al_sym("olen")
          ),
          sexp(
            al_sym("memcpy"),
            al_sym("kblk"),
            sexp(al_sym("i64->ptr"), al_sym("kp")),
            al_sym("klen")
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), int64_t{128}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("b"),
                al_sym("i64"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), al_sym("kblk"), al_sym("i"))
                )
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("ipad"),
              al_sym("i"),
              sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("xor"), al_sym("b"), int64_t{54}))
            ),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("opad"),
              al_sym("i"),
              sexp(al_sym("trunc"), al_sym("i8"), sexp(al_sym("xor"), al_sym("b"), int64_t{92}))
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("ilen"), al_sym("i64"), sexp(al_sym("+"), int64_t{128}, al_sym("mlen"))),
            sexp(
              al_sym("ibuf"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<="), al_sym("ilen"), int64_t{512}),
                sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{512})),
                sexp(
                  al_sym("call"),
                  "rt_pal_mmap_anon",
                  sexp(al_sym("and"), sexp(al_sym("+"), al_sym("ilen"), int64_t{4095}), int64_t{-4096})
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<="), al_sym("ibuf"), int64_t{0}),
              sexp(al_sym("u>"), al_sym("ibuf"), int64_t{-4096})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kblk"), int64_t{128}),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ipad"), int64_t{128}),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("opad"), int64_t{128}),
              sexp(al_sym("ret"), int64_t{0})
            )
          ),
          sexp(
            al_sym("memcpy"),
            sexp(al_sym("i64->ptr"), al_sym("ibuf")),
            al_sym("ipad"),
            int64_t{128}
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("mlen"), int64_t{0}),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("ibuf"), int64_t{128})),
              sexp(al_sym("i64->ptr"), al_sym("mp")),
              al_sym("mlen")
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha512_raw",
            al_sym("ibuf"),
            al_sym("ilen"),
            sexp(al_sym("ptr->i64"), al_sym("inner")),
            al_sym("olen")
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_aead_zero_buf",
            sexp(al_sym("i64->ptr"), al_sym("ibuf")),
            sexp(al_sym("and"), sexp(al_sym("+"), al_sym("ilen"), int64_t{7}), int64_t{-8})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("ilen"), int64_t{512}),
            sexp(
              al_sym("call"),
              "rt_pal_munmap",
              al_sym("ibuf"),
              sexp(al_sym("and"), sexp(al_sym("+"), al_sym("ilen"), int64_t{4095}), int64_t{-4096})
            )
          )
        ),
        sexp(al_sym("memcpy"), al_sym("obuf"), al_sym("opad"), int64_t{128}),
        sexp(
          al_sym("memcpy"),
          sexp(al_sym("ptr+"), al_sym("obuf"), int64_t{128}),
          al_sym("inner"),
          al_sym("olen")
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_sha512_raw",
          sexp(al_sym("ptr->i64"), al_sym("obuf")),
          sexp(al_sym("+"), int64_t{128}, al_sym("olen")),
          al_sym("op"),
          al_sym("olen")
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kblk"), int64_t{128}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ipad"), int64_t{128}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("opad"), int64_t{128}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("inner"), int64_t{64}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("obuf"), int64_t{192}),
        sexp(al_sym("ret"), al_sym("olen"))
      )
    )
  );
}

// local
[[nodiscard]] AlVal xa_air_rt_w1d_sslot_builtins() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_from_bytes",
      sexp(sexp(al_sym("s"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("ws"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("s")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("ws"), int64_t{7}), int64_t{2}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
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
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("ws"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("n"), int64_t{1}),
              sexp(al_sym(">"), al_sym("n"), int64_t{96})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("h"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w1d_sslot_alloc_copy",
                  sexp(al_sym("+"), sexp(al_sym("-"), al_sym("ws"), int64_t{2}), int64_t{16}),
                  al_sym("n")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("h"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("h"), int64_t{3}))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_random",
      sexp(sexp(al_sym("nv"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nv")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wn"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("n"), int64_t{1}),
              sexp(al_sym(">"), al_sym("n"), int64_t{96})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("buf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
              sexp(al_sym("off"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("off"), al_sym("n")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("got"),
                    al_sym("i64"),
                    sexp(
                      al_sym("sys"),
                      al_sym("getrandom"),
                      sexp(al_sym("+"), sexp(al_sym("ptr->i64"), al_sym("buf")), al_sym("off")),
                      sexp(al_sym("-"), al_sym("n"), al_sym("off")),
                      int64_t{0}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("got"), int64_t{-4}),
                  sexp(al_sym("continue"))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<="), al_sym("got"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("buf"), int64_t{96}),
                    sexp(al_sym("call-void"), "rt_w1s_io_err"),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                ),
                sexp(al_sym("set!"), al_sym("off"), sexp(al_sym("+"), al_sym("off"), al_sym("got")))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("h"),
                  al_sym("i64"),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_sslot_alloc_copy",
                    sexp(al_sym("ptr->i64"), al_sym("buf")),
                    al_sym("n")
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("buf"), int64_t{96}),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("h"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("h"), int64_t{3}))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_len",
      sexp(sexp(al_sym("hv"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("tmp"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
            sexp(
              al_sym("n"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w1d_sslot_read",
                sexp(al_sym("sar"), al_sym("wh"), int64_t{3}),
                al_sym("tmp")
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("tmp"), int64_t{96}),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("n"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("n"), int64_t{3}))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_wipe",
      sexp(sexp(al_sym("hv"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("h"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wh"), int64_t{3})),
            sexp(al_sym("idx"), al_sym("i64"), sexp(al_sym("and"), al_sym("h"), int64_t{4095})),
            sexp(al_sym("gen"), al_sym("i64"), sexp(al_sym("shr"), al_sym("h"), int64_t{12})),
            sexp(al_sym("wiped"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym(">"), al_sym("h"), int64_t{0}),
              sexp(al_sym("<"), al_sym("idx"), int64_t{4096}),
              sexp(al_sym(">"), al_sym("gen"), int64_t{0})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w1d_sslot_lock"),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("tbl"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("call"), "rt_w1d_sslot_hdr")),
                      int64_t{8}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("tbl"), int64_t{0}),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("sp"),
                        al_sym("ptr"),
                        sexp(
                          al_sym("i64->ptr"),
                          sexp(al_sym("+"), al_sym("tbl"), sexp(al_sym("shl"), al_sym("idx"), int64_t{7}))
                        )
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("=="),
                        sexp(al_sym("load"), al_sym("i64"), al_sym("sp"), int64_t{0}),
                        al_sym("gen")
                      ),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("call-void"),
                          "rt_w1d_aead_zero_buf",
                          sexp(al_sym("ptr+"), al_sym("sp"), int64_t{16}),
                          int64_t{96}
                        ),
                        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("sp"), int64_t{8}, int64_t{0}),
                        sexp(al_sym("store-rel"), al_sym("i64"), al_sym("sp"), int64_t{0}, int64_t{0}),
                        sexp(al_sym("fence")),
                        sexp(al_sym("set!"), al_sym("wiped"), int64_t{1})
                      )
                    )
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_w1d_sslot_unlock")
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("wiped"), int64_t{1}),
            sexp(al_sym("ret"), sexp(al_sym("true"))),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        )
      )
    )
  );
}

// local
[[nodiscard]] AlVal xa_air_rt_w1d_sslot_aead() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_aead_seal",
      sexp(
        sexp(al_sym("algv"), al_sym("val")),
        sexp(al_sym("hv"), al_sym("val")),
        sexp(al_sym("nonce"), al_sym("val")),
        sexp(al_sym("aad"), al_sym("val")),
        sexp(al_sym("pt"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wa0"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("algv"))),
          sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv"))),
          sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nonce"))),
          sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("aad"))),
          sexp(al_sym("wp"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("pt")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa0"), int64_t{7}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{2}),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{2}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{2})
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("alg"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wa0"), int64_t{3})),
            sexp(al_sym("h"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wh"), int64_t{3}))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("alg"), int64_t{1}),
              sexp(al_sym(">"), al_sym("alg"), int64_t{4})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wn"), int64_t{2})),
                int64_t{8}
              ),
              int64_t{12}
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_nonce")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("alen"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{2})),
                  int64_t{8}
                )
              ),
              sexp(
                al_sym("plen"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wp"), int64_t{2})),
                  int64_t{8}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym(">"), al_sym("plen"), int64_t{68719476704LL}),
                sexp(al_sym(">"), al_sym("alen"), int64_t{68719476736LL})
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_too_long")),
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
                  int64_t{1},
                  sexp(al_sym("shr"), sexp(al_sym("+"), al_sym("alen"), al_sym("plen")), int64_t{4})
                )
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("out"),
                  al_sym("val"),
                  sexp(al_sym("call"), "rt_str_alloc", sexp(al_sym("+"), al_sym("plen"), int64_t{16}))
                ),
                sexp(
                  al_sym("wantk"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
                    int64_t{16},
                    int64_t{32}
                  )
                ),
                sexp(al_sym("kbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
                sexp(
                  al_sym("klen"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_w1d_sslot_read", al_sym("h"), al_sym("kbuf"))
                ),
                sexp(al_sym("kp"), al_sym("i64"), sexp(al_sym("ptr->i64"), al_sym("kbuf"))),
                sexp(
                  al_sym("np"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("nonce")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("ap"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("aad")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("pp"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("pt")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("op"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                    int64_t{16}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("klen"), al_sym("wantk")),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
                  sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
                  sexp(al_sym("=="), al_sym("alg"), int64_t{2})
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96}))),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ap")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("alen")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("pp")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{40}, al_sym("plen")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{48}, al_sym("op")),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("ctx"),
                    int64_t{56},
                    sexp(al_sym("+"), al_sym("op"), al_sym("plen"))
                  ),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{64}, int64_t{0}),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{80}, int64_t{12}),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_aes_gcm_dispatch",
                    al_sym("ctx"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
                      int64_t{10},
                      int64_t{14}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("alg"), int64_t{3}),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(al_sym("otk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
                      sexp(al_sym("done"), al_sym("i64"), int64_t{0})
                    ),
                    sexp(
                      al_sym("call-void"),
                      "rt_w1d_chacha20_block_sw",
                      al_sym("kp"),
                      al_sym("np"),
                      int64_t{0},
                      al_sym("otk")
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("!="),
                        sexp(al_sym("and"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"), int64_t{68}),
                        int64_t{0}
                      ),
                      sexp(
                        al_sym("let"),
                        sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{88}))),
                        sexp(
                          al_sym("call-void"),
                          "rt_w1d_cc_ctx_init",
                          al_sym("ctx"),
                          al_sym("kp"),
                          al_sym("np"),
                          al_sym("ap"),
                          al_sym("alen")
                        ),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("=="),
                            sexp(
                              al_sym("call"),
                              "rt_w1d_cc_aead_hw",
                              al_sym("ctx"),
                              al_sym("pp"),
                              al_sym("plen"),
                              al_sym("op"),
                              int64_t{0},
                              al_sym("otk")
                            ),
                            int64_t{1}
                          ),
                          sexp(al_sym("set!"), al_sym("done"), int64_t{1})
                        )
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("done"), int64_t{0}),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym(">"), al_sym("plen"), int64_t{0}),
                          sexp(
                            al_sym("call-void"),
                            "rt_w1d_chacha20_xor_sw",
                            al_sym("kp"),
                            al_sym("np"),
                            int64_t{1},
                            al_sym("pp"),
                            al_sym("plen"),
                            al_sym("op")
                          )
                        ),
                        sexp(
                          al_sym("call-void"),
                          "rt_w1d_poly1305_aead",
                          al_sym("otk"),
                          al_sym("ap"),
                          al_sym("alen"),
                          al_sym("op"),
                          al_sym("plen"),
                          sexp(al_sym("+"), al_sym("op"), al_sym("plen"))
                        ),
                        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("otk"), int64_t{64})
                      )
                    )
                  ),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_aes256_gcm_siv_run",
                    al_sym("kp"),
                    al_sym("np"),
                    al_sym("ap"),
                    al_sym("alen"),
                    al_sym("pp"),
                    al_sym("plen"),
                    al_sym("op"),
                    sexp(al_sym("+"), al_sym("op"), al_sym("plen")),
                    int64_t{0}
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
              sexp(al_sym("ret"), al_sym("out"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_aead_open",
      sexp(
        sexp(al_sym("algv"), al_sym("val")),
        sexp(al_sym("hv"), al_sym("val")),
        sexp(al_sym("nonce"), al_sym("val")),
        sexp(al_sym("aad"), al_sym("val")),
        sexp(al_sym("ct"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wa0"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("algv"))),
          sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv"))),
          sexp(al_sym("wn"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("nonce"))),
          sexp(al_sym("wa"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("aad"))),
          sexp(al_sym("wc"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("ct")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa0"), int64_t{7}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wn"), int64_t{7}), int64_t{2}),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa"), int64_t{7}), int64_t{2}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wc"), int64_t{7}), int64_t{2})
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("alg"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wa0"), int64_t{3})),
            sexp(al_sym("h"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wh"), int64_t{3}))
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("alg"), int64_t{1}),
              sexp(al_sym(">"), al_sym("alg"), int64_t{4})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wn"), int64_t{2})),
                int64_t{8}
              ),
              int64_t{12}
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_nonce")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("alen"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wa"), int64_t{2})),
                  int64_t{8}
                )
              ),
              sexp(
                al_sym("clen0"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wc"), int64_t{2})),
                  int64_t{8}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("clen0"), int64_t{16}),
                sexp(al_sym(">"), al_sym("alen"), int64_t{68719476736LL}),
                sexp(
                  al_sym(">"),
                  sexp(al_sym("-"), al_sym("clen0"), int64_t{16}),
                  int64_t{68719476704LL}
                )
              ),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sb_charge",
                sexp(
                  al_sym("+"),
                  int64_t{1},
                  sexp(
                    al_sym("shr"),
                    sexp(al_sym("+"), al_sym("alen"), sexp(al_sym("-"), al_sym("clen0"), int64_t{16})),
                    int64_t{4}
                  )
                )
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("clen"), al_sym("i64"), sexp(al_sym("-"), al_sym("clen0"), int64_t{16})),
                sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", al_sym("clen"))),
                sexp(
                  al_sym("wantk"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
                    int64_t{16},
                    int64_t{32}
                  )
                ),
                sexp(al_sym("kbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
                sexp(
                  al_sym("klen"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_w1d_sslot_read", al_sym("h"), al_sym("kbuf"))
                ),
                sexp(al_sym("kp"), al_sym("i64"), sexp(al_sym("ptr->i64"), al_sym("kbuf"))),
                sexp(
                  al_sym("np"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("nonce")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("ap"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("aad")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("cp"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("ct")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(
                  al_sym("op"),
                  al_sym("i64"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                sexp(al_sym("ok"), al_sym("i64"), int64_t{0})
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("klen"), al_sym("wantk")),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
                  sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
                  sexp(al_sym("=="), al_sym("alg"), int64_t{2})
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96}))),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{0}, al_sym("kp")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("np")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("ap")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{24}, al_sym("alen")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{32}, al_sym("cp")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{40}, al_sym("clen")),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{48}, al_sym("op")),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    al_sym("ctx"),
                    int64_t{56},
                    sexp(al_sym("+"), al_sym("cp"), al_sym("clen"))
                  ),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{64}, int64_t{1}),
                  sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{80}, int64_t{12}),
                  sexp(
                    al_sym("set!"),
                    al_sym("ok"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_aes_gcm_dispatch",
                      al_sym("ctx"),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
                        int64_t{10},
                        int64_t{14}
                      )
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("alg"), int64_t{3}),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(al_sym("otk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
                      sexp(al_sym("tag"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
                      sexp(al_sym("tried"), al_sym("i64"), int64_t{0})
                    ),
                    sexp(
                      al_sym("call-void"),
                      "rt_w1d_chacha20_block_sw",
                      al_sym("kp"),
                      al_sym("np"),
                      int64_t{0},
                      al_sym("otk")
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("!="),
                        sexp(al_sym("and"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"), int64_t{68}),
                        int64_t{0}
                      ),
                      sexp(
                        al_sym("let"),
                        sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{88}))),
                        sexp(
                          al_sym("call-void"),
                          "rt_w1d_cc_ctx_init",
                          al_sym("ctx"),
                          al_sym("kp"),
                          al_sym("np"),
                          al_sym("ap"),
                          al_sym("alen")
                        ),
                        sexp(
                          al_sym("set!"),
                          al_sym("ok"),
                          sexp(
                            al_sym("call"),
                            "rt_w1d_cc_aead_hw",
                            al_sym("ctx"),
                            al_sym("cp"),
                            al_sym("clen"),
                            al_sym("op"),
                            int64_t{1},
                            al_sym("otk")
                          )
                        ),
                        sexp(al_sym("set!"), al_sym("tried"), int64_t{1})
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("tried"), int64_t{0}),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("call-void"),
                          "rt_w1d_poly1305_aead",
                          al_sym("otk"),
                          al_sym("ap"),
                          al_sym("alen"),
                          al_sym("cp"),
                          al_sym("clen"),
                          sexp(al_sym("ptr->i64"), al_sym("tag"))
                        ),
                        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("otk"), int64_t{64}),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("=="),
                            sexp(
                              al_sym("call"),
                              "rt_w1d_aead_tag_eq",
                              sexp(al_sym("ptr->i64"), al_sym("tag")),
                              sexp(al_sym("+"), al_sym("cp"), al_sym("clen"))
                            ),
                            int64_t{1}
                          ),
                          sexp(
                            al_sym("progn"),
                            sexp(
                              al_sym("if"),
                              sexp(al_sym(">"), al_sym("clen"), int64_t{0}),
                              sexp(
                                al_sym("call-void"),
                                "rt_w1d_chacha20_xor_sw",
                                al_sym("kp"),
                                al_sym("np"),
                                int64_t{1},
                                al_sym("cp"),
                                al_sym("clen"),
                                al_sym("op")
                              )
                            ),
                            sexp(al_sym("set!"), al_sym("ok"), int64_t{1})
                          )
                        ),
                        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("tag"), int64_t{16})
                      )
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("ok"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_aes256_gcm_siv_run",
                      al_sym("kp"),
                      al_sym("np"),
                      al_sym("ap"),
                      al_sym("alen"),
                      al_sym("cp"),
                      al_sym("clen"),
                      al_sym("op"),
                      sexp(al_sym("+"), al_sym("cp"), al_sym("clen")),
                      int64_t{1}
                    )
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("ok"), int64_t{1}),
                sexp(al_sym("ret"), al_sym("out")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            )
          )
        )
      )
    )
  );
}

// local
[[nodiscard]] AlVal xa_air_rt_w1d_sslot_kdf() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_hmac_into",
      sexp(
        sexp(al_sym("algv"), al_sym("val")),
        sexp(al_sym("hv"), al_sym("val")),
        sexp(al_sym("msg"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wa0"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("algv"))),
          sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv"))),
          sexp(al_sym("wm"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("msg")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa0"), int64_t{7}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wm"), int64_t{7}), int64_t{2}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("alg"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wa0"), int64_t{3})),
            sexp(
              al_sym("mlen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wm"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("alg"), int64_t{1}),
              sexp(al_sym(">"), al_sym("alg"), int64_t{3})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sb_charge",
              sexp(al_sym("+"), int64_t{1}, sexp(al_sym("shr"), al_sym("mlen"), int64_t{6}))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("kbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
              sexp(al_sym("obuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
              sexp(
                al_sym("klen"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w1d_sslot_read",
                  sexp(al_sym("sar"), al_sym("wh"), int64_t{3}),
                  al_sym("kbuf")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("klen"), int64_t{1}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
                sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("olen"),
                  al_sym("i64"),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_sslot_hmac_raw",
                    al_sym("alg"),
                    sexp(al_sym("ptr->i64"), al_sym("kbuf")),
                    al_sym("klen"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("msg")), int64_t{2}),
                      int64_t{16}
                    ),
                    al_sym("mlen"),
                    sexp(al_sym("ptr->i64"), al_sym("obuf"))
                  )
                ),
                sexp(
                  al_sym("nh"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), al_sym("olen"), int64_t{0}),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_sslot_alloc_copy",
                      sexp(al_sym("ptr->i64"), al_sym("obuf")),
                      al_sym("olen")
                    ),
                    int64_t{0}
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("obuf"), int64_t{64}),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("nh"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("nh"), int64_t{3}))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_hkdf_expand",
      sexp(
        sexp(al_sym("algv"), al_sym("val")),
        sexp(al_sym("hv"), al_sym("val")),
        sexp(al_sym("info"), al_sym("val")),
        sexp(al_sym("olenv"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wa0"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("algv"))),
          sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv"))),
          sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("info"))),
          sexp(al_sym("wo"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("olenv")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa0"), int64_t{7}), int64_t{0}),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wo"), int64_t{7}), int64_t{0})
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{2}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("alg"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wa0"), int64_t{3})),
            sexp(al_sym("olen"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wo"), int64_t{3})),
            sexp(
              al_sym("ilen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wi"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("alg"), int64_t{1}),
              sexp(al_sym(">"), al_sym("alg"), int64_t{3}),
              sexp(al_sym("<"), al_sym("olen"), int64_t{1}),
              sexp(al_sym(">"), al_sym("olen"), int64_t{96}),
              sexp(al_sym(">"), al_sym("ilen"), int64_t{400})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(al_sym("call-void"), "rt_w1d_sb_charge", int64_t{16})
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("kbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
              sexp(
                al_sym("klen"),
                al_sym("i64"),
                sexp(
                  al_sym("call"),
                  "rt_w1d_sslot_read",
                  sexp(al_sym("sar"), al_sym("wh"), int64_t{3}),
                  al_sym("kbuf")
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("klen"), int64_t{1}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
                sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("hlen"),
                  al_sym("i64"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("alg"), int64_t{1}),
                    int64_t{32},
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("alg"), int64_t{2}),
                      int64_t{48},
                      int64_t{64}
                    )
                  )
                ),
                sexp(al_sym("tprev"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
                sexp(al_sym("mbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{512})),
                sexp(al_sym("okm"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{128})),
                sexp(al_sym("pos"), al_sym("i64"), int64_t{0}),
                sexp(al_sym("ctr"), al_sym("i64"), int64_t{1})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("pos"), al_sym("olen")),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("ml"), al_sym("i64"), int64_t{0})),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), al_sym("ctr"), int64_t{1}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("memcpy"), al_sym("mbuf"), al_sym("tprev"), al_sym("hlen")),
                      sexp(al_sym("set!"), al_sym("ml"), al_sym("hlen"))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym(">"), al_sym("ilen"), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(
                        al_sym("memcpy"),
                        sexp(al_sym("ptr+"), al_sym("mbuf"), al_sym("ml")),
                        sexp(
                          al_sym("i64->ptr"),
                          sexp(
                            al_sym("+"),
                            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("info")), int64_t{2}),
                            int64_t{16}
                          )
                        ),
                        al_sym("ilen")
                      ),
                      sexp(al_sym("set!"), al_sym("ml"), sexp(al_sym("+"), al_sym("ml"), al_sym("ilen")))
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("mbuf"),
                    al_sym("ml"),
                    sexp(al_sym("trunc"), al_sym("i8"), al_sym("ctr"))
                  ),
                  sexp(al_sym("set!"), al_sym("ml"), sexp(al_sym("+"), al_sym("ml"), int64_t{1})),
                  sexp(
                    al_sym("call"),
                    "rt_w1d_sslot_hmac_raw",
                    al_sym("alg"),
                    sexp(al_sym("ptr->i64"), al_sym("kbuf")),
                    al_sym("klen"),
                    sexp(al_sym("ptr->i64"), al_sym("mbuf")),
                    al_sym("ml"),
                    sexp(al_sym("ptr->i64"), al_sym("tprev"))
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("take"), al_sym("i64"), sexp(al_sym("-"), al_sym("olen"), al_sym("pos")))),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym(">"), al_sym("take"), al_sym("hlen")),
                      sexp(al_sym("set!"), al_sym("take"), al_sym("hlen"))
                    ),
                    sexp(
                      al_sym("memcpy"),
                      sexp(al_sym("ptr+"), al_sym("okm"), al_sym("pos")),
                      al_sym("tprev"),
                      al_sym("take")
                    ),
                    sexp(al_sym("set!"), al_sym("pos"), sexp(al_sym("+"), al_sym("pos"), al_sym("take")))
                  ),
                  sexp(al_sym("set!"), al_sym("ctr"), sexp(al_sym("+"), al_sym("ctr"), int64_t{1}))
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("nh"),
                    al_sym("i64"),
                    sexp(
                      al_sym("call"),
                      "rt_w1d_sslot_alloc_copy",
                      sexp(al_sym("ptr->i64"), al_sym("okm")),
                      al_sym("olen")
                    )
                  )
                ),
                sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
                sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("tprev"), int64_t{64}),
                sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("mbuf"), int64_t{512}),
                sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("okm"), int64_t{128}),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("nh"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                ),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("nh"), int64_t{3}))
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_hkdf_iv12",
      sexp(
        sexp(al_sym("algv"), al_sym("val")),
        sexp(al_sym("hv"), al_sym("val")),
        sexp(al_sym("info"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wa0"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("algv"))),
          sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv"))),
          sexp(al_sym("wi"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("info")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wa0"), int64_t{7}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{2}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("alg"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wa0"), int64_t{3})),
            sexp(al_sym("h"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wh"), int64_t{3})),
            sexp(
              al_sym("ilen"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wi"), int64_t{2})),
                int64_t{8}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("alg"), int64_t{1}),
              sexp(al_sym(">"), al_sym("alg"), int64_t{3}),
              sexp(al_sym(">"), al_sym("ilen"), int64_t{400})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
            sexp(al_sym("call-void"), "rt_w1d_sb_charge", int64_t{8})
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", int64_t{12})),
              sexp(al_sym("kbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
              sexp(al_sym("mbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{448})),
              sexp(al_sym("obuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
              sexp(
                al_sym("klen"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_w1d_sslot_read", al_sym("h"), al_sym("kbuf"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("klen"), int64_t{1}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
                sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("ilen"), int64_t{0}),
              sexp(
                al_sym("memcpy"),
                al_sym("mbuf"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("info")), int64_t{2}),
                    int64_t{16}
                  )
                ),
                al_sym("ilen")
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i8"),
              al_sym("mbuf"),
              al_sym("ilen"),
              sexp(al_sym("trunc"), al_sym("i8"), int64_t{1})
            ),
            sexp(
              al_sym("call"),
              "rt_w1d_sslot_hmac_raw",
              al_sym("alg"),
              sexp(al_sym("ptr->i64"), al_sym("kbuf")),
              al_sym("klen"),
              sexp(al_sym("ptr->i64"), al_sym("mbuf")),
              sexp(al_sym("+"), al_sym("ilen"), int64_t{1}),
              sexp(al_sym("ptr->i64"), al_sym("obuf"))
            ),
            sexp(
              al_sym("memcpy"),
              sexp(
                al_sym("i64->ptr"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                  int64_t{16}
                )
              ),
              al_sym("obuf"),
              int64_t{12}
            ),
            sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
            sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("mbuf"), int64_t{448}),
            sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("obuf"), int64_t{64}),
            sexp(al_sym("ret"), al_sym("out"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_aes128_ecb",
      sexp(sexp(al_sym("hv"), al_sym("val")), sexp(al_sym("blk"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wh"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("hv"))),
          sexp(al_sym("wb"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("blk")))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wh"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{2}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wb"), int64_t{2})),
              int64_t{8}
            ),
            int64_t{16}
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(al_sym("call-void"), "rt_w1d_sb_charge", int64_t{4})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("h"), al_sym("i64"), sexp(al_sym("sar"), al_sym("wh"), int64_t{3})),
            sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", int64_t{16})),
            sexp(al_sym("kbuf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
            sexp(
              al_sym("klen"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_w1d_sslot_read", al_sym("h"), al_sym("kbuf"))
            ),
            sexp(
              al_sym("op"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(
              al_sym("bp"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("blk")), int64_t{2}),
                int64_t{16}
              )
            ),
            sexp(al_sym("done"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("klen"), int64_t{16}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(al_sym("and"), sexp(al_sym("call"), "rt_w1d_aead_hw_flags"), int64_t{2}),
              int64_t{0}
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{24}))),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                al_sym("ctx"),
                int64_t{0},
                sexp(al_sym("ptr->i64"), al_sym("kbuf"))
              ),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{8}, al_sym("bp")),
              sexp(al_sym("store"), al_sym("i64"), al_sym("ctx"), int64_t{16}, al_sym("op")),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("call"), "rt_aead_aes128_ecb_hw", sexp(al_sym("ptr->i64"), al_sym("ctx"))),
                  int64_t{1}
                ),
                sexp(al_sym("set!"), al_sym("done"), int64_t{1})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("done"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("rk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{176}))),
              sexp(
                al_sym("call-void"),
                "rt_w1d_aes128_expand_sw",
                sexp(al_sym("ptr->i64"), al_sym("kbuf")),
                al_sym("rk")
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_aes_enc_sw",
                al_sym("rk"),
                int64_t{10},
                al_sym("bp"),
                al_sym("op")
              ),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rk"), int64_t{176})
            )
          ),
          sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("kbuf"), int64_t{96}),
          sexp(al_sym("ret"), al_sym("out"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_secret_slot_ct_eq",
      sexp(sexp(al_sym("h1v"), al_sym("val")), sexp(al_sym("h2v"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("w1"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h1v"))),
          sexp(al_sym("w2"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h2v")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w1"), int64_t{7}), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w2"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_num"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("b1"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
            sexp(al_sym("b2"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{96})),
            sexp(
              al_sym("n1"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w1d_sslot_read",
                sexp(al_sym("sar"), al_sym("w1"), int64_t{3}),
                al_sym("b1")
              )
            ),
            sexp(
              al_sym("n2"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w1d_sslot_read",
                sexp(al_sym("sar"), al_sym("w2"), int64_t{3}),
                al_sym("b2")
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("n1"), int64_t{0}),
              sexp(al_sym("<"), al_sym("n2"), int64_t{0})
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("b1"), int64_t{96}),
              sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("b2"), int64_t{96}),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_sslot_bad")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("diff"), al_sym("i64"), sexp(al_sym("xor"), al_sym("n1"), al_sym("n2"))),
              sexp(al_sym("i"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("n1"), al_sym("n2")),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("i"), al_sym("n1")),
                sexp(
                  al_sym("set!"),
                  al_sym("diff"),
                  sexp(
                    al_sym("or"),
                    al_sym("diff"),
                    sexp(
                      al_sym("xor"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i8"), al_sym("b1"), al_sym("i"))
                      ),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i8"), al_sym("b2"), al_sym("i"))
                      )
                    )
                  )
                ),
                sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
              )
            ),
            sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("b1"), int64_t{96}),
            sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("b2"), int64_t{96}),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("diff"), int64_t{0}),
              sexp(al_sym("ret"), sexp(al_sym("true"))),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          )
        )
      )
    )
  );
}

/// Portable fallback stubs for the three x86-64 SIMD leaves (return -1 / 0 -> callers take AVX2/A64/SW paths).
[[nodiscard]] AlVal xa_air_rt_w1d_simd_x64_stubs() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_aead_chacha20_avx512",
      sexp(sexp(al_sym("ctx"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("ret"), int64_t{-1})
    ),
    sexp(
      al_sym("routine"),
      "rt_sha512_blocks_avx512",
      sexp(
        sexp(al_sym("st"), al_sym("i64")),
        sexp(al_sym("blk"), al_sym("i64")),
        sexp(al_sym("n"), al_sym("i64")),
        sexp(al_sym("kp"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(
      al_sym("routine"),
      "rt_aead_aes256_gcm_siv_hw",
      sexp(sexp(al_sym("ctx"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("ret"), int64_t{-1})
    )
  );
}

/// Complete routine list merged into `xa-air-rt-w1d-routines`.
[[nodiscard]] AlVal xa_air_rt_w1d_siv_routines() {
  return xa_append_fast(
    xa_air_rt_w1d_siv_core(),
    xa_append_fast(
      xa_air_rt_w1d_siv_drivers(),
      xa_append_fast(
        xa_air_rt_w1d_sslot_core(),
        xa_append_fast(
          xa_air_rt_w1d_sslot_builtins(),
          xa_append_fast(xa_air_rt_w1d_sslot_aead(), xa_air_rt_w1d_sslot_kdf())
        )
      )
    )
  );
}

