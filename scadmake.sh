#!/usr/bin/env bash
# Export every target of an OpenSCAD file to STL.
#
# Usage: scadmake.sh [-o DIR] FILE.scad [TARGET...]
#
# The file lists its targets on one line:
#     TARGETS = "left right lid";
# Each is exported to <file>_<target>.stl with -Dtarget="<target>" and
# -DEXPORTING=1. Naming TARGETs on the command line builds only those.
#
# How a target is drawn:
#   1. If the file tests for it (target == "left"), the file is rendered as
#      is. Use this for a part that needs turning for the print, or anything
#      else beyond a bare call.
#   2. Otherwise the module of the same name is called, as if the file ended
#      with `left();`. Top-level geometry in the file is NOT drawn in this
#      case (the file is pulled in with `use`); its variables still apply.
#   Neither: the target fails.
#
# Output goes to -o DIR if given, else to the nearest exports/ directory at
# or above the file, else to ~/OpenSCAD/exports.
#
# Each export is checked: it fails if nothing was drawn or the mesh is not
# manifold. Every target is attempted; the exit status is 1 if any failed.
#
# Sublime Text: paste the line between the SUBLIME_INSTALL markers into a
# terminal to (re)write the build command. It is held in a here-document
# that is never run, so it has no leading "#" to trip over when copied.
: <<'SUBLIME_INSTALL'
printf '{\n\t"shell_cmd": "%s \\"$file\\"",\n\t"selector": "source.OpenScad"\n}\n' "$HOME/OpenSCAD/lib/ds/scadmake.sh" > ~/.config/sublime-text/Packages/User/scadmake.sublime-build
SUBLIME_INSTALL

set -e -u -o pipefail
shopt -s nullglob

SCAD=${SCAD:-openscad-nightly}
default_export_dir="$HOME/OpenSCAD/exports"

die() { echo "scadmake: $*" >&2; exit 1; }

export_dir=""
if [[ ${1:-} == -o ]]; then
	[[ $# -ge 2 ]] || die "-o needs a directory"
	export_dir=$2
	shift 2
fi
[[ $# -ge 1 ]] || die "usage: scadmake.sh [-o DIR] FILE.scad [TARGET...]"
[[ -f $1 ]] || die "no such file: $1"
scad_fname=$(realpath "$1")
shift
scad_basename=$(basename "$scad_fname" .scad)

# `|| true`: a grep that finds nothing must reach the message below, not end
# the script silently under pipefail.
all_targets=$(grep -h -m 1 -P '^TARGETS\s*=' "$scad_fname" | cut -d "=" -f 2 | tr -d '[],";' || true)
[[ -n ${all_targets// /} ]] || die "no TARGETS line in $scad_fname"
read -r -a all_targets <<< "$all_targets"

targets=("${all_targets[@]}")
if [[ $# -gt 0 ]]; then
	targets=("$@")
	for target in "${targets[@]}"; do
		[[ " ${all_targets[*]} " == *" $target "* ]] \
			|| die "$target is not in TARGETS (${all_targets[*]})"
	done
fi

# Nearest exports/ at or above the file, so a project's own exports/ wins
# and everything under ~/OpenSCAD keeps landing in ~/OpenSCAD/exports.
if [[ -z $export_dir ]]; then
	dir=$(dirname "$scad_fname")
	while [[ $dir != / && ! -d $dir/exports ]]; do dir=$(dirname "$dir"); done
	if [[ -d $dir/exports ]]; then export_dir=$dir/exports; else export_dir=$default_export_dir; fi
fi
[[ -d $export_dir ]] || die "export directory does not exist: $export_dir"

log=$(mktemp)
trap 'rm -f "$log"' EXIT

failed=()
for target in "${targets[@]}"; do
	oname_full="$export_dir/${scad_basename}_$target.stl"
	args=(-o "$oname_full" --export-format binstl --summary geometry -Dtarget="\"$target\"" -DEXPORTING=1)
	ok=1

	if grep -q -P "target\s*==\s*\"$target\"|\"$target\"\s*==\s*target" "$scad_fname"; then
		echo "== $target (target branch) -> $oname_full"
		"$SCAD" "${args[@]}" "$scad_fname" 2>&1 | tee "$log" || ok=0
	else
		echo "== $target (module $target()) -> $oname_full"
		# The wrapper goes in on stdin, so there is no temp .scad to clean up
		# (and the snap could not read one in /tmp anyway).
		printf 'use <%s>\n%s();\n' "$scad_fname" "$target" \
			| "$SCAD" "${args[@]}" - 2>&1 | tee "$log" || ok=0
		if grep -q "Ignoring unknown module '$target'" "$log"; then
			echo "scadmake: $target has no (target == \"$target\") branch and no module $target()" >&2
			ok=0
		fi
	fi

	if grep -q "top level object is empty" "$log"; then
		echo "scadmake: $target drew nothing" >&2
		ok=0
	fi
	# A lone extrusion comes back as a PolySet with no manifold summary; it
	# is closed by construction, so only a status that is present can fail.
	status=$(grep -o -P 'Status:\s+\K\S+' "$log" || true)
	if [[ -n $status && $status != NoError ]]; then
		echo "scadmake: $target is not manifold (status $status)" >&2
		ok=0
	fi

	if [[ $ok == 1 ]]; then
		genus=$(grep -o -P 'Genus:\s+\K\S+' "$log" || true)
		echo "ok $target (genus ${genus:--})"
	else
		rm -f "$oname_full"   # no stale or broken STL left to print by mistake
		failed+=("$target")
	fi
done

if [[ ${#failed[@]} -gt 0 ]]; then
	echo "scadmake: FAILED: ${failed[*]}" >&2
	exit 1
fi
