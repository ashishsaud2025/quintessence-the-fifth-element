local data = require "src.core.data"
local hash = require "src.core.hash"
local rng = require "src.core.rng"
local skills = require "src.core.skills"
local skillgen = require "src.core.skillgen"
local util = require "src.core.util"
local combat = require "src.game.combat"
local enemies = require "src.game.enemies"
local player = require "src.game.player"
local quirks = require "src.game.quirks"
local spells = require "src.game.spells"
local status = require "src.game.status"
local status_sys = require "src.systems.status_sys"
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

local function enemy_at(x, y)
	local e = enemies.spawn("wisp", T.ARENA_W, T.ARENA_H)
	e.x, e.y = x, y
	return e
end

local function world(list, pl)
	return { enemies = list, player = pl or { x = 0, y = 0 } }
end

-- the first effect a cast builds
local function build(skill, px, py, aim_x, aim_y, opts)
	local list = spells.build_effects(skill, px, py, aim_x or 0, aim_y or 0, opts)
	return list[1]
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

local function check_quirks()
	local plain = quirks.plain()
	local split = plan_opts("split_in_two")
	local bigger = plan_opts("bigger_slower")
	local trail = plan_opts("leaves_trail")

	expect("a skill without a known quirk is unchanged", quirks.plan({ quirk_id = "none" }).opts.size_mul, 1)
	expect("repeat_once schedules a repeat", quirks.plan({ quirk_id = "repeat_once" }).repeat_delay, 0.25)
	expect("health_cost costs 5%", quirks.plan({ quirk_id = "health_cost" }).hp_cost.hp_frac, 0.05)

	local bolt_skill = skillgen.make("fire", "water", "projectile", "")
	local pair = spells.build_effects(bolt_skill, 480, 320, 580, 320, split)
	expect("split makes two bolts", #pair, 2)
	expect("split bolts fly apart", pair[1].vy < 0 and pair[2].vy > 0, true)
	expect("split bolts carry 60% power", near(pair[1].power, bolt_skill.power * 0.6), true)

	local spray = skillgen.make("fire", "wind", "cone", "")
	local cones = spells.build_effects(spray, 480, 320, 580, 320, split)
	expect("split makes two cones", #cones, 2)
	expect("split cones are 40 degrees apart", near(cones[2].angle - cones[1].angle, math.rad(40)), true)

	local pool_skill = skillgen.make("earth", "fire", "puddle", "")
	local pools = spells.build_effects(pool_skill, 480, 320, 580, 320, split)
	expect("split makes two pools", #pools, 2)
	expect("split pools are smaller", near(pools[1].radius, pool_skill.radius * 0.72), true)
	expect("split pools sit either side", near(pools[2].x - pools[1].x, 2 * pool_skill.radius * 0.6), true)

	local tide = skillgen.make("water", "water", "orbit", "")
	local rings = spells.build_effects(tide, 480, 320, 0, 0, split)
	expect("split makes two orbits", #rings, 2)
	expect("split shares the orbs 1 and 2", #rings[1].orbs == 1 and #rings[2].orbs == 2, true)
	expect("split orbits use two ring sizes", near(rings[1].ring, 70 * 0.85) and near(rings[2].ring, 70 * 1.15), true)

	local nova_skill = skillgen.make("fire", "fire", "burst", "")
	local first, later = spells.build_effects(nova_skill, 480, 320, 0, 0, split)
	expect("split nova starts with one nova", #first, 1)
	expect("split nova schedules a second one", later ~= nil and #later == 1 and later[1].delay == 0.3, true)
	local second = build(nova_skill, 480, 320, 0, 0, later[1].opts)
	expect("the second nova is smaller", near(second.radius, nova_skill.radius * 0.72), true)
	expect("the second nova carries 60% power", near(second.power, nova_skill.power * 0.6), true)
	expect("the second nova does not split again", select(2, spells.build_effects(nova_skill, 480, 320, 0, 0, later[1].opts)), nil)

	expect("bigger nova is 30% wider", near(build(nova_skill, 0, 0, 0, 0, bigger).radius, nova_skill.radius * 1.3), true)
	local big_shot = build(bolt_skill, 480, 320, 580, 320, bigger)
	expect("bigger bolt is wider", near(big_shot.radius, bolt_skill.radius * 1.3), true)
	expect("bigger bolt is 20% slower", near(dist(0, 0, big_shot.vx, big_shot.vy), T.BOLT_SPEED * 0.8), true)
	expect("bigger spray lingers longer", near(build(spray, 0, 0, 10, 0, bigger).life, 0.3 / 0.8), true)
	expect("bigger orbit spins slower", near(build(tide, 0, 0, 0, 0, bigger).spin, 1.5 * 0.8), true)
	expect("bigger pool ticks slower", near(build(pool_skill, 0, 0, 0, 0, bigger).tick_interval, 0.5 * 1.25), true)

	local with_patch = spells.build_effects(nova_skill, 480, 320, 0, 0, trail)
	expect("trail adds a patch under a nova", #with_patch, 2)
	local patch = with_patch[2]
	expect("a patch is small and short", patch.patch and patch.radius == 18 and patch.duration == 0.9, true)
	expect("a patch has half the power and no statuses", near(patch.power, nova_skill.power * 0.5) and #patch.statuses == 0, true)
	expect("trail adds three patches around a pool", #spells.build_effects(pool_skill, 480, 320, 480, 320, trail), 4)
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

	player.move(pl, {}, 0.08)
	expect("the dash moves at dash speed", near(dist(480, 320, pl.x, pl.y), T.DASH_SPEED * 0.08), true)
	player.move(pl, {}, 0.08)
	expect("the dash covers its full distance", near(dist(480, 320, pl.x, pl.y), T.DASH_SPEED * T.DASH_TIME), true)
	local x = pl.x
	player.move(pl, { right = true }, 0.1)
	expect("walking resumes after the dash", near(pl.x - x, T.PLAYER_SPEED * 0.1), true)

	expect("the dash waits for its cooldown", player.start_dash(pl, 1, 0), false)
	player.update(pl, 0.5)
	player.update(pl, 0.5)
	expect("the dash is ready after 1 s", player.start_dash(pl, 1, 0), true)

	local edge = player.new(30, 320)
	player.start_dash(edge, -1, 0)
	player.move(edge, {}, 0.1)
	expect("a dash stops at the arena margin", edge.x, T.ARENA_MARGIN)

	local still = player.new(480, 320)
	player.start_dash(still, 0, 0)
	expect("a dash with no direction goes right", still.dash.dx == 1 and still.dash.dy == 0, true)

	local protected = player.new(480, 320)
	player.start_dash(protected, 1, 0)
	expect("a dashing player takes no damage", select(1, player.take_damage(protected, 8)), false)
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
		enemies.update_wisp(unit, 500, 100, 1, blinded)
		return dist(x0, y0, unit.x, unit.y)
	end
	expect("a wisp walks at its speed", near(walked(enemy_at(100, 100)), 90), true)
	local slowed = enemy_at(100, 100)
	status.apply(slowed, { "slow" })
	expect("slow halves the speed", near(walked(slowed), 45), true)
	local frozen = enemy_at(100, 100)
	status.apply(frozen, { "stun" })
	expect("stun stops it", walked(frozen), 0)
	local rooted = enemy_at(100, 100)
	status.apply(rooted, { "root" })
	expect("root stops it", walked(rooted), 0)
	expect("a blind wisp still moves", near(walked(enemy_at(100, 100), true), 90), true)

	local knocked = enemy_at(100, 100)
	knocked.vx = 260
	status.apply(knocked, { "stun" })
	enemies.update_wisp(knocked, 500, 100, 0.1)
	expect("knockback moves a stunned wisp", near(knocked.x, 126), true)
	expect("knockback fades", near(knocked.vx, 156), true)

	local source = enemy_at(0, 0)
	status.apply(source, { "burn", "spread" })
	local close, far = enemy_at(50, 0), enemy_at(100, 0)
	status_sys.update({ enemies = { source, close, far } }, 0.01)
	expect("burn spreads to a close enemy", status.has(close, "burn"), true)
	expect("burn does not reach a far one", status.has(far, "burn"), false)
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
	check_statuses()
end

return M
