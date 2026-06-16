# anima — devlog

A running design log, written from the project's current state rather than as a
dated release history. The git history is short and bursty — an initial commit and
then a single dense day of 3D work — so dates below are noted only where the commit
log actually supports them. Where the README and the code disagree, this log
follows the code.

## The idea

anima is a generative norns instrument where **a single seed unfolds into a flower
of life**. The conceit, stated right in the header comment and the README, is that
each petal placed on a golden-angle spiral is a born note, and surviving petals
pulse at Fibonacci-indexed periods — so a golden-ratio polyrhythm emerges without
anyone programming a rhythm. The screen *is* the sequencer: the visible geometric
growth is the audible structure.

The north star is phyllotaxis. Sacred geometry's deepest tie to *life* is the way
plants pack seeds — each new element one golden-angle turn (137.5°) from the last.
anima makes that mechanic literal. In stage-5/6 growth a new petal's index sets
both where it sits (`angle = (idx * golden_angle) % 360`, `r = sqrt(idx) * 5.5` —
the classic sunflower placement) and, through its position, how it sounds.

## The core mechanic: position → pitch, index → period

Two derivations do most of the musical work.

**Pitch** comes from `hz_for_petal`, and it keys off the petal's *position*, not its
birth index. The angle, normalized to 0..1, picks a scale degree
(`degree = floor(norm * #scale) % #scale + 1`); the radius picks an octave
(`oct = max(0, floor(r / 14))`). The result is `root_hz * scale[degree] *
2^(oct + octave_shift)`. So a petal further out on the spiral plays a higher
octave, and where it lands around the circle chooses its scale degree.

**Rhythm** comes from `beat_loop`, which is driven by `clock.sync(1/4)` — a
tempo-locked tick, not a free-running wall clock — incrementing a `tick` counter.
Each petal carries a `fib_period` drawn from `{1, 1, 2, 3, 5, 8, 13, 21}` by its
birth index, and it retriggers when `(tick + p.phase) % (fib_period * 2) == 0`.
Because the periods are Fibonacci-spaced and each petal gets its own phase offset,
the retriggers drift in and out of alignment. That drift *is* the polyrhythm: it
falls out of the number sequence rather than being sequenced beat-by-beat.

## Seven stages, each rewriting the rules

E1 cycles seven stages: monad → vesica piscis → triad → seed of life →
phyllotaxis → flower of life → metatron's cube. `stage_init` rebuilds the petal
set for each:

- **1 monad** — no petals; a single center `seed_env` that re-pulses every 16 ticks.
- **2 vesica piscis** — two opposed petals at 0° and 180°.
- **3 triad** — three petals at 90°/210°/330°.
- **4 seed of life** — six petals at 60° spacing.
- **5 phyllotaxis** — petals born one at a time on the golden-angle spiral, up to
  `MAX_PETALS` (24).
- **6 flower of life** — the same phyllotactic growth, capped at 19 petals.
- **7 metatron's cube** — full growth, plus an extra rule in `beat_loop`: every 6
  ticks a random *pair* of petals sounds together, so interval lines between
  vertices become audible as the field fills out.

Stages 1–4 are static geometries; 5–7 grow over time, gated by `growth_rate`
(`interval = max(1, floor(240 / growth_rate))` ticks between births) and by the
`frozen` flag. This stage progression is the central compositional idea — the
README frames 1–4 as minimal "interval studies" and 5–7 as the generative core.

## The decay-and-retrigger envelope

There is no SuperCollider engine of anima's own — it speaks to stock **PolyPerc**
through `engine.hz`, with amp/release/cutoff/pw/gain all exposed as params.
Amplitude shaping is done in Lua: every tick multiplies each petal's `env` by
roughly a decay step (`env = max(0, env - 0.07)`), and a retrigger or fresh birth
snaps it back to 1.0. The render then ties brightness directly to `env`, so a
petal blooms bright on its strike and dims as it decays — the visual and the
"loudness" cue are the same number. The center seed has its own `seed_env`.

