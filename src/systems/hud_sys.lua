local data = require "src.core.data"

local M = {}

-- one flat message per frame; the gui script only redraws what changed
function M.update(self)
	local pl = self.player
	local m = {
		hp = pl.hp, max_hp = pl.max_hp,
		dead = self.state == "dead",
		dash_cd = pl.dash.cd, dash_cdmax = data.TUNING.DASH_COOLDOWN,
	}
	for i, slot in ipairs(self.slots) do
		local skill = slot.skill
		m["name" .. i] = skill.compound .. " " .. skill.shape
		m["quirk" .. i] = skill.quirk
		m["r" .. i], m["g" .. i], m["b" .. i] = skill.color.r, skill.color.g, skill.color.b
		m["cd" .. i] = slot.cd
		m["cdmax" .. i] = skill.cooldown
	end
	msg.post("/hud#gui", "state", m)
end

return M
