local M = {}
M.mobile = sys.get_sys_info().system_name == "Android"
-- along the wall in the bottom right corner, clear of the entry door in the middle.
-- The HUD draws the first three as its spell and dash slots.
M.buttons = {
	{ label="Spell 1", x=634, y=32, w=88, h=56, action="skill_1" },
	{ label="Spell 2", x=726, y=32, w=88, h=56, action="skill_2" },
	{ label="Dash", x=818, y=32, w=88, h=56, action="dash" },
	{ label="Use", x=910, y=32, w=88, h=56, action="interact" },
	{ label="Pause", x=916, y=614, w=76, h=44, action="pause" },
}

-- Window coordinates to the 960x640 artboard, which the room and the HUD share.
function M.screen(x, y)
	local w, h = window.get_size()
	if w <= 0 or h <= 0 then return x, y end
	local scale = math.min(w / 960, h / 640)
	return (x*w/960 - (w-960*scale)/2)/scale, (y*h/640 - (h-640*scale)/2)/scale
end

local function button(x, y)
	for _, b in ipairs(M.buttons) do
		if math.abs(x-b.x) <= b.w/2 and math.abs(y-b.y) <= b.h/2 then return b.action end
	end
end

function M.handle(self, touches, interact, pause)
	for _, t in ipairs(touches) do
		local x, y = M.screen(t.x, t.y)
		if t.pressed then
			local action = button(x, y)
			if action == "pause" then pause(self); return
			elseif action == "interact" then interact(self); return
			elseif action == "dash" then self.dash_request = true
			elseif action then self.cast_request = action == "skill_1" and 1 or 2
			elseif x >= 0 and x < 480 and not self.stick then self.stick = {id=t.id,x=x,y=y}
			elseif x >= 480 and x <= 960 and not self.pointer then self.pointer = t.id end
		end
		if self.stick and self.stick.id == t.id then
			local dx, dy = x-self.stick.x, y-self.stick.y
			self.keys.left, self.keys.right = not t.released and dx < -10, not t.released and dx > 10
			self.keys.down, self.keys.up = not t.released and dy < -10, not t.released and dy > 10
			if t.released then self.stick = nil end
		elseif self.pointer == t.id then
			self.cursor = { x = x, y = y }
			self.keys.fire = not t.released
			if t.released then self.pointer = nil end
		end
	end
end

return M
