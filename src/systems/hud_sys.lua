local data = require "src.core.data"
local controls = require "src.core.controls"
local rooms = require "src.game.rooms"
local inventory = require "src.game.inventory"
local skillgen = require "src.core.skillgen"

local touch = require "src.systems.touch_sys"
local camera = require "src.view.camera"
local M = {}
local prompts = { chest="Open chest", exit="Leave sanctum", altar="Edit spells", descent="Enter dungeon" }

local function cauldron(self)
	local c, inv = self.cauldron, self.inventory
	local preview = skillgen.make(c.ea, c.eb, c.shape, "", self.slots[1].quirk)
	local relics = {}
	for _, id in ipairs(data.RELIC_ORDER) do
		if self.relics[id] then relics[#relics + 1] = data.RELICS[id].name end
	end
	return {
		ea = c.ea, eb = c.eb, shape = c.shape,
		elements = inv.elements, shapes = inv.shapes, relics = table.concat(relics, "\n"),
		recipe = preview.compound .. " " .. preview.shape,
		stats = string.format("Power %d   /   Cooldown %.1fs", preview.power, preview.cooldown),
		statuses = table.concat(preview.statuses, ", "):gsub("_", " "),
		available = inventory.can_craft(inv, c.ea, c.eb, c.shape),
	}
end

local function slot_state(slot)
	local skill = slot.skill
	return { name = skill.compound .. " " .. skill.shape, quirk = skill.quirk, shape = skill.shape_id,
		first = skill.elements[1], second = skill.elements[2] or skill.elements[1], cd = slot.cd, max = skill.cooldown }
end

function M.update(self)
	local m = { screen = self.state, capture = self.capture }
	if self.state == "editor" then
		local r = self.loadout[self.edit_slot]
		m.slot, m.first, m.second = self.edit_slot, r[1], r[2]
		m.shape, m.quirk = data.SHAPES[r[3]].name, data.QUIRKS[r[4]].label
	elseif self.state == "reward" then
		m.cards = self.reward
	elseif self.state == "cauldron" then
		m.brew = cauldron(self)
	elseif self.state == "playing" then
		local pl, room = self.player, self.room
		m.hp, m.max_hp = pl.hp, pl.max_hp
		m.room = room.number
		m.room_title = rooms.is_boss(room.number) and "Boss" or ("Room " .. room.number .. " of " .. data.TUNING.ROOM_COUNT)
		m.room_name = room.def.name
		if room.number == 0 then
			m.room_title, m.room_name = "Lantern Hall", ""
		elseif room.def.altar then
			m.room_title, m.room_name = "Practice", "Spell altar"
		end
		if room.chest then m.room_name = room.chest.opened and "Leave north" or "Open the chest" end
		m.progress = room.number >= 1 and room.number <= data.TUNING.ROOM_COUNT + 1 and room.number or 0
		m.prompt, m.px, m.py = "", camera.to_screen(pl.x, pl.y)
		local target = rooms.interaction(room, pl)
		if target then
			m.prompt = (touch.mobile and "Use" or controls.keys.interact) .. "  /  " .. prompts[target]
		end
		m.elements = self.inventory.elements
		m.boss_hp, m.boss_max = 0, 0
		for _, e in ipairs(self.enemies) do
			if e.type == "boss" and e.alive then m.boss_hp, m.boss_max = e.hp, e.max_hp end
		end
		m.relics = {}
		for _, id in ipairs(data.RELIC_ORDER) do
			if self.relics[id] then m.relics[#m.relics + 1] = id end
		end
		m.echo = self.cast_count % data.RELICS.echoing_crystal.every
		m.dash = pl.dash.cd
		m.basic = slot_state(self.basic)
	end
	if self.state == "playing" or self.state == "cauldron" then
		m.slots = {}
		for i, slot in ipairs(self.slots) do
			m.slots[i] = slot_state(slot)
		end
	end
	msg.post("/hud#gui", "state", m)
end

return M
