-- src/game/enemies.lua
-- Pure logic: no go.* or factory.* here.
--
-- Enemy fields (the contract every other file relies on):
--   type, id, x, y, hp, max_hp, speed, contact_damage, radius, alive, flash_timer
local M = {}

-- Shared per-type data: the same for every wisp ever made.
M.ENEMY_TYPES = {
	wisp = { hp = 20, speed = 90, contact_damage = 8, radius = 12, art = "tc_wisp", scale = 2 },
}

-- Runs ONCE per enemy: where does it start, and what is it.
function M.spawn(etype, arena_w, arena_h)
	local t = M.ENEMY_TYPES[etype]
	local edge = math.random(4)			-- 1 top, 2 right, 3 bottom, 4 left
	local x, y
	if edge == 1 then x = math.random(0, arena_w); y = arena_h
	elseif edge == 2 then x = arena_w; y = math.random(0, arena_h)
	elseif edge == 3 then x = math.random(0, arena_w); y = 0
	else x = 0; y = math.random(0, arena_h) end

	return {
		type = etype,
		id = nil,						-- the game script fills this in
		x = x, y = y,
		hp = t.hp, max_hp = t.hp,
		speed = t.speed,
		contact_damage = t.contact_damage,
		radius = t.radius,
		alive = true,
		flash_timer = 0,
	}
end

-- Runs EVERY FRAME: step toward the player.
function M.update_wisp(enemy, player_x, player_y, dt)
	local dx = player_x - enemy.x
	local dy = player_y - enemy.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist > 0 then
		enemy.x = enemy.x + dx / dist * enemy.speed * dt
		enemy.y = enemy.y + dy / dist * enemy.speed * dt
	end
end

-- Circle vs circle. (Used from Stage 5.)
function M.is_touching(enemy, player_x, player_y, player_radius)
	local dx = enemy.x - player_x
	local dy = enemy.y - player_y
	return math.sqrt(dx * dx + dy * dy) < enemy.radius + player_radius
end

return M