local data = require "src.core.data"
local level = require "src.game.level"
local T, L, R = data.TUNING, data.LAYERS, data.RENDER

local M = {}

local WHITE = { r = 1, g = 1, b = 1 }
local WALL_COLOR = { r = 0.28, g = 0.26, b = 0.36 }
local PILLAR_COLOR = { r = 0.52, g = 0.48, b = 0.58 }
local FLAME_COLOR = { r = 1.0, g = 0.6, b = 0.2 }
local RING_COLOR = { r = 1.0, g = 0.35, b = 0.25 }
local ENEMY_BOLT_COLOR = { r = 1.0, g = 0.4, b = 0.72 }
local DOOR_COLORS = {
	sealed = { r = 0.4, g = 0.4, b = 0.45 },
	closed = { r = 0.6, g = 0.3, b = 0.3 },
	open = { r = 1.0, g = 0.85, b = 0.4 },
}
local TINT_ORDER = { "stun", "root", "burn", "slow", "blind", "confuse", "pull", "push" }

local function set_tint(id, c, alpha)
	go.set(msg.url(nil, id, "sprite"), "tint", vmath.vector4(c.r, c.g, c.b, alpha))
end

local function clamp01(v)
	return math.min(1, math.max(0, v))
end

-- spray droplets: dist is the fraction of the range, off the fraction of the half arc
local DROPLETS = {}
for _, dist in ipairs({ 0.35, 0.65, 0.95 }) do
	for _, off in ipairs({ -0.85, -0.45, 0, 0.45, 0.85 }) do
		DROPLETS[#DROPLETS + 1] = { dist = dist, off = off }
	end
end

function M.make(art, x, y, z, scale, color)
	local id = factory.create("#visual_factory", vmath.vector3(x, y, z), nil, {}, scale)
	local url = msg.url(nil, id, "sprite")
	sprite.play_flipbook(url, hash(art))
	if color then
		go.set(url, "tint", vmath.vector4(color.r, color.g, color.b, 1))
	end
	return id
end

function M.remove(id)
	go.delete(id)
end

function M.remove_all(ids)
	for _, id in ipairs(ids) do go.delete(id) end
end

-- one picture per cell; returns the ids so the room can delete them
function M.build_level(lv)
	local ids = {}
	local s = level.TS / R.TILE_PX
	for r = 1, level.ROWS do
		for c = 1, level.COLS do
			local x, y = level.cell_center(c, r)
			local ch = level.char(lv, c, r)
			if level.SOLID[ch] and ch ~= "O" then
				ids[#ids + 1] = M.make("square", x, y, L.WALL, s, WALL_COLOR)
				if ch == "T" then
					ids[#ids + 1] = M.make("circle", x, y, L.WALL + 0.01, 0.3, FLAME_COLOR)
				end
			else
				ids[#ids + 1] = M.make("floor", x, y, L.FLOOR, s)
				if ch == "O" then
					ids[#ids + 1] = M.make("circle", x, y, L.WALL, s * 0.76, PILLAR_COLOR)
				end
			end
		end
	end
	return ids
end

-- state is "sealed" (the way you came in) or "closed" (the exit, until the room is cleared)
function M.make_door(x, y, state)
	return M.make("square", x, y, L.DOOR, level.TS / R.TILE_PX * 0.9, DOOR_COLORS[state])
end

function M.open_door(id)
	set_tint(id, DOOR_COLORS.open, 1)
end

-- the warning mark where an enemy is about to appear; progress goes from 0 to 1
function M.make_ring(x, y, big)
	return M.make("circle", x, y, L.RING, big and 1.6 or 0.9, RING_COLOR)
end

function M.sync_ring(id, progress, big)
	local s = (big and 1.6 or 0.9) * (1.4 - 0.4 * progress)
	go.set_scale(vmath.vector3(s, s, 1), id)
	set_tint(id, RING_COLOR, 0.25 + 0.5 * progress)
end

function M.make_enemy_bolt(b)
	return M.make("glow", b.x, b.y, L.BOLT, 0.2, ENEMY_BOLT_COLOR)
end

local function status_tint(e)
	for _, name in ipairs(TINT_ORDER) do
		if e.statuses[name] then return name end
	end
end

function M.sync_enemy(e, scale)
	local name = status_tint(e)
	if name ~= e.tint_name then
		e.tint_name = name
		set_tint(e.id, name and data.STATUSES[name].color or WHITE, 1)
	end
	local pop = (e.flash_timer > 0) and 1.18 or 1
	if e.windup > 0 then pop = pop * (1 + 0.2 * math.sin(e.windup * 40)) end
	go.set_scale(vmath.vector3(scale * pop, scale * pop, 1), e.id)
	go.set_position(vmath.vector3(e.x, e.y, L.ENEMY), e.id)
end

function M.sync_bolt(b)
	go.set_position(vmath.vector3(b.x, b.y, L.BOLT), b.id)
end

function M.draw_reticle(id, aim)
	go.set_position(vmath.vector3(aim.x, aim.y, L.RETICLE), id)
end

function M.draw_player(pl, id)
	go.set_position(vmath.vector3(pl.x, pl.y, L.PLAYER), id)
	local pop = (pl.flash_timer > 0) and 1.18 or 1
	local s = R.PLAYER_SCALE * pop
	go.set_scale(vmath.vector3(s, s, 1), id)

	if not pl.alive then
		set_tint(id, { r = 0.5, g = 0.1, b = 0.1 }, 1)
		return
	end
	local alpha = pl.statuses.hide_self and 0.4 or 1
	if pl.invuln > 0 and math.floor(pl.invuln * 10) % 2 == 0 then alpha = 0.35 end
	set_tint(id, WHITE, alpha)
end

-- particles are drawn additively, from their own factory
function M.make_particle(p)
	p.id = factory.create("#fx_factory", vmath.vector3(p.x, p.y, L.PARTICLE), nil, {}, p.scale)
	sprite.play_flipbook(msg.url(nil, p.id, "sprite"), hash(p.art))
end

function M.sync_particle(p, scale, alpha)
	go.set_position(vmath.vector3(p.x, p.y, L.PARTICLE), p.id)
	go.set_scale(vmath.vector3(scale, scale, 1), p.id)
	set_tint(p.id, p.color, alpha)
end

function M.remove_effect(fx)
	if fx.ids then
		for _, id in ipairs(fx.ids) do M.remove(id) end
	else
		M.remove(fx.id)
	end
end

function M.sync_effect(fx)
	if fx.kind == "bolt" then
		local s = R.BOLT_SCALE * fx.radius / T.BOLT_RADIUS
		go.set_position(vmath.vector3(fx.x, fx.y, L.BOLT), fx.id)
		go.set_scale(vmath.vector3(s, s, 1), fx.id)
		set_tint(fx.id, fx.tint or fx.color, 1)
		return
	end

	if fx.kind == "cone" then
		local t = clamp01(1 - fx.life / fx.life_max)
		for i, d in ipairs(DROPLETS) do
			local r = fx.radius * d.dist * (0.4 + 0.6 * t)
			local a = fx.angle + d.off * (fx.arc / 2)
			local s = 0.15 + 0.2 * t
			local id = fx.ids[i]
			go.set_position(vmath.vector3(fx.x + math.cos(a) * r, fx.y + math.sin(a) * r, L.EFFECT), id)
			go.set_scale(vmath.vector3(s, s, 1), id)
			set_tint(id, fx.tint or fx.color, 0.8 * (1 - t))
		end
		return
	end

	if fx.kind == "orbit" then
		local s = 2 * fx.radius / R.CIRCLE_PX
		local alpha = 0.9 * clamp01(fx.duration / 0.5)
		for i, orb in ipairs(fx.orbs) do
			local id = fx.ids[i]
			go.set_position(vmath.vector3(orb.x, orb.y, L.BOLT), id)
			go.set_scale(vmath.vector3(s, s, 1), id)
			set_tint(id, orb.tint or fx.color, alpha)
		end
		return
	end

	local full = 2 * fx.radius / R.CIRCLE_PX
	local scale, alpha
	if fx.kind == "burst" then
		local t = clamp01(1 - fx.life / fx.life_max)
		scale = full * (0.3 + 0.7 * t)
		alpha = 0.7 * (1 - t)
	elseif fx.kind == "cloud" then
		scale = full
		alpha = 0.55 * clamp01(fx.duration / 0.5)
	else
		scale = full
		alpha = 0.35 * clamp01(fx.duration)
	end
	go.set_scale(vmath.vector3(scale, scale, 1), fx.id)
	set_tint(fx.id, fx.tint or fx.color, alpha)
end

function M.make_effect(fx)
	if fx.kind == "cone" then
		fx.ids = {}
		for _ in ipairs(DROPLETS) do
			fx.ids[#fx.ids + 1] = M.make("circle", fx.x, fx.y, L.EFFECT, 0.2, fx.color)
		end
	elseif fx.kind == "bolt" then
		fx.id = M.make("glow", fx.x, fx.y, L.BOLT, 1, fx.color)
	elseif fx.kind == "orbit" then
		fx.ids = {}
		for _, orb in ipairs(fx.orbs) do
			fx.ids[#fx.ids + 1] = M.make("circle", orb.x, orb.y, L.BOLT, 1, fx.color)
		end
	else
		fx.id = M.make("circle", fx.x, fx.y, L.EFFECT, 1, fx.color)
	end
	M.sync_effect(fx)
end

return M
