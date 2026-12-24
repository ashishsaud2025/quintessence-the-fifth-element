-- The interface tokens. design-system/MASTER.md explains them; change both together.
local function rgb(hex, alpha)
	return vmath.vector4(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
		tonumber(hex:sub(5, 6), 16) / 255, alpha or 1)
end

local M = {}

M.color = {
	ink = rgb("0f0b1f"), surface = rgb("1a1333"), raised = rgb("2a2050"),
	rim = rgb("6f5bb0"), bronze = rgb("8a5a1f"),
	ivory = rgb("f4ecd8"), muted = rgb("bdb2d6"), gold = rgb("f2c14e"),
	red = rgb("ff8a7a"), health = rgb("b82f40"), health_low = rgb("e0485a"), lost = rgb("f4ecd8"),
	white = rgb("ffffff"),
	-- multiplied with the frame, so the art carries the hue
	pressed = rgb("b0a4c8"), disabled = rgb("8c86a0", 0.55),
}

M.element = { fire = rgb("ff6a3d"), water = rgb("5b9dff"), wind = rgb("d6f0e6"), earth = rgb("d39a4a") }

-- text sizes in artboard pixels
M.size = { caption = 16, label = 18, body = 21, title = 24, heading = 48, hero = 64 }

-- seconds; leaving is always quicker than arriving
M.time = { press = 0.18, hover = 0.10, enter = 0.22, exit = 0.12, stagger = 0.05, bar = 0.35 }
if sys.get_config_int("quintessence.reduced_motion", 0) == 1 then
	for name in pairs(M.time) do M.time[name] = 0 end
end
M.moving = M.time.enter > 0

return M
