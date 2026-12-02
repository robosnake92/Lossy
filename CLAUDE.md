# CLAUDE.md: Lossy (working title)

You are building a complete, playable top-down stealth game in Godot 4.7.2, from the
documentation in this repository. It ends in a Linux release export. Work autonomously; the
owner expects few questions.

## What this game is
Security cameras send their view through a real JPEG-style codec: 8×8 DCT, quality-scaled
quantization and 4:2:0 chroma, coded as a residual against a cached background. Guards act
only on what survives. The player hides by being information the codec throws away:
- match the background's brightness, not its colour;
- crouch, so there's less of you to send;
- sit on block corners;
- sabotage cameras to lower their quality.

Every camera's compressed feed is always on screen, so the player can see why they were
noticed. There are 8 hand-authored floors of 2-3 minutes each, about 20 minutes in total.

## Read order (do this before writing any code)
1. `idea.md`: current state and what was done last session (local only, not in git)
2. `docs/design/game-design.md`: pillars, rules, the codec spec, the verdict matrix,
   tunables and open questions
3. `docs/design/content-catalog.md`: canonical IDs (surfaces, props, cameras, floors,
   sounds, strings)
4. `docs/design/levels.md`: the 8 floors, pacing windows and the **Must** rules
5. `docs/design/art-direction.md`: screen layout, monitors, palette, fonts, audio
6. `docs/tech/architecture.md`: the sim/view split, layout, data formats, codec module and
   tooling
7. `docs/tech/environment.md`: verified toolchain and CLI gotchas (read before running any
   `godot` command)
8. `docs/tech/implementation-plan.md`: phases with acceptance criteria; follow them in order

`docs/design/interview-answers.md` records how the design questions were answered without
the owner. Read it only if a decision's rationale is unclear.

## Decided, tunable and open
- **Decided** (binding; don't redesign):
  - Residual (conditional-replenishment) coding against a cached background, with the
    exact pipeline in the GDD.
  - Detection = max per-block score ≥ threshold.
  - Guards are not rasterized and have no vision; touch = caught.
  - A fixed player colour, with no costumes.
  - The rules R1-R4, with corners hiding better than block centres.
  - The texture rule is cut.
  - Fixed 60 Hz node-free sim.
  - Forward+ renderer (the Web export uses Compatibility, since browsers can't run Forward+).
  - The JSON floor format.
  - 8 floors.
  - Authored solver routes.
- **Tunable** (change freely when tests or bot data justify it): every number. The numbers
  live in `data/balance.tres` and the per-floor camera qualities in `data/floors/*.json`.
  Record each change in the balance notes in `game-design.md`.
- **Open** (listed at the end of `game-design.md`): build the bracketed default. If the build
  forces a choice, take the default and note it in `idea.md`.

## Non-negotiables
- **The sim decides; the codec is the only witness.** `scripts/sim/` is node-free and
  deterministic. Detection comes only from the codec's decoded residual, never from colour
  distance, surface IDs or geometry. Views only read.
- **The monitor never lies.** The monitor texture is the codec's RGB output pixel for pixel.
  Overlays and the cosmetic shader are limited as `art-direction.md` specifies.
- **Phase order:** a phase is done only when its acceptance criteria pass.
- **Verify visually:** after any visible change, capture screenshots (windowed, Forward+,
  `--audio-driver Dummy`) and view the PNGs with Read. Never assume a screen looks right.
- **Silence:** pass `--audio-driver Dummy` to every Godot run, including the exported
  binary. Never play audio files or use any playback command. Audio is checked by file
  analysis only.
- **Run `./check.sh` before every commit** (`./check.sh --slow` from Phase 5).
- **Scope:** nothing outside `content-catalog.md` and `levels.md` gets built. Content
  additions default to "no". Cuts follow the pre-approved fallbacks in the GDD and
  `levels.md`. Anything else goes in `idea.md` under Open Ideas.

## Working rules
- Godot 4.7.2, typed GDScript, conventions per `architecture.md`. No addons.
- Professional, clean code. No commented-out code, no TODO litter. Comments only for
  constraints the code can't express. Never reference docs, phases or milestones in code.
- All assets are authored as code or text: `_draw()`, CPU `Image` buffers, one cosmetic
  shader, and WAVs from `tools/gen_audio.py` (stdlib only). Fonts: VT323 and Space Mono
  from Google Fonts, with OFL licences vendored.
- Player-facing strings live in `data/strings.gd`.
- Scratch output (captures, contact sheets, notes for the next session) goes in `.orch/`,
  which is gitignored and kept between sessions.
- Git: commit at meaningful milestones (at least once per completed phase) with a single
  short subject line. No body, no Co-Authored-By trailer. Never commit `idea.md`, planning
  docs outside `docs/`, or `.orch/`. The remote is `origin`
  (github.com/robosnake92/Lossy, public). Every push to `master` redeploys the Web export
  to https://robosnake92.github.io/Lossy/ through GitHub Actions. Push only when the owner
  explicitly asks.
- Keep `idea.md` ("Current State", "Next Steps", "Known Issues") updated as work lands, with
  the `Last updated` date. A future session must be able to pick up from it cold.
- If a doc is wrong or out of date with what you built, fix the doc in the same change.

## When to ask the owner
This project runs unattended, so don't block on the owner. Take the bracketed default and
log the choice in `idea.md` under "Decided autonomously (owner to review)". The owner
reserves these decisions:
- **Final title:** [build as "Lossy"].
- **Licence for the project's own code:** [no LICENSE file].

Everything else: decide using the docs and build.
