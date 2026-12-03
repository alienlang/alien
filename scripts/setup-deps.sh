#!/usr/bin/env bash
# One-time idempotent dependency setup for Alien development, testing,
# formal verification, and 6-language benchmarking on Linux x86-64.
#
# NOTE: Compiled Alien binaries and Stage-2 self-hosting have ZERO external
# runtime/compiler dependencies (0 gcc, 0 as/ld, 0 libc, 0 Python).
# These tools are only needed for:
#   - make / cc               : Makefile driver & cold Stage-0 bootstrap
#   - as / ld / objdump       : GAS parity & ELF disassembly checks in make test
#   - node                    : JS syntax/runtime parity in alien-render --self-test
#   - lean                    : Lean 4 kernel checks in make verify & alien-lean
#   - gcc / cc / rustc / go / erl / erlc : C, Rust, Go & Erlang baselines in make bench
#
# Works both with root/passwordless sudo (via apt-get) and completely rootless
# (extracting user-local tools into ~/.local/{bin,opt,share} and ~/.cargo/bin).
#
# REQUIRED vs OPTIONAL: the Alien toolchain needs a POSIX shell + coreutils/findutils (sh, find, stat,
# mkdir, touch, mktemp, timeout, sha256sum, realpath, id, getent; plus the Linux kernel); EVERYTHING else is optional and
# only enables extra checks.  `--check` therefore exits non-zero only when a REQUIRED tool is missing; `--check --strict` exits non-zero when
# any tool of the selected profile (--core / --all) is missing.  A cold `make bootstrap`
# additionally needs a C11 compiler (cc) + libm exactly once (reported as OPTIONAL here).
#
# Supply chain: every downloaded installer/artifact is pinned to an exact version and a
# SHA-256 digest (variables below) and verified BEFORE it is executed or extracted.  A digest
# still set to TODO-PIN makes that install step refuse to run unless --allow-unpinned is given
# (which prints exactly what will be fetched/executed and the digest that was actually seen).
# Pre-existing files in ~/.local/bin and ~/.local/share/nodejs are moved to a timestamped
# *.bak.<stamp> backup before being replaced, never deleted.

# This script needs bash (arrays, local, pipefail); under a plain POSIX sh (e.g. dash) fail clearly instead of
# dying on `set -o pipefail`.
if [ -z "${BASH_VERSION:-}" ]; then
  echo "setup-deps.sh: this script must be run with bash (bash scripts/setup-deps.sh), not sh" >&2
  exit 1
fi

set -euo pipefail

LOCAL_BIN="${HOME}/.local/bin"
LOCAL_OPT="${HOME}/.local/opt"
LOCAL_SHARE="${HOME}/.local/share"
LEAN4_BIN="${HOME}/.local/lean4/bin"
ELAN_BIN="${HOME}/.elan/bin"
CARGO_BIN="${HOME}/.cargo/bin"

# --- Pinned downloads (version + SHA-256).  TODO-PIN = digest not yet filled in by the repo owner:
# that install step then needs --allow-unpinned.  Fill from the upstream release page / SHA256SUMS
# of exactly the version named here (do not use a same-origin checksum fetched at install time).
ELAN_VERSION="v3.1.1"
ELAN_SHA256_X86_64="TODO-PIN"      # elan-x86_64-unknown-linux-gnu.tar.gz from github.com/leanprover/elan/releases/download/${ELAN_VERSION}/
ELAN_SHA256_AARCH64="TODO-PIN"     # elan-aarch64-unknown-linux-gnu.tar.gz
LEAN_TOOLCHAIN="${ALIEN_LEAN_TOOLCHAIN:-stable}"   # fetched by elan itself (elan verifies nothing beyond TLS to github.com)
RUSTUP_VERSION="1.27.1"
RUSTUP_SHA256_X86_64="TODO-PIN"    # static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init
RUSTUP_SHA256_AARCH64="TODO-PIN"
NODE_VERSION="v22.12.0"
NODE_SHA256_X64="TODO-PIN"         # node-${NODE_VERSION}-linux-x64.tar.xz from nodejs.org/dist/${NODE_VERSION}/
NODE_SHA256_ARM64="TODO-PIN"

export PATH="${LOCAL_BIN}:${LEAN4_BIN}:${ELAN_BIN}:${CARGO_BIN}:${PATH}"

MODE="all"
CHECK_ONLY=0
STRICT=0
ALLOW_UNPINNED=0

