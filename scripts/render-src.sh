#!/bin/sh
# Incremental pure-POSIX source renderer for Alien (.aln -> py/js/ts/rust/go/erlang).
# Renders all modular Alien sources (src/xa_*.aln except src/xa_compiler_all.aln,
# tools/xa_*.aln, lib/*.aln, examples/*.aln) into <out-dir>/<lang>/<rel>.<ext>.
# Zero Python, zero bashisms.

set -eu

LANGS_DEFAULT="py js ts rust go erlang"
OUT_DIR="${OUT_DIR:-src_rendered}"
STAMP_DIR="${STAMP_DIR:-.build_cache/render-stamps}"
RENDER_BIN="${RENDER_BIN:-build/alien-render}"
JOBS="${RENDER_JOBS:-4}"
LANGS_RAW="$LANGS_DEFAULT"
FORCE=0
PRUNE=1
QUIET=0

usage() {
    cat <<'EOF'
Usage: sh scripts/render-src.sh [options]

Incrementally render modular Alien source files (.aln) into human-readable
languages using build/alien-render.

Options:
  -j, --jobs <N>         Parallel render workers (default: 4, or $RENDER_JOBS)
  --langs "<list>"       Space/comma-separated target list from:
                         py js ts rust go erlang (default: all 6)
  --out-dir <dir>        Output root directory (default: src_rendered)
  --stamp-dir <dir>      Incremental stamp cache directory
                         (default: .build_cache/render-stamps)
  --render-bin <path>    Path to alien-render binary (default: build/alien-render)
  -f, --force            Re-render all sources ignoring incremental stamps
  --prune                Remove stale rendered files for deleted .aln sources (default)
  --no-prune             Do not remove stale rendered files
  -q, --quiet            Suppress summary output (errors still go to stderr)
  -h, --help             Show this help message
EOF
}

die() {
    printf '[RENDER-SRC] ERROR: %s\n' "$1" >&2
    exit 1
}

need_arg() {
    if [ "$#" -lt 2 ] || [ -z "$2" ]; then
        die "missing value for $1"
    fi
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -j|--jobs)
            need_arg "$@"
            JOBS="$2"
            shift 2
            ;;
        --jobs=*)
            JOBS="${1#--jobs=}"
            [ -n "$JOBS" ] || die "missing value for --jobs"
            shift
            ;;
        --langs)
            need_arg "$@"
            LANGS_RAW="$2"
            shift 2
            ;;
        --langs=*)
            LANGS_RAW="${1#--langs=}"
            [ -n "$LANGS_RAW" ] || die "missing value for --langs"
            shift
            ;;
        --out-dir)
            need_arg "$@"
            OUT_DIR="$2"
            shift 2
            ;;
        --out-dir=*)
            OUT_DIR="${1#--out-dir=}"
            [ -n "$OUT_DIR" ] || die "missing value for --out-dir"
            shift
            ;;
        --stamp-dir)
            need_arg "$@"
            STAMP_DIR="$2"
            shift 2
            ;;
        --stamp-dir=*)
            STAMP_DIR="${1#--stamp-dir=}"
            [ -n "$STAMP_DIR" ] || die "missing value for --stamp-dir"
            shift
            ;;
        --render-bin)
            need_arg "$@"
            RENDER_BIN="$2"
            shift 2
            ;;
        --render-bin=*)
            RENDER_BIN="${1#--render-bin=}"
            [ -n "$RENDER_BIN" ] || die "missing value for --render-bin"
            shift
            ;;
        -f|--force)
            FORCE=1
            shift
            ;;
        --prune)
            PRUNE=1
            shift
            ;;
        --no-prune)
            PRUNE=0
            shift
            ;;
        -q|--quiet)
            QUIET=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "unknown option: $1 (use --help for usage)"
            ;;
    esac
done

case "$JOBS" in
    ''|*[!0-9]*)
        die "invalid -j/--jobs value: '$JOBS' (expected positive integer)"
        ;;
esac
if [ "$JOBS" -lt 1 ]; then
    die "invalid -j/--jobs value: '$JOBS' (must be >= 1)"
fi

