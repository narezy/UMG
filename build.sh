#!/bin/sh
set -e
cd "$(dirname "$0")"
mkdir -p build
target="${1:-linux}"
if [ "$target" = "linux" ] || [ "$target" = "all" ]; then
	flatpak run org.godotengine.Godot --headless --path "$PWD" --export-release "Linux" build/untitled-momentum-game.x86_64
fi
if [ "$target" = "android" ] || [ "$target" = "all" ]; then
	flatpak run org.godotengine.Godot --headless --path "$PWD" --export-release "Android" build/untitled-momentum-game.apk
fi
