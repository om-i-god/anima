-- anima/lib/proj3d.lua
-- pure 3D projection math for anima's screen render.
-- no norns dependencies; unit-testable with plain lua.

local Proj = {}

-- per-stage dome shape: peak height at center, curvature falloff.
-- index = stage (1..7). gentle dome for the classic early forms,
-- full dome for phyllotaxis/flower, vertices-on-dome for metatron.
Proj.PEAK  = {6, 8, 9, 10, 16, 16, 14}
Proj.CURVE = {0.010, 0.012, 0.012, 0.013, 0.018, 0.018, 0.016}

-- dome height at radial distance r for a stage
function Proj.profile(r, stage)
  local peak  = Proj.PEAK[stage]  or Proj.PEAK[5]
  local curve = Proj.CURVE[stage] or Proj.CURVE[5]
  return peak - curve * r * r
end

-- world position of a petal: spiral on the ground (x,z) plane, height from profile
function Proj.world(angle_deg, r, stage)
  local a = math.rad(angle_deg)
  return r * math.cos(a), Proj.profile(r, stage), r * math.sin(a)
end

return Proj
