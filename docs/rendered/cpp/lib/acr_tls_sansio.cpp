// [Alien pure view (cpp) | 16 fns, 0 structs | 0 effectful]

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

namespace acr_tls_sansio {

// export: acr-tls-sansio-port-v2, acr-tls-sansio-port-v2-mtls, acr-tls-sansio-port-v2-with-fixture, acr-tls-sansio-port-v2-with-fixture-mtls, acr-tls-sansio-make-client-cred, acr-tls-sansio-self-test-p, acr-tls-sansio-pubkey-pin, acr-tls-sansio-build-server-flight

// namespace res = result  (import result)
// namespace abi = os_net_abi  (import os_net_abi)
// namespace tls = os_net_tls_native  (import os_net_tls_native)
// namespace core = acr_tls_sansio_core  (import acr_tls_sansio_core)
// namespace xext = x509_ext  (import x509_ext)

/// Minimum of two fixnums.
// local
[[nodiscard]] int64_t min2(int64_t a, int64_t b) {
  if (a < b) {
    return a;
  } else {
    return b;
  }
}

/// Project TlsSansIoConfig into core SansIoCfg.
// local
[[nodiscard]] core::Sansiocfg to_core_cfg(tls::Tlssansioconfig cfg) {
  return core::make_sansiocfg(
    tls::tlssansioconfig_tls_mode(cfg),
    tls::tlssansioconfig_kex_policy(cfg),
    tls::tlssansioconfig_sni(cfg),
    tls::tlssansioconfig_alpn(cfg),
    tls::tlssansioconfig_ca_ders(cfg),
    tls::tlssansioconfig_pins(cfg),
    tls::tlssansioconfig_tx_record_limit(cfg)
  );
}

/// Project TlsCryptoCtx into core SansIoCoreCtx.
// local
[[nodiscard]] core::Sansiocorectx to_core_ctx(tls::Tlscryptoctx ctx) {
  return core::make_sansiocorectx(
    tls::tlscryptoctx_ctx_id(ctx),
    tls::tlscryptoctx_epoch(ctx),
    tls::tlscryptoctx_tx_seq(ctx),
    tls::tlscryptoctx_rx_seq(ctx),
    tls::tlscryptoctx_aead_limit(ctx),
    tls::tlscryptoctx_cipher_suite_id(ctx),
    tls::tlscryptoctx_wiped(ctx),
    tls::tlscryptoctx_slot_handle(ctx),
    tls::tlscryptoctx_hs_state(ctx),
    tls::tlscryptoctx_hs_frag_pieces(ctx),
    tls::tlscryptoctx_hs_frag_len(ctx)
  );
}

/// Project core SansIoCoreCtx back into TlsCryptoCtx.
// local
[[nodiscard]] tls::Tlscryptoctx from_core_ctx(core::Sansiocorectx c) {
  return tls::make_tlscryptoctx(
    core::sansiocorectx_ctx_id(c),
    core::sansiocorectx_epoch(c),
    core::sansiocorectx_tx_seq(c),
    core::sansiocorectx_rx_seq(c),
    core::sansiocorectx_aead_limit(c),
    core::sansiocorectx_suite_id(c),
    core::sansiocorectx_wiped(c),
    core::sansiocorectx_slot_handle(c),
    core::sansiocorectx_hs_state(c),
    core::sansiocorectx_hs_frag_pieces(c),
    core::sansiocorectx_hs_frag_len(c)
  );
}

/// Project core SansIoPeerInfo into os_net_tls_native TlsPeerFacts.
// local
[[nodiscard]] tls::Tlspeerfacts from_core_peer(core::Sansiopeerinfo p) {
  return tls::make_tlspeerfacts(
    int64_t{13},
    core::sansiopeerinfo_leaf_pubkey(p),
    core::sansiopeerinfo_cert_verify_pubkey(p),
    core::sansiopeerinfo_san_dns(p),
    core::sansiopeerinfo_san_ip(p),
    core::sansiopeerinfo_san_ok(p),
    core::sansiopeerinfo_chain_ok(p),
    core::sansiopeerinfo_pin_ok(p),
    core::sansiopeerinfo_kex_hybrid(p),
    core::sansiopeerinfo_alpn(p),
    nullptr,
    core::sansiopeerinfo_not_before_ms(p),
    core::sansiopeerinfo_not_after_ms(p),
    core::sansiopeerinfo_cert_count(p),
    core::sansiopeerinfo_cert_chain_bytes(p),
    nullptr,
    int64_t{0},
    core::sansiopeerinfo_aead_limit(p),
    core::sansiopeerinfo_cert_bounds(p)
  );
}

/// Map core SansIoAppEv into os_net_tls_native TlsAppEvent.
// local
[[nodiscard]] tls::Tlsappevent from_core_ev(core::Sansioappev ev) {
  (void)(ev);
  if (false) {
    return tls::tlsappnone();
  }
  if (false) {
    return tls::tlsappplaintext(al_len(d));
  }
  if (false) {
    return tls::tlsappauthclosenotify();
  }
  if (false) {
    return tls::tlsapppeerkeyupdate(req);
  }
  if (false) {
    return tls::tlsappfatalalert(desc);
  }
  return {};
}

/// Effective non-negative output capacity bounded by both out-cap and out-span.cap.
// local
[[nodiscard]] int64_t eff_out_cap(tls::Tlsbytespan out_sp, int64_t out_cap) {
  const auto c = min2(out_cap, tls::tlsbytespan_cap(out_sp));
  if (c > int64_t{0}) {
    return c;
  } else {
    return int64_t{0};
  }
}

/// Translate a core SansIoStep into os_net_tls_native's 3-outcome affine TlsPortOutcome.
// local
[[nodiscard]] tls::Tlsportoutcome map_step_outcome(core::Sansiostep step, tls::Tlscryptoctx orig_ctx, int64_t consumed, int64_t ok_status, tls::Tlsbytespan out_sp) {
  (void)(step);
  if (false) {
    return tls::tlsretryable(orig_ctx, code);
  }
  if (false) {
    [[maybe_unused]] const auto _w = core::sansio_wipe_ctx_slots_bang(to_core_ctx(orig_ctx));
    const auto sh = tls::tlscryptoctx_slot_handle(orig_ctx);
    const auto confirmed = ((sh <= int64_t{0}) || (!al_truthy(secret_slot_live_p(sh))));
    return tls::tlsfatal(
      tls::make_tlswipedproof(cid, confirmed),
      tls::tls_span_scrub(out_sp),
      code
    );
  }
  if (false) {
    const auto w = al_len(cfin);
    const auto sp1 = al_if((w > int64_t{0}), [&]() { return tls::tls_span_write(out_sp, cfin, w); }, [&]() { return tls::tls_span_scrub(out_sp); });
    return tls::tlsprogress(
      tls::make_tlsprogressres(
        from_core_ctx(ctx_rdy),
        tls::tls_feed_handshake_done(),
        consumed,
        w,
        sp1,
        res::some(from_core_peer(peer)),
        tls::tlsappnone()
      )
    );
  }
  if (false) {
    const auto w = al_len(out_bytes);
    const auto sp1 = al_if((w > int64_t{0}), [&]() { return tls::tls_span_write(out_sp, out_bytes, w); }, [&]() { return tls::tls_span_scrub(out_sp); });
    const auto st1 = [&]() -> AlVal {
      (void)(ev);
      if (false) {
        return tls::tls_feed_auth_eof();
      }
      return ok_status;
    }();
    return tls::tlsprogress(
      tls::make_tlsprogressres(
        from_core_ctx(ctx1),
        st1,
        consumed,
        w,
        sp1,
        res::none(),
        from_core_ev(ev)
      )
    );
  }
  return {};
}

/// Construct an opt-in Ed25519 mTLS client credential (leaf DER + 32-byte seed) for TlsSansIoPortV2.
[[nodiscard]] core::Sansioclientcred acr_tls_sansio_make_client_cred(std::string cert_der, std::string ed25519_seed32) {
  return core::make_sansioclientcred(cert_der, ed25519_seed32);
}

/// Construct a live affine TlsSansIoPortV2 provider with explicit self-test fixtures and optional mTLS client cred.
[[nodiscard]] tls::Tlssansioportv2 acr_tls_sansio_port_v2_with_fixture_mtls(std::string hs_rec, std::string pin, std::optional<core::Sansioclientcred> cred) {
  const auto init_fn = [=](tls::Tlssansioconfig cfg, std::string seed32, tls::Tlsbytespan out_sp, int64_t out_cap) -> res::Result<tls::Tlsinitres, std::string> {
    const auto cap = eff_out_cap(out_sp, out_cap);
    (void)(core::sansio_init_ch(to_core_cfg(cfg), seed32, cap));
    if (false) {
      return res::err(e);
    }
    if (false) {
      const auto c0 = al_head(pr);
      const auto ch_rec = al_tail(pr);
      const auto w = al_len(ch_rec);
      return res::ok(tls::make_tlsinitres(from_core_ctx(c0), tls::tls_span_write(out_sp, ch_rec, w), w));
    }
    return {};
  };
  const auto hs_fn = [=](tls::Tlscryptoctx ctx, tls::Tlssansioconfig cfg, std::string rec, abi::Nettimeinterval iv, tls::Tlsbytespan out_sp, int64_t out_cap) -> tls::Tlsportoutcome {
    const auto cap = eff_out_cap(out_sp, out_cap);
    return map_step_outcome(
      core::sansio_on_hs_record_mtls(
        to_core_ctx(ctx),
        to_core_cfg(cfg),
        cred,
        rec,
        abi::nettimeinterval_quality(iv),
        abi::nettimeinterval_lo_ms(iv),
        abi::nettimeinterval_hi_ms(iv),
        cap
      ),
      ctx,
      al_len(rec),
      tls::tls_feed_ok(),
      out_sp
    );
  };
  const auto open_fn = [=](tls::Tlscryptoctx ctx, std::string rec, tls::Tlsbytespan out_sp, int64_t out_cap) -> tls::Tlsportoutcome {
    const auto cap = eff_out_cap(out_sp, out_cap);
    return map_step_outcome(
      core::sansio_open_app(to_core_ctx(ctx), rec, cap),
      ctx,
      al_len(rec),
      tls::tls_feed_ok(),
      out_sp
    );
  };
  const auto seal_app_fn = [=](tls::Tlscryptoctx ctx, std::string pt, tls::Tlsbytespan out_sp, int64_t out_cap) -> tls::Tlsportoutcome {
    const auto cap = eff_out_cap(out_sp, out_cap);
    return map_step_outcome(
      core::sansio_seal_app(to_core_ctx(ctx), pt, cap),
      ctx,
      al_len(pt),
      tls::tls_write_ok(),
      out_sp
    );
  };
  const auto seal_ku_fn = [=](tls::Tlscryptoctx ctx, bool req, tls::Tlsbytespan out_sp, int64_t out_cap) -> tls::Tlsportoutcome {
    const auto cap = eff_out_cap(out_sp, out_cap);
    return map_step_outcome(
      core::sansio_seal_key_update(to_core_ctx(ctx), req, cap),
      ctx,
      int64_t{0},
      tls::tls_write_ok(),
      out_sp
    );
  };
  const auto seal_cn_fn = [=](tls::Tlscryptoctx ctx, tls::Tlsbytespan out_sp, int64_t out_cap) -> tls::Tlsportoutcome {
    const auto cap = eff_out_cap(out_sp, out_cap);
    return map_step_outcome(
      core::sansio_seal_close_notify(to_core_ctx(ctx), cap),
      ctx,
      int64_t{0},
      tls::tls_write_ok(),
      out_sp
    );
  };
  const auto scrub_fn = [=](tls::Tlscryptoctx ctx) -> std::pair<tls::Tlscryptoctx, tls::Tlswipedproof> {
    const auto cw = from_core_ctx(core::sansio_scrub_ctx_bang(to_core_ctx(ctx)));
    return std::pair<tls::Tlscryptoctx, tls::Tlswipedproof>{cw, tls::make_tlswipedproof(tls::tlscryptoctx_ctx_id(ctx), true)};
  };
  return tls::make_tlssansioportv2(
    init_fn,
    hs_fn,
    open_fn,
    seal_app_fn,
    seal_ku_fn,
    seal_cn_fn,
    scrub_fn,
    "acr_tls_sansio_v1",
    hs_rec,
    pin
  );
}

/// Construct a live affine TlsSansIoPortV2 provider backed by explicit self-test flight & pin fixtures.
[[nodiscard]] tls::Tlssansioportv2 acr_tls_sansio_port_v2_with_fixture(std::string hs_rec, std::string pin) {
  return acr_tls_sansio_port_v2_with_fixture_mtls(hs_rec, pin, std::nullopt);
}

/// Construct the production live affine TlsSansIoPortV2 provider with opt-in Ed25519 mTLS client auth.
[[nodiscard]] tls::Tlssansioportv2 acr_tls_sansio_port_v2_mtls(std::optional<core::Sansioclientcred> cred) {
  const auto fx = core::sansio_self_test_fixture();
  return acr_tls_sansio_port_v2_with_fixture_mtls(al_tail(fx), al_head(fx), cred);
}

/// Construct the production crypto-owned live affine TlsSansIoPortV2 provider with its
/// deterministic RFC 8446 + X25519MLKEM768 boot self-test transcript and AOSN1-PK-V1 pin.
[[nodiscard]] tls::Tlssansioportv2 acr_tls_sansio_port_v2() {
  return acr_tls_sansio_port_v2_mtls(std::nullopt);
}

/// Run os_net_tls_native's mandatory boot-time qualification gate against acr-tls-sansio-port-v2.
[[nodiscard]] bool acr_tls_sansio_self_test_p() {
  return al_truthy(tls::tls_sans_io_port_self_test_p(acr_tls_sansio_port_v2()));
}

/// Compute exact AOSN1-PK-V1 32-byte key pin for an X509PublicKey.
[[nodiscard]] res::Result<std::string, std::string> acr_tls_sansio_pubkey_pin(xext::X509publickey pub) {
  return core::sansio_x509_pubkey_pin(pub);
}

/// Build a deterministic RFC 8446 + X25519MLKEM768 server flight answering ClientHello ch-rec.
[[nodiscard]] res::Result<std::pair<std::string, std::pair<std::string, std::string>>, std::string> acr_tls_sansio_build_server_flight(std::string ch_rec, int64_t cipher, std::string alpn, std::vector<std::string> cert_ders, std::string ed25519_seed32, std::string srv_seed32) {
  return core::sansio_build_server_flight(
    ch_rec,
    cipher,
    alpn,
    cert_ders,
    ed25519_seed32,
    srv_seed32
  );
}

}  // namespace acr_tls_sansio

