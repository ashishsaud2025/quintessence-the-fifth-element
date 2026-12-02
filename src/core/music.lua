local sfx = require "src.core.sfx"

local M = {}

local FADE = 0.8

-- the room music is three layers; the rhythm and the lead fade in as the fight gets busier
local STEMS = {
	{ id = "mus_room_pad", from = 0 },
	{ id = "mus_room_rhythm", from = 0.25 },
	{ id = "mus_room_lead", from = 0.6 },
}
local LOOPS = { BOSS = "mus_boss" }
local STINGS = { WIN = "mus_win", DEAD = "mus_dead" }
local CALM = { REWARD = true, CAULDRON = true }

local state, loop_id
local level, target = {}, {}

-- 0 to 1: how loud a layer is at this intensity
local function layer(stem, intensity)
	if stem.from == 0 then return 1 end
	return math.max(0, math.min(1, (intensity - stem.from) / (1 - stem.from)))
end

local function stop_all()
	if loop_id then sfx.stop(loop_id) end
	loop_id = nil
	for _, stem in ipairs(STEMS) do
		sfx.stop(stem.id)
		level[stem.id], target[stem.id] = nil, nil
	end
end

local function start_stem(stem, gain)
	level[stem.id], target[stem.id] = gain, gain
	sfx.play(stem.id, { gain = gain })
end

function M.set_intensity(intensity)
	for _, stem in ipairs(STEMS) do
		if level[stem.id] then target[stem.id] = layer(stem, intensity) end
	end
end

-- state is ROOM, BOSS, REWARD, CAULDRON, WIN or DEAD; asking for the same one again does nothing
function M.set_state(new_state, intensity)
	if new_state == state then return end
	stop_all()
	state = new_state

	if LOOPS[new_state] then
		loop_id = LOOPS[new_state]
		sfx.play(loop_id)
	elseif new_state == "ROOM" then
		for i, stem in ipairs(STEMS) do start_stem(stem, i == 1 and 1 or 0) end
		M.set_intensity(intensity or 0)
	elseif CALM[new_state] then
		start_stem(STEMS[1], 1)
	elseif STINGS[new_state] then
		sfx.play(STINGS[new_state])
	end
end

function M.update(dt)
	for _, stem in ipairs(STEMS) do
		local id = stem.id
		if level[id] then
			local now, want = level[id], target[id]
			now = now + (want - now) * math.min(1, dt / FADE)
			if math.abs(now - want) < 0.001 then now = want end
			level[id] = now
			sfx.set_gain(id, now)
		end
	end
end

function M.reset()
	stop_all()
	state = nil
end

return M
