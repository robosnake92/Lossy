# Interview Answers (answered autonomously)

The owner wasn't available for the design interview. Each question from the interview guide
was answered from the vetted pitch, the vetting brief, the scope and the owner profile. The
owner can review these, and changing an answer means updating the docs that depend on it.

## Round 1: Pitch
- **What is it?** A top-down stealth game where cameras see through a JPEG-style codec. You
  hide by becoming information the codec throws away.
- **What should it feel like?** The "aha" of understanding a system well enough to exploit
  it: reading the monitor, seeing your block vanish, and knowing why.
- **Closest games?** Spectral, Photo Phantom and Don't Hide (colour camouflage, but judged
  arbitrary). Shadow Tactics (readable build-up). Mark of the Ninja (perception drawn on
  screen). The difference: detection is the actual codec output, shown on screen.
- **Already settled?** From the brief: CPU codec as the source of truth; monitors always on
  screen; 8 floors; guards without vision; no inter-frame motion; procedural audio.

## Round 2: Frame
- **Target:** ship-shaped, complete and playable, with a Linux export. No Steam work. (Pipeline
  instruction.)
- **Platform and input:** PC, keyboard and gamepad. No mouse needed for play.
- **Engine:** Godot 4.7.2 (verified), typed GDScript, 2D. This matches the owner's sibling
  projects (pinball, roomba2), whose harness patterns are reused.
- **Size:** about 20 minutes, 8 floors of 2-3 minutes.

## Round 3: Loop
- **Moment, floor and session:** see `game-design.md` "Core loop".
- **Controls:** move, crouch (hold), interact (hide or sabotage hold), overlay toggle,
  restart, pause.
- **Fail states:** yes. Alarm full, or a guard touch. Both are telegraphed (an alarm build-up
  of at least 5 s per camera; guards walk visibly).
- **Economy or progression:** none beyond a linear floor unlock.

## Round 4: Edges and tone
- **NOT:** a vision-cone stealth game, a costume system, a video codec with motion,
  procedural, or story-driven.
- **Tone constraints:** none sensitive. A dry security-console flavour.
- **Art:** flat geometric floors and monitors showing real codec output. All code-authored.
  Visuals don't need to be swappable.
- **Audio:** feedback only. It lives in `art-direction.md`, with no separate audio doc.
- **Story:** none. Floor names and hint lines only.

## Round 5: Content
- **Canonical IDs:** surfaces, props, camera slots, junction boxes, guards, floors, sounds
  and string groups. See `content-catalog.md`.
- **Counts:** 8 floors, 9 surfaces, 4 props, up to 3 cameras, 2 boxes and 2 guards per floor.

## Round 6: Risk and ownership
- **Most likely to sink it:** the rules feeling arbitrary. A pre-design numeric model found
  that whole-frame re-encoding makes them so (quantization bucket flips), and that the
  brief's "stay inside one block" rule is backwards. Phase 1 builds residual coding and a
  verdict matrix. Phase 2 builds the monitors and overlay.
- **Pre-approved fallback:** tune `chroma_weight` and `detect_threshold`. Then 4:1:0 chroma.
  Then cut a non-mandatory rule and re-purpose its floor.
- **Owner-reserved decisions:** the final title [Lossy] and the project licence [none chosen;
  no LICENSE file is added].
- **Human playtest:** none required. Every acceptance criterion has a Claude-checkable proxy.
  An optional owner playtest after Phase 5 is listed in `idea.md`.

## Closing: open questions and defaults
Listed in `game-design.md` "Open questions": the alarm carries over [no], grades [no],
scanlines [yes, cosmetic, limited], colour-blind patterns [yes].
