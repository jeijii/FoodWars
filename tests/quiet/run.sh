#!/bin/sh
# Runs a test on a Mac without taking the focus or the mouse, so that you can go on working.
#   tests/quiet/run.sh res://tests/street_test.tscn -- <folder for pictures>
here=$(cd "$(dirname "$0")" && pwd)
lib="$here/../../.godot/quiet.dylib"
if [ ! "$lib" -nt "$here/quiet.m" ]; then
	clang -dynamiclib -fobjc-arc -arch arm64 -arch x86_64 -framework AppKit -o "$lib" "$here/quiet.m" || exit 1
fi
godot=$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)
while [ -L "$godot" ]; do godot=$(readlink "$godot"); done  # a wrapper would lose the library
DYLD_INSERT_LIBRARIES="$lib" exec "$godot" --path "$here/../.." "$@"
