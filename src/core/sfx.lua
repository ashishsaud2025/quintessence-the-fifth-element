local hash = require "src.core.hash"

local M = {}

M.GLOBAL_MAX_VOICES = 16
M.BUS = { master = 1.0, sfx = 1.0, music = 0.7 }
M.SOUNDS = {}

-- set by the view layer: they talk to the engine, so this file never does
M.backend = nil
M.stop_backend = nil
M.gain_backend = nil
M.random = math.random

M.clock = 0
local last_play = {}
local voices = {}
local loops = {}

local function define(ids, spec)
	for _, id in ipairs(ids) do
		local entry = {}
		for k, v in pairs(spec) do entry[k] = v end
		M.SOUNDS[id] = entry
	end
end

local function numbered(prefix, names, suffix)
	local ids = {}
	for i, name in ipairs(names) do ids[i] = prefix .. name .. (suffix or "") end
	return ids
end

local ELEMENTS = { "fire", "water", "wind", "earth" }
local COMPOUNDS = { "inferno", "tide", "gale", "quake", "steam", "ember", "magma", "mist", "mud", "dust" }
local STATUSES = { "burn", "slow", "stun", "root", "blind", "confuse", "push", "pull", "hide" }

-- gain is the clip's own loudness, dur how long a voice counts as busy
define({ "cast_projectile", "cast_puddle", "cast_orbit", "cast_cone", "cast_burst" },
	{ gain = 0.78, min_gap = 0.04, max_voices = 2, bus = "sfx", dur = 0.55 })
define(numbered("el_", ELEMENTS, "_cast"), { gain = 0.55, min_gap = 0.03, max_voices = 2, bus = "sfx", dur = 0.5 })
define(numbered("el_", ELEMENTS, "_hit"), { gain = 0.60, min_gap = 0.03, max_voices = 3, pitch_var = 0.03, bus = "sfx", dur = 0.2 })
define(numbered("sig_", COMPOUNDS), { gain = 0.58, min_gap = 0.02, max_voices = 2, bus = "sfx", dur = 0.65 })
define(numbered("st_", STATUSES), { gain = 0.68, min_gap = 0.15, max_voices = 2, pitch_var = 0.02, bus = "sfx", dur = 0.45 })
define({ "qk_split", "qk_repeat", "qk_trail", "qk_big", "qk_cost" },
	{ gain = 0.62, min_gap = 0.05, max_voices = 1, bus = "sfx", dur = 0.35 })
define({ "loop_pool", "loop_orbit" }, { gain = 1.0, max_voices = 1, bus = "sfx", loop = true })
define({ "pl_hurt", "pl_dash", "pl_die", "pl_heal" }, { gain = 0.78, min_gap = 0.05, max_voices = 2, bus = "sfx", dur = 0.5 })
define({ "en_spawn", "en_hit", "en_die", "en_slinger_shot", "en_splitter_pop",
	"en_brute_stomp", "en_charge_windup", "en_charge", "en_wall_stun" },
	{ gain = 0.65, min_gap = 0.05, max_voices = 3, pitch_var = 0.02, bus = "sfx", dur = 0.45 })
define({ "boss_roar", "boss_ring", "boss_charge", "boss_summon", "boss_die" }, { gain = 0.88, min_gap = 0.12, max_voices = 1, bus = "sfx", dur = 1.2 })
define({ "ui_hover", "ui_card", "ui_pick", "ui_craft", "ui_craft_bad", "ui_click" },
	{ gain = 0.52, min_gap = 0.06, max_voices = 2, bus = "sfx", dur = 0.3 })
define({ "pl_lowhp" }, { gain = 0.55, max_voices = 1, bus = "sfx", loop = true })
define({ "ui_cauldron_loop" }, { gain = 0.45, max_voices = 1, bus = "sfx", loop = true })
define({ "room_clear", "state_title", "state_win", "state_dead" }, { gain = 0.75, min_gap = 0.2, max_voices = 1, bus = "sfx", dur = 1.6 })
define({ "rx_steam", "rx_flare", "rx_whirl", "rx_bog", "fusion", "relic_get" },
	{ gain = 0.72, min_gap = 0.08, max_voices = 2, pitch_var = 0.01, bus = "sfx", dur = 0.6 })
define({ "mus_room_pad", "mus_room_rhythm", "mus_room_lead", "mus_boss" },
	{ gain = 0.70, max_voices = 1, bus = "music", loop = true })
define({ "mus_win", "mus_dead" }, { gain = 0.80, max_voices = 1, bus = "music", dur = 5.0 })

