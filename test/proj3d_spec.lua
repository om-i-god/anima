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

print(string.format("\n%d failure(s)", fails))
os.exit(fails == 0 and 0 or 1)
