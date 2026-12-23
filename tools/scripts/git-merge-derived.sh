#!/bin/sh
# tools/scripts/git-merge-derived.sh -- git merge driver for generated/derived Alien files.
#
# Bound ONLY to the generated paths listed in .gitattributes (merge=alien-derived):
# src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl*.aln and docs/rendered/*/**. Regenerated from
# inputs, so a textual 3-way merge yields conflict markers resolved by regenerating.
#
# Two file shapes are handled differently so real edits are never dropped:
#   - fully generated file: install one whole side (theirs by default), no mix, no markers.
#   - file with ";; BEGIN GENERATED ... / ;; END GENERATED ..." (template shards keep hand-written
#     Stage-0 code outside): merge outside text with git merge-file, take generated region from one side.
# A one line stderr notice names the regen target. Run it before building: git writes the merged bytes into the
# worktree itself, so make may well consider the installed file up to date even though it came from one side.
#
# Install with `make setup-git-merge`. Usage: git-merge-derived.sh %O %A %B %P
#   %O ancestor, %A ours and the result file git reads back, %B theirs, %P pathname in the result tree.
# Side selection: `git config merge.alien-derived.side ours` keeps ours instead of theirs ("-X ours" is not
# passed to custom drivers by git).
set -eu

base=${1-}
ours=${2-}
theirs=${3-}
path=${4-${2-unknown}}

tmp=""
out_tmp=""
cleanup() {
	[ -z "$tmp" ] || rm -f -- "$tmp" "$tmp".*
	[ -z "$out_tmp" ] || rm -f -- "$out_tmp"
	tmp=""
	out_tmp=""
}
trap 'cleanup' EXIT
trap 'cleanup; trap - EXIT; exit 1' HUP INT TERM

if [ -z "$ours" ] || [ -L "$ours" ]; then
	echo "[alien-derived] refusing unusable or symlinked result path for $path" >&2
	exit 1
fi

# Name the regen target for the derived path and whether the whole file is generated (template shards
# and reader src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln keep hand-written text).
case "$path" in
src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl*.aln|src/xa_air_rt_x64_tmpl*.aln) regen="make templates"; full=0 ;;
docs/rendered/README.md) regen="make all"; full=0 ;;
docs/rendered/*/*) regen="make render-src"; full=1 ;;
*) regen="make all"; full=0 ;;
esac

side=$(git config --get merge.alien-derived.side 2>/dev/null || true)
case "$side" in
ours) keep=$ours; keep_label="ours (%A)" ;;
*) keep=$theirs; keep_label="theirs (%B)" ;;
esac
if [ ! -f "$keep" ] || [ -L "$keep" ]; then
	keep=$ours
	keep_label="ours (%A)"
fi

begin=';; BEGIN GENERATED'
end=';; END GENERATED'

# Region-aware path: every side must carry exactly one BEGIN and one END marker line, BEGIN before END.
region_ok() {
	[ -f "$1" ] && [ ! -L "$1" ] || return 1
	awk -v b="$begin" -v e="$end" '
		index($0, b) == 1 { nb++; lb = NR }
		index($0, e) == 1 { ne++; le = NR }
		END { exit !(nb == 1 && ne == 1 && lb < le) }
	' "$1"
}

# Print one slice of FILE: "head" (before BEGIN), "gen" (BEGIN..END) or "tail" (after END).
slice() {
	awk -v b="$begin" -v e="$end" -v want="$2" '
		index($0, b) == 1 { inside = 1 }
		{
			part = inside ? "gen" : (seen ? "tail" : "head")
			if (part == want) print
		}
		index($0, e) == 1 && inside { inside = 0; seen = 1 }
	' "$1"
}

install_result() {
	# Install FILE as the merge result (git copies %A into the worktree after this script exits).
	out_tmp=$(mktemp "$(dirname -- "$ours")/.alien-derived-out.XXXXXX") || { out_tmp=""; return 1; }
	if cp -- "$1" "$out_tmp" && chmod 644 -- "$out_tmp" && mv -f -- "$out_tmp" "$ours"; then
		out_tmp=""
		return 0
	fi
	rm -f -- "$out_tmp"
	out_tmp=""
	return 1
}

# Run a plain 3-way merge into %A (conflict markers and a non-zero status), cleaning up first: never exec, or the
# EXIT trap would not run.
plain_merge() {
	cleanup
	rc=0
	git merge-file -L ours -L base -L theirs "$ours" "$base" "$theirs" || rc=$?
	exit "$rc"
}

if region_ok "$base" && region_ok "$ours" && region_ok "$theirs"; then
	tmpdir=$(dirname -- "$ours")
	tmp=$(mktemp "$tmpdir/.alien-derived.XXXXXX") || tmp=""
	if [ -n "$tmp" ]; then
		ho="$tmp.ho"; hb="$tmp.hb"; ht="$tmp.ht"
		for part in head tail; do
			slice "$ours" "$part" > "$ho.$part"
			slice "$base" "$part" > "$hb.$part"
			slice "$theirs" "$part" > "$ht.$part"
		done
		rc1=0
		git merge-file -L ours -L base -L theirs "$ho.head" "$hb.head" "$ht.head" >/dev/null 2>&1 || rc1=$?
		rc2=0
		git merge-file -L ours -L base -L theirs "$ho.tail" "$hb.tail" "$ht.tail" >/dev/null 2>&1 || rc2=$?
		if [ "$rc1" -lt 128 ] && [ "$rc2" -lt 128 ]; then
			cat -- "$ho.head" > "$tmp"
			slice "$keep" gen >> "$tmp"
			cat -- "$ho.tail" >> "$tmp"
			if install_result "$tmp"; then
				rm -f -- "$ho".* "$hb".* "$ht".*
				if [ "$rc1" = 0 ] && [ "$rc2" = 0 ]; then
					echo "[alien-derived] $path: hand-written text merged, generated region taken from $keep_label; run '$regen' to regenerate it" >&2
					exit 0
				fi
				echo "[alien-derived] $path: conflicting hand-written edits outside the generated region; resolve them by hand, then run '$regen'" >&2
				exit 1
			fi
			rm -f -- "$ho".* "$hb".* "$ht".*
			echo "[alien-derived] $path: failed to install the merged result; falling back to a plain 3-way merge" >&2
			plain_merge
		fi
		rm -f -- "$ho".* "$hb".* "$ht".*
		echo "[alien-derived] $path: region merge failed (rc=$rc1/$rc2); falling back to a plain 3-way merge" >&2
		plain_merge
	fi
fi

# Fully generated file: install one whole side. Anything else keeps hand-written text, so it gets a real merge.
if [ "$full" != 1 ]; then
	echo "[alien-derived] $path: no generated region found, merging it as ordinary text; run '$regen' if it is stale" >&2
	plain_merge
fi
if [ "$keep" != "$ours" ]; then
	if ! install_result "$keep"; then
		echo "[alien-derived] $path: failed to install the merged result; falling back to a plain 3-way merge" >&2
		plain_merge
	fi
fi

echo "[alien-derived] $path: generated file auto-resolved to $keep_label without conflict markers; run '$regen' to regenerate it" >&2
exit 0
