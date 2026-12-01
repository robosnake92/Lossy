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
| `floor_01_lobby` | 1-2 min | 15-90 s | 1 | 0 | 0 | 0 |
| `floor_02_corridor` | 2 min | 25-120 s | 1 | 0 | 0 | 0 |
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
- **Must:** every 4-connected path from spawn to exit has at least 8 tiles inside the
  `cam_a` rectangle.

## `floor_03_mosaic`: Mosaic
- **Purpose:** R3. Corners and edges hide you where block centres don't.
- **Layout:** about 20×12. `cam_a` (q 80) covers a 12×8 hall floored with `surf_tile_teal`.
  The camera grid is offset half a tile from the tile grid, so block lines are visible on the
  floor. Crouched in a block centre you're seen (M5, 7.73 at q 80). Crouched on a corner or edge
  you're hidden (M6, M9). The route follows block lines.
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
- **Purpose:** sabotage, and R4. A q 95 camera sees most things until you drag it down (crouched luma twins can slip past it; check the route against measured scores).
- **Layout:** about 22×14. `cam_a` starts at q 95 and covers the server hall (12×8) between
  you and the exit, floored in `surf_tile_teal` and `surf_rug_grey`. `jbox_1` (→ `cam_a`) is
  outside the rectangle: an easy first sabotage to q 65. `jbox_2` (→ `cam_a`) can
  only be worked from a tile inside the rectangle. Diagnostic mode (M10: threshold 0.5 at q100, so every posture on every surface is seen) sees you for the
  full 2 s, which costs about 40 alarm and raises an alert that sends `guard_1`. So you
  arrive with the alarm low, finish the box, then hide in the locker 2-3 tiles away while the
  guard investigates and the alarm drains. At q 35, crouching on teal hides you (M5).
- **Hints:** "Hold E at a junction box to drop its camera's quality." /
  "While you work, the camera sees in full detail."
- **Must:** no route to the exit with both boxes unspent lets the solver bot finish without
  failing. The test runs the solver route with the sabotage steps removed and expects a fail.

## `floor_06_twin_feeds`: Twin Feeds
- **Purpose:** overlapping cameras. You must be lost by every camera that covers you.
- **Layout:** about 22×14. `cam_a` (q 85) covers a wide 12×8 area. `cam_b` (q 15) covers a
  narrower 6×6 area inside it, with its grid offset by half a tile from `cam_a`'s. The floor
  mixes `surf_rug_olive`, `surf_tile_teal`, `surf_terrazzo` and `surf_concrete`. A tile that
  hides you from `cam_a` (olive standing, M8 high) can betray you to `cam_b` (M8 low), and
  vice versa. `jbox_1` → `cam_a` (to q 55), reachable outside both rectangles. One locker.
- **Hints:** "Two feeds, two verdicts. You need to vanish from both." /
  "A cheap camera can catch what a good one smooths over."
- **Must:** the solver route passes at least one tile inside both rectangles.

## `floor_07_vault`: Vault
- **Purpose:** combination: R1-R4, a locker and a guard pair.
- **Layout:** about 24×16. `cam_a` (q 75), `cam_b` (q 45) and `cam_c` (q 25) cover three
  rooms in sequence. `guard_1` and `guard_2` patrol crossing loops. `jbox_1` → `cam_a`. Two
  lockers. All twin surfaces appear. `surf_carpet_red` lies across the most direct line as
  a trap.
- **Hints:** "Everything you know, all at once." / "Red is still a trap."

## `floor_08_uplink`: Uplink
- **Purpose:** finale, the longest floor.
- **Layout:** 24×16. `cam_a` (q 95), `cam_b` (q 70) and `cam_c` (q 40). `jbox_1` → `cam_a`,
  `jbox_2` → `cam_b`. `jbox_2` can only be worked from inside `cam_b`'s view (the
  diagnostic-mode risk from `floor_05_server`). Two guards and two lockers.
  The exit sits behind the `cam_a` rectangle. Clearing this floor shows the end card.
- **Hints:** "The uplink camera is the best in the building." /
  "Make it worse."

---

## Continuity checklist
Counts in this doc, the catalog and the tests must agree: 8 floors, 14 cameras
(1, 1, 1, 2, 1, 2, 3, 3), 6 guards (0,0,0,1,1,0,2,2), 6 boxes
(0,0,0,0,2,1,1,2), 9 lockers (0,0,0,3,1,1,2,2).
