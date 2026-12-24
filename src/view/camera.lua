-- The camera sits slightly closer than the whole room, leans toward the player and shakes on
-- big hits. A door is never allowed to slide out of view, whichever way it leans.
local data = require "src.core.data"
local level = require "src.game.level"
local T = data.TUNING

local M = {}

local CX, CY = T.ARENA_W / 2, T.ARENA_H / 2
local ZOOM = T.CAMERA_ZOOM
local HALF_W, HALF_H = CX / ZOOM, CY / ZOOM
-- how far a door's centre must stay inside the edge of the picture. A side door is always seen
-- whole; the top and bottom doors share a picture shorter than the room, so they may lose a little.
local INSET_X, INSET_Y = level.TS / 2, level.TS / 4

M.x, M.y = CX, CY
local base_x, base_y = CX, CY
local shake, clock = 0, 0

local function keep_in(center, half, inset, at)
	return math.max(at + inset - half, math.min(at - inset + half, center))
end

-- where the camera wants to be for a player at (px, py); doors is a list of { x, y }
function M.target(px, py, doors)
	local x, y = CX + (px - CX) * T.CAMERA_LEAN, CY + (py - CY) * T.CAMERA_LEAN
	for _, door in ipairs(doors) do
		x, y = keep_in(x, HALF_W, INSET_X, door.x), keep_in(y, HALF_H, INSET_Y, door.y)
	end
	return x, y
end

-- looks straight at a point; the slide between two rooms moves the camera itself
function M.look_at(x, y)
	base_x, base_y = x, y
	M.x, M.y, shake = x, y, 0
end

function M.snap(px, py, doors)
	M.look_at(M.target(px, py, doors))
end

-- strength is in pixels; a weaker shake never cuts a stronger one short
function M.shake(strength)
	shake = math.max(shake, math.min(strength, T.SHAKE_MAX))
end

function M.update(dt, px, py, doors)
	local tx, ty = M.target(px, py, doors)
	local k = 1 - math.exp(-T.CAMERA_FOLLOW * dt)
	base_x, base_y = base_x + (tx - base_x) * k, base_y + (ty - base_y) * k
	clock = clock + dt
	M.x = base_x + shake * math.sin(clock * 71)
	M.y = base_y + shake * math.sin(clock * 57 + 1.3)
	shake = shake * math.exp(-T.SHAKE_DECAY * dt)
	if shake < 0.2 then shake = 0 end
end

-- between room coordinates and the 960x640 artboard the HUD and the pointer use
function M.to_screen(x, y)
	return (x - M.x) * ZOOM + CX, (y - M.y) * ZOOM + CY
end

function M.to_world(x, y)
	return (x - CX) / ZOOM + M.x, (y - CY) / ZOOM + M.y
end

function M.apply()
	msg.post("@render:", "camera", { x = M.x, y = M.y, zoom = ZOOM })
end

return M
