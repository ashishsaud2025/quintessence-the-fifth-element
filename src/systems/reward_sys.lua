local data = require "src.core.data"
local inventory = require "src.game.inventory"
local rewards = require "src.game.rewards"
local skillgen = require "src.core.skillgen"
local spells = require "src.game.spells"
local room_sys = require "src.systems.room_sys"
local sfx = require "src.core.sfx"

local M = {}

local function card_text(card)
	if card.kind == "relic" then return "Relic: " .. card.name .. " (" .. card.desc .. ")" end
	if card.kind == "element" then return "Element: " .. card.id end
	return "Shape: " .. data.SHAPES[card.id].name
end

local function inventory_text(inv)
	local elements, shapes = {}, {}
	for _, id in ipairs(inventory.owned_elements(inv)) do elements[#elements + 1] = id .. " x" .. inv.elements[id] end
	for _, id in ipairs(inventory.owned_shapes(inv)) do shapes[#shapes + 1] = data.SHAPES[id].name .. " x" .. inv.shapes[id] end
	return "Ingredients - elements: " .. (#elements > 0 and table.concat(elements, ", ") or "none")
		.. "; shapes: " .. (#shapes > 0 and table.concat(shapes, ", ") or "none")
end

local function show_cauldron(self)
	local c = self.cauldron
	print(string.format("Cauldron: %s + %s, %s   (1 and 2 change the elements, 3 the shape, Q or R crafts into that slot, Enter when done)",
		c.ea, c.eb, data.SHAPES[c.shape].name))
end

local function finish(self)
	sfx.stop("ui_cauldron_loop")
	self.cauldron = nil
	self.state = "playing"
	room_sys.open_exit(self)
end

local function enter_cauldron(self)
	local inv = self.inventory
	print(inventory_text(inv))
	if not inventory.can_craft_any(inv) then
		finish(self)
		return
	end
	local elements, shapes = inventory.owned_elements(inv), inventory.owned_shapes(inv)
	self.cauldron = { ea = elements[1], eb = elements[2] or elements[1], shape = shapes[1] }
	self.state = "cauldron"
	sfx.play("ui_cauldron_loop", { gain = 0.45 })
	show_cauldron(self)
end

local function begin(self)
	self.reward = rewards.offer(self.room.number, self.relics, math.random)
	self.state = "reward"
	for key in pairs(self.keys) do self.keys[key] = false end
	self.stick, self.pointer = nil, nil
	self.cast_request, self.dash_request = nil, nil
	sfx.play("ui_card")
	print("Reward: press 1, 2 or 3")
	for i, card in ipairs(self.reward) do
		print(string.format("  %d: %s", i, card_text(card)))
	end
end

local function pick(self, index)
	local card = self.reward[index]
	if not card then return end
	if card.kind == "relic" then
		self.relics[card.id] = true
	else
		inventory.add(self.inventory, card.kind, card.id)
	end
	sfx.play(card.kind == "relic" and "relic_get" or "ui_pick")
	print("You took " .. card_text(card))
	self.reward = nil
	enter_cauldron(self)
end

local function cycle(self, field)
	local c, inv = self.cauldron, self.inventory
	sfx.play("ui_hover")
	if field == "shape" then
		c.shape = inventory.next_in(inventory.owned_shapes(inv), c.shape)
	else
		c[field] = inventory.next_in(inventory.owned_elements(inv), c[field])
	end
	show_cauldron(self)
end

-- a click on the circle: an element pushes out the older of the two, a shape replaces the shape
local function choose(self, id)
	local c, inv = self.cauldron, self.inventory
	if (inv.elements[id] or 0) > 0 then c.ea, c.eb = c.eb, id
	elseif (inv.shapes[id] or 0) > 0 then c.shape = id
	else return end
	sfx.play("ui_hover")
	show_cauldron(self)
end

local function craft(self, index)
	local c = self.cauldron
	local slot = self.slots[index]
	if not inventory.craft(self.inventory, c.ea, c.eb, c.shape) then
		print("Not enough ingredients for that recipe")
		sfx.play("ui_craft_bad")
		return
	end
	sfx.play("ui_craft")
	local skill = skillgen.make(c.ea, c.eb, c.shape, "", slot.quirk)
	sfx.play("sig_" .. skill.compound:lower(), { gain = 0.9 })
	self.slots[index] = spells.new_slot(skill, slot.quirk)
	print(string.format("Crafted %s %s (%s) into slot %d", skill.compound, skill.shape, skill.quirk, index))

	if not inventory.can_craft_any(self.inventory) then
		print(inventory_text(self.inventory))
		finish(self)
		return
	end
	local elements, shapes = inventory.owned_elements(self.inventory), inventory.owned_shapes(self.inventory)
	if self.inventory.elements[c.ea] < 1 then c.ea = elements[1] end
	if self.inventory.elements[c.eb] < 1 then c.eb = elements[1] end
	if self.inventory.shapes[c.shape] < 1 then c.shape = shapes[1] end
	print(inventory_text(self.inventory))
	show_cauldron(self)
end

-- the reward screen opens a moment after the room is cleared
function M.update(self)
	local room = self.room
	if room.reward_due then
		room.reward_due = false
		begin(self)
	end
end

function M.handle(self, action_id, action)
	if not action.pressed then return end

	if self.state == "reward" then
		for i = 1, 3 do
			if action_id == hash("pick_" .. i) then pick(self, i) end
		end
	elseif self.state == "cauldron" then
		if action_id == hash("pick_1") then cycle(self, "ea")
		elseif action_id == hash("pick_2") then cycle(self, "eb")
		elseif action_id == hash("pick_3") then cycle(self, "shape")
		elseif action_id == hash("skill_1") then craft(self, 1)
		elseif action_id == hash("skill_2") then craft(self, 2)
		elseif action_id == hash("restart") then finish(self)
		else
			for _, order in ipairs({ data.ELEMENT_ORDER, data.SHAPE_ORDER }) do
				for _, id in ipairs(order) do
					if action_id == hash("mix_" .. id) then choose(self, id) end
				end
			end
		end
	end
end

return M
