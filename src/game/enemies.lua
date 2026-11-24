local data = require "src.core.data"
local status = require "src.game.status"
local T = data.TUNING

local M = {}

M.ENEMY_TYPES = {
	wisp = { hp = 20, speed = 90, contact_damage = 8, radius = 12, art = "tc_wisp", scale = 2 },
}

function M.spawn(etype, arena_w, arena_h)
	local t = M.ENEMY_TYPES[etype]
	local edge = math.random(4)
	local x, y
	if edge == 1 then x = math.random(0, arena_w); y = arena_h
	elseif edge == 2 then x = arena_w; y = math.random(0, arena_h)
	elseif edge == 3 then x = math.random(0, arena_w); y = 0
	else x = 0; y = math.random(0, arena_h) end

	return {
		type = etype,
		id = nil,
		x = x, y = y,
		vx = 0, vy = 0,
		hp = t.hp, max_hp = t.hp,
		speed = t.speed,
		contact_damage = t.contact_damage,
		radius = t.radius,
		alive = true,
		flash_timer = 0,
		statuses = {},
		burn_timer = 0,
		wander_angle = 0, wander_timer = 0,
	}
end

-- blinded enemies drift in a random direction instead of chasing
function M.update_wisp(e, player_x, player_y, dt, blinded)
	if not (status.has(e, "stun") or status.has(e, "root")) then
		local speed = e.speed
		if status.has(e, "slow") then speed = speed * data.STATUSES.slow.speed_mul end

		local dx, dy
		if blinded then
			e.wander_timer = e.wander_timer - dt
			if e.wander_timer <= 0 then
				e.wander_angle = math.random() * 2 * math.pi
				e.wander_timer = 1
			end
			dx, dy = math.cos(e.wander_angle), math.sin(e.wander_angle)
		else
			dx, dy = player_x - e.x, player_y - e.y
			local dist = math.sqrt(dx * dx + dy * dy)
			if dist > 0 then dx, dy = dx / dist, dy / dist end
		end
		e.x = e.x + dx * speed * dt
		e.y = e.y + dy * speed * dt
	end

	e.x = e.x + e.vx * dt
	e.y = e.y + e.vy * dt
	local keep = math.max(0, 1 - dt * T.KNOCKBACK_DECAY)
	e.vx, e.vy = e.vx * keep, e.vy * keep
end

function M.is_touching(enemy, player_x, player_y, player_radius)
	local dx = enemy.x - player_x
	local dy = enemy.y - player_y
	return math.sqrt(dx * dx + dy * dy) < enemy.radius + player_radius
end

return M
