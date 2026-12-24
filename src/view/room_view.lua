-- The picture of a room: tinted stone, torches, the sigil in the floor, drifting motes and dark edges.
local data = require "src.core.data"
local level = require "src.game.level"
local visuals = require "src.view.visuals"
local T, L = data.TUNING, data.LAYERS

local M = {}

local TS = level.TS
local STONE_SCALE = TS / 16
local MOTES = 28

local function rgb(r, g, b) return { r = r, g = g, b = b } end

-- every room has its own stone colour and a brighter accent
M.PALETTES = {
	[0] = { floor = rgb(0.26, 0.28, 0.34), accent = rgb(1.00, 0.78, 0.25) }, -- Lantern Hall
	{ floor = rgb(0.30, 0.26, 0.50), accent = rgb(0.60, 0.45, 1.00) }, -- violet
	{ floor = rgb(0.20, 0.36, 0.42), accent = rgb(0.30, 0.90, 0.95) }, -- teal
	{ floor = rgb(0.44, 0.22, 0.26), accent = rgb(1.00, 0.40, 0.35) }, -- crimson
	{ floor = rgb(0.24, 0.40, 0.26), accent = rgb(0.50, 1.00, 0.50) }, -- forest
	{ floor = rgb(0.24, 0.30, 0.50), accent = rgb(0.45, 0.65, 1.00) }, -- azure
	{ floor = rgb(0.46, 0.34, 0.20), accent = rgb(1.00, 0.75, 0.30) }, -- amber
	{ floor = rgb(0.44, 0.22, 0.44), accent = rgb(1.00, 0.45, 0.95) }, -- magenta
	{ floor = rgb(0.30, 0.34, 0.40), accent = rgb(0.75, 0.90, 1.00) }, -- steel
	{ floor = rgb(0.18, 0.38, 0.34), accent = rgb(0.35, 1.00, 0.75) }, -- jade
	{ floor = rgb(0.42, 0.26, 0.18), accent = rgb(1.00, 0.55, 0.25) }, -- rust
	{ floor = rgb(0.32, 0.20, 0.44), accent = rgb(0.80, 0.40, 1.00) }, -- amethyst
	{ floor = rgb(0.22, 0.22, 0.30), accent = rgb(0.95, 0.90, 0.70) }, -- ash
	{ floor = rgb(0.30, 0.12, 0.16), accent = rgb(1.00, 0.25, 0.30) }, -- the boss
}
local SHADE = { floor = 0.90, wall_face = 0.75, wall_top = 0.50, pillar = 1.00 }
local TORCH = rgb(1.0, 0.65, 0.25)
local LANTERN = rgb(1.0, 0.78, 0.25)

function M.palette(number)
	return M.PALETTES[number] or M.PALETTES[1]
end

function M.floor_art(c, r)
	return (c * 5 + r * 3) % 7 == 0 and "tile_floor_b" or "tile_floor_a"
end

-- neighbouring stones differ a little in brightness
function M.stone_tint(palette, kind, c, r)
	local variation = kind == "pillar" and 1 or 0.88 + ((c * 7 + r * 13) % 5) / 5 * 0.24
	local shade = SHADE[kind] * variation
	return rgb(palette.floor.r * shade, palette.floor.g * shade, palette.floor.b * shade)
end

-- an even-looking spread from 0 to 1 that never uses up the game's random numbers
local function scatter(i, k)
	return math.sin(i * 12.9898 + k * 78.233) * 43758.5453 % 1
end

