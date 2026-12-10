<div align="center">

<img src="assets/banner.png" alt="untitled momentum game" width="640">

**untitled momentum game, rebuilt as native PS4 homebrew.**
An experiment: no Godot, no engine, just C on a jailbroken console.

[![platform](https://img.shields.io/badge/platform-PS4%20homebrew-52A8FF?style=flat-square)](#building-it-yourself)
[![toolchain](https://img.shields.io/badge/toolchain-OpenOrbis%200.5.4-52A8FF?style=flat-square)](https://github.com/OpenOrbis/OpenOrbis-PS4-Toolchain)
[![status](https://img.shields.io/badge/status-experimental-52A8FF?style=flat-square)](#what-it-does)
[![licence](https://img.shields.io/badge/licence-GPL--3.0-52A8FF?style=flat-square)](#licence)

</div>

---

This is a port of untitled momentum game to the PS4.
The original is written in Godot 4.7; here the movement, the map, the noobs, the
gun and the interface are written again in plain C and drawn by a small software
renderer straight into the console's video out buffers.

## What it does

<details>
<summary><b>Movement</b></summary>

The same numbers as the original `player.gd`: running at 14 m/s, jumps and two
air jumps, coyote time and jump buffering, bunny hop grace, slides with slide
hops, a stamina dash with long jumps, wallruns, wall jumps, jump pads, bounce
pads and boost pads. The shotgun knocks you back, so shotgun jumps work too.
</details>

<details>
<summary><b>Map</b></summary>

The 200 by 200 metre baseplate with its yellow edge, the hub with floating
blocks and jump pads, and the eight spots around it (gate, launch, skate, tower,
bowl, junk, slalom, boom) built from boxes. Fall off and you are put back at
the spawn.
</details>

<details>
<summary><b>Noobs</b></summary>

Waves of noobs spawn around the platform, walk at you with their arms out and
punch. Each wave has four more. They take three body shots or two head shots,
fly off when they die and pop. Kills build a combo and a score.
</details>

<details>
<summary><b>Controls</b></summary>

| Button | Action |
| --- | --- |
| Left stick | run |
| Right stick | look |
| Cross | jump |
| Circle | slide, crouch |
| Square | dash |
| R2 | shoot |
| R1 | shotgun |
| Triangle | third person |
| Options | pause and controls |
| Touchpad (in pause) | restart the run |
</details>

## How it is built

- `src/plat_ps4.c` talks to the console: `sceVideoOut` with two linear
  1280×720 buffers, `scePad` for the DualShock 4 (sticks, triggers, rumble,
  light bar), `sceAudioOut` at 48 kHz on its own thread.
- `src/render.c` is a software rasterizer. Boxes are clipped, lit with the same
  three step toon light as `ps1.gdshader`, textured with the baseplate checker
  in world space, fogged, and drawn by six threads in interleaved strips.
- Piglet (the console's OpenGL ES) is not used: on retail firmware it has no
  shader compiler, and the only shaders it can load are Sony's precompiled
  WebKit ones.
- `src/plat_sdl.c` runs the same game on Linux for quick checks.
- Sound effects are synthesised in `src/audio.c`; the Comic Neue font is baked
  into a bitmap at build time.

## Building it yourself

You need `clang`, `ld.lld`, `python3` with Pillow and the .NET runtime. The
OpenOrbis toolchain is downloaded into `toolchain/` on the first build.

```sh
./build.sh          # out/UMG-PS4.pkg
./build.sh hello    # out/UMG-PS4-hello.pkg, a tiny pad and screen test
./build.sh pc       # build/pc/umg, the Linux build
./build.sh smoke    # Linux build with sanitizers, runs 3000 frames headless
```

Install the pkg with GoldHEN's package installer. The game writes a log to
`/data/umg-ps4/log.txt`.

## Licence

GPL-3.0, like the original game. Comic Neue is under the SIL Open Font Licence
(`assets/fonts/OFL.txt`).
