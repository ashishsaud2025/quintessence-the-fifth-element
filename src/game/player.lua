-- src/game/player.lua
-- Player rules. Pure logic: no go.* or factory.* here.
-- Player fields (contract): x, y, radius, hp, max_hp, alive, invuln, flash_timer
local combat = require "src.game.combat"
local data = require "src.core.data"
local util = require "src.core.util"
local T = data.TUNING

local M = {}

function M.new(x, y)
	return {
		x = x, y = y,
		radius = T.PLAYER_RADIUS,
		hp = T.PLAYER_HP, max_hp = T.PLAYER_HP,
		alive = true,
		invuln = 0,
		flash_timer = 0,
	}
end

-- Returns applied (did the damage land?), died.
function M.take_damage(pl, amount)
	if not pl.alive or pl.invuln > 0 then return false, false end
	local died = combat.apply_damage(pl, amount)
	pl.invuln = T.INVULN_TIME
	return true, died
end

-- Count the timers down.
function M.update(pl, dt)
	pl.invuln = math.max(0, pl.invuln - dt)
	pl.flash_timer = math.max(0, pl.flash_timer - dt)
end

-- Move from the held keys, inside the arena.
function M.move(pl, keys, dt)
	local dx = (keys.right and 1 or 0) - (keys.left and 1 or 0)
	local dy = (keys.up and 1 or 0) - (keys.down and 1 or 0)
	if dx ~= 0 and dy ~= 0 then
		dx, dy = dx * 0.7071, dy * 0.7071
	end
	pl.x = util.clamp(pl.x + dx * T.PLAYER_SPEED * dt, T.ARENA_MARGIN, T.ARENA_W - T.ARENA_MARGIN)
	pl.y = util.clamp(pl.y + dy * T.PLAYER_SPEED * dt, T.ARENA_MARGIN, T.ARENA_H - T.ARENA_MARGIN)
end

return M