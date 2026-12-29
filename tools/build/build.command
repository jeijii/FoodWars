#!/bin/sh
# Makes the finished game for Mac and Windows, in the builds folder. Double-click, or run it from a terminal (macOS).
cd "$(dirname "$0")/../.." || exit 1
godot=$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)
version=$("$godot" --version | sed 's/\.official.*//')  # 4.8.stable
templates="$HOME/Library/Application Support/Godot/export_templates/$version"
if [ ! -d "$templates" ]; then
	echo "Godot's export templates are missing: $templates"
	echo "Open Godot, then Editor > Manage Export Templates > Download and Install (1.35 GB, once)."
	exit 1
fi
mkdir -p builds/windows
rm -f builds/FoodWars-mac.zip builds/FoodWars-windows.zip builds/windows/FoodWars.*
touch builds/.gdignore
"$godot" --headless --path . --import || exit 1
"$godot" --headless --path . --export-release Mac builds/FoodWars-mac.zip || exit 1
"$godot" --headless --path . --export-release Windows builds/windows/FoodWars.exe || exit 1
[ -s builds/FoodWars-mac.zip ] && [ -s builds/windows/FoodWars.exe ] || { echo "Something is missing, see the messages above."; exit 1; }
(cd builds/windows && zip -qr ../FoodWars-windows.zip .) || exit 1
echo
ls -lh builds/*.zip