## Harvest and freeze on one button

K2 is a manual birth at a random angle/radius. K3 carries two gestures separated by
hold time: a **tap** (released under 0.4s) runs `harvest` — a `clock.run` coroutine
that walks every living petal in turn, retriggering them 60ms apart, reading the
whole standing field out as an arpeggio; a **hold** (past 0.4s) toggles `frozen`,
which suspends growth so a particular bloom can ring indefinitely. K1 is a held
modifier that turns E2 into an octave shift.

## The 3D render

This is where the second day of work went, and it's the most distinctive part of
the codebase. The flat 2D screen was replaced by a camera-driven 3D render. The
math lives in `lib/proj3d.lua`, a **pure-math module with no norns dependencies**,
which is why it can be unit-tested off-device (`test/proj3d_spec.lua` stubs nothing
norns-specific and just checks the projection directly with plain `lua`).

`proj3d` provides:

- `profile(r, stage)` — a per-stage dome height, peak at center falling off as
  `peak - curve * r * r`, with stage-indexed `PEAK`/`CURVE` tables (gentler domes
  for the early forms, fuller domes for phyllotaxis/flower).
- `world(angle, r, stage)` — lifts a petal onto the dome: spiral on the ground
  (x, z) plane, height from `profile`.
- `cam(yaw, pitch)` — precomputes the camera trig once per frame.
- `project(px, py, pz, cam)` — yaw-then-pitch rotation, perspective divide against
  `CAM_DIST`/`FOCAL`, near-plane culling, returning screen `(x, y)` plus a scale
  factor that drives both size and brightness.

The decision to keep all the 3D math in a dependency-free, tested module is the
notable architectural call: the geometry can be reasoned about and verified without
a norns in the loop.

`redraw` runs on a 1/30s metro and drives the camera **autonomously** — a
continuous yaw spin (`orbit_speed` deg/s, default 28, tunable in PARAMS) plus a
slow `sin`-driven pitch bob between ~17° and ~53° on a ~25s period. The header
comment notes this is deliberate: "auto-rotates on its own loop, no manual
control." It collects the seed and every petal as depth-tagged dots, sorts them
far-to-near (painter's algorithm) so near dots overlap far ones, and scales each
dot's brightness and radius by its perspective factor. Stage 6 draws a small 3D
ring around each petal; stage 7 draws the full pairwise wireframe underneath the
dots. A footer (the one place text survives) shows stage number/name, an asterisk
when frozen, an octave readout, and the live petal count.

## Gamepad support

A full gamepad layer is wired through norns' `gamepad` callbacks (the header memo
calls it an SN30-Pro-style mapping). The d-pad routes through modifier layers:
plain d-pad nudges octave/growth, while holding L2, R2, or X re-targets it to
cutoff/angle, amp/release, or pw/gain respectively. Face buttons birth (A), harvest
(B), freeze (Y), and step the stage (L1/R1). A small on-screen HUD box surfaces the
active modifier layer and its current values via `draw_hud`.

Two hardware quirks are handled explicitly and documented in comments: **L2/R2
button events are unreliable on the SN30 Pro's Xbox profile**, so the triggers are
read through `gamepad.analog` and toggled on a rising edge above a 0.2 threshold;
and X is treated as a momentary hold while L2/R2 latch as toggles, with prev-state
tracking to avoid clobbering.

## Stage 8 — torus mode (2026-06-15)

Stage 8 adds a qualitatively different sequencing model: instead of Fibonacci-indexed
retriggers, it puts a **flowing playhead** in charge of when voices fire.

