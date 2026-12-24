local combat = require "src.game.combat"
local fx_sys = require "src.systems.fx_sys"
local sfx = require "src.core.sfx"
local enemies = require "src.game.enemies"
local level = require "src.game.level"
local status = require "src.game.status"
local spawn = require "src.systems.spawn"
local visuals = require "src.view.visuals"

local M = {}

local DEATH_SOUNDS = { splitter = "en_splitter_pop", boss = "boss_die" }

local function apply_request(self, r)
	if r.kind == "bolt" then
		local b = combat.new_enemy_bolt(r.x, r.y, r.tx, r.ty, r.speed, r.damage)
		visuals.make_enemy_bolt(b)
		table.insert(self.enemy_bolts, b)
	elseif r.kind == "summon" then
		sfx.play("boss_summon", { x = r.x })
		spawn.enemy(self, r.etype, r.x, r.y)
	end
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
				apply_request(self, r)
			end
			e.flash_timer = math.max(0, e.flash_timer - dt)
			e.recoil = math.max(0, e.recoil - dt)
			visuals.sync_enemy(e, enemies.ENEMY_TYPES[e.type], pl, dt)
		else
			if e.type == "splitter" then
				spawn.enemy(self, "wisp", e.x - 8, e.y)
				spawn.enemy(self, "wisp", e.x + 8, e.y)
			end
			sfx.play(DEATH_SOUNDS[e.type] or "en_die", { x = e.x })
			fx_sys.kill(self, e.x, e.y)
			visuals.remove(e.id)
			table.remove(self.enemies, i)
		end
	end
end

return M