usage() {
  cat <<'EOF'
Usage: scripts/setup-deps.sh [--check [--strict]] [--core | --all] [--allow-unpinned] [--help]

Options:
  --check   Report dependency status. Exits 1 only if a REQUIRED tool (sh, find, stat, mkdir, touch, mktemp,
            timeout, sha256sum, realpath, id, getent) is missing;
            optional tools (make, cc, as, ld, objdump, node, lean, gcc, rustc, ...) are only reported.
  --strict  With --check: exit 1 if ANY tool of the selected profile is missing ("everything present").
  --core    Only check/install core, bootstrap & test deps (make, cc, as, ld, objdump, node, lean).
  --all     Check/install all deps including bench compilers (gcc, rustc; go/erl/erlc via apt when available) [default].
  --allow-unpinned
            Permit an install step whose pinned SHA-256 is still TODO-PIN to run anyway; the exact URL and
            the digest actually downloaded are printed first.  Without it such steps refuse to run.
  -h,--help Show this help message.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --check) CHECK_ONLY=1 ;;
    --core)  MODE="core" ;;
    --all)   MODE="all" ;;
    --strict) STRICT=1 ;;
    --allow-unpinned) ALLOW_UNPINNED=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "setup-deps.sh: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

require_cmd() {
  local c="$1"
  local why="$2"
  if ! have_cmd "$c"; then
    echo "[ERR] Missing required prerequisite '${c}' (${why}). Install '${c}' with your OS package manager first." >&2
    exit 1
  fi
}

have_sudo_apt() {
  have_cmd apt-get && { [ "$(id -u)" -eq 0 ] || sudo -n true >/dev/null 2>&1; }
}

run_apt_install() {
  if [ "$(id -u)" -eq 0 ]; then
    DEBIAN_FRONTEND=noninteractive apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@"
  else
    sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@"
  fi
}

# Prints the table; returns the number of missing tools that count for the exit status
# (REQUIRED ones; or every tool of the profile with --strict).
check_deps_table() {
  local missing=0
  # name:kind:purpose  (kind REQUIRED|OPTIONAL)
  local rows=(
    "sh:REQUIRED:POSIX shell (build/alien-runner, wrappers)"
    "find:REQUIRED:XAO cache validation (alien-link)"
    "stat:REQUIRED:XAO cache validation, test runner"
    "mkdir:REQUIRED:XAO cache directory (alien-link)"
    "touch:REQUIRED:XAO cache reaping (alien-link)"
    "mktemp:REQUIRED:temp dirs (alien-link, test runner)"
    "timeout:REQUIRED:test runner time limits"
    "sha256sum:REQUIRED:test runner / alien-test checksums"
    "realpath:REQUIRED:test runner / alien-test path normalisation"
    "id:REQUIRED:XAO cache ownership/permission checks (alien-link)"
    "getent:REQUIRED:XAO cache private-group trust check (alien-link)"
    "python3:OPTIONAL:render/bench Python arms, raw-socket wire checks, rootless libc relocation"
    "git:OPTIONAL:source checkout / branch workflow"
    "curl:OPTIONAL:setup-deps.sh downloads"
    "ldd:OPTIONAL:static-binary assertion in alien-test"
    "make:OPTIONAL:Makefile driver"
    "cc:OPTIONAL:one-time cold make bootstrap (C11 + libm)"
    "as:OPTIONAL:GAS parity checks"
    "ld:OPTIONAL:GAS parity checks"
    "objdump:OPTIONAL:ELF disassembly checks"
    "node:OPTIONAL:JS render parity in alien-render --self-test"
    "lean:OPTIONAL:Lean 4 kernel checks (make verify)"
  )
  if [ "$MODE" = "all" ]; then
    rows+=(
      "gcc:OPTIONAL:C baseline in make bench"
      "rustc:OPTIONAL:Rust baseline in make bench"
      "go:EXTRA:Go baseline in make bench (installed via apt/dnf or host toolchain)"
      "erl:EXTRA:Erlang baseline in make bench (installed via apt/dnf or host toolchain)"
      "erlc:EXTRA:Erlang baseline in make bench (installed via apt/dnf or host toolchain)"
    )
  fi
  printf "%-10s %-8s %-9s %s\n" "TOOL" "STATUS" "KIND" "PATH / USED FOR"
  printf "%-10s %-8s %-9s %s\n" "----" "------" "----" "---------------"
  local row t kind why p
  for row in "${rows[@]}"; do
    t="${row%%:*}"; row="${row#*:}"; kind="${row%%:*}"; why="${row#*:}"
    if p="$(command -v "$t" 2>/dev/null)"; then
      printf "%-10s %-8s %-9s %s\n" "$t" "OK" "$kind" "$p"
    else
      printf "%-10s %-8s %-9s %s\n" "$t" "MISSING" "$kind" "($(printf %s "$kind" | tr 'A-Z' 'a-z'): $why)"
      if [ "$kind" = "REQUIRED" ] || ( [ "$STRICT" -eq 1 ] && [ "$kind" = "OPTIONAL" ] ); then
        missing=$((missing + 1))
      fi
    fi
  done
  return "$missing"
}