**The geometry.** `Proj.world_torus(toroidal, poloidal, R, r)` maps each petal onto a
torus (major radius R=22, minor radius r=9 screen units); the petal's toroidal/poloidal
angles come from its golden-angle helix index, set in `birth` when `stage == 8`. The
**poloidal angle** (position around the tube) drives pitch exactly as the dome stages
do — normalized to 0..1, quantized to a JI scale degree via the `hz_for_petal` →
`hz_for_petal_torus` path. The **toroidal sector** (which third of the loop the petal sits
in) selects the octave band across a three-octave span (`OCT_SPAN = 3`). So the
spiral geometry still determines tuning; only the triggering rule changes.

`Proj.world_torus` is a pure-math function and is covered by unit tests in
`test/proj3d_spec.lua` alongside the existing `world` and `project` tests — no norns
stubs required, runnable as `lua test/proj3d_spec.lua`.

**The playhead.** The `playhead` (a meridian angle in degrees, 0..360) advances each
`clock.sync(1/4)` tick by `flow_speed * 360 / 16` (there are 16 ticks per bar), where
`flow_speed` is an integer 1–16 rev/bar (default 4). On each tick, every living petal
whose toroidal angle falls within the swept arc since the last tick is triggered with
a direct `engine.hz(hz_for_petal(p))` call (and `p.env` reset for the dot flash) — so
faster flow sweeps more petals per tick and slower flow spaces them further apart. A
full-revolution guard (`step >= 360`) fires every petal when one tick would sweep the
whole loop, so the max `flow_speed` is dense rather than silent.

**Controls.** K1 held + E3 adjusts `flow_speed` while in stage 8 (plain E3 still sets
growth rate). On the gamepad, the L2 layer's left/right d-pad directions set flow
speed. K3-hold (or gamepad Y) sets the `frozen` flag, which gates both the growth
births and the `playhead` advance — so the bloom and the playhead freeze together.

**Render.** The `redraw` path draws a faint torus wireframe (twelve poloidal
cross-section rings spaced around the loop) and a bright sweeping playhead ring at the
current `playhead` toroidal angle, via `Proj.world_torus`. Petals are depth-sorted and
rendered as scaled dots exactly as in the dome stages (the center seed dot is omitted —
a torus has no center). Camera auto-orbits at the same `orbit_speed` param.

**Design note.** The torus is the natural next step after the dome: a dome is an
open hemisphere, a torus closes it into a loop, and a loop invites a playhead. The
Fibonacci-period retriggers of stages 5–7 are emergent and somewhat chaotic; stage 8
trades that for a deterministic sweep that still derives all of its musical content
(pitch, octave, voice density) from the phyllotactic geometry. It is the same score,
read left-to-right instead of heard all at once.

## History

The git log shows the shape of the work:

- **2026-05-04** — `initial commit: anima v1`, then `add K1+E2 octave shift`.
- **2026-05-24** — a single dense day building out the 3D ambition: a design spec
  and implementation plan in `docs/superpowers/`, the proj3d dome profile and world
  placement, camera rotation and perspective projection, gamepad support with the
  d-pad modifier HUD, the auto-rotating dome render itself, README/spec updates, and
  a final tune toward a curvier dome and a faster default spin (28 deg/s).
- **2026-06-15** — torus mode: stage 8, `Proj.world_torus`, flow-speed playhead,
  K1+E3 and gamepad L2 controls, torus wireframe render, unit tests, docs.

So the second day was almost entirely about the 3D direction and the controller —
turning a flat generative sketch into a self-rotating dome you can also play from a
gamepad. The third day wrapped the dome into a torus and made the spiral itself the
step sequencer.

## Design guardrails

The identity is "phyllotaxis as polyrhythm": a golden-angle spiral that is
simultaneously the picture and the score, with Fibonacci-indexed periods producing
rhythm nobody sequenced. Detuning the golden angle (sunflower → weed) and the seven
named stages are the sanctioned ways to reshape the output. The camera is meant to
drive itself — the source explicitly rejects manual camera control in favor of the
autonomous orbit-and-bob — so any move toward hand-flown cameras, or toward a fixed
grid that severs rhythm from the geometry, would cut against the concept.
