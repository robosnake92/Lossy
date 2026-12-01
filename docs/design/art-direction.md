# Art Direction: Lossy (working title)

## Style
Flat-colour geometric floors seen from directly above, next to a bank of CCTV monitors whose
feeds are real codec output. The world is drawn on a 4-px "raster pixel" grid with the exact
colours the cameras sample, so the world view and the camera input are the same picture.
The monitors carry the identity: macroblocks, ringing around edges, colour bleeding from
4:2:0 chroma, and the player dissolving into a block when they're thrown away. Everything is
authored as code: `_draw()` calls, `Image` buffers and one cosmetic shader. No image files
except the vendored fonts.

**Honesty rule (binding):** nothing drawn on a monitor may be invented. The monitor texture
is the codec's RGB output, pixel for pixel, scaled with nearest-neighbour filtering. Overlays
(verdict tints, scanlines, labels) sit on top and are toggled or limited as specified below.

## Screen layout (1280×720, stretch mode `canvas_items`, aspect `keep`)
```
+--------------------------------------------------------------------------------+
| ALARM [==========.................................]  floor name     time 01:12  |  y 0-64
+------------------------------------------------+-------------------------------+
|                                                | +---------------------+ |#|   |
|                                                | | CAM-A Q45  monitor  | |#|   |  monitors:
|              world view                        | | 288x192 (3x raster) | |#|   |  x 800-1264
|              768x512 at (16, 80)               | +---------------------+ | |   |  each 200 tall
|                                                |   (cam_b, cam_c below)        |  signal bar 20 px
|                                                |                               |  wide beside each
+------------------------------------------------+-------------------------------+
| hint strip: 1-2 lines (x < 800), controls hint below it at the left           |  y 600-720
+--------------------------------------------------------------------------------+
```
A camera raster smaller than 96×64 is drawn at 3× and centred in its 288×192 frame.
A floor smaller than the world view is centred in the 768×512 area.

## Palette
| Role | Colour | Use |
|---|---|---|
| Background / chrome | (14, 16, 22) | everything outside the world view and monitors |
| Panel frame | (36, 40, 52) | monitor bezels, HUD bars |
| UI text | (220, 224, 232) | labels, menus |
| UI dim text | (130, 136, 150) | hints, secondary |
| Alarm fill | (230, 60, 60) | alarm bar; turns (255, 90, 90) and pulses above 75 |
| Seen / sent | (255, 70, 70) | overlay red, chevron, signal bar over threshold |
| Noise / ignored | (255, 180, 60) | overlay amber |
| Thrown away | (80, 230, 140) | overlay green outline |
| Camera IDs | see `content-catalog.md` | rectangle outlines, monitor frames |
| Surfaces, props, player | see `content-catalog.md` | world and raster, identical |

## World view
- Tiles are drawn per raster pixel (4×4 px quads) from the same pattern function the cameras
  sample. Batch the drawing into one `Image` per floor, rebuilt only when a junction box
  changes colour. Don't draw them per frame.
- Camera rectangles: 2 px outline in the camera's ID colour at 70% alpha. Block lines: 1 px,
  white at 10% alpha. Macroblock lines (overlay on): 1 px, white at 22% alpha.
- Player: the exact raster footprint (an axis-aligned square of `player_rgb`). A chevron
  6 px above the player, white (or red while seen), is the HUD marker. It isn't rasterized.
  When the player is hidden, the chevron sits over the locker at 50% alpha.
- Guards: a 24 px square in guard colour with a 1 px outline and a 6 px facing notch.
  Responding guards get a red "!" above them. Patrol routes are dotted 1 px lines at 25%
  alpha.
- Junction box progress: a ring around the box filling clockwise, in white. A spent box is
  drawn dark.
- Overlay tints on the floor: per block, at 22% alpha, with the same colour and pattern code
  as the monitors.

## Monitors (the signature presentation)
- Bezel: 4 px frame in the camera's ID colour. The label `CAM-A Q45` is in VT323, 20 px, to
  the right of the signal bar on the dark panel, with the score (`V / threshold`) and the
  state word (`SENT` / `QUIET`) below it, so nothing covers the picture. During sabotage the
  label reads `CAM-A DIAG` and blinks at 2 Hz.
