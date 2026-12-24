local data = require "src.core.data"
local particles = require "src.game.particles"
local camera = require "src.view.camera"
local visuals = require "src.view.visuals"
local spell_art = require "src.view.spell_art"
local T, R, L = data.TUNING, data.RENDER, data.LAYERS

local M = {}

local WHITE = { r = 1, g = 1, b = 1 }
local RED = { r = 1.0, g = 0.25, b = 0.25 }
local GHOST = { r = 0.5, g = 0.8, b = 1.0 }
local KILL = { r = 1.0, g = 0.75, b = 0.45 }
local FIRE = { r = 1.0, g = 0.45, b = 0.12 }
local CLOUD_SMOKE = { r = 0.80, g = 0.78, b = 0.80 }
local RANDOM = math.random
local TAU = 2 * math.pi

local function add(self, p)
	if #self.particles >= T.MAX_PARTICLES then return end
	visuals.make_particle(p)
	table.insert(self.particles, p)
	visuals.sync_particle(p, particles.scale_now(p), particles.alpha_now(p))
end

local function add_all(self, list)
	for _, p in ipairs(list) do add(self, p) end
end

-- a one-shot animation; a: family, element, x, y, z, size, and optionally rot, vx, vy, color, alpha, smoke
local function play(self, a)
	if #self.anims >= T.MAX_ANIMS then return end
	visuals.make_anim(a)
	table.insert(self.anims, a)
end

-- only the vapour compounds (Steam, Mist, Mud and Dust) smoke
local function smoke(self, compound, x, y, size, vx, vy)
	local style = spell_art.COMPOUND[compound]
	if not style or not style.smoke then return end
	local c = style.smoke
	play(self, { family = RANDOM() < 0.5 and "smoke_a" or "smoke_b", x = x, y = y, z = L.PARTICLE - 0.01,
		size = size, vx = vx, vy = vy, color = { r = c[1], g = c[2], b = c[3] }, alpha = 0.7, smoke = true })
end

function M.clear(self)
	for _, p in ipairs(self.particles) do visuals.remove(p.id) end
	for _, a in ipairs(self.anims) do visuals.remove(a.id) end
	self.particles, self.anims = {}, {}
end

function M.notice(x, y, text)
	x, y = camera.to_screen(x, y)
	msg.post("/hud#gui", "combat_text", { x=x, y=y, text=text })
end

-- a banner across the room. A minor one never replaces a banner that is still showing.
function M.announce(self, text, color, minor)
	if minor and (self.banner_left or 0) > 0 then return end
	self.banner_left = minor and T.MINOR_BANNER_TIME or T.BANNER_TIME
	msg.post("/hud#gui", "banner", { text = text, color = vmath.vector4(color.r, color.g, color.b, 1), time = self.banner_left })
end

function M.cast(self, x, y, skill)
	add(self, particles.pulse(x, y, skill.color, 0.14, "glow", 0.7, 0.2, 0.9))
	play(self, { family = spell_art.CAST, element = skill.elements[1], x = x, y = y, z = L.PARTICLE + 0.03, size = 60 })
end

-- where a spell lands: the compound's impact in its second element. ev: elements, compound, color
function M.hit(self, x, y, ev)
	local element = ev.elements[2]
	local style = spell_art.COMPOUND[ev.compound]
	play(self, { family = style.hit, element = element, x = x, y = y, z = L.PARTICLE + 0.04, size = 76 })
	add(self, particles.pulse(x, y, ev.color, 0.2, "glow", 0.55, 0.15, 0.9))
	add(self, particles.pulse(x, y, WHITE, 0.16, spell_art.still(element, "hit"), 0.5, 0.8, 0.9))
	add_all(self, particles.fan(x, y, ev.color, 4, 110, 260, 0.3, "glow", 0.35, RANDOM))
end

function M.kill(self, x, y)
	add(self, particles.pulse(x, y, KILL, 0.4, "particle_circle", 0.3, 2.0, 0.9))
	add(self, particles.pulse(x, y, WHITE, 0.25, "particle_scorch", 1.0, 1.6, 1))
	add_all(self, particles.fan(x, y, KILL, 9, 90, 290, 0.5, "particle_star", 0.5, RANDOM))
