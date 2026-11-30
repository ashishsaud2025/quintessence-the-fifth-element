local data = require "src.core.data"
local R = data.RELICS

local M = {}

function M.has(owned, id)
	return owned ~= nil and owned[id] == true
end

-- changes a cast: Inferno Heart boosts fire skills, Orbital Crown adds an orb
function M.mods(owned, skill)
	local power = 1
	if M.has(owned, "inferno_heart") then
		for _, element in ipairs(skill.elements) do
			if element == "fire" then power = R.inferno_heart.power_mul end
		end
	end
	local orbs = M.has(owned, "orbital_crown") and R.orbital_crown.extra_orbs or 0
	return { power_mul = power, extra_orbs = orbs }
end

-- Ancient Catalyst
function M.status_mul(owned)
	return M.has(owned, "ancient_catalyst") and R.ancient_catalyst.duration_mul or 1
end

-- strength of the echo after the nth player cast, or nil; echoes and repeats are not counted
function M.echo_strength(owned, cast_count)
	if not M.has(owned, "echoing_crystal") then return nil end
	local relic = R.echoing_crystal
	if cast_count > 0 and cast_count % relic.every == 0 then return relic.strength end
	return nil
end

return M