- Feed: `ImageTexture` from the codec's RGB output, `TEXTURE_FILTER_NEAREST`, updated at
  `detect_hz`. The stepped refresh rate is part of the look.
- Cosmetic shader (`monitor.gdshader`): horizontal scanlines darkening every third screen row
  by 12%, and a 6% vignette. Nothing else. No blur, no warp, no noise over the image. The
  test compares the centre pixel of each 3×3 cell against the raw codec output, ±16%.
- Verdict overlay: red blocks get a solid fill at 35% alpha. Amber blocks get a diagonal
  hatch at 35% alpha. Thrown-away blocks the player covers get a green 2 px outline. All of
  them are aligned to the 24 px on-screen block grid.
- Signal bar: 20×192 px, vertical, to the right of the monitor. It fills to
  `V/threshold`, clamped to 1.5. The threshold mark sits at 2/3 height, and the fill is red
  above it. An alert pip (8 px circle) beside the label flashes when that camera raises an
  alert.
- Fail freeze: on fail, the monitor that last saw the player freezes on its last frame,
  with a 3 px white rectangle around the max-score block. The result screen shows this frame.

## Readability rules
1. Seen is always red, everywhere: the chevron, the monitor block, the floor block and the
   signal bar.
2. The alarm bar never jumps. It animates at the sim rate.
3. Nothing important is conveyed by colour alone. Overlay states differ by pattern too
   (fill / hatch / outline).
4. Text sits on dark plates. Minimum text size is 16 px.
5. No screen shake. A glitch cue on alert is limited to a 150 ms horizontal tear on the
   affected monitor only. It's cosmetic: it shifts rows at most 6 px and never touches the
   world view.

## Typography
Vendored from the Google Fonts GitHub repo, with OFL licence files in `assets/fonts/`:
- **VT323** (`VT323-Regular.ttf`): monitor labels, the alarm label, screen headings, and the
  fail headlines ("SIGNAL LOCKED", "INTERCEPTED").
- **Space Mono** (`SpaceMono-Regular.ttf`, `SpaceMono-Bold.ttf`): menus, hints and results,
  at 16-24 px.

## Title screen
The working title "LOSSY" as 3×5-cell block letters, each cell one 8 px codec block, drawn
in the player's orange on slate with a cursor block after the Y. It's rendered into a 160×48
raster (`LogoImage`) and passed through the same intra codec at quality 8, then shown at 4× on
a `cam_a`-coloured monitor bezel with a `CAM-A Q8` caption, so the logo is codec output: blocks
and chroma bleed are visible, and the strokes are one block wide so the word stays legible
(5 px strokes did not survive quality 8). The menu is below in Space Mono.

## Audio
Audio is feedback and atmosphere only; it carries no information unavailable on screen.
Every sound is synthesised by `tools/gen_audio.py` (Python stdlib only: `wave`, `math`,
`random` with a fixed seed) into 16-bit mono 44.1 kHz WAVs in `assets/audio/`. The IDs are
in the catalog. The dBFS figures below are RMS targets (±4 dB, tested), and every file
peaks at or below -1 dBFS.
- `sfx_hum`: 50 Hz plus harmonics at 100 and 150 Hz with slow amplitude wobble, -24 dBFS,
  a 4 s seamless loop.
- `sfx_seen_tick`: a 30 ms square-wave click at 1.2 kHz, -14 dBFS.
- `sfx_glitch`: 180 ms of bit-crushed noise bursts (sample-and-hold at 2-4 kHz), -12 dBFS.
- `sfx_alarm_fail`: two-tone siren (660/880 Hz), 1.2 s, -10 dBFS.
- `sfx_caught`: a falling sweep from 400 to 120 Hz, 0.6 s.
- `sfx_sabotage_loop`: a buzzing 120 Hz sawtooth with rising filtered noise, 1 s loop.
- `sfx_sabotage_done`: a down-pitched chirp, 0.3 s.
- `sfx_hide` / `sfx_clear` / `sfx_ui_move` / `sfx_ui_select`: short tones (40-400 ms).
- `mus_drone`: a 16 s seamless loop of two detuned sines at 55 and 82.5 Hz with slow
  filtered noise, -22 dBFS.

Buses: Master, SFX and Music, in `default_bus_layout.tres`. Master volume comes from
settings. Audio is checked by analysing the WAV files (peak and RMS per file, loop seam
continuity), never by listening.
