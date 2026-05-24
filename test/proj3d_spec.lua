-- plain-lua unit tests for anima/lib/proj3d
-- run from ~/dev/anima:  lua test/proj3d_spec.lua
package.path = package.path .. ";./lib/?.lua"
local P = require("proj3d")

local fails = 0
local function check(name, cond)
  if cond then print("ok   - " .. name)
  else print("FAIL - " .. name); fails = fails + 1 end
end
local function approx(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end

-- profile: dome peaks at center, recedes at the rim
check("profile center above rim", P.profile(0, 5) > P.profile(25, 5))
check("profile center is the peak value", approx(P.profile(0, 5), P.PEAK[5]))

-- world: angle 0 lies on +x axis, angle 90 on +z axis, both at ground radius
do
  local x0, y0, z0 = P.world(0, 10, 5)
  check("world angle 0 -> +x", approx(x0, 10) and approx(z0, 0, 1e-6))
  check("world height matches profile", approx(y0, P.profile(10, 5)))
  local x9, _, z9 = P.world(90, 10, 5)
  check("world angle 90 -> +z", approx(x9, 0, 1e-6) and approx(z9, 10))
end

-- camera trig: identity at yaw=0, pitch=0
do
  local c = P.cam(0, 0)
  check("cam identity yaw", approx(c.cosY, 1) and approx(c.sinY, 0))
  check("cam identity pitch", approx(c.cosP, 1) and approx(c.sinP, 0))
end

-- project: origin maps to screen center with scale FOCAL/CAM_DIST
do
  local cam = P.cam(0, 0)
  local sx, sy, f = P.project(0, 0, 0, cam)
  check("project origin -> center x", approx(sx, P.CX))
  check("project origin -> center y", approx(sy, P.CY))
  check("project origin scale", approx(f, P.FOCAL / P.CAM_DIST))
end

-- depth: nearer points (negative z) are larger than farther ones
do
  local cam = P.cam(0, 0)
  local _, _, fNear = P.project(0, 0, -20, cam)
  local _, _, fFar  = P.project(0, 0,  20, cam)
  check("nearer scale > farther scale", fNear > fFar)
end

-- near-plane cull: a point at/behind the camera returns nil
do
  local cam = P.cam(0, 0)
  check("cull behind near plane", P.project(0, 0, -P.CAM_DIST, cam) == nil)
end

-- perspective: equal world-x, farther point compresses toward center x
do
  local cam = P.cam(0, 0)
  local sxNear = P.project(10, 0, -20, cam)
  local sxFar  = P.project(10, 0,  20, cam)
  check("farther compresses toward center",
        math.abs(sxFar - P.CX) < math.abs(sxNear - P.CX))
end

print(string.format("\n%d failure(s)", fails))
os.exit(fails == 0 and 0 or 1)
