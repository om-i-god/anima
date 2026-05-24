# anima — 8BitDo SN30 Pro Controller Support

**Date:** 2026-05-09  
**Scope:** Add USB gamepad control to anima norns script via the `hid` library. All existing norns hardware controls (keys, encoders) remain unchanged.

---

## Overview

Connect an 8BitDo SN30 Pro via USB and control all of anima's parameters without touching the norns hardware. Three modifier buttons (L2, R2, X) shift the D-pad into different parameter layers. A corner HUD appears on screen while any modifier is held, showing the active layer and live param values.

---

## Button Mapping

### Base layer (no modifier)

| Input       | Action                        |
|-------------|-------------------------------|
| L1          | Stage down (1→7 wrapping)     |
| R1          | Stage up (7→1 wrapping)       |
| D-pad L/R   | Octave down / up              |
| D-pad U/D   | Growth rate nudge             |
| A           | Birth a petal (same as K2)    |
| B           | Harvest / arpeggio (K3 tap)   |
| Y           | Freeze toggle (K3 hold)       |

### L2 held

| D-pad | Param        |
|-------|--------------|
| U/D   | Cutoff       |
| L/R   | Golden angle |

### R2 held

| D-pad | Param   |
|-------|---------|
| U/D   | Amp     |
| L/R   | Release |

### X held

| D-pad | Param |
|-------|-------|
| U/D   | Pw    |
| L/R   | Gain  |

**root_hz is intentionally excluded** — left to params menu only.

---

## Screen HUD

When L2, R2, or X is held, a small box appears in the top-right corner of the 128×64 OLED:

```
                            ┌──────┐
                            │  L2  │
                            │↕1.4k │
                            │↔137° │
                            └──────┘
```

- Line 1: modifier name (`L2` / `R2` / `X`)
- Line 2: `↕` + U/D param name + current value (short-formatted)
- Line 3: `↔` + L/R param name + current value (short-formatted)
- Box disappears on modifier release

Base-layer changes (stage, octave, growth rate) reflect in the existing footer — no extra HUD needed.

### Value formatting

| Param        | Format example |
|--------------|----------------|
| cutoff (hz)  | `1.4k` / `800` |
| golden angle | `137°`         |
| amp          | `0.4`          |
| release      | `2.5s`         |
| pw           | `50%`          |
| gain         | `1.0`          |

---

## Architecture

### HID connection

Use `hid.connect(1)` in `init()` to attach to the first connected USB HID device (the SN30 Pro). Store the device reference in a module-level local. Set `device.event` to the handler function.

If no HID device is found at init time, fail silently — norns hardware controls continue working normally.

### Event handler

```
hid.event(typ, code, val)
  typ=1 (EV_KEY): button press/release — update modifier state or fire actions
  typ=3 (EV_ABS): D-pad axes (HAT0X code=16, HAT0Y code=17), val = -1/0/1
  typ=0 (EV_SYN): ignore
```

D-pad events with val=0 (center) are ignored. val=-1 = left/up, val=1 = right/down.

### Modifier state

Three booleans: `ctl_l2`, `ctl_r2`, `ctl_x`. Set true on button press (val=1), false on release (val=0). Only one modifier should be active at a time in practice; if multiple are held simultaneously the priority order is L2 > R2 > X.

### Nudge deltas

D-pad nudges call `params:delta(id, delta)` — the same mechanism the encoders use, so all param min/max clamping is inherited automatically.

Nudges use `params:delta(id, delta)`. For `type="control"` params (controlspec), delta is in controlspec units — norns handles scaling. For `type="number"` params, delta is the raw integer step.

Suggested delta magnitudes (tunable):

| Param              | Delta per press | Notes              |
|--------------------|-----------------|---------------------|
| cutoff             | 1               | controlspec (exp)  |
| golden_angle_x10   | 5               | = 0.5° per press   |
| amp                | 1               | controlspec        |
| release            | 1               | controlspec        |
| pw                 | 1               | controlspec        |
| gain               | 1               | controlspec        |
| growth_rate        | 1               | integer (1–60)     |
| octave_shift       | 1               | integer (−3 to 3)  |

### HID button codes (SN30 Pro, dinput mode)

Exact codes must be confirmed with a short discovery print at first run. Expected Linux EV_KEY codes:

| Button | Expected code |
|--------|---------------|
| A      | 304           |
| B      | 305           |
| X      | 307           |
| Y      | 308           |
| L1     | 310           |
| R1     | 311           |
| L2     | 312           |
| R2     | 313           |

D-pad: EV_ABS type=3, HAT0X code=16, HAT0Y code=17.

These codes are standard Linux gamepad assignments and are very likely correct, but a one-time `print(typ, code, val)` in the event handler can verify before shipping.

---

## Code structure

All HID logic lives in `anima.lua` — no separate file needed. Changes:

1. `local hid = require 'hid'` at top, alongside engine declaration
2. Three modifier booleans added to state section
3. `local function hid_connect()` — connects device, assigns event handler
4. `local function hid_dpad(axis, val)` — routes D-pad events through modifier state to `params:delta`
5. `local function hid_button(code, val)` — handles modifier state + action buttons
6. `local function draw_hud()` — renders corner box; called from `redraw()` when any modifier is true
7. `hid_connect()` called at end of `init()`

Existing `key()`, `enc()`, and `redraw()` functions are unchanged except `redraw()` gains a `draw_hud()` call at the end.
