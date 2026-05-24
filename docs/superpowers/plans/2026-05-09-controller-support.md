# SN30 Pro Controller Support — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add 8BitDo SN30 Pro USB gamepad control to anima.lua via norns' `hid` library, with three modifier layers (L2/R2/X) and a live corner HUD overlay.

**Architecture:** All changes live in `anima.lua`. A `hid_connect()` function called at end of `init()` attaches to the first USB HID device and registers an event handler. The handler routes EV_KEY button events and EV_ABS D-pad events through three modifier booleans (`ctl_l2`, `ctl_r2`, `ctl_x`) to `params:delta` calls. `draw_hud()` renders a corner box when any modifier is held; it is called at the end of the existing `redraw()` function.

**Tech Stack:** norns Lua, norns built-in `hid` library, existing PolyPerc engine (no changes)

**Deploy command** (used in every task that touches anima.lua):
```bash
scp /Users/omneo/dev/anima/anima.lua we@norns.local:/home/we/dust/code/anima/anima.lua
```
After deploying, navigate away from the script on norns and back to reload it. No SYSTEM > RESTART needed unless you change the engine.

---

## File Map

| File | Change |
|------|--------|
| `anima.lua` | All changes — ~80 lines added across 6 insertion points |

---

## Task 1: HID Code Discovery

**Purpose:** The exact Linux EV_KEY codes for the SN30 Pro's buttons must be confirmed before hardcoding them. L2/R2 may arrive as digital EV_KEY events or as analog EV_ABS events depending on the controller mode — this step reveals which.

**Files:**
- Modify: `anima.lua` (temporary, will be replaced in Task 2)

- [ ] **Step 1: Add temporary discovery handler to `init()`**

At the very end of `init()`, after `clock.run(beat_loop)` and the metro setup, add:

```lua
  -- TEMP: HID discovery — remove after recording codes
  local _dbg = hid.connect(1)
  if _dbg then
    _dbg.event = function(typ, code, val)
      if typ ~= 0 then -- ignore EV_SYN
        print("HID typ=" .. typ .. " code=" .. code .. " val=" .. val)
      end
    end
  end
```

Also add at the very top of the file, after `engine.name = "PolyPerc"`:

```lua
local hid = require 'hid'
```

- [ ] **Step 2: Deploy and load on norns**

```bash
scp /Users/omneo/dev/anima/anima.lua we@norns.local:/home/we/dust/code/anima/anima.lua
```

