# Levels: the 8 floors

Each floor is a JSON file at `data/floors/<floor_id>.json`, loaded into a `FloorDef` (format in
`architecture.md`). This doc fixes each floor's purpose, cast, camera qualities and required
properties. The builder authors the exact tile map to satisfy them. Phase 5 tests check every
property listed under **Must**. Coordinates are in tiles (32 px); camera rectangles are
`(x, y, w, h)` in tiles, where x and y may be halves (16 px snap), and w and h are even
(64 px multiples).

## Pacing targets
| Floor | Human target | Solver-bot time (Phase 5 check) | Cameras | Guards | Boxes | Lockers |
|---|---|---|---|---|---|---|
| `floor_01_lobby` | 1-2 min | 10-90 s | 1 | 0 | 0 | 0 |
| `floor_02_corridor` | 2 min | 20-120 s | 1 | 0 | 0 | 0 |
| `floor_03_mosaic` | 2 min | 25-120 s | 1 | 0 | 0 | 0 |
| `floor_04_archive` | 2-3 min | 30-150 s | 2 | 1 | 0 | 3 |
| `floor_05_server` | 2-3 min | 30-150 s | 1 | 1 | 2 | 1 |
| `floor_06_twin_feeds` | 2-3 min | 30-150 s | 2 | 0 | 1 | 1 |
| `floor_07_vault` | 3 min | 40-170 s | 3 | 2 | 1 | 2 |
| `floor_08_uplink` | 3 min | 40-180 s | 3 | 2 | 2 | 2 |

Total human target is about 20 minutes. The bot is faster than a human because it doesn't
need to read. The windows above are tunable proxies.

## Rules for every floor (Must)
- At most 24×16 tiles, with walls on the full border.
- Exactly one `S` and one `E`. The exit is reachable from the spawn (4-connected walkable).
- The spawn tile is outside every camera rectangle.
- Every `L` and `J` has at least one 4-adjacent walkable tile reachable from the spawn.
- Every guard waypoint is walkable and reachable, and consecutive waypoints are connected.
- No camera rectangle extends past the floor bounds.
- The authored solver route wins (Phase 5). The straight-line bot loses, except on
  `floor_01_lobby`, where it may win.
- Hint lines fit the hint strip at 1280×720 (each ≤ 70 characters).

---

## `floor_01_lobby`: Lobby
- **Purpose:** the monitor shows you. On concrete you're sent. Crouch on the grey rug and
  you're gone.
- **Layout:** about 16×10. The spawn is at the left, the exit at the right. A single
  `cam_a` (q 15) covers the middle 8×6 tiles. Under it, a 2-tile-wide band of `surf_rug_grey`
  runs from left to right edge through the camera rectangle. The rest is concrete. A
  concrete detour around the rectangle exists, but it's long (about 2× the rug path), so
  the rug is the obvious choice.
- **Built as:** 20×10. `cam_a` (q 15) is `[6, 3, 8, 6]`; the rug band is rows 7-8 from x 2 to 17, the
  spawn at (1, 7) and the exit at (18, 8). Rows 1-2 are the concrete detour (about 24 tiles
  against 16 on the rug). Crouched anywhere on the band the player is dropped; standing on it
  scores 8-14. Solver: 12.8 s, peak alarm 0. Straight-line bot: clears at 5.8 s with peak 48.
- **Hints:** "The monitor on the right is what the guards see." /
  "Hold Shift to crouch. On the grey rug, you vanish from the feed."
- **Solver route:** walk to the rug, crouch, follow the rug to the exit.
- **Straight-line bot:** may win. A short concrete crossing at q 15 must stay under 5 s of
  sight, or else it loses. Either outcome passes.

## `floor_02_corridor`: Corridor
- **Purpose:** R1. Red carpet "matches" your orange and still gets you seen. Grey and olive
  hide you.
- **Layout:** about 22×8. One `cam_a` (q 45) covers a 12×4 corridor section the player must
  cross. You can't go around it. Across the corridor run three lanes, each 1 tile wide:
  `surf_carpet_red` (centre, straightest), `surf_rug_olive` and `surf_rug_grey`. The olive
  lane hides you standing (matrix M8 mid). The grey lane needs a crouch.
- **Hints:** "Red looks like you. The camera disagrees." /
  "Match how bright you are, not your colour."
- **Built as:** 22×10. The corridor is a two-pass serpentine inside `cam_a` (`[5, 1, 12, 8]`,
  q 45): three lanes per pass (olive, grey, red), the red lane on the inside of the bend so the
  shortest path is the trap. Pass 1 runs east on rows 1-3, a one-tile olive turn at x 16 joins it
  to pass 2 on rows 5-7 running west, and the exit is in the lower-left room. A wall row 4
  closes the left rooms to each other. Every walk spends at least 24 tiles in view. Solver
  (crouched on the grey lane, 24.7 s, peak 0); olive hides a standing player at the lane centre
  (3.0-5.3), grey only a crouched one. Straight-line bot: FAILED_ALARM at 7.9 s.
