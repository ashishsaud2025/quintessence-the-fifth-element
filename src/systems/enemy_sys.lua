local combat = require "src.game.combat"
local fx_sys = require "src.systems.fx_sys"
local sfx = require "src.core.sfx"
local enemies = require "src.game.enemies"
local level = require "src.game.level"
local status = require "src.game.status"
local spawn = require "src.systems.spawn"
local camera = require "src.view.camera"
local visuals = require "src.view.visuals"

local M = {}

local DEATH_SOUNDS = { splitter = "en_splitter_pop", boss = "boss_die" }

local function apply_request(self, e, r)
	if r.kind == "bolt" then
		local b = combat.new_enemy_bolt(r.x, r.y, r.tx, r.ty, r.speed, r.damage)
		visuals.make_enemy_bolt(b)
		table.insert(self.enemy_bolts, b)
	elseif r.kind == "summon" then
		sfx.play("boss_summon", { x = r.x })
		spawn.enemy(self, r.etype, r.x, r.y)
	elseif r.kind == "warn" then
		fx_sys.charge_warning(self, e, r.reach, r.time)
	elseif r.kind == "rage" then
		sfx.play("boss_roar", { x = e.x })
		fx_sys.rage(self, e.x, e.y)
	end
end

-- the guardian takes its wisps and its bolts with it, and lies where it fell to speak
local function boss_falls(self, boss)
	for _, e in ipairs(self.enemies) do e.alive = false end
	for _, b in ipairs(self.enemy_bolts) do visuals.remove_bolt(b) end
	self.enemy_bolts = {}
	self.room.fallen = { x = boss.x, y = boss.y, id = visuals.make_fallen(boss.x, boss.y) }
	camera.shake(10)
end

function M.update(self, dt)
	local pl = self.player
	local lv = self.room.level
	level.update_flow(lv, pl.x, pl.y)
	local world = { player = pl, level = lv, hidden = status.has(pl, "hide_self") }

	for i = #self.enemies, 1, -1 do
		local e = self.enemies[i]
		if e.alive then
			local requests = enemies.update(e, world, dt)
			if requests.sound then sfx.play(requests.sound, { x = e.x }) end
			for _, r in ipairs(requests) do
				apply_request(self, e, r)
			end
			e.flash_timer = math.max(0, e.flash_timer - dt)
			e.recoil = math.max(0, e.recoil - dt)
			visuals.sync_enemy(e, enemies.ENEMY_TYPES[e.type], pl, dt)
		else
			if e.type == "splitter" then
				spawn.enemy(self, "wisp", e.x - 8, e.y)
				spawn.enemy(self, "wisp", e.x + 8, e.y)
			end
			if e.type == "boss" then boss_falls(self, e) end
			if e.type == "brute" then camera.shake(4) end
			sfx.play(DEATH_SOUNDS[e.type] or "en_die", { x = e.x })
			fx_sys.kill(self, e.x, e.y)
			visuals.remove(e.id)
			table.remove(self.enemies, i)
		end
	end
end

return M
