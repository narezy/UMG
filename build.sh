#!/bin/sh
set -e
cd "$(dirname "$0")"
mkdir -p build
target="${1:-linux}"
if [ "$target" = "linux" ] || [ "$target" = "all" ]; then
	flatpak run org.godotengine.Godot --headless --path "$PWD" --export-release "Linux" build/untitled-momentum-game.x86_64 < /dev/null
fi
if [ "$target" = "windows" ] || [ "$target" = "all" ]; then
	flatpak run org.godotengine.Godot --headless --path "$PWD" --export-release "Windows" build/untitled-momentum-game.exe < /dev/null
fi
if [ "$target" = "android" ] || [ "$target" = "all" ]; then
	flatpak run org.godotengine.Godot --headless --path "$PWD" --export-release "Android" build/untitled-momentum-game.apk < /dev/null
fi
if [ "$target" = "pico" ] || [ "$target" = "all" ]; then
	flatpak run org.godotengine.Godot --headless --path "$PWD" --export-release "Pico VR" build/untitled-momentum-game-pico.apk < /dev/null
fi
