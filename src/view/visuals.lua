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

return M