local data = require "src.core.data"
local hash = require "src.core.hash"
local rng = require "src.core.rng"
local skills = require "src.core.skills"
local skillgen = require "src.core.skillgen"
local util = require "src.core.util"
local combat = require "src.game.combat"
local combo = require "src.game.combo"
local enemies = require "src.game.enemies"
local level = require "src.game.level"
local rooms = require "src.game.rooms"
local infusion = require "src.game.infusion"
local inventory = require "src.game.inventory"
local music = require "src.core.music"
local particles = require "src.game.particles"
local sfx = require "src.core.sfx"
local player = require "src.game.player"
local quirks = require "src.game.quirks"
local reaction = require "src.game.reaction"
local relics = require "src.game.relics"
local rewards = require "src.game.rewards"
local spells = require "src.game.spells"
local status = require "src.game.status"
local status_sys = require "src.systems.status_sys"
local anim = require "src.view.anim"
local room_view = require "src.view.room_view"
local spell_art = require "src.view.spell_art"
local camera = require "src.view.camera"
local story = require "src.core.story"
local T = data.TUNING

local M = {}

local function expect(label, got, want)
	if got == want then
		print("OK    " .. label)
	else
		print("FAIL  " .. label .. ": got " .. tostring(got) .. ", want " .. tostring(want))
	end
end

local function near(a, b)
	return math.abs(a - b) < 1e-6
end

