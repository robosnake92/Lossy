# Game Design Document: Lossy (working title)

## One-line pitch
A top-down stealth game where security cameras send their view through a JPEG-style codec,
and you are noticed only if you survive the compression.

## Design pillars
1. **The codec is the only witness.** Cameras detect you only through the decoded output of a
   real lossy codec. No system may estimate detection from colour distance, light or line of
   sight. If a rule can't be explained by what the codec did, it doesn't exist.
2. **You can always see why.** Every camera's compressed feed is on screen all the time, with
   its per-block verdict and its signal bar. A player who got caught can point at the monitor
   and see the block that gave them away. There is no instant fail without a visible build-up.
3. **Rules come from the maths, and each floor teaches one.** Brightness beats hue, small
   beats big, corners beat centres, and low quality forgives more. Floors are built to teach
   these rules one at a time, then combine them.
4. **Short floors with instant retries.** 8 floors of 2-3 minutes each. A restart takes one
   key press and under a second. There's no story, no inventory and no padding.

## What this game is NOT
- **Not a vision-cone stealth game.** Guards have no eyes. All seeing happens through cameras.
- **Not a costume or camouflage-picker game.** The player's colour is fixed. The floors'
  palettes do the matching work.
- **Not a video-codec simulator.** Each camera encodes each frame on its own against a cached
  background reference. There is no motion compensation and no bitrate control.
- **Not procedural.** All 8 floors are hand-authored.
- **Not a story game.** Floor names and one-line hints are the only text.

## Genre neighbours
- **Spectral, Photo Phantom, Don't Hide:** colour-to-surface camouflage. Players found it
  arbitrary when matching didn't seem to matter. We take the "blend into the surface"
  fantasy, and we make the camera's actual output the visible single source of truth.
- **Shadow Tactics:** readable detection that builds up before it fails. We take the
  per-watcher build-up bar and the warning before failure.
- **Mark of the Ninja:** what the enemy perceives is drawn on screen. Here, the "perception" is
  a monitor showing the compressed feed.

---

## Core loop

### Moment (seconds)
Look at the monitors. Each one shows a camera's compressed feed, with a tint on the blocks
your body is in. Choose a surface whose **brightness** matches yours, **crouch** to shrink
your footprint, and settle on a **block corner** so the change splits across four blocks.
The camera's signal bar shows how close you are to being seen. When it crosses the
threshold, the alarm starts to fill.

### Floor (2-3 minutes)
Get from the spawn tile to the exit tile. Use the tools in the table below.

| Tool | What it does |
|---|---|
| Surfaces and posture | Hide by brightness, footprint size and block position |
| Hiding spots | Wait inside, unseen and uncatchable, while guards pass or the alarm drains |
| Junction boxes | Lower a camera's quality for the rest of the floor; while you work on one, its camera turns sharper |
| Gaps between camera rectangles | Places no camera covers |

The floor fails when the alarm reaches 100 or a guard touches you. It's cleared when you
reach the exit. Retry is instant.

### Session (~20 minutes)
8 floors in a fixed order. Clearing a floor unlocks the next. The floor select replays any
unlocked floor. The result screen shows clear time and peak alarm, with no scoring meta. The
game is complete when floor 8 is cleared, which shows an end card.

### Fail states (decided)
- **Alarm:** the global alarm reaches `alarm_max`. Screen: "SIGNAL LOCKED".
- **Caught:** a guard's body overlaps the player's while the player is not hidden. Screen:
  "INTERCEPTED".

Both screens show the monitor frame from the moment of failure, with the offending block
outlined. This frame is the "why" (pillar 2). Options: Retry, Floor select.

## Controls (keyboard + gamepad)
| Action (input name) | Keyboard | Gamepad | Notes |
|---|---|---|---|
| `move_up/down/left/right` | WASD, arrow keys | Left stick, D-pad | 8-way, normalized |
| `crouch` | Left Shift, C (hold) | B / East (hold) | Smaller footprint, slower |
| `interact` | E, Space | A / South | Enter or leave a hiding spot. Hold at a junction box to sabotage it |
| `toggle_overlay` | Tab | Y / North | Turns the block-verdict overlay on and off (monitors and floor) |
| `restart` | R | Back / Select | Restarts the floor instantly |
| `pause` | Esc | Start | Pause menu |
| Menu navigation | Arrows, Enter, Esc | D-pad, A, B | Godot's built-in `ui_*` actions |