if [ -z "$OUT_DIR" ] || [ "$OUT_DIR" = "/" ]; then
    die "refusing unsafe --out-dir: '$OUT_DIR'"
fi
if [ -z "$STAMP_DIR" ] || [ "$STAMP_DIR" = "/" ]; then
    die "refusing unsafe --stamp-dir: '$STAMP_DIR'"
fi
if [ -L "$OUT_DIR" ]; then
    die "refusing symlinked --out-dir: $OUT_DIR"
fi
if [ -L "$STAMP_DIR" ]; then
    die "refusing symlinked --stamp-dir: $STAMP_DIR"
fi
if [ ! -f "$RENDER_BIN" ] || [ ! -x "$RENDER_BIN" ]; then
    die "alien-render binary not found or not executable: $RENDER_BIN"
fi

# Normalize and validate language list (accepts space or comma separators).
LANGS_CANON=""
LANG_COUNT=0
_old_ifs="$IFS"
IFS=" ,	"
for _tok in $LANGS_RAW; do
    [ -n "$_tok" ] || continue
    case "$_tok" in
        py|python)         _norm="py" ;;
        js|javascript)     _norm="js" ;;
        ts|typescript)     _norm="ts" ;;
        rust|rs)           _norm="rust" ;;
        go|golang)         _norm="go" ;;
        erlang|erl)        _norm="erlang" ;;
        *)
            IFS="$_old_ifs"
            die "unsupported language in --langs: '$_tok' (expected py, js, ts, rust, go, erlang)"
            ;;
    esac
    case " $LANGS_CANON " in
        *" $_norm "*) ;;
        *)
            if [ -z "$LANGS_CANON" ]; then
                LANGS_CANON="$_norm"
            else
                LANGS_CANON="$LANGS_CANON $_norm"
            fi
            LANG_COUNT=$((LANG_COUNT + 1))
            ;;
    esac
done
IFS="$_old_ifs"

if [ "$LANG_COUNT" -eq 0 ]; then
    die "--langs must specify at least one language"
fi

set_lang_info() {
    case "$1" in
        py)     _LFLAG="py";   _LEXT="py"  ;;
        js)     _LFLAG="js";   _LEXT="js"  ;;
        ts)     _LFLAG="ts";   _LEXT="ts"  ;;
        rust)   _LFLAG="rust"; _LEXT="rs"  ;;
        go)     _LFLAG="go";   _LEXT="go"  ;;
        erlang) _LFLAG="erl";  _LEXT="erl" ;;
        *)      return 1 ;;
    esac
}

set_safe_key() {
    _sk="$1"
    _SKEY=""
    while :; do
        case "$_sk" in
            */*)
                _SKEY="${_SKEY}${_sk%%/*}__"
                _sk="${_sk#*/}"
                ;;
            *)
                _SKEY="${_SKEY}${_sk}"
                break
                ;;
        esac
    done
}

RUN_TMP=""
WORKER_PIDS=""
cleanup() {
    if [ -n "$WORKER_PIDS" ]; then
        for _wp in $WORKER_PIDS; do
            kill "$_wp" 2>/dev/null || true
        done
        for _wp in $WORKER_PIDS; do
            wait "$_wp" 2>/dev/null || true
        done
        WORKER_PIDS=""
    fi
    if [ -n "$RUN_TMP" ] && [ -d "$RUN_TMP" ]; then
        rm -rf -- "$RUN_TMP"
        RUN_TMP=""
    fi
}
trap cleanup EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM
trap 'cleanup; exit 129' HUP

RUN_TMP=$(mktemp -d)
chmod 700 -- "$RUN_TMP"

# Ensure stamp directory exists with private mode (700) and is safe.
( umask 077; mkdir -p -- "$STAMP_DIR" )
[ -d "$STAMP_DIR" ] && [ ! -L "$STAMP_DIR" ] || die "invalid stamp directory: $STAMP_DIR"

# Ensure output root exists and is safe.
mkdir -p -- "$OUT_DIR"
[ -d "$OUT_DIR" ] && [ ! -L "$OUT_DIR" ] || die "invalid output directory: $OUT_DIR"

