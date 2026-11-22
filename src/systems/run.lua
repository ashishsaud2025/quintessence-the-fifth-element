-- src/systems/run.lua
local data = require "src.core.data"
local player = require "src.game.player"
local skillgen = require "src.core.skillgen"
local spells = require "src.game.spells"
local visuals = require "src.view.visuals"
local T = data.TUNING

local M = {}

-- Reset everything dynamic. Deletes every picture so nothing is left behind.
function M.new_run(self)
	for _, e in ipairs(self.enemies) do visuals.remove(e.id) end
	for _, b in ipairs(self.bolts) do visuals.remove(b.id) end
	for _, fx in ipairs(self.effects) do visuals.remove_effect(fx) end
	self.enemies = {}
	self.bolts = {}
	self.effects = {}
	self.cast_request = nil

	self.slots = {}
	for i, recipe in ipairs(data.LOADOUT) do
		self.slots[i] = spells.new_slot(skillgen.make(recipe[1], recipe[2], recipe[3], ""))
	end

	self.player = player.new(T.ARENA_W / 2, T.ARENA_H / 2)
	self.cooldown = 0
	self.spawn_in = 1.0
	self.state = "playing"
end

return M