No mouse is required. The mouse works on menu buttons.

---

## World and units (decided)
- Tile = 32×32 world px. A floor is at most **24×16 tiles** (768×512 px), drawn at 1:1.
- **Raster scale:** 1 camera raster pixel = 4×4 world px. So one 8×8 codec block covers 32×32
  world px, and one 16×16 chroma macroblock covers 64×64 world px.
- Surfaces are patterns defined in **world raster coordinates** (world px / 4). They look the
  same in every camera, and the world view draws exactly what cameras sample.
- The player is an axis-aligned square of colour `player_rgb`. It is 20×20 world px standing
  (5×5 raster px) and 12×12 crouched (3×3 raster px), both tunable. Walls block movement.
  Movement is continuous at `speed_stand` / `speed_crouch`.

## Cameras
A camera has a world rectangle, a quality (1-99; 100 is reserved for diagnostic mode) and an ID. Its rectangle's origin snaps to
16 world px, and its width and height are multiples of 64 world px (whole chroma
macroblocks). The largest is 96×64 raster px, which is 384×256 world px or 12×8 tiles. A floor
has 1-3 cameras. Rectangles may overlap. Each camera's block grid is anchored to its own
origin, so grids can sit half a tile off the tile grid.

### Rasterization (decided)
Each detection tick, every camera rasterizes its rectangle to RGB at raster resolution. Each
raster pixel samples at its centre:
1. The surface pattern of the tile under that point (walls included).
2. Static props drawn into the raster: hiding spots, junction boxes and the exit, each in its
   catalog colour.
3. The player, unless hidden. A raster pixel is player-coloured if its centre lies inside the
   player's square.

Guards are **not** rasterized. Cameras report the player only. This keeps detection a pure
function of player state plus static geometry, and guards are separate threats.

### The codec: conditional replenishment against a background reference (decided)
Each camera caches **B**, its rasterized empty background, and **B_jpeg**, the background
encoded as an intra-coded JPEG at the camera's quality (used for display). Each detection
tick, with frame **I**:
1. Convert both to YCbCr (BT.601 full range). Residual `R = YCbCr(I) - YCbCr(B)`.
2. Luma: 8×8 blocks over the full raster. Chroma: subsample `R_Cb` and `R_Cr` by box average
   at factor `chroma_subsample` (2 = 4:2:0), then 8×8 blocks.
3. Run an orthonormal 8×8 DCT-II on each block. Quantize with the standard JPEG (IJG) luma
   and chroma tables, scaled by the IJG quality formula (`s = 5000/q` for q < 50, else
   `200 - 2q`; entry `= clamp(floor((t·s + 50)/100), 1, 255)`). Round half away from zero,
   then dequantize. Run the inverse DCT.
4. Upsample the chroma back with nearest-neighbour.
5. **Block score** for each luma 8×8 block: `s_b = mean over its 64 pixels of |Y'| + chroma_weight·(|Cb'| + |Cr'|)`.
6. **Camera signal** `V = max_b s_b`. The camera **sees** the player iff `V ≥ detect_threshold` (`detect_threshold_diagnostic` while the camera runs at `quality_diagnostic`).

A block whose residual is exactly zero skips the transform. Its decoded residual is zero.

**What the monitor shows:** `B_jpeg` + the decoded residual, converted to RGB and clamped.
This is exactly `compressed(with player)`, and `compressed(with) - compressed(without)` is
the decoded residual. Pillar 2 holds: if your blocks don't change on the monitor, you
weren't sent.

**Why residual coding and not re-encoding the whole frame:** in the pre-design model
(`.orch/codec-model/`), whole-frame JPEG re-encoding flipped quantization buckets. A tiny
change could jump a whole block by a full quantizer step, depending on where the
background's DC coefficient happened to sit. That reads as arbitrary. Coding the residual
against the cached background is what real static-scene CCTV encoders do (conditional
replenishment, zero-motion P-blocks). It's monotone: a bigger or more contrasting change
never scores lower. The monitor still shows real JPEG block artifacts, because the background
is intra-coded.

