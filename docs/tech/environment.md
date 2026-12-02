# Dev Environment & Toolchain (verified 2026-11-30)

This is the dev machine: CachyOS / Arch Linux, kernel 7.3.0-4-cachyos, on a Wayland session
with XWayland at `DISPLAY=:0`. The build runs inside a sandbox, and only the project
directory persists. This is a rolling-release system and versions drift. If anything
behaves oddly, re-verify with the commands shown.

## Verified present
| Tool | Version / location | Used for |
|---|---|---|
| Godot | 4.7.2.stable.arch_linux (`godot`) | everything; the CLI is the whole workflow |
| Godot export templates | `~/.local/share/godot/export_templates/4.7.2.stable/` (includes `linux_release.x86_64`) | Linux export |
| Python | 3.14.8 (`python3`), stdlib only; **numpy not installed** | `tools/gen_audio.py`, WAV analysis |
| ImageMagick | 7.1.2-35 (`magick`) | contact sheets |
| ffmpeg | n9.0.2 | optional audio inspection |
| rsvg-convert | 2.63.4 | unused unless an SVG is needed |
| git | 2.56.0 | version control (repo exists with no commits; Phase 0 makes the first) |
| curl | 8.23.0 | font download; Google Fonts raw URLs answered HTTP 200 on 2026-11-30 |
| bsdtar | 3.8.11 | only if templates must be reinstalled |
| CPU | 14 threads | |

Measured: a naive GDScript 8×8 DCT codec (quantize, inverse) on a 96×64 luma frame plus
two 48×32 chroma planes took **12.6 ms per frame** (`.orch/codec-model/gdscript_bench.gd`).
That's why `CodecFeed` encodes only the dirty region.

Windowed capture: verified with a test project on 2026-11-30. `get_viewport().get_texture()
.get_image()` after 30 `_process` frames returns correct pixels with **Forward+** or
**Mobile**, under both `--display-driver x11` and `wayland`. With **gl_compatibility**, the
image was fully transparent, and the Wayland run hung until killed. So use Forward+.

## Gaps
- numpy isn't available, and Arch Python is externally managed. Keep Python tools to the
  stdlib (`wave`, `struct`, `math`, `random`). Don't pip install.
- Anything needing root is asked of the owner as `sudo pacman -Syu <pkg>`. Never run it. No
  root-only gaps exist for this project.

## Godot CLI gotchas
These are carried over from the owner's pinball and roomba2 projects, plus what was found
here.
1. **Import cache:** after creating the project or adding/changing any asset, run
   `godot --headless --import` before headless tests or captures. `check.sh` does this.
2. **Custom CLI args** go after a `--` separator: `godot -- --capture --out x.png`. Read them
   in-engine with `OS.get_cmdline_user_args()`.
3. **Silent runs, always:** pass `--audio-driver Dummy` to every Godot invocation, headless
   or windowed, including the exported binary.
4. **`--headless` can't render.** Use it for imports, logic tests and bot runs. Captures need
   a normal windowed run, which opens a window for a few seconds and exits by itself.
5. **Capture timing:** in `-s` SceneTree scripts run windowed, `await process_frame` inside
   `_initialize()` hung on this machine, and `await RenderingServer.frame_post_draw` never
   resolved (both seen with gl_compatibility; neither was retried under Forward+). Capture from a node's `_process` after N frames (count frames,
   then read the viewport texture). That's the pattern `DebugCapture` uses. The verdict sheet
   tool builds its image on the CPU (`Image.blit_rect`) and doesn't need rendering at all,
   so it may run `--headless`.
6. **Renderer:** Forward+ only on desktop (see above). Don't switch to Compatibility. The Web
   export uses Compatibility through the `rendering_method.web` override.
7. **The editor is never required.** `project.godot` and `.tscn` files are written by hand.
   `--headless --import` generates `.godot/`.
8. **Autoloads in `-s` scripts:** a script run with `-s` compiles before autoloads exist, so
   anything it preloads must not name an autoload. Shared helpers (`CliArgs`) are plain
   `class_name` classes.
9. **`_initialize()` runs before autoloads join the tree.** The test runner awaits one
   `process_frame` first (headless; this works).
10. **GDScript lambdas capture locals by value.** Counters updated inside a lambda must live
    in an Array or Dictionary.
11. **Freed objects and typed code:** passing a freed object to a typed parameter logs an
    error, which the test runner counts as a failure. Check `is_instance_valid` first.
12. **Non-resource files in exports:** `data/floors/*.json` must be listed in the export
    preset's `include_filter`, or the exported game can't load floors.
13. **Export:** `godot --headless --export-release "Linux" export/linux/lossy.x86_64`.
    Smoke test: `export/linux/lossy.x86_64 --audio-driver Dummy --quit-after 600`. It must
    exit 0, with no `SCRIPT ERROR` / `ERROR:` lines.
14. **`JSON.parse_string` logs an engine error on bad input**, which fails the test run.
    Use `JSON.new().parse(text)` and check the returned code instead.
15. **Keep `.orch/` out of the import scan:** it holds a `.gdignore`, so captures there
    aren't imported as assets.
16. **Audio playing at exit leaks:** quitting while an `AudioStreamPlayer` is playing logs
    `ERROR: n resources still in use at exit`, which fails the export smoke test's no-`ERROR:`
    check. `Sfx._exit_tree` stops every player and waits 100 ms for the mixer to drop its
    playbacks before freeing them.
17. **Freed nodes in deferred lambdas:** a lambda that captured a node later freed logs
    `Lambda capture at index 0 was freed`. Capture a `WeakRef` (see `UiStyle.focus_deferred`).

## External fetches
- Fonts from the Google Fonts GitHub repo via curl, vendored with their OFL licences:
  `https://raw.githubusercontent.com/google/fonts/main/ofl/vt323/{VT323-Regular.ttf,OFL.txt}`
  and `https://raw.githubusercontent.com/google/fonts/main/ofl/spacemono/{SpaceMono-Regular.ttf,SpaceMono-Bold.ttf,OFL.txt}`.
- Nothing else: no third-party assets, addons or plugins. Export templates are already
  installed.
18. **Web export:** `godot --headless --audio-driver Dummy --export-release "Web" export/web/index.html`.
    The preset uses the no-threads template (`variant/thread_support=false`), because GitHub
    Pages can't send the COOP/COEP headers a threaded build needs. To test silently, serve a
    copy whose `index.html` has `"args":["--audio-driver","Dummy"]` in `GODOT_CONFIG`; the
    dummy driver logs harmless "doesn't support sample playback" warnings. Verified
    2026-12-01 in headless Chromium (WebGL 2.0): title and Lobby render, the codec detects.
19. **Deploy:** `.github/workflows/deploy-web.yml` runs on every push to `master` (and by
    hand via `workflow_dispatch`): it downloads Godot and the export templates (checksummed,
    cached per version), runs `./check.sh`, exports the "Web" preset and deploys it to
    GitHub Pages at https://robosnake92.github.io/Lossy/. A failing check blocks the deploy.
    When upgrading Godot, bump `GODOT_VERSION` in the workflow too.
