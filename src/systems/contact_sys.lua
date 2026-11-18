-- src/systems/contact_sys.lua
-- The referee: only a system knows about both enemies and the player.
local enemies = require "src.game.enemies"
local player = require "src.game.player"

local M = {}

function M.update(self)
	local pl = self.player
	for _, e in ipairs(self.enemies) do
		if e.alive and enemies.is_touching(e, pl.x, pl.y, pl.radius) then
			local applied, died = player.take_damage(pl, e.contact_damage)
			if applied then
				print("Player HP: " .. pl.hp)
				if died then
					self.state = "dead"
					print("GAME OVER - press R to restart")
				end
				break
			end
		end
	end
end

return M