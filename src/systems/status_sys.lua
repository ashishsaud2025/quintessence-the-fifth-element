local data = require "src.core.data"
local combat = require "src.game.combat"
local status = require "src.game.status"
local T = data.TUNING

local M = {}

local function spread_burn(list)
	local range = T.SPREAD_RANGE
	for _, e in ipairs(list) do
		if e.alive and status.has(e, "spread") and status.has(e, "burn") then
			for _, other in ipairs(list) do
				if other ~= e and other.alive and not status.has(other, "burn") then
					local dx, dy = other.x - e.x, other.y - e.y
					if dx * dx + dy * dy < range * range then
						status.apply(other, { "burn" })
					end
				end
			end
		end
	end
end

function M.update(self, dt)
	for _, e in ipairs(self.enemies) do
		if e.alive then
			status.update(e, dt)
			local burn = status.burn_damage(e, dt)
			if burn > 0 then combat.apply_damage(e, burn) end
		end
	end
	spread_burn(self.enemies)
end

return M
