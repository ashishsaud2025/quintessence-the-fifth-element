local enemies = require "src.game.enemies"
local fx_sys = require "src.systems.fx_sys"
local level = require "src.game.level"
local rooms = require "src.game.rooms"
local sfx = require "src.core.sfx"
local visuals = require "src.view.visuals"
local data = require "src.core.data"
local L = data.LAYERS

local M = {}

-- creates an enemy and its picture, on the nearest free spot to (x, y)
function M.enemy(self, etype, x, y)
	local def = enemies.ENEMY_TYPES[etype]
	local fx, fy = level.free_point_near(self.room.level, x, y, def.radius)
	local e = enemies.spawn(etype, fx, fy, rooms.toughness(self.room.number))
	e.id = visuals.make(def.art, e.x, e.y, L.ENEMY, def.scale)
	table.insert(self.enemies, e)
	sfx.play("en_spawn", { x = e.x })
	if etype == "boss" then sfx.play("boss_roar", { x = e.x }) end
	if etype == "brute" then sfx.play("en_brute_stomp", { x = e.x }) end
	fx_sys.spawn(self, e.x, e.y)
	return e
end

return M
