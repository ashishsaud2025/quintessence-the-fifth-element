local player = require "src.game.player"

local M = {}

function M.update(self, dt)
	local pl = self.player
	player.update(pl, dt)

	if self.dash_request then
		self.dash_request = nil
		local dx = (self.keys.right and 1 or 0) - (self.keys.left and 1 or 0)
		local dy = (self.keys.up and 1 or 0) - (self.keys.down and 1 or 0)
		if dx == 0 and dy == 0 then
			dx, dy = self.aim.x - pl.x, self.aim.y - pl.y
		end
		player.start_dash(pl, dx, dy)
	end

	player.move(pl, self.keys, dt, self.room.level)
end

return M
