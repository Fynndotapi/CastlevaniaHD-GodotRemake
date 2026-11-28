# CastlevaniaHD-GodotRemake

A **remake** of **Castlevania: Harmony of Despair** (Xbox 360 XBLA) in **Godot 4.7**, aiming to behave like the original as closely as possible.

**This is a remake, not a recompilation or decompilation.** The game is written from scratch in GDScript, as a new Godot project. No code of the original game is included or converted: no recompiled binary, no decompiled source. The original's behaviour (movement, enemy patterns, timings, damage) was studied and rebuilt by hand in new code. The only thing taken from the original is its art, sound and data, and those are not in this repository: they are generated on your machine from your own copy of the game.

This repository holds **our code only**. It contains no game assets. You need **your own copy** of the game: the asset tool in `tools/` reads your game files and generates the art, sound and data the project loads (`godot/assets/`, git-ignored).

- Play the current web build: https://hd.vhascometo.online/
- How to set up, build the assets and contribute: [CONTRIBUTING.md](CONTRIBUTING.md)

## Layout
| Path | What |
|---|---|
| `godot/` | the Godot project: game code, scenes, shaders, tests (`godot/tests/`) |
| `tools/` | asset pipeline: `rebuild_assets.mjs` and the converters it calls; `fetch_webrtc.mjs` (WebRTC plugin for desktop online play) |
| `game/` | your game files go here (git-ignored, never commit them) |

Castlevania and Harmony of Despair are trademarks of Konami. This is a non-commercial fan project, not affiliated with or endorsed by Konami.
