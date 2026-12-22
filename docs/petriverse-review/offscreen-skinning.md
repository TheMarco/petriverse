# Native skinning in the offscreen build

## Release retest

The offscreen release build from engine commit `a78b303bc2` passed the same [13-part phage probe](../../prototype/tests/native_skin_probe.gd). Both configurations produced **8,047 foreground samples** and [byte-identical PNGs](Native-fixed.png) on the M3 Max. The engine now draws this bind pose correctly with its native skeleton attached. This test covers one static mesh assembly. The game's animated specimens still use their tested shader path.

To repeat this check, prefix the command below with `GODOT_OFFSCREEN_RELEASE=1` and use an imported disposable project. The launcher defaults to a different editor build.

## Earlier failure

The imported Silver phage disappeared when its meshes used the native skeleton binding. Clearing only the skeleton paths made the model visible. This happened in Godot `4.9.dev.custom_build.1d0a6fe97` (2026-12-22 16:44 UTC), using the offscreen display driver, OpenGL 4.1 Metal 91.7, Compatibility and an Apple M3 Max on macOS.

| Native binding | Skeleton paths cleared |
| --- | --- |
| ![The black viewport with the native skeleton attached](Native-bound.png) | ![Visible white phage with skeleton paths cleared](Native-detached.png) |
| 0 foreground samples | 6,863 foreground samples |

## Reproduce

Set `TEMP_GAME` to the absolute path of a disposable, imported copy of the [prototype](../../prototype). Use the [project testing instructions](../../AGENTS.md) when importing. The repository keeps its Godot 4.7 Compatibility settings.

```sh
/Users/marcovhv/projects/GIT/godot/bin/offscreen/godot \
  --path "${TEMP_GAME:?Set TEMP_GAME to your imported copy}" --quit-after 60 \
  --script res://tests/native_skin_probe.gd -- --out=/private/tmp/petriverse-native-skin
```

The [probe](../../prototype/tests/native_skin_probe.gd) instantiates [phage.glb](../../prototype/assets/specimens/phage.glb) directly under the root viewport. It uses an orthographic camera, a white unshaded material on all 13 parts and generous bounds. No game shader, motion controller or action runs. Both frames should show the bind pose.

After three process frames for each state, the probe waits for `RenderingServer.frame_post_draw` and reads back the 640 × 640 viewport. It counts samples above 0.4 brightness every other pixel in each direction. It writes `bound.png` and `detached.png` and exits with status 1 if either frame has at most 100 foreground samples. The recorded run exited with status 1.

This comparison isolates a failure with native binding in this setup. It does not pinpoint a cause in the renderer, importer or driver. No visible-window comparison or alternate engine was used.

## Game rendering

The [motion controller](../../prototype/scripts/specimen_motion.gd) samples the imported actions on the original skeleton and combines each joint pose with its inverse bind transform. The [specimen shader](../../prototype/shaders/specimen.gdshader) applies those transforms to the weighted vertices and blends the shape offsets. The [50-subject rendering check](../../prototype/tests/specimen_motion.gd) passed using this path. The native probe stays separate so that engine results can be compared independently.
