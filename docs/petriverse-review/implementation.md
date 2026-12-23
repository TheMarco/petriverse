# Petriverse build notes

[Watch eight motion studies](Motion-studies.mp4) · [Browse 50 editable rigs](rigs/index.html) · [Compare the same gameplay frame](index.html#now) · [Watch the full collection](Collection.mp4) · [Follow Pip home](Petriverse.mp4)

## Where to look

Open the Field Journal with **J**. Play any discovered film and choose **Inspect specimen**. Drag or use the arrow keys to turn the model. On Balanced or Full, press **A** or select **Motion** to cycle through the actions and return to automatic playback. With reduced motion enabled, **Pose** steps through stills. **Return to film** resumes where you stopped. **Inspect Mother** appears after an evolution.

In the dish, **B** switches between the original art and live specimens on Balanced or Full detail. New profiles in the development build start in 3D. The 0.4.0 release starts with the original art. Light keeps the original dish, shows rendered portraits in the Journal and magnifies the current growth stage when inspecting Mother. Reduced motion stops automatic rotation. The 44 narrated films remain available as you discover their subjects.

## Shallow dish

[Full dish](Shallow-dish.png) · [Angled close-up](Shallow-loupe.png) · [Crowded frame](Shallow-crowd.png)

[DishWorld](../../prototype/scripts/dish_world.gd) puts one independently posed [rig](../../prototype/scripts/specimen_rig.gd) per organism or lobe into a shared Godot world. A fixed orthographic camera points down the Z axis. The board remains 784 units across. Positive Z points toward the viewer.

| Part | Z range in board units |
| --- | --- |
| Slide and coverslip limits | −18 to +18 |
| Background swimmers | −13 to −9 |
| Mother’s center | 0 |
| Ordinary nuclei | −5 to +5 |
| Phages | +5 to +7 |
| Suspended grains | −15.5 to +15.5 |

The [vertex shader](../../prototype/shaders/specimen_body.gdshaderinc) gently compresses protruding tissue beyond ±10 toward a limit of ±17.9. Each body rolls around its registered nucleus. Both ends of a paired organism’s bridge follow their own nuclei. Loop tests, collision rules, movement on the board and saved positions remain in X and Y. The depth is visual. A swimmer cannot dodge a loop by diving. Reduced motion stops the roll and depth oscillation.

The water solver moves the grains. A directional light illuminates the slide and tissue. Full detail adds dynamic shadows and multisampling. Translucent structures refract the lit bed after opaque rendering. The 2D layer retains the capture membrane, injury and feeding cues, extended pseudopods, labels and controls. Press **B** to toggle the original artwork on Balanced or Full. Light uses the original rendering path.

Hold **Z** over the active board to look through the [3× objective](../../prototype/scripts/dish_loupe.gd). Its angled camera shares the live world. It leaves the overhead projection and hit tests unchanged. Moving outside the dish, starting a gesture or releasing the key removes the extra view.

The [comparison check](../../prototype/tests/specimen_comparison.gd) advances visual time with the simulation held fixed. It checks the depth bands, independent rigs, nucleus alignment within 0.05 board units, reduced motion, the shared view through the loupe and the switch back to Light.

### Shallow dish performance

The offscreen release benchmark used an Apple M3 Max, OpenGL Compatibility, native water, a 1152 × 810 window, 120 warmup frames and 600 timed frames. The [fixture](../../prototype/tests/frame_sample.gd) holds a closed loop and animates 43 gameplay bodies, including six paired creatures and two reaching amoebas. The loupe stays closed. Full adds 46 background swimmers and 960 grains. Balanced adds 18 and 560 respectively.

| Run | Median | 95th percentile | Frames above 16.67 ms |
| --- | ---: | ---: | ---: |
| [Earlier Full build](../../prototype/artifacts/frame-sample-shallow-initial.json) | 11.66 ms | 14.54 ms | 1 |
| [Final Full](../../prototype/artifacts/frame-sample-shallow-dish.json) | 42.92 ms | 77.19 ms | 574 |
| [Final Balanced](../../prototype/artifacts/frame-sample-shallow-balanced.json) | 38.74 ms | 64.54 ms | 536 |
| [Original art, Full](../../prototype/artifacts/frame-sample-shallow-original.json) | 22.36 ms | 43.35 ms | 393 |

The Mac reported 99–100% GPU use across repeated readings with Godot stopped after the later runs. GPU availability during each frame is unknown. These timings show substantial variation and do not establish sustained 60 fps. The earlier build also used the same material for translucent glass and shadow casting. Splitting those passes removed a texture warning and lowered the Full draw count from 1,259 to 1,006. The later runs include this change. Rotating water textures in a disposable profiling build reduced upload waits but left the median frame above 42 ms, so the game retains the original upload path.

For a comparable check, use the [project's offscreen testing instructions](../../AGENTS.md) to import a disposable copy. Run the release command below from its project directory. Add `--balanced` to sample Balanced or omit `--models` for the original art. The fixture replaces the previous sample for the same art setting, so keep the report before changing quality.

```sh
GODOT_OFFSCREEN_RELEASE=1 /Users/marcovhv/projects/GIT/godot/bin/offscreen/godot \
  --quit-after 810 --fixed-fps 60 --script res://tests/frame_sample.gd \
  -- --specimens --fluid --play-size --models --capture --require-release --require-native
```

## What changed in play

- The first lesson tracks its two gestures separately. Repeating the small loop can no longer fill the whole goal. Free practice lets you continue without repeating a gesture.
- Capture previews describe armor, stolen food, available charge and hazards. They follow moving targets even with a stationary pointer. A loss can show the last loop and the danger it enclosed.
- Arrows move between ready cells. Enter selects and closes a loop, Backspace undoes a step, and G finds the next lesson cell. N selects a nudge target. Aim with the arrows and confirm with Enter.
- Settings separate music, effects and narration. Short captions, directional cues, high-contrast marks, larger text, an enlarged dish and independent optical effects support different ways to play.
- New 15-visit journeys teach phage timing in **Small allies**, offer a current or sheltered pockets in **Fork in the reeds**, and ask you to protect a travelling brood in **Safe passage**. Saved routes keep their original recipes. The Regent's first fracture releases food. A full six-trait build can exchange its last trait after the fight.
- Name and favorite pond residents, revisit the first rescue, save a local postcard of the actual loop, or replay a seed. Journal filters help find missed films. The weekly experiment asks for eight food in 45 seconds without poison and changes on Mondays at 00:00 UTC.

## Art and rendering

All 44 Field Journal subjects have a 3D model, including each named form of the same creature. Mother, a colony cell, two diatoms, a ciliate and the pond amoeba bring the total to 50. A separate mesh library holds the 12 organs that appear as Mother evolves. Twinspore and the Conjoined each use two copies of their own lobe joined by a flexible bridge. Their two targets remain independent in the dish.

### Skeletal animation

[Browse the rigs](rigs/index.html) to compare two actual Godot poses for any creature. The [motion studies](Motion-studies.mp4) show the mesh and the projected joints side by side. Each of the 50 Blender files has one armature, weighted geometry, shape keys, a camera and its own actions. In total there are 580 bones and 398 clips, including variations on shared actions. The twelve mutation organs are separate attachments.

The [Blender generator](../../tools/specimen_motion.py) fits the skeleton to the silhouette and anatomy of each family. It generates actions with species-specific dimensions, timing and phase. Copper has a segmented tail, the phage braces its legs, the amoeba extends lobes, and the Regent lifts its shield. The phage has six actions. The other 49 subjects have idle, swim, feed, strike, recoil, capture, death and one action for their anatomy. Only relevant events fire during play. Inspection exposes the whole set.

Open a Blender file such as [the silver phage](rigs/phage.blend) or [an amber amoeba](rigs/amoeba.blend) and play the timeline for Idle. Enable **Show Overlays** for the bones. Select the armature and choose an action in **Dope Sheet → Action Editor**. The remaining actions are kept on muted NLA tracks. Shape keys are separate controls. Godot drives their influence during feeding, damage, division and capture. The GLBs carry the game geometry, skeleton, skin weights, shape keys and actions. Use the Blender sources for the packed textures.

The [motion controller](../../prototype/scripts/specimen_motion.gd) samples the imported animation against the simulation clock. A damped spring adds motion at flexible tips during turns, nudges and changes in the current. The [shader](../../prototype/shaders/specimen.gdshader) deforms vertices using the bone weights and shape offsets, then handles smaller movements such as cilia. The [native rendering probe](offscreen-skinning.md) documents why this path handles skinning in the game.

### Original material studies

The [original studio](Specimen-studio.blend) has four scenes. [Microfauna](Microfauna.blend) and [Garden life](Garden-life.blend) add 18 and 29 respectively. Select a scene from the scene menu to see its eight-second turn at 24 fps. The shells use the project's original illustrations. Their undersides are interpretations of the same artwork. Internal walls, vesicles, combs, hoops and filaments give the silhouettes depth as they turn. Godot assigns the shaders and textures to the exported meshes. Use the packed studio file to edit the complete materials.

The gameplay simulation stays on the original capture plane. The live lens pivots around the registered nucleus. Cargo, damage, growth and shield state still follow the simulation. Bellwether folds its combs on the inhale. The Regent spreads its shield and the Conjoined contracts both lobes. Broken Shellback plates, phage docking and amoeba movement respond to the encounter. In 0.4.0, common organisms shared rendered views by species. The development build now draws all the rigs in the same water column.

The three submerged backgrounds are separate Blender renders. Stillwater has drifting fragments, Glassgarden has reeds that lean ahead of the tide, and Blue Deep has hanging colonies. Only the current background is loaded by the lens.

From the repository root with Blender 5.2, these commands regenerate the editable sources, game meshes, first four fallback portraits and habitat layers. Each overwrites its corresponding outputs.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools/specimens.py -- studio
blender -b --factory-startup --python-exit-code 1 -P tools/specimens.py -- game
blender -b --factory-startup --python-exit-code 1 -P tools/specimens.py
blender -b --factory-startup --python-exit-code 1 -P tools/microfauna.py -- studio
blender -b --factory-startup --python-exit-code 1 -P tools/microfauna.py -- garden
blender -b --factory-startup --python-exit-code 1 -P tools/microfauna.py -- game
blender -b --factory-startup --python-exit-code 1 -P tools/finish_rigs.py
blender -b --factory-startup --python-exit-code 1 -P tools/check_rigs.py
blender -b --factory-startup --python-exit-code 1 -P tools/habitats.py
```

Both `-- game` passes generate the GLBs and the corresponding rig libraries. Run [finish_rigs.py](../../tools/finish_rigs.py) to give each library a camera workspace. [check_rigs.py](../../tools/check_rigs.py) reopens each file, checks motion and packed images, and records the bone lengths for the film. Regeneration replaces any edits made directly in the generated files.

After importing into a temporary project copy, run the [motion check](../../prototype/tests/specimen_motion.gd) with a 400-frame cap and the [rig film](../../prototype/tests/rig_reel.gd) with a 940-frame cap using the [offscreen testing rules](../../AGENTS.md). Supply each a separate absolute output path via `-- --out=<directory>`. The motion check writes the two PNGs per subject used in [the gallery](rigs/index.html). Copy them into `rigs/views/`. Run `sh tools/cut_rigs.sh <film-directory>` to assemble the 768 film frames with the Blue Deep score.

After import, the [portrait fixture](../../prototype/tests/specimen_collection.gd) renders three views of each subject. The 42 additional Light portraits use the front views named `<subject>-0.png`. Copy those to `prototype/assets/specimens/<subject>.png`, preserving the original studio portraits for Copper, Mother, Regent and Bellwether. The [collection film](../../prototype/tests/collection_reel.gd) uses the same lens. Give each fixture a separate absolute directory with `-- --out=<directory>` and use the [offscreen testing rules](../../AGENTS.md) with frame caps of 450 and 1100 respectively. Run `sh tools/cut_collection.sh <film-directory>` to combine the 864 frames with the Glassgarden score and save the nine plates.

## Verification and limits

During implementation 30 focused fixtures recorded 1,216 passing checks across the gameplay, persistence, audio, interface and film changes. These were run at the relevant steps. The automated campaigns used seed 73. [Fission with refuge](../../prototype/artifacts/journey-living-ecosystem-feasibility-local-2.0-fission-refuge-long-revision2.json) and [a careful Elastic run](../../prototype/artifacts/journey-living-ecosystem-feasibility-local-2.0-elastic-long-think1.5-careful-revision2.json) finished. [The slower Elastic run](../../prototype/artifacts/journey-living-ecosystem-feasibility-local-2.0-elastic-long-revision2.json) timed out at Glass cradles on visit nine with three rescues and 14 of 20 food.

The custom Godot 4.9 development build ran on a temporary copy, preserving the repository's Godot 4.7 Compatibility settings. Follow [the project testing rules](../../AGENTS.md). The offscreen driver used OpenGL on an Apple M3 Max. The headless journey fixture passed 24 checks. The temporary exported pack passed 264 checks, including the skeletal animation and shape data for 50 subjects, the organ library, 46 portraits, three habitat layers, live colony rendering, a capture, recovery and a GPU screenshot. The sandbox denied the OpenGL context and editor cache writes. The GPU checks and a clean headless import ran outside the sandbox.

The [motion check](../../prototype/tests/specimen_motion.gd) sampled all 398 actions and inspected two fixed-camera images per subject for visible changes. It also checked the response to flow, paused poses and reduced motion. The Blender source check reopened all 50 rigs and confirmed that the idle actions move their bones. The [native skinning diagnostic](offscreen-skinning.md) reproduced a blank bound mesh outside the game. The game’s own renderer passed.

[Journal verification](../../prototype/tests/journal_models.gd) opened all 44 films, cycled the available actions under the interactive lens and loaded the matching Light portraits. The earlier portrait fixture checked 138 front, side and reverse views. The [phage sequence](../../prototype/tests/phage_visuals.gd) passed 13 checks and the [home pond](../../prototype/tests/home_pond_visual.gd) passed 44 with live models, including capture during absorption. The [evolution fixture](../../prototype/tests/evolution_visuals.gd) passed 50 checks, including [Elastic Mother](Elastic.png) in the growth screen and the matching lineage in Light. Both turntable collections reopened with cameras, animated turns and packed image assets in all 47 scenes.

The [comparison fixture](../../prototype/tests/specimen_comparison.gd) checks the first rendered portrait, film pause and resume, arrow rotation, the capture pivot within 0.05 pixels, the habitat switch, tide reversal and Light fallback. The [gameplay recording](../../prototype/tests/journey_short.gd) uses two simulated gestures and tracks the same resident through to the pond. The [turntable](../../prototype/tests/specimen_reel.gd) uses the game's actual Journal viewport. The clips use 380 and 384 frames respectively with audio mixed from the game's own assets.

### Native water and release performance

With animated models enabled, the [C++ extension](../../native/water/README.md) reduced mean frame time from **8.03 to 7.39 ms** across two release runs per solver. That is a 7.9% reduction. A water update including its solver step took about **0.29 ms** at the median, down from **2.02 ms**. The solver runs every third simulation frame, so the saving across the whole scene is smaller. All 1,200 native 3D frames and all 1,200 GDScript 3D frames finished within the 16.67 ms budget for 60 fps.

The [benchmark](../../prototype/tests/frame_sample.gd) rendered [this crowded scene](Stress-native.png) on an Apple M3 Max at 1152 × 810, Full detail, OpenGL Compatibility. Each run kept 24 cells, 18 enemy bodies, 46 background specimens, 960 suspended particles and a closed eight-cell loop. The 3D runs used 12 live views. Each row covers 600 frame intervals and 200 water solves after 120 warmup frames. Durations are wall-clock milliseconds. The order of the two 3D solvers was reversed for the repeat.

| Release run | Mean | Median | 95th percentile | Worst | Frames over budget |
| --- | ---: | ---: | ---: | ---: | ---: |
| [3D, GDScript](../../prototype/artifacts/frame-sample-water-release-script.json) | 8.00 | 7.92 | 10.89 | 12.96 | 0 |
| [3D, C++](../../prototype/artifacts/frame-sample-water-release-native.json) | 7.44 | 7.27 | 9.70 | 11.48 | 0 |
| [3D, C++ repeat](../../prototype/artifacts/frame-sample-water-release-native-repeat.json) | 7.35 | 7.14 | 9.66 | 10.66 | 0 |
| [3D, GDScript repeat](../../prototype/artifacts/frame-sample-water-release-script-repeat.json) | 8.06 | 7.98 | 10.94 | 16.31 | 0 |
| [Original art, GDScript](../../prototype/artifacts/frame-sample-water-original-script.json) | 6.43 | 6.17 | 8.27 | 9.95 | 0 |
| [Original art, C++](../../prototype/artifacts/frame-sample-water-original-native.json) | 5.99 | 5.85 | 6.99 | 56.79 | 1 |
| [Original art, C++ repeat](../../prototype/artifacts/frame-sample-water-original-native-repeat.json) | 6.03 | 5.83 | 7.13 | 66.15 | 1 |

The original artwork had a recurring hitch. In a separate [native trace](../../prototype/artifacts/frame-sample-water-trace-native.json), 33.45 ms of a 39.76 ms frame elapsed between the pre-draw and post-draw signals. The water step took 0.31 ms. A [GDScript trace](../../prototype/artifacts/frame-sample-water-trace-script.json) had one 18.52 ms frame. The draw signals measure elapsed CPU time around rendering. They cannot distinguish a GPU stall from driver work or scheduling. The cause of the two longer frames remains open.

For comparison, the earlier editor binary at `b606e52f0` averaged [36.53 ms with GDScript](../../prototype/artifacts/frame-sample-motion-live-after.json) and [29.83 ms with C++](../../prototype/artifacts/frame-sample-water-editor-native.json) in 3D. The optimized engine accounts for much of the difference between these timings and the release table. The table isolates the solver change on the same release binary. The fixed 1/60 second simulation step controls workload. These short offscreen samples exclude display presentation and campaign transitions.

In the [paired release replay](../../prototype/tests/native_water.gd), three dish geometries and save restoration produced a maximum displacement difference of 0.000016 pixels and a maximum velocity difference of 0.000008 pixels per second over 170 solves. The 26 fluid checks passed on both paths. The [live amoeba test](../../prototype/tests/amoeba_motion.gd) passed 12 checks including pause, reduced motion, capture and recovery. The [native skeleton test](offscreen-skinning.md) also passed on this release engine.

The optional arm64 template was built from an archive of the local Godot 4.9 source at `a78b303bc2985a433d9667f50e4d44480b851f82`. The archive lacks Git metadata, so the reports show `unknown` for the engine hash. Build options were `target=template_release optimize=speed debug_symbols=no scu_build=yes lto=none vulkan=no metal=no opengl3=yes module_mono_enabled=no use_static_cpp=yes disable_path_overrides=no`. The last option allows the launcher to read the disposable imported project. The template reported both debug and editor flags as false.

Run this in an imported copy with an `artifacts/` directory. Replace `--require-native` with `--script-water` for the reference simulation, omit `--models` for the original art and add `--trace-frames` to record slow frames. The normal launcher default stays unchanged.

```sh
cd "${TEMP_GAME:?Set TEMP_GAME to the imported copy}"
GODOT_OFFSCREEN_RELEASE=1 /Users/marcovhv/projects/GIT/godot/bin/offscreen/godot \
  --quit-after 810 --fixed-fps 60 --script res://tests/frame_sample.gd \
  -- --specimens --fluid --play-size --capture --models --require-release --require-native
```

### Performance after profiling

The [crowded-scene benchmark](../../prototype/tests/frame_sample.gd) ran before and after optimization on the same Apple M3 Max and offscreen Godot 4.9 development build (`b606e52f0`, OpenGL Compatibility). Each run used Full detail at 1152 × 810 with 120 warmup frames and 600 measured frames. The 1/60 second simulation step fixes the workload. The table shows elapsed milliseconds per frame. Lower is better.

| Scene | Median | 95th percentile | 99th percentile | Worst frame |
| --- | ---: | ---: | ---: | ---: |
| [Original art, before](../../prototype/artifacts/frame-sample-motion-original-before.json) | 47.43 | 82.79 | 86.38 | 128.03 |
| [Original art, after](../../prototype/artifacts/frame-sample-motion-original-after.json) | 26.62 | 46.01 | 49.65 | 69.09 |
| [Animated rigs, before](../../prototype/artifacts/frame-sample-motion-live-before.json) | 52.52 | 88.14 | 94.35 | 126.24 |
| [Animated rigs, after](../../prototype/artifacts/frame-sample-motion-live-after.json) | 31.80 | 51.92 | 64.83 | 145.03 |

Compare frame 60 [before](Stress-before.png) and [after](Stress-after.png). The scene held a closed eight-cell loop with 24 cells, 18 enemy bodies including two reaching amoebas, 46 background organisms and 960 suspended particles. Both animated runs used 12 live views. The test advances water, enemy motion and board positions directly while rendering the full preview. It does not simulate a complete campaign or measure release hardware.

The median time for each component in the animated runs was measured separately. Every third simulation step includes the 20 Hz fluid solve. Those 200 frames have their own timings because the overall median hides their cost. Component medians come from different sets of frames and should not be added together.

| CPU work | Before | After |
| --- | ---: | ---: |
| Cell movement and collision checks | 12.83 ms | 2.00 ms |
| Water updates including a solver step | 35.58 ms | 20.30 ms |
| Visual update before drawing | 23.73 ms | 13.83 ms |

- [Moving cells](../../prototype/scripts/board.gd) cache which bonds are close enough to cross. They still check actual intersections, cell spacing, triangle winding and clearance from Mother. The cache refreshes as the endpoints move and after a layout change. In a side-by-side run of 540 steps, all cell positions and velocities matched, including after rotating the restored layouts.
- [Water](../../prototype/scripts/fluid_field.gd) reuses the fixed grid boundaries and counts of neighboring wet cells. All nine pressure passes remain. The solver ignores the far end of a wake beyond 420 pixels, where its contribution is under a trillionth of a pixel per second per step for the current game forces. A comparison with 22 moving sources over 126 solver updates found no difference in velocity or transported offsets.
- [Suspended particles](../../prototype/scripts/water_tracers.gd) sample the flow in three alternating groups. The [vertex shader](../../prototype/shaders/water_tracers.gdshader) advances each grain between samples. Full detail keeps all 960 grains. Individual decorative paths can differ slightly. [Pixel tests](../../prototype/tests/pond_motion.gd) verify all three groups, and [fluid tests](../../prototype/tests/fluid_dynamics.gd) check pause, reduced motion and restart.
- [Cell appearance](../../prototype/scripts/microscope.gd) updates the growth parameters when anatomy changes. [Evolution checks](../../prototype/tests/evolution_visuals.gd) cover intermediate growth, completed upgrades, injuries and inspection.

The median frame time fell by 39.4% with the animated models and 43.9% with the original artwork. The animated scene spent about 5.2 ms longer per frame at the median than the original art after the changes. Both improvements came without reducing detail or the number of 3D views.

In these earlier development runs, water was the biggest recurring spike. A solver update alone exceeded the 16.7 ms frame budget for 60 fps. Every measured frame took more than 20 ms. The release comparison above isolates the subsequent change to C++.

The 95th and 99th percentiles improved, but the worst animated frame rose from 126 to 145 ms. The earlier extreme stalls did not recur at the same scale in the new baseline. Their cause is still unknown. The 3D setting remains optional.

Five focused fixtures passed 146 checks in total. These cover [node drift](../../prototype/tests/node_drift.gd) (47), fluid dynamics (26), pond pixels (11), evolution visuals (50) and [live amoeba motion](../../prototype/tests/amoeba_motion.gd) (12). The amoeba fixture now initializes the HUD before its first manually rendered frame and checks that pausing freezes the shader offsets along with the grains.

To repeat a run, set `TEMP_GAME` to an imported, disposable copy of the prototype following [the project testing instructions](../../AGENTS.md). Omit `--models` for the original art. The optional screenshot is taken at frame 60 during warmup. The results are written under the copy’s `artifacts/` directory.

```sh
/Users/marcovhv/projects/GIT/godot/bin/offscreen/godot \
  --path "${TEMP_GAME:?Set TEMP_GAME to the imported copy}" \
  --quit-after 810 --fixed-fps 60 --script res://tests/frame_sample.gd \
  -- --specimens --fluid --play-size --capture --models --script-water
```

### Earlier collection measurements

On the M3 Max with the custom 4.9 development build, the same 1152 × 810 scene ran at Full detail before and after adding skeletal animation. Each run used 120 warmup frames, 600 measured frames and a fixed simulation step of 1/60 second. Frame times below use elapsed wall time. The test held an eight-cell loop closed with 24 cells, 18 enemy bodies, moving water and 46 background organisms. Seven models shared their views across matching bodies. Mother, Copper and three Shellbacks used individual views.

| Art | 3D views | Median | 95th percentile | 99th percentile |
| --- | ---: | ---: | ---: | ---: |
| [Earlier original art](../../prototype/artifacts/frame-sample-collection-original.json) | 0 | 47.34 ms | 82.80 ms | 84.54 ms |
| [Before skeletal animation](../../prototype/artifacts/frame-sample-collection-3d.json) | 12 | 50.71 ms | 85.65 ms | 89.21 ms |
| [Original art, first rigged build](../../prototype/artifacts/frame-sample-rigged-control.json) | 0 | 47.96 ms | 141.73 ms | 360.51 ms |
| [Animated rigs](../../prototype/artifacts/frame-sample-rigged.json) | 12 | 54.82 ms | 293.83 ms | 640.32 ms |

The first rigged run took 6.86 ms more per frame at the median than the original art in the same build. Both had severe stalls, with larger spikes in the rigged run. All 600 measured frames in each run exceeded 20 ms. These are single offscreen development runs, so the size and cause of the spikes remain uncertain. The original art was the default for those builds. The release comparison above uses the current fixture. The earlier results below used a different engine and renderer setup.

### Earlier performance sample

Godot 4.7.2, Apple M3 Max, 1152 × 810, Full detail. The scene had a closed eight-cell loop, eight recovering cells, two reaching amoebas and 18 enemy bodies. Each run used 120 warmup frames and 600 measured frames. These measurements predate the final profile shading and exclude the campaign backgrounds.

| Scene | Median | 95th percentile | 99th percentile |
| --- | ---: | ---: | ---: |
| [Original art](../../prototype/artifacts/frame-sample-specimens-original.json) | 33.48 ms | 41.99 ms | 80.57 ms |
| [Live Mother and Copper](../../prototype/artifacts/frame-sample-specimens-3d.json) | 33.70 ms | 49.12 ms | 76.02 ms |

Both exceeded the 16.7 ms budget for 60 fps in this stress case. One run per configuration cannot establish a general performance cost. Lower-end hardware, other operating systems, full residency profiling and human readability tests remain open. The five-cell incentive still needs playtest evidence. The match cut, rewind practice and membrane shelter are exploratory ideas in the original review. The postcard experiment is playable. No signed installers were built or published.
