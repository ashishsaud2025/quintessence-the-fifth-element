local data = require "src.core.data"
local util = require "src.core.util"
local T = data.TUNING

local M = {}

-- a live pool that belongs to a real cast; trail patches and clouds never infuse
function M.eligible(pool)
	return pool.kind == "puddle" and not pool.patch and pool.alive and pool.duration > 0
end

function M.pools(effects)
	local list = {}
	for _, fx in ipairs(effects) do
		if M.eligible(fx) then list[#list + 1] = fx end
	end
	return list
end

function M.circle_hits(x, y, r, pool)
	local dx, dy = pool.x - x, pool.y - y
	local reach = r + pool.radius
	return dx * dx + dy * dy <= reach * reach
end

-- tests the whole path of one frame, so a fast spell cannot skip over a small pool
function M.segment_hits(x0, y0, x1, y1, r, pool)
	local sx, sy = x1 - x0, y1 - y0
	local len2 = sx * sx + sy * sy
	local t = 0
	if len2 > 0 then
		t = math.max(0, math.min(1, ((pool.x - x0) * sx + (pool.y - y0) * sy) / len2))
	end
	local dx, dy = pool.x - (x0 + sx * t), pool.y - (y0 + sy * t)
	local reach = r + pool.radius
	return dx * dx + dy * dy <= reach * reach
end

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

-- a cone reaches a pool when its apex is inside it, or the pool is in range and
-- inside the arc widened by the pool's own angular size
function M.sector_hits(ax, ay, angle, arc, range, pool)
	local dx, dy = pool.x - ax, pool.y - ay
	local d2 = dx * dx + dy * dy
	local r = pool.radius
	if d2 <= r * r then return true end
	local d = math.sqrt(d2)
	if d > range + r then return false end
	local diff = atan2(dy, dx) - angle
	while diff > math.pi do diff = diff - 2 * math.pi end
	while diff < -math.pi do diff = diff + 2 * math.pi end
	return math.abs(diff) <= arc / 2 + math.asin(math.min(1, r / d))
end

-- the entry keeps a copy of the pool's statuses, so a pool that dies or changes
-- while the spell is in flight cannot break it. left is infinite while overlapping
local function entry_for(record, pool)
	local e = record.by_pool[pool]
	if not e then
		record.next = record.next + 1
		e = { entered = record.next }
		record.by_pool[pool] = e
	end
	e.statuses = {}
	for i, name in ipairs(pool.statuses) do e.statuses[i] = name end
	e.color = pool.color
	e.compound = pool.compound
	e.left = math.huge
	return e
end

function M.new()
	return { next = 0, by_pool = {} }
end

local function sorted(record)
	local live = {}
	for _, e in pairs(record.by_pool) do live[#live + 1] = e end
	table.sort(live, function(a, b) return a.entered < b.entered end)
	return live
end

-- overlapping is the list of pools the spell touches this frame. A pool it just left
-- keeps infusing for INFUSE_GRACE seconds. Returns the live entries (oldest first), or nil
function M.advance(record, overlapping, dt)
	local touched = {}
	for _, pool in ipairs(overlapping) do
		entry_for(record, pool)
		touched[pool] = true
	end
	for pool, e in pairs(record.by_pool) do
		if not touched[pool] then
			if e.left == math.huge then e.left = T.INFUSE_GRACE end
			e.left = e.left - dt
			if e.left <= 0 then record.by_pool[pool] = nil end
		end
	end
	local live = sorted(record)
	if #live == 0 then return nil end
	return live
end

-- for spells that only check once, when they go off (spray and nova)
function M.snapshot(overlapping)
	local record = M.new()
	for _, pool in ipairs(overlapping) do entry_for(record, pool) end
	return sorted(record)
end

-- native statuses first, then each entry's in order; on_player ones never pass
function M.merge_statuses(native, entries)
	local out, seen = {}, {}
	local function add(name)
		local def = data.STATUSES[name]
		if def and not def.on_player and not seen[name] then
			seen[name] = true
			out[#out + 1] = name
		end
	end
	for _, name in ipairs(native) do add(name) end
	for _, e in ipairs(entries) do
		for _, name in ipairs(e.statuses) do add(name) end
	end
	return out
end

-- once per hit, however many pools the spell absorbed
function M.damage(base)
	return base * T.INFUSE_DAMAGE_MUL
end

-- the spell's colour leaning toward the newest pool, or nil when nothing is absorbed
function M.tint(entries, color)
	if not entries then return nil end
	return util.mix_color(color, entries[#entries].color, 0.5)
end

return M
