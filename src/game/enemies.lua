local data = require "src.core.data"
local level = require "src.game.level"
local status = require "src.game.status"
local T = data.TUNING

local M = {}

M.ENEMY_TYPES = {
	wisp = { hp = 20, speed = 90, contact_damage = 8, radius = 12, art = "tc_wisp", scale = 2 },
	slinger = {
		hp = 15, speed = 60, contact_damage = 4, radius = 12, art = "tc_slinger", scale = 2,
		shot_gap = 2.0, recoil = 0.22, bolt_speed = 220, bolt_damage = 6, keep_away = 200, hold = 260,
	},
	charger = {
		hp = 25, speed = 120, contact_damage = 12, radius = 14, art = "tc_charger", scale = 2,
		windup = 0.55, charge_speed = 320, charge_time = 0.45, charge_gap = 2.0,
	},
	brute = { hp = 60, speed = 40, contact_damage = 15, radius = 18, art = "tc_brute", scale = 3 },
	splitter = { hp = 10, speed = 100, contact_damage = 6, radius = 12, art = "tc_splitter", scale = 2 },
	dummy = { hp = 9999, speed = 0, contact_damage = 0, radius = 16, art = "target_dummy", scale = 3, immortal = true },
	boss = {
		hp = 500, speed = 50, contact_damage = 20, radius = 32, art = "tc_boss", scale = 5,
		pattern_gap = 3.0, ring_bolts = 8, bolt_speed = 180, bolt_damage = 8,
		charge_speed = 260, charge_time = 0.7, windup = 0.6, summons = 2,
		-- below this share of its health it attacks more often and with more bolts
		rage_at = 0.5, rage_gap = 2.0, rage_bolts = 12,
		stun_rest = 4.0,
	},
}

-- hp_mul, damage_mul and speed_mul make the enemies of later rooms tougher
function M.spawn(etype, x, y, hp_mul, damage_mul, speed_mul)
	local t = M.ENEMY_TYPES[etype]
	local hp = math.floor(t.hp * (hp_mul or 1) + 0.5)
	damage_mul = damage_mul or 1
	return {
		type = etype,
		id = nil,
		x = x, y = y,
		vx = 0, vy = 0,
		hp = hp, max_hp = hp,
		speed = t.speed * (speed_mul or 1),
		contact_damage = math.floor(t.contact_damage * damage_mul + 0.5),
		bolt_damage = math.floor((t.bolt_damage or 0) * damage_mul + 0.5),
		radius = t.radius,
		immortal = t.immortal == true,
		alive = true,
		flash_timer = 0, recoil = 0,
		statuses = {},
		stun_guard = 0, stun_rest = t.stun_rest or T.STUN_REST,
		burn_timer = 0,
		wander_angle = 0, wander_timer = 0,
		shoot_timer = t.shot_gap or 0,
		charge_timer = 1.5, windup = 0, charging = false,
		charge_vx = 0, charge_vy = 0, charge_time = 0,
		pattern_timer = t.pattern_gap or 0, pattern = 0,
	}
end

