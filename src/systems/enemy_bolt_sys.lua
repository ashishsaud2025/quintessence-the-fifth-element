local combat = require "src.game.combat"
local level = require "src.game.level"
local contact_sys = require "src.systems.contact_sys"
local visuals = require "src.view.visuals"

local M = {}

function M.update(self, dt)
	local pl = self.player
	local lv = self.room.level
	for i = #self.enemy_bolts, 1, -1 do
		local b = self.enemy_bolts[i]
		local alive = combat.update_bolt(b, dt)
		if alive and not level.is_solid(lv, b.x, b.y) then
			local dx, dy = b.x - pl.x, b.y - pl.y
			if dx * dx + dy * dy < (pl.radius + b.radius) ^ 2 then
				contact_sys.hurt(self, b.power)
				alive = false
			end
		else
			alive = false
		end

		if alive then
			visuals.sync_bolt(b)
		else
			visuals.remove_bolt(b)
			table.remove(self.enemy_bolts, i)
		end
	end
end

return M
