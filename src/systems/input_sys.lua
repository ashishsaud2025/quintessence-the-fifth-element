local reward_sys = require "src.systems.reward_sys"
local run = require "src.systems.run"
local spell_sys = require "src.systems.spell_sys"

local M = {}

function M.handle(self, action_id, action)
	if action_id == nil and action.x then
		self.cursor = { x = action.x, y = action.y }
		return
	end

	for _, dir in ipairs({ "up", "down", "left", "right" }) do
		if action_id == hash(dir) then
			if action.pressed then self.keys[dir] = true
			elseif action.released then self.keys[dir] = false end
		end
	end

	if action_id == hash("basic") then
		if action.pressed then self.keys.fire = true
		elseif action.released then self.keys.fire = false end
	end

	if self.state == "reward" or self.state == "cauldron" then
		reward_sys.handle(self, action_id, action)
		return
	end

	if action_id == hash("dash") and action.pressed then
		self.dash_request = true
	end

	if action.pressed then
		if action_id == hash("skill_1") then spell_sys.request(self, 1)
		elseif action_id == hash("skill_2") then spell_sys.request(self, 2) end
	end

	if action_id == hash("restart") and action.pressed and self.state ~= "playing" then
		run.new_run(self)
	end
end

return M
