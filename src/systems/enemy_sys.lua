local enemies = require "src.game.enemies"
local status = require "src.game.status"
local visuals = require "src.view.visuals"

local M = {}

function M.update(self, dt)
	local pl = self.player
	local hidden = status.has(pl, "hide_self")
	for i = #self.enemies, 1, -1 do
		local e = self.enemies[i]
		if e.alive then
			enemies.update_wisp(e, pl.x, pl.y, dt, hidden or status.has(e, "blind"))
			e.flash_timer = math.max(0, e.flash_timer - dt)
			visuals.sync_enemy(e, enemies.ENEMY_TYPES[e.type].scale)
		else
			visuals.remove(e.id)
			table.remove(self.enemies, i)
		end
	end
end

return M
