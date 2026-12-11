<div align="center">

<img src="assets/banner.png" alt="untitled momentum game" width="640">

**A fast movement shooter on a Roblox-style baseplate.**
Slide, wallrun, hook and punt evil noobs off a floating platform.

[![download](https://img.shields.io/badge/download-0.1.1%20demo-2D6FD6?style=flat-square)](https://github.com/narezy/UMG/releases/tag/v0.1.1)
[![channel](https://img.shields.io/badge/channel-umggame-52A8FF?style=flat-square)](https://t.me/umggame)
[![engine](https://img.shields.io/badge/engine-Godot%204.7-52A8FF?style=flat-square)](https://godotengine.org)
[![platforms](https://img.shields.io/badge/platforms-Windows%20·%20Linux%20·%20Android%20·%20VR%20·%20PS4-52A8FF?style=flat-square)](#building-it-yourself)
[![licence](https://img.shields.io/badge/licence-GPL--3.0-52A8FF?style=flat-square)](#licence)

**[Download the 0.1.1 demo](https://github.com/narezy/UMG/releases/tag/v0.1.1)** ·
[News on Telegram](https://t.me/umggame)

</div>

---

untitled momentum game is a small first-person game about speed. You keep
whatever speed you build up, so chaining slides, wall jumps and hooks turns a
plain grey baseplate into a racetrack. Evil dudes come at you in waves; you shoot
them, kick them into each other and knock them off the edge of the world.

Everything in it is made in code: the map, the props, the textures, the sound
effects and the music. The only file from outside is the Comic Neue font.

## What it does

<details>
<summary><b>Movement</b></summary>

Running, bunny hops, slides and slide hops that add speed, wallruns and wall
jumps, a stamina dash, two grappling hooks you can swing on at once, jump pads,
trampolines and boost rings. Speed is never taken away for no reason, and the
speedometer counts it in studs per second.
</details>

<details>
<summary><b>Evil dudes</b></summary>

Waves of noobs, speedy runners, hoppers, brick throwers, bombers, ninjas that
teleport behind you, snipers with a laser sight, propeller-hat flyers and the
Mega Noob boss every fifth wave. They chat in Roblox-style bubbles, fly away
screaming when kicked and bowl each other over.

You fight back with a blaster and a shotgun, bare-hand punches, kicks, coins
you toss and shoot for ricochet headshots, and parries: kick a dude right as
he winds up, or kick his brick back at him.
</details>

<details>
<summary><b>Upgrades, style and achievements</b></summary>

Every fifth wave gives a token for an upgrade card: stats, special ammo,
items, a buddy drone, an extra life. Tokens last one run, so saving them for a
two-token card is a choice. A style meter rewards variety, and there are
achievements for the silly stuff, like killing a brick thrower with his own
brick.
</details>

<details>
<summary><b>Modes</b></summary>

Evil dudes on a square floating platform, a tutorial that teaches every move,
and umod: a sandbox on the old big valley map where you spawn dudes and props
and play with a gravity gun.
</details>

<details>
<summary><b>Phone and VR</b></summary>

Windows and Linux, Android with touch controls you can rearrange, VR on PC
through OpenXR (tested with WiVRn and a Pico 4), and a standalone build for the
Pico itself.
</details>

<details>
<summary><b>PS4 homebrew</b></summary>

The [`ps4`](ps4) folder is a separate, experimental port for jailbroken PS4s
with GoldHEN. It is not Godot: the movement, the platform, the noobs, the gun
and the interface are written again in C with the OpenOrbis toolchain and drawn
by a small software renderer. It has fewer features than the main game. See
[ps4/README.md](ps4/README.md).
</details>

## How it is built

Godot 4.7 with Jolt physics at 240 ticks per second, all in GDScript. The look
is a PS1-style renderer: the 3D view is drawn at a low resolution with vertex
snapping, dithering, toon light bands and silhouette outlines, and the
interface is a sketchbook with die-cut stickers drawn on top in full
resolution.

## Building it yourself

Install Godot 4.7 with its export templates, then:

```sh
./build.sh          # Linux
./build.sh windows  # Windows exe
./build.sh android  # phone apk
./build.sh pico     # standalone Pico apk
./build.sh all
```

The Android builds expect a keystore in `keys/` and the Android SDK set up in
Godot's editor settings. VR on PC needs an OpenXR runtime; start the game with
`--xr-mode on` or press "play in vr" in the main menu.

The PS4 port builds on its own, see [ps4/README.md](ps4/README.md).

## Licence

GPL-3.0, see [LICENSE](LICENSE). Comic Neue is under the SIL Open Font
Licence, see [fonts/OFL.txt](fonts/OFL.txt).
