# anima 3D — design

**Date:** 2026-05-24
**Status:** approved (brainstorm), pending spec review

## Goal

Replace anima's flat 2D screen render with a camera-driven 3D view. The
phyllotactic spiral becomes a living seed-head (a dome) that slowly orbits in
space; stage 7's metatron lines become a genuine rotating wireframe
polyhedron. Sound, params, clock logic, gamepad mappings, and the musical
mapping are unchanged — this is a visual overhaul plus two camera controls.

The flat render is replaced outright (preserved in git history), not kept as a
toggle.

## Constraints

- Target: norns OLED, 128×64, 16 grey levels, Lua, ~30fps via `metro`.
- Single file (`anima.lua`), following the existing norns-script convention.
- No change to: `engine` (PolyPerc), the `beat_loop` clock, sound mapping
  (`hz_for_petal`, fib pulses, metatron interval triggers), the gamepad
  modifier-layer logic, or the footer/gamepad HUD.

## Architecture

A small, isolated 3D layer added to `anima.lua`:

- **`cam` state** — read from params each frame: `yaw` (auto-advancing),
  `pitch` (tilt). Precomputed `sin/cos` once per frame, not per point.
- **`project(x, y, z) → sx, sy, scale`** — pure function of the frame's
  camera. Applies yaw rotation (around vertical axis), pitch rotation, then
  perspective. Returns screen coords + a depth `scale` factor, or `nil` if the
  point is behind the near plane.
- **petal `z`/height** — each petal gets a world height set at `birth()` from
  the stage profile.
- **rewritten `redraw()`** — build drawable list → depth-sort → draw.

## World model & coordinates

Petals keep `angle` (azimuth) and `r` (radial distance). World position places
the spiral on the ground plane with a height:

```
px = r * cos(angle)
pz = r * sin(angle)
py = profile(r)          -- dome height
```

Camera transform (yaw Y around vertical axis, then pitch P):

```
-- yaw
x1 = px*cosY - pz*sinY
z1 = px*sinY + pz*cosY
y1 = py
-- pitch
y2 = y1*cosP - z1*sinP
z2 = y1*sinP + z1*cosP
x2 = x1
-- perspective
depth = CAM_DIST + z2
if depth <= NEAR then return nil end
f  = FOCAL / depth
sx = 64 + x2*f
sy = 32 - y2*f
scale = f          -- drives dot size + brightness
```

Default view: `pitch ≈ 35°` (a 3/4 view of the dome), slowly spinning via
auto-orbit.

Constants to tune on-device: `CAM_DIST`, `FOCAL`, `NEAR`, dome height/curvature.

## Stage profiles — the "both forms" payoff

One paraboloid dome `profile(r)` (center pops toward viewer, rim recedes, like
a real seed head), with per-stage treatment:

- **1–4 (monad → seed of life):** gentle dome so the classic forms still read,
  but tilt in 3D.
- **5 phyllotaxis:** full dome — the living sunflower head, the showcase.
- **6 flower of life:** dome + each petal draws a small 3D ring (≤6 points)
  tangent to the surface → overlapping circles in 3D. Rings only on visible
  petals; capped resolution.
- **7 metatron's cube:** petals as vertices; the existing pairwise connecting
  lines projected in 3D → a rotating wireframe polyhedron. Far lines dimmed by
  mean endpoint depth; lines with either endpoint culled are skipped.

## Camera controls

**Revised during implementation (2026-05-24):** the planned manual K1 combos
were dropped in favour of a fully **autonomous camera** — it rotates on its own
loop with no input. This kept the encoder mappings unchanged and made the view
feel alive by default.

- **Yaw** advances continuously by `orbit_speed` each frame (scaled to the
  ~30fps redraw, so deg/s reads true).
- **Pitch** bobs on a slow sine: `TILT_BASE ± TILT_AMP` over a ~25s period,
  so the dome tilts between near-top-down and a shallower angle as it spins.
- `enc()` and all key/gamepad mappings are unchanged.

One new param:

- `orbit (deg/s)` — default 18, range 0…120 (spin speed; tilt bob is internal).

## Render pipeline & depth cues

1. Build a drawable list (center seed + each petal): project each point; skip
   culled ones.
2. **Sort far-to-near** (painter's algorithm) so near dots overlap far ones.
3. Draw each: brightness = current `env`-based level × depth nearness (near
   brighter); radius = `(0.8 + env*1.3) * scaleNorm`, floored at ~0.5px.
4. Metatron lines (stage 7) drawn underneath, projected, depth-dimmed.
5. Footer (stage name, octave, petal count) and gamepad HUD render in flat 2D
   screen space — unchanged.

`scaleNorm` is `scale` normalized against a reference so brightness/size land
in a usable range across the dome; reference value tuned on-device.

## CPU budget

- ≤24 petals + 1 seed = 25 points: trivial projection + sort.
- Stage 7: ≤276 line-pairs (`C(24,2)`) — the existing cost plus one
  precomputed `sin/cos` per frame. Fine at 30fps.
- Stage 6 rings: capped resolution (≤6 pts), visible petals only.

## What's removed

The current flat `redraw()` body (direct `cos/sin` to `CENTER_X/CENTER_Y`) is
replaced by the projected pipeline. Preserved in git history.

## Out of scope

- No synth/engine changes.
- No new gamepad bindings (camera lives on norns K1 combos per user choice).
- No 2D/3D toggle.
- Stage-specific bespoke solids beyond the dome + metatron wireframe + flower
  rings (Approach B) are not pursued.

## Testing

Manual on-device (white norns, `192.168.1.99` at home). Deploy with
`scp -i ~/.ssh/norns`. Verify each stage 1–7 renders and orbits, K1 combos
steer orbit/tilt, frame rate holds at busy stages (7 with 24 petals), and the
footer/HUD still read correctly. `luac -p` for syntax before deploy.