end

function M.player_hit(self)
	local pl = self.player
	add(self, particles.pulse(pl.x, pl.y, RED, 0.35, "particle_circle", 0.4, 2.2, 1))
	add(self, particles.pulse(pl.x, pl.y, RED, 0.25, "glow", 1.2, 0.3, 0.8))
end

-- the line the boss is about to charge along
function M.charge_warning(self, e, reach, time)
	add(self, particles.pulse(e.x, e.y, RED, time, "particle_circle", 2.4, 1.0, 1))
	for d = 24, reach + e.radius, 24 do
		add(self, particles.new({ x = e.x + e.charge_vx * d, y = e.y + e.charge_vy * d, life = time,
			color = RED, alpha = 1, scale = 0.9, end_scale = 0.4, art = "glow" }))
	end
end

function M.rage(self, x, y)
	M.announce(self, "THE GUARDIAN IS ENRAGED", RED)
	add(self, particles.pulse(x, y, RED, 0.6, "particle_circle", 0.6, 5, 1))
	add_all(self, particles.fan(x, y, RED, 14, 120, 320, 0.6, "glow", 0.6, RANDOM))
	camera.shake(8)
end

function M.spawn(self, x, y)
	add(self, particles.pulse(x, y, WHITE, 0.35, "particle_circle", 0.3, 1.2, 0.8))
end

-- a ring that marks a combo or a reaction on a pool or cloud, with the element rising out of it
function M.ring(self, x, y, color, radius, element)
	local s = radius / 32
	add(self, particles.pulse(x, y, color, 0.5, "particle_circle", s * 0.5, s * 1.5, 0.95))
	for k = 1, 7 do
		local a = k / 7 * TAU
		add(self, particles.new({
			x = x + math.cos(a) * radius * 0.65, y = y + math.sin(a) * radius * 0.65, vy = 58,
			life = 0.45, color = color, alpha = 0.9, scale = 0.5, end_scale = 0.1,
			art = element and spell_art.still(element, "rise") or "glow",
		}))
	end
end

-- a spell has just soaked up a pool: sparks in the pool's colour burst out of it
function M.infused(self, x, y, color)
	add(self, particles.pulse(x, y, color, 0.35, "particle_circle", 0.3, 1.1, 0.9))
	for k = 1, 6 do
		local a = k / 6 * TAU
		add(self, particles.new({ x = x, y = y, vx = math.cos(a) * 55, vy = math.sin(a) * 55,
			life = 0.35, color = color, alpha = 0.9, scale = 0.4, end_scale = 0.05, art = "glow" }))
	end
end

function M.dense_cloud(self, cloud)
	for k = 1, 8 do
		local a = k / 8 * TAU
		play(self, { family = k % 2 == 0 and "smoke_a" or "smoke_b", x = cloud.x + math.cos(a) * cloud.radius * 0.5,
			y = cloud.y + math.sin(a) * cloud.radius * 0.5, z = L.PARTICLE - 0.01, size = 70,
			color = CLOUD_SMOKE, alpha = 0.7, smoke = true })
	end
end

local RELEASE = {}

function RELEASE.cone(self, fx, style)
	local size = fx.radius / data.SHAPES.cone.radius
	local ca, sa = math.cos(fx.angle), math.sin(fx.angle)
	local face = spell_art.FAM[style.spray].face
	local rot = face and fx.angle - face or nil
	-- the second element spreads wide behind the first
	for i, layer in ipairs({ { ahead = 58, size = 140 }, { ahead = 38, size = 170 } }) do
		play(self, { family = style.spray, element = fx.elements[i], x = fx.x + ca * layer.ahead * size,
			y = fx.y + sa * layer.ahead * size, z = L.PARTICLE + 0.03 - i * 0.005, size = layer.size * size, rot = rot })
	end
	for k = 1, 4 do
		local d = (30 + k * 22) * size
		smoke(self, fx.compound, fx.x + ca * d, fx.y + sa * d, 38, ca * 60, sa * 60)
	end
	for k = 1, 14 do
		local a = fx.angle + (RANDOM() - 0.5) * fx.arc
		local speed = (220 + RANDOM() * 260) * size
		local art = spell_art.still(fx.elements[k % 2 + 1], "trail")
		add(self, particles.new({ x = fx.x + math.cos(a) * 14, y = fx.y + math.sin(a) * 14,
			vx = math.cos(a) * speed, vy = math.sin(a) * speed, life = 0.28, color = fx.color, alpha = 0.9,
			scale = 0.55, end_scale = 0.12, art = art, rot = spell_art.heading(art, a) }))
	end
