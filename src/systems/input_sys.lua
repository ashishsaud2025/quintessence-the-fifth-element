local spell_sys = require "src.systems.spell_sys"

local M = {}

-- only called while playing; the HUD handles every other screen
function M.handle(self, action_id, action)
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

	if action_id == hash("dash") and action.pressed then
		self.dash_request = true
	end

	if action.pressed then
		if action_id == hash("skill_1") then spell_sys.request(self, 1)
		elseif action_id == hash("skill_2") then spell_sys.request(self, 2) end
	end
end

return M
