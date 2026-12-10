#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
TARGET="${1:-game}"
TC="$ROOT/toolchain"
TC_URL="https://github.com/OpenOrbis/OpenOrbis-PS4-Toolchain/releases/download/v0.5.4/toolchain-llvm-18.tar.gz"
VERSION="0.11"
export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1
export OO_PS4_TOOLCHAIN="$TC"
export DOTNET_ROLL_FORWARD=Major

pkgtool() {
	dotnet "$TC/bin/windows/PkgTool.Core.dll" "$@"
}

fetch_toolchain() {
	[ -x "$TC/bin/linux/create-fself" ] && return
	echo "toolchain not found, downloading OpenOrbis v0.5.4 (151 MB)"
	mkdir -p "$ROOT/build/dl"
	curl -L --fail -o "$ROOT/build/dl/tc.tar.gz" "$TC_URL"
	tar xzf "$ROOT/build/dl/tc.tar.gz" -C "$ROOT/build/dl"
	mv "$ROOT/build/dl/OpenOrbis/PS4Toolchain" "$TC"
	rm -rf "$ROOT/build/dl"
}

gen() {
	mkdir -p build/gen
	if [ ! -f build/gen/font_data.h ] || [ assets/fonts/ComicNeue-Bold.ttf -nt build/gen/font_data.h ] || [ tools/bake_font.py -nt build/gen/font_data.h ]; then
		python3 -I tools/bake_font.py assets/fonts/ComicNeue-Bold.ttf build/gen/font_data.h 16,22,30,48
	fi
}

GAME_SRC=(main game world player enemy gun fx render text audio)

ps4() {
	local name="$1" title="$2" title_id="$3" content_id="$4"
	shift 4
	local srcs=("$@")
	fetch_toolchain
	gen
	local obj="build/ps4-$name"
	local stage="build/pkg-$name"
	rm -rf "$stage"
	mkdir -p "$obj" "$stage/sce_sys/about" "$stage/sce_module" out
	local cflags=(--target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -O2 -march=btver2 -std=gnu23
		-fno-math-errno -ffp-contract=fast -Wall -Wno-unused-function
		-isysroot "$TC" -isystem "$TC/include" -Ibuild/gen -Isrc -DUMG_PS4=1)
	local objs=()
	local s
	for s in "${srcs[@]}" plat_ps4; do
		clang "${cflags[@]}" -c "src/$s.c" -o "$obj/$s.o"
		objs+=("$obj/$s.o")
	done
	ld.lld -m elf_x86_64 -pie --script "$TC/link.x" --eh-frame-hdr -L"$TC/lib" \
		"${objs[@]}" -lc -lkernel -lm -lpthread -lSceVideoOut -lScePad -lSceUserService -lSceAudioOut \
		"$TC/lib/crt1.o" -o "$obj/$name.elf"
	"$TC/bin/linux/create-fself" -in="$obj/$name.elf" -out="$obj/$name.oelf" --eboot "$stage/eboot.bin" --paid 0x3800000000000011 >/dev/null
	local sfo="$stage/sce_sys/param.sfo"
	pkgtool sfo_new "$sfo" >/dev/null
	pkgtool sfo_setentry "$sfo" APP_TYPE --type Integer --maxsize 4 --value 1 >/dev/null
	pkgtool sfo_setentry "$sfo" APP_VER --type Utf8 --maxsize 8 --value "$VERSION" >/dev/null
	pkgtool sfo_setentry "$sfo" ATTRIBUTE --type Integer --maxsize 4 --value 0 >/dev/null
	pkgtool sfo_setentry "$sfo" CATEGORY --type Utf8 --maxsize 4 --value gd >/dev/null
	pkgtool sfo_setentry "$sfo" CONTENT_ID --type Utf8 --maxsize 48 --value "$content_id" >/dev/null
	pkgtool sfo_setentry "$sfo" DOWNLOAD_DATA_SIZE --type Integer --maxsize 4 --value 0 >/dev/null
	pkgtool sfo_setentry "$sfo" SYSTEM_VER --type Integer --maxsize 4 --value 0 >/dev/null
	pkgtool sfo_setentry "$sfo" TITLE --type Utf8 --maxsize 128 --value "$title" >/dev/null
	pkgtool sfo_setentry "$sfo" TITLE_ID --type Utf8 --maxsize 12 --value "$title_id" >/dev/null
	pkgtool sfo_setentry "$sfo" VERSION --type Utf8 --maxsize 8 --value "$VERSION" >/dev/null
	python3 -I tools/make_icon.py assets/icon.png "$stage/sce_sys/icon0.png"
	cp "$TC/samples/hello_world/sce_sys/about/right.sprx" "$stage/sce_sys/about/"
	cp "$TC/samples/hello_world/sce_module/libc.prx" "$TC/samples/hello_world/sce_module/libSceFios2.prx" "$stage/sce_module/"
	(
		cd "$stage"
		"$TC/bin/linux/create-gp4" -out pkg.gp4 --content-id="$content_id" \
			--files "eboot.bin sce_sys/about/right.sprx sce_sys/param.sfo sce_sys/icon0.png sce_module/libc.prx sce_module/libSceFios2.prx" >/dev/null
		pkgtool pkg_build pkg.gp4 . >/dev/null
	)
	cp "$stage/$content_id.pkg" "out/$name.pkg"
	echo "out/$name.pkg ($(du -h "out/$name.pkg" | cut -f1))"
}

pc() {
	gen
	mkdir -p build/pc
	local files=()
	local s
	for s in "${GAME_SRC[@]}" plat_sdl; do files+=("src/$s.c"); done
	cc -O2 -g -std=gnu2x -Wall -Wno-unused-function -fno-math-errno -Ibuild/gen -Isrc "${files[@]}" -o build/pc/umg $(pkg-config --cflags --libs sdl2) -lm -lpthread
	echo "build/pc/umg"
}

case "$TARGET" in
	game) ps4 UMG-PS4 "untitled momentum game" UMGP00001 IV0000-UMGP00001_00-UNTITLEDMOMENTUM "${GAME_SRC[@]}" ;;
	hello) ps4 UMG-PS4-hello "UMG PS4 test" UMGP00002 IV0000-UMGP00002_00-UMGPS4HELLOTEST0 hello ;;
	pc) pc ;;
	smoke)
		gen
		mkdir -p build/pc
		files=()
		for s in "${GAME_SRC[@]}" plat_sdl; do files+=("src/$s.c"); done
		cc -O1 -g -std=gnu2x -fsanitize=address,undefined -fno-omit-frame-pointer -Ibuild/gen -Isrc "${files[@]}" -o build/pc/umg-asan $(pkg-config --cflags --libs sdl2) -lm -lpthread
		UMG_HEADLESS=1 UMG_FRAMES="${UMG_FRAMES:-3000}" SDL_AUDIODRIVER=dummy ./build/pc/umg-asan
		UMG_HEADLESS=1 UMG_SMOKE_INPUT=1 UMG_FRAMES="${UMG_FRAMES:-3000}" SDL_AUDIODRIVER=dummy ./build/pc/umg-asan
		echo "smoke ok"
		;;
	clean) rm -rf build out ;;
	*) echo "usage: ./build.sh [game|hello|pc|smoke|clean]"; exit 1 ;;
esac
