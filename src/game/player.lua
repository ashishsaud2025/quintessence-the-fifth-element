local combat = require "src.game.combat"
local status = require "src.game.status"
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
		statuses = {},
		dash = { time = 0, cd = 0, dx = 0, dy = 0 },
	}
end

-- returns whether the damage landed, and whether it killed the player
function M.take_damage(pl, amount)
	if not pl.alive or pl.invuln > 0 then return false, false end
	local died = combat.apply_damage(pl, amount)
	pl.invuln = T.INVULN_TIME
	return true, died
end

function M.update(pl, dt)
	pl.invuln = math.max(0, pl.invuln - dt)
	pl.flash_timer = math.max(0, pl.flash_timer - dt)
	pl.dash.cd = math.max(0, pl.dash.cd - dt)
	status.update(pl, dt)
end

-- true if the dash started; the direction does not need to be a unit vector
function M.start_dash(pl, dx, dy)
	local d = pl.dash
	if d.cd > 0 or d.time > 0 then return false end
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 0.001 then dx, dy, len = 1, 0, 1 end
	d.dx, d.dy = dx / len, dy / len
	d.time = T.DASH_TIME
	d.cd = T.DASH_COOLDOWN
	pl.invuln = math.max(pl.invuln, T.DASH_TIME + 0.12)
	return true
end

-- false when paying would leave less than min_hp
function M.spend_health(pl, cost, min_hp)
	if pl.hp - cost < min_hp then return false end
	pl.hp = pl.hp - cost
	return true
end

function M.move(pl, keys, dt)
	local d = pl.dash
	if d.time > 0 then
		d.time = d.time - dt
		pl.x = util.clamp(pl.x + d.dx * T.DASH_SPEED * dt, T.ARENA_MARGIN, T.ARENA_W - T.ARENA_MARGIN)
		pl.y = util.clamp(pl.y + d.dy * T.DASH_SPEED * dt, T.ARENA_MARGIN, T.ARENA_H - T.ARENA_MARGIN)
		return
	end

	local dx = (keys.right and 1 or 0) - (keys.left and 1 or 0)
	local dy = (keys.up and 1 or 0) - (keys.down and 1 or 0)
	if dx ~= 0 and dy ~= 0 then
		dx, dy = dx * 0.7071, dy * 0.7071
	end
	pl.x = util.clamp(pl.x + dx * T.PLAYER_SPEED * dt, T.ARENA_MARGIN, T.ARENA_W - T.ARENA_MARGIN)
	pl.y = util.clamp(pl.y + dy * T.PLAYER_SPEED * dt, T.ARENA_MARGIN, T.ARENA_H - T.ARENA_MARGIN)
end

return M
