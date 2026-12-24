local M = {}
M.mobile = sys.get_sys_info().system_name == "Android"
M.buttons = {
	{ label="Spell 1", x=336, y=57, w=136, h=78, action="skill_1" },
	{ label="Spell 2", x=480, y=57, w=136, h=78, action="skill_2" },
	{ label="Dash", x=624, y=57, w=136, h=78, action="dash" },
	{ label="Use", x=845, y=57, w=110, h=60, action="interact" },
	{ label="Pause", x=910, y=600, w=80, h=46, action="pause" },
}

function M.screen(x, y)
	local w, h = window.get_size()
	if w <= 0 or h <= 0 then return x, y end
	local scale = math.min(w / 960, h / 640)
	return (x*w/960 - (w-960*scale)/2)/scale, (y*h/640 - (h-640*scale)/2)/scale
end

-- Convert artboard coordinates to the world viewport used by the render script.
function M.world(x, y)
	x, y = M.screen(x, y)
	local scale = 472 / 640
	return (x - (960 - 960 * scale) / 2) / scale, (y - 84) / scale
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
			self.aim.x, self.aim.y = M.world(t.x, t.y)
			self.keys.fire = not t.released
			if t.released then self.pointer = nil end
		end
	end
end

return M
