-- src/systems/debug_sys.lua
local data = require "src.core.data"
local hash = require "src.core.hash"
local rng = require "src.core.rng"
local skills = require "src.core.skills"
local skillgen = require "src.core.skillgen"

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

function M.check_skill_data()
	local problems = skills.validate()
	if #problems == 0 then
		print("Skill data OK: " .. skills.skill_count() .. " skills")
	else
		for _, p in ipairs(problems) do print("SKILL DATA PROBLEM: " .. p) end
	end
	check_skillgen()
end

return M