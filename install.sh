#!/bin/sh
# Alien toolchain installer for Linux and macOS.
# Pass options with sh -s -- --no-modify-path. Prior versions remain under toolchains/.
# Everything runs from main on the last line, so a truncated download does nothing.
set -eu
# shellcheck disable=SC3040
if (set -o pipefail) 2>/dev/null; then set -o pipefail; fi

say() { printf '%s\n' "alien-install: $*"; }
warn() { printf '%s\n' "alien-install: warning: $*" >&2; }
die() { printf '%s\n' "alien-install: error: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"; }
exists() { [ -e "$1" ] || [ -L "$1" ]; }
# Quote for POSIX shells and for fish, which also treats a backslash as special in single quotes.
quote_sh() { q=$(printf '%s\n' "$1" | sed "s/'/'\\\\''/g") || return 1; printf "'%s'" "$q"; }
quote_fish() { q=$(printf '%s\n' "$1" | sed "s/[\\\\']/\\\\&/g") || return 1; printf "'%s'" "$q"; }

usage() {
  printf '%s\n' 'Usage: install.sh [--no-modify-path] [--help]' \
    '  --no-modify-path  do not add the bin directory to a shell profile' \
    '  ALIEN_VERSION     environment: latest (default), vX.Y.Z or vX.Y.Z-rc.N' \
    '  ALIEN_INSTALL     environment: absolute install root (default ~/.alien)'
}

valid_tag() {
  # The first test also rejects newlines, which grep would treat as separate lines.
  case $1 in *[!v0-9.rc-]*) return 1 ;; esac
  n='(0|[1-9][0-9]*)'
  printf '%s\n' "$1" | grep -Eq "^v$n\\.$n\\.$n(-rc\\.$n)?\$"
}

detect_target() {
  os=$(uname -s) arch=$(uname -m)
  case $os in
    Linux) os=linux ;;
    Darwin) # A Rosetta shell reports x86_64 on Apple silicon.
      os=darwin; [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || :)" != 1 ] || arch=arm64 ;;
  esac
  case $os-$arch in
    linux-x86_64 | darwin-arm64) TARGET=$os-$arch ;;
    linux-aarch64 | linux-arm64) TARGET=linux-aarch64 ;;
    *) die "no prebuilt package for $os $arch" ;;
  esac
}

fetch() {
  # -q ignores curlrc, which could otherwise disable certificate checks.
  curl -q --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --retry 3 --connect-timeout 30 \
    -o "$2" "$BASE/$1" </dev/null || die "download failed: $BASE/$1"
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sum=$(sha256sum <"$1"); else sum=$(shasum -a 256 <"$1"); fi || return 1
  printf '%s\n' "${sum%% *}"
}

verify_checksum() {
  want=$(awk -v name="$1" '
    $2 == name || $2 == "*" name { n++; sum = $1; if (NF != 2 || length(sum) != 64 || sum ~ /[^0-9a-f]/) bad = 1 }
    END { if (n != 1 || bad) exit 1; print sum }' "$STAGE/SHA256SUMS.txt") ||
    die "SHA256SUMS.txt must list $1 exactly once"
  got=$(sha256_of "$STAGE/$1") || die "could not hash $1"
  [ "$got" = "$want" ] || die "checksum mismatch for $1 (expected $want, got $got); if a release was just published, retry"
}

unpack() {
  if ! tar -tzf "$1" >"$STAGE/names" || ! tar -tvzf "$1" >"$STAGE/modes"; then die "unreadable archive"; fi
  awk '!/^alien(\/|$)/ || /(^|\/)\.\.(\/|$)/ { bad = 1 } END { exit (bad || NR == 0) }' "$STAGE/names" ||
    die "archive has entries outside alien/"
  awk '!/^[-d]/ { bad = 1 } END { exit bad }' "$STAGE/modes" || die "archive has links or special files"
  tar -xzof "$1" -C "$STAGE" </dev/null || die "extraction failed"
  for t in $TOOLS; do
    if [ ! -f "$STAGE/alien/bin/$t" ] || [ ! -x "$STAGE/alien/bin/$t" ]; then die "archive lacks executable bin/$t"; fi
  done
  for f in VERSION README.md LICENSE-APACHE LICENSE-MIT lib/.; do [ -e "$STAGE/alien/$f" ] || die "archive lacks $f"; done
  TAG=$(cat "$STAGE/alien/VERSION")
  valid_tag "$TAG" || die "archive has an invalid VERSION"
  [ "$VERSION" = latest ] || [ "$VERSION" = "$TAG" ] || die "requested $VERSION but the archive contains $TAG"
}

smoke() {
  out=$("$1/alien" --version </dev/null 2>&1) || return 1
  [ "$out" = "alien $TAG" ] && out=$("$1/alien-run" --help </dev/null 2>&1)
}

# Atomically point current at $1. Moving the link into its parent directory renames over the old link
# without following it, on both GNU and BSD mv.
point_current() { rm -f "$STAGE/current" && ln -s "$1" "$STAGE/current" && mv -f "$STAGE/current" "$ROOT/"; }

preflight() {
  if exists "$ROOT/current"; then
    PREV=$(readlink -n "$ROOT/current" && printf .) || die "refusing to replace existing $ROOT/current"
    PREV=${PREV%.}; id=${PREV#toolchains/}; suffix=${id##*.}
    if [ "$id" = "$PREV" ] || ! valid_tag "${id%.*}" || [ "${#suffix}" != 6 ] ||
      ! printf '%s' "$suffix" | grep -Eq '^[a-zA-Z0-9]{6}$'; then die "refusing to replace existing $ROOT/current"; fi
  fi
  for t in $TOOLS; do
    ! exists "$ROOT/bin/$t" || [ "$(readlink "$ROOT/bin/$t" || :)" = "../current/bin/$t" ] ||
      die "refusing to replace existing $ROOT/bin/$t"
  done
}
activate() {
  id=$TAG.${STAGE##*.}
  ! exists "$ROOT/toolchains/$id" || die "refusing to replace existing toolchains/$id"
  NEW=$ROOT/toolchains/$id
  mv "$STAGE/alien" "$NEW"
  for t in $TOOLS; do
    if exists "$ROOT/bin/$t"; then continue; fi
    LINKS="$LINKS $t"; ln -s "../current/bin/$t" "$ROOT/bin/$t"
  done
  point_current "toolchains/$id" || die "could not switch to $TAG"
  smoke "$ROOT/bin" || die "installed $TAG failed its smoke test: $out"
  DONE=1
}

# Runs on every exit. Until DONE is set, restore the previous toolchain and links.
cleanup() {
  status=$?
  trap '' HUP INT TERM
  set +e
  if [ -n "$NEW" ] && [ -z "$DONE" ]; then
    if [ -n "$PREV" ]; then point_current "$PREV"; else rm -f "$ROOT/current"; fi || warn "could not restore $ROOT/current"
    for t in $LINKS; do rm -f "$ROOT/bin/$t"; done
    rm -rf "$NEW"
  fi
  [ -z "$STAGE" ] || rm -rf "$STAGE"
  [ -z "$LOCKED" ] || rmdir "$ROOT/.install.lock"
  exit "$status"
}

add_line() {
  if grep -Fqx -e "$2" "$1" 2>/dev/null; then return 0; fi
  if mkdir -p "$(dirname "$1")" && (printf '\n# Alien toolchain\n%s\n' "$2" >>"$1"); then
    say "added $ROOT/bin to PATH in $1"
  else warn "could not update $1; add this line yourself: $2"; fi
}

modify_path() {
  q=$(quote_sh "$ROOT/bin") || die "could not quote install root"
  line="case \":\$PATH:\" in *:$q:*) ;; *) export PATH=$q:\"\$PATH\" ;; esac"
  case ${SHELL:-} in
    */fish | fish)
      q=$(quote_fish "$ROOT/bin") || die "could not quote install root"
      add_line "${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/alien.fish" "contains -- $q \$PATH; or set -gx PATH $q \$PATH" ;;
    */zsh | zsh) add_line "${ZDOTDIR:-$HOME}/.zshrc" "$line" ;;
    */bash | bash)
      add_line "$HOME/.bashrc" "$line"
      # Login shells read only the first of these; creating .bash_profile would hide .profile.
      for f in .bash_profile .bash_login .profile; do [ ! -f "$HOME/$f" ] || break; done
      add_line "$HOME/$f" "$line" ;;
    *) add_line "$HOME/.profile" "$line" ;;
  esac
}

