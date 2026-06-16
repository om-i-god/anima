-- anima/lib/proj3d.lua
-- pure 3D projection math for anima's screen render.
-- no norns dependencies; unit-testable with plain lua.

local Proj = {}

-- screen + camera constants (tune on-device)
Proj.CX, Proj.CY = 64, 32
Proj.CAM_DIST = 95     -- camera distance from origin along the view axis
Proj.FOCAL    = 95     -- focal length in px (~= CAM_DIST -> unit object near screen-scale)
Proj.NEAR     = 4      -- near clip; points at/behind this are culled

-- per-stage dome shape: peak height at center, curvature falloff.
-- index = stage (1..8). gentle dome for the classic early forms,
-- full dome for phyllotaxis/flower, vertices-on-dome for metatron;
-- stage 8 (torus) ignores profile() and uses Proj.world_torus instead.
Proj.PEAK  = {8, 10, 11, 13, 20, 20, 18, 0}
Proj.CURVE = {0.016, 0.018, 0.018, 0.020, 0.028, 0.028, 0.025, 0.020}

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

-- world position of a point on a torus surface centered at the origin.
-- toroidal = angle around the big loop (the hole); poloidal = angle around
-- the tube cross-section. R = major radius, r = minor (tube) radius.
function Proj.world_torus(toroidal_deg, poloidal_deg, R, r)
  local t = math.rad(toroidal_deg)
  local p = math.rad(poloidal_deg)
  local ringR = R + r * math.cos(p)
  return ringR * math.cos(t), r * math.sin(p), ringR * math.sin(t)
end

-- precompute camera trig once per frame
function Proj.cam(yaw_rad, pitch_rad)
  return {
    cosY = math.cos(yaw_rad),  sinY = math.sin(yaw_rad),
    cosP = math.cos(pitch_rad), sinP = math.sin(pitch_rad),
  }
end

-- project a world point through the camera.
-- returns sx, sy, scale  (scale = perspective factor, drives size + brightness)
-- returns nil if the point is behind the near plane.
function Proj.project(px, py, pz, cam)
  -- yaw about the vertical (Y) axis
  local x1 = px * cam.cosY - pz * cam.sinY
  local z1 = px * cam.sinY + pz * cam.cosY
  local y1 = py
  -- pitch about the horizontal (X) axis
  local y2 = y1 * cam.cosP - z1 * cam.sinP
  local z2 = y1 * cam.sinP + z1 * cam.cosP
  local x2 = x1
  -- perspective divide
  local depth = Proj.CAM_DIST + z2
  if depth <= Proj.NEAR then return nil end
  local f = Proj.FOCAL / depth
  return Proj.CX + x2 * f, Proj.CY - y2 * f, f
end

return Proj
