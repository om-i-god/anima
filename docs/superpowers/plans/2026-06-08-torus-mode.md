# Torus Mode (Stage 8) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an eighth anima stage, `torus`, where voices are distributed on a torus by a golden-angle helix and played by a sweeping meridian playhead (flow sequencer).

**Architecture:** `lib/proj3d.lua` gains a pure `world_torus(toroidal, poloidal)` placement function (unit-tested). `anima.lua` gains stage-8 state (per-petal `toroidal`/`poloidal`, a global `playhead`, a `flow_speed` param), a `beat_loop` trigger block, a `redraw` branch, and a control on K1+E3. Dome stages 1–7 are untouched; petals carry either the `angle/r` pair (dome) or `toroidal/poloidal` pair (torus) depending on the stage that birthed them.

**Tech Stack:** Lua, norns (PolyPerc engine, `screen`, `clock`, `metro`, `params`). Pure-lua unit tests via `lua test/*.lua`; norns code parse-checked with `luac -p`.

**Reference spec:** `docs/superpowers/specs/2026-06-07-torus-mode-design.md`

**Tunable constants (collected here; values tuned on-device later):**
- `R = 22` major radius, `r_minor = 9` minor radius (screen units)
- `poloidal_step = golden_angle * 2.5` helix tube-wrap increment
- `OCT_SPAN = 3` octave bands per toroidal revolution
- `flow_speed` default `4` revolutions/bar; `beat_loop` runs 16 ticks/bar

---

### Task 1: Torus placement math in proj3d

**Files:**
- Modify: `lib/proj3d.lua` (PEAK/CURVE arrays ~line 16-17; add `world_torus` after `world` ~line 31)
- Test: `test/proj3d_spec.lua` (append cases before the final `print`/`os.exit`)

- [ ] **Step 1: Write the failing tests**

Append these checks to `test/proj3d_spec.lua`, immediately before the final
`print(string.format("\n%d failure(s)", fails))` line:

```lua
-- world_torus: poloidal 0 sits on the outer equator (ringR = R + r)
do
  local R, rm = 22, 9
  local x0, y0, z0 = P.world_torus(0, 0, R, rm)
  check("torus tor0 pol0 -> +x outer", approx(x0, R + rm) and approx(z0, 0, 1e-6))
  check("torus pol0 -> y on equator", approx(y0, 0, 1e-6))
  -- poloidal 90 lifts to the top of the tube, radius back to R
  local x9, y9, z9 = P.world_torus(0, 90, R, rm)
  check("torus pol90 -> top y", approx(y9, rm))
  check("torus pol90 -> ringR == R", approx(x9, R, 1e-6) and approx(z9, 0, 1e-6))
  -- toroidal 90 swings the outer equator point onto +z
  local xt, _, zt = P.world_torus(90, 0, R, rm)
  check("torus tor90 -> +z", approx(xt, 0, 1e-6) and approx(zt, R + rm))
  -- every surface point stays within [R-r, R+r] of the vertical axis
  local xa, _, za = P.world_torus(217, 143, R, rm)
  local axis_dist = math.sqrt(xa * xa + za * za)
  check("torus point within tube band",
        axis_dist >= R - rm - 1e-6 and axis_dist <= R + rm + 1e-6)
end

-- PEAK/CURVE arrays cover all 8 stages (index-safety for stage 8)
check("PEAK has 8 entries", #P.PEAK == 8)
check("CURVE has 8 entries", #P.CURVE == 8)
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `lua test/proj3d_spec.lua`
Expected: FAIL — `attempt to call a nil value (field 'world_torus')`, and the PEAK/CURVE length checks fail (currently 7 entries each).

- [ ] **Step 3: Extend PEAK/CURVE and add `world_torus`**

In `lib/proj3d.lua`, change the arrays (currently 7 entries) to 8. Replace:

```lua
Proj.PEAK  = {8, 10, 11, 13, 20, 20, 18}
Proj.CURVE = {0.016, 0.018, 0.018, 0.020, 0.028, 0.028, 0.025}
```

with:

```lua
Proj.PEAK  = {8, 10, 11, 13, 20, 20, 18, 0}
Proj.CURVE = {0.016, 0.018, 0.018, 0.020, 0.028, 0.028, 0.025, 0.020}
```

(The 8th entries are index-safety only; stage 8 ignores the dome profile.)

Then add this function immediately after the existing `Proj.world` function
(after its closing `end`, ~line 31):

```lua
-- world position of a point on a torus surface centered at the origin.
-- toroidal = angle around the big loop (the hole); poloidal = angle around
-- the tube cross-section. R = major radius, r = minor (tube) radius.
function Proj.world_torus(toroidal_deg, poloidal_deg, R, r)
  local t = math.rad(toroidal_deg)
  local p = math.rad(poloidal_deg)
  local ringR = R + r * math.cos(p)
  return ringR * math.cos(t), r * math.sin(p), ringR * math.sin(t)
