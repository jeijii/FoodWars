#!/bin/sh
# Double-click to open the skin editor (macOS, Linux).
cd "$(dirname "$0")/../.." || exit 1
godot=$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)
"$godot" --headless --path . --import
exec "$godot" --path . res://tools/skin_editor/skins.tscn
