local data = require "src.core.data"
local level = require "src.game.level"
local status = require "src.game.status"
local util = require "src.core.util"
local anim = require "src.view.anim"
local spell_art = require "src.view.spell_art"
local L, R = data.LAYERS, data.RENDER

local M = {}

local WHITE = { r = 1, g = 1, b = 1 }
local RAGE_COLOR = { r = 1.0, g = 0.55, b = 0.55 }
local FALLEN_COLOR = { r = 0.45, g = 0.45, b = 0.55 }
local RING_COLOR = { r = 1.0, g = 0.35, b = 0.25 }
local ENEMY_BOLT_COLOR = { r = 0.9, g = 0.15, b = 0.8 }
local DOOR_COLORS = {
	sealed = { r = 0.6, g = 0.6, b = 0.66 },
	closed = { r = 1.0, g = 0.92, b = 0.84 },
}
local TINT_ORDER = { "stun", "root", "burn", "slow", "blind", "confuse", "pull", "push" }
-- never blow the small effect frames up beyond this
local MAX_ANIM_SCALE = 3.5

local function sprite_url(id)
	return msg.url(nil, id, "sprite")
end

function M.set_tint(id, c, alpha)
	go.set(sprite_url(id), "tint", vmath.vector4(c.r, c.g, c.b, alpha))
end
local set_tint = M.set_tint

local function set_scale(id, sx, sy)
	go.set_scale(vmath.vector3(sx, sy or sx, 1), id)
end

local function place(id, x, y, z)
	go.set_position(vmath.vector3(x, y, z), id)
end

local function clamp01(v)
	return math.min(1, math.max(0, v))
end

local function spawn(factory_url, art, x, y, z, scale, rot)
	local id = factory.create(factory_url, vmath.vector3(x, y, z), rot and vmath.quat_rotation_z(rot), {}, scale)
	sprite.play_flipbook(sprite_url(id), hash(art))
	return id
end

function M.make(art, x, y, z, scale, color)
	local id = spawn("#visual_factory", art, x, y, z, scale)
	if color then set_tint(id, color, 1) end
	return id
end

-- glows are drawn additively, from their own factory
function M.make_glow(art, x, y, z, scale, color, alpha, rot)
	local id = spawn("#fx_factory", art, x, y, z, scale, rot)
	set_tint(id, color, alpha)
	return id
end

function M.remove(id)
	go.delete(id)
end

function M.remove_all(ids)
	for _, id in ipairs(ids) do go.delete(id) end
end

-- Doors are drawn over the vignette, so the dark edges of the room never hide them.
-- state is "sealed" (the way you came in) or "closed" (the exit, until the room is cleared)
function M.make_door(x, y, state)
	return M.make("door", x, y, L.EXIT, level.TS / 48, DOOR_COLORS[state])
end

function M.open_door(id)
	sprite.play_flipbook(sprite_url(id), hash("stair_exit"))
	set_scale(id, level.TS / 16)
	set_tint(id, WHITE, 1)
end

-- closes the door the player has just come through
function M.seal_door(id)
	sprite.play_flipbook(sprite_url(id), hash("door"))
	set_scale(id, level.TS / 48)
	set_tint(id, DOOR_COLORS.sealed, 1)
end

function M.shift(id, dx, dy)
	local p = go.get_position(id)
	place(id, p.x + dx, p.y + dy, p.z)
end

-- the guardian, lying on its side
function M.make_fallen(x, y)
	local id = M.make("tc_boss", x, y - 10, L.DOOR, 5, FALLEN_COLOR)
	go.set_rotation(vmath.quat_rotation_z(-math.pi / 2), id)
	return id
end

-- the warning ring where an enemy is about to appear; progress goes from 0 to 1
function M.make_ring(x, y, big)
	return M.make_glow("particle_circle", x, y, L.RING, big and 1.6 or 0.9, RING_COLOR, 0.9)
end

function M.sync_ring(id, progress, big)
	set_scale(id, (big and 1.6 or 0.9) * (1 - 0.6 * progress))
end

function M.make_enemy_bolt(b)
	b.id = M.make("circle", b.x, b.y, L.BOLT, 0.2, ENEMY_BOLT_COLOR)
	b.glow = M.make_glow("glow", b.x, b.y, L.BOLT + 0.08, 0.85, ENEMY_BOLT_COLOR, 0.9)
end

function M.sync_bolt(b)
	place(b.id, b.x, b.y, L.BOLT)
	if b.glow then place(b.glow, b.x, b.y, L.BOLT + 0.08) end
end

function M.remove_bolt(b)
	M.remove(b.id)
	if b.glow then M.remove(b.glow) end
end

-- turns a character to face left or right and applies its pose
local function pose_sprite(view, id, x, y, z, scale, pose, left)
	if view.mirror ~= left then
		view.mirror = left
		sprite.set_hflip(sprite_url(id), left)
	end
	set_scale(id, scale * pose.sx, scale * pose.sy)
	go.set_rotation(vmath.quat_rotation_z(pose.rot * (left and -1 or 1)), id)
	place(id, x + pose.ox, y + pose.oy, z)
