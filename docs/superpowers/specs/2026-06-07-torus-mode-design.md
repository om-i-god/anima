# anima — stage 8: torus mode (design)

Date: 2026-06-07
Status: approved, pending implementation plan

## Summary

Add an eighth stage to anima, `torus`, as the first member of a new geometry
*family* that breaks from the dome/spiral render of stages 1–7. Voices are
distributed on the surface of a torus by golden-angle phyllotaxis (a helix
wrapping the tube) and played by a continuously sweeping meridian playhead — the
torus spins the sequence past the listener. This preserves anima's DNA (golden
angle, growth rate, JI scale, fibonacci-indexed petals) while introducing a
genuinely new rhythmic engine and a new 3D form.

## Motivation

The torus is the canonical "energy / life" form of sacred geometry, on-theme for
"anima — sacred geometry of life." It is the smallest possible departure from the
existing renderer (`proj3d` already projects arbitrary 3D points; only a new world
placement function is needed) yet yields the largest payoff: coupled angular
motion gives a flowing, never-repeating sequencer that the static dome cannot.

## Design decisions (settled during brainstorming)

- **Family direction:** new geometry family (not a new dome stage).
- **First family member:** torus.
- **Integration:** append as **stage 8** (E1 reaches it after metatron's cube).
  Single "unfolding" dial preserved; render branches per stage as it already does
  for stages 6 (rings) and 7 (wireframe).
- **Sound mapping:** **flow sequencer** — poloidal angle drives pitch; points
  circulate toroidally and sound as they cross a fixed playhead meridian.
- **Distribution:** **golden-angle helix** — each new petal advances toroidal by
  the golden angle and poloidal by a coupled increment.

## Data model

A torus centered at the origin with major radius `R` (loop) and minor radius `r`
(tube). Constants tuned on-device; start near `R ≈ 22`, `r ≈ 9` (screen units),
sized to sit comfortably in the existing camera frame.

Petals reuse the current `{fib_period, phase, env}` fields and add two:

```
p = {
  toroidal = <deg>,   -- position around the big loop (the hole)
  poloidal = <deg>,   -- position around the tube cross-section
  fib_period, phase,  -- retained for compatibility; unused as a trigger in this mode
  env = 1.0,
}
```

`p.angle` / `p.r` are not used in stage 8. To avoid a second petal schema, stage 8
births populate `toroidal`/`poloidal` and the stage-8 code paths read those; the
dome paths (stages 1–7) continue to read `angle`/`r`. A petal carries whichever
pair its birthing stage set.

### Birth: golden-angle helix

For the *n*-th petal (n = current index):

```
toroidal = (n * golden_angle) % 360
poloidal = (n * poloidal_step) % 360
```

`golden_angle` is the existing param (E2, default 137.5°), so E2 still reshapes the
distribution. `poloidal_step` is a coupled constant that makes the helix wrap the
tube several times per loop; start near `golden_angle * 2.5` and tune on-device.
Growth uses the existing `growth_rate` (E3) and `MAX_PETALS` cap, same as
phyllotaxis.

## Sound mapping

- **Pitch:** poloidal angle → JI scale degree, mirroring `hz_for_petal` but fed by
  `poloidal` instead of `angle`:
  `degree = floor((poloidal % 360)/360 * #scale) % #scale + 1`.
- **Octave band:** toroidal sector → octave, so one playhead revolution sweeps up
  and back down through ~2–3 registers:
  `oct = floor((toroidal % 360)/360 * OCT_SPAN)`, plus global `octave_shift`.
  Start `OCT_SPAN = 3`; tune.
- A stage-8 variant `hz_for_petal_torus(p)` implements the above; the existing
  `hz_for_petal` is unchanged.

## Flow engine

A global `playhead` (toroidal degrees) advances a fixed step each `beat_loop`
tick. `beat_loop` already runs `clock.sync(1/4)`, so the flow is tempo-synced.

- New param **`flow_speed`** = revolutions per bar (number, e.g. min 1, max 16,
  default 4). Per-tick step = `flow_speed * 360 / 16` degrees (16 sixteenth-ticks
  per bar).
- **Trigger:** each tick, any petal whose `toroidal` lies in the arc swept by the
  playhead since the previous tick fires: `engine.hz(hz_for_petal_torus(p))` and
  `p.env = 1.0`. Handle wrap-around at 360→0.
- `frozen` (K3-hold / Y) now also pauses the playhead in addition to freezing
  growth. Manual births (K2 / A) and harvest (K3 / B) still work while frozen.

The stage-8 trigger block lives alongside the existing stage-5/6 growth and
stage-7 metatron blocks inside `beat_loop`, guarded by `stage == 8`.

## Render (stage 8 branch in `redraw`)

- New pure function `Proj.world_torus(toroidal_deg, poloidal_deg) → x, y, z` in
  `lib/proj3d.lua`:
  ```
  t = rad(toroidal); p = rad(poloidal)
  ringR = R + r * cos(p)
  x = ringR * cos(t)
  y = r * sin(p)
  z = ringR * sin(t)
  ```
  No norns dependency; unit-tested like the existing `profile`/`world`.
- Reuse the existing collect → painter's-sort (`f` ascending) → draw-dots pipeline.
  For stage 8, petal world positions come from `world_torus` instead of `world`;
  brightness/size still derive from `env` and depth `f`.
- Faint torus wireframe for legibility (analogous to stage-6 rings / stage-7
  edges): a handful of poloidal rings spaced around the loop, drawn at a low level.
- Playhead drawn as a brighter sweeping arc/meridian at the current `playhead`
  angle. Petals it crosses already flash via `env = 1`.
- Camera keeps auto-orbiting (the donut reads best in motion). The center seed dot
  is omitted in stage 8 (a torus has no central seed); footer/HUD unchanged.

## Controls

- **E1** stage — reaches 8; `stage_names[8] = "torus"`. Extend `Proj.PEAK`/`CURVE`
  arrays with an 8th entry even though stage 8 ignores the dome profile (keeps
  index-safety; values unused).
- **E2** golden angle — reshapes the helix.
- **E3** growth rate — births onto the torus.
- **K1+E3** → **flow speed** (E3 alone stays growth rate; K1+E2 stays octave shift
  everywhere). Implemented in `enc` by branching on `k1_held` for n==3.
- **K2 / A** birth a petal; **K3 / B** harvest arpeggio; **K3-hold / Y** freeze
  (now also pauses flow).
- **Gamepad:** add `flow_speed` to one existing d-pad modifier layer (e.g. an
  unused axis on the L2 or R2 layer) and to the HUD layer table.

## Out of scope (YAGNI)

- Other geometry families (platonic solids, merkaba, harmonograph) — separate
  future specs.
- A top-level family switch / second navigation layer — stage 8 append is enough
  for one family member.
- Coupled dual-rotation playback and fibonacci self-pulsing on the torus — the
  flow sequencer replaces them in this mode.
- Per-petal independent toroidal speeds.

## Testing

- `lib/proj3d` torus math: extend the existing pure-lua test in `test/` with
  `world_torus` cases (known angle → known point; tube radius bounds).
- On-device playtest (per project convention, not blocking): confirm the playhead
  triggers read musically at several `flow_speed` values, the helix is legible,
  and freeze pauses flow.

## Files touched

- `lib/proj3d.lua` — add `Proj.world_torus`; extend `PEAK`/`CURVE` to 8 entries.
- `anima.lua` — stage 8 name; petal `toroidal`/`poloidal` fields; `birth` helix
  path; `hz_for_petal_torus`; `playhead` state + `flow_speed` param; `beat_loop`
  trigger block; `redraw` stage-8 branch; `enc` K1+E3; gamepad/HUD layer entry;
  `frozen` pauses flow.
- `test/` — torus projection cases.
- `README.md` / `DEVLOG.md` — document stage 8.
