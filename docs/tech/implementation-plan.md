# Implementation Plan: Lossy (working title)

Phased build order for autonomous implementation, from bootstrap to a complete,
playable game with a Linux release export. There's no owner playtest gate. Every phase
ends in criteria Claude checks alone.

Each phase has acceptance criteria, and a phase is done when they pass. Don't start a phase
until the previous one is done, because later phases assume the earlier systems can be
trusted. Commit at least once per completed phase (single-line subject, no trailer).

Read first: `CLAUDE.md` → `idea.md` → `docs/design/game-design.md` →
`docs/design/content-catalog.md` → `docs/design/levels.md` → `docs/design/art-direction.md`
→ `docs/tech/architecture.md` → `docs/tech/environment.md` → this file.

---

## Phase 0: Bootstrap, movement and verification harness
- Verify the toolchain per `environment.md` (`godot --version`, templates directory).
- The repo already exists with no commits, and `.gitignore` is already written (it ignores
  `.godot/`, `idea.md`, `.orch/` and `export/`). Keep `*.import` files tracked.
- Hand-write `project.godot`: name "Lossy", Forward+, 1280×720, stretch `canvas_items` /
  `keep`, physics 60 ticks, main scene `scenes/main.tscn`, autoloads (`GameFlow`, `Sfx`,
  `DebugCapture`). Add every input action from the GDD controls table with keyboard and
  gamepad events.
- Folder layout per `architecture.md`. Vendor fonts and OFL licences (URLs in
  `environment.md`).
- `Balance` (`scripts/defs/balance.gd`) and `data/balance.tres` with every GDD tunable.
- `Surfaces`, `FloorGrid`, `FloorLoader` and `FloorDef`. Create the test floor
  `data/floors/floor_00_test.json` (a test-only fixture, see the catalog): 16×10, one
  camera, every surface, one `L`, one `J` linked to the camera, one `E`, and one guard
  waypoint loop. Later phases' tests reuse it.
- `FloorSim` with movement only (stand/crouch sizes and speeds, wall collision, the
  can't-stand-up rule) and `SimInput`.
- `floor_scene.gd` and `world_view.gd`: draw tiles per raster pixel from `Surfaces`, the
  camera rect outline and block lines, and the player. The keyboard drives it.
- `tests/run_all.gd` with `ErrorCollector`, and `tests/test_case.gd`. Tests:
  - `test_surfaces.gd`: catalog colours and Y values; the twin bounds hold.
  - `test_loader.gd`: `floor_00_test` loads with no errors. Malformed JSON cases (missing
    `S`, `J` without a junction entry, rect out of bounds) each produce an error.
  - `test_movement.gd`:
    - 1 s of right input moves 96 ± 0.5 px.
    - Crouch moves 40 ± 0.5 px.
    - A wall stops the player flush against it.
    - The player can't stand up under a 1-tile gap that's too small (crouch released,
      still crouched).
    - A 600-tick input script gives the identical final position on two runs.
- `./check.sh` per `architecture.md`. Verify that it fails: temporarily add a test with
  `check(false)` and a script with a parse error, and confirm a non-zero exit each time.
  Then remove both.
- `DebugCapture` autoload and `CliArgs`. `tools/contact_sheet.sh`.
- Initial commit.

**Accept:**
- `./check.sh` exits 0, and the deliberate-failure checks above exit non-zero.
- `godot --audio-driver Dummy -- --capture --floor floor_00_test --out .orch/shots/p0_graybox.png`
  writes a PNG. Claude views it with Read and confirms the following are visible:
  - every surface's pattern;
  - the camera rect outline in `cam_a` colour;
  - faint 32 px block lines offset per the rect;
  - the orange player square.
- `git log` shows the initial commit.

## Phase 1: Codec, detection and the verdict matrix (riskiest unknown)
- `Codec`: YCbCr (BT.601 full), the IJG tables and quality scaling, the separable DCT/IDCT,
  quantize/dequantize, chroma box-subsample and nearest upsample, residual encode, and intra
  encode.
- `Rasterizer` and `CodecFeed` per `architecture.md` (dirty-region residual, block scores,
  V, display RGB).
- `FloorSim`: detection at `detect_hz`, per-camera seen state and continuous-seen timers,
  the alarm (fill, drain delay, drain, fail at max), alerts with `alert_point`, and the
  `SEEN_TICK`, `ALERT` and `FAILED(alarm)` events.
- Tests:
  - `test_codec.gd`:
    - Round trip at q 100 on the test floor's raster: max abs RGB error ≤ 3 without chroma
      subsampling (4:4:4); at 4:2:0 the terrazzo noise's chroma loss allows ≤ 5.
    - At q 10, mean abs error > 2. A random 8×8 block's DCT→IDCT without quantization
      matches within 1e-3.
    - The quant table at q 50 equals the base table. At q 100, all entries are 1. At q 1,
      all are ≤ 255.
    - A zero residual gives V = 0 exactly.
  - `test_brief_cases.gd`: the vetting brief's checks. The patch is a 4×4 raster px square
    centred in one luma block (offset 2-5 inside the block, so it also lies inside one
    chroma macroblock):
    - On `surf_rug_olive` at q 15, and on `surf_rug_grey` at q 10 (luma-matched,
      hue-different), it scores < 0.25 × threshold.
    - On `surf_concrete` at q 15 (luma-mismatched), it's SEEN.
    - Alignment matters: on `surf_concrete` at q 15, the patch's score centred in a block
      differs from its score centred on a 4-block corner by ≥ 25%. Record which is lower;
      the model predicts the corner (8.4 vs 17.2, R3).
    - (The model also shows a 4×4 grey patch at q 15 flush in a block's top-left corner
      scoring 5.2, which is why the position is pinned.)
  - `test_verdict_matrix.gd`: all rows M1-M10 from the GDD. Mandatory rows must pass as
    written. Non-mandatory rows assert the values recorded in the GDD after tuning.
  - `test_monotone.gd`: on 50 seeded random backgrounds × 3 qualities, scaling the
    residual's contrast (player colour lerped from background toward `player_rgb` at
    t = 0.25, 0.5, 1.0) never lowers the score by more than 0.5 (quantization tolerance).
    That's the anti-arbitrariness check.
  - `test_alarm.gd`:
    - One camera seeing continuously fails the floor at t = 5.0 s ± 1 detection tick.
    - Two cameras fail at 2.5 s.
    - Seen 2 s then unseen: the alarm holds for 1.5 s, then drains to 0 by
      2 + 1.5 + 40/8 = 8.5 s ± 0.1.
    - An alert fires at 0.5 s of continuous sight, and then every 2.0 s.
