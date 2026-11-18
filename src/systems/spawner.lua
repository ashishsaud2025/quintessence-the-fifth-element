-- src/systems/spawner.lua
local data = require "src.core.data"
local enemies = require "src.game.enemies"
local visuals = require "src.view.visuals"
local T, L = data.TUNING, data.LAYERS

local M = {}

local function spawn_enemy(self)
	local e = enemies.spawn("wisp", T.ARENA_W, T.ARENA_H)
	local def = enemies.ENEMY_TYPES[e.type]
	e.id = visuals.make(def.art, e.x, e.y, L.ENEMY, def.scale)
	table.insert(self.enemies, e)
end

function M.update(self, dt)
	self.spawn_in = self.spawn_in - dt
	if self.spawn_in <= 0 and #self.enemies < T.MAX_ENEMIES then
		self.spawn_in = T.SPAWN_EVERY
		spawn_enemy(self)
	end
end

return M