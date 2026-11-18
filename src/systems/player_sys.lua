-- src/systems/player_sys.lua
local player = require "src.game.player"

local M = {}

function M.update(self, dt)
	player.update(self.player, dt)
	player.move(self.player, self.keys, dt)
end

return M