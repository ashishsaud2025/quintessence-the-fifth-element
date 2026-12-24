local data = require "src.core.data"
local level = require "src.game.level"
local defs = require "src.levels.rooms"
local T = data.TUNING

local M = {}

-- the wall the exit of each room is in. The next room is entered from the opposite wall, so two
-- side exits never follow each other: a room then never has doors in both of its side walls.
local EXIT_SIDES = { "right", "top", "left", "top", "right", "top", "top", "left", "top", "top", "top", "top" }
local OPPOSITE = { top = "bottom", left = "right", right = "left" }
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

-- how many rooms of the campaign lie behind this one; none for the hall and for practice
local function rooms_behind(number)
	if number < 1 or number > T.ROOM_COUNT + 1 then return 0 end
	return number - 1
end

-- how much more health, damage and walking speed the enemies of a room have
function M.toughness(number)
	local speed = 1 + T.ENEMY_SPEEDUP * rooms_behind(number)
	if number > T.ROOM_COUNT then return 1, 1, speed end
	local steps = math.max(0, number - T.TOUGH_AFTER)
	return 1 + T.TOUGH_HP * steps, 1 + T.TOUGH_DAMAGE * steps, speed
end

-- seconds between two basic attacks in a room
function M.basic_cooldown(number)
	return T.BASIC_COOLDOWN - T.BASIC_SPEEDUP * rooms_behind(number)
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

function M.exit_side(number)
	return EXIT_SIDES[number] or "top"
end

function M.entry_side(number)
	return OPPOSITE[M.exit_side(number - 1)]
end

-- the border wall cell on that side nearest to `near` (a column or a row) with free floor right
-- inside it. Returns the cell and the floor cell.
local function find_door(lv, side, near)
	local upright = side == "left" or side == "right"
	local last = upright and level.ROWS - 1 or level.COLS - 1
	for d = 0, last do
		for _, k in ipairs({ near + d, near - d }) do
			if k >= 2 and k <= last then
				local c, r, ic, ir = k, 1, k, 2
				if side == "bottom" then r, ir = level.ROWS, level.ROWS - 1
				elseif side == "left" then c, r, ic, ir = 1, k, 2, k
				elseif side == "right" then c, r, ic, ir = level.COLS, k, level.COLS - 1, k end
				if level.char(lv, c, r) == "#" and level.char(lv, ic, ir) == "." then return c, r, ic, ir end
			end
		end
	end
end

-- the sealed entry door faces the exit of the room before it, and the player starts just inside.
-- `from` is that exit, if there was one: the entry lines up with it. Returns entry, exit.
function M.doors(lv, number, def, from)
	if def.altar then return nil, nil end

	local side = M.entry_side(number)
	local near_c, near_r = 10, 7
	if from then near_c, near_r = level.cell_at(from.x, from.y) end
	local c, r, ic, ir = find_door(lv, side, side == "bottom" and near_c or near_r)
	local x, y = level.cell_center(c, r)
	local entry = { x = x, y = y }
	local sx, sy = level.cell_center(ic, ir)
	lv.start = { x = sx, y = sy }

	local exit
	if number <= T.ROOM_COUNT then
		side = M.exit_side(number)
		c, r = find_door(lv, side, side == "top" and 10 or 7)
		x, y = level.cell_center(c, r)
		exit = { x = x, y = y }
	end
	return entry, exit
end

return M
