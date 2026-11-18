-- src/systems/debug_sys.lua
local skills = require "src.core.skills"

local M = {}

function M.check_skill_data()
	local problems = skills.validate()
	if #problems == 0 then
		print("Skill data OK: " .. skills.skill_count() .. " skills")
	else
		for _, p in ipairs(problems) do print("SKILL DATA PROBLEM: " .. p) end
	end

	-- Same skill whichever order the elements come in:
	local s1 = skills.describe("water", "fire", "projectile")
	local s2 = skills.describe("fire", "water", "projectile")
	print(s1.key, s1.compound, s1.power, "same key:", s1.key == s2.key)
end

return M