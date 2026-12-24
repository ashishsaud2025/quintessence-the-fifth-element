local data = require "src.core.data"
local infusion = require "src.game.infusion"
local quirks = require "src.game.quirks"
local util = require "src.core.util"
local level = require "src.game.level"
local T = data.TUNING
local SPLIT = data.QUIRK_DATA.split_in_two
local TRAIL = data.QUIRK_DATA.leaves_trail

local M = {}

-- quirk is the quirk the slot keeps when it is crafted again (nil: roll from the recipe)
function M.new_slot(skill, quirk)
	return { skill = skill, cd = 0, quirk = quirk }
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

-- a small short-lived pool left behind by the trail quirk
function M.patch(x, y, power, color, element)
	return {
		kind = "puddle", patch = true,
		elements = element and { element, element } or nil,
		x = x, y = y,
		radius = TRAIL.patch_radius,
		power = power * TRAIL.patch_power,
		statuses = {},
		color = color,
		duration = TRAIL.patch_life,
		tick_timer = 0, tick_interval = T.POOL_TICK,
		alive = true,
	}
end

-- every builder returns a list of effects and, optionally, a list of
-- { delay, opts } casts that should follow later
local BUILDERS = {}

function BUILDERS.burst(skill, cast, opts)
	local px, py = cast.px, cast.py
	local life = T.NOVA_LIFE / opts.speed_mul
	local function nova(size)
		return {
			kind = "burst",
			elements = skill.elements, compound = skill.compound,
			x = px, y = py,
			radius = skill.radius * size,
			power = skill.power * opts.power_mul,
			statuses = statuses_for(skill, false),
			color = skill.color,
			hit = {},
			life = life, life_max = life,
			alive = true,
		}
	end

	local list = { nova(opts.size_mul) }
	if opts.trail then
		list[2] = M.patch(px, py, list[1].power, skill.color, skill.elements[1])
	end
	local later
	if opts.split then
		later = { {
			delay = SPLIT.burst_delay,
			opts = util.merge(opts, {
				split = false, trail = false,
				size_mul = opts.size_mul * SPLIT.pool_scale,
				power_mul = opts.power_mul * SPLIT.strength,
			}),
		} }
	end
	return list, later
end

function BUILDERS.puddle(skill, cast, opts)
	local px, py = cast.px, cast.py
	local x, y = M.clamp_to_range(px, py, cast.ax, cast.ay, T.POOL_RANGE)
	x, y = level.last_free_on_ray(cast.level, px, py, x, y)
	local radius = skill.radius * opts.size_mul
	local function pool(cx, cy, r, share)
		return {
			kind = "puddle",
			elements = skill.elements, compound = skill.compound,
			reacted = {},
			x = cx, y = cy,
			radius = r,
			power = skill.power * opts.power_mul * share,
			statuses = statuses_for(skill, false),
			color = skill.color,
			duration = skill.duration,
			tick_timer = 0, tick_interval = T.POOL_TICK * opts.tick_mul,
			alive = true,
		}
	end

	local list = {}
	if opts.split then
		local offset = radius * SPLIT.pool_offset
		list[1] = pool(x - offset, y, radius * SPLIT.pool_scale, SPLIT.strength)
		list[2] = pool(x + offset, y, radius * SPLIT.pool_scale, SPLIT.strength)
	else
		list[1] = pool(x, y, radius, 1)
	end
	if opts.trail then
		local pools = #list
		for p = 1, pools do
			local src = list[p]
			for k = 1, TRAIL.pool_patches do
				local a = k / TRAIL.pool_patches * 2 * math.pi
				list[#list + 1] = M.patch(src.x + math.cos(a) * src.radius * 1.25,
					src.y + math.sin(a) * src.radius * 1.25, src.power, skill.color, skill.elements[1])
			end
		end
	end
	return list
end

function BUILDERS.cone(skill, cast, opts)
	local px, py = cast.px, cast.py
	local aim = atan2(cast.ay - py, cast.ax - px)
	local life = skill.duration / opts.speed_mul
	local function cone(angle, share)
		return {
			kind = "cone",
			elements = skill.elements, compound = skill.compound,
			x = px, y = py,
			angle = angle,
			arc = math.rad(data.SHAPES.cone.arc),
			radius = skill.radius * opts.size_mul,
			power = skill.power * opts.power_mul * share,
			statuses = statuses_for(skill, false),
			color = skill.color,
			hit = {},
			life = life, life_max = life,
			alive = true,
		}
	end

	if opts.split then
		local offset = math.rad(SPLIT.cone_angle_deg)
		return { cone(aim - offset, SPLIT.strength), cone(aim + offset, SPLIT.strength) }
	end
	return { cone(aim, 1) }
