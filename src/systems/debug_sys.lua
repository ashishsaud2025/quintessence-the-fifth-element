-- src/systems/debug_sys.lua
local data = require "src.core.data"
local hash = require "src.core.hash"
local rng = require "src.core.rng"
local skills = require "src.core.skills"
local skillgen = require "src.core.skillgen"
local spells = require "src.game.spells"

local M = {}

local function expect(label, got, want)
	if got == want then
		print("OK    " .. label)
	else
		print("FAIL  " .. label .. ": got " .. tostring(got) .. ", want " .. tostring(want))
	end
end

local function check_skillgen()
	-- 1. known answers: each building block on its own
	expect('hash("")', hash.hash(""), 2166136261)
	expect('hash("a")', hash.hash("a"), 3826002220)
	expect('hash("foobar")', hash.hash("foobar"), 3214735720)
	local r = rng.new(1)
	expect("rng(1) #1", math.floor(r() * 4294967296 + 0.5), 270369)
	expect("rng(1) #2", math.floor(r() * 4294967296 + 0.5), 67634689)
	expect("rng(1) #3", math.floor(r() * 4294967296 + 0.5), 2647435461)

	-- 2. tripwires on the frozen contracts
	expect("quirk roll list length", #data.QUIRK_ROLL_IDS, 5)
	for _, id in ipairs(data.QUIRK_ROLL_IDS) do
		expect("quirk defined: " .. id, data.QUIRKS[id] ~= nil, true)
	end

	-- 3. behaviour
	local s1 = skillgen.make("water", "fire", "projectile", "")
	local s2 = skillgen.make("fire", "water", "projectile", "")
	expect("same skill whichever element order", s1.power == s2.power and s1.quirk_id == s2.quirk_id, true)
	local again = skillgen.make("water", "fire", "projectile", "")
	expect("same skill on a second call", again.power == s1.power and again.quirk_id == s1.quirk_id, true)
	local forced = skillgen.make("fire", "water", "projectile", "", "health_cost")
	expect("quirk override changes only the quirk", forced.power == s1.power and forced.quirk_id == "health_cost", true)

	-- 4. golden skills: the WHOLE pipeline (draw order, key format, formula, quirk list)
	local g1 = skillgen.make("fire", "water", "projectile", "")
	expect("golden fire+water bolt power", g1.power, 7)
	expect("golden fire+water bolt quirk", g1.quirk_id, "repeat_once")
	local g2 = skillgen.make("fire", "fire", "projectile", "")
	expect("golden fire+fire bolt power", g2.power, 14)
	expect("golden fire+fire bolt quirk", g2.quirk_id, "leaves_trail")
	local g3 = skillgen.make("fire", "water", "projectile", "Ash")
	expect("golden named fire+water bolt power", g3.power, 8)
	expect("golden named fire+water bolt quirk", g3.quirk_id, "bigger_slower")

	-- 5. survey of every skill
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
	local function enemy(x, y) return { x = x, y = y, radius = 12, alive = true, hp = 20 } end

	-- slots
	local nova_skill = skillgen.make("fire", "fire", "burst", "")
	local slot = spells.new_slot(nova_skill)
	expect("slot starts ready", spells.slot_ready(slot), true)
	spells.start_cooldown(slot)
	spells.tick_slot(slot, 2.0)
	expect("slot not ready after 2.0 s", spells.slot_ready(slot), false)
	spells.tick_slot(slot, 0.5)
	expect("slot ready after 2.5 s", spells.slot_ready(slot), true)

	-- range clamp and unsupported shape
	local cx, cy = spells.clamp_to_range(100, 100, 900, 100, 300)
	expect("range clamp", cx == 400 and cy == 100, true)
	local bolt_skill = skillgen.make("fire", "fire", "projectile", "")
	expect("unsupported shape gives nil", spells.build_effect(bolt_skill, 0, 0, 0, 0), nil)

	-- nova: near enemy hit once, far enemy not, late arrival hit once
	local fx = spells.build_effect(nova_skill, 480, 320, 0, 0)
	local a, b = enemy(530, 320), enemy(580, 320)          -- 50 px and 100 px away
	expect("nova hits only the near enemy", #spells.update_effect(fx, 1 / 60, { a, b }), 1)
	expect("nova never hits twice", #spells.update_effect(fx, 1 / 60, { a, b }), 0)
	local c = enemy(540, 320)
	expect("enemy walking in is hit once", #spells.update_effect(fx, 1 / 60, { a, b, c }), 1)

	-- spray: the cone test (aiming right from (480, 320); enemy positions are relative to the caster)
	local spray = skillgen.make("fire", "wind", "cone", "")
	local function sprayed(fx, ex, ey)
		return #spells.update_effect(fx, 0.01, { { x = fx.x + ex, y = fx.y + ey, radius = 12, alive = true } })
	end
	expect("spray hits (60, 30)", sprayed(spells.build_effect(spray, 480, 320, 580, 320), 60, 30), 1)
	expect("spray misses (60, 50): angle 39.8 > 35", sprayed(spells.build_effect(spray, 480, 320, 580, 320), 60, 50), 0)
	expect("spray misses (-60, 0): behind", sprayed(spells.build_effect(spray, 480, 320, 580, 320), -60, 0), 0)
	expect("spray misses (100, 0): out of range", sprayed(spells.build_effect(spray, 480, 320, 580, 320), 100, 0), 0)
	expect("spray aimed LEFT hits (-60, -3): the angle wraps", sprayed(spells.build_effect(spray, 480, 320, 380, 320), -60, -3), 1)
	expect("spray hits an enemy on top of the caster", sprayed(spells.build_effect(spray, 480, 320, 580, 320), 0, 0), 1)
	local cone = spells.build_effect(spray, 480, 320, 580, 320)
	local victim = { x = 540, y = 330, radius = 12, alive = true }
	expect("spray hits an enemy once",
		#spells.update_effect(cone, 0.125, { victim }) + #spells.update_effect(cone, 0.125, { victim }), 1)
	expect("spray still alive after 0.25 s", cone.alive, true)
	spells.update_effect(cone, 0.125, {})
	expect("spray over after 0.375 s", cone.alive, false)

	-- pool: exact ticks with a dt that is exact in binary
	local pool_skill = skillgen.make("earth", "fire", "puddle", "")
	local pool = spells.build_effect(pool_skill, 100, 100, 900, 100)
	expect("pool placed at the range limit", pool.x, 400)
	local inside = enemy(400, 160)
	local ticks, dmg = 0, 0
	while pool.alive do
		for _, h in ipairs(spells.update_effect(pool, 0.25, { inside })) do
			ticks = ticks + 1
			dmg = dmg + h.damage
		end
	end
	expect("pool ticks 10 times in 5 s", ticks, 10)
	expect("pool total damage = 5 x power", dmg, 5 * pool_skill.power)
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
end

return M