end

local function status_tint(e)
	for _, name in ipairs(TINT_ORDER) do
		if e.statuses[name] then return name end
	end
end

-- seen is what the enemy looks at, usually the player
function M.sync_enemy(e, def, seen, dt)
	local name = status_tint(e) or (e.enraged and "rage")
	if name ~= e.tint_name then
		e.tint_name = name
		set_tint(e.id, name == "rage" and RAGE_COLOR or name and data.STATUSES[name].color or WHITE, 1)
	end

	local view = e.view
	if not view then
		view = { clock = (e.x * 0.07 + e.y * 0.11) % 6.28, x = e.x, y = e.y }
		e.view = view
	end
	view.clock = view.clock + dt
	local mx, my = e.x - view.x, e.y - view.y
	view.x, view.y = e.x, e.y
	local dx, dy = seen.x - e.x, seen.y - e.y
	local stunned = status.has(e, "stun")
	local pose = anim.enemy(e.type, {
		moving = mx * mx + my * my > 0.16,
		charging = e.charging,
		windup = e.windup > 0 or (e.type == "boss" and e.pattern_timer < 0.5),
		stunned = stunned,
		fire = e.recoil > 0,
		retreat = def.keep_away and not stunned and dx * dx + dy * dy < def.keep_away ^ 2,
	}, view.clock)
	local pop = e.flash_timer > 0 and 1.18 or 1
	pose_sprite(view, e.id, e.x, e.y, L.ENEMY, def.scale * pop, pose, dx < 0)
end

-- the wizard, a glow in the first spell's colour, the wand tip and the aiming ring
function M.make_player(pl)
	return {
		clock = 0,
		id = M.make("td_player", pl.x, pl.y, L.PLAYER, R.PLAYER_SCALE),
		glow = M.make_glow("glow", pl.x, pl.y, L.PLAYER + 0.05, 1.1, WHITE, 0.6),
		wand = M.make_glow("glow", pl.x, pl.y, L.PLAYER + 0.15, 0.3, WHITE, 0.95),
		reticle = M.make_glow("particle_circle", pl.x, pl.y, L.RETICLE, R.RETICLE_SCALE, WHITE, 0.75),
	}
end

-- s: aim, moving, color (of the first spell), aiming (false hides the ring)
function M.draw_player(pl, view, s, dt)
	view.clock = view.clock + dt
	local dx, dy = s.aim.x - pl.x, s.aim.y - pl.y
	local d = math.max(1, math.sqrt(dx * dx + dy * dy))
	local dash = pl.dash
	local pose = anim.player({ moving = s.moving, dash = dash.time > 0, dy = dash.dy, lean = dx / d }, view.clock)
	local pop = pl.flash_timer > 0 and 1.18 or 1
	pose_sprite(view, view.id, pl.x, pl.y, L.PLAYER, R.PLAYER_SCALE * pop, pose, dx < 0)

	place(view.glow, pl.x, pl.y, L.PLAYER + 0.05)
	place(view.wand, pl.x + dx / d * 20, pl.y + dy / d * 20, L.PLAYER + 0.15)
	place(view.reticle, s.aim.x, s.aim.y, L.RETICLE)
	set_tint(view.reticle, WHITE, s.aiming and 0.75 or 0)

	if not pl.alive then
		set_tint(view.id, { r = 0.5, g = 0.1, b = 0.1 }, 1)
		set_tint(view.glow, WHITE, 0)
		set_tint(view.wand, WHITE, 0)
		return
	end
	local alpha = pl.statuses.hide_self and 0.4 or 1
	if pl.invuln > 0 and math.floor(pl.invuln * 10) % 2 == 0 then alpha = 0.35 end
	set_tint(view.id, WHITE, alpha)
	set_tint(view.glow, s.color, (dash.cd > 0 and 0.35 or 0.65) * alpha)
	set_tint(view.wand, s.color, 0.95 * alpha)
end

function M.make_particle(p)
	p.id = spawn("#fx_factory", p.art, p.x, p.y, L.PARTICLE, p.scale, p.rot)
	if p.mirror then sprite.set_hflip(sprite_url(p.id), true) end
end

function M.sync_particle(p, scale, alpha)
	place(p.id, p.x, p.y, L.PARTICLE)
	set_scale(p.id, scale)
	set_tint(p.id, p.color, alpha)
end

-- a one-shot animation, size pixels across on screen. Smoke is blended, the rest is additive.
function M.make_anim(a)
	local name, info = spell_art.anim(a.family, a.element)
	a.left = info.dur + 0.04
	a.id = spawn(a.smoke and "#visual_factory" or "#fx_factory", name, a.x, a.y, a.z,
		math.min(a.size / info.size, MAX_ANIM_SCALE), a.rot)
	set_tint(a.id, a.color or WHITE, a.alpha or 1)