TMP=""
cleanup() {
  if [ -n "${TMP}" ] && [ -d "${TMP}" ]; then
    rm -rf -- "${TMP}"
  fi
}
trap cleanup EXIT

ensure_tmp() {
  if [ -z "${TMP}" ]; then
    TMP="$(mktemp -d "${TMPDIR:-/tmp}/alien_setup_deps.XXXXXXXX")"
  fi
}

STAMP="$(date +%Y%m%d%H%M%S 2>/dev/null || echo now).$$"

# backup_path PATH: move an existing file/symlink/dir out of the way to PATH.bak.<stamp> (never delete user files).
backup_path() {
  local p="$1"
  if [ -e "$p" ] || [ -L "$p" ]; then
    mv -- "$p" "${p}.bak.${STAMP}"
    echo "[BACKUP] ${p} -> ${p}.bak.${STAMP}" >&2
  fi
}

# link_into_bin TARGET LINKPATH: (re)point LINKPATH at TARGET; an existing different file/link is backed up first.
link_into_bin() {
  local target="$1" link="$2"
  if [ -L "$link" ] && [ "$(readlink -- "$link")" = "$target" ]; then
    return 0
  fi
  backup_path "$link"
  ln -s -- "$target" "$link"
}

# write_wrapper PATH: install an executable script from stdin (backs up a different pre-existing file).
write_wrapper() {
  local dest="$1" tmpf
  tmpf="$(mktemp "${dest}.new.XXXXXX")"
  cat > "$tmpf"
  chmod 755 -- "$tmpf"
  if [ -f "$dest" ] && [ ! -L "$dest" ] && cmp -s -- "$tmpf" "$dest"; then
    rm -f -- "$tmpf"
    return 0
  fi
  backup_path "$dest"
  mv -- "$tmpf" "$dest"
}

# Shell prologue shared by the generated wrappers: drops empty components from colon lists
# (an empty LIBRARY_PATH/CPATH/LD_LIBRARY_PATH component means the CWD) and works when they are unset.
WRAPPER_PROLOGUE='[ -n "${HOME:-}" ] || { echo "wrapper: HOME is not set" >&2; exit 127; }
_clean() { _o=""; _i="$1"; while [ -n "$_i" ]; do case "$_i" in *:*) _c="${_i%%:*}"; _i="${_i#*:}";; *) _c="$_i"; _i="";; esac; [ -n "$_c" ] && _o="${_o:+$_o:}$_c"; done; printf "%s" "$_o"; }'

# pin_set VALUE: true when VALUE is a real 64-hex SHA-256 (not the TODO-PIN placeholder).
pin_set() {
  case "$1" in
    TODO-PIN|"") return 1 ;;
  esac
  [ "${#1}" -eq 64 ] && [ -z "$(printf '%s' "$1" | tr -d '0-9a-fA-F')" ]
}

# require_pin NAME URL DIGEST: refuse (exit 3, ends only the current component) when DIGEST is unpinned and --allow-unpinned was not given.
require_pin() {
  local name="$1" url="$2" digest="$3"
  if pin_set "$digest"; then
    return 0
  fi
  if [ "$ALLOW_UNPINNED" -eq 1 ]; then
    echo "[UNPINNED] ${name}: no pinned SHA-256 (TODO-PIN); --allow-unpinned given. Will download and execute/extract: ${url}" >&2
    return 0
  fi
  echo "[REFUSED] ${name}: the SHA-256 for ${url} is still TODO-PIN in scripts/setup-deps.sh; refusing to download and run unverified code. Fill in the digest, or pass --allow-unpinned to accept the risk explicitly." >&2
  exit 3   # 3 = refused (run_component reports it in the summary and moves on to the next component)
}

# verify_pin NAME FILE DIGEST: fail closed on mismatch; with an unpinned digest print the digest actually seen.
verify_pin() {
  local name="$1" file="$2" digest="$3" actual
  require_cmd sha256sum "verifying ${name}"
  actual="$(sha256sum -- "$file" | cut -d' ' -f1)"
  if pin_set "$digest"; then
    if [ "$actual" != "$(printf '%s' "$digest" | tr 'A-F' 'a-f')" ]; then
      echo "[ERR] ${name}: SHA-256 mismatch (expected ${digest}, got ${actual}); NOT executing." >&2
      rm -f -- "$file"
      exit 1
    fi
    echo "[OK] ${name}: SHA-256 matches the pinned digest (${actual})"
  else
    echo "[UNPINNED] ${name}: downloaded SHA-256 is ${actual} (not verified against a pinned digest; pin it in setup-deps.sh)" >&2
  fi
}

# fetch URL DEST: HTTPS-only download.
fetch() {
  require_cmd curl "downloading $1"
  curl --proto '=https' --tlsv1.2 -fsSL -- "$1" -o "$2"
}