end

function BUILDERS.orbit(skill, cast, opts)
	local px, py = cast.px, cast.py
	local shape = data.SHAPES.orbit
	local size = opts.size_mul
	local count = shape.orbs + opts.extra_orbs
	local ring_radius = shape.ring * size
	-- the circle has count * step places; this orbit takes every step-th one from first
	local function ring(first, step, share)
		local orbs = {}
		for i = 1, count do
			local place = first + (i - 1) * step
			local angle = (place - 1) * 2 * math.pi / (count * step)
			orbs[i] = {
				place = place,
				angle = angle,
				x = px + math.cos(angle) * ring_radius,
				y = py + math.sin(angle) * ring_radius,
			}
		end
		return {
			kind = "orbit",
			elements = skill.elements, compound = skill.compound,
			x = px, y = py,
			orbs = orbs,
			ring = ring_radius,
			spin = shape.spin * opts.speed_mul,
			radius = skill.radius,
			power = skill.power * opts.power_mul * share,
			statuses = statuses_for(skill, false),
			color = skill.color,
			gaps = {},
			duration = skill.duration,
			trail = opts.trail and { timer = 0, power = skill.power * opts.power_mul } or nil,
			drops = opts.trail and {} or nil,
			alive = true,
		}
	end

	-- twice the orbs on the same circle: the second orbit fills the gaps of the first
	if opts.split then
		return { ring(1, 2, SPLIT.strength), ring(2, 2, SPLIT.strength) }
	end
	return { ring(1, 1, 1) }
end

function BUILDERS.projectile(skill, cast, opts)
	local px, py = cast.px, cast.py
	local aim = atan2(cast.ay - py, cast.ax - px)
	local speed = T.BOLT_SPEED * opts.speed_mul
	local function bolt(angle, share)
		local power = skill.power * opts.power_mul * share
		return {
			kind = "bolt",
			elements = skill.elements, compound = skill.compound,
			x = px, y = py,
			vx = math.cos(angle) * speed, vy = math.sin(angle) * speed,
			radius = skill.radius * opts.size_mul,
			power = power,
			statuses = statuses_for(skill, false),
			color = skill.color,
			ttl = T.BOLT_TTL,
			trail = opts.trail and { timer = 0, power = power } or nil,
			drops = opts.trail and {} or nil,
			alive = true,
		}
	end

	if opts.split then
		local offset = math.rad(SPLIT.angle_deg)
		return { bolt(aim - offset, SPLIT.strength), bolt(aim + offset, SPLIT.strength) }
	end
	return { bolt(aim, 1) }
end

function M.supports(skill)
	return BUILDERS[skill.shape_id] ~= nil
end

-- cast is { px, py, ax, ay, level }: where the caster stands, where it aims, and the room
function M.build_effects(skill, cast, opts)
	local build = BUILDERS[skill.shape_id]
	if not build then return nil end
	return build(skill, cast, opts or quirks.plain())
end

-- infused is the list of absorbed pools, or nil; the bonus is applied here and nowhere else
local function event(fx, enemy, damage, infused)
	local statuses = fx.statuses
	if infused then
		damage = infusion.damage(damage)
		statuses = infusion.merge_statuses(statuses, infused)
	end
	return {
		enemy = enemy, damage = damage, statuses = statuses, sx = fx.x, sy = fx.y,
		infused = infused, elements = fx.elements, compound = fx.compound, kind = fx.kind, color = fx.color,
	}
end

local NO_POOLS = {}

