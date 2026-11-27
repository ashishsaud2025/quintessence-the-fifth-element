local enemies = require "src.game.enemies"
local level = require "src.game.level"
local visuals = require "src.view.visuals"
local data = require "src.core.data"
local L = data.LAYERS

local M = {}

-- creates an enemy and its picture, on the nearest free spot to (x, y)
function M.enemy(self, etype, x, y)
	local def = enemies.ENEMY_TYPES[etype]
	local fx, fy = level.free_point_near(self.room.level, x, y, def.radius)
	local e = enemies.spawn(etype, fx, fy)
	e.id = visuals.make(def.art, e.x, e.y, L.ENEMY, def.scale)
	table.insert(self.enemies, e)
	return e
end

return M