end

function M.sync_anim(a)
	place(a.id, a.x, a.y, a.z)
end

function M.remove_effect(fx)
	M.remove_all(fx.ids)
end

-- a small hot core, a glow and a looping flame: the head of a bolt or one orb
local function make_flame(ids, family, element, x, y, color, core, glow, size, rot)
	local name, info = spell_art.anim(family, element)
	ids[#ids + 1] = M.make("circle", x, y, L.BOLT, core, util.mix_color(color, WHITE, 0.6))
	ids[#ids + 1] = M.make_glow("glow", x, y, L.BOLT + 0.08, glow, color, 0.95)
	ids[#ids + 1] = M.make_glow(name, x, y, L.BOLT + 0.09, size / info.size, spell_art.flame_tint(element), 1, rot)
end

local function sync_flame(ids, first, x, y, element, color, tint, alpha)
	place(ids[first], x, y, L.BOLT)
	place(ids[first + 1], x, y, L.BOLT + 0.08)
	place(ids[first + 2], x, y, L.BOLT + 0.09)
	local flame = spell_art.flame_tint(element)
	-- tint leans toward the pool the spell flew through
	set_tint(ids[first], util.mix_color(tint or color, WHITE, tint and 0.2 or 0.6), alpha)
	set_tint(ids[first + 1], tint or color, 0.95 * alpha)
	set_tint(ids[first + 2], tint and util.mix_color(flame, tint, 0.75) or flame, alpha)
end

local MAKE, SYNC = {}, {}

function MAKE.bolt(fx)
	local size = fx.radius / data.SHAPES.projectile.radius
	fx.ids = {}
	make_flame(fx.ids, "headflame", fx.elements[1], fx.x, fx.y, fx.color, 0.1 * size, 0.7 * size, 44 * size,
		math.atan2(fx.vy, fx.vx) + math.pi / 2)
end

function SYNC.bolt(fx)
	sync_flame(fx.ids, 1, fx.x, fx.y, fx.elements[1], fx.color, fx.tint, 1)
end

-- orbs take turns around the circle, so a mixed spell shows both elements
local function orb_element(fx, orb)
	return fx.elements[(orb.place - 1) % 2 + 1]
end

function MAKE.orbit(fx)
	fx.ids = {}
	for i, orb in ipairs(fx.orbs) do
		make_flame(fx.ids, "orbflame", orb_element(fx, orb), orb.x, orb.y, fx.color, 0.1, 0.55, 40)
	end
end

function SYNC.orbit(fx)
	local alpha = clamp01(fx.duration / 0.5)
	for i, orb in ipairs(fx.orbs) do
		sync_flame(fx.ids, i * 3 - 2, orb.x, orb.y, orb_element(fx, orb), fx.color, orb.tint, alpha)
	end
end

function MAKE.puddle(fx)
	fx.ids = { M.make_glow("glow", fx.x, fx.y, L.EFFECT, 1, fx.color, 0.55) }
	if not fx.patch then
		fx.ids[2] = M.make_glow("particle_circle", fx.x, fx.y, L.EFFECT + 0.01, 1, fx.color, 0.8)
	end
end

function SYNC.puddle(fx)
	local color, fade = fx.tint or fx.color, clamp01(fx.duration / 0.5)
	set_scale(fx.ids[1], fx.radius / 32 * 0.85)
	set_tint(fx.ids[1], color, 0.55 * fade)
	if fx.ids[2] then
		set_scale(fx.ids[2], fx.radius / 32)
		set_tint(fx.ids[2], color, 0.8 * fade)
	end
end

function MAKE.cloud(fx)
	fx.ids = { M.make_glow("glow", fx.x, fx.y, L.PLAYER + 0.06, fx.radius / 32 * 0.9, fx.color, 0.55) }
end

function SYNC.cloud(fx)
	set_tint(fx.ids[1], fx.color, 0.55 * clamp01(fx.duration / 0.5))
end

-- sprays and novas are one-shot animations (fx_sys.release) over a short flash
function MAKE.cone(fx)
	fx.ids = { M.make_glow("glow", fx.x, fx.y, L.PARTICLE, 1, fx.color, 0.7) }
end

function SYNC.cone(fx)
	set_tint(fx.ids[1], fx.tint or fx.color, 0.7 * clamp01(fx.life / fx.life_max))
end

function MAKE.burst(fx)
	fx.ids = { M.make_glow("glow", fx.x, fx.y, L.PARTICLE, fx.radius / 32 * 0.9, fx.color, 0.8) }
end

function SYNC.burst(fx)
	set_tint(fx.ids[1], fx.tint or fx.color, 0.8 * clamp01(fx.life / fx.life_max))
end

function M.make_effect(fx)
	MAKE[fx.kind](fx)
	SYNC[fx.kind](fx)
end

function M.sync_effect(fx)
	SYNC[fx.kind](fx)
end

return M
