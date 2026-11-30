local data = require "src.core.data"
local Q = data.QUIRK_DATA

local M = {}

-- modifiers every shape builder understands
function M.plain()
	return { power_mul = 1, size_mul = 1, speed_mul = 1, tick_mul = 1, extra_orbs = 0, split = false, trail = false }
end

local APPLY = {}

function APPLY.split_in_two(plan)
	plan.opts.split = true
end

function APPLY.leaves_trail(plan)
	plan.opts.trail = true
end

function APPLY.repeat_once(plan)
	plan.repeat_delay = Q.repeat_once.delay
end

function APPLY.bigger_slower(plan)
	local q = Q.bigger_slower
	plan.opts.size_mul = q.size_mul
	plan.opts.speed_mul = q.speed_mul
	plan.opts.tick_mul = q.puddle_tick_mul
end

function APPLY.health_cost(plan)
	plan.hp_cost = Q.health_cost
end

-- opts go to the shape builders; repeat_delay and hp_cost are handled when casting
function M.plan(skill)
	local plan = { opts = M.plain() }
	local apply = APPLY[skill.quirk_id]
	if apply then apply(plan) end
	return plan
end

return M
