-- src/systems/input_sys.lua
local run = require "src.systems.run"

local M = {}

function M.handle(self, action_id, action)
	-- mouse movement arrives with no action name
	if action_id == nil and action.x then
		self.aim.x, self.aim.y = action.x, action.y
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

	if action_id == hash("restart") and action.pressed and self.state == "dead" then
		run.new_run(self)
	end
end

return M