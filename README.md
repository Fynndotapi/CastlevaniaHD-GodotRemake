# CastlevaniaHD-GodotRemake

A **remake** of **Castlevania: Harmony of Despair** (Xbox 360 XBLA) in **Godot 4.7**, aiming to behave like the original as closely as possible.

**This is a full remake: a native Godot project.** The whole game (characters, enemies, bosses, stages, menus, online play) is reimplemented in GDScript, following the original's behaviour as closely as possible. It does not contain or run the original game's code: there is no recompiled binary and no decompiled source in this repository. The original's art, sound and data are not included either; they are generated on your machine from your own copy of the game.

This repository holds **our code only**. It contains no game assets. You need **your own copy** of the game: the asset tool in `tools/` reads your game files and generates the art, sound and data the project loads (`godot/assets/`, git-ignored).

- Play the current web build: https://hd.vhascometo.online/
- How to set up, build the assets and contribute: [CONTRIBUTING.md](CONTRIBUTING.md)
- How the original game works (physics, combat, enemies, file formats): research notes in [CastlevaniaHD-Research](https://github.com/godotvaniahd/CastlevaniaHD-Research)

## Layout
| Path | What |
|---|---|
| `godot/` | the Godot project: game code, scenes, shaders, tests (`godot/tests/`) |
| `tools/` | asset pipeline: `rebuild_assets.mjs` and the converters it calls; `fetch_webrtc.mjs` (WebRTC plugin for desktop online play) |
| `game/` | your game files go here (git-ignored, never commit them) |

Castlevania and Harmony of Despair are trademarks of Konami. This is a non-commercial fan project, not affiliated with or endorsed by Konami.

## License
The code is open source under the [MIT License](LICENSE): use it, change it and share it, as long as you keep the copyright notice. It covers our code only, not the original game's assets.

If you use this project in your own game or remake, please credit **CastlevaniaHD-GodotRemake** (https://github.com/godotvaniahd/CastlevaniaHD-GodotRemake) somewhere players can see it, such as the credits or README. Not required, just appreciated.