Navigate away from anima on norns and back to reload it. Open maiden (http://norns.local) to watch the REPL output.

- [ ] **Step 3: Record codes**

With maiden open, press each button on the SN30 Pro and record the output. Fill in this table:

| Button | typ | code | val (press) | val (release) |
|--------|-----|------|-------------|---------------|
| A      |     |      |             |               |
| B      |     |      |             |               |
| X      |     |      |             |               |
| Y      |     |      |             |               |
| L1     |     |      |             |               |
| R1     |     |      |             |               |
| L2     |     |      |             |               |
| R2     |     |      |             |               |
| D-pad left  |  |   |             |               |
| D-pad right |  |   |             |               |
| D-pad up    |  |   |             |               |
| D-pad down  |  |   |             |               |

Expected values (most common for SN30 Pro in D-input mode on Linux):
- Buttons: typ=1, A=304, B=305, X=307, Y=308, L1=310, R1=311, L2=312, R2=313
- D-pad: typ=3, HAT0X code=16 (left=-1, right=1), HAT0Y code=17 (up=-1, down=1)
- L2/R2 might instead be typ=3 (analog axis) with a press threshold around 128+

Note the actual values — you'll need them in Task 2.

- [ ] **Step 4: Remove discovery code**

Delete the `_dbg` block from `init()`. Leave the `local hid = require 'hid'` line — it stays permanently.

---

## Task 2: HID State Variables and Connect Function

**Files:**
- Modify: `anima.lua`

- [ ] **Step 1: Add `hid` require at top of file**

If not already present from Task 1, add after `engine.name = "PolyPerc"`:

```lua
local hid = require 'hid'
```

- [ ] **Step 2: Add modifier state variables**

In the state variable block (after `local k1_held = false` around line 30), add:

```lua
local ctl_l2 = false
local ctl_r2 = false
local ctl_x  = false
local hid_dev = nil
```

- [ ] **Step 3: Add button code constants and `hid_connect()` function**

Add these immediately after the modifier state variables (still in the state section). Replace codes with the values you recorded in Task 1 if they differ:

```lua
-- HID button codes (8BitDo SN30 Pro, D-input mode)
-- Update these if Task 1 discovery shows different values
local BTN_A  = 304
local BTN_B  = 305
local BTN_X  = 307
local BTN_Y  = 308
local BTN_L1 = 310
local BTN_R1 = 311
local BTN_L2 = 312
local BTN_R2 = 313
-- D-pad axes: EV_ABS type=3, HAT0X=16, HAT0Y=17
```

Then add `hid_connect()` after `stage_init` and before `beat_loop`:

```lua
local function hid_connect()
  hid_dev = hid.connect(1)
  if not hid_dev then return end
  hid_dev.event = function(typ, code, val)
    -- placeholder: will be filled in Tasks 3 and 4
  end
end
```

- [ ] **Step 4: Call `hid_connect()` at end of `init()`**

At the very end of `init()`, after `redraw_metro:start()`, add:

```lua
  hid_connect()
```

- [ ] **Step 5: Close device in `cleanup()`**

In the existing `cleanup()` function, add:

```lua
  if hid_dev then hid_dev:close() end
```

- [ ] **Step 6: Deploy and verify no errors**

```bash
scp /Users/omneo/dev/anima/anima.lua we@norns.local:/home/we/dust/code/anima/anima.lua
```

Reload on norns. Check maiden — no errors should appear. The script should run identically to before.

- [ ] **Step 7: Commit**

```bash
cd /Users/omneo/dev/anima
git add anima.lua
git commit -m "feat: add hid require, modifier state, connect skeleton"
```

---

## Task 3: Button Event Handler

**Files:**
- Modify: `anima.lua` — fill in `hid_dev.event` inside `hid_connect()`

- [ ] **Step 1: Add `hid_button()` function**

Add this function immediately before `hid_connect()`:

```lua
local function hid_button(code, val)
  -- modifier state
  if code == BTN_L2 then ctl_l2 = (val ~= 0); return end
  if code == BTN_R2 then ctl_r2 = (val ~= 0); return end
  if code == BTN_X  then ctl_x  = (val ~= 0); return end

  -- only fire actions on press (val=1), not release
  if val == 0 then return end

  if code == BTN_A then
    -- birth a petal (same as K2)
    local angle = math.random() * 360
    local r = 12 + math.random() * 22
    birth(angle, r)

  elseif code == BTN_B then
    -- harvest / arpeggio (same as K3 tap)
    clock.run(function()
      for _, p in ipairs(petals) do
        engine.hz(hz_for_petal(p))
        p.env = 1.0
        clock.sleep(0.06)
      end
    end)

  elseif code == BTN_Y then
    -- freeze toggle (same as K3 hold)
    frozen = not frozen

  elseif code == BTN_L1 then
    params:delta("stage", -1)

  elseif code == BTN_R1 then
    params:delta("stage", 1)
  end
end
```

**Note on L2/R2 as analog axes:** If your discovery in Task 1 showed L2/R2 as typ=3 (EV_ABS) rather than typ=1 (EV_KEY), you will handle them in the EV_ABS branch in Task 4 instead, using a threshold: `local pressed = val > 127`. Skip the L2/R2 lines in `hid_button` in that case.

- [ ] **Step 2: Wire into the event handler**

Replace the placeholder in `hid_connect()` with:

```lua
  hid_dev.event = function(typ, code, val)
    if typ == 1 then      -- EV_KEY
      hid_button(code, val)
    elseif typ == 3 then  -- EV_ABS — D-pad and analog axes
      -- hid_dpad added in Task 4
    end
  end
```

- [ ] **Step 3: Deploy and test buttons**

```bash
scp /Users/omneo/dev/anima/anima.lua we@norns.local:/home/we/dust/code/anima/anima.lua
```

Reload. Verify:
- A → a new petal appears
- B → all petals arpeggiate outward
- Y → growth freezes/unfreezes (footer shows `*`)
- L1/R1 → stage label in footer changes

- [ ] **Step 4: Commit**

```bash
git add anima.lua
git commit -m "feat: add hid button handler for actions and modifiers"
```

---

## Task 4: D-Pad Event Handler

**Files:**
- Modify: `anima.lua` — add `hid_dpad()`, fill in EV_ABS branch

- [ ] **Step 1: Add `hid_dpad()` function**

Add immediately before `hid_button()`:

```lua
local function hid_dpad(axis, val)
  -- axis: "lr" (left/right, val -1/1) or "ud" (up/down, val -1/1)
  -- For ud: val=-1=up, val=1=down. We treat up as positive delta, down as negative.
  local d = (axis == "ud") and -val or val

  if ctl_l2 then
    if axis == "ud" then params:delta("cutoff", d)
    else params:delta("golden_angle_x10", d * 5) end

  elseif ctl_r2 then
    if axis == "ud" then params:delta("amp", d)
    else params:delta("release", d) end

  elseif ctl_x then
    if axis == "ud" then params:delta("pw", d)
    else params:delta("gain", d) end

  else
    -- base layer
    if axis == "lr" then params:delta("octave_shift", d)
    else params:delta("growth_rate", d) end
  end
end
```

**Direction convention:** D-pad up = positive delta (higher value), D-pad down = negative delta. D-pad right = positive, left = negative. This matches encoder convention where clockwise = positive.

- [ ] **Step 2: Fill in the EV_ABS branch in the event handler**

Replace the comment in the `elseif typ == 3` branch:

```lua
    elseif typ == 3 then
      if code == 16 and val ~= 0 then       -- HAT0X: D-pad left/right
        hid_dpad("lr", val)
      elseif code == 17 and val ~= 0 then   -- HAT0Y: D-pad up/down
        hid_dpad("ud", val)
      end
      -- If L2/R2 were analog in your discovery (Task 1), handle them here:
      -- elseif code == L2_AXIS_CODE then ctl_l2 = (val > 127)
      -- elseif code == R2_AXIS_CODE then ctl_r2 = (val > 127)
    end
```

If L2/R2 were analog (EV_ABS), replace the placeholder lines above with the actual codes from your Task 1 table and delete the BTN_L2/BTN_R2 handling in `hid_button()`.

- [ ] **Step 3: Deploy and test D-pad**

```bash
scp /Users/omneo/dev/anima/anima.lua we@norns.local:/home/we/dust/code/anima/anima.lua
```

Reload. Verify:
- D-pad up/down (no modifier) → growth rate changes (petal birth speed changes)
- D-pad left/right (no modifier) → octave shifts (footer shows `+1oct` etc.)
- Hold L2 + D-pad up/down → cutoff changes (check maiden params or listen)
- Hold L2 + D-pad left/right → golden angle changes (petal spiral pattern shifts)
- Hold R2 + D-pad up/down → amp changes
- Hold R2 + D-pad left/right → release changes
- Hold X + D-pad up/down → pw changes
- Hold X + D-pad left/right → gain changes

- [ ] **Step 4: Commit**

```bash
git add anima.lua
git commit -m "feat: add hid d-pad handler with modifier layer routing"
```

---

## Task 5: Corner HUD Overlay

**Files:**
- Modify: `anima.lua` — add `fmt_val()`, `draw_hud()`, call in `redraw()`

- [ ] **Step 1: Add `fmt_val()` function**

Add before `hid_dpad()`:

```lua
local function fmt_val(id)
  local v = params:get(id)
  if id == "cutoff" then
    if v >= 1000 then return string.format("%.1fk", v / 1000)
    else return string.format("%d", math.floor(v)) end
  elseif id == "golden_angle_x10" then
    return string.format("%.1f", v / 10) .. "\xc2\xb0"  -- degree sign UTF-8
  elseif id == "amp" then
    return string.format("%.2f", v)
  elseif id == "release" then
    return string.format("%.1fs", v)
  elseif id == "pw" then
    return string.format("%d%%", math.floor(v))
  elseif id == "gain" then
    return string.format("%.1f", v)
  end
  return tostring(v)
end
```

- [ ] **Step 2: Add `draw_hud()` function**

Add after `fmt_val()`:

```lua
local HUD_LAYERS = {
  l2 = { label="L2", ud={"cut","cutoff"}, lr={"ang","golden_angle_x10"} },
  r2 = { label="R2", ud={"amp","amp"},    lr={"rel","release"} },
  x  = { label="X",  ud={"pw","pw"},      lr={"gain","gain"} },
}

local function draw_hud()
  local layer
  if ctl_l2 then layer = HUD_LAYERS.l2
  elseif ctl_r2 then layer = HUD_LAYERS.r2
  elseif ctl_x  then layer = HUD_LAYERS.x
  else return end

  local bx, by, bw, bh = 79, 1, 48, 24

  -- background fill to erase geometry underneath
  screen.level(0)
  screen.rect(bx, by, bw, bh)
  screen.fill()

  -- border
  screen.level(4)
  screen.rect(bx, by, bw, bh)
  screen.stroke()

  -- modifier label (centered)
  screen.level(15)
  screen.move(bx + bw / 2, by + 8)
  screen.text_center(layer.label)

  -- ud row
  screen.level(9)
  screen.move(bx + 3, by + 16)
  screen.text("\xe2\x86\x95 " .. layer.ud[1] .. " " .. fmt_val(layer.ud[2]))

  -- lr row
  screen.move(bx + 3, by + 23)
  screen.text("\xe2\x86\x94 " .. layer.lr[1] .. " " .. fmt_val(layer.lr[2]))
end
```

UTF-8 escape notes: `\xe2\x86\x95` = ↕, `\xe2\x86\x94` = ↔, `\xc2\xb0` = °. Norns' screen font supports these.

- [ ] **Step 3: Call `draw_hud()` at end of `redraw()`**

In the `redraw()` function, add one line at the very end before `screen.update()`:

```lua
  draw_hud()
  screen.update()
```

(Remove the existing bare `screen.update()` and replace both with the two lines above.)

- [ ] **Step 4: Deploy and test HUD**

```bash
scp /Users/omneo/dev/anima/anima.lua we@norns.local:/home/we/dust/code/anima/anima.lua
```

Reload. Verify:
- No modifier held → no box visible
- Hold L2 → top-right box appears showing `L2`, `↕ cut <value>`, `↔ ang <value>`
- Nudge cutoff with L2+D-pad up/down → value in box updates in real-time
- Release L2 → box disappears
- Repeat for R2 (shows amp, release) and X (shows pw, gain)
- Geometry (petals, lines) continues animating behind the box

- [ ] **Step 5: Commit**

```bash
git add anima.lua
git commit -m "feat: add hud overlay for active modifier layer"
```

---

## Task 6: Full Validation and Cleanup

**Files:**
- Modify: `anima.lua` — remove any leftover discovery/debug code

- [ ] **Step 1: Confirm no debug code remains**

Search for any `print(` calls or `_dbg` references:

```bash
grep -n "print\|_dbg" /Users/omneo/dev/anima/anima.lua
```

Expected: no output (no matches). If any appear, remove them.

- [ ] **Step 2: Confirm all analog L2/R2 comments are resolved**

```bash
grep -n "analog\|L2_AXIS\|R2_AXIS" /Users/omneo/dev/anima/anima.lua
```

Expected: no output. If you handled L2/R2 as analog, the placeholder comments should have been replaced with real codes. Delete any remaining placeholder comment lines.

- [ ] **Step 3: Final deploy**

```bash
scp /Users/omneo/dev/anima/anima.lua we@norns.local:/home/we/dust/code/anima/anima.lua
```

- [ ] **Step 4: Full mapping walkthrough on norns**

Go through every mapped control and confirm correct behavior:

| Control | Expected |
|---------|----------|
| L1 | Stage decrements (wraps 1→7) |
| R1 | Stage increments (wraps 7→1) |
| A | New petal born at random position |
| B | All petals arpeggiate in sequence |
| Y | Freeze toggles; `*` appears/disappears in footer |
| D-pad L/R | Octave shifts; footer shows `±Noct` |
| D-pad U/D | Growth rate changes; birth speed visibly changes |
| L2 + D-pad U/D | Cutoff changes; HUD shows live value |
| L2 + D-pad L/R | Golden angle shifts; spiral pattern changes |
| R2 + D-pad U/D | Amp changes; HUD shows live value |
| R2 + D-pad L/R | Release changes; HUD shows live value |
| X + D-pad U/D | Pw changes; HUD shows live value |
| X + D-pad L/R | Gain changes; HUD shows live value |
| Modifier released | HUD box disappears |
| Norns encoders/keys | All original controls still work as before |

- [ ] **Step 5: Final commit**

```bash
git add anima.lua
git commit -m "feat: complete SN30 Pro controller support with modifier layers and HUD"
```
