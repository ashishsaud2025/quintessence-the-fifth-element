-- src/game/spells.lua
-- Spell rules. Pure logic: no go.*, factory.*, msg.* in here.
--
-- Slot fields:          skill, cd
-- Effect fields (all):  kind, x, y, radius, power, statuses, color, alive, id (set by the system)
--   burst  (Nova):      hit (set of enemies already hit), life, life_max
--   puddle (Pool):      duration, duration_max, tick_timer, tick_interval
-- Hit event fields:     enemy, damage, statuses
local data = require "src.core.data"
local T = data.TUNING

local M = {}

-- ===== slots =====

function M.new_slot(skill)
	return { skill = skill, cd = 0 }
end

function M.slot_ready(slot)
	return slot.cd <= 0
end

function M.start_cooldown(slot)
	slot.cd = slot.skill.cooldown
end

function M.tick_slot(slot, dt)
	slot.cd = math.max(0, slot.cd - dt)
end

-- ===== small helpers =====

local function copy_list(list)
	local out = {}
	for i, v in ipairs(list) do out[i] = v end
	return out
end

local function distance(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

-- Keep the aim point within `range` of the caster.
function M.clamp_to_range(px, py, ax, ay, range)
	local dx, dy = ax - px, ay - py
	local d = math.sqrt(dx * dx + dy * dy)
	if d <= range or d == 0 then return ax, ay end
	return px + dx / d * range, py + dy / d * range
end

-- ===== building effects: a SNAPSHOT of the moment of the cast =====
-- One builder per shape id. Adding a shape means adding an entry here and in UPDATERS.

local BUILDERS = {}

function BUILDERS.burst(skill, px, py)
	return {
		kind = "burst",
		x = px, y = py,
		radius = skill.radius,
		power = skill.power,
		statuses = copy_list(skill.statuses),
		color = skill.color,
		hit = {},
		life = T.NOVA_LIFE, life_max = T.NOVA_LIFE,
		alive = true,
	}
end

function BUILDERS.puddle(skill, px, py, aim_x, aim_y)
	local x, y = M.clamp_to_range(px, py, aim_x, aim_y, T.POOL_RANGE)
	return {
		kind = "puddle",
		x = x, y = y,
		radius = skill.radius,
		power = skill.power,
		statuses = copy_list(skill.statuses),
		color = skill.color,
		duration = skill.duration, duration_max = skill.duration,
		tick_timer = 0, tick_interval = T.POOL_TICK,
		alive = true,
	}
end

-- Returns nil for a shape that has no builder yet.
function M.build_effect(skill, px, py, aim_x, aim_y)
	local build = BUILDERS[skill.shape_id]
	if not build then return nil end
	return build(skill, px, py, aim_x, aim_y)
end

-- ===== updating effects: each returns a list of hit events =====

local UPDATERS = {}

-- Instant: everyone inside is hit ONCE.
function UPDATERS.burst(fx, dt, enemies)
	local events = {}
	for _, e in ipairs(enemies) do
		if e.alive and not fx.hit[e] and distance(fx.x, fx.y, e.x, e.y) < fx.radius + e.radius then
			fx.hit[e] = true
			events[#events + 1] = { enemy = e, damage = fx.power, statuses = fx.statuses }
		end
	end
	fx.life = fx.life - dt
	if fx.life <= 0 then fx.alive = false end
	return events
end

-- Lingering: every tick_interval, everyone inside is hit for power / 2.
-- The timer subtracts the interval (it does not reset to 0), so the long-run rate stays exact.
function UPDATERS.puddle(fx, dt, enemies)
	local events = {}
	fx.duration = fx.duration - dt
	fx.tick_timer = fx.tick_timer + dt
	if fx.tick_timer >= fx.tick_interval then
		fx.tick_timer = fx.tick_timer - fx.tick_interval
		for _, e in ipairs(enemies) do
			if e.alive and distance(fx.x, fx.y, e.x, e.y) < fx.radius + e.radius then
				events[#events + 1] = { enemy = e, damage = fx.power / 2, statuses = fx.statuses }
			end
		end
	end
	if fx.duration <= 0 then fx.alive = false end
	return events
end

function M.update_effect(fx, dt, enemies)
	return UPDATERS[fx.kind](fx, dt, enemies)
end

return M