-- src/systems/bolt_sys.lua
local data = require "src.core.data"
local combat = require "src.game.combat"
local visuals = require "src.view.visuals"
local T, L, R = data.TUNING, data.LAYERS, data.RENDER

local M = {}

-- Fire while the button is held and the cooldown is over.
function M.fire(self, dt)
	self.cooldown = math.max(0, self.cooldown - dt)
	if self.keys.fire and self.cooldown == 0 then
		local pl = self.player
		self.cooldown = T.BASIC_COOLDOWN
		local b = combat.new_bolt(pl.x, pl.y, self.aim.x, self.aim.y, T.BASIC_POWER, T.BOLT_SPEED)
		b.id = visuals.make("glow", b.x, b.y, L.BOLT, R.BOLT_SCALE, { r = 1.0, g = 0.5, b = 0.3 })
		table.insert(self.bolts, b)
	end
end

-- Move every bolt, test hits, clean up. Loops BACKWARDS because of table.remove.
function M.update(self, dt)
	for i = #self.bolts, 1, -1 do
		local b = self.bolts[i]
		local alive = combat.update_bolt(b, dt)

		if alive then
			for _, e in ipairs(self.enemies) do
				if e.alive and combat.bolt_hits(b, e) then
					b.hit = true
					local died = combat.apply_damage(e, b.power)
					print(died and "Enemy died" or ("Enemy HP: " .. e.hp))
					break
				end
			end
		end

		local inside = b.x > 0 and b.x < T.ARENA_W and b.y > 0 and b.y < T.ARENA_H
		if alive and not b.hit and inside then
			visuals.sync_bolt(b)
		else
			visuals.remove(b.id)
			table.remove(self.bolts, i)
		end
	end
end

return M