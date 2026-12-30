#!/usr/bin/env bash
# One-time idempotent dependency setup for Alien development, testing, formal verification, and
# 7-language benchmarking on Linux x86-64. Compiled Alien binaries and Stage-2 self-hosting have
# ZERO external runtime/compiler dependencies (0 gcc, 0 as/ld, 0 libc, 0 Python); these tools only
# enable the Makefile and cold bootstrap (make/cc), GAS and ELF checks (as/ld/objdump), JS parity
# (node), Lean 4 kernel checks (lean), and benchmark baselines (gcc/rustc/go/erl/erlc).
# Works with root/passwordless sudo (apt-get) and completely rootless, extracting user-local tools
# into ~/.local/{bin,opt,share} and ~/.cargo/bin.
# REQUIRED vs OPTIONAL: the toolchain needs a POSIX shell + coreutils/findutils (sh, find, stat, mkdir,
# touch, mktemp, timeout, sha256sum, realpath, id, getent) plus the Linux kernel; everything else is
# optional. `--check` therefore exits non-zero only for a missing REQUIRED tool, while `--check --strict`
# exits non-zero when any tool of the selected profile is missing. A cold `make bootstrap` also needs a
# C11 compiler (cc) + libm exactly once, reported as OPTIONAL here.
# Supply chain: every download is pinned to an exact version and SHA-256 digest below and verified
# BEFORE it runs or extracts. An empty or non-64-hex digest refuses the step unless --allow-unpinned
# is given (which prints what will be fetched and the digest actually seen). Pre-existing files in
# ~/.local/bin and ~/.local/share/nodejs move to a timestamped *.bak.<stamp> backup, never deleted.
# This script needs bash (arrays, local, pipefail), so under a plain POSIX sh it fails clearly instead.
if [ -z "${BASH_VERSION:-}" ]; then
  echo "setup-deps.sh: this script must be run with bash (bash tools/scripts/setup-deps.sh), not sh" >&2; exit 1
fi
set -euo pipefail

