local data = require "src.core.data"
local T = data.TUNING

local M = {}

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

local function distance(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

-- statuses that go on the enemies, or (on_player = true) on the caster
local function statuses_for(skill, on_player)
	local out = {}
	for _, name in ipairs(skill.statuses) do
		if (data.STATUSES[name].on_player == true) == on_player then
			out[#out + 1] = name
		end
	end
	return out
end

function M.player_statuses(skill)
	return statuses_for(skill, true)
end

function M.clamp_to_range(px, py, aim_x, aim_y, range)
	local dx, dy = aim_x - px, aim_y - py
	local d = math.sqrt(dx * dx + dy * dy)
	if d <= range or d == 0 then return aim_x, aim_y end
	return px + dx / d * range, py + dy / d * range
end

-- LuaJIT has math.atan2, newer Lua only math.atan(y, x)
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function wrap_angle(a)
	while a > math.pi do a = a - 2 * math.pi end
	while a < -math.pi do a = a + 2 * math.pi end
	return a
end

local function in_cone(fx, e)
	local dx, dy = e.x - fx.x, e.y - fx.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist >= fx.radius then return false end
	if dist < 1 then return true end
	return math.abs(wrap_angle(atan2(dy, dx) - fx.angle)) < fx.arc / 2
end

local BUILDERS = {}

function BUILDERS.burst(skill, px, py)
	return {
		kind = "burst",
		x = px, y = py,
		radius = skill.radius,
		power = skill.power,
		statuses = statuses_for(skill, false),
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
		statuses = statuses_for(skill, false),
		color = skill.color,
		duration = skill.duration,
		tick_timer = 0, tick_interval = T.POOL_TICK,
		alive = true,
	}
end

function BUILDERS.cone(skill, px, py, aim_x, aim_y)
	return {
		kind = "cone",
		x = px, y = py,
		angle = atan2(aim_y - py, aim_x - px),
		arc = math.rad(data.SHAPES.cone.arc),
		radius = skill.radius,
		power = skill.power,
		statuses = statuses_for(skill, false),
		color = skill.color,
		hit = {},
		life = skill.duration, life_max = skill.duration,
		alive = true,
	}
end

function BUILDERS.orbit(skill, px, py)
	local shape = data.SHAPES.orbit
	local orbs = {}
	for i = 1, shape.orbs do
		local angle = (i - 1) * 2 * math.pi / shape.orbs
		orbs[i] = { angle = angle, x = px + math.cos(angle) * shape.ring, y = py + math.sin(angle) * shape.ring }
	end
	return {
		kind = "orbit",
		x = px, y = py,
		orbs = orbs,
		ring = shape.ring,
		spin = shape.spin,
		radius = skill.radius,
		power = skill.power,
		statuses = statuses_for(skill, false),
		color = skill.color,
		gaps = {},
		duration = skill.duration,
		alive = true,
	}
end

function BUILDERS.projectile(skill, px, py, aim_x, aim_y)
	local dx, dy = aim_x - px, aim_y - py
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist == 0 then dx, dy, dist = 1, 0, 1 end
	return {
		kind = "bolt",
		x = px, y = py,
		vx = dx / dist * T.BOLT_SPEED, vy = dy / dist * T.BOLT_SPEED,
		radius = skill.radius,
		power = skill.power,
		statuses = statuses_for(skill, false),
		color = skill.color,
		ttl = T.BOLT_TTL,
		alive = true,
	}
end

-- nil for shapes without a builder yet
function M.build_effect(skill, px, py, aim_x, aim_y)
	local build = BUILDERS[skill.shape_id]
	if not build then return nil end
	return build(skill, px, py, aim_x, aim_y)
end

local function event(fx, enemy, damage)
	return { enemy = enemy, damage = damage, statuses = fx.statuses, sx = fx.x, sy = fx.y }
end

local UPDATERS = {}

function UPDATERS.burst(fx, dt, world)
	local events = {}
	for _, e in ipairs(world.enemies) do
		if e.alive and not fx.hit[e] and distance(fx.x, fx.y, e.x, e.y) < fx.radius + e.radius then
			fx.hit[e] = true
			events[#events + 1] = event(fx, e, fx.power)
		end
	end
	fx.life = fx.life - dt
	if fx.life <= 0 then fx.alive = false end
	return events
end

function UPDATERS.cone(fx, dt, world)
	local events = {}
	for _, e in ipairs(world.enemies) do
		if e.alive and not fx.hit[e] and in_cone(fx, e) then
			fx.hit[e] = true
			events[#events + 1] = event(fx, e, fx.power)
		end
	end
	fx.life = fx.life - dt
	if fx.life <= 0 then fx.alive = false end
	return events
end

-- the timer keeps its remainder (minus the interval) so ticks stay on schedule
function UPDATERS.puddle(fx, dt, world)
	local events = {}
	fx.duration = fx.duration - dt
	fx.tick_timer = fx.tick_timer + dt
	if fx.tick_timer >= fx.tick_interval then
		fx.tick_timer = fx.tick_timer - fx.tick_interval
		for _, e in ipairs(world.enemies) do
			if e.alive and distance(fx.x, fx.y, e.x, e.y) < fx.radius + e.radius then
				events[#events + 1] = event(fx, e, fx.power / 2)
			end
		end
	end
	if fx.duration <= 0 then fx.alive = false end
	return events
end

-- stops at the first enemy it touches
function UPDATERS.bolt(fx, dt, world)
	local events = {}
	fx.x = fx.x + fx.vx * dt
	fx.y = fx.y + fx.vy * dt
	fx.ttl = fx.ttl - dt
	for _, e in ipairs(world.enemies) do
		if e.alive and distance(fx.x, fx.y, e.x, e.y) < fx.radius + e.radius then
			events[1] = event(fx, e, fx.power)
			fx.alive = false
			break
		end
	end
	local inside = fx.x > 0 and fx.x < T.ARENA_W and fx.y > 0 and fx.y < T.ARENA_H
	if fx.ttl <= 0 or not inside then fx.alive = false end
	return events
end

-- follows the player, so it reads world.player every frame
function UPDATERS.orbit(fx, dt, world)
	local events = {}
	fx.x, fx.y = world.player.x, world.player.y
	fx.duration = fx.duration - dt

	for e, left in pairs(fx.gaps) do
		left = left - dt
		fx.gaps[e] = left > 0 and left or nil
	end

	local turn = dt * fx.spin * 2 * math.pi
	for _, orb in ipairs(fx.orbs) do
		orb.angle = orb.angle + turn
		orb.x = fx.x + math.cos(orb.angle) * fx.ring
		orb.y = fx.y + math.sin(orb.angle) * fx.ring
		for _, e in ipairs(world.enemies) do
			if e.alive and not fx.gaps[e] and distance(orb.x, orb.y, e.x, e.y) < fx.radius + e.radius then
				fx.gaps[e] = T.ORBIT_HIT_GAP
				events[#events + 1] = event(fx, e, fx.power)
			end
		end
	end

	if fx.duration <= 0 then fx.alive = false end
	return events
end

-- world is { enemies = {...}, player = {...} }
function M.update_effect(fx, dt, world)
	return UPDATERS[fx.kind](fx, dt, world)
end

return M