host_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo x86_64 ;;
    aarch64|arm64) echo aarch64 ;;
    *) echo "[ERR] unsupported architecture $(uname -m)" >&2; exit 1 ;;
  esac
}

# Download and extract Ubuntu/Debian packages rootlessly into target_dir
apt_extract_pkgs() {
  require_cmd apt-get "rootless Debian/Ubuntu package extraction"
  require_cmd dpkg-deb "rootless Debian/Ubuntu package extraction"
  local target_dir="$1"
  shift
  ensure_tmp
  local dl_dir="${TMP}/debs_$$_${RANDOM}"
  mkdir -p -- "$dl_dir" "$target_dir"
  (
    cd "$dl_dir"
    for pkg in "$@"; do
      if ! apt-get download "$pkg" >/dev/null 2>&1; then
        echo "[WARN] apt-get download skipped unavailable package: $pkg" >&2
      fi
    done
    shopt -s nullglob
    local debs=(*.deb)
    if [ "${#debs[@]}" -eq 0 ]; then
      echo "[ERR] No .deb packages downloaded for: $*" >&2
      exit 1
    fi
    for deb in "${debs[@]}"; do
      dpkg-deb -x "$deb" "$target_dir"
    done
  )
}

# Collect recursive missing (not system-installed) apt dependency packages
collect_missing_apt_deps() {
  local root_pkg="$1"
  local pkg
  while IFS= read -r pkg; do
    [ -n "$pkg" ] || continue
    case "$pkg" in
      libc6|libc-bin|base-files|dpkg|gcc-*-base|libgcc-s1|libstdc++6|zlib1g|libzstd1) continue ;;
    esac
    if ! dpkg-query -W -f='${Status}\n' "$pkg" 2>/dev/null | grep -qx 'install ok installed'; then
      printf '%s\n' "$pkg"
    fi
  done < <(apt-cache depends --recurse --no-recommends --no-suggests --no-conflicts \
    --no-breaks --no-replaces --no-enhances "$root_pkg" 2>/dev/null \
    | grep -E '^[a-z0-9][a-z0-9.+-]+$' | sort -u)
}

install_make_rootless() {
  echo "[SETUP] Installing GNU make rootlessly into ${LOCAL_BIN}..."
  local root="${LOCAL_OPT}/make"
  apt_extract_pkgs "$root" make
  mkdir -p -- "${LOCAL_BIN}"
  [ -x "${root}/usr/bin/make" ] || { echo "[ERR] make not found after extraction under ${root}" >&2; exit 1; }
  link_into_bin "${root}/usr/bin/make" "${LOCAL_BIN}/make"
  "${LOCAL_BIN}/make" --version >/dev/null || { echo "[ERR] rootless make failed its smoke test" >&2; exit 1; }
}

install_binutils_rootless() {
  echo "[SETUP] Installing GNU binutils (as/ld/objdump) rootlessly into ${LOCAL_OPT}/binutils..."
  local root="${LOCAL_OPT}/binutils"
  local pkgs=()
  mapfile -t pkgs < <(collect_missing_apt_deps binutils)
  if [ "${#pkgs[@]}" -eq 0 ]; then
    pkgs=(binutils binutils-common binutils-x86-64-linux-gnu libbinutils libctf0 libctf-nobfd0 libgprofng0 libjansson4 libsframe1)
  fi
  apt_extract_pkgs "$root" "${pkgs[@]}"
  mkdir -p -- "${LOCAL_BIN}"
  for tool in as ld objdump ar nm readelf strip; do
    if [ -x "${root}/usr/bin/${tool}" ]; then
      write_wrapper "${LOCAL_BIN}/${tool}" <<EOF
#!/bin/sh
${WRAPPER_PROLOGUE}
_ll="\$(_clean "\${LD_LIBRARY_PATH-}")"
export LD_LIBRARY_PATH="\$HOME/.local/opt/binutils/usr/lib/x86_64-linux-gnu\${_ll:+:\$_ll}"
exec "\$HOME/.local/opt/binutils/usr/bin/${tool}" "\$@"
EOF
    fi
  done
  # Post-install smoke test: every tool the tests need must exist AND work (assemble, link, run, disassemble),
  # so a partial extraction is never reported as success.
  local t
  for t in as ld objdump; do
    [ -x "${LOCAL_BIN}/${t}" ] || { echo "[ERR] binutils install incomplete: ${LOCAL_BIN}/${t} missing" >&2; exit 1; }
  done
  ensure_tmp
  printf '.globl _start\n_start:\n  mov $42, %%edi\n  mov $60, %%eax\n  syscall\n' > "${TMP}/bu_smoke.s"
  "${LOCAL_BIN}/as" --64 "${TMP}/bu_smoke.s" -o "${TMP}/bu_smoke.o"
  "${LOCAL_BIN}/ld" "${TMP}/bu_smoke.o" -o "${TMP}/bu_smoke"
  local rc=0
  "${TMP}/bu_smoke" || rc=$?
  [ "$rc" -eq 42 ] || { echo "[ERR] binutils smoke binary returned ${rc}, expected 42" >&2; exit 1; }
  "${LOCAL_BIN}/objdump" -d "${TMP}/bu_smoke" | grep -q 'syscall' || { echo "[ERR] objdump smoke test failed" >&2; exit 1; }
  echo "[OK] Rootless binutils verified: $("${LOCAL_BIN}/as" --version | head -n1)"
}

