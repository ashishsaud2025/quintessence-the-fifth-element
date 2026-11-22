-- src/view/visuals.lua
-- The ONLY file that creates, moves, tints or deletes pictures.
-- Relative addresses like "#visual_factory" work because game.script is the caller.
local data = require "src.core.data"
local T, L, R = data.TUNING, data.LAYERS, data.RENDER

local M = {}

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

function M.build_floor()
	for col = 0, T.ARENA_W / R.TILE - 1 do
		for row = 0, T.ARENA_H / R.TILE - 1 do
			M.make("floor", col * R.TILE + R.TILE / 2, row * R.TILE + R.TILE / 2, L.FLOOR, 1)
		end
	end
end

function M.sync_enemy(e, scale)
	local pop = (e.flash_timer > 0) and 1.18 or 1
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

	local tint
	if not pl.alive then
		tint = vmath.vector4(0.5, 0.1, 0.1, 1)
	else
		local blinking = pl.invuln > 0 and math.floor(pl.invuln * 10) % 2 == 0
		tint = vmath.vector4(1, 1, 1, blinking and 0.35 or 1)
	end
	go.set(msg.url(nil, id, "sprite"), "tint", tint)
end

local function set_tint(id, c, alpha)
	go.set(msg.url(nil, id, "sprite"), "tint", vmath.vector4(c.r, c.g, c.b, alpha))
end

local function clamp01(v)
	return math.min(1, math.max(0, v))
end

-- The Spray is drawn as 15 small circles ("droplets"): 3 rows x 5 columns across the cone.
-- dist = how far out along the cone (fraction of the range);
-- off  = where across the arc (-1 = left edge, 0 = middle, 1 = right edge).
local DROPLETS = {}
for _, dist in ipairs({ 0.35, 0.65, 0.95 }) do
	for _, off in ipairs({ -0.85, -0.45, 0, 0.45, 0.85 }) do
		DROPLETS[#DROPLETS + 1] = { dist = dist, off = off }
	end
end

-- An effect has either ONE picture (fx.id) or SEVERAL (fx.ids). Delete them all.
function M.remove_effect(fx)
	if fx.ids then
		for _, id in ipairs(fx.ids) do M.remove(id) end
	else
		M.remove(fx.id)
	end
end

-- Redraw an area effect: its size and transparency come from its timers.
function M.sync_effect(fx)
	if fx.kind == "cone" then
		local t = clamp01(1 - fx.life / fx.life_max)       -- 0 at the cast, 1 at the end
		for i, d in ipairs(DROPLETS) do
			local r = fx.radius * d.dist * (0.4 + 0.6 * t)         -- droplets fly outward
			local a = fx.angle + d.off * (fx.arc / 2)              -- and spread across the arc
			local s = 0.15 + 0.2 * t                               -- and grow
			local id = fx.ids[i]
			go.set_position(vmath.vector3(fx.x + math.cos(a) * r, fx.y + math.sin(a) * r, L.EFFECT), id)
			go.set_scale(vmath.vector3(s, s, 1), id)
			set_tint(id, fx.color, 0.8 * (1 - t))
		end
		return
	end
	local full = 2 * fx.radius / R.CIRCLE_PX      -- scale that makes the circle art 2 * radius wide
	local scale, alpha
	if fx.kind == "burst" then
		local t = clamp01(1 - fx.life / fx.life_max)   -- 0 at the cast, 1 at the end
		scale = full * (0.3 + 0.7 * t)
		alpha = 0.7 * (1 - t)
	else
		scale = full
		alpha = 0.35 * clamp01(fx.duration)             -- fades over the last second
	end
	go.set_scale(vmath.vector3(scale, scale, 1), fx.id)
	set_tint(fx.id, fx.color, alpha)
end

function M.make_effect(fx)
	if fx.kind == "cone" then
		fx.ids = {}
		for i = 1, #DROPLETS do
			fx.ids[i] = M.make("circle", fx.x, fx.y, L.EFFECT, 0.2, fx.color)
		end
	else
		fx.id = M.make("circle", fx.x, fx.y, L.EFFECT, 1, fx.color)
	end
	M.sync_effect(fx)
end

return M