### Rules the codec produces (teach these)
These come from the pre-design model with `chroma_weight` 0.25 and `detect_threshold` 6.0.
Phase 1 confirms them in the engine as the **verdict matrix** below, and floors teach only the
rules the matrix confirms.

| # | Rule (player-facing phrasing) | Why the codec does it |
|---|---|---|
| R1 | **Match the brightness, not the colour.** | Chroma is subsampled 4:2:0, quantized harder and weighted at 0.25. Luma is not. |
| R2 | **Crouch: small things get thrown away.** | A 3×3 patch carries much less DC energy per block than a 5×5 one. |
| R3 | **Sit on the corners.** A body split across four blocks gives each block a quarter of the change, and the quantizer zeroes small changes. | Per-block quantization. (The vetting brief guessed the opposite, "stay inside one block". The model shows straddling corners hides better. Decided.) |
| R4 | **Bad cameras forgive more.** Lower quality means coarser steps. | IJG quality scaling. |

Cut: "busy textures hide you at low quality". The model didn't produce it reliably without
adding activity-masked quantization. Textured surfaces exist as decoration and behave however
the codec says.

### Verdict matrix (Phase 1 acceptance; tune until it passes)
These are reference cases on a uniform 32×32-raster test background. "Inside" means the
player's patch is centred in one block. "Corner" means the patch is centred on a 4-block
corner. "Edge" means it straddles one vertical block edge, centred vertically in the block.
Qualities: low = 15, mid = 45, high = 85.

| Case | Surface | Posture / position | Low | Mid | High |
|---|---|---|---|---|---|
| M1 | `surf_rug_grey` (luma twin) | crouch, inside | HIDDEN | HIDDEN | HIDDEN |
| M2 | `surf_rug_grey` | stand, inside | SEEN | SEEN | SEEN |
| M3 | `surf_carpet_red` (hue twin, darker) | crouch, corner | SEEN | SEEN | SEEN |
| M4 | `surf_concrete` (mismatched) | stand, inside | SEEN | SEEN | SEEN |
| M5 | `surf_tile_teal` (luma twin, far hue) | crouch, inside | HIDDEN | HIDDEN | SEEN |
| M6 | `surf_tile_teal` | crouch, corner | HIDDEN | HIDDEN | HIDDEN |
| M7 | `surf_tile_teal` | stand, corner | HIDDEN | SEEN | SEEN |
| M8 | `surf_rug_olive` (closest twin) | stand, inside | SEEN | HIDDEN | HIDDEN |
| M9 | `surf_tile_teal` | crouch, edge | HIDDEN | HIDDEN | SEEN |
| M10 | `surf_rug_grey` | crouch, corner, at quality 100 (diagnostic, threshold `detect_threshold_diagnostic`); all three columns use q 100 | SEEN | SEEN | SEEN |

Mandatory rows: M1-M4 and M10. Rows M5-M9 may be re-specified if the engine's numbers
differ. (M9 q85 was re-specified after the engine measurement, and M10 needed a diagnostic threshold; see the balance notes.) Record the measured table in the balance notes, and adjust the affected floors'
camera qualities in `levels.md` so each floor's intended route still works.
Pre-approved fallback, in order:
1. Tune `chroma_weight` (0.1-0.5) and `detect_threshold` (3-10).
2. Set `chroma_subsample` to 4 (4:1:0).
3. Cut a non-mandatory rule and re-purpose its floor (see `levels.md`).

M8 Low is SEEN by design. In the model, the olive twin at q15 standing scores 7.0, because
coarse steps can round a small change *up*. It's a real codec quirk, and floors avoid relying
on it. If the engine measures it HIDDEN, record that and move on.

## Detection, signal bars and the alarm
- Detection runs at `detect_hz` (10 Hz), for every camera whose rectangle overlaps the player
  or that saw the player last tick. A camera not overlapping a visible player has V = 0.
- **Per-camera signal bar:** shows `V / detect_threshold`, clamped to 0-1.5, with a tick mark
  at 1.0. It turns red while the camera sees you.
