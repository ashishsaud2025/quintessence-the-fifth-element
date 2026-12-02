local data = require "src.core.data"
local combat = require "src.game.combat"
local fx_sys = require "src.systems.fx_sys"
local sfx = require "src.core.sfx"
local level = require "src.game.level"
local visuals = require "src.view.visuals"
local T, L, R = data.TUNING, data.LAYERS, data.RENDER

local BASIC_COLOR = { r = 1.0, g = 0.5, b = 0.3 }

local M = {}

function M.fire(self, dt)
	self.cooldown = math.max(0, self.cooldown - dt)
	if self.keys.fire and self.cooldown == 0 then
		local pl = self.player
		self.cooldown = T.BASIC_COOLDOWN
		local b = combat.new_bolt(pl.x, pl.y, self.aim.x, self.aim.y, T.BASIC_POWER, T.BOLT_SPEED)
		b.id = visuals.make("glow", b.x, b.y, L.BOLT, R.BOLT_SCALE, { r = 1.0, g = 0.5, b = 0.3 })
		table.insert(self.bolts, b)
		sfx.play("cast_projectile", { x = pl.x, gain = 0.3 })
	end
end

-- backwards, because table.remove shifts the later entries down
function M.update(self, dt)
	for i = #self.bolts, 1, -1 do
		local b = self.bolts[i]
		local alive = combat.update_bolt(b, dt)

		if alive then
			for _, e in ipairs(self.enemies) do
				if e.alive and combat.bolt_hits(b, e) then
					b.hit = true
					local died = combat.apply_damage(e, b.power)
					sfx.play("en_hit", { x = e.x })
					fx_sys.hit(self, e.x, e.y, BASIC_COLOR)
					print(died and "Enemy died" or ("Enemy HP: " .. e.hp))
					break
				end
			end
		end

		if alive and not b.hit and not level.is_solid(self.room.level, b.x, b.y) then
			visuals.sync_bolt(b)
		else
			visuals.remove(b.id)
			table.remove(self.bolts, i)
		end
	end
end

return M
