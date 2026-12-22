# Petriverse water simulation

The game runs the 28 × 28 water grid at 20 Hz. [FluidField](../../prototype/scripts/fluid_field.gd) owns the clock, wake sources, player strokes, velocity, offsets and save data. [PetriverseWater](water.cpp) caches the dish boundaries and runs advection, viscosity, wakes, nine pressure passes and offset transport. No native pointers or extra fields enter a journey save.

The [Mac library](../../prototype/native/) contains arm64 and x86_64 code and is ad hoc signed for development. Godot registers the extension during import. Direct launches from older Mac checkouts can also discover it before the next import. On other platforms the game uses GDScript unless you install a matching build. Pass `--script-water` after Godot's `--` separator to compare the original solver.

## Build

From the repository root, use CMake 3.22 or newer, Ninja, Python 3, Git and a C++17 compiler. CMake fetches a [pinned godot-cpp revision](https://github.com/godotengine/godot-cpp/tree/7d69bf214ce5f4bd2a75ce9047f606bdd536e679) and selects Godot's 4.7 API. For an existing checkout of that revision, add `-DFETCHCONTENT_SOURCE_DIR_GODOT_CPP=/absolute/path/to/godot-cpp` to configuration.

```sh
build_dir="$(mktemp -d)"
cmake -S native/water -B "$build_dir" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  '-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64' \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0
cmake --build "$build_dir" --parallel 3
cmake --install "$build_dir" --prefix "$PWD/prototype/native"
codesign --force --sign - prototype/native/libpetriverse_water.dylib
codesign --verify --strict --all-architectures prototype/native/libpetriverse_water.dylib
```

The install step writes the library, its platform-specific descriptor and the bindings license. On Linux or Windows, omit both macOS options and the signing commands. Use a separate project copy per platform. Only Apple Silicon has been exercised in the game. Distribution signing and notarization are separate release steps.

Godot 4.7 can report a missing Mac library when opening this source tree on another OS. In a Linux or Windows working copy, omit the bundled `petriverse_water.gdextension` and its UID before import. The Windows and Linux export presets exclude this Mac registration. Their own CMake builds use `petriverse_water.linux.gdextension` and `petriverse_water.windows.gdextension`.

## Verify

Follow the [offscreen test instructions](../../AGENTS.md). Use an imported, disposable copy of the project for `TEMP_GAME`. The [paired replay](../../prototype/tests/native_water.gd) requires native loading and compares all 784 cells after each solve and a save restore. It rejects differences above 0.001 pixels of displacement or 0.001 pixels per second of velocity. The [rules fixture](../../prototype/tests/fluid_dynamics.gd) works with either solver.

```sh
launcher=/Users/marcovhv/projects/GIT/godot/bin/offscreen/godot
"$launcher" --headless --path "${TEMP_GAME:?Set TEMP_GAME to the imported copy}" \
  --quit-after 120 --script res://tests/native_water.gd
"$launcher" --headless --path "$TEMP_GAME" \
  --quit-after 120 --script res://tests/fluid_dynamics.gd -- --script-water
```

See the [release measurements](../../docs/petriverse-review/implementation.md#native-water-and-release-performance) for the crowded-scene settings and limits.
