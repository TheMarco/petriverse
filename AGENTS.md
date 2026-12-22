# Godot testing

**Never interrupt the user's desktop when testing Godot.** Always use the
custom offscreen executable for automated tests, screenshots, gameplay
verification and imports.

`/Users/marcovhv/projects/GIT/godot/bin/offscreen/godot`

- For visual tests, screenshots and gameplay verification, run this executable
  without `--headless`. It renders offscreen automatically with full GPU support.
- For logic-only tests and imports, add `--headless`.
- For screenshots, wait for `await RenderingServer.frame_post_draw` before
  calling `get_viewport().get_texture().get_image()`.
- Set a finite `--quit-after` frame limit on every automated invocation. Allow
  enough frames for the test to finish and verify that it reached completion.
- If the sandbox blocks GPU access, request permission to run the same
  offscreen executable outside the sandbox.
- Never launch a visible Godot window, even if the offscreen executable is
  missing or a test fails. Report the blocker if offscreen testing cannot run.
- This executable is a custom Godot 4.9 development build. Preserve the
  project's existing engine compatibility and avoid automatic migrations.
- For release benchmarks only, set `GODOT_OFFSCREEN_RELEASE=1` for that
  invocation of the same launcher. Use an imported, disposable project copy.
  Leave this variable unset for imports and normal testing. If the optional
  release executable is missing, report it and keep the offscreen guard.
