-- anima
-- sacred geometry of life
--
-- a single seed unfolds
-- through seven stages,
-- placing voices on the
-- golden-angle spiral.
--
-- E1 stage of life
-- E2 golden angle (×0.1°)
-- E3 growth rate
-- K2 birth a petal
-- K3 harvest (arpeggio)
-- K3 hold to freeze growth

engine.name = "PolyPerc"

local PHI = (1 + math.sqrt(5)) / 2
local CENTER_X, CENTER_Y = 64, 32
local MAX_PETALS = 24

local stage = 5
local stage_names = {
  "monad", "vesica piscis", "triad",
  "seed of life", "phyllotaxis",
  "flower of life", "metatron's cube",
}

local golden_angle = 137.5
local growth_rate = 6
local frozen = false
local k3_held_at = 0
local k1_held = false
local octave_shift = 0

local petals = {}
local seed_env = 0
local last_birth_tick = 0
local tick = 0

-- fibonacci-derived just intonation
local scale = {1/1, 9/8, 5/4, 4/3, 3/2, 5/3, 15/8}
local root_hz = 110
local fibs = {1, 1, 2, 3, 5, 8, 13, 21}

-- controller modifier state
-- L2/R2 are analog triggers → toggle on rising edge (avoids drift)
-- X is a face button → hold
local ctl_l2 = false
local ctl_r2 = false
local ctl_x  = false
local _l2_prev = false
local _r2_prev = false
local _btn_pressed = {}