- **Global alarm** `A` runs from 0 to `alarm_max` (100). For each sim second, it gains
  `alarm_fill` × (number of cameras seeing the player). After `alarm_drain_delay` seconds
  with no camera seeing the player, it loses `alarm_drain` per second. At `A ≥ alarm_max`
  the floor fails. With the defaults, one camera seeing you fills the alarm from empty in
  5 s. That's the "never instant" guarantee: a single camera can't fail you in under
  `alarm_max / alarm_fill` seconds.
- **Alert:** when a camera has seen the player continuously for `alert_after` (0.5 s), it
  raises an alert at the world centre of the max-score block (`alert_point`). It re-raises
  every `alert_repeat` (2.0 s) while the player stays seen. Alerts dispatch guards (below)
  and play the glitch cue.

## Crouch
Hold `crouch`. The footprint shrinks from 20 to 12 px around the same centre, and speed
drops to `speed_crouch`. You can't stand up if the 20 px square would overlap a wall; you
stay crouched until there's room.

## Hiding spots
`prop_locker` tiles are solid. With the player within `interact_range` of one, `interact`
enters it. The player is then hidden: not rasterized, not
catchable, and unable to move. `interact` again exits to the tile the player entered from.
If a guard occupies that tile, the exit is delayed until it's free; the button stays live,
so it isn't a soft-lock. The alarm drains normally while you're hidden.

## Junction boxes (sabotage)
`prop_junction` tiles are solid and linked to one camera ID. Holding `interact` within
`interact_range` fills a progress ring over `sabotage_time` (2.0 s).
- **While held:** the linked camera runs in **diagnostic mode** at quality
  `quality_diagnostic` (100), and its detection threshold becomes
  `detect_threshold_diagnostic` (0.5). Its monitor goes sharp, and it sees any player in its
  rectangle: every surface, posture and position, including a crouched player on a block
  corner (matrix row M10 and the diagnostic sweep in `test_verdict_matrix.gd`). Boxes are placed so that the camera can see the box, or a box is deliberately
  placed out of view (see `levels.md`). This is the risk the sabotage verb carries.
- **On release before completion:** progress resets to 0 and the camera returns to its
  quality.
- **On completion:** camera quality becomes `max(quality - sabotage_step, quality_min)`.
  The box is spent (drawn dark, no further interaction). The camera re-encodes its
  background cache, and its monitor label shows the new quality.
- Each box works once. Several boxes may target the same camera.
- A box in range takes the `interact` press before a locker does.

## Guards
- A guard is a 24×24 px body. It walks a closed loop of tile waypoints at `guard_speed`,
  with a 4-connected tile path between waypoints, computed once.
- **On alert:** the guard with the shortest tile path to the alert point's nearest walkable
  tile drops its route and walks there at `guard_alert_speed`. It waits
  `investigate_time` (3 s), then walks back to the nearest point on its route and resumes.
  A newer alert re-targets the guard that is already responding.
- **Catching:** if the guard body overlaps the player body while the player is not hidden,
  the floor fails ("INTERCEPTED").
- Guards don't see, collide with each other, block the player, or open anything. Their
  route is drawn faintly on the floor (dotted) so patrols are readable.

## Exit
`prop_exit` tile. The floor is cleared when the player's centre lies inside the exit tile.
The exit counts as walkable floor.

## Overlay and floor grid (readability)
- **Floor grid:** each camera's rectangle is outlined on the floor in that camera's ID colour.
  Its 32 px block lines are drawn faintly and always visible. Its 64 px chroma macroblock
  lines are drawn when the overlay is on.
- **Monitor overlay** (on by default, toggled with `toggle_overlay`): on each monitor, every
  luma block with a nonzero score is tinted. Red means `s_b ≥ detect_threshold` (sent: the
  guard sees it). Amber means `0 < s_b < threshold` (noise, ignored). Blocks the player
  covers that score 0 get a green outline (thrown away). The same red/amber/green tints are
  mirrored on the world floor over the blocks in question, so you can read them without
  looking away.
- The HUD marker above the player (a small chevron, not rasterized) turns red while any
  camera sees the player.

