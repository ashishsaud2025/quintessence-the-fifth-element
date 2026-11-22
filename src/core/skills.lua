-- src/core/skills.lua
-- Pure logic: reads data, never writes it. No go.*, factory.*, msg.* in here.
local data = require "src.core.data"

local M = {}

-- Sorted id lists. pairs() order is not something to rely on, so anything that must be
-- the same on every run goes through these.
local ELEMENT_IDS, SHAPE_IDS = {}, {}
for id in pairs(data.ELEMENTS) do ELEMENT_IDS[#ELEMENT_IDS + 1] = id end
for id in pairs(data.SHAPES) do SHAPE_IDS[#SHAPE_IDS + 1] = id end
table.sort(ELEMENT_IDS)
table.sort(SHAPE_IDS)

function M.element_ids() return ELEMENT_IDS end
function M.shape_ids() return SHAPE_IDS end

-- n elements make n*(n+1)/2 pairs (a pair may repeat an element), times the shapes.
function M.skill_count()
	local n = #ELEMENT_IDS
	return (n * (n + 1) / 2) * #SHAPE_IDS
end

-- Order the two names alphabetically. Fails loudly on an unknown element.
local function sorted(a, b)
	assert(data.ELEMENTS[a], "unknown element: " .. tostring(a))
	assert(data.ELEMENTS[b], "unknown element: " .. tostring(b))
	if a <= b then return a, b end
	return b, a
end

function M.pair_key(a, b)
	local sa, sb = sorted(a, b)
	return sa .. "+" .. sb
end

-- Average of the two element colours. Returns a NEW table.
local function mix_color(a, b)
	local ca, cb = data.ELEMENTS[a].color, data.ELEMENTS[b].color
	return { r = (ca.r + cb.r) / 2, g = (ca.g + cb.g) / 2, b = (ca.b + cb.b) / 2 }
end
M.mix_color = mix_color

-- The base skill for (element, element, shape). Same answer whichever order the
-- elements arrive in. (Stage 7 adds the seeded variation on top of this.)
function M.describe(a, b, shape_id)
	local sa, sb = sorted(a, b)
	local compound = data.COMPOUNDS[sa .. "+" .. sb]
	local shape = data.SHAPES[shape_id]
	assert(compound, "no compound for " .. sa .. "+" .. sb)
	assert(shape, "unknown shape: " .. tostring(shape_id))

	-- Copy the list: never hand out a table that belongs to the data file.
	local statuses = {}
	for i, s in ipairs(compound.statuses) do statuses[i] = s end

	return {
		key = sa .. "+" .. sb .. "|" .. shape_id,
		elements = { sa, sb },
		compound = compound.name,
		shape_id = shape_id,
		shape = shape.name,
		power = compound.power,
		statuses = statuses,
		cooldown = shape.cooldown,
		radius = shape.radius,
		duration = shape.duration,
		arc = shape.arc,                 -- only the cone has one; nil for the other shapes
		color = mix_color(sa, sb),
	}
end

-- Returns a list of problem strings. An empty list means the data is complete.
function M.validate()
	local problems = {}
	local function bad(text) problems[#problems + 1] = text end

	for _, id in ipairs(ELEMENT_IDS) do
		local c = data.ELEMENTS[id].color
		if type(c) ~= "table" or type(c.r) ~= "number"
		or type(c.g) ~= "number" or type(c.b) ~= "number" then
			bad("element " .. id .. ": bad color")
		end
	end

	-- Every pair (repeats allowed) must have a compound.
	local expected = {}
	for i = 1, #ELEMENT_IDS do
		for j = i, #ELEMENT_IDS do
			local key = ELEMENT_IDS[i] .. "+" .. ELEMENT_IDS[j]
			expected[key] = true
			local c = data.COMPOUNDS[key]
			if not c then
				bad("missing compound: " .. key)
			else
				if type(c.name) ~= "string" then bad("compound " .. key .. ": missing name") end
				if type(c.power) ~= "number" then bad("compound " .. key .. ": missing power") end
				if type(c.statuses) ~= "table" or #c.statuses == 0 then
					bad("compound " .. key .. ": needs at least one status")
				else
					for _, s in ipairs(c.statuses) do
						if not data.STATUSES[s] then
							bad("compound " .. key .. ": unknown status '" .. tostring(s) .. "'")
						end
					end
				end
			end
		end
	end

	-- A misspelt key would otherwise sit there unused and nobody would notice.
	for key in pairs(data.COMPOUNDS) do
		if not expected[key] then bad("stray compound key: " .. key) end
	end

	for _, id in ipairs(SHAPE_IDS) do
		local s = data.SHAPES[id]
		if type(s.name) ~= "string" then bad("shape " .. id .. ": missing name") end
		if id == "cone" and type(s.arc) ~= "number" then bad("shape cone: missing number 'arc'") end
		for _, field in ipairs({ "cooldown", "radius", "duration" }) do
			if type(s[field]) ~= "number" then
				bad("shape " .. id .. ": missing number '" .. field .. "'")
			end
		end
	end

	return problems
end

return M