# Relocate extracted libc6-dev GNU ld scripts (e.g., libc.so, libm.so) and dangling
# relative runtime .so symlinks so rootless GCC links cleanly even on hosts lacking
# system libc6-dev.
relocate_rootless_libc_dev() {
  local root="$1"
  local libdir="${root}/usr/lib/x86_64-linux-gnu"
  [ -d "$libdir" ] || return 0
  require_cmd python3 "relocating rootless libc6-dev linker scripts"
  python3 - "$root" "$libdir" <<'PYEOF'
import os, re, sys
root, libdir = sys.argv[1], sys.argv[2]
for entry in os.listdir(libdir):
    p = os.path.join(libdir, entry)
    if os.path.islink(p) and not os.path.exists(p):
        tgt = os.readlink(p)
        if not os.path.isabs(tgt):
            for sysd in ("/lib/x86_64-linux-gnu", "/usr/lib/x86_64-linux-gnu"):
                cand = os.path.join(sysd, tgt)
                if os.path.exists(cand):
                    os.unlink(p)
                    os.symlink(cand, p)
                    break
    elif os.path.isfile(p) and not os.path.islink(p) and entry.endswith(".so"):
        if os.path.getsize(p) <= 4096:
            data = open(p, "rb").read()
            if b"GROUP" in data and b"\x00" not in data:
                txt = data.decode("utf-8", errors="strict")
                def repl(m):
                    abs_path = m.group(0)
                    if os.path.exists(abs_path):
                        return abs_path
                    rel = abs_path.lstrip("/")
                    alt = os.path.join(root, rel)
                    return alt if os.path.exists(alt) else abs_path
                new_txt = re.sub(r"/(?:usr/)?lib[^\s()]+", repl, txt)
                if new_txt != txt:
                    with open(p, "w", encoding="utf-8") as f:
                        f.write(new_txt)
PYEOF
}

