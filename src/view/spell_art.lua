-- Which archived animation each spell uses.
-- ANIMS    : atlas animation -> frames, seconds for one play-through, size of a frame in pixels
-- FAM      : effect family -> size, and the direction the art points (radians) when it has one
-- COMPOUND : compound -> the family each shape uses, plus the smoke tint of the vapour compounds
local M = {}

M.ANIMS = {
	["fxa_cast13_earth"] = { n = 8, dur = 0.400, size = 66 },
	["fxa_cast13_fire"] = { n = 8, dur = 0.400, size = 66 },
	["fxa_cast13_water"] = { n = 8, dur = 0.400, size = 66 },
	["fxa_cast13_wind"] = { n = 8, dur = 0.400, size = 66 },
	["fxa_headflame_earth"] = { n = 8, dur = 0.667, size = 48 },
	["fxa_headflame_fire"] = { n = 8, dur = 0.667, size = 48 },
	["fxa_headflame_water"] = { n = 8, dur = 0.667, size = 48 },
	["fxa_headflame_wind"] = { n = 8, dur = 0.667, size = 48 },
	["fxa_hit1031_earth"] = { n = 9, dur = 0.375, size = 50 },
	["fxa_hit1033_earth"] = { n = 9, dur = 0.375, size = 56 },
	["fxa_hit1033_fire"] = { n = 9, dur = 0.375, size = 56 },
	["fxa_hit230_fire"] = { n = 5, dur = 0.385, size = 44 },
	["fxa_hit232_water"] = { n = 9, dur = 0.375, size = 46 },
	["fxa_hit232_wind"] = { n = 9, dur = 0.375, size = 46 },
	["fxa_hit273_water"] = { n = 8, dur = 0.381, size = 32 },
	["fxa_hit293_fire"] = { n = 9, dur = 0.375, size = 66 },
	["fxa_hit293_water"] = { n = 9, dur = 0.375, size = 66 },
	["fxa_hit314_wind"] = { n = 9, dur = 0.375, size = 40 },
	["fxa_hit324_earth"] = { n = 8, dur = 0.381, size = 66 },
	["fxa_hit324_wind"] = { n = 8, dur = 0.381, size = 66 },
	["fxa_hit63_fire"] = { n = 7, dur = 0.389, size = 64 },
	["fxa_hit63_wind"] = { n = 7, dur = 0.389, size = 64 },
	["fxa_hit702_earth"] = { n = 9, dur = 0.375, size = 64 },
	["fxa_hit702_water"] = { n = 9, dur = 0.375, size = 64 },
	["fxa_nova1032_earth"] = { n = 10, dur = 0.588, size = 60 },
	["fxa_nova1114_water"] = { n = 7, dur = 0.583, size = 60 },
	["fxa_nova115_earth"] = { n = 10, dur = 0.588, size = 64 },
	["fxa_nova115_wind"] = { n = 10, dur = 0.588, size = 64 },
	["fxa_nova125_fire"] = { n = 10, dur = 0.588, size = 66 },
	["fxa_nova125_wind"] = { n = 10, dur = 0.588, size = 66 },
	["fxa_nova135_earth"] = { n = 10, dur = 0.588, size = 66 },
	["fxa_nova135_fire"] = { n = 10, dur = 0.588, size = 66 },
	["fxa_nova3_wind"] = { n = 10, dur = 0.588, size = 56 },
	["fxa_nova71_earth"] = { n = 10, dur = 0.588, size = 66 },
	["fxa_nova71_water"] = { n = 10, dur = 0.588, size = 66 },
	["fxa_nova766_fire"] = { n = 8, dur = 0.615, size = 50 },
	["fxa_nova77_water"] = { n = 10, dur = 0.588, size = 52 },
	["fxa_nova77_wind"] = { n = 10, dur = 0.588, size = 52 },
	["fxa_nova835_fire"] = { n = 10, dur = 0.588, size = 52 },
	["fxa_nova835_water"] = { n = 10, dur = 0.588, size = 52 },
	["fxa_orbflame_earth"] = { n = 8, dur = 0.667, size = 32 },
	["fxa_orbflame_fire"] = { n = 8, dur = 0.667, size = 32 },
	["fxa_orbflame_water"] = { n = 8, dur = 0.667, size = 32 },
	["fxa_orbflame_wind"] = { n = 8, dur = 0.667, size = 32 },
	["fxa_pool1054_earth"] = { n = 10, dur = 0.909, size = 50 },
	["fxa_pool1054_water"] = { n = 10, dur = 0.909, size = 50 },
	["fxa_pool16_fire"] = { n = 10, dur = 0.909, size = 66 },
	["fxa_pool16_wind"] = { n = 10, dur = 0.909, size = 66 },
	["fxa_pool176_wind"] = { n = 10, dur = 0.909, size = 62 },
	["fxa_pool185_fire"] = { n = 10, dur = 0.909, size = 66 },
	["fxa_pool185_water"] = { n = 10, dur = 0.909, size = 66 },
	["fxa_pool186_fire"] = { n = 10, dur = 0.909, size = 52 },
	["fxa_pool26_water"] = { n = 10, dur = 0.909, size = 56 },
	["fxa_pool26_wind"] = { n = 10, dur = 0.909, size = 56 },
	["fxa_pool3_earth"] = { n = 10, dur = 0.909, size = 56 },
	["fxa_pool3_wind"] = { n = 10, dur = 0.909, size = 56 },
	["fxa_pool674_earth"] = { n = 10, dur = 0.909, size = 66 },
	["fxa_pool674_fire"] = { n = 10, dur = 0.909, size = 66 },
	["fxa_pool703_earth"] = { n = 10, dur = 0.909, size = 56 },
	["fxa_pool712_water"] = { n = 10, dur = 0.909, size = 54 },
	["fxa_puff273_earth"] = { n = 8, dur = 0.444, size = 32 },
	["fxa_puff273_fire"] = { n = 8, dur = 0.444, size = 32 },
	["fxa_puff273_water"] = { n = 8, dur = 0.444, size = 32 },
	["fxa_puff273_wind"] = { n = 8, dur = 0.444, size = 32 },
	["fxa_smoke_a"] = { n = 10, dur = 0.714, size = 54 },
	["fxa_smoke_b"] = { n = 10, dur = 0.714, size = 56 },
	["fxa_spray1012_fire"] = { n = 9, dur = 0.500, size = 50 },
	["fxa_spray1013_wind"] = { n = 9, dur = 0.500, size = 64 },
	["fxa_spray1101_fire"] = { n = 7, dur = 0.500, size = 48 },
	["fxa_spray1101_water"] = { n = 7, dur = 0.500, size = 48 },
	["fxa_spray114_earth"] = { n = 9, dur = 0.500, size = 40 },
	["fxa_spray114_water"] = { n = 9, dur = 0.500, size = 40 },
	["fxa_spray123_fire"] = { n = 9, dur = 0.500, size = 64 },
	["fxa_spray123_wind"] = { n = 9, dur = 0.500, size = 64 },
	["fxa_spray124_earth"] = { n = 9, dur = 0.500, size = 46 },
	["fxa_spray126_earth"] = { n = 9, dur = 0.500, size = 58 },
	["fxa_spray126_fire"] = { n = 9, dur = 0.500, size = 58 },
	["fxa_spray233_water"] = { n = 9, dur = 0.500, size = 42 },
	["fxa_spray233_wind"] = { n = 9, dur = 0.500, size = 42 },
	["fxa_spray6_water"] = { n = 9, dur = 0.500, size = 50 },
	["fxa_spray76_earth"] = { n = 9, dur = 0.500, size = 58 },
	["fxa_spray76_wind"] = { n = 9, dur = 0.500, size = 58 },
}