local function overlapping(pools, hits)
	local list = {}
	for _, pool in ipairs(pools or NO_POOLS) do
		if hits(pool) then list[#list + 1] = pool end
	end
	return list
end

-- spray and nova look once, in the first frame they exist
local function infuse_once(fx, world, hits)
	if fx.infuse_done then return end
	fx.infuse_done = true
	local list = overlapping(world.pools, hits)
	if #list > 0 then
		fx.infused = infusion.snapshot(list)
		fx.tint = infusion.tint(fx.infused, fx.color)
	end
end

-- bolts and orbs keep looking every frame; holder is the bolt or one orb
local function infuse_moving(holder, color, world, dt, hits)
	local list = overlapping(world.pools, hits)
	if not holder.infuse then
		if #list == 0 then return end
		holder.infuse = infusion.new()
	end
	holder.infused = infusion.advance(holder.infuse, list, dt)
	holder.tint = infusion.tint(holder.infused, color)
end

-- effects with a trail drop a marker every interval; the system turns markers into patches
local function emit_trail(fx, dt, interval, points)
	local trail = fx.trail
	if not trail then return end
	trail.timer = trail.timer + dt
	if trail.timer >= interval then
		trail.timer = trail.timer - interval
		for _, p in ipairs(points) do
			fx.drops[#fx.drops + 1] = { x = p.x, y = p.y, power = trail.power }
		end
	end
end

local UPDATERS = {}

function UPDATERS.burst(fx, dt, world)
	local events = {}
	infuse_once(fx, world, function(pool) return infusion.circle_hits(fx.x, fx.y, fx.radius, pool) end)
	for _, e in ipairs(world.enemies) do
		if e.alive and not fx.hit[e] and distance(fx.x, fx.y, e.x, e.y) < fx.radius + e.radius then
			fx.hit[e] = true
			events[#events + 1] = event(fx, e, fx.power, fx.infused)
		end
	end
	fx.life = fx.life - dt
	if fx.life <= 0 then fx.alive = false end
	return events
end

function UPDATERS.cone(fx, dt, world)
	local events = {}
	infuse_once(fx, world, function(pool)
		return infusion.sector_hits(fx.x, fx.y, fx.angle, fx.arc, fx.radius, pool)
	end)
	for _, e in ipairs(world.enemies) do
		if e.alive and not fx.hit[e] and in_cone(fx, e) then
			fx.hit[e] = true
			events[#events + 1] = event(fx, e, fx.power, fx.infused)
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

UPDATERS.cloud = UPDATERS.puddle

-- stops at the first enemy it touches
function UPDATERS.bolt(fx, dt, world)
	local events = {}
	local from_x, from_y = fx.x, fx.y
	fx.previous_x, fx.previous_y = from_x, from_y
	fx.x = fx.x + fx.vx * dt
	fx.y = fx.y + fx.vy * dt
	fx.ttl = fx.ttl - dt
	infuse_moving(fx, fx.color, world, dt, function(pool)
		return infusion.segment_hits(from_x, from_y, fx.x, fx.y, fx.radius, pool)
	end)
	emit_trail(fx, dt, TRAIL.bolt_interval, { fx })
	for _, e in ipairs(world.enemies) do
		if e.alive and distance(fx.x, fx.y, e.x, e.y) < fx.radius + e.radius then
			events[1] = event(fx, e, fx.power, fx.infused)
			fx.alive = false
			break
		end
	end
	if fx.ttl <= 0 or level.is_solid(world.level, fx.x, fx.y) then fx.alive = false end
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
		local from_x, from_y = orb.x, orb.y
		orb.angle = orb.angle + turn
		orb.x = fx.x + math.cos(orb.angle) * fx.ring
		orb.y = fx.y + math.sin(orb.angle) * fx.ring
		infuse_moving(orb, fx.color, world, dt, function(pool)
			return infusion.segment_hits(from_x, from_y, orb.x, orb.y, fx.radius, pool)
		end)
		for _, e in ipairs(world.enemies) do
			if e.alive and not fx.gaps[e] and distance(orb.x, orb.y, e.x, e.y) < fx.radius + e.radius then
				fx.gaps[e] = T.ORBIT_HIT_GAP
				events[#events + 1] = event(fx, e, fx.power, orb.infused)
			end
		end
	end
	emit_trail(fx, dt, TRAIL.orbit_interval, fx.orbs)

	if fx.duration <= 0 then fx.alive = false end
	return events
end

-- world is { enemies, player, level, pools }: pools are the live pools that can infuse
function M.update_effect(fx, dt, world)
	return UPDATERS[fx.kind](fx, dt, world)
end

return M
