local data = require "src.core.data"
local T = data.TUNING

local M = {}

local function pair_key(a, b)
	if a <= b then return a .. "+" .. b end
	return b .. "+" .. a
end

local function has(list, name)
	for _, s in ipairs(list) do
		if s == name then return true end
	end
	return false
end

-- only a live, pure pool (two equal elements) reacts; trail patches never do
function M.eligible(pool)
	if pool.kind ~= "puddle" or pool.patch or not pool.alive or pool.duration <= 0 then return false end
	local els = pool.elements
	return els ~= nil and #els == 2 and els[1] == els[2]
end

-- the first reaction a spell with these elements would start on the pool, or nil.
-- One reaction at a time, each pair once per pool, and a fire pool with wind is not a reaction.
function M.reaction_for(pool, area_elements)
	if not M.eligible(pool) or pool.reaction then return nil end
	local pool_element = pool.elements[1]
	for _, element in ipairs(area_elements) do
		if element ~= pool_element and not (pool_element == "fire" and element == "wind") then
			local key = pair_key(pool_element, element)
			local id = data.REACTIONS[key]
			if id and not pool.reacted[key] then
				local added = {}
				for _, name in ipairs(data.COMPOUNDS[key].statuses) do
					if not data.STATUSES[name].on_player and not has(pool.statuses, name) then
						added[#added + 1] = name
					end
				end
				if #added > 0 then
					return { id = id, key = key, source = element, added = added }
				end
			end
		end
	end
	return nil
end

function M.start(pool, r)
	pool.reacted[r.key] = true
	for _, name in ipairs(r.added) do
		pool.statuses[#pool.statuses + 1] = name
	end
	pool.reaction = { id = r.id, left = T.REACTION_TIME, added = r.added, source = r.source }
end

-- takes back exactly the statuses the reaction added
function M.revert(pool)
	local reaction = pool.reaction
	if not reaction then return end
	for _, name in ipairs(reaction.added) do
		for k = #pool.statuses, 1, -1 do
			if pool.statuses[k] == name then
				table.remove(pool.statuses, k)
				break
			end
		end
	end
	pool.reaction = nil
end

-- true on the frame the reaction ends
function M.tick(pool, dt)
	local reaction = pool.reaction
	if not reaction then return false end
	reaction.left = reaction.left - dt
	if reaction.left > 0 then return false end
	M.revert(pool)
	return true
end

return M
