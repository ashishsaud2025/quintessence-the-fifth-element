local combat = require "src.game.combat"
local spells = require "src.game.spells"
local status = require "src.game.status"
local visuals = require "src.view.visuals"

local M = {}

function M.request(self, slot_index)
	self.cast_request = slot_index
end

local function try_cast(self, index)
	local slot = self.slots[index]
	if not slot then return end

	if not spells.slot_ready(slot) then
		print(string.format("Slot %d not ready (%.1f s left)", index, slot.cd))
		return
	end

	local pl = self.player
	local fx = spells.build_effect(slot.skill, pl.x, pl.y, self.aim.x, self.aim.y)
	if not fx then
		print("Slot " .. index .. ": shape '" .. slot.skill.shape_id .. "' is not implemented yet")
		return
	end

	spells.start_cooldown(slot)
	status.apply(pl, spells.player_statuses(slot.skill))
	visuals.make_effect(fx)
	table.insert(self.effects, fx)
	print(string.format("Cast slot %d: %s %s (power %d)",
		index, slot.skill.compound, slot.skill.shape, slot.skill.power))
end

function M.update(self, dt)
	for _, slot in ipairs(self.slots) do
		spells.tick_slot(slot, dt)
	end

	if self.cast_request then
		local index = self.cast_request
		self.cast_request = nil
		try_cast(self, index)
	end

	local world = { enemies = self.enemies, player = self.player }
	for i = #self.effects, 1, -1 do
		local fx = self.effects[i]
		for _, ev in ipairs(spells.update_effect(fx, dt, world)) do
			local died = combat.hit(ev.enemy, ev.damage, ev.statuses, ev.sx, ev.sy)
			print(died and "Enemy died" or ("Enemy HP: " .. ev.enemy.hp))
		end
		if fx.alive then
			visuals.sync_effect(fx)
		else
			visuals.remove_effect(fx)
			table.remove(self.effects, i)
		end
	end
end

return M