- `bench_codec.gd` meets the performance budget in `architecture.md`. Record the numbers in
  the architecture doc.
- `verdict_sheet.gd` writes `.orch/shots/p1_verdict.png`.
- Tuning: adjust `chroma_weight`, `detect_threshold` and `detect_threshold_diagnostic` (then the fallbacks in the GDD order)
  until the matrix passes. Record each change and the measured matrix in the GDD balance
  notes. If a non-mandatory rule fails, apply the pre-approved floor fallback in
  `levels.md` and update the docs in the same commit.

**Accept:**
- `./check.sh` exits 0 with all of the tests above.
- `bench_codec.gd` output is within budget, and the numbers are recorded in `architecture.md`.
- Claude views `p1_verdict.png` with Read and confirms the following:
  - In every HIDDEN case, the block score is below the threshold. Any change that survives
    shows as amber ("noise, ignored") on the monitor; it need not be zero.
  - In every SEEN case, the player's blocks visibly differ.
  - The labels match the test verdicts.
- The measured matrix is written in the GDD balance notes.

## Phase 2: Readability: monitors, overlay, crouch and hiding spots
- `MonitorPanel`:
  - The feed texture from `display_rgb` (nearest, 3×), updated at `detect_hz`.
  - The bezel in the ID colour, and the label `CAM-A Q45`.
  - The signal bar with its threshold mark and alert pip.
  - The verdict overlay (red fill, amber hatch, green outline).
  - `monitor.gdshader` (scanlines and vignette only).
- World floor overlay mirrors the block verdict tints. Macroblock lines show when the overlay
  is on. The `toggle_overlay` action works.