# Discover modular .aln source files deterministically.
: > "$RUN_TMP/sources.raw"
for _f in src/xa_*.aln tools/xa_*.aln lib/*.aln examples/*.aln; do
    [ -f "$_f" ] && [ ! -L "$_f" ] || continue
    if [ "$_f" = "src/xa_compiler_all.aln" ]; then
        continue
    fi
    printf '%s\n' "$_f" >> "$RUN_TMP/sources.raw"
done
LC_ALL=C sort -u -- "$RUN_TMP/sources.raw" > "$RUN_TMP/sources.list"

# Build active source & stamp-key lookup sets (newline-delimited for zero-fork pruning).
_NL="
"
SOURCES_SET="$_NL"
KEYS_SET="$_NL"
TOTAL=0
set --
while IFS= read -r _src; do
    [ -n "$_src" ] || continue
    TOTAL=$((TOTAL + 1))
    set -- "$@" "$_src"
    set_safe_key "$_src"
    SOURCES_SET="${SOURCES_SET}${_src}${_NL}"
    KEYS_SET="${KEYS_SET}${_SKEY}${_NL}"
done < "$RUN_TMP/sources.list"

# Compute SHA-256 of alien-render and all discovered sources in two single invocations.
RENDER_SHA=$(sha256sum -- "$RENDER_BIN" | cut -d' ' -f1)
if [ "$#" -gt 0 ]; then
    sha256sum -- "$@" > "$RUN_TMP/sources.sha256"
else
    : > "$RUN_TMP/sources.sha256"
fi

# Pre-create all output subdirectories and verify none are symlinks.
for _lang in $LANGS_CANON; do
    _ldir="$OUT_DIR/$_lang"
    [ ! -L "$_ldir" ] || die "refusing symlinked language directory: $_ldir"
    mkdir -p -- "$_ldir"
    for _sub in src tools lib examples; do
        _sdir="$_ldir/$_sub"
        [ ! -L "$_sdir" ] || die "refusing symlinked output subdir: $_sdir"
        mkdir -p -- "$_sdir"
    done
done

# Partition sources into skipped (up-to-date) vs jobs needing render.
SKIPPED=0
NEED_COUNT=0
: > "$RUN_TMP/jobs.sized"

while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    _sha="${_line%% *}"
    _src="${_line#*  }"
    set_safe_key "$_src"
    _stamp="$STAMP_DIR/${_SKEY}.sha256"
    _expected="render-src-v1 ${RENDER_SHA} ${_sha} ${LANGS_CANON}"
    _rel="${_src%.aln}"

    _up_to_date=0
    if [ "$FORCE" -eq 0 ] && [ -f "$_stamp" ] && [ ! -L "$_stamp" ]; then
        _cur_stamp=""
        IFS= read -r _cur_stamp < "$_stamp" 2>/dev/null || _cur_stamp=""
        if [ "$_cur_stamp" = "$_expected" ]; then
            _all_present=1
            for _lang in $LANGS_CANON; do
                set_lang_info "$_lang"
                _out="$OUT_DIR/$_lang/${_rel}.${_LEXT}"
                if [ ! -f "$_out" ] || [ -L "$_out" ]; then
                    _all_present=0
                    break
                fi
            done
            if [ "$_all_present" -eq 1 ]; then
                _up_to_date=1
            fi
        fi
    fi

    if [ "$_up_to_date" -eq 1 ]; then
        SKIPPED=$((SKIPPED + 1))
    else
        _sz=$(wc -c < "$_src" | tr -d ' ')
        printf '%s\t%s\t%s\t%s\n' "$_sz" "$_src" "$_stamp" "$_expected" >> "$RUN_TMP/jobs.sized"
    fi
done < "$RUN_TMP/sources.sha256"

# Sort jobs largest-first (LPT) for optimal parallel load balance.
LC_ALL=C sort -rn -k1,1 -- "$RUN_TMP/jobs.sized" > "$RUN_TMP/jobs.ordered"
while IFS='	' read -r _sz _src _stamp _expected; do
    [ -n "$_src" ] || continue
    NEED_COUNT=$((NEED_COUNT + 1))
    printf '%s\n' "$_src" > "$RUN_TMP/job.${NEED_COUNT}.src"
    printf '%s\n' "$_stamp" > "$RUN_TMP/job.${NEED_COUNT}.stamp"
    printf '%s\n' "$_expected" > "$RUN_TMP/job.${NEED_COUNT}.expected"
done < "$RUN_TMP/jobs.ordered"

render_one_job() {
    _jid="$1"
    IFS= read -r _jsrc < "$RUN_TMP/job.${_jid}.src"
    IFS= read -r _jstamp < "$RUN_TMP/job.${_jid}.stamp"
    IFS= read -r _jexp < "$RUN_TMP/job.${_jid}.expected"
    _jrel="${_jsrc%.aln}"
    _jsub="${_jsrc%%/*}"
    _jfail=0
    _cur_tmp=""

    # Clean up any in-flight temp file if interrupted.
    trap '[ -z "$_cur_tmp" ] || rm -f -- "$_cur_tmp"' EXIT
    trap '[ -z "$_cur_tmp" ] || rm -f -- "$_cur_tmp"; exit 130' INT
    trap '[ -z "$_cur_tmp" ] || rm -f -- "$_cur_tmp"; exit 143' TERM
    trap '[ -z "$_cur_tmp" ] || rm -f -- "$_cur_tmp"; exit 129' HUP

    for _jlang in $LANGS_CANON; do
        set_lang_info "$_jlang"
        _jlflag="$_LFLAG"
        _jext="$_LEXT"
        _jout="$OUT_DIR/$_jlang/${_jrel}.${_jext}"
        _jdir="$OUT_DIR/$_jlang/$_jsub"

        if [ -L "$_jout" ]; then
            printf 'refusing symlinked output file: %s\n' "$_jout" > "$RUN_TMP/err.${_jid}"
            _jfail=1
            break
        fi

        _jtmp=$(mktemp -- "$_jdir/.tmp.render.XXXXXX") || {
            printf 'mktemp failed in %s\n' "$_jdir" > "$RUN_TMP/err.${_jid}"
            _jfail=1
            break
        }
        _cur_tmp="$_jtmp"

        if "$RENDER_BIN" --lang "$_jlflag" --file "$_jsrc" --out "$_jtmp" >/dev/null 2>"$RUN_TMP/err.${_jid}.${_jlang}"; then
            if chmod 644 -- "$_jtmp" && mv -f -- "$_jtmp" "$_jout"; then
                _cur_tmp=""
            else
                rm -f -- "$_jtmp"
                _cur_tmp=""
                printf 'failed to install %s\n' "$_jout" > "$RUN_TMP/err.${_jid}"
                _jfail=1
                break
            fi
        else
            _rc=$?
            rm -f -- "$_jtmp"
            _cur_tmp=""
            {
                printf 'render failed (rc=%s) for %s [--lang %s]:\n' "$_rc" "$_jsrc" "$_jlflag"
                cat -- "$RUN_TMP/err.${_jid}.${_jlang}" 2>/dev/null || true
            } > "$RUN_TMP/err.${_jid}"
            _jfail=1
            break
        fi
    done

    if [ "$_jfail" -eq 0 ]; then
        _stmp=$(mktemp -- "$STAMP_DIR/.tmp.stamp.XXXXXX") || {
            printf 'mktemp failed in %s\n' "$STAMP_DIR" > "$RUN_TMP/err.${_jid}"
            printf '1\n' > "$RUN_TMP/rc.${_jid}"
            trap - EXIT INT TERM HUP
            return 1
        }
        _cur_tmp="$_stmp"
        if printf '%s\n' "$_jexp" > "$_stmp" && chmod 600 -- "$_stmp" && mv -f -- "$_stmp" "$_jstamp"; then
            _cur_tmp=""
            printf '0\n' > "$RUN_TMP/rc.${_jid}"
            trap - EXIT INT TERM HUP
            return 0
        else
            rm -f -- "$_stmp"
            _cur_tmp=""
            printf 'failed to write stamp %s\n' "$_jstamp" > "$RUN_TMP/err.${_jid}"
            printf '1\n' > "$RUN_TMP/rc.${_jid}"
            trap - EXIT INT TERM HUP
            return 1
        fi
    else
        printf '1\n' > "$RUN_TMP/rc.${_jid}"
        trap - EXIT INT TERM HUP
        return 1
    fi
}

worker_loop() {
    _wfail=0
    _i=1
    while [ "$_i" -le "$NEED_COUNT" ]; do
        if mkdir "$RUN_TMP/claim.${_i}" 2>/dev/null; then
            if ! render_one_job "$_i"; then
                _wfail=1
            fi
        fi
        _i=$((_i + 1))
    done
    return "$_wfail"
}

UPDATED=0
FAILED=0

if [ "$NEED_COUNT" -gt 0 ]; then
    _nworkers="$JOBS"
    if [ "$_nworkers" -gt "$NEED_COUNT" ]; then
        _nworkers="$NEED_COUNT"
    fi

    if [ "$_nworkers" -eq 1 ]; then
        ( worker_loop ) || FAILED=1
    else
        _w=1
        while [ "$_w" -le "$_nworkers" ]; do
            ( worker_loop ) &
            WORKER_PIDS="$WORKER_PIDS $!"
            _w=$((_w + 1))
        done

        for _wp in $WORKER_PIDS; do
            if ! wait "$_wp"; then
                FAILED=1
            fi
        done
        WORKER_PIDS=""
    fi

    # Verify every single job succeeded.
    _i=1
    while [ "$_i" -le "$NEED_COUNT" ]; do
        _rc=""
        if [ -f "$RUN_TMP/rc.${_i}" ]; then
            IFS= read -r _rc < "$RUN_TMP/rc.${_i}" 2>/dev/null || _rc=""
        fi
        if [ "$_rc" = "0" ]; then
            UPDATED=$((UPDATED + 1))
        else
            FAILED=1
            if [ -f "$RUN_TMP/err.${_i}" ]; then
                cat -- "$RUN_TMP/err.${_i}" >&2
            else
                IFS= read -r _fsrc < "$RUN_TMP/job.${_i}.src" 2>/dev/null || _fsrc="job #$_i"
                printf '[RENDER-SRC] ERROR: job failed without error log: %s\n' "$_fsrc" >&2
            fi
        fi
        _i=$((_i + 1))
    done
fi

if [ "$FAILED" -ne 0 ]; then
    printf '[RENDER-SRC] FAILED: updated=%d failed=%d skipped=%d total=%d (%d langs)\n' \
        "$UPDATED" "$((NEED_COUNT - UPDATED))" "$SKIPPED" "$TOTAL" "$LANG_COUNT" >&2
    exit 1
fi

# Prune stale rendered files inside known subdirs only (never touching OUT_DIR/README.md).
if [ "$PRUNE" -eq 1 ]; then
    for _lang in $LANGS_CANON; do
        set_lang_info "$_lang"
        _ext="$_LEXT"
        for _sub in src tools lib examples; do
            _sdir="$OUT_DIR/$_lang/$_sub"
            [ -d "$_sdir" ] && [ ! -L "$_sdir" ] || continue
            for _rf in "$_sdir"/*."$_ext"; do
                [ -f "$_rf" ] && [ ! -L "$_rf" ] || continue
                _base="${_rf##*/}"
                _stem="${_base%."$_ext"}"
                _orig="${_sub}/${_stem}.aln"
                case "$SOURCES_SET" in
                    *"${_NL}${_orig}${_NL}"*) ;;
                    *) rm -f -- "$_rf" ;;
                esac
            done
        done
    done
    for _sf in "$STAMP_DIR"/*.sha256; do
        [ -f "$_sf" ] && [ ! -L "$_sf" ] || continue
        _sbase="${_sf##*/}"
        _skey="${_sbase%.sha256}"
        case "$KEYS_SET" in
            *"${_NL}${_skey}${_NL}"*) ;;
            *) rm -f -- "$_sf" ;;
        esac
    done
fi

if [ "$QUIET" -eq 0 ]; then
    if [ "$LANG_COUNT" -eq 1 ]; then
        _lword="lang"
    else
        _lword="langs"
    fi
    printf '[RENDER-SRC] updated=%d skipped=%d total=%d (%d %s)\n' \
        "$UPDATED" "$SKIPPED" "$TOTAL" "$LANG_COUNT" "$_lword"
fi
