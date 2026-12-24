local data = require "src.core.data"
local fx_sys = require "src.systems.fx_sys"
local level = require "src.game.level"
local rooms = require "src.game.rooms"
local sfx = require "src.core.sfx"
local spawn = require "src.systems.spawn"
local camera = require "src.view.camera"
local room_view = require "src.view.room_view"
local visuals = require "src.view.visuals"
local T = data.TUNING

local M = {}

local OUTWARD = { bottom = { x = 0, y = -1 }, left = { x = -1, y = 0 }, right = { x = 1, y = 0 } }

-- takes away the room that slid out of sight
local function end_slide(self)
	if not self.slide then return end
	visuals.remove_all(self.slide.ids)
	visuals.seal_door(self.room.entry_id)
	self.slide = nil
	self.cast_request, self.dash_request = nil, nil
end

-- everything in the room but its walls, floor and doors
local function clear_contents(self)
	local room = self.room
	if room.fallen then visuals.remove(room.fallen.id) end
	for _, q in ipairs(room.queue) do visuals.remove(q.ring) end
	for _, e in ipairs(self.enemies) do visuals.remove(e.id) end
	for _, b in ipairs(self.bolts) do visuals.remove(b.id) end
	for _, b in ipairs(self.enemy_bolts) do visuals.remove_bolt(b) end
	for _, fx in ipairs(self.effects) do visuals.remove_effect(fx) end
	self.enemies, self.bolts, self.enemy_bolts, self.effects, self.pending = {}, {}, {}, {}, {}
	fx_sys.clear(self)
end

