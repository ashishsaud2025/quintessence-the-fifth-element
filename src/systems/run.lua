local data = require "src.core.data"
local audio_sys = require "src.systems.audio_sys"
local inventory = require "src.game.inventory"
local player = require "src.game.player"
local loadout = require "src.game.loadout"
local room_sys = require "src.systems.room_sys"
local T = data.TUNING

local M = {}

function M.new_run(self, number)
	audio_sys.reset()
	for key in pairs(self.keys) do self.keys[key] = false end
	self.stick, self.pointer = nil, nil
	self.cast_request = nil
	self.dash_request = nil

	self.relics = {}
	self.inventory = inventory.new()
	self.cast_count = 0
	self.interaction_timer = 0
	self.reward, self.cauldron = nil, nil

	self.loadout = self.loadout or loadout.new(self.first_element or "fire", self.second_element or "water")
	self.slots = { loadout.slot(self.loadout[1]), loadout.slot(self.loadout[2]) }
	self.basic = loadout.slot(self.loadout[3], true)

	self.player = player.new(0, 0)
	self.state = "playing"
	room_sys.enter(self, number or T.START_ROOM)
end

return M
