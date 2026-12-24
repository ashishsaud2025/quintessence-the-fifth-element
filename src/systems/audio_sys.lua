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

local function hold(id, wanted, gain)
	if not wanted then sfx.stop(id)
	elseif not sfx.is_playing(id) then sfx.play(id, { gain = gain }) end
end

-- the looping effects follow the game; the music plays on through a pause
local function loops(self)
	local pl = self.player
	local playing = self.state == "playing"
	hold("pl_lowhp", playing and pl.hp > 0 and pl.hp < pl.max_hp * 0.3, 0.5)
	hold("ui_cauldron_loop", self.state == "cauldron", 0.45)
	sfx.loop_set("pool", playing and count(self, "puddle") or 0)
	sfx.loop_set("orbit", playing and count(self, "orbit") or 0)
end

-- call once the state is "paused": update does not run again until the game goes on
function M.pause(self)
	loops(self)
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

	loops(self)
end

return M