end

function RELEASE.burst(self, fx, style)
	local x, y, radius = fx.x, fx.y, fx.radius
	local s = radius / 32
	play(self, { family = style.nova, element = fx.elements[1], x = x, y = y, z = L.PARTICLE, size = radius * 2.4 })
	play(self, { family = style.nova, element = fx.elements[2], x = x, y = y, z = L.PARTICLE + 0.01,
		size = radius * 1.5, rot = math.pi / 5 })
	add(self, particles.pulse(x, y, fx.color, 0.38, "particle_circle", 0.3, s * 1.1, 1))
	add(self, particles.pulse(x, y, WHITE, 0.25, "particle_circle", 0.2, s * 0.8, 0.8))
	for k = 1, 6 do
		local a = k / 6 * TAU + 0.3
		smoke(self, fx.compound, x + math.cos(a) * 14, y + math.sin(a) * 14, 52,
			math.cos(a) * radius * 1.1, math.sin(a) * radius * 1.1)
	end
	local art = spell_art.still(fx.elements[2], "spoke")
	for k = 1, 12 do
		local a = k / 12 * TAU
		add(self, particles.new({ x = x, y = y, vx = math.cos(a) * radius * 2.4, vy = math.sin(a) * radius * 2.4,
			life = 0.35, color = fx.color, alpha = 0.9, scale = 0.4, end_scale = 0.1,
			art = art, rot = spell_art.heading(art, a) }))
	end
end

-- the opening animation of a spell that goes off at once
function M.release(self, fx)
	local start = RELEASE[fx.kind]
	if start then start(self, fx, spell_art.COMPOUND[fx.compound]) end
end

-- true every interval seconds of the effect's life; name keeps the timers apart
local function every(fx, name, interval, dt)
	local timers = fx.fx_timers
	if not timers then
		timers = {}
		fx.fx_timers = timers
	end
	timers[name] = (timers[name] or 0) - dt
	if timers[name] > 0 then return false end
	timers[name] = interval
	return true
end

local function trail(self, fx, x, y, color, scale, life, angle)
	local art = spell_art.still(fx.elements[1], "trail")
	add(self, particles.new({ x = x, y = y, life = life, color = color, alpha = 0.8,
		scale = scale, end_scale = 0.05, art = art, rot = angle and spell_art.heading(art, angle) }))
end

-- the second element sparkles off the flame
local function puff(self, fx, x, y, size)
	play(self, { family = spell_art.PUFF, element = fx.elements[2], x = x, y = y, z = L.PARTICLE, size = size })
end

local AMBIENT = {}

function AMBIENT.bolt(self, fx, dt)
	if every(fx, "puff", 0.07, dt) then puff(self, fx, fx.x, fx.y, 26) end
	if every(fx, "smoke", 0.14, dt) then smoke(self, fx.compound, fx.x, fx.y, 30, 0, 12) end
	if every(fx, "trail", 0.03, dt) then
		trail(self, fx, fx.x, fx.y, fx.tint or fx.color, 0.45, 0.28, math.atan2(fx.vy, fx.vx))
	end
end

