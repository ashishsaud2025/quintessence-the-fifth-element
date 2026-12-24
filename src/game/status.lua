local data = require "src.core.data"
local T = data.TUNING

local M = {}

function M.has(target, name)
	return target.statuses[name] ~= nil
end

-- a stun cannot be renewed, nor follow another too soon
function M.resists(target, name)
	return name == "stun" and (target.statuses.stun ~= nil or (target.stun_guard or 0) > 0)
end

-- a repeated status refreshes its timer instead of stacking; mul lengthens it (Ancient Catalyst)
function M.apply(target, names, mul)
	for _, name in ipairs(names) do
		if not M.resists(target, name) then
			target.statuses[name] = data.STATUSES[name].duration * (mul or 1)
			if name == "burn" then target.burn_timer = 0 end
		end
	end
end

function M.update(target, dt)
	if target.stun_guard then target.stun_guard = math.max(0, target.stun_guard - dt) end
	for name, left in pairs(target.statuses) do
		left = left - dt
		target.statuses[name] = left > 0 and left or nil
		if name == "stun" and left <= 0 then target.stun_guard = target.stun_rest end
	end
end

function M.burn_damage(target, dt)
	if not target.statuses.burn then return 0 end
	target.burn_timer = target.burn_timer + dt
	local total = 0
	while target.burn_timer >= T.BURN_TICK do
		target.burn_timer = target.burn_timer - T.BURN_TICK
		total = total + data.STATUSES.burn.dps
	end
	return total
end

function M.knockback(target, from_x, from_y, strength, toward)
	local dx, dy = target.x - from_x, target.y - from_y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist == 0 then dx, dy, dist = 1, 0, 1 end
	if toward then dx, dy = -dx, -dy end
	target.vx = dx / dist * strength
	target.vy = dy / dist * strength
end

function M.on_hit(target, names, from_x, from_y, mul)
	M.apply(target, names, mul)
	for _, name in ipairs(names) do
		if name == "push" or name == "pull" then
			M.knockback(target, from_x, from_y, data.STATUSES[name].knockback, name == "pull")
			return
		end
	end
end

return M