M.FAM = {
	["cast13"] = { size = 66, face = nil },
	["headflame"] = { size = 48, face = 1.5708 },
	["hit1031"] = { size = 50, face = nil },
	["hit1033"] = { size = 56, face = 1.2953 },
	["hit230"] = { size = 44, face = nil },
	["hit232"] = { size = 46, face = nil },
	["hit273"] = { size = 32, face = nil },
	["hit293"] = { size = 66, face = -0.1132 },
	["hit314"] = { size = 40, face = nil },
	["hit324"] = { size = 66, face = nil },
	["hit63"] = { size = 64, face = nil },
	["hit702"] = { size = 64, face = -2.2510 },
	["nova1032"] = { size = 60, face = nil },
	["nova1114"] = { size = 60, face = 1.7742 },
	["nova115"] = { size = 64, face = nil },
	["nova125"] = { size = 66, face = nil },
	["nova135"] = { size = 66, face = nil },
	["nova3"] = { size = 56, face = nil },
	["nova71"] = { size = 66, face = nil },
	["nova766"] = { size = 50, face = nil },
	["nova77"] = { size = 52, face = nil },
	["nova835"] = { size = 52, face = nil },
	["orbflame"] = { size = 32, face = 1.5708 },
	["pool1054"] = { size = 50, face = nil },
	["pool16"] = { size = 66, face = nil },
	["pool176"] = { size = 62, face = nil },
	["pool185"] = { size = 66, face = nil },
	["pool186"] = { size = 52, face = nil },
	["pool26"] = { size = 56, face = nil },
	["pool3"] = { size = 56, face = nil },
	["pool674"] = { size = 66, face = nil },
	["pool703"] = { size = 56, face = nil },
	["pool712"] = { size = 54, face = nil },
	["puff273"] = { size = 32, face = nil },
	["smoke_a"] = { size = 54, face = nil },
	["smoke_b"] = { size = 56, face = nil },
	["spray1012"] = { size = 50, face = -2.4416 },
	["spray1013"] = { size = 64, face = -2.7791 },
	["spray1101"] = { size = 48, face = nil },
	["spray114"] = { size = 40, face = -2.2709 },
	["spray123"] = { size = 64, face = 2.0385 },
	["spray124"] = { size = 46, face = nil },
	["spray126"] = { size = 58, face = -2.2344 },
	["spray233"] = { size = 42, face = 0.1356 },
	["spray6"] = { size = 50, face = 0.0043 },
	["spray76"] = { size = 58, face = 0.1382 },
}