- HUD: alarm bar, floor name, timer, hint strip. The HUD chevron turns red while seen.
- Hiding spots (`prop_locker`): enter, exit, hidden state (not rasterized, not catchable,
  can't move), and the exit-delay rule. Crouch was already done in Phase 0. Verify it
  through detection.
- Fail-freeze frame data (the last frame plus the max block) is kept in the sim's `FAILED`
  event for the result screen in Phase 3.
- Tests:
  - `test_monitor_truth.gd`: after each of 20 scripted positions on `floor_00_test`:
    - The `Image` that `MonitorPanel` last uploaded equals `CodecFeed.display_rgb` byte
      for byte (before the shader). Compare the uploaded `Image` and not
      `texture.get_image()`, because the headless renderer is a dummy.
    - The overlay's red/amber/green block set equals the classification of
      `block_scores` / threshold.
  - `test_hiding.gd`:
    - Hidden gives V = 0 on every camera.
    - Movement input is ignored while hidden.
    - Exit returns the player to the entry tile.
    - Entering is impossible from outside `interact_range`.
  - `test_overlay_toggle.gd`: the toggle flips the setting, and the default comes from
    settings.

**Accept:**
- `./check.sh` exits 0.
- Captures viewed with Read:
  - `p2_seen.png`: player standing on concrete in view. The monitor shows the red-tinted
    block, the signal bar is over the mark, and the chevron is red.
  - `p2_hidden.png`: player crouched on the grey rug. The monitor shows no player and green
    outlines on the covered blocks, and the bar is low.
  - `p2_overlay_off.png`: same as the hidden shot, without the tints.
  - `p2_locker.png`: player hidden in a locker.

  For each one, Claude writes one sentence in `idea.md` confirming what's visible. If a
  capture can't explain the verdict (for example, a red block with no visible change on
  the monitor), that's a defect to fix before moving on.

## Phase 3: Threats and floor flow: sabotage, guards, exit, fail and restart
- Junction boxes:
  - The hold-to-sabotage progress ring.
  - Diagnostic mode (quality 100, `DIAG` label, background rebuilt on enter and leave).
  - Completion lowers quality by `sabotage_step` down to `quality_min`.
  - A spent box draws dark.
- Guards:
  - Patrol on tile paths.
  - Alert response by the nearest guard (by path length) at `guard_alert_speed`.
  - Investigate, return, resume.
  - Catch on overlap when the player isn't hidden.
  - Routes drawn dotted. The "!" while responding.
- Exit clears the floor. Fails: alarm and caught. `restart` builds a fresh sim.
- Result screen:
  - Clear: time and peak alarm, with Next / Retry / Floor select.
  - Fail: the headline, the frozen monitor frame with the outlined block, Retry / Floor
    select.
- Pause menu (Resume, Restart, Settings, Floor select, Quit to title).
- Author `floor_04_archive` as the **proving case**: full layout per `levels.md`, with
  guard, lockers and two cameras.
- Tests:
  - `test_sabotage.gd`:
    - A 2.0 s hold completes. q 95 → 65 → 35 over two boxes, and the floor holds at 5.
    - Releasing at 1.9 s resets progress and restores quality.
    - Diagnostic mode makes row M10 true in-sim.
    - A spent box ignores interaction.
  - `test_guards.gd`:
    - A patrol loop returns to its start within 1 tick of the computed period.
    - An alert sends the nearest guard. It arrives, waits 3.0 s ± 1 tick, then resumes.
    - Overlap catches a visible player and doesn't catch a hidden one.
  - `test_flow.gd`:
    - Exit gives `CLEARED`.
    - Restart resets every field (alarm 0, boxes unspent, guards at start) in < 300 ms.
    - `step()` after an outcome is a no-op.

**Accept:**
- `./check.sh` exits 0.
- A scripted run of `floor_04_archive` (temporary route in the test) clears it.
- Captures viewed with Read: `p3_sabotage.png` (ring half full, `DIAG` label, sharp
  monitor), `p3_guard_respond.png` (guard with "!" walking toward the alert block),
  `p3_fail_alarm.png` (result screen with the frozen frame and the outlined block) and
  `p3_clear.png`.

## Phase 4: Content: 8 floors, menus, persistence, audio
- Author all 8 floors per `levels.md`, `floor_01_lobby` through `floor_08_uplink`, with
  `floor_04_archive` already done as the proving case.
  Each one includes a `solver_route`.
- Hint strings in `data/strings.gd`.
- Title screen with the codec-rendered logo, floor select (linear unlock), settings
  (overlay default, master volume, fullscreen), and the end card after `floor_08_uplink`.
- `GameFlow` persistence (progress and settings).
- `tools/gen_audio.py` generates every sound in the catalog. `Sfx` plays cues from
  `SimEvent`s. Music bus loop.
- Tests:
  - `test_floors_static.gd`: every catalog floor loads with zero loader errors, and the
    static **Must** rules in `levels.md` hold (counts per the continuity checklist).
  - `test_progress.gd`: clearing floor N unlocks N+1. Progress and settings round-trip
    through `user://test_*.cfg`.
  - `test_audio_files.gd`, which reads the WAVs as bytes:
    - Every catalog sound exists as a 44.1 kHz 16-bit mono WAV.
    - Peak ≤ -1 dBFS, and RMS is within ±4 dB of its art-direction target where one is
      given.
    - Looping sounds have a seam jump (|last sample - first sample|) ≤ 2% of full scale.
  - `test_strings.gd`: every hint ≤ 70 characters, and every floor has hint lines.
