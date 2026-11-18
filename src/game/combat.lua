-- src/game/combat.lua
-- Pure logic: no go.* or factory.* in here. The game script moves the pictures.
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
		radius = 8,
		ttl = 5.0,
		hit = false,
	}
end

-- Move the bolt one step. Returns true while it should stay alive.
function M.update_bolt(p, dt)
	p.x = p.x + p.vx * dt
	p.y = p.y + p.vy * dt
	p.ttl = p.ttl - dt
	return p.ttl > 0 and not p.hit
end

-- Works on ANYTHING with hp and alive (enemies and the player).
-- The only place HP changes and the only place something is marked dead.
-- Returns true if this hit killed it.
function M.apply_damage(target, amount)
	if not target or not target.alive then return false end
	target.hp = target.hp - amount
	target.flash_timer = 0.2
	if target.hp <= 0 then
		target.hp = 0
		target.alive = false
		return true
	end
	return false
end

-- Touching when the centres are closer than the two radii added together.
function M.bolt_hits(p, enemy)
	local dx = p.x - enemy.x
	local dy = p.y - enemy.y
	return math.sqrt(dx * dx + dy * dy) < p.radius + enemy.radius
end

return M