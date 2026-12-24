local data = require "src.core.data"
local enemies = require "src.game.enemies"
local player = require "src.game.player"
local fx_sys = require "src.systems.fx_sys"
local sfx = require "src.core.sfx"
local status = require "src.game.status"
local camera = require "src.view.camera"

local M = {}

-- returns whether the damage landed
function M.hurt(self, amount)
	local pl = self.player
	local applied, died = player.take_damage(pl, amount)
	if applied then
		print("Player HP: " .. pl.hp)
		sfx.play(died and "pl_die" or "pl_hurt", { x = pl.x })
		fx_sys.player_hit(self)
		camera.shake(died and 9 or 5)
		if died then
			self.state = "dead"
			sfx.play("state_dead", { x = pl.x })
			print("GAME OVER - press Enter to restart")
		end
	end
	return applied
end

function M.update(self)
	local pl = self.player
	for _, e in ipairs(self.enemies) do
		if e.alive and not status.has(e, "stun") and enemies.is_touching(e, pl.x, pl.y, pl.radius) then
			local missed = status.has(e, "confuse") and math.random() < data.STATUSES.confuse.miss_chance
			if not missed and M.hurt(self, e.contact_damage) then
				break
			end
		end
	end
end

return M
