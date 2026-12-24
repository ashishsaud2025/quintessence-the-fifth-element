local M = {}
M.order = { "up", "left", "down", "right", "skill_1", "skill_2", "interact", "dash", "basic" }
M.labels = { up="Up", left="Left", down="Down", right="Right", skill_1="Spell 1", skill_2="Spell 2", interact="Interact", dash="Dash", basic="Basic" }
M.keys = { up="W", left="A", down="S", right="D", skill_1="Q", skill_2="R", interact="E", dash="SPACE", basic="LMB" }
M.volume = { master=10, sfx=10, music=10 }

local physical, actions = {}, {}
local function register(key, action)
	physical[hash(action)] = key
end
for action, key in pairs(M.keys) do register(key, action) end
for code = 65, 90 do
	local key = string.char(code)
	register(key, "key_" .. key)
end
for _, key in ipairs({ "UP", "LEFT", "DOWN", "RIGHT", "TAB" }) do register(key, "key_" .. key) end
register("RMB", "secondary")
local function rebuild()
	actions = {}
	for action, key in pairs(M.keys) do actions[key] = hash(action) end
end
rebuild()

function M.action(id)
	if physical[id] then return actions[physical[id]] end
	return id
end

function M.bind(action, id)
	local key = physical[id]
	if not key or not M.keys[action] then return false end
	local mouse = key == "LMB" or key == "RMB"
	if mouse ~= (action == "basic") then return false end
	for other, value in pairs(M.keys) do
		if value == key then M.keys[other] = M.keys[action]; break end
	end
	M.keys[action] = key
	rebuild()
	return true
end

function M.adjust(bus, step)
	local value = math.min(10, math.max(0, M.volume[bus] + step))
	M.volume[bus] = value
	sound.set_group_gain(hash(bus), value / 10)
end

return M