resolve_abs_dir() {
  local p="$1" rp
  if command -v realpath >/dev/null 2>&1 && rp="$(realpath -m -- "$p" 2>/dev/null)" && [ -n "$rp" ]; then p="$rp"
  else case "$p" in /*) ;; *) p="${PWD%/}/${p}" ;; esac; fi
  if [ "$p" = "/" ]; then printf '/\n'; else printf '%s\n' "${p%/}"; fi
}
HOME_DIR="$(resolve_abs_dir "${HOME}")"; HOME_PREFIX="${HOME_DIR%/}"
LOCAL_BIN="${HOME_PREFIX}/.local/bin"; LOCAL_OPT="${HOME_PREFIX}/.local/opt"
LOCAL_SHARE="${HOME_PREFIX}/.local/share"; LEAN4_BIN="${HOME_PREFIX}/.local/lean4/bin"
ELAN_HOME_DIR="$(resolve_abs_dir "${ELAN_HOME:-${HOME_PREFIX}/.elan}")"
CARGO_HOME_DIR="$(resolve_abs_dir "${CARGO_HOME:-${HOME_PREFIX}/.cargo}")"
if [ -n "${ELAN_HOME:-}" ]; then export ELAN_HOME="${ELAN_HOME_DIR}"; fi
if [ -n "${CARGO_HOME:-}" ]; then export CARGO_HOME="${CARGO_HOME_DIR}"; fi
ELAN_BIN="${ELAN_HOME_DIR%/}/bin"; CARGO_BIN="${CARGO_HOME_DIR%/}/bin"
# Keep lowercase and uppercase proxy variables in sync so both apt-get (lowercase) and curl/elan/rustup see them.
for _pair in "http_proxy HTTP_PROXY" "https_proxy HTTPS_PROXY" "no_proxy NO_PROXY"; do
  _p="${_pair%% *}"; _u="${_pair#* }"
  if [ -z "${!_p:-}" ] && [ -n "${!_u:-}" ]; then export "${_p}=${!_u}"
  elif [ -z "${!_u:-}" ] && [ -n "${!_p:-}" ]; then export "${_u}=${!_p}"; fi
done; unset _pair _p _u
# --- Pinned downloads (version + verified 64-hex SHA-256, one artifact per line).
ELAN_VERSION="v3.1.1"; ELAN_SHA256_X86_64="4f084c99b3cd2cda057f690792541f679aa3f43f695941dc3a6874895f78e87e"  # elan-x86_64-unknown-linux-gnu.tar.gz from github.com/leanprover/elan/releases/download/${ELAN_VERSION}/
ELAN_SHA256_AARCH64="85a362a8ad8fcff0bd61a14f0f68cb309ae464213313ad3422d4ffc0c3f34080"  # elan-aarch64-unknown-linux-gnu.tar.gz
LEAN_TOOLCHAIN="${ALIEN_LEAN_TOOLCHAIN:-stable}"  # fetched by elan itself (elan verifies nothing beyond TLS to github.com)
RUSTUP_VERSION="1.27.1"; RUSTUP_SHA256_X86_64="6aeece6993e902708983b209d04c0d1dbb14ebb405ddb87def578d41f920f56d"  # static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init
RUSTUP_SHA256_AARCH64="1cffbf51e63e634c746f741de50649bbbcbd9dbe1de363c9ecef64e278dba2b2"
NODE_VERSION="v22.12.0"; NODE_SHA256_X64="22982235e1b71fa8850f82edd09cdae7e3f32df1764a9ec298c72d25ef2c164f"  # node-${NODE_VERSION}-linux-x64.tar.xz from nodejs.org/dist/${NODE_VERSION}/
NODE_SHA256_ARM64="8cfd5a8b9afae5a2e0bd86b0148ca31d2589c0ea669c2d0b11c132e35d90ed68"
# Optional AlienNet v3 benchmark baselines (bench/os_net/run_bench.aln, Section 8.1), never fetched by
# default; a missing baseline prints [SKIP] and records "status": "unavailable".
OS_NET_LWIP_VERSION="STABLE-2_2_0_RELEASE"; OS_NET_LWIP_SHA256="631bead5344605141ab5367dc7913eb81671469d5467c40cdb29701313855afe"  # github.com/lwip-tcpip/lwip/archive/refs/tags/${OS_NET_LWIP_VERSION}.tar.gz
OS_NET_SMOLTCP_VERSION="v0.12.0"; OS_NET_SMOLTCP_SHA256="bd76729add67d9b5738971323e292c564842b18fc54463fd98e13efabae41050"  # github.com/smoltcp-rs/smoltcp/archive/refs/tags/${OS_NET_SMOLTCP_VERSION}.tar.gz
OS_NET_MBEDTLS_VERSION="mbedtls-3.6.2"; OS_NET_MBEDTLS_SHA256="8b54fb9bcf4d5a7078028e0520acddefb7900b3e66fec7f7175bb5b7d85ccdca"  # github.com/Mbed-TLS/mbedtls/releases/download/${OS_NET_MBEDTLS_VERSION}/mbedtls-3.6.2.tar.bz2
OS_NET_LLHTTP_VERSION="v9.2.1"; OS_NET_LLHTTP_SHA256="3c163891446e529604b590f9ad097b2e98b5ef7e4d3ddcf1cf98b62ca668f23e"  # github.com/nodejs/llhttp/archive/refs/tags/release/${OS_NET_LLHTTP_VERSION}.tar.gz
OS_NET_NGHTTP2_VERSION="v1.64.0"; OS_NET_NGHTTP2_SHA256="88bb94c9e4fd1c499967f83dece36a78122af7d5fb40da2019c56b9ccc6eb9dd"  # github.com/nghttp2/nghttp2/releases/download/${OS_NET_NGHTTP2_VERSION}/nghttp2-1.64.0.tar.xz
OS_NET_LSQPACK_VERSION="v2.6.1"; OS_NET_LSQPACK_SHA256="b6c91e8974876c69788fbb7d84c5d49a9a3c932c168fe353261923c742d3d635"  # github.com/litespeedtech/ls-qpack/archive/refs/tags/${OS_NET_LSQPACK_VERSION}.tar.gz
export PATH="${LOCAL_BIN}:${LEAN4_BIN}:${ELAN_BIN}:${CARGO_BIN}:${PATH}"
MODE="all"; CHECK_ONLY=0; STRICT=0; ALLOW_UNPINNED=0

usage() {
  cat <<'EOF'
Usage: tools/scripts/setup-deps.sh [--check [--strict]] [--core | --all] [--allow-unpinned] [--help]

Options:
  --check   Report dependency status. Exits 1 only if a REQUIRED tool (sh, find, stat, mkdir, touch, mktemp,
            timeout, sha256sum, realpath, id, getent) is missing;
            optional tools (make, cc, as, ld, objdump, node, lean, gcc, rustc, ...) are only reported.
  --strict  With --check: exit 1 if ANY tool of the selected profile is missing ("everything present").
  --core    Only check/install core, bootstrap & test deps (make, cc, as, ld, objdump, node, lean).
  --all     Check/install all deps including bench compilers (gcc, rustc; go/erl/erlc via apt when available) [default].
  --allow-unpinned
            Permit an install step with an empty/unpinned SHA-256 to run anyway; the exact URL and
            the digest actually downloaded are printed first.  Without it such steps refuse to run.
  -h,--help Show this help message.
EOF
}
while [ "$#" -gt 0 ]; do
  case "$1" in
    --check) CHECK_ONLY=1 ;; --core) MODE="core" ;; --all) MODE="all" ;;
    --strict) STRICT=1 ;; --allow-unpinned) ALLOW_UNPINNED=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "setup-deps.sh: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac; shift
done
have_cmd() {
  command -v "$1" >/dev/null 2>&1
}
require_cmd() {
  have_cmd "$1" || { echo "[ERR] Missing required prerequisite '${1}' (${2}). Install '${1}' with your OS package manager first." >&2; exit 1; }
}
first_line() { printf '%s\n' "${1%%$'\n'*}"; }
die() { echo "$1" >&2; exit "${2:-1}"; }
need_x() { [ -x "$1" ] || die "$2"; }
have_sudo_apt() { have_cmd apt-get && { [ "$(id -u)" -eq 0 ] || sudo -n true >/dev/null 2>&1; }; }
run_apt_install() {
  if [ "$(id -u)" -eq 0 ]; then
    DEBIAN_FRONTEND=noninteractive apt-get update -qq
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends -- "$@"; return
  fi
  local sudo_cmd=(sudo -n) proxy_vars="http_proxy,https_proxy,no_proxy,HTTP_PROXY,HTTPS_PROXY,NO_PROXY"
  if [ -n "${http_proxy:-}${https_proxy:-}${no_proxy:-}" ] && sudo -n --preserve-env="${proxy_vars}" true >/dev/null 2>&1; then
    sudo_cmd=(sudo -n --preserve-env="${proxy_vars}"); fi
  "${sudo_cmd[@]}" DEBIAN_FRONTEND=noninteractive apt-get update -qq
  "${sudo_cmd[@]}" DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends -- "$@"
}

# Prints the table; returns how many missing tools count for the exit status (REQUIRED, or every profile tool with --strict).
check_deps_table() {
  local missing=0 row t kind why p
  local rows=(  # name:kind:purpose  (kind REQUIRED|OPTIONAL)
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
    "lean:OPTIONAL:Lean 4 kernel checks (make verify)" )
  if [ "$MODE" = "all" ]; then rows+=(
      "gcc:OPTIONAL:C baseline in make bench"
      "rustc:OPTIONAL:Rust baseline in make bench"
      "go:EXTRA:Go baseline in make bench (installed via apt/dnf or host toolchain)"
      "erl:EXTRA:Erlang baseline in make bench (installed via apt/dnf or host toolchain)"
      "erlc:EXTRA:Erlang baseline in make bench (installed via apt/dnf or host toolchain)" ); fi
  printf "%-10s %-8s %-9s %s\n" "TOOL" "STATUS" "KIND" "PATH / USED FOR"
  printf "%-10s %-8s %-9s %s\n" "----" "------" "----" "---------------"
  for row in "${rows[@]}"; do
    t="${row%%:*}"; row="${row#*:}"; kind="${row%%:*}"; why="${row#*:}"
    if p="$(command -v "$t" 2>/dev/null)"; then printf "%-10s %-8s %-9s %s\n" "$t" "OK" "$kind" "$p"
    else
      printf "%-10s %-8s %-9s %s\n" "$t" "MISSING" "$kind" "($(printf %s "$kind" | tr 'A-Z' 'a-z'): $why)"
      if [ "$kind" = "REQUIRED" ] || { [ "$STRICT" -eq 1 ] && [ "$kind" = "OPTIONAL" ]; }; then missing=$((missing + 1)); fi
    fi
  done
  return "$missing"
}

TMP=""; STAMP="$(date +%Y%m%d%H%M%S 2>/dev/null || echo now).$$"
cleanup() { if [ -n "${TMP}" ] && [ -d "${TMP}" ]; then rm -rf -- "${TMP}"; fi; }
trap cleanup EXIT
ensure_tmp() { [ -n "${TMP}" ] || TMP="$(mktemp -d "${TMPDIR:-/tmp}/alien_setup_deps.XXXXXXXX")"; }
# backup_path PATH: move an existing file/symlink/dir out of the way to PATH.bak.<stamp> (never delete user files).
backup_path() {
  local p="${1%/}"; [ -n "$p" ] || return 0
  if [ -e "$p" ] || [ -L "$p" ]; then mv -- "$p" "${p}.bak.${STAMP}"; echo "[BACKUP] ${p} -> ${p}.bak.${STAMP}" >&2; fi
}
# link_into_bin TARGET LINKPATH: (re)point LINKPATH at TARGET; an existing different file/link is backed up first.
link_into_bin() {
  local target="$1" link="$2"
  if [ -L "$link" ] && [ "$(readlink -- "$link")" = "$target" ]; then return 0; fi
  backup_path "$link"; ln -s -- "$target" "$link"
}
# link_if_x TARGET LINKPATH: link an executable TARGET only when LINKPATH does not exist yet.
link_if_x() { if [ -x "$1" ] && [ ! -e "$2" ]; then link_into_bin "$1" "$2"; fi; }
# write_wrapper PATH: install an executable script from stdin (backs up a different pre-existing file).
write_wrapper() {
  local dest="$1" tmpf; tmpf="$(mktemp -- "${dest}.new.XXXXXX")"
  cat > "$tmpf"; chmod 755 -- "$tmpf"
  if [ -f "$dest" ] && [ ! -L "$dest" ] && cmp -s -- "$tmpf" "$dest"; then rm -f -- "$tmpf"; return 0; fi
  backup_path "$dest"; mv -- "$tmpf" "$dest"
}
# Shell prologue shared by generated wrappers: drops empty components from colon lists (an empty
# LIBRARY_PATH/CPATH/LD_LIBRARY_PATH component means the CWD) and works when they are unset.
WRAPPER_PROLOGUE='[ -n "${HOME:-}" ] || { echo "wrapper: HOME is not set" >&2; exit 127; }
_clean() { _o=""; _i="$1"; while [ -n "$_i" ]; do case "$_i" in *:*) _c="${_i%%:*}"; _i="${_i#*:}";; *) _c="$_i"; _i="";; esac; [ -n "$_c" ] && _o="${_o:+$_o:}$_c"; done; printf "%s" "$_o"; }'
pin_set() { [[ "${1:-}" =~ ^[0-9a-fA-F]{64}$ ]]; }  # true for an exact 64-hex SHA-256 digest (immune to trailing newlines)
# require_pin NAME URL DIGEST: refuse (exit 3, so run_component reports it and moves on) when DIGEST is
# unpinned and --allow-unpinned was not given.
require_pin() {
  local name="$1" url="$2" digest="$3"
  if pin_set "$digest"; then return 0; fi
  if [ "$ALLOW_UNPINNED" -eq 1 ]; then
    echo "[UNPINNED] ${name}: no pinned SHA-256; --allow-unpinned given. Will download and execute/extract: ${url}" >&2; return 0; fi
  die "[REFUSED] ${name}: no pinned SHA-256 for ${url} in tools/scripts/setup-deps.sh; refusing to download and run unverified code. Fill in the digest, or pass --allow-unpinned to accept the risk explicitly." 3
}
# fail_pin MESSAGE FILE CODE: report, remove the unverified download, and end only this component.
fail_pin() { echo "$1" >&2; rm -f -- "$2"; exit "$3"; }
# verify_pin NAME FILE DIGEST: fail closed on mismatch or unpinned digest without --allow-unpinned.
verify_pin() {
  local name="$1" file="$2" digest="$3" actual
  require_cmd sha256sum "verifying ${name}"
  actual="$(sha256sum -- "$file" | cut -d' ' -f1)"; actual="${actual#\\}"
  pin_set "$actual" || fail_pin "[ERR] ${name}: sha256sum returned malformed digest '${actual}'; NOT executing." "$file" 1
  if pin_set "$digest"; then
    [ "$actual" = "$(printf '%s' "$digest" | tr 'A-F' 'a-f')" ] \
      || fail_pin "[ERR] ${name}: SHA-256 mismatch (expected ${digest}, got ${actual}); NOT executing." "$file" 1
    echo "[OK] ${name}: SHA-256 matches the pinned digest (${actual})"
  elif [ "$ALLOW_UNPINNED" -eq 1 ]; then
    echo "[UNPINNED] ${name}: downloaded SHA-256 is ${actual} (not verified against a pinned digest; pin it in setup-deps.sh)" >&2
  else fail_pin "[REFUSED] ${name}: unpinned digest without --allow-unpinned; NOT executing." "$file" 3; fi
}
fetch() {  # fetch URL DEST: HTTPS-only download
  require_cmd curl "downloading $1"
  curl --proto '=https' --tlsv1.2 -fsSL -o "$2" -- "$1"
}
# fetch_pinned SETUP_MSG PIN_NAME URL DIGEST FILENAME VERIFY_NAME: check the pin, announce, download
# into the temp dir, and verify before the caller executes or extracts anything.
fetch_pinned() {
  require_pin "$2" "$3" "$4"; echo "$1"; ensure_tmp
  fetch "$3" "${TMP}/$5"; verify_pin "$6" "${TMP}/$5" "$4"
}
host_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo x86_64 ;; aarch64|arm64) echo aarch64 ;;
    *) echo "[ERR] unsupported architecture $(uname -m)" >&2; exit 1 ;;
  esac
}
# Download and extract Ubuntu/Debian packages rootlessly into target_dir, warning on unavailable ones.
apt_extract_pkgs() {
  require_cmd apt-get "rootless Debian/Ubuntu package extraction"
  require_cmd dpkg-deb "rootless Debian/Ubuntu package extraction"
  local target_dir="$1"; shift; ensure_tmp
  local dl_dir="${TMP}/debs_$$_${RANDOM}"; mkdir -p -- "$dl_dir" "$target_dir"
  (
    cd "$dl_dir"
    for pkg in "$@"; do
      apt-get download -- "$pkg" >/dev/null 2>&1 || echo "[WARN] apt-get download skipped unavailable package: $pkg" >&2
    done
    shopt -s nullglob; local debs=(*.deb)
    if [ "${#debs[@]}" -eq 0 ]; then echo "[ERR] No .deb packages downloaded for: $*" >&2; exit 1; fi
    for deb in "${debs[@]}"; do dpkg-deb -x -- "$deb" "$target_dir"; done
  )
}
# Collect recursive missing (not system-installed) apt dependency packages for one root package.
collect_missing_apt_deps() {
  local root_pkg="$1" pkg status
  while IFS= read -r pkg; do
    [ -n "$pkg" ] || continue
    case "$pkg" in libc6|libc-bin|base-files|dpkg|gcc-*-base|libgcc-s1|libstdc++6|zlib1g|libzstd1) continue ;; esac
    status="$(dpkg-query -W -f='${Status}\n' -- "$pkg" 2>/dev/null || true)"
    [ "$status" = "install ok installed" ] || printf '%s\n' "$pkg"
  done < <(apt-cache depends --recurse --no-recommends --no-suggests --no-conflicts \
    --no-breaks --no-replaces --no-enhances -- "$root_pkg" 2>/dev/null \
    | grep -E '^[a-z0-9][a-z0-9.+-]+$' | sort -u)
}

install_make_rootless() {
  echo "[SETUP] Installing GNU make rootlessly into ${LOCAL_BIN}..."
  local root="${LOCAL_OPT}/make"; apt_extract_pkgs "$root" make; mkdir -p -- "${LOCAL_BIN}"
  need_x "${root}/usr/bin/make" "[ERR] make not found after extraction under ${root}"
  link_into_bin "${root}/usr/bin/make" "${LOCAL_BIN}/make"
  "${LOCAL_BIN}/make" --version >/dev/null || die "[ERR] rootless make failed its smoke test"
}
install_binutils_rootless() {
  echo "[SETUP] Installing GNU binutils (as/ld/objdump) rootlessly into ${LOCAL_OPT}/binutils..."
  local arch multiarch bu_arch_pkg root="${LOCAL_OPT}/binutils" pkgs=()
  arch="$(host_arch)"; multiarch="${arch}-linux-gnu"
  if [ "$arch" = "x86_64" ]; then bu_arch_pkg="binutils-x86-64-linux-gnu"; else bu_arch_pkg="binutils-aarch64-linux-gnu"; fi
  mapfile -t pkgs < <(collect_missing_apt_deps binutils)
  if [ "${#pkgs[@]}" -eq 0 ]; then
    pkgs=(binutils binutils-common "$bu_arch_pkg" libbinutils libctf0 libctf-nobfd0 libgprofng0 libjansson4 libsframe1); fi
  apt_extract_pkgs "$root" "${pkgs[@]}"; mkdir -p -- "${LOCAL_BIN}"
  for tool in as ld objdump ar nm readelf strip; do
    if [ -x "${root}/usr/bin/${tool}" ]; then
      write_wrapper "${LOCAL_BIN}/${tool}" <<EOF
#!/bin/sh
${WRAPPER_PROLOGUE}
_ll="\$(_clean "\${LD_LIBRARY_PATH-}")"
export LD_LIBRARY_PATH="\$HOME/.local/opt/binutils/usr/lib/${multiarch}\${_ll:+:\$_ll}"
exec "\$HOME/.local/opt/binutils/usr/bin/${tool}" "\$@"
EOF
    fi
  done
  # Every tool the tests need must exist AND work (assemble, link, run, disassemble), so a partial
  # extraction is never reported as success.
  local t; for t in as ld objdump; do
    need_x "${LOCAL_BIN}/${t}" "[ERR] binutils install incomplete: ${LOCAL_BIN}/${t} missing"; done
  ensure_tmp; local smoke_insn="syscall"
  if [ "$arch" = "x86_64" ]; then
    printf '.globl _start\n_start:\n  mov $42, %%edi\n  mov $60, %%eax\n  syscall\n' > "${TMP}/bu_smoke.s"
    "${LOCAL_BIN}/as" --64 "${TMP}/bu_smoke.s" -o "${TMP}/bu_smoke.o"
  else
    smoke_insn="svc"; printf '.globl _start\n_start:\n  mov w0, #42\n  mov w8, #93\n  svc #0\n' > "${TMP}/bu_smoke.s"
    "${LOCAL_BIN}/as" "${TMP}/bu_smoke.s" -o "${TMP}/bu_smoke.o"
  fi
  "${LOCAL_BIN}/ld" "${TMP}/bu_smoke.o" -o "${TMP}/bu_smoke"
  local rc=0; "${TMP}/bu_smoke" || rc=$?
  [ "$rc" -eq 42 ] || die "[ERR] binutils smoke binary returned ${rc}, expected 42"
  local dis as_ver; dis="$("${LOCAL_BIN}/objdump" -d -- "${TMP}/bu_smoke")"
  case "$dis" in *"${smoke_insn}"*) ;; *) die "[ERR] objdump smoke test failed" ;; esac
  as_ver="$("${LOCAL_BIN}/as" --version)"; echo "[OK] Rootless binutils verified: $(first_line "$as_ver")"
}
# Relocate extracted libc6-dev GNU ld scripts (libc.so, libm.so) and dangling relative runtime .so
# symlinks, so rootless GCC links cleanly even on hosts lacking system libc6-dev.
relocate_rootless_libc_dev() {
  local root="$1" multiarch="${2:-$(host_arch)-linux-gnu}" libdir
  libdir="${root}/usr/lib/${multiarch}"; [ -d "$libdir" ] || return 0
  require_cmd python3 "relocating rootless libc6-dev linker scripts"
  python3 - "$root" "$libdir" "$multiarch" <<'PYEOF'
import os, re, sys
root, libdir, multiarch = sys.argv[1:4]
sys_dirs = (f"/lib/{multiarch}", f"/usr/lib/{multiarch}")
for entry in os.listdir(libdir):
    p = os.path.join(libdir, entry)
    if os.path.islink(p) and not os.path.exists(p):
        tgt = os.readlink(p)
        if os.path.isabs(tgt):
            continue
        cands = [os.path.normpath(os.path.join(sysd, rel)) for sysd in sys_dirs
                 for rel in (tgt, os.path.basename(tgt))]
        cand = next((c for c in cands if os.path.exists(c)), None)
        if cand:
            os.unlink(p); os.symlink(cand, p)
    elif os.path.isfile(p) and not os.path.islink(p) and entry.endswith(".so") and os.path.getsize(p) <= 4096:
        data = open(p, "rb").read()
        if b"GROUP" not in data or b"\x00" in data:
            continue
        txt = data.decode("utf-8", errors="strict")
        def repl(m):
            abs_path = m.group(0)
            if os.path.exists(abs_path):
                return abs_path
            alt = os.path.join(root, abs_path.lstrip("/"))
            return alt if os.path.exists(alt) else abs_path
        new_txt = re.sub(r"/(?:usr/)?lib[^\s()]+", repl, txt)
        if new_txt != txt:
            with open(p, "w", encoding="utf-8") as f:
                f.write(new_txt)
PYEOF
}
install_gcc_rootless() {
  echo "[SETUP] Installing GCC rootlessly into ${LOCAL_OPT}/gcc..."
  local multiarch root="${LOCAL_OPT}/gcc" gcc_pkg extracted_libc_dev=0 pkgs=() uniq_pkgs=()
  multiarch="$(host_arch)-linux-gnu"
  gcc_pkg="$(apt-cache depends gcc 2>/dev/null | awk '/Depends: gcc-[0-9]+/{if (!found) { print $2; found=1 }}' || true)"
  gcc_pkg="${gcc_pkg:-gcc-13}"; local gcc_ver="${gcc_pkg#gcc-}"
  mapfile -t pkgs < <(collect_missing_apt_deps "$gcc_pkg")
  if [ ! -f /usr/include/stdio.h ] || [ ! -f "/usr/lib/${multiarch}/crt1.o" ]; then
    pkgs+=(libc6-dev libc-dev-bin linux-libc-dev rpcsvc-proto); extracted_libc_dev=1; fi
  pkgs+=("$gcc_pkg" "cpp-${gcc_ver}" "libgcc-${gcc_ver}-dev")
  mapfile -t uniq_pkgs < <(printf '%s\n' "${pkgs[@]}" | sort -u)
  apt_extract_pkgs "$root" "${uniq_pkgs[@]}"
  if [ "$extracted_libc_dev" -eq 1 ]; then relocate_rootless_libc_dev "$root" "$multiarch"; fi
  local gcc_real="" cand
  for cand in "${root}/usr/bin/${multiarch}-gcc-${gcc_ver}" "${root}/usr/bin/gcc-${gcc_ver}" "${root}/usr/bin/gcc"; do
    if [ -x "$cand" ]; then gcc_real="$cand"; break; fi
  done
  [ -n "$gcc_real" ] || die "[ERR] Rootless GCC binary not found under ${root}/usr/bin"
  local gcc_rel="${gcc_real#"${HOME_DIR}/"}"; mkdir -p -- "${LOCAL_BIN}"
  write_wrapper "${LOCAL_BIN}/gcc" <<EOF
#!/bin/sh
${WRAPPER_PROLOGUE}
GCC_ROOT="\$HOME/.local/opt/gcc"
BINUTILS_ROOT="\$HOME/.local/opt/binutils"
GCC_VER="${gcc_ver}"
export GCC_EXEC_PREFIX="\$GCC_ROOT/usr/lib/gcc/"
export COMPILER_PATH="\$GCC_ROOT/usr/libexec/gcc/${multiarch}/\$GCC_VER:\$GCC_ROOT/usr/lib/gcc/${multiarch}/\$GCC_VER:\$HOME/.local/bin"
_lp="\$(_clean "\${LIBRARY_PATH-}")"
export LIBRARY_PATH="\$GCC_ROOT/usr/lib/gcc/${multiarch}/\$GCC_VER:\$GCC_ROOT/usr/lib/${multiarch}:/usr/lib/${multiarch}\${_lp:+:\$_lp}"
_ll="\$(_clean "\${LD_LIBRARY_PATH-}")"
export LD_LIBRARY_PATH="\$GCC_ROOT/usr/lib/${multiarch}:\$BINUTILS_ROOT/usr/lib/${multiarch}\${_ll:+:\$_ll}"
_cp="\$(_clean "\${CPATH-}")"
export CPATH="\$GCC_ROOT/usr/lib/gcc/${multiarch}/\$GCC_VER/include:\$GCC_ROOT/usr/include:\$GCC_ROOT/usr/include/${multiarch}:/usr/include:/usr/include/${multiarch}\${_cp:+:\$_cp}"
exec "\$HOME/${gcc_rel}" "\$@"
EOF
  link_into_bin "${LOCAL_BIN}/gcc" "${LOCAL_BIN}/cc"; ensure_tmp  # then smoke-test rootless gcc end to end
  printf '#include <stdio.h>\nint main(void) { return printf("") != 0; }\n' > "${TMP}/gcc_smoke.c"
  "${LOCAL_BIN}/gcc" -O2 "${TMP}/gcc_smoke.c" -o "${TMP}/gcc_smoke"; "${TMP}/gcc_smoke"
  local gcc_vout; gcc_vout="$("${LOCAL_BIN}/gcc" --version)"
  echo "[OK] Rootless GCC verified: $(first_line "$gcc_vout")"
}
install_node_rootless() {
  require_cmd tar "extracting the Node.js tarball"; require_cmd xz "extracting the Node.js tarball (.tar.xz)"
  local node_arch="x64" digest="${NODE_SHA256_X64}"
  if [ "$(host_arch)" = "aarch64" ]; then node_arch="arm64"; digest="${NODE_SHA256_ARM64}"; fi
  local fname="node-${NODE_VERSION}-linux-${node_arch}.tar.xz"
  fetch_pinned "[SETUP] Installing Node.js ${NODE_VERSION} rootlessly into ${LOCAL_SHARE}/nodejs..." \
    "Node.js ${NODE_VERSION}" "https://nodejs.org/dist/${NODE_VERSION}/${fname}" "$digest" "$fname" \
    "Node.js ${NODE_VERSION} tarball"
  # Extract to staging first, so a failed extraction never destroys an existing installation.
  mkdir -p -- "${TMP}/node_stage" "${LOCAL_SHARE}" "${LOCAL_BIN}"
  tar --no-same-owner -xJf "${TMP}/${fname}" -C "${TMP}/node_stage" --strip-components=1
  need_x "${TMP}/node_stage/bin/node" "[ERR] Node.js tarball did not contain bin/node"
  backup_path "${LOCAL_SHARE}/nodejs"; mv -- "${TMP}/node_stage" "${LOCAL_SHARE}/nodejs"
  link_into_bin "${LOCAL_SHARE}/nodejs/bin/node" "${LOCAL_BIN}/node"
  link_into_bin "${LOCAL_SHARE}/nodejs/bin/npm"  "${LOCAL_BIN}/npm"
  link_into_bin "${LOCAL_SHARE}/nodejs/bin/npx"  "${LOCAL_BIN}/npx"
  echo "[OK] Node.js installed: $("${LOCAL_BIN}/node" --version)"
}
install_lean_rootless() {
  mkdir -p -- "${LOCAL_BIN}"; local lv
  if [ -x "${LEAN4_BIN}/lean" ]; then
    link_into_bin "${LEAN4_BIN}/lean" "${LOCAL_BIN}/lean"; lv="$("${LOCAL_BIN}/lean" --version)"
    echo "[OK] Linked existing Lean 4: $(first_line "$lv")"; return 0; fi
  if [ -x "${ELAN_BIN}/lean" ]; then
    link_into_bin "${ELAN_BIN}/lean" "${LOCAL_BIN}/lean"; lv="$("${LOCAL_BIN}/lean" --version)"
    echo "[OK] Linked existing elan Lean 4: $(first_line "$lv")"; return 0; fi
  require_cmd tar "extracting the elan release tarball"
  local earch digest; earch="$(host_arch)"
  if [ "$earch" = "x86_64" ]; then digest="${ELAN_SHA256_X86_64}"; else digest="${ELAN_SHA256_AARCH64}"; fi
  local fname="elan-${earch}-unknown-linux-gnu.tar.gz"
  fetch_pinned "[SETUP] Installing Lean 4 (${LEAN_TOOLCHAIN}) via elan ${ELAN_VERSION} into ${ELAN_BIN%/bin}..." \
    "elan ${ELAN_VERSION}" "https://github.com/leanprover/elan/releases/download/${ELAN_VERSION}/${fname}" \
    "$digest" "$fname" "elan ${ELAN_VERSION} release tarball"
  mkdir -p -- "${TMP}/elan_stage"; tar --no-same-owner -xzf "${TMP}/${fname}" -C "${TMP}/elan_stage"
  need_x "${TMP}/elan_stage/elan-init" "[ERR] elan tarball did not contain elan-init"
  echo "[EXEC] ${TMP}/elan_stage/elan-init -y --default-toolchain ${LEAN_TOOLCHAIN} --no-modify-path" >&2
  "${TMP}/elan_stage/elan-init" -y --default-toolchain "${LEAN_TOOLCHAIN}" --no-modify-path
  need_x "${ELAN_BIN}/lean" "[ERR] elan-init completed but ${ELAN_BIN}/lean was not found"
  link_into_bin "${ELAN_BIN}/lean" "${LOCAL_BIN}/lean"; lv="$("${LOCAL_BIN}/lean" --version)"
  echo "[OK] Lean 4 verified: $(first_line "$lv")"
}
install_rustc_rootless() {
  mkdir -p -- "${LOCAL_BIN}"
  if [ ! -x "${CARGO_BIN}/rustc" ]; then
    local rarch digest; rarch="$(host_arch)"
    if [ "$rarch" = "x86_64" ]; then digest="${RUSTUP_SHA256_X86_64}"; else digest="${RUSTUP_SHA256_AARCH64}"; fi
    fetch_pinned "[SETUP] Installing Rust (rustc/cargo) via rustup-init ${RUSTUP_VERSION} into ${CARGO_BIN}..." \
      "rustup-init ${RUSTUP_VERSION}" \
      "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/${rarch}-unknown-linux-gnu/rustup-init" \
      "$digest" "rustup-init" "rustup-init ${RUSTUP_VERSION}"
    chmod 755 -- "${TMP}/rustup-init"
    echo "[EXEC] ${TMP}/rustup-init -y --profile minimal --no-modify-path" >&2
    "${TMP}/rustup-init" -y --profile minimal --no-modify-path
  fi
  need_x "${CARGO_BIN}/rustc" "[ERR] rustup-init completed but ${CARGO_BIN}/rustc was not found"
  link_into_bin "${CARGO_BIN}/rustc" "${LOCAL_BIN}/rustc"
  if [ -x "${CARGO_BIN}/cargo" ]; then link_into_bin "${CARGO_BIN}/cargo" "${LOCAL_BIN}/cargo"; fi
  echo "[OK] Rust verified: $("${LOCAL_BIN}/rustc" --version)"
}

if [ "$CHECK_ONLY" -eq 1 ]; then
  rc=0; check_deps_table || rc=$?
  if [ "$rc" -ne 0 ]; then
    if [ "$STRICT" -eq 1 ]; then
      echo "[MISSING] ${rc} tool(s) of the selected profile are missing. Run './tools/scripts/setup-deps.sh' (or 'make setup-deps') to install them." >&2
    else echo "[MISSING] ${rc} REQUIRED tool(s) missing (sh + coreutils/findutils, see the REQUIRED rows above)." >&2; fi
    exit 1
  fi
  if [ "$STRICT" -eq 1 ]; then echo "[OK] All selected Alien dependencies are installed (--strict)."
  else echo "[OK] All REQUIRED dependencies are present; missing OPTIONAL tools (if any) only skip the checks that need them. Use --check --strict for 'everything installed'."; fi
  exit 0
fi
mkdir -p -- "${LOCAL_BIN}"; ensure_tmp  # created here, not in component subshells, so cleanup() removes it
# run_component NAME CMD...: run one step in a subshell with errexit active, so a refusal or failure
# ends only that component.
# The rest still run, and the summary lists every failure before the script exits non-zero.
FAILED=()
run_component() {
  local name="$1" rc=0; shift
  set +e; ( set -e; "$@" ); rc=$?; set -e
  if [ "$rc" -eq 0 ]; then return 0
  elif [ "$rc" -eq 3 ]; then
    FAILED+=("${name}: REFUSED (unpinned SHA-256 digest; pin it in tools/scripts/setup-deps.sh or pass --allow-unpinned)")
  else FAILED+=("${name}: FAILED (exit ${rc}; see the messages above)"); fi
  echo "[SKIP] ${name}: not installed; continuing with the remaining components" >&2
}
# Point ~/.local/bin/cc at gcc when the host has gcc but no cc.
link_cc_if_gcc() {
  if ! have_cmd cc && have_cmd gcc; then mkdir -p -- "$LOCAL_BIN"; link_into_bin "$(command -v gcc)" "$LOCAL_BIN/cc"; fi
}
install_system_packages() {
  local apt_pkgs=()
  have_cmd python3 || apt_pkgs+=(python3)
  have_cmd git     || apt_pkgs+=(git)
  have_cmd curl    || apt_pkgs+=(curl ca-certificates)
  have_cmd make    || apt_pkgs+=(make)
  if ! have_cmd as || ! have_cmd ld || ! have_cmd objdump; then apt_pkgs+=(binutils); fi
  if { ! have_cmd cc && ! have_cmd gcc; } || { [ "$MODE" = "all" ] && ! have_cmd gcc; }; then apt_pkgs+=(gcc libc6-dev); fi
  link_cc_if_gcc; have_cmd node || apt_pkgs+=(nodejs)
  if [ "$MODE" = "all" ]; then
    have_cmd go || apt_pkgs+=(golang-go)
    if ! have_cmd erl || ! have_cmd erlc; then apt_pkgs+=(erlang-base); fi
  fi
  if [ "${#apt_pkgs[@]}" -gt 0 ]; then
    echo "[SETUP] Installing system packages via apt-get: ${apt_pkgs[*]}"; run_apt_install "${apt_pkgs[@]}"; fi
  link_cc_if_gcc
}
install_gcc_or_link_cc() { if ! have_cmd gcc; then install_gcc_rootless; else link_cc_if_gcc; fi; }
install_lean_or_link() {
  if [ ! -x "${LOCAL_BIN}/lean" ] && ! have_cmd lean; then install_lean_rootless
  else link_if_x "${LEAN4_BIN}/lean" "${LOCAL_BIN}/lean"; link_if_x "${ELAN_BIN}/lean" "${LOCAL_BIN}/lean"; fi
}
install_rust_or_link() {
  if ! have_cmd rustc; then install_rustc_rootless
  else link_if_x "${CARGO_BIN}/rustc" "${LOCAL_BIN}/rustc"; link_if_x "${CARGO_BIN}/cargo" "${LOCAL_BIN}/cargo"; fi
}

# 1. System-wide apt when root or passwordless sudo is available; otherwise rootless user-local installs.
if have_sudo_apt; then
  run_component "system packages (apt)" install_system_packages
else
  if ! have_cmd make; then run_component "make" install_make_rootless; fi
  if ! have_cmd as || ! have_cmd ld || ! have_cmd objdump; then run_component "binutils (as/ld/objdump)" install_binutils_rootless; fi
  if ! have_cmd node; then run_component "node" install_node_rootless; fi
  if ! have_cmd cc || { [ "$MODE" = "all" ] && ! have_cmd gcc; }; then run_component "gcc/cc" install_gcc_or_link_cc; fi
fi
run_component "lean" install_lean_or_link  # 2. Lean 4, always user-local or symlinked into ~/.local/bin
if [ "$MODE" = "all" ]; then run_component "rust (rustc/cargo)" install_rust_or_link; fi  # 3. Rust, --all only
echo ""
STRICT=1; tbl_rc=0; check_deps_table || tbl_rc=$?  # success only if everything of the profile is present
if [ "${#FAILED[@]}" -gt 0 ]; then
  echo "[SUMMARY] ${#FAILED[@]} component(s) were not installed:" >&2
  for f in "${FAILED[@]}"; do echo "  - ${f}" >&2; done
fi
if [ "${#FAILED[@]}" -eq 0 ] && [ "$tbl_rc" -eq 0 ]; then
  echo "[PASS] All Alien dependencies are installed and ready."
else
  echo "[FAIL] Some dependencies are still missing." >&2; exit 1
fi