main() {
  MODIFY_PATH=1 STAGE='' LOCKED='' PREV='' NEW='' LINKS='' DONE=''
  TOOLS='alien alien-run alien-compiler alien-fmt'
  export LC_ALL=C
  unset CDPATH TAR_OPTIONS GREP_OPTIONS
  for arg in "$@"; do
    case $arg in
      --no-modify-path) MODIFY_PATH='' ;; -h | --help) usage; return 0 ;; *) usage >&2; die "unknown option: $arg" ;;
    esac
  done
  for tool in uname curl tar gzip awk sed grep mktemp readlink; do need "$tool"; done
  command -v sha256sum >/dev/null 2>&1 || need shasum
  VERSION=${ALIEN_VERSION:-latest}
  [ "$VERSION" = latest ] || valid_tag "$VERSION" || die "ALIEN_VERSION must be latest, vX.Y.Z or vX.Y.Z-rc.N"
  [ -n "${HOME:-}" ] || die "HOME is not set"
  ROOT=${ALIEN_INSTALL:-$HOME/.alien}
  while [ "$ROOT" != "${ROOT%/}" ]; do ROOT=${ROOT%/}; done
  case $ROOT in
    *:* | *[[:cntrl:]]*) die "the install root must not contain colons or control characters" ;;
    /*) ;; *) die "the install root must be an absolute path other than /" ;;
  esac
  detect_target
  BASE=https://github.com/alienlang/alien/releases/latest/download
  [ "$VERSION" = latest ] || BASE=https://github.com/alienlang/alien/releases/download/$VERSION
  asset=alien-$TARGET.tar.gz
  trap cleanup EXIT
  trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM
  for d in toolchains bin; do [ ! -L "$ROOT/$d" ] || die "refusing to use symlinked $ROOT/$d"; done
  mkdir -p "$ROOT/toolchains" "$ROOT/bin"
  mkdir "$ROOT/.install.lock" 2>/dev/null ||
    die "another install holds $ROOT/.install.lock; if none is running, remove that directory and retry"
  LOCKED=1
  preflight
  STAGE=$(mktemp -d "$ROOT/toolchains/.stage.XXXXXX")
  say "downloading $VERSION for $TARGET"
  fetch SHA256SUMS.txt "$STAGE/SHA256SUMS.txt"
  fetch "$asset" "$STAGE/$asset"
  verify_checksum "$asset"
  unpack "$STAGE/$asset"
  smoke "$STAGE/alien/bin" || die "$TAG failed its smoke test on this system: $out"
  activate
  [ -z "$MODIFY_PATH" ] || modify_path
  say "installed alien $TAG in $ROOT; open a new shell or run $ROOT/bin/alien --version"
}

main "$@"
