# Petriverse

[![Watch Petriverse — Under Glass, featuring Bellwether and the silver phage](docs/petriverse-review/Petriverse-Under-Glass.jpg)](docs/petriverse-review/Petriverse-Under-Glass.mp4)

A living strategy game in a drop of water. You guide a microscopic colony through three petri dishes by drawing membranes between its cells: enclose food to feed, enclose threats to stop them, and keep the mother cell alive long enough to evolve.

Single player with mouse and keyboard controls. Built with Godot 4.7 for macOS, Windows and Linux. Version 0.4.0 adds optional animated 3D specimens, keyboard play and new journey encounters.

[Watch eight creatures move](docs/petriverse-review/Motion-studies.mp4) · [Browse all 50 Blender rigs](docs/petriverse-review/rigs/index.html) · [Follow a rescue](docs/petriverse-review/Petriverse.mp4) · [Compare the artwork](docs/petriverse-review/index.html#now) · [Read the build notes](docs/petriverse-review/implementation.md)

The game was developed under the working title Microverse, which still appears in some file names. The Godot project lives in `prototype/`.

## How it plays

Your colony is a mother cell surrounded by smaller blue cells. Hold the mouse on a ready cell, drag through 3-8 cells, and return to the first one to close a membrane. Everything whose nucleus lies inside is absorbed. Green desmids are food. Violet spiked cysts poison any meal they end up in, so you nudge them into clear water first. Hunters swim toward the mother and eat her health organelles, pearl spores are young colonies waiting to be rescued, and the mother herself must stay outside every loop. Used cells need time to recover, so each capture leaves a gap somewhere else in the dish.

A journey is fifteen encounters across three dishes, and each dish ends with a boss:

| Dish | What changes | Boss |
| --- | --- | --- |
| Stillwater | Quiet water and an open layout, where the lessons happen | Bellwether inhales food and poison alike and can only be struck during its 16-second exhale |
| Glassgarden | A narrower colony and a tide that reverses every 18 seconds | Glass Regent hides behind linked shields. Break both within 18 seconds, then strike before the shell closes |
| Blue Deep | A wider colony, a slowly turning current and linked predators | Conjoined has two drifting hearts that must be caught in a single loop |

Twelve authored encounters teach and test each mechanic. Three special visits teach the silver helpers, offer a choice of currents, and ask you to protect a moving brood. The seed determines the other creatures, arrival directions and events. Between them the dish fills with food thieves, cell-blocking parasites, hunters that divide in two, amoebas that swallow your cells, and bacteriophages you can steer onto copper bacteria. After the first two encounters, most stops let you choose a habitat: food-rich water with the usual hunters, or a sheltered route with smaller blooms, fewer hunters and a guaranteed rare visitor.

Clean captures made within three seconds of each other build a flow bonus, and finishing an encounter early converts the spare seconds into score; neither changes food, health or timing. Food carries over between encounters and pays for evolution. There are twelve mutations and room for six per colony, built around fast small meals, wide feasts, feeding on captured threats, filtering poison or regrowing organelles. The mother grows from three to seven organelles over the journey, and her body changes with her first major mutation. The Wanderer colony is available from the start; clearing Stillwater unlocks the Weaver and clearing Glassgarden unlocks the Symbiont.

Rescued organisms move into your home pond, where you can name them and watch them grow. Each of the 44 discoverable creatures and forms has a short narrated film showing how it behaves. A first sighting offers the film without interrupting play, and the Field Journal keeps every film for later.

Progress saves automatically, including mid-encounter. A failed encounter can be retried from its start without losing earlier evolution.

<p>
  <img src="trailer/petriverse-0.2.3/stills/loop-0105.jpg" width="49%" alt="Drawing a membrane around green food">
  <img src="trailer/petriverse-0.2.3/stills/boss_b-0060.jpg" width="49%" alt="The Glass Regent boss in Glassgarden">
</p>
<p>
  <img src="trailer/petriverse-0.2.3/stills/film-0090.jpg" width="49%" alt="A creature introduction film">
  <img src="trailer/petriverse-0.2.3/stills/home-0060.jpg" width="49%" alt="The home pond with rescued organisms">
</p>

## Playing

Petriverse needs [Godot 4.7](https://godotengine.org/download) (tested with 4.7.2 stable) and uses the Compatibility renderer. Music, narration, art and fonts are all in the repository. The game makes no network requests and needs no API keys.

```sh
git clone https://github.com/TheMarco/petriverse.git
cd petriverse
godot --path prototype
```

You can also open `prototype/project.godot` in the Godot editor and press F5. On macOS, double-clicking `prototype/Launch.command` starts the game with `godot` from your PATH or with `/Applications/Godot.app`.

The [water simulation](native/water/README.md) uses a bundled C++ extension on macOS. The GDScript solver runs automatically when the extension is unavailable. Both use the same saved water fields.

Choose **New journey** on the title screen. The first encounter is a guided lesson, and **H** shows the loop gesture, an organism key and the current objectives at any time.

| Action | Control |
| --- | --- |
| Draw a membrane | Hold the left mouse button on a ready cell and drag through other ready cells |
| Capture | Return to the first cell after 3-8 cells and release |
| Backtrack | Move back to the previous cell |
| Cancel | Right-click, Escape, or release an open path |
| Nudge a cyst or phage cluster | Drag it toward clear water and release (six-second cooldown) |
| Choose an evolution | Click a card or press 1, 2 or 3 |
| Move between cells | Arrow keys. G finds the next numbered cell during the lesson |
| Draw with the keyboard | Enter selects each cell. Return to the start and press Enter again to commit. Backspace undoes |
| Nudge with the keyboard | N chooses a target. Aim with the arrows and press Enter |
| Switch 3D specimens in the dish | B on Balanced or Full detail |
| Magnify a live specimen from an angle in the development build | Hold Z and point at the dish during play |
| Pause | Space |
| How to play | H |
| Field Journal | J |
| Cycle through actions while inspecting a 3D specimen | A |
| Settings | V |
| Switch to click input | C |
| Reduced motion | M |
| Full screen | F11 or Alt+Enter |
| Retry a failed encounter | R |

Open any of the 44 creature films in the Journal and choose **Inspect specimen**. Mother is available through **Inspect Mother** after an evolution. Drag or use the arrow keys to turn it. On Balanced or Full, press **A** to cycle through its actions. Reduced motion shows a single pose for each action. Light detail shows a still portrait. In version 0.4.0, press **B** to switch on live models.

### Shallow dish in the development build

New profiles start with a shared 3D dish on Balanced or Full detail. Existing profiles keep their saved preference. Press **B** to switch between live models and original artwork. Light uses the original artwork. While playing, hold **Z** and move the pointer across the dish for an [angled 3× close-up](docs/petriverse-review/Shallow-loupe.png). Starting a loop or nudge hides the lens. The game keeps running.

The [swimmers](docs/petriverse-review/Shallow-dish.png) roll and rise a little as they pass one another. Capture still depends on where each nucleus sits inside the loop. The glass, organisms and suspended grains share a 36-unit water column in a dish 784 units across. See the [rendering notes](docs/petriverse-review/implementation.md#shallow-dish) for depth limits and performance.

Settings include separate music, effects and narration volumes, closure assistance, slower closed loops, reduced motion, high contrast markers and independent optical effects. In the larger-text layout, **Enlarge dish** trades the longer hints for more room to play. Losing window focus pauses the game.

The home pond remembers names, favorites and rescue loops. Select a resident and choose **Save postcard** to save a PNG locally. The Experiments menu also includes an offline weekly challenge. Collect eight food in 45 seconds without taking poison. Its layout changes on Mondays at 00:00 UTC.

Saves, unlocks and preferences are stored in Godot's user data folder, in `Godot/app_userdata/MICROVERSE` under `~/Library/Application Support` on macOS or `%APPDATA%` on Windows, and in `~/.local/share/godot/app_userdata/MICROVERSE` on Linux.

## Building releases

`prototype/export_presets.cfg` has `macOS`, `Windows` and `Linux` presets that write to `dist/0.4.0/`. Install the Godot 4.7.2 export templates, then run:

```sh
godot --headless --path prototype --export-release macOS
godot --headless --path prototype --export-release Windows
godot --headless --path prototype --export-release Linux
```

The macOS preset signs with a Developer ID identity from the Keychain; change its signing options to export without one. Build archives are not tracked in Git. [dist/README.md](dist/README.md) has the 0.4.0 release notes and verification summary, and [dist/SHA256SUMS.txt](dist/SHA256SUMS.txt) has the archive checksums.

## Development

`prototype/test.sh` runs the headless test suites. It uses `godot` from your PATH unless `GODOT_BIN` is set:

```sh
GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot prototype/test.sh
```

Native and visual fixtures in `prototype/tests/` run individually; [prototype/README.md](prototype/README.md) lists them with the detailed rules, balance notes and verification results for each feature.

| Path | Contents |
| --- | --- |
| `prototype/` | The Godot project: scenes, scripts, shaders, art, audio, data and tests |
| `tools/` | Audio generation, narration import, trailer rendering and release scripts |
| `trailer/` | Trailers and the gameplay footage they are cut from |
| `artifacts/` | Audio generation requests and narration provenance |
| `dist/` | Release notes, checksums, third-party notices and verification reports |
| `Microverse_Game_Design_Spec_v0_1.md` | The original design specification |
| `Microverse_First_Prototype_Brief.md` | The brief for the first prototype |

`tools/generate_audio.py` regenerates the ElevenLabs sound assets and reads `ELEVENLABS_API_KEY` from the environment. Playing the game never needs it.

## Credits

Created by Marco van Hylckama Vlieg. Built with [Godot Engine](https://godotengine.org). Creature narration (voice: Willa Ashford) and sound effects were generated with ElevenLabs. Interface type is [Inter](https://rsms.me/inter/).

## License

Petriverse is licensed under [Creative Commons Attribution-NonCommercial 4.0 International](https://creativecommons.org/licenses/by-nc/4.0/) (CC BY-NC 4.0). You may share and adapt the game's code, art, audio and text for non-commercial purposes, as long as you credit Marco van Hylckama Vlieg and indicate any changes. Commercial use requires permission. The full legal code is in [LICENSE](LICENSE).

Godot Engine is MIT licensed and Inter is licensed under the SIL Open Font License 1.1; both keep their own terms. See [dist/THIRD-PARTY-NOTICES.txt](dist/THIRD-PARTY-NOTICES.txt) and [prototype/assets/fonts/OFL.txt](prototype/assets/fonts/OFL.txt).
