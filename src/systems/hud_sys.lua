local data = require "src.core.data"
local rooms = require "src.game.rooms"
local T = data.TUNING

local M = {}

local function room_text(room)
	if room.def.altar then return room.def.name end
	if rooms.is_boss(room.number) then return "Boss: " .. room.def.name end
	return string.format("Room %d / %d: %s", room.number, T.ROOM_COUNT, room.def.name)
end

-- one flat message per frame; the gui script only redraws what changed
function M.update(self)
	local pl = self.player
	local room = self.room

	local boss_hp, boss_max = 0, 0
	for _, e in ipairs(self.enemies) do
		if e.type == "boss" and e.alive then boss_hp, boss_max = e.hp, e.max_hp end
	end

	local banner = ""
	if self.state == "dead" then banner = "YOU DIED" elseif self.state == "won" then banner = "VICTORY" end

	local m = {
		hp = pl.hp, max_hp = pl.max_hp,
		banner = banner,
		dash_cd = pl.dash.cd, dash_cdmax = T.DASH_COOLDOWN,
		room_text = room_text(room),
		exit_open = room.exit_open,
		boss_hp = boss_hp, boss_max = boss_max,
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
