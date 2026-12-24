local data = require "src.core.data"
local combat = require "src.game.combat"
local fx_sys = require "src.systems.fx_sys"
local interaction_sys = require "src.systems.interaction_sys"
local sfx = require "src.core.sfx"
local infusion = require "src.game.infusion"
local player = require "src.game.player"
local quirks = require "src.game.quirks"
local relics = require "src.game.relics"
local spells = require "src.game.spells"
local status = require "src.game.status"
local util = require "src.core.util"
local visuals = require "src.view.visuals"
local TRAIL = data.QUIRK_DATA.leaves_trail
local ECHO = data.RELICS.echoing_crystal

local M = {}

function M.request(self, slot_index)
	self.cast_request = slot_index
end

local function add_effects(self, effects)
	for _, fx in ipairs(effects) do
		visuals.make_effect(fx)
		fx_sys.release(self, fx)
		table.insert(self.effects, fx)
	end
end

-- a cast that happens later from the same spot and aim (repeat, echo, second nova)
local function schedule(self, skill, cast, opts, delay)
	table.insert(self.pending, { time = delay, skill = skill, cast = cast, opts = opts })
end

local function build_and_add(self, skill, cast, opts)
	local effects, later = spells.build_effects(skill, cast, opts)
	add_effects(self, effects)
	for _, l in ipairs(later or {}) do
		schedule(self, skill, cast, l.opts, l.delay)
	end
end

local function try_cast(self, index)
	local slot = index == 3 and self.basic or self.slots[index]
	if not slot then return end

	if not spells.slot_ready(slot) then
		print(string.format("Slot %d not ready (%.1f s left)", index, slot.cd))
		return
	end

	local skill = slot.skill
	if not spells.supports(skill) then
		print("Slot " .. index .. ": shape '" .. skill.shape_id .. "' is not implemented yet")
		return
	end

	local pl = self.player
	local plan = quirks.plan(skill)
	local mods = relics.mods(self.relics, skill)
	local base = util.merge(plan.opts, {
		power_mul = plan.opts.power_mul * mods.power_mul,
		extra_orbs = mods.extra_orbs,
	})

	local opts = base
	local cost = plan.hp_cost
	if cost then
		local amount = math.ceil(pl.max_hp * cost.hp_frac)
		if not player.spend_health(pl, amount, cost.min_hp) then
			print(string.format("Blood magic blocked: needs %d HP, must keep %d", amount, cost.min_hp))
			return
		end
		opts = util.merge(base, { power_mul = base.power_mul * cost.power_mul })
	end

	local cast = { px = pl.x, py = pl.y, ax = self.aim.x, ay = self.aim.y, level = self.room.level }
	spells.start_cooldown(slot)
	status.apply(pl, spells.player_statuses(skill), relics.status_mul(self.relics))
	build_and_add(self, skill, cast, opts)
	sfx.cast(skill, pl.x)
	fx_sys.cast(self, pl.x, pl.y, skill)
	if plan.repeat_delay then
		schedule(self, skill, cast, base, plan.repeat_delay)
	end

	if index == 3 then return end
	self.cast_count = self.cast_count + 1
	local echo = relics.echo_strength(self.relics, self.cast_count)
	if echo then
		schedule(self, skill, cast, util.merge(base, { power_mul = base.power_mul * echo }), ECHO.delay)
		fx_sys.notice(pl.x, pl.y, "Echo")
	end

	print(string.format("Cast slot %d: %s %s, %s (power %d)",
		index, skill.compound, skill.shape, skill.quirk, math.floor(skill.power * opts.power_mul + 0.5)))
end

local function count_patches(self)
	local n = 0
	for _, fx in ipairs(self.effects) do
		if fx.patch then n = n + 1 end
	end
	return n
end

local function drop_patches(self, fx)
	local count = count_patches(self)
	for _, d in ipairs(fx.drops) do
		if count >= TRAIL.cap then break end
		add_effects(self, { spells.patch(d.x, d.y, d.power, fx.color, fx.elements and fx.elements[1]) })
		count = count + 1
	end
	fx.drops = {}
end

-- the first status the enemy does not have yet and that has a sound
local function fresh_status(enemy, names)
	for _, name in ipairs(names) do
		if sfx.SOUNDS["st_" .. name] and not status.has(enemy, name) and not status.resists(enemy, name) then return name end
	end
end

local function hit_feedback(self, ev, fresh)
	local e = ev.enemy
	local text = ev.damage > 0 and tostring(math.ceil(ev.damage)) or ""
	if fresh then text = text .. " " .. fresh:gsub("_", " ") end
	if ev.infused then text = text .. " + " .. ev.infused[#ev.infused].compound end
	if text ~= "" then fx_sys.notice(e.x, e.y, text) end
	if ev.elements then sfx.hit(ev.elements, e.x) end
	if fresh then sfx.status(fresh, e.x) end
	-- a pool ticks quietly; everything else lands with an impact
	if ev.damage > 0 and ev.kind ~= "puddle" then fx_sys.hit(self, e.x, e.y, ev) end
	if ev.infused then
		sfx.play("fusion", { x = e.x, gain = 0.6 })
		fx_sys.ring(self, e.x, e.y, ev.infused[#ev.infused].color, 24)
	end
end

-- holder is a spell, or one orb of an orbit; shown once each time it soaks up a pool
local function infusion_feedback(self, holder)
	local entries = holder.infused
	if entries and not holder.infusion_shown then
		local newest = entries[#entries]
		fx_sys.infused(self, holder.x, holder.y, newest.color)
		fx_sys.announce(self, "INFUSED: " .. newest.compound:upper(), newest.color, true)
	end
	holder.infusion_shown = entries ~= nil
end

function M.update(self, dt)
	for _, slot in ipairs(self.slots) do
		spells.tick_slot(slot, dt)
	end

	spells.tick_slot(self.basic, dt)
	if self.keys.fire and spells.slot_ready(self.basic) then try_cast(self, 3) end

	if self.cast_request then
		local index = self.cast_request
		self.cast_request = nil
		try_cast(self, index)
	end

	for i = #self.pending, 1, -1 do
		local p = self.pending[i]
		p.time = p.time - dt
		if p.time <= 0 then
			table.remove(self.pending, i)
			build_and_add(self, p.skill, p.cast, p.opts)
		end
	end

	local world = {
		enemies = self.enemies, player = self.player, level = self.room.level,
		pools = infusion.pools(self.effects),
	}
	local status_mul = relics.status_mul(self.relics)
	for i = #self.effects, 1, -1 do
		local fx = self.effects[i]
		local struck = false
		for _, ev in ipairs(spells.update_effect(fx, dt, world)) do
			struck = true
			local fresh = fresh_status(ev.enemy, ev.statuses)
			local died = combat.hit(ev.enemy, ev.damage, ev.statuses, ev.sx, ev.sy, status_mul)
			hit_feedback(self, ev, fresh)
			if ev.damage > 0 then
				local note = ev.infused and (" (infused by " .. ev.infused[#ev.infused].compound .. ")") or ""
				print(died and ("Enemy died" .. note) or ("Enemy HP: " .. ev.enemy.hp .. note))
			end
		end
		if fx.kind == "bolt" then interaction_sys.bolt_moved(self, fx) end
		for _, holder in ipairs(fx.orbs or { fx }) do infusion_feedback(self, holder) end
		if fx.kind == "bolt" and not fx.alive and fx.ttl > 0 and not struck then
			fx_sys.hit(self, fx.x, fx.y, fx)
		end
		if fx.drops and #fx.drops > 0 then
			drop_patches(self, fx)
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
