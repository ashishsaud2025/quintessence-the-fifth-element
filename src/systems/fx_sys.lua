local data = require "src.core.data"
local particles = require "src.game.particles"
local visuals = require "src.view.visuals"
local spell_art = require "src.view.spell_art"
local T, R = data.TUNING, data.RENDER

local M = {}

local WHITE = { r = 1, g = 1, b = 1 }
local RED = { r = 1.0, g = 0.25, b = 0.25 }
local GHOST = { r = 0.5, g = 0.8, b = 1.0 }
local KILL = { r = 1.0, g = 0.75, b = 0.45 }
local RANDOM = math.random

local function add(self, p)
	if #self.particles >= T.MAX_PARTICLES then return end
	visuals.make_particle(p)
	table.insert(self.particles, p)
	visuals.sync_particle(p, particles.scale_now(p), particles.alpha_now(p))
end

local function add_all(self, list)
	for _, p in ipairs(list) do add(self, p) end
end

function M.clear(self)
	for _, p in ipairs(self.particles) do visuals.remove(p.id) end
	self.particles = {}
end

function M.notice(x, y, text)
	msg.post("/hud#gui", "combat_text", { x=x, y=y, text=text })
end

function M.cast(self, x, y, color, element)
	local art, size = spell_art.get("cast", element)
	add(self, particles.pulse(x, y, WHITE, 0.35, art, 48 / size, 64 / size, 1))
end

local HIT_FRAGMENTS = { earth = "fx_debris", water = "fx_drop", fire = "fx_flame", wind = "fx_streak" }

function M.hit(self, x, y, color, element)
	add(self, particles.pulse(x, y, color, 0.2, "glow", 0.4, 0.1, 0.9))
	local art, size = spell_art.get("hit", element)
	add(self, particles.pulse(x, y, WHITE, 0.35, art, 40 / size, 52 / size, 1))
	add_all(self, particles.fan(x, y, color, 4, 110, 260, 0.3, HIT_FRAGMENTS[element] or "glow", 0.3, RANDOM))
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

function M.spawn(self, x, y)
	add(self, particles.pulse(x, y, WHITE, 0.35, "particle_circle", 0.3, 1.2, 0.8))
end

-- a ring that marks a combo or a reaction on a pool or cloud, with sparks around it
function M.ring(self, x, y, color, radius)
	local s = radius / 32
	add(self, particles.pulse(x, y, color, 0.5, "particle_circle", s * 0.5, s * 1.5, 0.95))
	for k = 1, 6 do
		local a = k / 6 * 2 * math.pi
		add(self, particles.new({
			x = x + math.cos(a) * radius * 0.6, y = y + math.sin(a) * radius * 0.6,
			vx = math.cos(a) * 70, vy = math.sin(a) * 70 + 45,
			life = 0.45, color = color, scale = 0.35, end_scale = 0.05, art = "glow",
		}))
	end
end

-- while things are on screen: bolt and orb sparkle, pool motes, dash afterimages
local function ambient(self, dt)
	local pl = self.player
	if pl.dash.time > 0 then
		self.ghost_timer = (self.ghost_timer or 0) - dt
		if self.ghost_timer <= 0 then
			self.ghost_timer = 0.03
			add(self, particles.new({ x = pl.x, y = pl.y, life = 0.25, color = GHOST, alpha = 0.5,
				scale = R.PLAYER_SCALE, end_scale = R.PLAYER_SCALE, art = "td_player" }))
		end
	end

	for _, fx in ipairs(self.effects) do
		fx.fx_timer = (fx.fx_timer or 0) - dt
		if fx.fx_timer <= 0 then
			local c = fx.tint or fx.color
			if fx.kind == "bolt" then
				fx.fx_timer = 0.03
				add(self, particles.new({ x = fx.x, y = fx.y, life = 0.2, color = c, alpha = 0.8, scale = 0.3, end_scale = 0.05, art = "glow" }))
			elseif fx.kind == "orbit" then
				fx.fx_timer = 0.05
				for _, orb in ipairs(fx.orbs) do
					add(self, particles.new({ x = orb.x, y = orb.y, life = 0.25, color = orb.tint or c, alpha = 0.7, scale = 0.25, end_scale = 0.04, art = "glow" }))
				end
			elseif fx.kind == "puddle" and not fx.patch then
				fx.fx_timer = 0.25
				local a, r = RANDOM() * 2 * math.pi, RANDOM() * fx.radius * 0.8
				add(self, particles.new({ x = fx.x + math.cos(a) * r, y = fx.y + math.sin(a) * r, vy = 40,
					life = 0.6, color = c, alpha = 0.8, scale = 0.25, end_scale = 0.05, art = "glow" }))
			end
		end
	end
end

function M.update(self, dt)
	for i = #self.particles, 1, -1 do
		local p = self.particles[i]
		if particles.step(p, dt) then
			visuals.sync_particle(p, particles.scale_now(p), particles.alpha_now(p))
		else
			visuals.remove(p.id)
			table.remove(self.particles, i)
		end
	end
	if self.state == "playing" then ambient(self, dt) end
end

return M