- No sound is played during verification. Audio is checked from the files only.

**Accept:**
- `./check.sh` exits 0.
- Every floor's solver route clears it in a headless `SimRunner` run (a preview of Phase 5,
  printed to the log).
- Captures viewed with Read, then combined with `tools/contact_sheet.sh` into
  `.orch/shots/p4_floors.png`:
  - `p4_title.png`: the codec logo is legible, and the macroblocks are visible.
  - `p4_select.png`.
  - `p4_settings.png`.
  - One mid-route capture per floor: `p4_floor_01.png` … `p4_floor_08.png`.

## Phase 5: Proof, polish and Linux export
- `solver_bot.gd`, `straight_bot.gd`, `softlock_search.gd` and `sim_runner.gd` per
  `architecture.md`.
- `tests/test_slow_bots.gd`. For all 8 floors:
  - **Solver:** `CLEARED`, with time inside the `levels.md` window and peak alarm < 90.
  - **Straight-line bot:** `FAILED_ALARM` or `FAILED_CAUGHT` within 120 s on floors 2-8.
    Either outcome is accepted on floor 1.
  - `floor_05_server`: the solver route with its sabotage steps removed must fail.
  - Determinism: the solver run on `floor_08_uplink`, repeated, gives identical time and
    peak alarm.
- `tests/test_slow_softlock.gd`: `SoftlockSearch.check` returns no problems on every floor.
  The 200-random-walk dynamic check passes on every floor.
- Polish, limited to what the docs specify:
  - The alert tear.
  - The alarm pulse above 75.
  - Menu sounds.
  - The colour-blind overlay patterns, verified in captures.
  - Full-game timing: the sum of solver times recorded in `idea.md`.
- `export_presets.cfg` "Linux" preset: x86_64, release, embedded PCK,
  `include_filter="data/floors/*.json"`, and the output `export/linux/lossy.x86_64`.
- Export with `godot --headless --export-release "Linux" export/linux/lossy.x86_64`.
- Exported-build smoke tests:
  1. `export/linux/lossy.x86_64 --audio-driver Dummy --quit-after 600`.
  2. `export/linux/lossy.x86_64 --audio-driver Dummy -- --capture --floor floor_08_uplink --bot solver --at 20 --out "$PWD/.orch/shots/p5_export.png"`.
     The path must be absolute, because `res://` is read-only in an export.
     This proves the exported build loads floor JSON and runs the codec.

**Accept:**
- `./check.sh --slow` exits 0. The per-floor bot lines (outcome, time, peak) are copied into
  `idea.md`.
- `export/linux/lossy.x86_64` exists. Smoke test 1 exits 0, and its output contains no
  `SCRIPT ERROR` / `ERROR:` lines. Smoke test 2 writes a PNG that Claude views with Read: the
  floor and monitors are visible, not blank.
- `p5_final_sheet.png` is a contact sheet of the title, one floor, the fail screen, the clear
  screen and the end card, viewed with Read.
- `idea.md` status is "Complete". The final commit is made.

---

## Risk register
1. **Codec rules don't hold or read as arbitrary.** Retired in Phase 1 (verdict matrix,
   monotonicity test) and Phase 2 (monitor truth test, captures). Levers, in order:
   `chroma_weight`, then `detect_threshold`, then `chroma_subsample` 4, then cut a
   non-mandatory rule and use its floor fallback.
2. **GDScript codec too slow.** Phase 1 benchmark. Levers: dirty-region encoding (already
   the design), a factorized DCT, `detect_hz` 5.
3. **Floors don't fit 2-3 minutes, or are trivially easy.** Phase 5 bot windows, plus the
   straight-line bot must lose. Levers: per-floor camera quality, then alarm rates.
4. **Soft-locks:** hiding-spot exits blocked, unreachable boxes. Phase 5 search plus the
   exit-delay rule.
5. **Capture pipeline breaks.** It's verified only with Forward+. Phase 0 proves it on the
   graybox. If it breaks, try `--display-driver x11` then `wayland`, and log it in
   `environment.md`.
6. **Export misses JSON floors.** Phase 5 smoke test 2 catches it. The lever is the
   `include_filter`.

## Decisions reserved for the owner
- **Final title.** [Build as "Lossy" everywhere; the title string lives in `data/strings.gd`
  and `project.godot` only.]
- **Licence for the project's own code.** [No LICENSE file. Fonts keep their OFL files.]
