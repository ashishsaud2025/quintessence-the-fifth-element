local data = require "src.core.data"
local combo = require "src.game.combo"
local reaction = require "src.game.reaction"
local util = require "src.core.util"
local visuals = require "src.view.visuals"
local T = data.TUNING

local M = {}

local FIRE_TINT = { r = 1.0, g = 0.45, b = 0.12 }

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
	local dx, dy = a.x - b.x, a.y - b.y
	local reach = a.radius + b.radius
	return dx * dx + dy * dy < reach * reach
end

local function react(pool, area)
	local r = reaction.reaction_for(pool, area.elements)
	if not r then return end
	reaction.start(pool, r)
	pool.tint = util.mix_color(pool.color, data.ELEMENTS[r.source].color, 0.5)
	print(data.REACTION_NAMES[r.id])
end

local function ignite(pool)
	if not combo.ignite(pool) then return end
	pool.tint = util.mix_color(pool.color, FIRE_TINT, 0.5)
	print(data.COMBO_NAMES.burning_mud)
end

local function cyclone(pool, area)
	if combo.cyclone_touch(pool, area.wind) == "started" then
		print(data.COMBO_NAMES.fire_cyclone)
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
	print(data.COMBO_NAMES.dense_cloud)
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
					if has_element(area, "fire") then ignite(pool) end
					if has_element(area, "wind") then cyclone(pool, area) end
				end
			end
			if reaction.eligible(pool) then
				for _, area in ipairs(areas) do
					if area.source ~= pool and overlap(area, pool) then
						react(pool, area)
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
