// [Alien pure view (cpp) | 2 fns, 0 structs | 2 effectful]

#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <variant>
#include <vector>

// Alien C++20 lightweight runtime declarations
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

inline AlPid<> al_self() { return 0; }

/// Process-local request references for code that uses the ACR actor runtime.
namespace acr_ref {

// export: acr-make-ref

/// ACR rewrites this effectful stub. Stock builds return nil without needing a new builtin.
// local
// effects: !actors
[[nodiscard]] std::optional<int64_t> _x_acr_rt_make_ref() {
  (void)(al_self());
  return std::nullopt;
}

/// Allocate a positive reference unique to this process, or nil on the stock runtime.
// effects: !actors
[[nodiscard]] std::optional<int64_t> acr_make_ref() {
  return _x_acr_rt_make_ref();
}

}  // namespace acr_ref