- **Must:** every 4-connected path from spawn to exit has at least 8 tiles inside the
  `cam_a` rectangle.

## `floor_03_mosaic`: Mosaic
- **Purpose:** R3. Corners and edges hide you where block centres don't.
- **Layout:** about 20×12. `cam_a` (q 80) covers a 12×8 hall floored with `surf_tile_teal`.
  The camera grid is offset half a tile from the tile grid, so block lines are visible on the
  floor. Crouched in a block centre you're seen (M5, 7.73 at q 80). Crouched on a corner or edge
  you're hidden (M6, M9). The route follows block lines.
- **Built as:** 20×12. `cam_a` is `[4.5, 2.5, 12, 8]` at q 80, so block lines run through tile
  centres. The teal hall is a three-pass serpentine of 2-wide lanes (walls on rows 5 and 8, gaps
  at the east and west ends). Crouched along the lines y = 3.5, 7.5, 9.5 (odd multiples of 8
  raster px from the camera's edge) the score stays below the threshold; the lanes' other
  half-tile lines are not all safe, because the chroma macroblock grid is twice as coarse as the
  luma grid. Solver: 32.6 s, peak 14 (the first tile after the door is seen briefly).
  Straight-line bot: FAILED_ALARM at 6.0 s.
- **Hints:** "Each square on the floor is one block the camera sends." /
  "Split yourself across the lines. Small pieces get thrown away."
- **Fallback (applied):** M9 (edge) measured SEEN at q 85, so `cam_a` was lowered to q 80, one
  step below q 81, the last quality where M9 holds with M5 still SEEN, for margin. If no quality had separated corner from centre, the
  floor would teach R4 instead: two halls, one at q 85 to go around and one at q 30 to cross crouched.

## `floor_04_archive`: Archive
- **Purpose:** hiding spots and guards. Getting seen briefly sends a guard to the block.
  Hide and let them leave.
- **Layout:** about 22×14. Shelving rows (walls) create aisles. `cam_a` (q 45) and `cam_b`
  (q 45) cover two aisles that must both be crossed. Their floors are mostly concrete, with
  grey-rug patches that are too small to cross entirely hidden. `guard_1` patrols a loop
  through both aisles. Three `prop_locker`s sit along the route. The intended solution:
  accept one short exposure, hide in a locker while the guard investigates, then continue.
- **Built as:** 22×13. A serpentine of three aisles: the bottom aisle (cam_a, x 6-18) and the
  top aisle (cam_b, x 11-21, with the exit at its right end) are 3 tiles tall and carry
  2×2 grey-rug patches, so a crouched player on a patch centre sits on a block corner and is
  dropped. The middle aisle is a 1-tile corridor that no camera covers, joined to the other
  two at its ends; the three lockers are set into its walls. Crossing between patches
  standing costs about 1 s of exposure each, which raises an alert. `guard_1` patrols the
  whole serpentine (out and back), so the corridor is where it meets the player.
  Solver route: patch to patch across the bottom aisle, up to the corridor, into the locker at
  (14, 7) until the guard has investigated and left, then the left connector and the top
  aisle. Bot run: cleared in 38.7 s, peak alarm 56, six alerts. Skipping the locker gets the
  player intercepted in the corridor (`test_flow.gd`).
- **Hints:** "Seen? A guard comes to check the block that gave you away." /
  "Press E next to a locker to hide. Guards can't find you inside."
- **Must:** every locker's adjacent tiles include one outside all camera rectangles, or a
  grey-rug tile.

## `floor_05_server`: Server Room
- **Purpose:** sabotage, and R4. Lowering the camera's quality is what makes the far half of
  the hall crossable.
- **Layout:** 22×12. `cam_a` (`[6, 3, 12, 6]`) covers the server hall between you and the exit:
  three one-tile aisles in a serpentine, teal on the west half and `surf_terrazzo` on the east
  half. It starts at **q 70** rather than q 95: the measured scores show a q 95 camera does not
  see a crouched player on teal (5.98), so nothing on this hall would force the box. At q 70 the teal aisle
  is crouchable (5.3) and terrazzo is seen (11.1 in the aisle). `jbox_1` (→ `cam_a`, q 70 → 40) is
  in the spawn room, outside the rectangle: terrazzo is still seen at q 40 (6.1 and 7.3).
  `jbox_2` (→ `cam_a`, q 40 → 10) is a pillar on the teal aisle's wall, worked only from inside the
  rectangle; at q 10 terrazzo and teal both score 0. Diagnostic mode (threshold 0.5 at q100, so
  every posture is seen) sees you for the full 2 s, which costs about 40 alarm and raises an alert
  that sends `guard_1`, who patrols the spawn room. The locker is the next wall tile, one tile
  away: hide there while the guard investigates and the alarm drains, then crouch through the
  rest. Solver: 45.4 s, peak alarm 60. Straight-line bot: FAILED_ALARM at 7.2 s.
- **Hints:** "Hold E at a junction box to drop its camera's quality." /
  "While you work, the camera sees in full detail."
- **Must:** no route to the exit with both boxes unspent lets the solver bot finish without
  failing. The test runs the solver route with each sabotage step replaced by a 2 s wait and
  expects a fail (measured: FAILED_CAUGHT at 13.6 s, peak alarm 78).

## `floor_06_twin_feeds`: Twin Feeds
- **Purpose:** overlapping cameras. You must be lost by every camera that covers you.
- **Layout:** about 22×14. `cam_a` (q 85) covers a wide 12×8 area. `cam_b` (q 15) covers a
  narrower 6×6 area inside it, with its grid offset by half a tile from `cam_a`'s. The floor
  mixes `surf_rug_olive`, `surf_tile_teal`, `surf_terrazzo` and `surf_concrete`. A tile that
  hides you from `cam_a` (olive standing, M8 high) can betray you to `cam_b` (M8 low), and
  vice versa. `jbox_1` → `cam_a` (to q 55), reachable outside both rectangles. One locker.
- **Built as:** 22×14. `cam_a` is `[6, 3, 12, 8]` (q 85) and `cam_b` `[11.5, 4.5, 6, 6]` (q 15), so
  the grids are half a tile apart. The hall is a three-pass serpentine of 2-wide lanes: teal on
  x 6-11 (only `cam_a` sees it), olive on x 12-17 (both). `jbox_1` is in the spawn room. The
  solver crouches along the lane centre lines (y = 4, 7, 10), which are corners and edges for
  `cam_a` and block centres for `cam_b`, where a crouch on olive or teal scores 0 at q 15.
  Sabotage lowers `cam_a` to q 55: without it the same route is still cleared but peaks at 76,
  against 14 with it. Solver: 38.9 s. Straight-line bot: FAILED_ALARM at 13.2 s.
- **Hints:** "Two feeds, two verdicts. You need to vanish from both." /
  "A cheap camera can catch what a good one smooths over."
- **Must:** the solver route passes at least one tile inside both rectangles.

## `floor_07_vault`: Vault
- **Purpose:** combination: R1-R4, a locker and a guard pair.
- **Layout:** about 24×16. `cam_a` (q 75), `cam_b` (q 45) and `cam_c` (q 25) cover three
  rooms in sequence. `guard_1` and `guard_2` patrol separate column loops. `jbox_1` → `cam_a`. Two
  lockers. All twin surfaces appear. `surf_carpet_red` lies across the most direct line as
  a trap.
- **Built as:** 24×16. Three 22×4 rooms stacked and joined at alternating ends (gaps at (22, 5) and
  (1, 10)); each camera (`[6, y, 12, 4]`) covers the middle 12 columns, so both ends of every
  room are unwatched. Every room has the same four lanes (grey, red, olive, teal, in a different
  order per room), terrazzo in the last room. `guard_1` walks the east column x = 22 between
  rows 1 and 9, `guard_2` the west column x = 1 between rows 6 and 14, so each gap is crossed
  while a guard patrols it. Lockers sit in the dividing walls at (20, 5) and (3, 10), one beside
  each gap. `jbox_1` (→ `cam_a`) is in the spawn room. Solver: 45.9 s, peak 8. Straight-line
  bot: FAILED_ALARM at 11.8 s.
- **Hints:** "Everything you know, all at once." / "Red is still a trap."

## `floor_08_uplink`: Uplink
- **Purpose:** finale, the longest floor.
- **Layout:** 24×16, the three-room frame of `floor_07_vault`.
  `cam_c` (q 40) watches the first room, `cam_b` (q 40 → 10 after its box) the second, `cam_a`
  (q 90 → 60 after its box) the third, which holds the exit. `jbox_1` → `cam_a` is in the
  unwatched east end of the first room. `jbox_2` → `cam_b` is a pillar in the second room,
  worked only from inside `cam_b`'s view (the diagnostic-mode risk from `floor_05_server`), with
  a locker on the next tile. The second room's east half is teal (crouchable at q 40) and its
  west half terrazzo (hidden only at q 10), so the box has to be done before the west half.
  The qualities differ from the first draft (q 95 / 70 / 40) because of the measured
  scores: a crouched player on teal is seen at q 90 (7.0) and dropped at q 60 (5.0), but not
  seen at q 95 (5.98); terrazzo is dropped only at q 10 and below, so `cam_b` starts at q 40.
  Two guards patrol short columns beside the gaps ((22, 1)-(22, 4) and
  (1, 6)-(1, 9)); both lockers exist. Solver: 63.4 s, peak 56. Straight-line bot: FAILED_ALARM
  at 11.8 s. Clearing this floor shows the end card.
- **Hints:** "The uplink camera is the best in the building." /
  "Make it worse."

---

## Continuity checklist
Counts in this doc, the catalog and the tests must agree: 8 floors, 14 cameras
(1, 1, 1, 2, 1, 2, 3, 3), 6 guards (0,0,0,1,1,0,2,2), 6 boxes
(0,0,0,0,2,1,1,2), 9 lockers (0,0,0,3,1,1,2,2).
