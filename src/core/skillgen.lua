-- src/core/skillgen.lua
-- Deterministic skill generator. Pure logic: no go.*, factory.*, msg.* in here, and
-- NEVER math.random, os.time or Defold's hash(): they would break "same recipe, same skill".
--
-- FROZEN (changing any of these changes every skill that already exists):
--   1. the seed key format:  player_name .. "a+b" .. "|" .. shape_id
--   2. the order of the draws: r1 = power jitter, r2 = quirk pick. New draws go LAST.
--   3. data.QUIRK_ROLL_IDS: its order and its length
local hash = require "src.core.hash"
local rng = require "src.core.rng"
local data = require "src.core.data"
local skills = require "src.core.skills"

local M = {}

-- player_name and quirk_id are optional.
-- quirk_id overrides ONLY the quirk pick: the seed and both draws stay the same,
-- so every other field of the skill is unchanged.
function M.make(a, b, shape_id, player_name, quirk_id)
	local skill = skills.describe(a, b, shape_id)   -- base values from the data tables

	local seed = hash.hash((player_name or "") .. skill.key)
	local r = rng.new(seed)								-- a fresh generator per call
	local r1 = r()										-- draw 1: power jitter
	local r2 = r()										-- draw 2: quirk pick

	skill.power = math.floor(skill.power * (0.9 + r1 * 0.2) + 0.5)

	local roll_ids = data.QUIRK_ROLL_IDS
	local id = quirk_id
	if not (id and data.QUIRKS[id]) then			-- an unknown override falls back to the roll
		id = roll_ids[math.floor(r2 * #roll_ids) + 1]
	end
	skill.quirk_id = id
	skill.quirk = data.QUIRKS[id].label
	return skill
end

return M