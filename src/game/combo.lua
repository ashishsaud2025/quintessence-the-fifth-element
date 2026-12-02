local data = require "src.core.data"
local T = data.TUNING

local M = {}

local function index_of(list, name)
	for i, s in ipairs(list) do
		if s == name then return i end
	end
end

local function live_pool(pool)
	return pool.kind == "puddle" and not pool.patch and pool.alive and pool.duration > 0
end

-- fire on a mud pool: it also burns for a while, once per pool
function M.can_ignite(pool)
	return live_pool(pool) and pool.compound == "Mud" and not pool.ignited
end

function M.ignite(pool)
	if not M.can_ignite(pool) then return false end
	pool.ignited = true
	pool.burning = { left = T.BURNING_MUD_TIME, added = not index_of(pool.statuses, "burn") }
	if pool.burning.added then pool.statuses[#pool.statuses + 1] = "burn" end
	return true
end

-- any pool holding fire, or mud that is burning right now
function M.is_fire_pool(pool)
	if not live_pool(pool) then return false end
	if pool.burning then return true end
	for _, element in ipairs(pool.elements or {}) do
		if element == "fire" then return true end
	end
	return false
end

-- wind_time is how long the wind that touched the pool will still blow.
-- Returns "started", "extended", or nil when nothing happens
function M.cyclone_touch(pool, wind_time)
	if not M.is_fire_pool(pool) then return nil end
	local cyclone = pool.cyclone
	if cyclone then
		cyclone.left = math.max(cyclone.left, wind_time)
		return "extended"
	end
	if pool.radius >= T.CYCLONE_MAX_RADIUS then return nil end
	pool.cyclone = { base = pool.radius, left = wind_time }
	return "started"
end

-- burning mud cools, and a cyclone grows while the wind blows then shrinks back.
-- true on the frame the mud stops burning
function M.tick(pool, dt)
	local cooled = false
	local burning = pool.burning
	if burning then
		burning.left = burning.left - dt
		if burning.left <= 0 then
			local at = burning.added and index_of(pool.statuses, "burn")
			if at then table.remove(pool.statuses, at) end
			pool.burning = nil
			cooled = true
		end
	end

	local cyclone = pool.cyclone
	if cyclone then
		cyclone.left = cyclone.left - dt
		if cyclone.left > 0 then
			pool.radius = math.min(T.CYCLONE_MAX_RADIUS, pool.radius + T.CYCLONE_GROW * dt)
		else
			pool.radius = math.max(cyclone.base, pool.radius - T.CYCLONE_DECAY * dt)
			if pool.radius == cyclone.base then pool.cyclone = nil end
		end
	end
	return cooled
end

-- the cloud is an effect of its own; it deals no damage, only statuses
function M.dense_cloud(x, y)
	return {
		kind = "cloud",
		x = x, y = y,
		radius = T.DENSE_CLOUD_RADIUS,
		power = 0,
		statuses = { "blind", "confuse" },
		color = { r = 0.8, g = 0.86, b = 1.0 },
		duration = T.DENSE_CLOUD_TIME,
		tick_timer = 0, tick_interval = T.DENSE_CLOUD_TICK,
		alive = true,
	}
end

-- steam meeting dust, once per pair of spells
function M.can_mix(a, b)
	return a.compound == "Steam" and b.compound == "Dust" and not (a.mixed and a.mixed[b])
end

function M.mark_mixed(a, b)
	a.mixed = a.mixed or {}
	b.mixed = b.mixed or {}
	a.mixed[b] = true
	b.mixed[a] = true
end

return M
