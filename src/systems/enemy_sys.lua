-- src/systems/enemy_sys.lua
local enemies = require "src.game.enemies"
local visuals = require "src.view.visuals"

local M = {}

function M.update(self, dt)
	local pl = self.player
	for i = #self.enemies, 1, -1 do
		local e = self.enemies[i]
		if e.alive then
			enemies.update_wisp(e, pl.x, pl.y, dt)
			e.flash_timer = math.max(0, e.flash_timer - dt)
			visuals.sync_enemy(e, enemies.ENEMY_TYPES[e.type].scale)
		else
			visuals.remove(e.id)
			table.remove(self.enemies, i)
		end
	end
end

return M