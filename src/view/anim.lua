-- The characters are single still sprites, so their motion is a scale, a small turn and a
-- pixel offset worked out from the clock. Only the picture moves: collision and AI do not see it.
local M = {}

local sin, abs = math.sin, math.abs

local function clamp(v, lo, hi)
	return math.max(lo, math.min(hi, v))
end

local function pose(sx, sy, rot, ox, oy)
	return {
		sx = clamp(sx, 0.5, 1.6), sy = clamp(sy, 0.5, 1.6), rot = clamp(rot, -0.35, 0.35),
		ox = clamp(ox, -4, 4), oy = clamp(oy, -4, 4),
	}
end

-- s: moving, dash, dy (dash direction), lean (-1 to 1, toward the aim)
function M.player(s, t)
	local lean = 0.06 * clamp(s.lean or 0, -1, 1)
	if s.dash then
		local tilt = s.dy < -0.3 and -0.14 or (s.dy > 0.3 and 0.14 or 0)
		return pose(1.3, 0.8, tilt + lean, 0, 1)
	elseif s.moving then
		local step = abs(sin(t * 9))
		return pose(1 + 0.08 * step, 1 - 0.08 * step, 0.05 * sin(t * 9) + lean, 0, 1.8 * step)
	end
	local breath = sin(t * 7.54)
	return pose(1 - 0.015 * breath, 1 + 0.02 * breath, lean, 0, 1.8 * breath)
end

local ENEMY = {}

function ENEMY.wisp(s, t)
	local bob = sin(t * 2.6)
	return 1 + 0.04 * bob, 1 - 0.04 * bob, 0.05 * sin(t * 1.3), 1.8 + 1.4 * sin(t * 1.9)
end

function ENEMY.slinger(s, t)
	local sway = sin(t * 2.2)
	local sx, sy, rot, oy = 1 + 0.02 * sway, 1 - 0.02 * sway, 0.07 * sway, 0.8 * sin(t * 3.1)
	if s.retreat then rot = rot - 0.1 end
	if s.fire then sx, sy, oy = sx * 1.16, sy * 1.08, oy + 1 end
	return sx, sy, rot, oy
end

function ENEMY.charger(s, t)
	if s.charging then return 1.2, 0.86, -0.1, 0 end
	if s.windup then return 1.1, 0.88, 0.08 * sin(t * 40), 0 end
	if s.moving then
		local step = abs(sin(t * 14))
		return 1 + 0.03 * step, 1 - 0.03 * step, 0, 1.6 * step
	end
	return 1 + 0.02 * sin(t * 2), 1 - 0.02 * sin(t * 2), 0, 0
end

function ENEMY.brute(s, t)
	if s.moving then
		local step = abs(sin(t * 8.98))
		return 1 + 0.06 * step, 1 - 0.1 * step, 0, 2.4 * step
	end
	return 1 + 0.02 * sin(t * 1.8), 1 - 0.02 * sin(t * 1.8), 0, 0
end

function ENEMY.splitter(s, t)
	local p = sin(t * 5)
	return 1 + 0.1 * p, 1 - 0.08 * p, 0, 1.2 * abs(p)
end

function ENEMY.boss(s, t)
	local breath = sin(t * 1.5)
	local sx, sy, rot = 1 + 0.05 * breath, 1 - 0.04 * breath, 0.02 * sin(t * 0.8)
	if s.charging or s.windup then sx, sy, rot = sx * 1.1, sy * 1.1, rot + 0.06 * sin(t * 22) end
	return sx, sy, rot, 1.5 + 1.5 * sin(t * 1.1)
end

local function idle(s, t)
	return 1 + 0.02 * sin(t * 2), 1 - 0.02 * sin(t * 2), 0, 0.6 * sin(t * 2.6)
end

-- s: moving, charging, windup, stunned, fire, retreat
function M.enemy(kind, s, t)
	local sx, sy, rot, oy = (ENEMY[kind] or idle)(s, t)
	local ox = 0
	if s.stunned then
		rot = rot + 0.1 * sin(t * 22)
		ox = 0.8 * sin(t * 30)
	end
	return pose(sx, sy, rot, ox, oy)
end

return M
