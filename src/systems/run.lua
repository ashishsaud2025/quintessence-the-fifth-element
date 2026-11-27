local data = require "src.core.data"
local player = require "src.game.player"
local skillgen = require "src.core.skillgen"
local spells = require "src.game.spells"
local room_sys = require "src.systems.room_sys"
local T = data.TUNING

local M = {}

function M.new_run(self)
	self.cast_request = nil
	self.dash_request = nil

	self.slots = {}
	for i, recipe in ipairs(data.LOADOUT) do
		self.slots[i] = spells.new_slot(skillgen.make(recipe[1], recipe[2], recipe[3], "", recipe[4]))
	end

	self.player = player.new(0, 0)
	self.cooldown = 0
	self.state = "playing"
	room_sys.enter(self, T.START_ROOM)
end

return M
