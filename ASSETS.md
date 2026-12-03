# Building the game assets from your own copy

This project ships **no game assets**. The art, sound, text and data are Konami's, so we can't distribute them. The asset tool in `tools/` builds them on your machine from **your own copy** of Castlevania: Harmony of Despair (Xbox 360 XBLA). This page walks you through it from start to finish.

You do this once. Afterwards the files stay in `godot/assets/` and `assets/` (both git-ignored). Don't commit or share them.

## 1. What you need

| | Required? | Notes |
|---|---|---|
| The game (XBLA package) | yes | Your own copy, see step 2 |
| The December 2011 title update | recommended | The project targets the patched game. Without it you get the launch version's data |
| DLC packages | optional | Map Pack, Extra Stages, character packs. Leave them out and those parts are simply missing |
| [Node.js](https://nodejs.org/) 18 or newer | yes | Runs the tool. No `npm install` needed |
| [ffmpeg](https://ffmpeg.org/download.html) with libvorbis | for sound | Must be on your PATH (`ffmpeg -version` works in a terminal) |
| [vgmstream-cli](https://vgmstream.org/) | for sound | On your PATH, or set `VGMSTREAM=<full path to vgmstream-cli>` |
| [Godot 4.7.2](https://godotengine.org/download) (standard, not .NET) | to play | |
| Disk space | about 3 GB free | The working folder `_scratch/rebuild/` can be deleted afterwards |

Most Windows ffmpeg builds (gyan.dev, BtbN) include libvorbis. For vgmstream, take the Windows command-line release zip and unpack it somewhere.

## 2. Get the game files

XBLA games have no disc serial (like the SLUS / SLES codes on PlayStation discs). The game is identified by its **title ID, 58410A7A**, and each package by its file name.

The game, the title update and each DLC are Xbox 360 **STFS packages**: single files with long hex names and no extension. If you own the game, they're on your console's hard drive or memory unit:

```
Content\0000000000000000\58410A7A\000D0000\   the game itself (XBLA)
Content\0000000000000000\58410A7A\00000002\   DLC packages (one file each)
Cache\                                         title update (TU_1C422JQ_...)
```

Copy them to your PC, for example with a FAT32 USB stick you've used as Xbox 360 storage, or an Xbox 360 drive reader.

### Which files exactly

These are the files the project is built and checked against. The file names are the same on every console. The sizes and SHA-256 checksums are of the raw package file, not of a zip.

| Package | Folder | File name | Size (bytes) | SHA-256 |
|---|---|---|---|---|
| **Game** (XBLA) | `000D0000` | `652844FE3155A56E8CE9CA6EF3D78208784BB55558` | 377905152 | `b88c0a2481685dad0fbc9e4ef3589cd1a601bb10952389edb723e1eb78b6d49e` |
| **Title update** (TU 2, Dec 2011) | `Cache` | `TU_1C422JQ_000010G000000.00000000000G4` | 2437120 | `9219d28e54724b56153ec159ee43889bafde2e2edfc6408601ad7a285bc7af56` |
| Beauty, Desire, Situation Dire Map Pack | `00000002` | `36DA9EF296B35F21C2470D71D9A21F5F8DFC6DDE58` | 4517888 | `8c1217d41afbad81e6e946a8a5e4ada7a2cbeaf13a0a88cb68859e00786c6609` |
| Extra Stage: Lord of Flies | `00000002` | `8DB70085912C5829AC27A086CB48D8B39E2744FA58` | 13697024 | `2a554efc8c7e0c7d06f98a4630df4defae25f748de588fb765af71015d3f93c8` |
| Extra Stage: Origins | `00000002` | `B7ED140B15B0633AF9A9CDC03BA3FCDCAE40188D58` | 29802496 | `5b630862868b6123514362177efab52d97ef0fe0c6af4ac4efb1f78adc478130` |
| Extra Stage: The Legend of Fuma | `00000002` | `E939382FFF0128B6E9FBA68C8F1BDB186EA8ABA758` | 12111872 | `65603f296008cc0531fcc5af5b856075b2d1697f7f0ff48145b9b1df256c8855` |
| Extra Stage: The One Who is Many | `00000002` | `9CF520072EB8FA1F1BFFAE7F2C4CC375043CDA9658` | 30412800 | `4e7f4fa7ac24381bf6de96f65b43a5e82eb2539998966641987bbe5a8a54006e` |
| Getsu Fuma Character Pack | `00000002` | `4409D8560E8F59DEDB448006A29C59A848CD5EE358` | 6598656 | `e5bcb5fa8615985289e4c5ef37bc49d45ed6a99829d0a7f090958bf65a874546` |
| Julius Belmont Character Pack | `00000002` | `6B3288174B104C3F6DAB3745EFD926FAE1633C9158` | 7806976 | `fee8b22bfaa015746db5f40c0bbeb8f94f596db22088478e07ff99e15147c722` |
| Maria Renard Character Pack | `00000002` | `7BCC4D1584357909C3590FD2CF556CB5C461841758` | 7573504 | `f644b742e82e0374b740ea61114a1bc1b70ff351a0449ba104042ebe6d2df78a` |
| Richter Belmont Character Pack | `00000002` | `790C6B622EF79C9F915DE7B07A9689061C04592858` | 7729152 | `41be59f495d87baaf3c363889300ab357302adb8a754af744d628e09ea515293` |
| Simon Belmont Character Pack | `00000002` | `2DFBA40020122B64483033DAAF9ABDCA3D88E1CB58` | 6144000 | `36c4985d7112c4fc4e89f35503e2d624392dfeb71445bb50a5bbf8b88ae68aa3` |
| Yoko Belnades Character Pack | `00000002` | `8DCC2DA228A8A90B6779B50577552677467E899A58` | 7454720 | `e370b03b12617dc3c9f20899499eb53b9016044ab720c35eaa0a7fed49e57429` |
| Music Pack 1 (not used yet) | `00000002` | `F8DC444EBF6B95EF7B512EBEF08166CF19BE00C058` | 17502208 | `6a8d2f6cf213cc09b1631f885e253708840ef66bc8f5ad74e8946a238d3da963` |
| Music Pack 2 (not used yet) | `00000002` | `EFF0D697C13160626B286CDB8845F984F0E3A8C558` | 13094912 | `ffdf11c9597d6a139630f10abcdad485cd92e9cff642e8b78d48a9badba30151` |

Check a file's checksum in PowerShell:

```powershell
Get-FileHash .\652844FE3155A56E8CE9CA6EF3D78208784BB55558 -Algorithm SHA256
```

A file with the right name but a different checksum is a different revision or a damaged copy. The build may still work, but `--verify` (step 5) will report failures.

## 3. Put them in place

Clone the repo, then create the `game/` folder at its top level (next to `tools/` and `godot/`):

```
game/base/     the game package, zipped
game/update/   the title update file, as it is (name starts with TU_)
game/dlc/      each DLC package, zipped, one zip per package
```

**The game and DLC packages go in as zips**: one package file per zip, nothing else inside. The file can sit at the top of the zip or keep its console folders (`58410A7A\00000002\...`). The title update goes in as the raw file.

Name the zips exactly like this. The tool recognizes stage DLC by name ("Extra Stage", "Map Pack") and numbers the DLC packages in alphabetical order, so different names can give different results:

```
game/base/Castlevania - Harmony of Despair (World) (XBLA).zip

game/dlc/Castlevania - Harmony of Despair - Beauty, Desire, Situation Dire Map Pack (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Extra Stage - Lord of Flies (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Extra Stage - Origins (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Extra Stage - The Legend of Fuma (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Extra Stage - The One Who is Many (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Getsu Fuma Character Pack (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Julius Belmont Character Pack (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Maria Rendard Character Pack (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Richter Belmont Character Pack (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Simon Belmont Character Pack (World) (Addon).zip
game/dlc/Castlevania - Harmony of Despair - Yoko Belnades Character Pack (World) (Addon).zip
```

You only need the packs you own. The Music Packs aren't used yet.

To zip a package on Windows (PowerShell, from the folder the package file is in):

```powershell
Compress-Archive -Path .\<hex file name> -DestinationPath "..\game\dlc\Castlevania - Harmony of Despair - Extra Stage - Origins (World) (Addon).zip"
```

7-Zip or any other zip tool works too.

## 4. Build

From the repo's top folder:

```
node tools/rebuild_assets.mjs
```

It unpacks the packages into `_scratch/rebuild/`, applies the title update, then converts tables, text, sound, sprites, stages, menus and DLC into `assets/` and `godot/assets/`. The first run takes a while (sound is the slowest part). If it stops, run it again: finished steps are skipped. `--force` redoes everything.

Useful options:

| Option | What it does |
|---|---|
| `--zip <file>` | Use a game zip somewhere else instead of `game/base/` |
| `--tu <file>` / `--no-tu` | Use a title update somewhere else / build the launch version |
| `--force` | Redo every step |

## 5. Check the result

```
node tools/rebuild_assets.mjs --verify
```

This compares every generated file against the checksums in `tools/assets.sha256`. `0 failures` means your assets match ours exactly. Sound files can differ slightly with another ffmpeg version. Those show up as warnings only and play fine. Failures elsewhere usually mean a different game package or title update, or a missing DLC.

## 6. Play

Open `godot/project.godot` in Godot 4.7.2 and press F5. The first time, Godot imports every asset, which takes a few minutes.

For online play in the desktop build, also fetch the WebRTC plugin once:

```
node tools/fetch_webrtc.mjs
```

## Troubleshooting

| Message | Fix |
|---|---|
| `ENOENT ... game\base\...zip` | The game zip is missing or not in `game/base/` |
| `vgmstream-cli not found` | Put vgmstream-cli on PATH or set `VGMSTREAM=<path>` |
| `ffmpeg not found` | Put ffmpeg on PATH |
| `a different title update was applied; rerun with --force` | You changed the title update file. Run with `--force` |
| `title update not found` | The `--tu` path is wrong, or the file in `game/update/` doesn't start with `TU_` |
| `no DLC ... in game/dlc, skipping` | Normal without DLC. With DLC, check the zip names (step 3) |
| Not a valid package / extraction fails | The zip holds more than one file, or the wrong one. Re-zip with only the package file, and check its checksum (step 2) |
| Item / soul lists empty in game | `assets/json` is missing: run the build from the repo's top folder |

Still stuck? Ask on our Discord (linked from the [web demo](https://hd.vhascometo.online/)) and paste the last lines of the tool's output. Never upload game files or generated assets anywhere.
