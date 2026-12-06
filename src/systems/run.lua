local data = require "src.core.data"
local audio_sys = require "src.systems.audio_sys"
local inventory = require "src.game.inventory"
local player = require "src.game.player"
local skillgen = require "src.core.skillgen"
local spells = require "src.game.spells"
local room_sys = require "src.systems.room_sys"
local T = data.TUNING

local M = {}

function M.new_run(self)
	audio_sys.reset()
	self.cast_request = nil
	self.dash_request = nil

	self.relics = {}
	self.inventory = inventory.new()
	self.cast_count = 0
	self.interaction_timer = 0
	self.reward, self.cauldron = nil, nil

	self.slots = {}
	for i, recipe in ipairs(data.LOADOUT) do
		local a, b = recipe[1], recipe[2]
		if i == 1 and self.primary_element then a, b = self.primary_element, self.primary_element end
		self.slots[i] = spells.new_slot(skillgen.make(a, b, recipe[3], "", recipe[4]), recipe[4])
	end

	self.player = player.new(0, 0)
	self.cooldown = 0
	self.state = "playing"
	room_sys.enter(self, T.START_ROOM)
end

return M
