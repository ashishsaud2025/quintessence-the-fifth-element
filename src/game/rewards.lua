local data = require "src.core.data"
local relics = require "src.game.relics"

local M = {}

local function ingredient_pool()
	local pool = {}
	for _, id in ipairs(data.ELEMENT_ORDER) do pool[#pool + 1] = { kind = "element", id = id } end
	for _, id in ipairs(data.SHAPE_ORDER) do pool[#pool + 1] = { kind = "shape", id = id } end
	return pool
end

-- three cards for the room that was just cleared; draw returns a number in [0, 1).
-- After the milestone rooms one card is a relic you do not own yet.
function M.offer(room_number, owned, draw)
	draw = draw or math.random
	local options = {}

	if data.REWARD_MILESTONES[room_number] then
		local unowned = {}
		for _, id in ipairs(data.RELIC_ORDER) do
			if not relics.has(owned, id) then unowned[#unowned + 1] = id end
		end
		if #unowned > 0 then
			local id = unowned[math.floor(draw() * #unowned) + 1]
			local def = data.RELICS[id]
			options[#options + 1] = { kind = "relic", id = id, name = def.name, desc = def.desc }
		end
	end

	local pool = ingredient_pool()
	for i = #pool, 2, -1 do
		local j = math.floor(draw() * i) + 1
		pool[i], pool[j] = pool[j], pool[i]
	end
	for _, card in ipairs(pool) do
		if #options >= 3 then break end
		options[#options + 1] = card
	end
	return options
end

return M
