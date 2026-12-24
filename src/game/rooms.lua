local data = require "src.core.data"
local level = require "src.game.level"
local defs = require "src.levels.rooms"
local T = data.TUNING

local M = {}

local EXIT_SIDES = { "top", "right", "left", "top", "right", "left", "top", "left",
	"right", "top", "left", "right" }
M.PRACTICE = T.ROOM_COUNT + 2

function M.get(number)
	if number == 0 then return require "src.levels.home" end
	return defs[number]
end

local function near(player, point)
	if not point then return false end
	local dx, dy = player.x - point.x, player.y - point.y
	return dx*dx + dy*dy <= 72*72
end

function M.interaction(room, player)
	if room.chest and not room.chest.opened and near(player, room.chest) then return "chest" end
	if room.chest and room.exit_open and near(player, room.exit) then return "exit" end
	if near(player, room.altar) then return "altar" end
	if room.number == 0 and near(player, room.exit) then return "descent" end
end

function M.is_boss(number)
	return number == T.ROOM_COUNT + 1
end

-- how much more health and damage the enemies of a room have
function M.toughness(number)
	if number > T.ROOM_COUNT then return 1, 1 end
	local steps = math.max(0, number - T.TOUGH_AFTER)
	return 1 + T.TOUGH_HP * steps, 1 + T.TOUGH_DAMAGE * steps
end

-- wave 1 spawns right away, wave 2 when wave 1 is dead
function M.split_waves(lv, shuffle)
	local wave1, wave2 = {}, {}
	for _, spawn in ipairs(lv.spawns) do
		table.insert(spawn.wave == 2 and wave2 or wave1, spawn)
	end
	if shuffle then
		for _, wave in ipairs({ wave1, wave2 }) do
			for i = #wave, 2, -1 do
				local j = math.random(i)
				wave[i].type, wave[j].type = wave[j].type, wave[i].type
			end
		end
	end
	return wave1, wave2
end

-- nearest border wall cell on a side that has a free floor cell right inside it
local function find_exit(lv, side)
	local function ok(c, r, ic, ir)
		return level.char(lv, c, r) == "#" and level.char(lv, ic, ir) == "."
	end
	for d = 0, 10 do
		for _, sign in ipairs({ 1, -1 }) do
			if side == "top" then
				local c = 10 + sign * d
				if c >= 2 and c <= 19 and ok(c, 1, c, 2) then return c, 1 end
			elseif side == "left" then
				local r = 7 + sign * d
				if r >= 2 and r <= 12 and ok(1, r, 2, r) then return 1, r end
			else
				local r = 7 + sign * d
				if r >= 2 and r <= 12 and ok(20, r, 19, r) then return 20, r end
			end
		end
	end
	if side ~= "top" then return find_exit(lv, "top") end
	return nil
end

-- the sealed entry door is in the bottom wall and the player starts just above it;
-- the exit door is on the side chosen for this room number. Returns entry, exit.
function M.doors(lv, number, def)
	if def.altar then return nil, nil end

	local entry, exit
	local ec
	for d = 0, 8 do
		for _, sign in ipairs({ 1, -1 }) do
			local c = 10 + sign * d
			if not ec and level.char(lv, c, 12) == "." and level.char(lv, c, 13) == "#" then ec = c end
		end
	end
	if ec then
		local x, y = level.cell_center(ec, 13)
		entry = { x = x, y = y }
		local sx, sy = level.cell_center(ec, 12)
		lv.start = { x = sx, y = sy }
	end

	if number <= T.ROOM_COUNT then
		local c, r = find_exit(lv, EXIT_SIDES[number] or "top")
		if c then
			local x, y = level.cell_center(c, r)
			exit = { x = x, y = y }
		end
	end
	return entry, exit
end

return M
