#!/bin/sh
cd "$(dirname "$0")"
mkdir -p build
flatpak run org.godotengine.Godot --headless --path "$PWD" --export-release "Linux" build/untitled-momentum-game.x86_64