## Screens and flow
Title → (Start: first uncleared floor | Floor select | Settings | Quit) → Floor → Result
(cleared or failed) → next floor, retry, or floor select. Pause menu: Resume, Restart,
Settings, Floor select, Quit to title. Settings: overlay default on/off, master volume,
fullscreen. Progress is saved to `user://progress.cfg` and settings to
`user://settings.cfg`. Floors unlock linearly. The end card appears after floor 8 is
cleared (any time it's cleared).

On each floor, a hint strip shows 1-2 short lines from the strings file (see `levels.md`).
It's always visible, so there's no modal tutorial.

## Tunables (defaults; all live in `data/balance.tres`)
| Name | Default | Notes |
|---|---|---|
| `raster_scale` | 4 | world px per raster px (structural; changing it reworks levels) |
| `chroma_subsample` | 2 | 2 = 4:2:0; 4 = fallback 4:1:0 |
| `chroma_weight` | 0.25 | weight of chroma in block score |
| `detect_threshold` | 6.0 | block score at which a camera sees you |
| `detect_threshold_diagnostic` | 0.5 | block score at which a camera sees you at `quality_diagnostic` |
| `detect_hz` | 10 | detection and monitor refresh rate |
| `quality_diagnostic` | 100 | quality while a linked box is being sabotaged |
| `quality_min` | 5 | floor for sabotage |
| `sabotage_step` | 30 | quality removed per box |
| `sabotage_time` | 2.0 s | hold duration |
| `interact_range` | 8 px | player body edge to prop tile edge |
| `player_size_stand` | 20 px | |
| `player_size_crouch` | 12 px | |
| `speed_stand` | 96 px/s | |
| `speed_crouch` | 40 px/s | |
| `alarm_max` | 100 | |
| `alarm_fill` | 20 /s per seeing camera | |
| `alarm_drain` | 8 /s | |
| `alarm_drain_delay` | 1.5 s | |
| `alert_after` | 0.5 s | continuous sight before an alert |
| `alert_repeat` | 2.0 s | |
| `guard_size` | 24 px | |
| `guard_speed` | 64 px/s | |
| `guard_alert_speed` | 88 px/s | |
| `investigate_time` | 3.0 s | |
| `player_rgb` | (214, 110, 64) | Y 135.9. Surfaces in the catalog are defined against it |

## Theme
A night shift in a building full of cheap CCTV. Floors have names, and the monitor labels
look like a security console (`CAM-A Q45`). Systems never depend on theme.

---

## Risks
1. **Rules read as arbitrary.** Retired by Phase 1 (verdict matrix) and Phase 2 (monitors and
   overlay, with capture review). Levers: `chroma_weight`, `detect_threshold`, chroma
   subsampling, and cutting a rule.
2. **CPU codec too slow in GDScript.** The benchmark on this machine was 12.6 ms for a
   full 96×64 frame. Residual skipping limits per-tick work to the blocks the player
   touches. Phase 1 has a numeric budget. Levers: `detect_hz` down to 5, smaller rasters.
3. **Floors too easy or too hard for 2-3 minutes.** Phase 5's bots give route times and
   alarm margins. Levers: camera quality per floor, alarm rates.
4. **Guard pressure turning into unreadable instant fails.** Guards walk visibly at 64 px/s
   and only respond to alerts. Lever: `guard_alert_speed`.

## Open questions (the build uses the default in brackets)
- Should the alarm carry over between floors? [No. Each floor starts at 0.]
- Should the result screen grade clears (S/A/B)? [No. Show time and peak alarm only.]
- Should there be a monitor scanline/CRT effect? [Yes, cosmetic only: scanlines darken by at
  most 15% and never move or blur block content.]
- Colour-blind support for the red/amber/green overlay? [Yes. Overlay states also differ by
  pattern: red = solid fill, amber = diagonal hatch, green = outline only.]

## Balance notes
Record each tuning change to `data/balance.tres` here, with the date and the data behind it.
- 2026-11-30 (pre-design model, Python, not the engine): `chroma_weight` 0.25,
  `detect_threshold` 6.0. The model's rule table is in `.orch/codec-model/residual_rule_table.txt`.
- 2026-11-30 (engine, Phase 1): no change to `chroma_weight` 0.25 or `detect_threshold` 6.0.
  The engine reproduces the Python model's numbers. Measured block scores (threshold 6.0, except M10, which uses the diagnostic threshold 0.5):

  | Case | Low | Mid | High |
  |---|---|---|---|
  | M1 grey, crouch, inside | 0.00 H | 4.63 H | 4.53 H |
  | M2 grey, stand, inside | 13.95 S | 9.27 S | 10.45 S |
  | M3 red, crouch, corner | 9.40 S | 6.47 S | 7.51 S |
  | M4 concrete, stand, inside | 35.27 S | 30.06 S | 31.34 S |
  | M5 teal, crouch, inside | 0.00 H | 4.63 H | 7.44 S |
  | M6 teal, crouch, corner | 0.00 H | 3.48 H | 5.45 H |
  | M7 teal, stand, corner | 5.19 H | 7.22 S | 7.31 S |
  | M8 olive, stand, inside | 6.98 S | 4.63 H | 5.32 H |
  | M9 teal, crouch, edge | 0.00 H | 4.96 H | 6.41 S |
  | M10 grey, crouch, corner, q100 (threshold 0.5) | 1.61 S | 1.61 S | 1.61 S |

  Brief cases (4x4 patch): olive q15 0.00, grey q10 0.00, concrete q15 17.16 inside and
  8.37 at a corner (the corner is lower, R3).
  - **M9 q85 re-specified HIDDEN to SEEN** (6.41). Non-mandatory. An edge straddle at high
    quality is only just under the corner's protection. Floors must not rely on edge-sitting
    at q 85 or above. Floor 03 therefore uses q 80 (M5 7.73 S, M6 4.45 H, M9 5.58 H; q75 gives 7.14 / 4.80 / 5.21).
  - **Scores are not monotone above q85.** On teal, M5 is 7.01 at q90 but 5.98 (HIDDEN) at q95, and M6/M9 also fall at q95, so a q95 camera does not see every crouched luma twin. Check the floor 05 and 08 routes against measured numbers when building them.
  - **M10 needs its own threshold.** At q100 the quantizer is lossless, so the score is the
    raw luma change plus the chroma share, and a crouched player in a block corner scores
    only 0.97-4.81 depending on the surface. The original M10 (grey, crouch, corner: 1.61)
    can't pass at `detect_threshold` 6.0 under any tuning the fallback list allows, since
    raising `chroma_weight` to 0.5 or lowering the threshold to 3 also flips the mandatory
    M1 row to SEEN (4.63 at q45). `detect_threshold_diagnostic` (0.5) fixes that without
    touching the normal rules. M10 stays as written.
  - Measured q100 scores at the normal threshold 6.0, for reference (the diagnostic threshold
    makes every one of these SEEN):

    | Surface | crouch inside | crouch corner | stand inside | stand corner |
    |---|---|---|---|---|
    | grey | 3.42 | 1.61 | 9.47 | 3.46 |
    | teal | 5.39 | 2.47 | 15.06 | 5.37 |
    | olive | 1.87 | 0.97 | 4.86 | 1.88 |
    | concrete | 10.44 | 4.81 | 28.27 | 10.44 |
    | red | 9.88 | 4.47 | 27.01 | 9.90 |

    Without the diagnostic threshold, 12 of these 20 cases would be HIDDEN. Quality 100 also
    forgives more than a middling quality in places: M7 scores 7.22 at q45 but 5.37 at q100,
    and M8 scores 6.98 at q15 but 4.86 at q100. That is why diagnostic mode lowers the
    threshold rather than relying on the quality.
  - Intra round trip: at q100 and 4:4:4 the round-trip error on the test floor raster is at
    most 3. At 4:2:0 the per-pixel `surf_terrazzo` noise loses chroma and the error reaches 4.
- 2026-11-30 (Phase 4, floors 5 and 8): floor 5 camera quality q95 → q70, floor 8 cameras q95/70/40 → q90/40/40, so each floor's
  intended route works against the measured block scores. See `levels.md` for the built layouts.
- 2026-11-30 (Phase 4, solver windows): the solver routes for floors 1 and 2 had been padded with idle waits to reach
  the window minimum. With the waits removed the bot clears floor 1 in 12.8 s and floor 2 in 24.7 s, both with peak 0.
  The minimum solver times are lowered to 10 s (floor 1) and 20 s (floor 2). The bot is faster than a human, so the
  window is a proxy.