M.QUIRK_IDS = {
	split_in_two = "qk_split", leaves_trail = "qk_trail", repeat_once = "qk_repeat",
	bigger_slower = "qk_big", health_cost = "qk_cost",
}

local function clamp(v, lo, hi)
	return math.max(lo, math.min(hi, v))
end

local function bus_gain(name)
	return M.BUS.master * M.BUS[name]
end

local function prune()
	for i = #voices, 1, -1 do
		if voices[i].until_t <= M.clock then table.remove(voices, i) end
	end
end

local function count_voices(id)
	prune()
	local n = 0
	for _, v in ipairs(voices) do
		if id == nil or v.id == id then n = n + 1 end
	end
	if id and loops[id] then n = n + 1 end
	if id == nil then
		for _ in pairs(loops) do n = n + 1 end
	end
	return n
end

-- the sound is panned by where it happens on screen (x in pixels)
function M.pan_for_x(x)
	if not x then return 0 end
	return clamp((x - 480) / 480 * 0.6, -0.6, 0.6)
end

-- opts: x (pan), gain (multiplier), speed (pitch), delay. Returns whether it started
function M.play(id, opts)
	local s = M.SOUNDS[id]
	if not s or not M.backend then return false end
	opts = opts or {}

	if s.loop then
		if loops[id] then
			M.set_gain(id, opts.gain or 1)
			return true
		end
	elseif last_play[id] and M.clock - last_play[id] < (s.min_gap or 0) then
		return false
	end
	if count_voices(id) >= s.max_voices or count_voices() >= M.GLOBAL_MAX_VOICES then return false end

	local gain = clamp(s.gain * (opts.gain or 1) * bus_gain(s.bus), 0, 1.5)
	local speed = opts.speed or 1
	if s.pitch_var then speed = speed * (1 + (M.random() * 2 - 1) * s.pitch_var) end
	local props = { gain = gain, pan = M.pan_for_x(opts.x), speed = speed }
	if opts.delay then props.delay = opts.delay end
	M.backend(id, props)

	last_play[id] = M.clock
	if s.loop then
		loops[id] = gain
	else
		voices[#voices + 1] = { id = id, until_t = M.clock + s.dur }
	end
	return true
end

function M.set_bus(name, gain)
	M.BUS[name] = clamp(gain, 0, 2)
end

function M.stop(id)
	local was = loops[id] ~= nil
	loops[id] = nil
	for i = #voices, 1, -1 do
		if voices[i].id == id then table.remove(voices, i) end
	end
	if was and M.stop_backend then M.stop_backend(id) end
	return was
end

function M.set_gain(id, gain)
	if not loops[id] then return false end
	local s = M.SOUNDS[id]
	loops[id] = clamp(gain * s.gain * bus_gain(s.bus), 0, 1.5)
	if M.gain_backend then M.gain_backend(id, loops[id]) end
	return true
end

function M.is_playing(id)
	return loops[id] ~= nil
end

function M.update(dt)
	M.clock = M.clock + dt
	prune()
end

function M.reset()
	for id in pairs(loops) do
		if M.stop_backend then M.stop_backend(id) end
	end
	loops, voices, last_play = {}, {}, {}
	M.clock = 0
end

-- a recipe always sounds the same, and a different recipe a little different
local function skill_speed(skill)
	return 2 ^ ((hash.hash(skill.key) % 5 - 2) / 12)
end

function M.cast(skill, x)
	local speed = skill_speed(skill)
	M.play("cast_" .. skill.shape_id, { x = x, speed = speed })
	M.play("el_" .. skill.elements[1] .. "_cast", { x = x, gain = 0.6, speed = speed })
	M.play("sig_" .. skill.compound:lower(), { x = x, speed = speed, delay = 0.02 })
	local quirk = M.QUIRK_IDS[skill.quirk_id]
	if quirk then M.play(quirk, { x = x }) end
end

-- the hit sound is the spell's second element
function M.hit(elements, x)
	return M.play("el_" .. elements[2] .. "_hit", { x = x })
end

function M.status(name, x)
	return M.play("st_" .. name, { x = x })
end

-- kind is "pool" or "orbit"; more of them make the loop louder
function M.loop_set(kind, count)
	local id = "loop_" .. kind
	if count <= 0 then
		M.stop(id)
		return
	end
	local gain = math.min(1, 0.4 + 0.2 * count)
	if loops[id] then M.set_gain(id, gain) else M.play(id, { gain = gain }) end
end

return M