local function distance(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

local function step(e, world, nx, ny)
	e.x, e.y = level.slide(world.level, e.x, e.y, nx, ny, e.radius * 0.85)
end

local function aim_charge(e, player)
	local dx, dy = player.x - e.x, player.y - e.y
	local d = math.sqrt(dx * dx + dy * dy)
	if d > 0 then e.charge_vx, e.charge_vy = dx / d, dy / d end
end

-- behaviours return true when they moved the enemy themselves this frame
local BEHAVIOURS = {}

function BEHAVIOURS.charger(e, t, world, dt, out, stunned)
	if stunned then
		e.charging = false
		e.windup = 0
	end

	if e.charging then
		e.charge_time = e.charge_time - dt
		local ox, oy = e.x, e.y
		step(e, world, e.x + e.charge_vx * t.charge_speed * dt, e.y + e.charge_vy * t.charge_speed * dt)
		if distance(ox, oy, e.x, e.y) < t.charge_speed * dt * 0.3 and e.charge_time > 0.05 then
			e.charge_time = 0
			-- its own mistake, so nothing protects it
			e.stun_guard = 0
			status.apply(e, { "stun" })
			out.sound = "en_wall_stun"
		end
		if e.charge_time <= 0 then
			e.charging = false
			e.charge_timer = t.charge_gap
		end
		return true
	end

	if e.windup > 0 then
		e.windup = e.windup - dt
		if e.windup <= 0 then
			e.windup = 0
			out.sound = "en_charge"
			aim_charge(e, world.player)
			e.charging = true
			e.charge_time = t.charge_time
		end
		return true
	end

	e.charge_timer = e.charge_timer - dt
	if e.charge_timer <= 0 and not stunned then
		e.windup = t.windup
		out.sound = "en_charge_windup"
		return true
	end
	return false
end

function BEHAVIOURS.slinger(e, t, world, dt, out, stunned, blinded)
	if stunned or blinded then return false end
	local pl = world.player
	e.shoot_timer = e.shoot_timer - dt
	if e.shoot_timer <= 0 and level.los(world.level, e.x, e.y, pl.x, pl.y, 4) then
		e.shoot_timer = t.shot_gap
		e.recoil = t.recoil
		out.sound = "en_slinger_shot"
		out[#out + 1] = { kind = "bolt", x = e.x, y = e.y, tx = pl.x, ty = pl.y, speed = t.bolt_speed, damage = e.bolt_damage }
	end
	return false
end

-- every few seconds the boss fires a ring of bolts, charges, or summons wisps.
-- It picks the line of a charge first and holds still, so there is time to step off it.
function BEHAVIOURS.boss(e, t, world, dt, out)
	if not e.enraged and e.hp <= e.max_hp * t.rage_at then
		e.enraged = true
		e.pattern_timer = math.min(e.pattern_timer, t.rage_gap)
		out[#out + 1] = { kind = "rage" }
	end

	e.pattern_timer = e.pattern_timer - dt
	if e.pattern_timer <= 0 then
		e.pattern_timer = e.enraged and t.rage_gap or t.pattern_gap
		e.pattern = e.pattern % 3 + 1
		if e.pattern == 1 then
			out.sound = "boss_ring"
			local bolts = e.enraged and t.rage_bolts or t.ring_bolts
			for k = 0, bolts - 1 do
				local a = k * 2 * math.pi / bolts
				out[#out + 1] = {
					kind = "bolt", x = e.x, y = e.y,
					tx = e.x + math.cos(a) * 100, ty = e.y + math.sin(a) * 100,
					speed = t.bolt_speed, damage = e.bolt_damage,
				}
			end
		elseif e.pattern == 2 then
			out.sound = "en_charge_windup"
			aim_charge(e, world.player)
			e.windup = t.windup
			out[#out + 1] = { kind = "warn", time = t.windup, reach = t.charge_speed * t.charge_time }
			return true
		else
			for s = 1, t.summons do
				out[#out + 1] = { kind = "summon", etype = "wisp", x = e.x + (s == 1 and -20 or 20), y = e.y }
			end
		end
	end

	if e.windup > 0 then
		e.windup = math.max(0, e.windup - dt)
		if e.windup == 0 then
			out.sound = "boss_charge"
			e.charging = true
			e.charge_time = t.charge_time
		end
		return true
	end

	if e.charging then
		e.charge_time = e.charge_time - dt
		step(e, world, e.x + e.charge_vx * t.charge_speed * dt, e.y + e.charge_vy * t.charge_speed * dt)
		if e.charge_time <= 0 then e.charging = false end
		return true
	end
	return false
end

-- toward the player; around walls by the flow field when the line is blocked;
-- ranged enemies back off when close and hold at mid range
local function heading(e, t, world)
	local pl = world.player
	local dx, dy = pl.x - e.x, pl.y - e.y
	local d = math.sqrt(dx * dx + dy * dy)
	if d > 0 then dx, dy = dx / d, dy / d end

	local sees = d <= 30 or level.los(world.level, e.x, e.y, pl.x, pl.y, e.radius * 0.8)
	if not sees then
		local fx, fy = level.flow_dir(world.level, e.x, e.y)
		if fx then dx, dy = fx, fy end
	end

	if t.keep_away and sees then
		if d < t.keep_away then dx, dy = -dx, -dy
		elseif d < t.hold then dx, dy = 0, 0 end
	end
	return dx, dy
end

-- world is { player, level, hidden }; returns requests for the system:
-- { kind = "bolt", ... }, { kind = "summon", ... }, { kind = "warn", ... } and { kind = "rage" }
function M.update(e, world, dt)
	local t = M.ENEMY_TYPES[e.type]
	local out = {}
	local stunned = status.has(e, "stun")
	local rooted = status.has(e, "root")
	local blinded = world.hidden or status.has(e, "blind")

	local behave = BEHAVIOURS[e.type]
	local moved = behave and behave(e, t, world, dt, out, stunned, blinded)

	if not moved and not stunned and not rooted and e.speed > 0 then
		local speed = e.speed
		if status.has(e, "slow") then speed = speed * data.STATUSES.slow.speed_mul end

		local dx, dy
		if blinded then
			e.wander_timer = e.wander_timer - dt
			if e.wander_timer <= 0 then
				e.wander_angle = math.random() * 2 * math.pi
				e.wander_timer = 1
			end
			dx, dy = math.cos(e.wander_angle), math.sin(e.wander_angle)
		else
			dx, dy = heading(e, t, world)
		end
		step(e, world, e.x + dx * speed * dt, e.y + dy * speed * dt)
	end

	step(e, world, e.x + e.vx * dt, e.y + e.vy * dt)
	local keep = math.max(0, 1 - dt * T.KNOCKBACK_DECAY)
	e.vx, e.vy = e.vx * keep, e.vy * keep
	return out
end

function M.is_touching(enemy, player_x, player_y, player_radius)
	return distance(enemy.x, enemy.y, player_x, player_y) < enemy.radius + player_radius
end

return M