local function hz_for_petal(p)
  local norm = (p.angle % 360) / 360
  local degree = (math.floor(norm * #scale) % #scale) + 1
  local oct = math.max(0, math.floor(p.r / 14))
  return root_hz * scale[degree] * (2 ^ (oct + octave_shift))
end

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
  table.insert(petals, p)
  engine.hz(hz_for_petal(p))
end

local function stage_init(s)
  petals = {}
  last_birth_tick = 0
  if s == 1 then
    seed_env = 1.0
  elseif s == 2 then
    birth(0, 20); birth(180, 20)
  elseif s == 3 then
    birth(90, 22); birth(210, 22); birth(330, 22)
  elseif s == 4 then
    for i = 0, 5 do birth(i * 60, 22) end
  end
end

-- D-pad routing through modifier layers
-- axis='X' (left/right), axis='Y' (up/down); sign=-1/1
-- convention: right/up = positive delta
local function hid_dpad(axis, sign)
  if sign == 0 then return end
  local d = (axis == "Y") and -sign or sign

  if ctl_l2 then
    if axis == "Y" then params:delta("cutoff", d)
    else params:delta("golden_angle_x10", d * 5) end

  elseif ctl_r2 then
    if axis == "Y" then params:delta("amp", d)
    else params:delta("release", d) end

  elseif ctl_x then
    if axis == "Y" then params:delta("pw", d)
    else params:delta("gain", d) end

  else
    if axis == "X" then params:delta("octave_shift", d)
    else params:delta("growth_rate", d) end
  end
end

-- short value strings for HUD
local function fmt_val(id)
  local v = params:get(id)
  if id == "cutoff" then
    if v >= 1000 then return string.format("%.1fk", v / 1000)
    else return string.format("%d", math.floor(v)) end
  elseif id == "golden_angle_x10" then
    return string.format("%.1f", v / 10) .. "°"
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

  screen.level(0)
  screen.rect(bx, by, bw, bh)
  screen.fill()

  screen.level(4)
  screen.rect(bx, by, bw, bh)
  screen.stroke()

  screen.level(15)
  screen.move(bx + bw / 2, by + 8)
  screen.text_center(layer.label)

  screen.level(9)
  screen.move(bx + 3, by + 16)
  screen.text("↕ " .. layer.ud[1] .. " " .. fmt_val(layer.ud[2]))

  screen.move(bx + 3, by + 23)
  screen.text("↔ " .. layer.lr[1] .. " " .. fmt_val(layer.lr[2]))
end

local function beat_loop()
  while true do
    clock.sync(1/4)
    tick = tick + 1

    seed_env = math.max(0, seed_env - 0.04)
    if tick % 16 == 0 then seed_env = 1.0 end

    for _, p in ipairs(petals) do
      p.env = math.max(0, p.env - 0.07)
    end

    -- petal voices pulse at fibonacci-indexed periods
    for _, p in ipairs(petals) do
      local period = math.max(1, p.fib_period * 2)
      if (tick + p.phase) % period == 0 then
        engine.hz(hz_for_petal(p))
        p.env = 1.0
      end
    end

    -- metatron's cube: lines between petals sound as intervals
    if stage == 7 and #petals >= 2 and tick % 6 == 0 then
      local a = petals[math.random(#petals)]
      local b = petals[math.random(#petals)]
      if a ~= b then
        engine.hz(hz_for_petal(a))
        engine.hz(hz_for_petal(b))
        a.env = 1.0; b.env = 1.0
      end
    end

    -- phyllotactic growth
    if (stage == 5 or stage == 6) and not frozen then
      local interval = math.max(1, math.floor(240 / growth_rate))
      if tick - last_birth_tick >= interval then
        last_birth_tick = tick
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
end

function init()
  params:add_separator("anima")

  params:add{type = "number", id = "stage", name = "stage",
    min = 1, max = 7, default = 5,
    action = function(v) stage = v; stage_init(v) end}

  params:add{type = "number", id = "growth_rate",
    name = "growth (births/min)",
    min = 1, max = 60, default = 6,
    action = function(v) growth_rate = v end}

  params:add{type = "number", id = "golden_angle_x10",
    name = "angle (x0.1 deg)",
    min = 900, max = 1800, default = 1375,
    action = function(v) golden_angle = v / 10 end}

  params:add{type = "number", id = "root_hz", name = "root hz",
    min = 55, max = 440, default = 110,
    action = function(v) root_hz = v end}

  params:add{type = "number", id = "octave_shift", name = "octave",
    min = -3, max = 3, default = 0,
    action = function(v) octave_shift = v end}

  params:add_separator("voice")
  params:add{type = "control", id = "amp", name = "amp",
    controlspec = controlspec.new(0, 1, 'lin', 0, 0.4, ''),
    action = function(v) engine.amp(v) end}
  params:add{type = "control", id = "release", name = "release",
    controlspec = controlspec.new(0.1, 8, 'lin', 0, 2.5, 's'),
    action = function(v) engine.release(v) end}
  params:add{type = "control", id = "cutoff", name = "cutoff",
    controlspec = controlspec.new(50, 12000, 'exp', 0, 1400, 'hz'),
    action = function(v) engine.cutoff(v) end}
  params:add{type = "control", id = "pw", name = "pw",
    controlspec = controlspec.new(0, 100, 'lin', 0, 50, '%'),
    action = function(v) engine.pw(v / 100) end}
  params:add{type = "control", id = "gain", name = "gain",
    controlspec = controlspec.new(0, 4, 'lin', 0, 1, ''),
    action = function(v) engine.gain(v) end}

  params:bang()
  stage_init(stage)

  clock.run(beat_loop)

  redraw_metro = metro.init()
  redraw_metro.event = function() redraw() end
  redraw_metro.time = 1/30
  redraw_metro:start()
end

function key(n, z)
  if n == 1 then
    k1_held = (z == 1)
  elseif n == 2 and z == 1 then
    local angle = math.random() * 360
    local r = 12 + math.random() * 22
    birth(angle, r)
  elseif n == 3 then
    if z == 1 then
      k3_held_at = util.time()
      clock.run(function()
        clock.sleep(0.4)
        if k3_held_at > 0 then frozen = not frozen end
      end)
    else
      if util.time() - k3_held_at < 0.4 then
        clock.run(function()
          for _, p in ipairs(petals) do
            engine.hz(hz_for_petal(p))
            p.env = 1.0
            clock.sleep(0.06)
          end
        end)
      end
      k3_held_at = 0
    end
  end
end

function enc(n, d)
  if n == 1 then params:delta("stage", d)
  elseif n == 2 then
    if k1_held then params:delta("octave_shift", d)
    else params:delta("golden_angle_x10", d) end
  elseif n == 3 then params:delta("growth_rate", d)
  end
end

-- controller: D-pad
function gamepad.dpad(axis, sign)
  hid_dpad(axis, sign)
end

-- controller: face buttons + bumpers
-- L2/R2 button events unreliable on SN30 Pro Xbox profile; handled in gamepad.analog
function gamepad.button(button, state)
  local pressed = state == true or state == 1

  -- X is a hold modifier: track both press and release
  if button == "X" then
    ctl_x = pressed
    return
  end

  -- L2/R2 come through analog — ignore their button events to avoid clobbering toggle state
  if button == "L2" or button == "R2" then return end

  -- fire actions only on rising edge
  local prev = _btn_pressed[button] or false
  _btn_pressed[button] = pressed
  if not (pressed and not prev) then return end

  if button == "A" then
    local angle = math.random() * 360
    local r = 12 + math.random() * 22
    birth(angle, r)

  elseif button == "B" then
    clock.run(function()
      for _, p in ipairs(petals) do
        engine.hz(hz_for_petal(p))
        p.env = 1.0
        clock.sleep(0.06)
      end
    end)

  elseif button == "Y" then
    frozen = not frozen

  elseif button == "L1" then
    params:delta("stage", -1)

  elseif button == "R1" then
    params:delta("stage", 1)
  end
end

-- controller: analog triggers → L2/R2 toggle on rising edge
function gamepad.analog(sensor_axis, val, half_reso)
  if sensor_axis == "triggerleft" then
    local now = (val / half_reso) > 0.2
    if now and not _l2_prev then
      if ctl_l2 then
        ctl_l2 = false
      else
        ctl_l2 = true
        ctl_r2 = false
      end
    end
    _l2_prev = now

  elseif sensor_axis == "triggerright" then
    local now = (val / half_reso) > 0.2
    if now and not _r2_prev then
      if ctl_r2 then
        ctl_r2 = false
      else
        ctl_r2 = true
        ctl_l2 = false
      end
    end
    _r2_prev = now
  end
end

function redraw()
  screen.clear()
  screen.aa(0)

  -- metatron lines under everything else
  if stage == 7 then
    for i = 1, #petals do
      for j = i + 1, #petals do
        local pa, pb = petals[i], petals[j]
        local ax = CENTER_X + pa.r * math.cos(math.rad(pa.angle))
        local ay = CENTER_Y + pa.r * math.sin(math.rad(pa.angle))
        local bx = CENTER_X + pb.r * math.cos(math.rad(pb.angle))
        local by = CENTER_Y + pb.r * math.sin(math.rad(pb.angle))
        screen.level(2)
        screen.move(ax, ay); screen.line(bx, by); screen.stroke()
      end
    end
  end

  -- the seed at center
  screen.level(math.floor(4 + seed_env * 11))
  screen.circle(CENTER_X, CENTER_Y, 1.5)
  screen.fill()

  -- petals
  for _, p in ipairs(petals) do
    local x = CENTER_X + p.r * math.cos(math.rad(p.angle))
    local y = CENTER_Y + p.r * math.sin(math.rad(p.angle))
    local lvl = math.floor(3 + p.env * 12)
    screen.level(lvl)
    screen.circle(x, y, 1.2 + p.env * 1.3)
    screen.fill()
  end

  -- footer
  screen.level(frozen and 8 or 4)
  screen.move(2, 62)
  screen.text(stage .. " " .. stage_names[stage] .. (frozen and " *" or ""))
  if octave_shift ~= 0 then
    screen.level(k1_held and 12 or 6)
    screen.move(108, 62)
    screen.text_right((octave_shift > 0 and "+" or "") .. octave_shift .. "oct")
  end
  screen.level(frozen and 8 or 4)
  screen.move(126, 62)
  screen.text_right(#petals)

  draw_hud()

  screen.update()
end

function cleanup()
  if redraw_metro then redraw_metro:stop() end
end