install_gcc_rootless() {
  echo "[SETUP] Installing GCC rootlessly into ${LOCAL_OPT}/gcc..."
  local root="${LOCAL_OPT}/gcc"
  local gcc_pkg
  gcc_pkg="$(apt-cache depends gcc 2>/dev/null | awk '/Depends: gcc-[0-9]+/{print $2; exit}')"
  if [ -z "$gcc_pkg" ]; then
    gcc_pkg="gcc-13"
  fi
  local gcc_ver="${gcc_pkg#gcc-}"
  local pkgs=()
  mapfile -t pkgs < <(collect_missing_apt_deps "$gcc_pkg")
  local extracted_libc_dev=0
  if [ ! -f /usr/include/stdio.h ] || [ ! -f /usr/lib/x86_64-linux-gnu/crt1.o ]; then
    pkgs+=(libc6-dev libc-dev-bin linux-libc-dev rpcsvc-proto)
    extracted_libc_dev=1
  fi
  pkgs+=("$gcc_pkg" "cpp-${gcc_ver}" "libgcc-${gcc_ver}-dev")
  local uniq_pkgs=()
  mapfile -t uniq_pkgs < <(printf '%s\n' "${pkgs[@]}" | sort -u)
  apt_extract_pkgs "$root" "${uniq_pkgs[@]}"

  if [ "$extracted_libc_dev" -eq 1 ]; then
    relocate_rootless_libc_dev "$root"
  fi

  local gcc_real=""
  for cand in "${root}/usr/bin/x86_64-linux-gnu-gcc-${gcc_ver}" "${root}/usr/bin/gcc-${gcc_ver}" "${root}/usr/bin/gcc"; do
    if [ -x "$cand" ]; then
      gcc_real="$cand"
      break
    fi
  done
  if [ -z "$gcc_real" ]; then
    echo "[ERR] Rootless GCC binary not found under ${root}/usr/bin" >&2
    exit 1
  fi
  local gcc_rel="${gcc_real#"${HOME}/"}"

  mkdir -p -- "${LOCAL_BIN}"
  write_wrapper "${LOCAL_BIN}/gcc" <<EOF
#!/bin/sh
${WRAPPER_PROLOGUE}
GCC_ROOT="\$HOME/.local/opt/gcc"
BINUTILS_ROOT="\$HOME/.local/opt/binutils"
GCC_VER="${gcc_ver}"
export GCC_EXEC_PREFIX="\$GCC_ROOT/usr/lib/gcc/"
export COMPILER_PATH="\$GCC_ROOT/usr/libexec/gcc/x86_64-linux-gnu/\$GCC_VER:\$GCC_ROOT/usr/lib/gcc/x86_64-linux-gnu/\$GCC_VER:\$HOME/.local/bin"
_lp="\$(_clean "\${LIBRARY_PATH-}")"
export LIBRARY_PATH="\$GCC_ROOT/usr/lib/gcc/x86_64-linux-gnu/\$GCC_VER:\$GCC_ROOT/usr/lib/x86_64-linux-gnu:/usr/lib/x86_64-linux-gnu\${_lp:+:\$_lp}"
_ll="\$(_clean "\${LD_LIBRARY_PATH-}")"
export LD_LIBRARY_PATH="\$GCC_ROOT/usr/lib/x86_64-linux-gnu:\$BINUTILS_ROOT/usr/lib/x86_64-linux-gnu\${_ll:+:\$_ll}"
_cp="\$(_clean "\${CPATH-}")"
export CPATH="\$GCC_ROOT/usr/lib/gcc/x86_64-linux-gnu/\$GCC_VER/include:\$GCC_ROOT/usr/include:\$GCC_ROOT/usr/include/x86_64-linux-gnu:/usr/include:/usr/include/x86_64-linux-gnu\${_cp:+:\$_cp}"
exec "\$HOME/${gcc_rel}" "\$@"
EOF
  link_into_bin "${LOCAL_BIN}/gcc" "${LOCAL_BIN}/cc"

  # Smoke-test rootless gcc end-to-end
  ensure_tmp
  printf '#include <stdio.h>\nint main(void) { return printf("") != 0; }\n' > "${TMP}/gcc_smoke.c"
  "${LOCAL_BIN}/gcc" -O2 "${TMP}/gcc_smoke.c" -o "${TMP}/gcc_smoke"
  "${TMP}/gcc_smoke"
  echo "[OK] Rootless GCC verified: $("${LOCAL_BIN}/gcc" --version | head -n1)"
}

install_node_rootless() {
  require_cmd tar "extracting the Node.js tarball"
  require_cmd xz "extracting the Node.js tarball (.tar.xz)"
  local node_arch="x64" digest="${NODE_SHA256_X64}"
  if [ "$(host_arch)" = "aarch64" ]; then node_arch="arm64"; digest="${NODE_SHA256_ARM64}"; fi
  local fname="node-${NODE_VERSION}-linux-${node_arch}.tar.xz"
  local url="https://nodejs.org/dist/${NODE_VERSION}/${fname}"
  require_pin "Node.js ${NODE_VERSION}" "$url" "$digest"
  echo "[SETUP] Installing Node.js ${NODE_VERSION} rootlessly into ${LOCAL_SHARE}/nodejs..."
  ensure_tmp
  fetch "$url" "${TMP}/${fname}"
  verify_pin "Node.js ${NODE_VERSION} tarball" "${TMP}/${fname}" "$digest"
  # extract to staging first so a failed extraction never destroys an existing installation
  mkdir -p -- "${TMP}/node_stage" "${LOCAL_SHARE}" "${LOCAL_BIN}"
  tar -xJf "${TMP}/${fname}" -C "${TMP}/node_stage" --strip-components=1
  [ -x "${TMP}/node_stage/bin/node" ] || { echo "[ERR] Node.js tarball did not contain bin/node" >&2; exit 1; }
  backup_path "${LOCAL_SHARE}/nodejs"
  mv -- "${TMP}/node_stage" "${LOCAL_SHARE}/nodejs"
  link_into_bin "${LOCAL_SHARE}/nodejs/bin/node" "${LOCAL_BIN}/node"
  link_into_bin "${LOCAL_SHARE}/nodejs/bin/npm"  "${LOCAL_BIN}/npm"
  link_into_bin "${LOCAL_SHARE}/nodejs/bin/npx"  "${LOCAL_BIN}/npx"
  echo "[OK] Node.js installed: $("${LOCAL_BIN}/node" --version)"
}

