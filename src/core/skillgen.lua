local hash = require "src.core.hash"
local rng = require "src.core.rng"
local data = require "src.core.data"
local skills = require "src.core.skills"

local M = {}

-- the key format, the order of the two draws and QUIRK_ROLL_IDS must stay as they are,
-- otherwise every existing skill changes
function M.make(a, b, shape_id, player_name, quirk_id)
	local skill = skills.describe(a, b, shape_id)

	local r = rng.new(hash.hash((player_name or "") .. skill.key))
	local power_roll = r()
	local quirk_roll = r()

	skill.power = math.floor(skill.power * (0.9 + power_roll * 0.2) + 0.5)

	local ids = data.QUIRK_ROLL_IDS
	local id = quirk_id
	if not (id and data.QUIRKS[id]) then
		id = ids[math.floor(quirk_roll * #ids) + 1]
	end
	skill.quirk_id = id
	skill.quirk = data.QUIRKS[id].label
	return skill
end

return M