-- the picture of the room with both its doors
local function picture(room)
	local ids = room.view.ids
	if room.entry_id then ids[#ids + 1] = room.entry_id end
	if room.exit then ids[#ids + 1] = room.exit.id end
	return ids
end

function M.clear(self)
	end_slide(self)
	clear_contents(self)
	visuals.remove_all(picture(self.room))
end

local function queue_spawn(self, spec, delay)
	local big = spec.type == "boss"
	local ring = visuals.make_ring(spec.x, spec.y, big)
	table.insert(self.room.queue, { time = delay, total = delay, spec = spec, ring = ring, big = big })
end

local function queue_wave(self, specs, first_delay)
	for i, spec in ipairs(specs) do
		local delay = spec.type == "boss" and T.BOSS_TELEGRAPH or first_delay + (i - 1) * T.TELEGRAPH_STEP
		queue_spawn(self, spec, delay)
	end
end

local function add_prop(room, art, x, y)
	local ids = room.view.ids
	ids[#ids + 1] = visuals.make(art, x, y, data.LAYERS.DOOR, 1)
end

-- the doors the camera has to keep in view
function M.doors(room)
	local doors = {}
	if room.entry then doors[1] = room.entry end
	if room.exit then doors[#doors + 1] = room.exit end
	return doors
end

-- Puts the old room next to the new one, door against door, and starts the camera where it
-- was. The new room is already in its place, so nothing in it has to move.
local function begin_slide(self, old, ids)
	local room, pl = self.room, self.player
	local out = OUTWARD[rooms.entry_side(room.number)]
	local dx = room.entry.x + out.x * level.TS - old.exit.x
	local dy = room.entry.y + out.y * level.TS - old.exit.y
	for _, id in ipairs(ids) do visuals.shift(id, dx, dy) end
	visuals.open_door(room.entry_id)
	self.slide = {
		ids = ids, time = 0,
		px = old.px + dx, py = old.py + dy,
		cx = old.cx + dx, cy = old.cy + dy,
	}
	pl.x, pl.y = self.slide.px, self.slide.py
	camera.look_at(self.slide.cx, self.slide.cy)
end

-- the wizard walks through the doors while the camera follows into the new room
function M.update_slide(self, dt)
	local s, room, pl = self.slide, self.room, self.player
	s.time = s.time + dt
	local t = math.min(1, s.time / T.SLIDE_TIME)
	local k = t * t * (3 - 2 * t)
	local start = room.level.start
	local tx, ty = camera.target(start.x, start.y, M.doors(room))
	pl.x, pl.y = s.px + (start.x - s.px) * k, s.py + (start.y - s.py) * k
	camera.look_at(s.cx + (tx - s.cx) * k, s.cy + (ty - s.cy) * k)
	if t == 1 then end_slide(self) end
end

-- walk through the open exit into the next room
function M.next_room(self)
	M.enter(self, self.room.number + 1, true)
end

-- through: the player walked here, so the room before slides away instead of vanishing
function M.enter(self, number, through)
	local old, old_ids
	if self.room and through then
		end_slide(self)
		clear_contents(self)
		old = { exit = self.room.exit, px = self.player.x, py = self.player.y, cx = camera.x, cy = camera.y }
		room_view.drop_vignette(self.room.view)
		old_ids = picture(self.room)
	elseif self.room then
		M.clear(self)
	end

	local def = rooms.get(number)
	local rows = def.rows
	if def.alternate_rows and math.random(2) == 2 then rows = def.alternate_rows end
	local lv = level.parse(rows)
	local entry, exit = rooms.doors(lv, number, def, old and old.exit)
	local wave1, wave2 = rooms.split_waves(lv, number > 1 and number <= T.ROOM_COUNT)

	local room = {
		number = number, def = def, level = lv,
		view = room_view.build(lv, number),
		queue = {}, wave2 = wave2,
		total = #wave1 + #wave2,
		cleared = false, clear_timer = nil, exit_open = false,
	}
	room.entry = entry
	if entry then room.entry_id = visuals.make_door(entry.x, entry.y, "sealed") end
	if exit then room.exit = { x = exit.x, y = exit.y, id = visuals.make_door(exit.x, exit.y, "closed") } end
	if def.altar then
		local x, y = level.cell_center(def.altar.c, def.altar.r)
		room.altar = { x = x, y = y }
		add_prop(room, "altar", x, y)
		room_view.beacon(room.view, x, y)
	end
	if number == 0 then
		local x, y = level.cell_center(17, 3)
		add_prop(room, "bed", x, y)
	end
	if def.door then
		local x, y = level.cell_center(def.door.c, def.door.r)
		room.exit = { x = x, y = y, id = visuals.make_door(x, y, "closed") }
		room_view.beacon(room.view, x, y, data.LAYERS.EXIT)
	end
	self.room = room

	local pl = self.player
	pl.x, pl.y = lv.start.x, lv.start.y
	pl.dash.time = 0
	if old then begin_slide(self, old, old_ids) else camera.snap(pl.x, pl.y, M.doors(room)) end

	queue_wave(self, wave1, T.TELEGRAPH)
	print(string.format("Room %d: %s (%d enemies)", number, def.name, room.total))
end

local function spawn_ready(self, dt)
	local queue = self.room.queue
	for i = #queue, 1, -1 do
		local q = queue[i]
		q.time = q.time - dt
		if q.time <= 0 then
			visuals.remove(q.ring)
			table.remove(queue, i)
			spawn.enemy(self, q.spec.type, q.spec.x, q.spec.y)
		else
			visuals.sync_ring(q.ring, 1 - q.time / q.total, q.big)
		end
	end
end

local function anything_left(self)
	if #self.room.queue > 0 then return true end
	for _, e in ipairs(self.enemies) do
		if e.alive and not e.immortal then return true end
	end
	return false
end

-- once the guardian has had its say it is gone, and what it guarded is there to take
function M.end_finale(self)
	local room = self.room
	fx_sys.kill(self, room.fallen.x, room.fallen.y)
	visuals.remove(room.fallen.id)
	room.fallen = nil
	local x, y = level.free_point_near(room.level, 480, 320, 18)
	room.chest = { x=x, y=y }
	add_prop(room, "chest", x, y)
	room_view.beacon(room.view, x, y)
	local dx, dy = level.cell_center(10, 1)
	room.exit = { x=dx, y=dy, id=visuals.make_door(dx, dy, "closed") }
end

function M.open_exit(self)
	local room = self.room
	room.exit_open = true
	if room.exit then
		visuals.open_door(room.exit.id)
		room_view.beacon(room.view, room.exit.x, room.exit.y, data.LAYERS.EXIT)
		fx_sys.announce(self, "EXIT OPEN", { r = 1.0, g = 0.78, b = 0.25 })
	end
	print("The exit is open")
end

function M.update(self, dt)
	local room = self.room
	spawn_ready(self, dt)

	if not anything_left(self) then
		if #room.wave2 > 0 then
			queue_wave(self, room.wave2, T.WAVE2_TELEGRAPH)
			room.wave2 = {}
			print("Wave 2")
		elseif room.total > 0 and not room.cleared and not room.def.altar then
			room.cleared = true
			local pl = self.player
			local boss = rooms.is_boss(room.number)
			if not boss then
				pl.hp = math.min(pl.max_hp, pl.hp + T.HEAL_ON_CLEAR)
				print("Room cleared (+" .. T.HEAL_ON_CLEAR .. " HP)")
				sfx.play("room_clear")
				sfx.play("pl_heal", { delay = 0.3 })
			end
			room.clear_timer = boss and 1.0 or T.CLEAR_DELAY
		end
	end

	if room.clear_timer then
		room.clear_timer = room.clear_timer - dt
		if room.clear_timer <= 0 then
			room.clear_timer = nil
			if rooms.is_boss(room.number) then
				room.finale_due = true
			else
				room.reward_due = true
			end
		end
	end

	if room.exit_open and room.exit and not room.chest then
		local pl = self.player
		local dx, dy = pl.x - room.exit.x, pl.y - room.exit.y
		if dx * dx + dy * dy < T.EXIT_RANGE * T.EXIT_RANGE then
			M.next_room(self)
		end
	end
end

return M