install_lean_rootless() {
  mkdir -p -- "${LOCAL_BIN}"
  if [ -x "${LEAN4_BIN}/lean" ]; then
    link_into_bin "${LEAN4_BIN}/lean" "${LOCAL_BIN}/lean"
    echo "[OK] Linked existing Lean 4: $("${LOCAL_BIN}/lean" --version | head -n1)"
    return 0
  fi
  if [ -x "${ELAN_BIN}/lean" ]; then
    link_into_bin "${ELAN_BIN}/lean" "${LOCAL_BIN}/lean"
    echo "[OK] Linked existing elan Lean 4: $("${LOCAL_BIN}/lean" --version | head -n1)"
    return 0
  fi
  require_cmd tar "extracting the elan release tarball"
  local earch digest
  earch="$(host_arch)"
  if [ "$earch" = "x86_64" ]; then digest="${ELAN_SHA256_X86_64}"; else digest="${ELAN_SHA256_AARCH64}"; fi
  local fname="elan-${earch}-unknown-linux-gnu.tar.gz"
  local url="https://github.com/leanprover/elan/releases/download/${ELAN_VERSION}/${fname}"
  require_pin "elan ${ELAN_VERSION}" "$url" "$digest"
  echo "[SETUP] Installing Lean 4 (${LEAN_TOOLCHAIN}) via elan ${ELAN_VERSION} into ${HOME}/.elan..."
  ensure_tmp
  fetch "$url" "${TMP}/${fname}"
  verify_pin "elan ${ELAN_VERSION} release tarball" "${TMP}/${fname}" "$digest"
  mkdir -p -- "${TMP}/elan_stage"
  tar -xzf "${TMP}/${fname}" -C "${TMP}/elan_stage"
  [ -x "${TMP}/elan_stage/elan-init" ] || { echo "[ERR] elan tarball did not contain elan-init" >&2; exit 1; }
  echo "[EXEC] ${TMP}/elan_stage/elan-init -y --default-toolchain ${LEAN_TOOLCHAIN} --no-modify-path" >&2
  "${TMP}/elan_stage/elan-init" -y --default-toolchain "${LEAN_TOOLCHAIN}" --no-modify-path
  link_into_bin "${ELAN_BIN}/lean" "${LOCAL_BIN}/lean"
  echo "[OK] Lean 4 verified: $("${LOCAL_BIN}/lean" --version | head -n1)"
}

install_rustc_rootless() {
  mkdir -p -- "${LOCAL_BIN}"
  if [ ! -x "${CARGO_BIN}/rustc" ]; then
    local rarch digest
    rarch="$(host_arch)"
    if [ "$rarch" = "x86_64" ]; then digest="${RUSTUP_SHA256_X86_64}"; else digest="${RUSTUP_SHA256_AARCH64}"; fi
    local url="https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/${rarch}-unknown-linux-gnu/rustup-init"
    require_pin "rustup-init ${RUSTUP_VERSION}" "$url" "$digest"
    echo "[SETUP] Installing Rust (rustc/cargo) via rustup-init ${RUSTUP_VERSION} into ${CARGO_BIN}..."
    ensure_tmp
    fetch "$url" "${TMP}/rustup-init"
    verify_pin "rustup-init ${RUSTUP_VERSION}" "${TMP}/rustup-init" "$digest"
    chmod 755 -- "${TMP}/rustup-init"
    echo "[EXEC] ${TMP}/rustup-init -y --profile minimal --no-modify-path" >&2
    "${TMP}/rustup-init" -y --profile minimal --no-modify-path
  fi
  link_into_bin "${CARGO_BIN}/rustc" "${LOCAL_BIN}/rustc"
  link_into_bin "${CARGO_BIN}/cargo" "${LOCAL_BIN}/cargo"
  echo "[OK] Rust verified: $("${LOCAL_BIN}/rustc" --version)"
}

if [ "$CHECK_ONLY" -eq 1 ]; then
  rc=0
  check_deps_table || rc=$?
  if [ "$rc" -eq 0 ]; then
    if [ "$STRICT" -eq 1 ]; then
      echo "[OK] All selected Alien dependencies are installed (--strict)."
    else
      echo "[OK] All REQUIRED dependencies are present; missing OPTIONAL tools (if any) only skip the checks that need them. Use --check --strict for 'everything installed'."
    fi
    exit 0
  else
    if [ "$STRICT" -eq 1 ]; then
      echo "[MISSING] ${rc} tool(s) of the selected profile are missing. Run './scripts/setup-deps.sh' (or 'make setup-deps') to install them." >&2
    else
      echo "[MISSING] ${rc} REQUIRED tool(s) missing (sh + coreutils/findutils, see the REQUIRED rows above)." >&2
    fi
    exit 1
  fi
fi

mkdir -p -- "${LOCAL_BIN}"
ensure_tmp   # created here (not inside component subshells) so cleanup() always removes it

# run_component NAME CMD...: run one install step in a subshell with errexit ACTIVE, so a refusal or failure
# (any `exit`/error inside it) ends only that component.  The remaining components still run; every failure is
# recorded in FAILED[] and summarised at the end (the script then exits non-zero).
FAILED=()
run_component() {
  local name="$1" rc=0
  shift
  set +e
  ( set -e; "$@" )
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    return 0
  elif [ "$rc" -eq 3 ]; then
    FAILED+=("${name}: REFUSED (unpinned SHA-256 digest; pin it in scripts/setup-deps.sh or pass --allow-unpinned)")
  else
    FAILED+=("${name}: FAILED (exit ${rc}; see the messages above)")
  fi
  echo "[SKIP] ${name}: not installed; continuing with the remaining components" >&2
  return 0
}