M.COMPOUND = {
	["Inferno"] = { hit = "hit230", pool = "pool186", spray = "spray1012", nova = "nova766", smoke = nil },
	["Tide"] = { hit = "hit273", pool = "pool712", spray = "spray6", nova = "nova1114", smoke = nil },
	["Gale"] = { hit = "hit314", pool = "pool176", spray = "spray1013", nova = "nova3", smoke = nil },
	["Quake"] = { hit = "hit1031", pool = "pool703", spray = "spray124", nova = "nova1032", smoke = nil },
	["Steam"] = { hit = "hit293", pool = "pool185", spray = "spray1101", nova = "nova835", smoke = { 0.92, 0.92, 0.97 } },
	["Ember"] = { hit = "hit63", pool = "pool16", spray = "spray123", nova = "nova125", smoke = nil },
	["Magma"] = { hit = "hit1033", pool = "pool674", spray = "spray126", nova = "nova135", smoke = nil },
	["Mist"] = { hit = "hit232", pool = "pool26", spray = "spray233", nova = "nova77", smoke = { 0.72, 0.88, 1.00 } },
	["Mud"] = { hit = "hit702", pool = "pool1054", spray = "spray114", nova = "nova71", smoke = { 0.46, 0.34, 0.22 } },
	["Dust"] = { hit = "hit324", pool = "pool3", spray = "spray76", nova = "nova115", smoke = { 0.82, 0.70, 0.46 } },
}

M.CAST = "cast13"
M.PUFF = "puff273"

-- Stills for the first element's trail and rising motes, and the second element's hit and nova spokes.
M.ELEMENT = {
	fire  = { trail = "fx_flame",  hit = "fx_scorch", rise = "fx_flame",  spoke = "fx_spark" },
	water = { trail = "fx_drop",   hit = "fx_splash", rise = "fx_bubble", spoke = "fx_drop" },
	wind  = { trail = "fx_streak", hit = "fx_swirl",  rise = "fx_swirl",  spoke = "fx_streak" },
	earth = { trail = "fx_debris", hit = "fx_scorch", rise = "fx_debris", spoke = "fx_debris" },
}

local WHITE = { r = 1, g = 1, b = 1 }
-- the earth flame is the yellow one, tinted brown
local FLAME_TINT = { earth = { r = 0.95, g = 0.66, b = 0.38 } }

function M.flame_tint(element)
	return FLAME_TINT[element] or WHITE
end

-- the atlas animation of a family in an element's colours, and the size of its frames
function M.anim(family, element)
	local name = "fxa_" .. family .. (element and "_" .. element or "")
	return name, M.ANIMS[name]
end

function M.still(element, role)
	return M.ELEMENT[element][role]
end

-- streaks are drawn diagonally, so they turn to follow the way they fly
function M.heading(art, angle)
	return art == "fx_streak" and angle - math.pi / 4 or nil
end

-- every compound must have art for each shape in both of its elements
function M.missing(compounds)
	local list = {}
	for key, compound in pairs(compounds) do
		local style = M.COMPOUND[compound.name]
		for element in key:gmatch("%a+") do
			for _, shape in ipairs({ "hit", "pool", "spray", "nova" }) do
				if not style or not M.ANIMS["fxa_" .. style[shape] .. "_" .. element] then
					list[#list + 1] = compound.name .. " " .. shape .. " " .. element
				end
			end
		end
	end
	return list
end

return M
