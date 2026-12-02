local data = require "src.core.data"
local status = require "src.game.status"
local T = data.TUNING

local M = {}

function M.new_bolt(source_x, source_y, target_x, target_y, power, speed)
	local dx = target_x - source_x
	local dy = target_y - source_y
	local dist = math.sqrt(dx * dx + dy * dy)
	local vx, vy = 0, 0
	if dist > 0 then
		vx = dx / dist * speed
		vy = dy / dist * speed
	end
	return {
		kind = "bolt",
		x = source_x, y = source_y,
		vx = vx, vy = vy,
		power = power,
		radius = T.BOLT_RADIUS,
		ttl = T.BOLT_TTL,
		hit = false,
	}
end

function M.update_bolt(p, dt)
	p.x = p.x + p.vx * dt
	p.y = p.y + p.vy * dt
	p.ttl = p.ttl - dt
	return p.ttl > 0 and not p.hit
end

-- the only place hp changes; returns true if this hit killed the target
function M.apply_damage(target, amount)
	if not target or not target.alive then return false end
	target.hp = target.hp - amount
	target.flash_timer = 0.2
	if target.immortal then
		target.hp = target.max_hp
		return false
	end
	if target.hp <= 0 then
		target.hp = 0
		target.alive = false
		return true
	end
	return false
end

-- an enemy bolt reuses the player bolt shape; power is the damage it deals
function M.new_enemy_bolt(source_x, source_y, target_x, target_y, speed, damage)
	local b = M.new_bolt(source_x, source_y, target_x, target_y, damage, speed)
	b.kind = "enemy_bolt"
	b.radius = T.ENEMY_BOLT_RADIUS
	b.ttl = T.ENEMY_BOLT_LIFE
	return b
end

-- damage, then statuses and knockback away from (from_x, from_y); a hit of 0 only applies statuses
function M.hit(target, amount, names, from_x, from_y, status_mul)
	local died = false
	if amount > 0 then died = M.apply_damage(target, amount) end
	if not died then
		status.on_hit(target, names, from_x, from_y, status_mul)
	end
	return died
end

function M.bolt_hits(p, enemy)
	local dx = p.x - enemy.x
	local dy = p.y - enemy.y
	return math.sqrt(dx * dx + dy * dy) < p.radius + enemy.radius
end

return M