-- returns the view; view.ids lists every object in it so the room can delete them
function M.build(lv, number)
	local palette = M.palette(number)
	local accent = palette.accent
	local view = { ids = {}, torches = {}, motes = {}, beacons = {}, clock = 0 }
	local ids = view.ids
	local function add(id)
		ids[#ids + 1] = id
		return id
	end
	local function stone(kind, art, c, r, z)
		local x, y = level.cell_center(c, r)
		add(visuals.make(art, x, y, z, STONE_SCALE, M.stone_tint(palette, kind, c, r)))
	end

	for r = 1, level.ROWS do
		for c = 1, level.COLS do
			local x, y = level.cell_center(c, r)
			local ch = level.char(lv, c, r)
			if ch == "#" or ch == "T" then
				if level.is_solid_cell(lv, c, r + 1) then
					stone("wall_top", "td_wall_top", c, r, L.WALL)
				else
					stone("wall_face", "td_wall_face", c, r, L.WALL)
					local line = add(visuals.make_glow("square", x, y - TS / 2 + 1, L.WALL + 0.002, 1, accent, 0.5))
					go.set_scale(vmath.vector3(TS / 64, 2 / 64, 1), line)
				end
				if ch == "T" then
					add(visuals.make("tile_torch", x, y, L.WALL + 0.003, STONE_SCALE))
					local glow = add(visuals.make_glow("glow", x, y, L.WALL + 0.004, 2.2, TORCH, 0.4))
					view.torches[#view.torches + 1] = { id = glow, phase = c * 1.3 }
				end
			else
				stone("floor", M.floor_art(c, r), c, r, L.FLOOR)
				if ch == "O" then stone("pillar", "rune_pillar", c, r, L.WALL) end
			end
		end
	end

	-- stone beyond the walls, for when the camera leans past them. It lies under everything, so
	-- a neighbouring room covers it.
	for r = 0, level.ROWS + 1 do
		for c = 0, level.COLS + 1 do
			if r == 0 or r > level.ROWS or c == 0 or c > level.COLS then stone("wall_top", "td_wall_top", c, r, L.FLOOR - 0.01) end
		end
	end

	local cx, cy = T.ARENA_W / 2, T.ARENA_H / 2
	add(visuals.make_glow("particle_circle", cx, cy, L.SIGIL, 6, accent, 0.10))
	local rune = add(visuals.make_glow("icon_rune", cx, cy, L.SIGIL + 0.001, 3.4, accent, 0.08))
	go.animate(rune, "euler.z", go.PLAYBACK_LOOP_FORWARD, 360, go.EASING_LINEAR, 120)

	view.mote_color = rgb(accent.r * 0.6 + 0.4, accent.g * 0.6 + 0.4, accent.b * 0.6 + 0.4)
	for i = 1, MOTES do
		local m = { x = scatter(i, 1) * T.ARENA_W, y = scatter(i, 2) * T.ARENA_H, vy = 8 + scatter(i, 3) * 18, phase = i * 2.4 }
		m.id = add(visuals.make_glow("glow", m.x, m.y, L.MOTE, 0.08 + scatter(i, 4) * 0.12, view.mote_color, 0.2))
		view.motes[i] = m
	end

	view.vignette = add(visuals.make("vignette", cx, cy, L.VIGNETTE, 1))
	go.set_scale(vmath.vector3(T.ARENA_W / 256, T.ARENA_H / 256, 1), view.vignette)
	return view
end

-- a slow golden pulse that marks something the player can use
function M.beacon(view, x, y, z)
	local id = visuals.make_glow("glow", x, y, (z or L.DOOR) + 0.002, 1.6, LANTERN, 0.5)
	view.ids[#view.ids + 1] = id
	view.beacons[#view.beacons + 1] = id
end

function M.drop_vignette(view)
	for i, id in ipairs(view.ids) do
		if id == view.vignette then table.remove(view.ids, i); break end
	end
	visuals.remove(view.vignette)
end

-- the dark edges belong to the picture, so they move with the camera
function M.follow(view, x, y)
	go.set_position(vmath.vector3(x, y, L.VIGNETTE), view.vignette)
end

function M.update(view, dt)
	view.clock = view.clock + dt
	local t = view.clock
	for _, torch in ipairs(view.torches) do
		visuals.set_tint(torch.id, TORCH, 0.30 + 0.10 * math.sin(t * 7 + torch.phase) + 0.05 * math.sin(t * 13 + torch.phase))
	end
	for _, id in ipairs(view.beacons) do
		visuals.set_tint(id, LANTERN, 0.5 + 0.2 * math.sin(t * 3))
	end
	for _, m in ipairs(view.motes) do
		m.y = m.y + m.vy * dt
		m.x = m.x + math.cos(t * 0.5 + m.phase) * 10 * dt
		if m.y > T.ARENA_H + 10 then m.y = -10 end
		go.set_position(vmath.vector3(m.x, m.y, L.MOTE), m.id)
		visuals.set_tint(m.id, view.mote_color, 0.18 + 0.06 * math.sin(t * 1.5 + m.phase))
	end
end

return M