install_system_packages() {
  local apt_pkgs=()
  have_cmd python3 || apt_pkgs+=(python3)
  have_cmd git     || apt_pkgs+=(git)
  have_cmd curl    || apt_pkgs+=(curl ca-certificates)
  have_cmd make    || apt_pkgs+=(make)
  if ! have_cmd as || ! have_cmd ld || ! have_cmd objdump; then
    apt_pkgs+=(binutils)
  fi
  if ( ! have_cmd cc && ! have_cmd gcc ) || ( [ "$MODE" = "all" ] && ! have_cmd gcc ); then
    apt_pkgs+=(gcc libc6-dev)
  fi
  if ! have_cmd cc && have_cmd gcc; then
    mkdir -p -- "$LOCAL_BIN"
    link_into_bin "$(command -v gcc)" "$LOCAL_BIN/cc"
  fi
  if ! have_cmd node; then
    apt_pkgs+=(nodejs)
  fi
  if [ "$MODE" = "all" ]; then
    have_cmd go || apt_pkgs+=(golang-go)
    if ! have_cmd erl || ! have_cmd erlc; then
      apt_pkgs+=(erlang-base)
    fi
  fi
  if [ "${#apt_pkgs[@]}" -gt 0 ]; then
    echo "[SETUP] Installing system packages via apt-get: ${apt_pkgs[*]}"
    run_apt_install "${apt_pkgs[@]}"
  fi
}

install_gcc_or_link_cc() {
  if ! have_cmd gcc; then
    install_gcc_rootless
  elif ! have_cmd cc; then
    link_into_bin "$(command -v gcc)" "${LOCAL_BIN}/cc"
  fi
}

install_lean_or_link() {
  if [ ! -x "${LOCAL_BIN}/lean" ] && ! have_cmd lean; then
    install_lean_rootless
  elif [ -x "${LEAN4_BIN}/lean" ] && [ ! -e "${LOCAL_BIN}/lean" ]; then
    link_into_bin "${LEAN4_BIN}/lean" "${LOCAL_BIN}/lean"
  elif [ -x "${ELAN_BIN}/lean" ] && [ ! -e "${LOCAL_BIN}/lean" ]; then
    link_into_bin "${ELAN_BIN}/lean" "${LOCAL_BIN}/lean"
  fi
}

install_rust_or_link() {
  if ! have_cmd rustc; then
    install_rustc_rootless
  elif [ -x "${CARGO_BIN}/rustc" ] && [ ! -e "${LOCAL_BIN}/rustc" ]; then
    link_into_bin "${CARGO_BIN}/rustc" "${LOCAL_BIN}/rustc"
    link_into_bin "${CARGO_BIN}/cargo" "${LOCAL_BIN}/cargo"
  fi
}

# 1. System-wide apt path when root or passwordless sudo is available
if have_sudo_apt; then
  run_component "system packages (apt)" install_system_packages
else
  # 2. Rootless user-local path (no sudo required!)
  if ! have_cmd make; then
    run_component "make" install_make_rootless
  fi
  if ! have_cmd as || ! have_cmd ld || ! have_cmd objdump; then
    run_component "binutils (as/ld/objdump)" install_binutils_rootless
  fi
  if ! have_cmd node; then
    run_component "node" install_node_rootless
  fi
  if ! have_cmd cc || ( [ "$MODE" = "all" ] && ! have_cmd gcc ); then
    run_component "gcc/cc" install_gcc_or_link_cc
  fi
fi

# 3. Lean 4 (always user-local or symlinked into ~/.local/bin)
run_component "lean" install_lean_or_link

# 4. Rust toolchain (only in --all mode)
if [ "$MODE" = "all" ]; then
  run_component "rust (rustc/cargo)" install_rust_or_link
fi

echo ""
STRICT=1   # after an install run, report success only if everything of the profile is present
tbl_rc=0
check_deps_table || tbl_rc=$?
if [ "${#FAILED[@]}" -gt 0 ]; then
  echo "[SUMMARY] ${#FAILED[@]} component(s) were not installed:" >&2
  for f in "${FAILED[@]}"; do echo "  - ${f}" >&2; done
fi
if [ "${#FAILED[@]}" -eq 0 ] && [ "$tbl_rc" -eq 0 ]; then
  echo "[PASS] All Alien dependencies are installed and ready."
else
  echo "[FAIL] Some dependencies are still missing." >&2
  exit 1
fi