end
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `lua test/proj3d_spec.lua`
Expected: PASS — last line `0 failure(s)`.

- [ ] **Step 5: Commit**

```bash
git add lib/proj3d.lua test/proj3d_spec.lua
git commit -m "feat(proj3d): add world_torus placement + extend dome arrays to 8 stages

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 2: Stage-8 constants, name, and helix birth

**Files:**
- Modify: `anima.lua` (constants block ~line 20-22; `stage_names` ~line 24-28; `birth` ~line 73-88)

- [ ] **Step 1: Add torus constants and the 8th stage name**

In `anima.lua`, after `local MAX_PETALS = 24` (line 21), add:

```lua
local TORUS_R = 22        -- major radius (the loop)
local TORUS_r = 9         -- minor radius (the tube)
local OCT_SPAN = 3        -- octave bands per toroidal revolution
local playhead = 0        -- stage-8 flow meridian, degrees
local flow_speed = 4      -- revolutions per bar
```

Then add `"torus"` to `stage_names` so it has 8 entries:

```lua
local stage_names = {
  "monad", "vesica piscis", "triad",
  "seed of life", "phyllotaxis",
  "flower of life", "metatron's cube", "torus",
}
```

- [ ] **Step 2: Give `birth` a torus path**

Replace the entire `birth` function (lines 73-88) with a version that sets
`toroidal`/`poloidal` for stage 8 and keeps `angle`/`r` for dome stages:

```lua
local function birth(angle, r)
  if #petals >= MAX_PETALS then
    table.remove(petals, 1)
  end
  local idx = #petals + 1
  local fib = fibs[((idx - 1) % #fibs) + 1]
  local p = {
    angle = angle,
    r = r,
    fib_period = fib,
    phase = idx % math.max(1, fib),
    env = 1.0,
  }
  if stage == 8 then
    p.toroidal = (idx * golden_angle) % 360
    p.poloidal = (idx * golden_angle * 2.5) % 360
  end
  table.insert(petals, p)
  engine.hz(hz_for_petal(p))
end
```

Note: `hz_for_petal` is redefined in Task 3 to dispatch on stage, so this call
plays the correct pitch in either mode.

- [ ] **Step 3: Parse-check**

Run: `luac -p anima.lua`
Expected: no output (exit 0). A non-zero exit means a syntax error — fix before continuing.

- [ ] **Step 4: Commit**

```bash
git add anima.lua
git commit -m "feat(anima): add torus stage name, constants, and helix birth path

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 3: Torus pitch mapping

**Files:**
- Modify: `anima.lua` (`hz_for_petal` ~line 66-71)

- [ ] **Step 1: Split pitch logic into dome + torus, dispatched by stage**

Replace the `hz_for_petal` function (lines 66-71) with the following. It keeps the
dome formula intact and adds a torus variant where poloidal picks the scale degree
and the toroidal sector picks the octave band:

```lua
local function hz_for_petal_dome(p)
  local norm = (p.angle % 360) / 360
  local degree = (math.floor(norm * #scale) % #scale) + 1
  local oct = math.max(0, math.floor(p.r / 14))
  return root_hz * scale[degree] * (2 ^ (oct + octave_shift))
end

local function hz_for_petal_torus(p)
  local degree = (math.floor((p.poloidal % 360) / 360 * #scale) % #scale) + 1
  local oct = math.floor((p.toroidal % 360) / 360 * OCT_SPAN)
  return root_hz * scale[degree] * (2 ^ (oct + octave_shift))
end

local function hz_for_petal(p)
  if stage == 8 and p.toroidal then
    return hz_for_petal_torus(p)
  end
  return hz_for_petal_dome(p)
end
```

- [ ] **Step 2: Parse-check**

Run: `luac -p anima.lua`
Expected: no output (exit 0).

- [ ] **Step 3: Commit**

```bash
git add anima.lua
git commit -m "feat(anima): poloidal->degree, toroidal->octave pitch mapping for torus

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 4: Flow engine — param, sweep, and triggers

**Files:**
- Modify: `anima.lua` (`beat_loop` ~line 184-231; `params` block ~line 250-261)

- [ ] **Step 1: Add the `flow_speed` param**

In `init()`, after the `octave_shift` param (ends ~line 256, before the
`params:add_separator("camera")` line), add:

```lua
  params:add{type = "number", id = "flow_speed",
    name = "flow (rev/bar)",
    min = 1, max = 16, default = 4,
    action = function(v) flow_speed = v end}
```

- [ ] **Step 2: Add the stage-8 flow + trigger block to `beat_loop`**

Inside `beat_loop`'s `while true do` loop, add the following block immediately
after the existing phyllotactic-growth block (after its closing `end`, ~line 229,
and before the loop's final `end`). It advances the playhead each tick (unless
frozen) and fires every petal the playhead swept across, handling 360→0 wrap:

```lua
    -- stage 8: torus flow sequencer — playhead meridian sweeps, petals fire on crossing
    if stage == 8 then
      if not frozen then
        local step = flow_speed * 360 / 16   -- 16 ticks per bar
        local prev = playhead
        playhead = (playhead + step) % 360
        for _, p in ipairs(petals) do
          if p.toroidal then
            local crossed
            if prev <= playhead then
              crossed = (p.toroidal > prev and p.toroidal <= playhead)
            else
              -- wrapped past 360
              crossed = (p.toroidal > prev or p.toroidal <= playhead)
            end
            if crossed then
              engine.hz(hz_for_petal(p))
              p.env = 1.0
            end
          end
        end
      end
    end
```

Note: at this point stage-8 petals come only from K2/A births, because the
existing phyllotaxis growth block still guards on `stage == 5 or stage == 6`.
Task 5 extends that growth block to stage 8 so the helix grows autonomously.

- [ ] **Step 3: Parse-check**

Run: `luac -p anima.lua`
Expected: no output (exit 0).

- [ ] **Step 4: Commit**

```bash
git add anima.lua
git commit -m "feat(anima): torus flow sequencer with tempo-synced playhead + flow_speed param

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 5: Autonomous growth on the torus

**Files:**
- Modify: `anima.lua` (phyllotaxis growth block in `beat_loop` ~line 217-229)

- [ ] **Step 1: Extend growth to stage 8 with a torus-placed birth**

The existing growth block only handles stages 5 and 6 and places petals on the
ground spiral. Replace it (lines 217-229) so stage 8 also grows, birthing onto the
torus via `birth` (which already sets `toroidal`/`poloidal` when `stage == 8`):

```lua
    -- phyllotactic growth (dome stages 5/6) + torus growth (stage 8)
    if (stage == 5 or stage == 6 or stage == 8) and not frozen then
      local interval = math.max(1, math.floor(240 / growth_rate))
      if tick - last_birth_tick >= interval then
        last_birth_tick = tick
        if stage == 8 then
          if #petals < MAX_PETALS then
            birth(0, 0)   -- angle/r ignored; birth() sets toroidal/poloidal for stage 8
          end
        else
          local cap = (stage == 6) and 19 or MAX_PETALS
          if #petals < cap then
            local idx = #petals + 1
            local angle = (idx * golden_angle) % 360
            local r = math.sqrt(idx) * 5.5
            birth(angle, r)
          end
        end
      end
    end
```

Stage 8 now grows autonomously, and the `golden_angle` (E2) / `growth_rate` (E3)
dials shape and pace the helix exactly as in phyllotaxis. This block is the single
source of autonomous growth; manual K2/A births still work alongside it.

- [ ] **Step 2: Parse-check**

Run: `luac -p anima.lua`
Expected: no output (exit 0).

- [ ] **Step 3: Commit**

```bash
git add anima.lua
git commit -m "feat(anima): autonomous golden-angle growth on the torus surface

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 6: Flow-speed control on K1+E3

**Files:**
- Modify: `anima.lua` (`enc` ~line 320-327)

- [ ] **Step 1: Branch E3 on `k1_held` for flow speed**

Replace the `enc` function (lines 320-327) so E3 alone stays growth rate, and
K1+E3 adjusts flow speed:

```lua
function enc(n, d)
  if n == 1 then params:delta("stage", d)
  elseif n == 2 then
    if k1_held then params:delta("octave_shift", d)
    else params:delta("golden_angle_x10", d) end
  elseif n == 3 then
    if k1_held then params:delta("flow_speed", d)
    else params:delta("growth_rate", d) end
  end
end
```

- [ ] **Step 2: Parse-check**

Run: `luac -p anima.lua`
Expected: no output (exit 0).

- [ ] **Step 3: Commit**

```bash
git add anima.lua
git commit -m "feat(anima): K1+E3 adjusts torus flow speed

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 7: Stage-8 render branch

**Files:**
- Modify: `anima.lua` (`redraw` ~line 406-488)

- [ ] **Step 1: Draw the torus wireframe + playhead before the dots**

In `redraw`, the stage-7 wireframe block is drawn first (lines 418-433). Add a
stage-8 wireframe + playhead block right after it (after the `if stage == 7`
block's closing `end`, ~line 433). It draws faint poloidal rings around the loop
and a bright meridian at the current `playhead`:

```lua
  -- stage 8: faint torus wireframe + bright playhead meridian
  if stage == 8 then
    -- poloidal rings spaced around the big loop
    for ti = 0, 11 do
      local tor = ti * 30
      local pvx, pvy
      for pi = 0, 12 do
        local pol = pi * 30
        local wx, wy, wz = Proj.world_torus(tor, pol, TORUS_R, TORUS_r)
        local sx, sy = Proj.project(wx, wy, wz, cam)
        if sx and pvx then
          screen.level(2)
          screen.move(pvx, pvy); screen.line(sx, sy); screen.stroke()
        end
        pvx, pvy = sx, sy
      end
    end
    -- playhead meridian: the full poloidal ring at the current toroidal angle
    local hvx, hvy
    for pi = 0, 16 do
      local pol = pi * (360 / 16)
      local wx, wy, wz = Proj.world_torus(playhead, pol, TORUS_R, TORUS_r)
      local sx, sy = Proj.project(wx, wy, wz, cam)
      if sx and hvx then
        screen.level(8)
        screen.move(hvx, hvy); screen.line(sx, sy); screen.stroke()
      end
      hvx, hvy = sx, sy
    end
  end
```

- [ ] **Step 2: Place petal dots on the torus for stage 8**

In the dot-collection loop (lines 439-457), petal world positions currently always
come from `Proj.world(p.angle, p.r, stage)`. Make stage 8 use the torus placement,
and suppress the center seed dot (a torus has no central seed). Replace the dot
seed line plus the petal-position line.

Replace the seed-dot collection (lines 437-438):

```lua
  local dots = {}
  if stage ~= 8 then
    local ssx, ssy, sf = Proj.project(0, Proj.profile(0, stage), 0, cam)
    if ssx then dots[#dots + 1] = {x = ssx, y = ssy, f = sf, env = seed_env, seed = true} end
  end
```

Then replace the petal world-position line (line 440):

```lua
    local wx, wy, wz
    if stage == 8 and p.toroidal then
      wx, wy, wz = Proj.world_torus(p.toroidal, p.poloidal, TORUS_R, TORUS_r)
    else
      wx, wy, wz = Proj.world(p.angle, p.r, stage)
    end
```

(The existing `local wx, wy, wz = Proj.world(p.angle, p.r, stage)` becomes the
`else` branch above — do not leave the original `local` declaration in place or
`wx` will be redeclared.)

- [ ] **Step 3: Parse-check**

Run: `luac -p anima.lua`
Expected: no output (exit 0).

- [ ] **Step 4: Commit**

```bash
git add anima.lua
git commit -m "feat(anima): render torus wireframe, sweeping playhead, and surface dots

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 8: Gamepad + HUD flow-speed layer

**Files:**
- Modify: `anima.lua` (`hid_dpad` ~line 107-127; `HUD_LAYERS` ~line 149-153)

- [ ] **Step 1: Route flow speed onto the L2 layer's vertical axis**

The L2 modifier layer currently maps up/down to `cutoff` and left/right to
`golden_angle_x10`. Repurpose its left/right to `flow_speed` (keeping up/down on
cutoff). In `hid_dpad`, replace the `if ctl_l2 then` branch (lines 111-113):

```lua
  if ctl_l2 then
    if axis == "Y" then params:delta("cutoff", d)
    else params:delta("flow_speed", d) end
```

- [ ] **Step 2: Update the HUD label table**

In `HUD_LAYERS` (lines 149-153), change the L2 layer's `lr` entry from the golden
angle to flow speed:

```lua
local HUD_LAYERS = {
  l2 = { label="L2", ud={"cut","cutoff"}, lr={"flow","flow_speed"} },
  r2 = { label="R2", ud={"amp","amp"},    lr={"rel","release"} },
  x  = { label="X",  ud={"pw","pw"},      lr={"gain","gain"} },
}
```

- [ ] **Step 3: Add a `flow_speed` formatter to `fmt_val`**

In `fmt_val` (lines 130-147), add a branch so the HUD shows flow speed cleanly.
Add before the final `return tostring(v)`:

```lua
  elseif id == "flow_speed" then
    return string.format("%dx", math.floor(v))
```

- [ ] **Step 4: Parse-check**

Run: `luac -p anima.lua`
Expected: no output (exit 0).

- [ ] **Step 5: Commit**

```bash
git add anima.lua
git commit -m "feat(anima): expose flow speed on gamepad L2 layer + HUD

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

### Task 9: Documentation

**Files:**
- Modify: `anima.lua` (header comment ~line 1-14)
- Modify: `README.md`
- Modify: `DEVLOG.md`

- [ ] **Step 1: Note the new stage in the script header**

In the comment header of `anima.lua` (lines 1-14), update the description to
mention the eighth stage and the K1+E3 flow control. Replace the body lines
(2-14) so they read:

```lua
-- sacred geometry of life
--
-- a single seed unfolds
-- through eight stages,
-- placing voices on the
-- golden-angle spiral —
-- the eighth wraps it onto
-- a torus, swept by a
-- flowing playhead.
--
-- E1 stage of life
-- E2 golden angle (×0.1°)
-- E3 growth rate
-- K1+E3 torus flow speed
-- K2 birth a petal
-- K3 harvest (arpeggio)
-- K3 hold to freeze growth
```

- [ ] **Step 2: Document stage 8 in README and DEVLOG**

Add a short section to `README.md` describing stage 8 (torus: golden-angle helix,
poloidal→pitch, toroidal→octave, playhead flow sequencer, K1+E3 flow speed), and
add a dated entry to `DEVLOG.md` summarizing the torus mode addition. Match the
existing prose style of each file (read the surrounding sections first).

- [ ] **Step 3: Parse-check + run unit tests one final time**

Run: `luac -p anima.lua && lua test/proj3d_spec.lua`
Expected: no parse output, then `0 failure(s)`.

- [ ] **Step 4: Commit**

```bash
git add anima.lua README.md DEVLOG.md
git commit -m "docs: document torus mode (stage 8)

Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>"
```

---

## Final verification (after all tasks)

- [ ] `luac -p anima.lua` exits 0 (no syntax errors).
- [ ] `lua test/proj3d_spec.lua` prints `0 failure(s)`.
- [ ] On-device playtest (non-blocking, per project convention): E1 reaches stage 8
      "torus"; petals grow as a helix on the donut; the bright playhead meridian
      sweeps and triggers voices as it crosses petals; K1+E3 changes flow speed;
      K3-hold freezes both growth and flow; the camera auto-orbits.

## Notes for the implementer

- Stages 1–7 must behave exactly as before — verify the dome render and pitch are
  unchanged after Tasks 3, 5, and 7 (the shared `birth`, `hz_for_petal`, growth,
  and dot-collection code all branch on `stage`).
- norns SynthDef/engine code is unchanged (still PolyPerc), so no SYSTEM > RESTART
  is needed; a normal script reload picks up these Lua changes.