function AMBIENT.orbit(self, fx, dt)
	if every(fx, "puff", 0.22 / #fx.orbs, dt) then
		fx.puff_orb = (fx.puff_orb or 0) % #fx.orbs + 1
		local orb = fx.orbs[fx.puff_orb]
		puff(self, fx, orb.x, orb.y, 24)
		smoke(self, fx.compound, orb.x, orb.y, 30, 0, 10)
	end
	if every(fx, "trail", 0.05, dt) then
		for _, orb in ipairs(fx.orbs) do trail(self, fx, orb.x, orb.y, orb.tint or fx.color, 0.35, 0.3) end
	end
end

local function point_in(fx, share)
	local a, r = RANDOM() * TAU, math.sqrt(RANDOM()) * fx.radius * share
	return fx.x + math.cos(a) * r, fx.y + math.sin(a) * r
end

function AMBIENT.puddle(self, fx, dt)
	if fx.patch then return end
	if every(fx, "pulse", 0.6, dt) then
		-- the magic circle takes turns between the two elements
		fx.pulses = (fx.pulses or 0) + 1
		play(self, { family = spell_art.COMPOUND[fx.compound].pool, element = fx.elements[fx.pulses % 2 + 1],
			x = fx.x, y = fx.y, z = L.EFFECT + 0.03, size = fx.radius * 2.1 })
	end
	if every(fx, "smoke", 0.3, dt) then
		local x, y = point_in(fx, 0.5)
		smoke(self, fx.compound, x, y, 44, 0, 18)
	end
	if every(fx, "rise", 0.1, dt) then
		local x, y = point_in(fx, 0.9)
		add(self, particles.new({ x = x, y = y, vy = 40 + RANDOM() * 40, life = 0.6, color = fx.tint or fx.color,
			alpha = 0.7, scale = 0.35, end_scale = 0.05, art = spell_art.still(fx.elements[1], "rise") }))
	end
	-- what a reaction or a combo brought in keeps rising for as long as it lasts
	local guest = (fx.burning or fx.cyclone) and "fire" or (fx.reaction and fx.reaction.source)
	if guest and every(fx, "guest", 0.12, dt) then
		local x, y = point_in(fx, 0.8)
		add(self, particles.new({ x = x, y = y, vy = 55, life = 0.45, color = guest == "fire" and FIRE or data.ELEMENTS[guest].color,
			alpha = 0.9, scale = 0.5, end_scale = 0.1, art = spell_art.still(guest, "rise") }))
	end
end

function AMBIENT.cloud(self, fx, dt)
	if every(fx, "smoke", 0.25, dt) then
		local x, y = point_in(fx, 0.7)
		play(self, { family = RANDOM() < 0.5 and "smoke_a" or "smoke_b", x = x, y = y, z = L.PARTICLE - 0.01,
			size = 64, vy = 14, color = CLOUD_SMOKE, alpha = 0.6, smoke = true })
	end
end

local function ambient(self, dt)
	local pl = self.player
	if pl.dash.time > 0 then
		self.ghost_timer = (self.ghost_timer or 0) - dt
		if self.ghost_timer <= 0 then
			self.ghost_timer = 0.03
			add(self, particles.new({ x = pl.x, y = pl.y, life = 0.25, color = GHOST, alpha = 0.5,
				scale = R.PLAYER_SCALE, end_scale = R.PLAYER_SCALE, art = "td_player", mirror = self.player_view.mirror }))
		end
	end
	for _, fx in ipairs(self.effects) do
		local start = AMBIENT[fx.kind]
		if start then start(self, fx, dt) end
	end
end

function M.update(self, dt)
	self.banner_left = math.max(0, (self.banner_left or 0) - dt)
	for i = #self.particles, 1, -1 do
		local p = self.particles[i]
		if particles.step(p, dt) then
			visuals.sync_particle(p, particles.scale_now(p), particles.alpha_now(p))
		else
			visuals.remove(p.id)
			table.remove(self.particles, i)
		end
	end
	for i = #self.anims, 1, -1 do
		local a = self.anims[i]
		a.left = a.left - dt
		if a.left > 0 then
			a.x, a.y = a.x + (a.vx or 0) * dt, a.y + (a.vy or 0) * dt
			visuals.sync_anim(a)
		else
			visuals.remove(a.id)
			table.remove(self.anims, i)
		end
	end
	if self.state == "playing" then ambient(self, dt) end
end

return M
