local data = require "src.core.data"
local skillgen = require "src.core.skillgen"
local spells = require "src.game.spells"

local M = {}
local fields = { first = 1, second = 2, shape = 3, quirk = 4 }
local choices = { first = data.ELEMENT_ORDER, second = data.ELEMENT_ORDER, shape = data.SHAPE_ORDER, quirk = data.QUIRK_ROLL_IDS }

-- the two elements the wizard chose make both the first spell and the basic attack
function M.new(first, second)
	return {
		{ first, second, "projectile", "split_in_two" },
		{ "fire", "wind", "cone", "bigger_slower" },
		{ first, second, "projectile", "leaves_trail" },
	}
end

function M.cycle(recipe, field, basic, direction)
	local index, options = fields[field], choices[field]
	if not index or (basic and field == "shape") then return end
	local current = 1
	while options[current] ~= recipe[index] and current < #options do current = current + 1 end
	local step = direction == -1 and -1 or 1
	repeat
		current = (current-1+step) % #options + 1
	until not basic or options[current] ~= "health_cost"
	recipe[index] = options[current]
end

function M.slot(recipe, basic)
	local skill = skillgen.make(recipe[1], recipe[2], recipe[3], "", recipe[4])
	if basic then
		skill.cooldown = data.TUNING.BASIC_COOLDOWN
		skill.power = data.TUNING.BASIC_POWER
	end
	return spells.new_slot(skill, recipe[4])
end

return M
