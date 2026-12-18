local music = require "src.core.music"
local rooms = require "src.game.rooms"
local sfx = require "src.core.sfx"

local M = {}

local MUSIC_STATE = { dead = "DEAD", won = "WIN", reward = "REWARD", cauldron = "CAULDRON" }
local BUSY_ENEMIES = 6

local function count(self, kind)
	local n = 0
	for _, fx in ipairs(self.effects) do
		if fx.kind == kind and not fx.patch then n = n + 1 end
	end
	return n
end

local function fighting(self)
	local n = #self.room.queue
	for _, e in ipairs(self.enemies) do
		if e.alive and not e.immortal then n = n + 1 end
	end
	return n
end

function M.reset()
	sfx.reset()
	music.reset()
end

function M.update(self, dt)
	sfx.update(dt)
	local playing = self.state == "playing"

	if playing then
		if self.room.number == 0 then
			music.set_state("CAULDRON")
		elseif rooms.is_boss(self.room.number) then
			music.set_state("BOSS")
		else
			music.set_state("ROOM")
			music.set_intensity(math.min(1, fighting(self) / BUSY_ENEMIES))
		end
	else
		music.set_state(MUSIC_STATE[self.state])
	end
	music.update(dt)

	local pl = self.player
	if playing and pl.hp > 0 and pl.hp < pl.max_hp * 0.3 then
		if not sfx.is_playing("pl_lowhp") then sfx.play("pl_lowhp", { gain = 0.5 }) end
	elseif sfx.is_playing("pl_lowhp") then
		sfx.stop("pl_lowhp")
	end

	sfx.loop_set("pool", playing and count(self, "puddle") or 0)
	sfx.loop_set("orbit", playing and count(self, "orbit") or 0)
end

return M
