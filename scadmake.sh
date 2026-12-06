#!/usr/bin/env bash

SCAD="openscad-nightly"
export_dir="$HOME/OpenSCAD/exports"

scad_fname="$1"
scad_basename="$(basename "$scad_fname" .scad)"
echo basename= "$scad_basename"

targets=$(grep -h -m 1 -P -i '^TARGETS\s?=' "$scad_fname" | cut -d "=" -f 2 | tr -d '[],";')


for target in $targets; do
	oname="${scad_basename}_$target.stl"
	oname_full="$export_dir/$oname"
	echo $oname_full
	$SCAD -o "$oname_full" -Dtarget="\"$target\"" -DEXPORTING=1 "$scad_fname"
done

# # Into .config/sublime-text/Packages/User/scadmake.sublime-build
# {
# 	"shell_cmd": "/home/duck/scadmake.sh \"$file\"",
# 	"selector": "source.OpenScad"
# }