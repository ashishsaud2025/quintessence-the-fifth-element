local data = require "src.core.data"

local M = {}

function M.new()
	local inv = { elements = {}, shapes = {} }
	for _, id in ipairs(data.ELEMENT_ORDER) do inv.elements[id] = 0 end
	for _, id in ipairs(data.SHAPE_ORDER) do inv.shapes[id] = 0 end
	return inv
end

-- kind is "element" or "shape"
function M.add(inv, kind, id)
	local bag = kind == "element" and inv.elements or inv.shapes
	bag[id] = bag[id] + 1
end

local function owned(bag, order)
	local out = {}
	for _, id in ipairs(order) do
		if bag[id] > 0 then out[#out + 1] = id end
	end
	return out
end

function M.owned_elements(inv)
	return owned(inv.elements, data.ELEMENT_ORDER)
end

function M.owned_shapes(inv)
	return owned(inv.shapes, data.SHAPE_ORDER)
end

-- a skill costs one of each ingredient (two of an element used twice)
function M.can_craft(inv, ea, eb, shape)
	local need = (ea == eb) and 2 or 1
	return inv.elements[ea] >= need and inv.elements[eb] >= need and inv.shapes[shape] >= 1
end

function M.craft(inv, ea, eb, shape)
	if not M.can_craft(inv, ea, eb, shape) then return false end
	inv.elements[ea] = inv.elements[ea] - 1
	inv.elements[eb] = inv.elements[eb] - 1
	inv.shapes[shape] = inv.shapes[shape] - 1
	return true
end

-- anything craftable at all: two elements and a shape
function M.can_craft_any(inv)
	local elements = 0
	for _, id in ipairs(data.ELEMENT_ORDER) do elements = elements + inv.elements[id] end
	return elements >= 2 and #M.owned_shapes(inv) > 0
end

-- the entry after current in list, wrapping around
function M.next_in(list, current)
	if #list == 0 then return current end
	for i, id in ipairs(list) do
		if id == current then return list[i % #list + 1] end
	end
	return list[1]
end

return M
