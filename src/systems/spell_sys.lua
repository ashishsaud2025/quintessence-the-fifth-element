-- src/systems/spell_sys.lua
local combat = require "src.game.combat"
local spells = require "src.game.spells"
local visuals = require "src.view.visuals"

local M = {}

-- Called from input: only RECORDS the request. update decides what happens.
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
		-- no cooldown is started for a shape that isn't implemented yet
		print("Slot " .. index .. ": shape '" .. slot.skill.shape_id .. "' is not implemented yet")
		return
	end

	spells.start_cooldown(slot)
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

	-- Loop BACKWARDS because of table.remove.
	for i = #self.effects, 1, -1 do
		local fx = self.effects[i]
		local events = spells.update_effect(fx, dt, self.enemies)
		for _, ev in ipairs(events) do
			local died = combat.apply_damage(ev.enemy, ev.damage)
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