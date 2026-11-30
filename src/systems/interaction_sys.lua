local data = require "src.core.data"
local reaction = require "src.game.reaction"
local T = data.TUNING

local M = {}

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
	return { x = fx.x, y = fx.y, radius = radius, elements = fx.elements, source = fx }
end

local function react(pool, area)
	local r = reaction.reaction_for(pool, area.elements)
	if not r then return end
	reaction.start(pool, r)
	local c = data.ELEMENTS[r.source].color
	pool.tint = { r = (pool.color.r + c.r) / 2, g = (pool.color.g + c.g) / 2, b = (pool.color.b + c.b) / 2 }
	print(data.REACTION_NAMES[r.id])
end

function M.update(self, dt)
	for _, fx in ipairs(self.effects) do
		if fx.reaction and reaction.tick(fx, dt) then fx.tint = nil end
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
		if reaction.eligible(pool) then
			for _, area in ipairs(areas) do
				if area.source ~= pool then
					local dx, dy = area.x - pool.x, area.y - pool.y
					local reach = area.radius + pool.radius
					if dx * dx + dy * dy < reach * reach then
						react(pool, area)
						if pool.reaction then break end
					end
				end
			end
		end
	end
end

return M
