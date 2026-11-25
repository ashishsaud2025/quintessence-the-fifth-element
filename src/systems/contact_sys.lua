local data = require "src.core.data"
local enemies = require "src.game.enemies"
local player = require "src.game.player"
local status = require "src.game.status"

local M = {}

function M.update(self)
	local pl = self.player
	for _, e in ipairs(self.enemies) do
		if e.alive and not status.has(e, "stun") and enemies.is_touching(e, pl.x, pl.y, pl.radius) then
			local missed = status.has(e, "confuse") and math.random() < data.STATUSES.confuse.miss_chance
			if not missed then
				local applied, died = player.take_damage(pl, e.contact_damage)
				if applied then
					print("Player HP: " .. pl.hp)
					if died then
						self.state = "dead"
						print("GAME OVER - press Enter to restart")
					end
					break
				end
			end
		end
	end
end

return M