local function dist(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

local HALL = level.parse(rooms.get(1).rows)

local function enemy_at(x, y, etype)
	return enemies.spawn(etype or "wisp", x, y)
end

local function world(list, pl)
	return { enemies = list, player = pl or { x = 0, y = 0 }, level = HALL }
end

local function cast_at(px, py, aim_x, aim_y)
	return { px = px, py = py, ax = aim_x or 0, ay = aim_y or 0, level = HALL }
end

-- the first effect a cast builds
local function build(skill, px, py, aim_x, aim_y, opts)
	return spells.build_effects(skill, cast_at(px, py, aim_x, aim_y), opts)[1]
end

local function plan_opts(quirk_id)
	return quirks.plan({ quirk_id = quirk_id }).opts
end

local function check_skillgen()
	expect('hash("")', hash.hash(""), 2166136261)
	expect('hash("a")', hash.hash("a"), 3826002220)
	expect('hash("foobar")', hash.hash("foobar"), 3214735720)
	local r = rng.new(1)
	expect("rng(1) first", math.floor(r() * 4294967296 + 0.5), 270369)
	expect("rng(1) second", math.floor(r() * 4294967296 + 0.5), 67634689)
	expect("rng(1) third", math.floor(r() * 4294967296 + 0.5), 2647435461)

	expect("quirk roll list length", #data.QUIRK_ROLL_IDS, 5)
	for _, id in ipairs(data.QUIRK_ROLL_IDS) do
		expect("quirk defined: " .. id, data.QUIRKS[id] ~= nil and data.QUIRK_DATA[id] ~= nil, true)
	end

	local a = skillgen.make("water", "fire", "projectile", "")
	local b = skillgen.make("fire", "water", "projectile", "")
	expect("same skill in either element order", a.power == b.power and a.quirk_id == b.quirk_id, true)
	local again = skillgen.make("water", "fire", "projectile", "")
	expect("same skill on a second call", again.power == a.power and again.quirk_id == a.quirk_id, true)
	local forced = skillgen.make("fire", "water", "projectile", "", "health_cost")
	expect("quirk override only changes the quirk", forced.power == a.power and forced.quirk_id == "health_cost", true)

	local g1 = skillgen.make("fire", "water", "projectile", "")
	expect("golden fire+water bolt power", g1.power, 7)
	expect("golden fire+water bolt quirk", g1.quirk_id, "repeat_once")
	local g2 = skillgen.make("fire", "fire", "projectile", "")
	expect("golden fire+fire bolt power", g2.power, 14)
	expect("golden fire+fire bolt quirk", g2.quirk_id, "leaves_trail")
	local g3 = skillgen.make("fire", "water", "projectile", "Ash")
	expect("golden named fire+water bolt power", g3.power, 8)
	expect("golden named fire+water bolt quirk", g3.quirk_id, "bigger_slower")

	local counts, total, lo, hi = {}, 0, math.huge, -math.huge
	for _, id in ipairs(data.QUIRK_ROLL_IDS) do counts[id] = 0 end
	local E, S = skills.element_ids(), skills.shape_ids()
	for i = 1, #E do
		for j = i, #E do
			for _, shape_id in ipairs(S) do
				local k = skillgen.make(E[i], E[j], shape_id, "")
				counts[k.quirk_id] = counts[k.quirk_id] + 1
				total = total + 1
				lo = math.min(lo, k.power)
				hi = math.max(hi, k.power)
			end
		end
	end
	print("Survey: " .. total .. " skills, power " .. lo .. ".." .. hi)
	for _, id in ipairs(data.QUIRK_ROLL_IDS) do print("  " .. id .. ": " .. counts[id]) end
end

local function check_spells()
	local nova_skill = skillgen.make("fire", "fire", "burst", "")
	local slot = spells.new_slot(nova_skill)
	expect("slot starts ready", spells.slot_ready(slot), true)
	spells.start_cooldown(slot)
	spells.tick_slot(slot, 2.0)
	expect("slot not ready after 2.0 s", spells.slot_ready(slot), false)
	spells.tick_slot(slot, 0.5)
	expect("slot ready after 2.5 s", spells.slot_ready(slot), true)

	local cx, cy = spells.clamp_to_range(100, 100, 900, 100, 300)
	expect("aim point is held to the range", cx == 400 and cy == 100, true)
	expect("an unknown shape is not supported", spells.supports({ shape_id = "none" }), false)
	expect("a known shape is supported", spells.supports(nova_skill), true)

	local nova = build(nova_skill, 480, 320)
	local near_wisp, far_wisp = enemy_at(530, 320), enemy_at(580, 320)
	expect("nova hits only the near enemy", #spells.update_effect(nova, 1 / 60, world({ near_wisp, far_wisp })), 1)
	expect("nova never hits twice", #spells.update_effect(nova, 1 / 60, world({ near_wisp, far_wisp })), 0)
	local late = enemy_at(540, 320)
	expect("an enemy walking in is hit once", #spells.update_effect(nova, 1 / 60, world({ near_wisp, late })), 1)

	local spray = skillgen.make("fire", "wind", "cone", "")
	local function sprayed(fx, ex, ey)
		return #spells.update_effect(fx, 0.01, world({ enemy_at(fx.x + ex, fx.y + ey) }))
	end
	local function right() return build(spray, 480, 320, 580, 320) end
	expect("spray hits (60, 30)", sprayed(right(), 60, 30), 1)
	expect("spray misses (60, 50)", sprayed(right(), 60, 50), 0)
	expect("spray misses (-60, 0)", sprayed(right(), -60, 0), 0)
	expect("spray misses (100, 0)", sprayed(right(), 100, 0), 0)
	expect("spray aimed left hits (-60, -3)", sprayed(build(spray, 480, 320, 380, 320), -60, -3), 1)
	expect("spray hits an enemy on top of the caster", sprayed(right(), 0, 0), 1)
	local cone = right()
	local victim = enemy_at(540, 330)
	expect("spray hits an enemy once",
		#spells.update_effect(cone, 0.125, world({ victim })) + #spells.update_effect(cone, 0.125, world({ victim })), 1)
	expect("spray still alive after 0.25 s", cone.alive, true)
	spells.update_effect(cone, 0.125, world({}))
	expect("spray over after 0.375 s", cone.alive, false)

	local pool_skill = skillgen.make("earth", "fire", "puddle", "")
	local pool = build(pool_skill, 100, 100, 900, 100)
	expect("pool is placed at the range limit", pool.x, 400)
	local inside = enemy_at(400, 160)
	local ticks, total = 0, 0
	while pool.alive do
		for _, h in ipairs(spells.update_effect(pool, 0.25, world({ inside }))) do
			ticks = ticks + 1
			total = total + h.damage
		end
	end
	expect("pool ticks 10 times in 5 s", ticks, 10)
	expect("pool total damage is 5 x power", total, 5 * pool_skill.power)

	local steam = skillgen.make("fire", "water", "projectile", "")
	local shot = build(steam, 480, 320, 580, 320)
	expect("bolt flies toward the aim point", shot.vx > 0 and near(shot.vy, 0), true)
	spells.update_effect(shot, 0.1, world({}))
	expect("bolt moves at the bolt speed", near(shot.x, 480 + T.BOLT_SPEED * 0.1), true)
	local ahead = enemy_at(shot.x + 15, 320)
	local hits = spells.update_effect(shot, 0.01, world({ ahead }))
	expect("bolt hits the enemy ahead", #hits, 1)
	expect("bolt stops on a hit", shot.alive, false)
	expect("bolt hit carries its statuses", hits[1].statuses[1], "push")
	local escaping = build(steam, 950, 320, 1000, 320)
	spells.update_effect(escaping, 0.1, world({}))
	expect("bolt dies outside the arena", escaping.alive, false)
	expect("bolt aimed at the caster goes right", build(steam, 480, 320, 480, 320).vx > 0, true)

	local tide = skillgen.make("water", "water", "orbit", "")
	local pl = { x = 480, y = 320 }
	local ring = build(tide, pl.x, pl.y)
	expect("orbit has 3 orbs", #ring.orbs, 3)
	spells.update_effect(ring, 0.01, world({}, pl))
	local on_ring = true
	for _, orb in ipairs(ring.orbs) do
		if not near(dist(orb.x, orb.y, pl.x, pl.y), 70) then on_ring = false end
	end
	expect("orbs sit on the ring", on_ring, true)
	pl.x, pl.y = 600, 400
	spells.update_effect(ring, 0.01, world({}, pl))
	local follows = true
	for _, orb in ipairs(ring.orbs) do
		if not near(dist(orb.x, orb.y, pl.x, pl.y), 70) then follows = false end
	end
	expect("orbs follow the player", follows, true)

	local target = enemy_at(ring.orbs[1].x, ring.orbs[1].y)
	local events = spells.update_effect(ring, 0.001, world({ target }, pl))
	expect("an orb hits an enemy it touches", #events, 1)
	expect("orbit hit does full power", events[1].damage, tide.power)
	expect("orbit hit comes from the player", events[1].sx == pl.x and events[1].sy == pl.y, true)
	expect("the same enemy is not hit again at once", #spells.update_effect(ring, 0.001, world({ target }, pl)), 0)
	target.x, target.y = 0, 0
	spells.update_effect(ring, 0.25, world({ target }, pl))
	spells.update_effect(ring, 0.25, world({ target }, pl))
	expect("the hit gap runs out after 0.5 s", ring.gaps[target], nil)
	local lasting = build(tide, 0, 0)
	local frames = 0
	while lasting.alive do
		spells.update_effect(lasting, 0.25, world({}))
		frames = frames + 1
	end
	expect("orbit lasts 6 s", frames, 24)
end

-- every orb of the orbits sits on one circle, with the same gap to the next orb
local function evenly_on_circle(rings, x, y, radius)
	local angles = {}
	for _, ring in ipairs(rings) do
		for _, orb in ipairs(ring.orbs) do
			if not near(dist(orb.x, orb.y, x, y), radius) then return false end
			angles[#angles + 1] = math.atan2(orb.y - y, orb.x - x) % (2 * math.pi)
		end
	end
	table.sort(angles)
	for i, angle in ipairs(angles) do
		local after = angles[i + 1] or angles[1] + 2 * math.pi
		if not near(after - angle, 2 * math.pi / #angles) then return false end
	end
	return true
end

local function check_quirks()
	local plain = quirks.plain()
	local split = plan_opts("split_in_two")
	local bigger = plan_opts("bigger_slower")
	local trail = plan_opts("leaves_trail")

	expect("a skill without a known quirk is unchanged", quirks.plan({ quirk_id = "none" }).opts.size_mul, 1)
	expect("repeat_once schedules a repeat", quirks.plan({ quirk_id = "repeat_once" }).repeat_delay, 0.25)
	expect("health_cost costs 5%", quirks.plan({ quirk_id = "health_cost" }).hp_cost.hp_frac, 0.05)

	local bolt_skill = skillgen.make("fire", "water", "projectile", "")
	local pair = spells.build_effects(bolt_skill, cast_at(480, 320, 580, 320), split)
	expect("split makes two bolts", #pair, 2)
	expect("split bolts fly apart", pair[1].vy < 0 and pair[2].vy > 0, true)
	expect("split bolts carry 60% power", near(pair[1].power, bolt_skill.power * 0.6), true)

	local spray = skillgen.make("fire", "wind", "cone", "")
	local cones = spells.build_effects(spray, cast_at(480, 320, 580, 320), split)
	expect("split makes two cones", #cones, 2)
	expect("split cones are 40 degrees apart", near(cones[2].angle - cones[1].angle, math.rad(40)), true)

	local pool_skill = skillgen.make("earth", "fire", "puddle", "")
	local pools = spells.build_effects(pool_skill, cast_at(480, 320, 580, 320), split)
	expect("split makes two pools", #pools, 2)
	expect("split pools are smaller", near(pools[1].radius, pool_skill.radius * 0.72), true)
	expect("split pools sit either side", near(pools[2].x - pools[1].x, 2 * pool_skill.radius * 0.6), true)

	local tide = skillgen.make("water", "water", "orbit", "")
	local rings = spells.build_effects(tide, cast_at(480, 320, 0, 0), split)
	expect("split makes two orbits", #rings, 2)
	expect("split doubles the orbs", #rings[1].orbs + #rings[2].orbs, 6)
	expect("split orbits carry 60% power", near(rings[1].power, tide.power * 0.6), true)
	for _, half in ipairs(rings) do
		spells.update_effect(half, 0.1, world({}, { x = 480, y = 320 }))
	end
	expect("split orbs share one evenly spaced circle", evenly_on_circle(rings, 480, 320, 70), true)

	local nova_skill = skillgen.make("fire", "fire", "burst", "")
	local first, later = spells.build_effects(nova_skill, cast_at(480, 320, 0, 0), split)
	expect("split nova starts with one nova", #first, 1)
	expect("split nova schedules a second one", later ~= nil and #later == 1 and later[1].delay == 0.3, true)
	local second = build(nova_skill, 480, 320, 0, 0, later[1].opts)
	expect("the second nova is smaller", near(second.radius, nova_skill.radius * 0.72), true)
	expect("the second nova carries 60% power", near(second.power, nova_skill.power * 0.6), true)
	expect("the second nova does not split again", select(2, spells.build_effects(nova_skill, cast_at(480, 320, 0, 0), later[1].opts)), nil)

	expect("bigger nova is 30% wider", near(build(nova_skill, 0, 0, 0, 0, bigger).radius, nova_skill.radius * 1.3), true)
	local big_shot = build(bolt_skill, 480, 320, 580, 320, bigger)
	expect("bigger bolt is wider", near(big_shot.radius, bolt_skill.radius * 1.3), true)
	expect("bigger bolt is 20% slower", near(dist(0, 0, big_shot.vx, big_shot.vy), T.BOLT_SPEED * 0.8), true)
	expect("bigger spray lingers longer", near(build(spray, 0, 0, 10, 0, bigger).life, 0.3 / 0.8), true)
	expect("bigger orbit spins slower", near(build(tide, 0, 0, 0, 0, bigger).spin, 1.5 * 0.8), true)
	expect("bigger pool ticks slower", near(build(pool_skill, 0, 0, 0, 0, bigger).tick_interval, 0.5 * 1.25), true)

	local with_patch = spells.build_effects(nova_skill, cast_at(480, 320, 0, 0), trail)
	expect("trail adds a patch under a nova", #with_patch, 2)
	local patch = with_patch[2]
	expect("a patch is small and short", patch.patch and patch.radius == 18 and patch.duration == 0.9, true)
	expect("a patch has half the power and no statuses", near(patch.power, nova_skill.power * 0.5) and #patch.statuses == 0, true)
	expect("trail adds three patches around a pool", #spells.build_effects(pool_skill, cast_at(480, 320, 480, 320), trail), 4)
	local trailing = build(bolt_skill, 480, 320, 580, 320, trail)
	spells.update_effect(trailing, 0.14, world({}))
	expect("a trailing bolt drops a marker every 0.14 s", #trailing.drops, 1)
	local orbiting = build(tide, 480, 320, 0, 0, trail)
	spells.update_effect(orbiting, 0.5, world({}, { x = 480, y = 320 }))
	expect("a trailing orbit drops one marker per orb every 0.5 s", #orbiting.drops, 3)

	local hurt = player.new(100, 100)
	expect("blood magic pays 5 hp", player.spend_health(hurt, 5, 1) and hurt.hp == 95, true)
	hurt.hp = 5
	expect("blood magic is refused below the minimum", player.spend_health(hurt, 5, 1) == false and hurt.hp == 5, true)
	hurt.hp = 6
	expect("blood magic may leave exactly 1 hp", player.spend_health(hurt, 5, 1) and hurt.hp == 1, true)
	expect("a plain cast has no modifiers", plain.split == false and plain.trail == false, true)
end

local function check_dash()
	local pl = player.new(480, 320)
	expect("a dash starts", player.start_dash(pl, 3, 4), true)
	expect("the dash direction is a unit vector", near(pl.dash.dx, 0.6) and near(pl.dash.dy, 0.8), true)
	expect("a dash protects the player", pl.invuln >= T.DASH_TIME + 0.12 - 1e-9, true)
	expect("a dash cannot start while dashing", player.start_dash(pl, 1, 0), false)

	player.move(pl, {}, 0.08, HALL)
	expect("the dash moves at dash speed", near(dist(480, 320, pl.x, pl.y), T.DASH_SPEED * 0.08), true)
	player.move(pl, {}, 0.08, HALL)
	expect("the dash covers its full distance", near(dist(480, 320, pl.x, pl.y), T.DASH_SPEED * T.DASH_TIME), true)
	local x = pl.x
	player.move(pl, { right = true }, 0.1, HALL)
	expect("walking resumes after the dash", near(pl.x - x, T.PLAYER_SPEED * 0.1), true)

	expect("the dash waits for its cooldown", player.start_dash(pl, 1, 0), false)
	player.update(pl, 0.5)
	player.update(pl, 0.5)
	expect("the dash is ready after 1 s", player.start_dash(pl, 1, 0), true)

	local edge = player.new(80, 128)
	player.start_dash(edge, -1, 0)
	for _ = 1, 20 do player.move(edge, {}, 0.01, HALL) end
	expect("a dash stops at a wall", edge.x >= 60 - 1e-6 and edge.x < 67, true)

	local still = player.new(480, 320)
	player.start_dash(still, 0, 0)
	expect("a dash with no direction goes right", still.dash.dx == 1 and still.dash.dy == 0, true)

	local protected = player.new(480, 320)
	player.start_dash(protected, 1, 0)
	expect("a dashing player takes no damage", select(1, player.take_damage(protected, 8)), false)
end

local function check_level()
	local lv = HALL
	expect("the hall has a player start", lv.start ~= nil, true)
	expect("the hall marks 5 enemies", #lv.spawns, 5)
	expect("the border is solid", level.is_solid(lv, 5, 5), true)
	expect("outside the grid is solid", level.is_solid(lv, -10, 300), true)
	expect("the middle is free", level.is_solid(lv, 480, 128), false)
	expect("a circle touching a wall is blocked", level.blocked(lv, 55, 128, 12), true)
	expect("a circle clear of a wall is free", level.blocked(lv, 61, 128, 12), false)
	local sx, sy = level.slide(lv, 61, 128, 50, 140, 12)
	expect("a step into a wall slides along it", sx == 61 and sy == 140, true)
	expect("a pillar blocks the line of sight", level.los(lv, 300, 416, 420, 416, 4), false)
	expect("open floor does not", level.los(lv, 300, 128, 420, 128, 4), true)
	local _, ly = level.last_free_on_ray(lv, 480, 320, 480, 700)
	expect("a ray stops before the wall", ly >= 560 and ly < 584, true)
	local fx = level.free_point_near(lv, 30, 128, 12)
	expect("a point inside a wall moves to free floor", fx >= 60, true)

	local cross = level.parse(rooms.get(2).rows)
	level.update_flow(cross, 408, 128)
	local _, dy = level.flow_dir(cross, 552, 128)
	expect("the flow field leads around a wall", dy ~= nil and dy > 0, true)
end

local function check_rooms()
	expect("there are 14 rooms", rooms.get(14) ~= nil and rooms.get(15) == nil and rooms.PRACTICE == 14, true)
	local parsed = 0
	for n = 1, 14 do
		if pcall(level.parse, rooms.get(n).rows) then parsed = parsed + 1 end
	end
	expect("every room parses", parsed, 14)
	local stuck = 0
	for n = 1, 13 do
		local lv = level.parse(rooms.get(n).rows)
		local _, exit = rooms.doors(lv, n, rooms.get(n))
		level.update_flow(lv, lv.start.x, lv.start.y)
		for _, spawn in ipairs(lv.spawns) do
			local c, r = level.cell_at(spawn.x, spawn.y)
			if not lv.dist[r][c] then stuck = stuck + 1 end
		end
		if n < 13 then
			local c, r = level.cell_at(exit.x, exit.y)
			if not (lv.dist[r][c - 1] or lv.dist[r][c + 1] or (lv.dist[r + 1] and lv.dist[r + 1][c])) then stuck = stuck + 1 end
		end
	end
	expect("every enemy and exit can be reached", stuck, 0)
	local hp8, hp9, hp12, hp13 = rooms.toughness(8), rooms.toughness(9), rooms.toughness(12), rooms.toughness(13)
	expect("enemies grow tougher after room 8, but not the boss", hp8 == 1 and hp9 > 1 and hp12 > hp9 and hp13 == 1, true)
	local function pace(n) return (select(3, rooms.toughness(n))) end
	local quicker = pace(0) == 1 and pace(1) == 1 and pace(rooms.PRACTICE) == 1
	for n = 2, 13 do
		quicker = quicker and pace(n) > pace(n - 1) and rooms.basic_cooldown(n) < rooms.basic_cooldown(n - 1)
	end
	expect("enemies walk and the basic attack fires faster in every room", quicker, true)
	expect("practice has the first room's basic attack", rooms.basic_cooldown(rooms.PRACTICE), rooms.basic_cooldown(1))

	local boss_room = level.parse(rooms.get(13).rows)
	expect("the boss room has one boss", #boss_room.spawns == 1 and boss_room.spawns[1].type == "boss", true)
	expect("room 13 is the boss room", rooms.is_boss(13) and not rooms.is_boss(12), true)

	local cross = level.parse(rooms.get(2).rows)
	local wave1, wave2 = rooms.split_waves(cross)
	expect("a room splits into two waves", #wave1 == 4 and #wave2 == 3, true)

	local alternate = level.parse(rooms.get(2).alternate_rows)
	local alt_wave1, alt_wave2 = rooms.split_waves(alternate)
	expect("both Crossroads layouts have four enemies then three", #alt_wave1 == 4 and #alt_wave2 == 3, true)
	local _, alt_exit = rooms.doors(alternate, 2, rooms.get(2))
	level.update_flow(alternate, alternate.start.x, alternate.start.y)
	local ec, er = level.cell_at(alt_exit.x, alt_exit.y)
	expect("the alternate Crossroads exit has a reachable approach", alternate.dist[er + 1][ec] ~= nil, true)

	local lv = level.parse(rooms.get(1).rows)
	local entry, exit = rooms.doors(lv, 1, rooms.get(1))
	expect("the player starts above the entry door", entry.y == 32 and lv.start.y == 80 and lv.start.x == entry.x, true)
	expect("room 1 has its exit on the right", exit.x == 936 and exit.y == 320, true)
	local facing, apart = true, 0
	local before = exit
	for n = 2, 13 do
		local here = level.parse(rooms.get(n).rows)
		local way_in, way_out = rooms.doors(here, n, rooms.get(n), before)
		local side = rooms.entry_side(n)
		if side == "bottom" then
			facing = facing and before.y == 608 and way_in.y == 32
			apart = math.max(apart, math.abs(before.x - way_in.x))
		else
			facing = facing and math.abs(before.x - way_in.x) == 912
			apart = math.max(apart, math.abs(before.y - way_in.y))
		end
		before = way_out
	end
	expect("each entry faces the exit before it", facing, true)
	expect("and is at most one tile out of line", apart <= 48, true)
	local arena_entry, arena_exit = rooms.doors(level.parse(rooms.get(14).rows), 14, rooms.get(14))
	expect("the training arena has no doors", arena_entry == nil and arena_exit == nil, true)
end

local function check_enemies()
	local count = 0
	for _ in pairs(enemies.ENEMY_TYPES) do count = count + 1 end
	expect("there are 7 enemy types", count, 7)

	local w = { player = { x = 600, y = 128 }, level = HALL, hidden = false }

	local brute = enemies.spawn("brute", 200, 128)
	enemies.update(brute, w, 1)
	expect("a brute walks at 40 px/s", near(brute.x, 240), true)

	local slinger = enemies.spawn("slinger", 300, 128)
	slinger.shoot_timer = 0
	local shots = enemies.update(slinger, w, 0.1)
	expect("a slinger with a clear line shoots", #shots == 1 and shots[1].kind == "bolt" and shots[1].speed == 220 and shots[1].damage == 6, true)
	expect("and waits for its next shot", near(slinger.shoot_timer, 2.0), true)
	local stunned = enemies.spawn("slinger", 300, 128)
	stunned.shoot_timer = 0
	status.apply(stunned, { "stun" })
	expect("a stunned slinger does not shoot", #enemies.update(stunned, w, 0.1), 0)
	local close = enemies.spawn("slinger", 500, 128)
	enemies.update(close, w, 0.1)
	expect("a slinger backs away when you are close", close.x < 500, true)
	local mid = enemies.spawn("slinger", 370, 128)
	enemies.update(mid, w, 0.1)
	expect("a slinger holds at mid range", near(mid.x, 370), true)
	local far = enemies.spawn("slinger", 200, 128)
	enemies.update(far, w, 0.1)
	expect("a slinger closes in when far", far.x > 200, true)

	local charger = enemies.spawn("charger", 200, 128)
	charger.charge_timer = 0
	enemies.update(charger, w, 0.1)
	expect("a charger winds up first", charger.windup > 0 and not charger.charging and near(charger.x, 200), true)
	enemies.update(charger, w, 0.6)
	expect("then it charges toward you", charger.charging and charger.charge_vx > 0.99, true)
	enemies.update(charger, w, 0.1)
	expect("it moves at charge speed", near(charger.x, 232), true)
	for _ = 1, 4 do enemies.update(charger, w, 0.1) end
	expect("and rests afterwards", not charger.charging and charger.charge_timer == 2.0, true)

	local slam = enemies.spawn("charger", 66, 128)
	slam.charging, slam.charge_vx, slam.charge_vy, slam.charge_time = true, -1, 0, 0.45
	enemies.update(slam, w, 0.05)
	expect("a charger that hits a wall is stunned", status.has(slam, "stun"), true)

	local boss = enemies.spawn("boss", 480, 320)
	boss.pattern_timer = 0
	local ring = enemies.update(boss, w, 0.1)
	expect("the boss fires a ring of 8 bolts", #ring == 8 and ring[1].kind == "bolt" and ring[1].speed == 180, true)
	boss.pattern_timer = 0
	enemies.update(boss, w, 0.1)
	expect("then it stops and warns of a charge", boss.windup > 0 and not boss.charging, true)
	local bx = boss.x
	enemies.update(boss, w, 0.3)
	expect("it holds still while it warns", boss.x == bx and not boss.charging, true)
	enemies.update(boss, w, 0.4)
	expect("then it charges", boss.charging, true)
	boss.charging = false
	boss.pattern_timer = 0
	local summons = enemies.update(boss, w, 0.1)
	expect("then it summons two wisps", #summons == 2 and summons[1].kind == "summon" and summons[1].etype == "wisp", true)
	boss.pattern_timer = 0
	expect("and starts over with the ring", #enemies.update(boss, w, 0.1), 8)

	local angry = enemies.spawn("boss", 480, 320)
	angry.hp = angry.max_hp / 2
	local rage = enemies.update(angry, w, 0.1)
	expect("the boss is enraged at half health", angry.enraged and #rage == 1 and rage[1].kind == "rage", true)
	angry.pattern_timer = 0
	expect("then its ring has 12 bolts and comes sooner", #enemies.update(angry, w, 0.1) == 12 and angry.pattern_timer == 2.0, true)
	local tough = enemies.spawn("slinger", 0, 0, 1.4, 1.2)
	expect("a tougher slinger has more health and damage", tough.hp == 21 and tough.max_hp == 21 and tough.bolt_damage == 7, true)

	local dummy = enemies.spawn("dummy", 480, 320)
	combat.apply_damage(dummy, 500)
	expect("a dummy cannot be killed", dummy.alive and dummy.hp == dummy.max_hp, true)

	local bolt = combat.new_enemy_bolt(0, 0, 100, 0, 220, 6)
	expect("an enemy bolt flies at its speed", bolt.vx == 220 and bolt.power == 6 and bolt.radius == 4 and bolt.ttl == 3, true)
end

local function check_progression()
	local fire_skill = skillgen.make("fire", "fire", "projectile", "")
	local water_skill = skillgen.make("water", "water", "projectile", "")

	local none = relics.mods({}, fire_skill)
	expect("no relics change nothing", none.power_mul == 1 and none.extra_orbs == 0, true)
	local heart = { inferno_heart = true }
	expect("Inferno Heart boosts fire skills", near(relics.mods(heart, fire_skill).power_mul, 1.15), true)
	expect("and leaves water skills alone", relics.mods(heart, water_skill).power_mul, 1)
	expect("Orbital Crown adds an orb", relics.mods({ orbital_crown = true }, fire_skill).extra_orbs, 1)
	expect("Ancient Catalyst lengthens statuses by 20%", near(relics.status_mul({ ancient_catalyst = true }), 1.2), true)
	expect("without it statuses are normal", relics.status_mul({}), 1)
	local crystal = { echoing_crystal = true }
	expect("the 5th cast echoes", relics.echo_strength(crystal, 5), 0.5)
	expect("the 4th does not", relics.echo_strength(crystal, 4), nil)
	expect("the 10th does", relics.echo_strength(crystal, 10), 0.5)
	expect("there is no echo without the crystal", relics.echo_strength({}, 5), nil)

	local function draw_zero() return 0 end
	local room1 = rewards.offer(1, {}, draw_zero)
	expect("a normal room offers three ingredient cards", #room1 == 3 and room1[1].kind ~= "relic", true)
	local seen, unique = {}, true
	for _, card in ipairs(rewards.offer(1, {}, math.random)) do
		local key = card.kind .. card.id
		if seen[key] then unique = false end
		seen[key] = true
	end
	expect("the three cards differ", unique, true)
	local milestone = rewards.offer(3, {}, draw_zero)
	expect("room 3 offers a relic first", #milestone == 3 and milestone[1].kind == "relic", true)
	local everything = { inferno_heart = true, echoing_crystal = true, ancient_catalyst = true, orbital_crown = true }
	local no_relic = rewards.offer(3, everything, draw_zero)
	expect("no relic is offered once you own them all", #no_relic == 3 and no_relic[1].kind ~= "relic", true)
	expect("an owned relic is not offered again", rewards.offer(3, heart, draw_zero)[1].id ~= "inferno_heart", true)

	local inv = inventory.new()
	expect("a new inventory is empty", #inventory.owned_elements(inv) == 0 and not inventory.can_craft_any(inv), true)
	inventory.add(inv, "element", "fire")
	inventory.add(inv, "shape", "orbit")
	expect("one fire is not enough for fire+fire", inventory.can_craft(inv, "fire", "fire", "orbit"), false)
	inventory.add(inv, "element", "fire")
	expect("two fires and a shape make fire+fire", inventory.can_craft(inv, "fire", "fire", "orbit"), true)
	expect("crafting uses the ingredients", inventory.craft(inv, "fire", "fire", "orbit") and inv.elements.fire == 0 and inv.shapes.orbit == 0, true)
	expect("and cannot be repeated", inventory.craft(inv, "fire", "fire", "orbit"), false)
	inventory.add(inv, "element", "water")
	inventory.add(inv, "element", "earth")
	inventory.add(inv, "shape", "cone")
	expect("two different elements need one each", inventory.can_craft(inv, "water", "earth", "cone"), true)
	expect("something is craftable", inventory.can_craft_any(inv), true)
	local pair = { "water", "earth" }
	expect("the selection cycles through what you own",
		inventory.next_in(pair, "water") == "earth" and inventory.next_in(pair, "earth") == "water", true)
	expect("a slot keeps its quirk when crafted again", spells.new_slot(fire_skill, "split_in_two").quirk, "split_in_two")

	local function pool_of(a, b)
		return build(skillgen.make(a, b, "puddle", ""), 480, 320, 480, 320)
	end
	local fire_pool = pool_of("fire", "fire")
	expect("a pure pool is eligible", reaction.eligible(fire_pool), true)
	expect("a mixed pool is not", reaction.eligible(pool_of("fire", "water")), false)
	expect("a trail patch is not", reaction.eligible(spells.patch(0, 0, 10, { r = 1, g = 1, b = 1 })), false)
	expect("every effect knows its elements",
		build(fire_skill, 480, 320, 580, 320).elements ~= nil
		and build(skillgen.make("fire", "wind", "cone", ""), 480, 320, 580, 320).elements ~= nil
		and build(skillgen.make("fire", "fire", "burst", ""), 480, 320).elements ~= nil, true)

	local steam = reaction.reaction_for(fire_pool, { "water", "water" })
	expect("water on a fire pool is a steam vent", steam ~= nil and steam.id == "steam_vent", true)
	expect("it adds the steam statuses", steam ~= nil and #steam.added == 2 and steam.added[1] == "push" and steam.added[2] == "blind", true)
	expect("wind on a fire pool is not a reaction", reaction.reaction_for(fire_pool, { "wind", "wind" }), nil)
	expect("the same element does nothing", reaction.reaction_for(fire_pool, { "fire", "fire" }), nil)
	reaction.start(fire_pool, steam)
	expect("the pool gains the statuses", fire_pool.statuses[2] == "push" and fire_pool.statuses[3] == "blind", true)
	expect("only one reaction at a time", reaction.reaction_for(fire_pool, { "earth", "earth" }), nil)
	expect("a reaction lasts 3 s", reaction.tick(fire_pool, 1.5) == false and reaction.tick(fire_pool, 1.5) == true, true)
	expect("then the pool is back to its own statuses", #fire_pool.statuses == 1 and fire_pool.statuses[1] == "burn", true)
	expect("the same pair does not react twice", reaction.reaction_for(fire_pool, { "water" }), nil)
	local molten = reaction.reaction_for(fire_pool, { "earth" })
	expect("a different element can react afterwards", molten ~= nil and molten.id == "molten_ground" and molten.added[1] == "slow" and #molten.added == 1, true)
	local dust = reaction.reaction_for(pool_of("earth", "earth"), { "wind" })
	expect("wind on an earth pool is a dust devil", dust ~= nil and dust.id == "dust_devil" and dust.added[1] == "confuse", true)

	local tide = skillgen.make("water", "water", "orbit", "")
	local crown = util.merge(quirks.plain(), { extra_orbs = 1 })
	expect("the crown gives a fourth orb", #build(tide, 480, 320, 0, 0, crown).orbs, 4)
	local halves = spells.build_effects(tide, cast_at(480, 320, 0, 0), util.merge(crown, { split = true }))
	expect("a split crowned orbit has 8 orbs", #halves[1].orbs + #halves[2].orbs, 8)
	expect("and they share one circle too", evenly_on_circle(halves, 480, 320, 70), true)

	local burning = enemy_at(100, 128)
	status.apply(burning, { "burn" }, 1.2)
	expect("the catalyst lengthens a status", near(burning.statuses.burn, 3.6), true)
	local struck = enemy_at(100, 128)
	combat.hit(struck, 1, { "stun" }, 0, 0, 1.2)
	expect("a hit passes the multiplier on", near(struck.statuses.stun, 1.44), true)
end

local function pool_at(x, y, a, b)
	local pool = build(skillgen.make(a, b, "puddle", ""), 480, 320, 480, 320)
	pool.x, pool.y = x, y
	return pool
end

local function with_pools(list, pools)
	local w = world(list)
	w.pools = pools
	return w
end

local function has_name(list, name)
	for _, n in ipairs(list) do
		if n == name then return true end
	end
	return false
end

local function check_infusion()
	local tide = pool_at(100, 100, "water", "water")
	expect("a pool carries its compound", tide.compound, "Tide")
	expect("a live pool can infuse", infusion.eligible(tide), true)
	expect("a trail patch cannot", infusion.eligible(spells.patch(0, 0, 10, { r = 1, g = 1, b = 1 })), false)
	expect("a cloud cannot", infusion.eligible(combo.dense_cloud(0, 0)), false)
	expect("a bolt cannot", infusion.eligible(build(skillgen.make("fire", "fire", "projectile", ""), 0, 0, 10, 0)), false)
	local dead = pool_at(0, 0, "water", "water")
	dead.alive = false
	local spent = pool_at(0, 0, "water", "water")
	spent.duration = 0
	expect("a dead or spent pool cannot", infusion.eligible(dead) or infusion.eligible(spent), false)
	expect("pools() keeps only the ones that can", #infusion.pools({ tide, dead, spent, spells.patch(0, 0, 1, tide.color) }), 1)

	expect("a circle touching the pool", infusion.circle_hits(100, 170, 15, tide), true)
	expect("a circle just out of reach", infusion.circle_hits(100, 200, 15, tide), false)
	expect("a fast path crossing a small pool", infusion.segment_hits(0, 100, 200, 100, 8, pool_at(100, 100, "water", "water")), true)
	expect("a path that ends short of the pool", infusion.segment_hits(0, 0, 50, 0, 8, tide), false)
	local arc = math.rad(70)
	expect("a cone reaches a pool in front", infusion.sector_hits(0, 100, 0, arc, 90, tide), true)
	expect("not one behind the caster", infusion.sector_hits(0, 100, 0, arc, 90, pool_at(-100, 100, "water", "water")), false)
	expect("not one out of range", infusion.sector_hits(0, 100, 0, arc, 90, pool_at(400, 100, "water", "water")), false)
	expect("a caster standing in the pool", infusion.sector_hits(100, 120, math.pi, arc, 90, tide), true)

	local record = infusion.new()
	local live = infusion.advance(record, { tide }, 0.1)
	expect("touching a pool absorbs it", #live == 1 and live[1].compound == "Tide", true)
	tide.statuses[#tide.statuses + 1] = "burn"
	expect("the entry keeps its own copy of the statuses", #live[1].statuses, 2)
	expect("leaving keeps it for a grace time", infusion.advance(record, {}, 0.4) ~= nil and infusion.advance(record, {}, 0.4) ~= nil, true)
	expect("then it runs out", infusion.advance(record, {}, 0.3), nil)

	local back = infusion.new()
	infusion.advance(back, { tide }, 0.1)
	infusion.advance(back, {}, 0.9)
	infusion.advance(back, { tide }, 0.1)
	expect("touching again restarts the grace", infusion.advance(back, {}, 0.9) ~= nil, true)

	local first, second = pool_at(0, 0, "water", "water"), pool_at(0, 0, "earth", "earth")
	local both = infusion.new()
	infusion.advance(both, { first }, 0.1)
	local pair = infusion.advance(both, { second, first }, 0.1)
	expect("older pools come first", pair[1].compound == "Tide" and pair[2].compound == "Quake", true)
	expect("a snapshot lists every pool", #infusion.snapshot({ first, second }), 2)

	local merged = infusion.merge_statuses({ "burn", "slow" }, { { statuses = { "slow", "pull", "hide_self", "nonsense" } } })
	expect("merging keeps native first, no repeats, nothing for the player",
		#merged == 3 and merged[1] == "burn" and merged[2] == "slow" and merged[3] == "pull", true)
	expect("an infused hit does 25% more", near(infusion.damage(10), 12.5), true)
	expect("no tint without a pool", infusion.tint(nil, { r = 1, g = 0, b = 0 }), nil)
	local tinted = infusion.tint({ { color = { r = 0, g = 0, b = 1 } } }, { r = 1, g = 0, b = 0 })
	expect("the tint is halfway to the pool colour", near(tinted.r, 0.5) and near(tinted.b, 0.5), true)

	local inferno = skillgen.make("fire", "fire", "projectile", "")
	local function fly(pools, start_x)
		local bolt = build(inferno, start_x or 0, 100, 1000, 100)
		local target = enemy_at(300, 100)
		local ev
		for _ = 1, 40 do
			local events = spells.update_effect(bolt, 0.05, with_pools({ target }, pools))
			if events[1] then ev = events[1] break end
		end
		return ev, bolt
	end
	local plain = fly({ pool_at(100, 100, "water", "water") and nil })
	local ev, bolt = fly({ pool_at(100, 100, "water", "water") })
	expect("a bolt without a pool is unchanged", plain ~= nil and near(plain.damage, inferno.power), true)
	expect("a bolt through a pool hits 25% harder", ev ~= nil and near(ev.damage, inferno.power * 1.25), true)
	expect("and carries the pool's statuses after its own",
		ev ~= nil and ev.statuses[1] == "burn" and has_name(ev.statuses, "pull") and has_name(ev.statuses, "slow"), true)
	expect("an infused bolt is tinted", bolt.tint ~= nil, true)

	local skipper = build(inferno, 0, 100, 1000, 100)
	spells.update_effect(skipper, 0.5, with_pools({}, { pool_at(100, 100, "water", "water") }))
	expect("a frame that jumps over a small pool still infuses", skipper.infused ~= nil, true)

	local gone = pool_at(100, 100, "water", "water")
	local chaser = build(inferno, 90, 100, 1000, 100)
	spells.update_effect(chaser, 0.01, with_pools({}, { gone }))
	gone.alive = false
	spells.update_effect(chaser, 0.5, with_pools({}, {}))
	expect("a bolt stays infused after its pool is gone", chaser.infused ~= nil, true)
	spells.update_effect(chaser, 0.6, with_pools({}, {}))
	expect("until the grace time is up", chaser.infused == nil and chaser.tint == nil, true)

	local spray = skillgen.make("fire", "wind", "cone", "")
	local near_pool = pool_at(60, 100, "water", "water")
	local cone = build(spray, 0, 100, 100, 100)
	local hit = enemy_at(50, 100)
	local events = spells.update_effect(cone, 0.01, with_pools({ hit }, { near_pool }))
	expect("a spray through a pool hits 25% harder", events[1] ~= nil and near(events[1].damage, spray.power * 1.25), true)
	spells.update_effect(cone, 0.01, with_pools({ hit }, {}))
	expect("a spray looks only once", cone.infused ~= nil, true)
	local behind = build(spray, 0, 100, 100, 100)
	local unhit = spells.update_effect(behind, 0.01, with_pools({ enemy_at(50, 100) }, { pool_at(-100, 100, "water", "water") }))
	expect("a pool behind the caster does nothing", unhit[1] ~= nil and near(unhit[1].damage, spray.power), true)

	local nova = skillgen.make("earth", "fire", "burst", "")
	local blast = build(nova, 100, 100)
	local burst = spells.update_effect(blast, 0.01, with_pools({ enemy_at(120, 100) }, { pool_at(150, 100, "water", "water") }))
	expect("a nova overlapping a pool hits 25% harder", burst[1] ~= nil and near(burst[1].damage, nova.power * 1.25), true)
	local far_blast = build(nova, 100, 100)
	local far = spells.update_effect(far_blast, 0.01, with_pools({ enemy_at(120, 100) }, { pool_at(400, 100, "water", "water") }))
	expect("a nova away from it does not", far[1] ~= nil and near(far[1].damage, nova.power), true)

	local orbit = build(skillgen.make("fire", "fire", "orbit", ""), 480, 320, 0, 0)
	spells.update_effect(orbit, 0.01, with_pools({}, { pool_at(550, 320, "water", "water") }))
	expect("only the orb in the pool is infused", orbit.orbs[1].infused ~= nil and orbit.orbs[2].infused == nil, true)
	expect("and only that orb is tinted", orbit.orbs[1].tint ~= nil and orbit.orbs[2].tint == nil, true)

	local victim = enemy_at(480, 320)
	local host = pool_at(480, 320, "fire", "fire")
	host.tick_timer = host.tick_interval
	local pool_events = spells.update_effect(host, 0.01, with_pools({ victim }, { pool_at(480, 320, "water", "water") }))
	expect("a pool is never infused", pool_events[1] ~= nil and near(pool_events[1].damage, host.power / 2), true)
end

local function check_combos()
	local mud = pool_at(0, 0, "earth", "water")
	expect("mud is mud", mud.compound, "Mud")
	expect("fire pool burns for cyclones", combo.is_fire_pool(pool_at(0, 0, "fire", "fire")), true)
	expect("so does a pool that only holds fire", combo.is_fire_pool(pool_at(0, 0, "fire", "water")), true)
	expect("water does not", combo.is_fire_pool(pool_at(0, 0, "water", "water")), false)
	expect("neither does plain mud", combo.is_fire_pool(mud), false)
	expect("a trail patch never does", combo.is_fire_pool(spells.patch(0, 0, 10, { r = 1, g = 1, b = 1 })), false)

	expect("only mud ignites", combo.can_ignite(pool_at(0, 0, "fire", "fire")), false)
	expect("fire ignites mud", combo.ignite(mud), true)
	expect("the mud keeps its root and gains burn", mud.statuses[1] == "root" and mud.statuses[2] == "burn", true)
	expect("burning mud counts as a fire pool", combo.is_fire_pool(mud), true)
	expect("it ignites once at a time", combo.ignite(mud), false)
	expect("it burns for 3 s", combo.tick(mud, 2.9) == false and mud.burning ~= nil, true)
	expect("then cools down", combo.tick(mud, 0.2), true)
	expect("back to plain root", #mud.statuses == 1 and mud.statuses[1] == "root" and mud.burning == nil, true)
	expect("and cannot be ignited again", combo.ignite(mud), false)

	local already = pool_at(0, 0, "earth", "water")
	already.statuses[#already.statuses + 1] = "burn"
	combo.ignite(already)
	combo.tick(already, 3.1)
	expect("a burn the mud already had is not taken away", has_name(already.statuses, "burn"), true)

	local flames = pool_at(0, 0, "fire", "fire")
	expect("a pool that is not on fire gets no cyclone", combo.cyclone_touch(pool_at(0, 0, "water", "water"), 1), nil)
	expect("wind starts a cyclone", combo.cyclone_touch(flames, 3), "started")
	expect("more wind extends it", combo.cyclone_touch(flames, 1) == "extended" and flames.cyclone.left == 3, true)
	combo.tick(flames, 1)
	expect("it grows while the wind blows", near(flames.radius, 60 + data.TUNING.CYCLONE_GROW), true)
	combo.tick(flames, 1)
	expect("and never past the cap", flames.radius, data.TUNING.CYCLONE_MAX_RADIUS)
	combo.tick(flames, 1)
	expect("then shrinks once the wind stops", near(flames.radius, data.TUNING.CYCLONE_MAX_RADIUS - data.TUNING.CYCLONE_DECAY) and flames.cyclone ~= nil, true)
	combo.cyclone_touch(flames, 2)
	combo.tick(flames, 0.5)
	expect("new wind grows it again", flames.radius > 65, true)
	combo.tick(flames, 2)
	expect("it settles back to the old size and the record clears", flames.radius == 60 and flames.cyclone == nil, true)

	local huge = pool_at(0, 0, "fire", "fire")
	huge.radius = data.TUNING.CYCLONE_MAX_RADIUS
	expect("a pool at the cap gets no cyclone", combo.cyclone_touch(huge, 1), nil)
	local lit = pool_at(0, 0, "earth", "water")
	combo.ignite(lit)
	expect("burning mud takes a cyclone", combo.cyclone_touch(lit, 1), "started")

	local cloud = combo.dense_cloud(10, 20)
	expect("a cloud blinds and confuses", cloud.statuses[1] == "blind" and cloud.statuses[2] == "confuse" and cloud.power == 0, true)
	local inside, outside = enemy_at(50, 20), enemy_at(400, 20)
	local ticks = spells.update_effect(cloud, 0.5, world({ inside, outside }))
	expect("only enemies inside are hit, for no damage", #ticks == 1 and ticks[1].enemy == inside and ticks[1].damage == 0, true)
	spells.update_effect(cloud, 0.5, world({}))
	spells.update_effect(cloud, 0.5, world({}))
	expect("the cloud lasts 2 s", cloud.alive and (spells.update_effect(cloud, 0.5, world({})) and not cloud.alive), true)

	local steam = pool_at(0, 0, "fire", "water")
	local dust = pool_at(0, 0, "earth", "wind")
	expect("steam meeting dust mixes", combo.can_mix(steam, dust), true)
	expect("not the other way round", combo.can_mix(dust, steam), false)
	expect("not steam with steam", combo.can_mix(steam, pool_at(0, 0, "fire", "water")), false)
	combo.mark_mixed(steam, dust)
	expect("once per pair", combo.can_mix(steam, dust), false)

	local target = enemy_at(100, 100)
	combat.hit(target, 0, { "blind" }, 0, 0, 1)
	expect("a hit of 0 changes no hp and sets no flash", target.hp == target.max_hp and target.flash_timer == 0, true)
	expect("but still applies statuses", status.has(target, "blind"), true)

	expect("infusion tuning", data.TUNING.INFUSE_DAMAGE_MUL == 1.25 and data.TUNING.INFUSE_GRACE == 1, true)
	expect("combo tuning", data.TUNING.BURNING_MUD_TIME == 3 and data.TUNING.DENSE_CLOUD_RADIUS == 80 and data.TUNING.MAX_CLOUDS == 6, true)
end

local function recorder()
	local log = { plays = {}, stops = {}, gains = {} }
	sfx.reset()
	sfx.backend = function(id, props) log.plays[#log.plays + 1] = { id = id, props = props } end
	sfx.stop_backend = function(id) log.stops[#log.stops + 1] = id end
	sfx.gain_backend = function(id, gain) log.gains[#log.gains + 1] = { id = id, gain = gain } end
	sfx.random = function() return 0.5 end
	return log
end

local function played(log, id)
	local n = 0
	for _, p in ipairs(log.plays) do
		if p.id == id then n = n + 1 end
	end
	return n
end

local function check_audio()
	sfx.reset()
	sfx.backend = nil
	expect("no sound without a backend", sfx.play("pl_dash"), false)

	local log = recorder()
	expect("an unknown id is ignored", sfx.play("nonsense"), false)
	expect("a known id plays", sfx.play("pl_dash", { x = 960 }), true)
	expect("sounds on the right are panned right", near(log.plays[1].props.pan, 0.6), true)
	expect("and on the left, left", near(sfx.pan_for_x(0), -0.6), true)
	expect("a sound with no place is centred", sfx.pan_for_x(nil), 0)
	expect("the same sound is held back for its min gap", sfx.play("pl_dash"), false)
	sfx.update(0.06)
	expect("then plays again", sfx.play("pl_dash"), true)
	sfx.update(0.06)
	expect("never more voices than its limit", sfx.play("pl_dash"), false)
	sfx.update(1)
	expect("a voice frees up when it ends", sfx.play("pl_dash"), true)

	local quiet = recorder()
	sfx.play("pl_dash", { gain = 0.5 })
	expect("gain is the clip's gain times the bus", near(quiet.plays[1].props.gain, 0.78 * 0.5), true)
	sfx.set_bus("master", 0)
	sfx.update(1)
	sfx.play("pl_dash")
	expect("the master volume silences it", quiet.plays[2].props.gain, 0)
	sfx.set_bus("master", 1)

	local casting = recorder()
	local skill = skillgen.make("fire", "water", "burst", "", "split_in_two")
	sfx.cast(skill, 480)
	expect("a cast plays the shape, element, compound and quirk sounds",
		played(casting, "cast_burst") == 1 and played(casting, "el_fire_cast") == 1
		and played(casting, "sig_steam") == 1 and played(casting, "qk_split") == 1, true)
	local first = casting.plays[1].props.speed
	sfx.reset()
	sfx.cast(skill, 480)
	expect("a recipe always sounds the same", casting.plays[#casting.plays - 3].props.speed, first)
	expect("a hit sounds like the second element", sfx.hit({ "fire", "earth" }, 480) and played(casting, "el_earth_hit") == 1, true)
	expect("every status has a cue", sfx.SOUNDS.st_burn ~= nil and sfx.SOUNDS.st_hide ~= nil and sfx.SOUNDS.st_spread == nil, true)

	local loops = recorder()
	sfx.loop_set("pool", 1)
	expect("a loop starts once", sfx.is_playing("loop_pool") and played(loops, "loop_pool"), 1)
	sfx.loop_set("pool", 3)
	expect("more pools make it louder, not a second voice", played(loops, "loop_pool") == 1 and #loops.gains == 1 and loops.gains[1].gain > loops.plays[1].props.gain, true)
	sfx.loop_set("pool", 0)
	expect("no pools stop it", not sfx.is_playing("loop_pool") and loops.stops[1], "loop_pool")

	local many = recorder()
	local ok = 0
	for i = 1, 30 do
		sfx.update(0.2)
		for _, id in ipairs({ "el_fire_hit", "en_die", "st_burn", "ui_pick", "pl_hurt", "rx_flare" }) do
			if sfx.play(id) then ok = ok + 1 end
		end
		sfx.update(0)
	end
	expect("a busy fight never passes the global voice limit", ok > 0 and #many.plays == ok, true)

	local m = recorder()
	music.reset()
	music.set_state("ROOM", 0)
	expect("room music starts three layers", played(m, "mus_room_pad") == 1 and played(m, "mus_room_rhythm") == 1 and played(m, "mus_room_lead") == 1, true)
	expect("only the pad is audible at first", m.plays[1].props.gain > 0 and m.plays[2].props.gain == 0 and m.plays[3].props.gain == 0, true)
	music.set_state("ROOM", 0)
	expect("asking for the same state does nothing", #m.plays, 3)
	music.set_intensity(1)
	for _ = 1, 20 do music.update(0.5) end
	local last = {}
	for _, g in ipairs(m.gains) do last[g.id] = g.gain end
	expect("a busy fight fades the other layers in", last.mus_room_rhythm > 0.3 and last.mus_room_lead > 0.3, true)
	music.set_state("BOSS")
	expect("the boss swaps the layers for its own loop", played(m, "mus_boss") == 1 and sfx.is_playing("mus_boss") and not sfx.is_playing("mus_room_pad"), true)
	music.set_state("DEAD")
	expect("death plays a sting once", played(m, "mus_dead") == 1 and not sfx.is_playing("mus_boss"), true)
	music.set_state("DEAD")
	expect("and not again", played(m, "mus_dead"), 1)
	music.reset()
	sfx.reset()
	sfx.backend, sfx.stop_backend, sfx.gain_backend, sfx.random = nil, nil, nil, math.random
end

local function check_particles()
	local p = particles.new({ x = 10, y = 20, vx = 100, vy = -50, life = 0.5, color = { r = 1, g = 1, b = 1 }, alpha = 0.8, scale = 1, end_scale = 3, art = "glow" })
	expect("a new particle is at full size and strength", particles.scale_now(p) == 1 and near(particles.alpha_now(p), 0.8), true)
	expect("it lives while it has time", particles.step(p, 0.25), true)
	expect("it moves with its speed", near(p.x, 35) and near(p.y, 7.5), true)
	expect("halfway it is bigger and fainter", near(particles.scale_now(p), 2) and near(particles.alpha_now(p), 0.4), true)
	expect("and dies when the time is up", particles.step(p, 0.25), false)
	expect("a particle without an end size keeps its size", particles.scale_now(particles.new({ x = 0, y = 0, life = 1, scale = 2 })), 2)

	local seed = 0
	local function random()
		seed = (seed * 7 + 3) % 10
		return seed / 10
	end
	local fan = particles.fan(0, 0, { r = 1, g = 1, b = 1 }, 5, 100, 200, 0.3, "glow", 0.3, random)
	local fast = true
	for _, q in ipairs(fan) do
		local speed = math.sqrt(q.vx * q.vx + q.vy * q.vy)
		if speed < 99.9 or speed > 200.1 then fast = false end
	end
	expect("a fan makes the number of sparks asked for, within the speed range", #fan == 5 and fast, true)
	local pulse = particles.pulse(5, 6, { r = 1, g = 1, b = 1 }, 0.4, "particle_circle", 0.3, 2)
	expect("a pulse grows in place", pulse.vx == 0 and pulse.scale == 0.3 and pulse.end_scale == 2, true)
end

local function check_statuses()
	local e = enemy_at(100, 100)
	status.apply(e, { "burn" })
	expect("burn is applied", status.has(e, "burn"), true)
	status.update(e, 2.0)
	status.apply(e, { "burn" })
	expect("a repeat refreshes the timer", e.statuses.burn, 3.0)

	local stunned = enemy_at(100, 100)
	status.apply(stunned, { "stun" })
	status.update(stunned, 1.0)
	expect("stun lasts past 1.0 s", status.has(stunned, "stun"), true)
	status.update(stunned, 0.25)
	expect("stun is over after 1.25 s", status.has(stunned, "stun"), false)
	status.apply(stunned, { "stun" })
	expect("it cannot be stunned again right away", status.has(stunned, "stun"), false)
	status.update(stunned, T.STUN_REST)
	status.apply(stunned, { "stun" })
	expect("but it can after a rest", status.has(stunned, "stun"), true)
	status.update(stunned, 1.0)
	status.apply(stunned, { "stun" })
	expect("a second stun does not renew the first", near(stunned.statuses.stun, 0.2), true)

	local burning = enemy_at(100, 100)
	status.apply(burning, { "burn" })
	expect("burn waits for the first full second", status.burn_damage(burning, 0.5), 0)
	expect("burn deals 3 on the second", status.burn_damage(burning, 0.5), 3)

	local pushed = enemy_at(100, 100)
	status.knockback(pushed, 50, 100, 260, false)
	expect("push goes away from the source", pushed.vx, 260)
	status.knockback(pushed, 50, 100, 260, true)
	expect("pull goes toward the source", pushed.vx, -260)

	local struck = enemy_at(100, 100)
	combat.hit(struck, 5, { "burn", "slow" }, 0, 0)
	expect("a hit lowers hp", struck.hp, 15)
	expect("a hit applies its statuses", status.has(struck, "burn") and status.has(struck, "slow"), true)
	combat.hit(struck, 1, { "push" }, 0, 100)
	expect("a push hit sets the knockback", struck.vx, 260)
	local weak = enemy_at(100, 100)
	weak.hp = 3
	expect("a killing hit returns true", combat.hit(weak, 5, { "burn" }, 0, 0), true)
	expect("a killing hit adds no statuses", status.has(weak, "burn"), false)

	local mist = skillgen.make("water", "wind", "burst", "")
	expect("hide_self goes on the caster", spells.player_statuses(mist)[1], "hide_self")
	local mist_fx = build(mist, 0, 0, 0, 0)
	expect("hide_self is not sent to enemies", #mist_fx.statuses == 1 and mist_fx.statuses[1] == "blind", true)

	local function walked(unit, blinded)
		local x0, y0 = unit.x, unit.y
		enemies.update(unit, { player = { x = 900, y = unit.y }, level = HALL, hidden = blinded or false }, 1)
		return dist(x0, y0, unit.x, unit.y)
	end
	expect("a wisp walks at its speed", near(walked(enemy_at(100, 128)), 90), true)
	local slowed = enemy_at(100, 128)
	status.apply(slowed, { "slow" })
	expect("slow halves the speed", near(walked(slowed), 45), true)
	local frozen = enemy_at(100, 128)
	status.apply(frozen, { "stun" })
	expect("stun stops it", walked(frozen), 0)
	local rooted = enemy_at(100, 128)
	status.apply(rooted, { "root" })
	expect("root stops it", walked(rooted), 0)
	expect("a blind wisp still moves", near(walked(enemy_at(480, 320), true), 90), true)

	local knocked = enemy_at(100, 128)
	knocked.vx = 260
	status.apply(knocked, { "stun" })
	enemies.update(knocked, { player = { x = 900, y = 128 }, level = HALL, hidden = false }, 0.1)
	expect("knockback moves a stunned wisp", near(knocked.x, 126), true)
	expect("knockback fades", near(knocked.vx, 156), true)

	local source = enemy_at(0, 0)
	status.apply(source, { "burn", "spread" })
	local close, far = enemy_at(50, 0), enemy_at(100, 0)
	status_sys.update({ enemies = { source, close, far } }, 0.01)
	expect("burn spreads to a close enemy", status.has(close, "burn"), true)
	expect("burn does not reach a far one", status.has(far, "burn"), false)
end

local function check_view()
	expect("every compound has art for each shape", #spell_art.missing(data.COMPOUNDS), 0)
	local same = true
	for n = 1, 13 do
		for m = 0, n - 1 do
			if room_view.palette(n) == room_view.palette(m) then same = false end
		end
	end
	expect("every room has its own palette", same, true)
	local a, b = room_view.stone_tint(room_view.palette(1), "floor", 3, 3), room_view.stone_tint(room_view.palette(1), "floor", 4, 3)
	expect("neighbouring floor tiles differ in brightness", near(a.r, b.r), false)
	expect("worn tiles are scattered", room_view.floor_art(7, 7) == "tile_floor_b" and room_view.floor_art(8, 7) == "tile_floor_a", true)

	local sane = true
	for etype in pairs(enemies.ENEMY_TYPES) do
		for _, s in ipairs({ {}, { moving = true }, { charging = true }, { windup = true, stunned = true }, { fire = true, retreat = true } }) do
			local p = anim.enemy(etype, s, 1.3)
			if p.sx <= 0 or p.sy <= 0 or math.abs(p.rot) > 0.35 or math.abs(p.oy) > 4 then sane = false end
		end
	end
	expect("enemy poses stay close to the real body", sane, true)
	local shown = {}
	for i, page in ipairs(story.intro("Ada")) do shown[i] = (page.title == "Valerie" and "valerie" or "wizard") == page.portrait end
	local matched = #shown == 6
	for _, ok in ipairs(shown) do matched = matched and ok end
	expect("every line of the opening shows its speaker's portrait", matched, true)
	local last = story.finale("Ada")
	expect("the guardian has the last word", last[#last].portrait == "guardian" and last[#last].body:find("journey has only just begun") ~= nil, true)

	-- from anywhere in the room, side doors stay whole and the others at least three quarters in the picture
	local hidden = 0
	for n = 0, 13 do
		local lv = level.parse(rooms.get(n).rows)
		local entry, exit = rooms.doors(lv, n, rooms.get(n))
		local doors = {}
		if entry then doors[1] = entry end
		if exit then doors[#doors + 1] = exit end
		for _, cell in ipairs(lv.free_cells) do
			camera.snap(cell.x, cell.y, doors)
			for _, door in ipairs(doors) do
				local x, y = camera.to_screen(door.x, door.y)
				if x < 23.9 or x > 936.1 or y < 12 or y > 628 then hidden = hidden + 1 end
			end
			local left, bottom = camera.to_world(0, 0)
			local right, top = camera.to_world(960, 640)
			if left < -38 or right > 998 or bottom < -30 or top > 670 then hidden = hidden + 1 end
		end
	end
	expect("the camera never loses a door or the stone around the room", hidden, 0)
	local sx, sy = camera.to_screen(camera.to_world(200, 500))
	expect("the pointer and the room agree", near(sx, 200) and near(sy, 500), true)
	expect("a dashing wizard stretches", anim.player({ dash = true, dy = 0 }, 0).sx, 1.3)
end

function M.check_skill_data()
	local problems = skills.validate()
	if #problems == 0 then
		print("Skill data OK: " .. skills.skill_count() .. " skills")
	else
		for _, p in ipairs(problems) do print("SKILL DATA PROBLEM: " .. p) end
	end
	check_skillgen()
	check_spells()
	check_quirks()
	check_dash()
	check_level()
	check_rooms()
	check_enemies()
	check_statuses()
	check_progression()
	check_infusion()
	check_combos()
	check_audio()
	check_particles()
	check_view()
end

return M
