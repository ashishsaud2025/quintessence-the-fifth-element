local data = require "src.core.data"
local combo = require "src.game.combo"
local fx_sys = require "src.systems.fx_sys"
local infusion = require "src.game.infusion"
local reaction = require "src.game.reaction"
local sfx = require "src.core.sfx"
local util = require "src.core.util"
local visuals = require "src.view.visuals"
local T = data.TUNING

local M = {}

local FIRE_TINT = { r = 1.0, g = 0.45, b = 0.12 }
local CLOUD_COLOR = { r = 0.8, g = 0.86, b = 1.0 }

local REACTION_SOUNDS = {
	steam_vent = "rx_steam", molten_ground = "rx_flare", firestorm = "rx_flare",
	squall = "rx_whirl", quagmire = "rx_bog", dust_devil = "rx_whirl",
}

local function has_element(area, element)
	for _, e in ipairs(area.elements) do
		if e == element then return true end
	end
	return false
end

-- how long the wind of a spell will keep blowing
local function wind_time(fx)
	if fx.kind == "bolt" then return T.CYCLONE_BOLT_WIND end
	if fx.kind == "burst" or fx.kind == "cone" then return fx.life end
	return fx.duration
end

-- the circle a spell covers, for deciding whether it reaches a pool
local function area_of(fx)
	if not fx.elements or fx.patch then return nil end
	local radius
	if fx.kind == "orbit" then
		radius = fx.ring + fx.radius
	elseif fx.kind == "bolt" then
		radius = T.BOLT_AREA
	else
		radius = fx.radius
	end
	return {
		x = fx.x, y = fx.y, radius = radius,
		elements = fx.elements, compound = fx.compound,
		wind = wind_time(fx), source = fx,
	}
end

local function overlap(a, b)
	local source = a.source
	-- Test the actual spell footprint against pools.
	if source and b.kind == "puddle" then
		if source.kind == "cone" then
			return infusion.sector_hits(source.x, source.y, source.angle, source.arc, source.radius, b)
		elseif source.kind == "bolt" then
			return infusion.segment_hits(source.previous_x or source.x, source.previous_y or source.y,
				source.x, source.y, T.BOLT_AREA, b)
		elseif source.kind == "orbit" then
			for _, orb in ipairs(source.orbs) do
				if infusion.circle_hits(orb.x, orb.y, source.radius, b) then return true end
			end
			return false
		end
	end
	local dx, dy = a.x - b.x, a.y - b.y
	local reach = a.radius + b.radius
	return dx * dx + dy * dy <= reach * reach
end

local function react(self, pool, area)
	local r = reaction.reaction_for(pool, area.elements)
	if not r then return end
	reaction.start(pool, r)
	pool.tint = util.mix_color(pool.color, data.ELEMENTS[r.source].color, 0.5)
	fx_sys.announce(self, data.REACTION_NAMES[r.id], data.ELEMENTS[r.source].color)
	sfx.play(REACTION_SOUNDS[r.id], { x = pool.x })
	fx_sys.ring(self, pool.x, pool.y, data.ELEMENTS[r.source].color, pool.radius, r.source)
end

local function ignite(self, pool)
	if not combo.ignite(pool) then return end
	pool.tint = util.mix_color(pool.color, FIRE_TINT, 0.5)
	fx_sys.announce(self, data.COMBO_NAMES.burning_mud, FIRE_TINT)
	sfx.play("rx_flare", { x = pool.x })
	fx_sys.ring(self, pool.x, pool.y, FIRE_TINT, pool.radius, "fire")
end

local function cyclone(self, pool, area)
	if combo.cyclone_touch(pool, area.wind) == "started" then
		fx_sys.announce(self, data.COMBO_NAMES.fire_cyclone, FIRE_TINT)
		sfx.play("rx_whirl", { x = pool.x })
		fx_sys.ring(self, pool.x, pool.y, FIRE_TINT, pool.radius, "fire")
	end
end

local function count_clouds(self)
	local n = 0
	for _, fx in ipairs(self.effects) do
		if fx.kind == "cloud" then n = n + 1 end
	end
	return n
end

local function mix_cloud(self, a, b)
	if count_clouds(self) >= T.MAX_CLOUDS then return end
	combo.mark_mixed(a.source, b.source)
	local cloud = combo.dense_cloud((a.x + b.x) / 2, (a.y + b.y) / 2)
	visuals.make_effect(cloud)
	table.insert(self.effects, cloud)
	fx_sys.announce(self, data.COMBO_NAMES.dense_cloud, CLOUD_COLOR)
	fx_sys.dense_cloud(self, cloud)
	sfx.play("rx_steam", { x = cloud.x })
	fx_sys.ring(self, cloud.x, cloud.y, CLOUD_COLOR, cloud.radius)
end

local function touch(self, pool, area)
	if has_element(area, "fire") then ignite(self, pool) end
	if has_element(area, "wind") then cyclone(self, pool, area) end
	if reaction.eligible(pool) and not pool.reaction then react(self, pool, area) end
end

-- A bolt can cross a pool, or hit something and vanish, between two ticks.
-- spell_sys calls this every time a bolt moves, while the bolt still exists.
function M.bolt_moved(self, bolt)
	local area = area_of(bolt)
	for _, pool in ipairs(self.effects) do
		if pool.kind == "puddle" and overlap(area, pool) then touch(self, pool, area) end
	end
end

function M.update(self, dt)
	for _, fx in ipairs(self.effects) do
		if fx.kind == "puddle" then
			if fx.reaction and reaction.tick(fx, dt) then fx.tint = nil end
			if combo.tick(fx, dt) then fx.tint = nil end
		end
	end

	self.interaction_timer = self.interaction_timer + dt
	if self.interaction_timer < T.INTERACTION_TICK then return end
	self.interaction_timer = 0

	local areas = {}
	for _, fx in ipairs(self.effects) do
		local area = area_of(fx)
		if area then areas[#areas + 1] = area end
	end

	for _, pool in ipairs(self.effects) do
		if pool.kind == "puddle" then
			for _, area in ipairs(areas) do
				if area.source ~= pool and overlap(area, pool) then
					if has_element(area, "fire") then ignite(self, pool) end
					if has_element(area, "wind") then cyclone(self, pool, area) end
				end
			end
			if reaction.eligible(pool) then
				for _, area in ipairs(areas) do
					if area.source ~= pool and overlap(area, pool) then
						react(self, pool, area)
						if pool.reaction then break end
					end
				end
			end
		end
	end

	for _, a in ipairs(areas) do
		for _, b in ipairs(areas) do
			if combo.can_mix(a.source, b.source) and overlap(a, b) then mix_cloud(self, a, b) end
		end
	end
end

return M
