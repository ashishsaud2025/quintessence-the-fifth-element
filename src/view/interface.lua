local data = require "src.core.data"

local function rgb(hex)
	return vmath.vector4(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
		tonumber(hex:sub(5, 6), 16) / 255, 1)
end

local ink, panel = rgb("2b2a47"), rgb("3a3960")
local ivory, muted, gold = rgb("faf7ff"), rgb("cbc6e6"), rgb("d8cbff")
local brass, inset, red = rgb("8a86bd"), rgb("4c4a78"), rgb("ff9db4")
local colors = { fire = rgb("ff7a4d"), water = rgb("6aabff"), wind = rgb("d6f0e6"), earth = rgb("e0a850") }
-- deeper than red, so the number on the bar reads
local health = rgb("c2416b")
local white = rgb("ffffff")
local function title_case(s) return s:sub(1, 1):upper() .. s:sub(2) end

-- Coordinates follow the reference's 960 x 640 artboard, measured from its top edge.
local function box(self, x, y, w, h, color)
	local node = gui.new_box_node(vmath.vector3(x, 640 - y, 0), vmath.vector3(w, h, 0))
	gui.set_parent(node, self.root)
	gui.set_color(node, color)
	return node
end

-- How many artboard pixels each pixel of the typeface takes for a text of about this size. Only
-- whole steps are crisp; the smallest is one and a half, which is whole on a high-density screen.
local function text_step(size)
	return math.max(1.5, math.floor(size / 11.25 + 0.5))
end

-- the font is baked at four texels to a pixel of the typeface
local TEXELS = 4

local function text_width(text, size)
	return resource.get_text_metrics(gui.get_font_resource("pixel"), text).width * text_step(size) / TEXELS
end

-- how high a text of this size becomes when it is broken at a width
local function wrapped_height(text, size, width)
	local scale = text_step(size) / TEXELS
	local options = { width = width / scale, line_break = true }
	return resource.get_text_metrics(gui.get_font_resource("pixel"), text, options).height * scale
end

local function wrap(node, width)
	gui.set_line_break(node, true)
	gui.set_size(node, vmath.vector3(width / gui.get_scale(node).x, 0, 0))
end

local function label(self, x, y, text, size, color, pivot)
	local node = gui.new_text_node(vmath.vector3(x, 640 - y, 0), text)
	gui.set_parent(node, self.root)
	gui.set_font(node, "pixel")
	local scale = text_step(size) / TEXELS
	gui.set_scale(node, vmath.vector3(scale, scale, 1))
	gui.set_color(node, color or ivory)
	gui.set_pivot(node, pivot or gui.PIVOT_CENTER)
	return node
end

local function frame(self, x, y, w, h, double)
	local node = box(self, x, y, w, h, brass)
	box(self, x, y, w - 2, h - 2, panel)
	if double then
		box(self, x, y, w - 10, h - 10, inset)
		box(self, x, y, w - 12, h - 12, panel)
	end
	return node
end

local function icon(self, x, y, w, h, id, color)
	local node = box(self, x, y, w, h, color or ivory)
	gui.set_texture(node, "symbols")
	gui.play_flipbook(node, hash(id))
	return node
end

local function seal(self, x, y, size, id)
	local color = colors[id] or gold
	for i = 0, 1 do
		local diameter = size - 2 * i
		local n = gui.new_pie_node(vmath.vector3(x, 640 - y, 0), vmath.vector3(diameter, diameter, 0))
		gui.set_parent(n, self.root)
		gui.set_perimeter_vertices(n, 64)
		gui.set_color(n, i == 0 and color or ink)
	end
	if colors[id] then
		icon(self, x, y, size / 2, size / 2, id, color)
	elseif data.RELICS[id] then
		icon(self, x, y, 48, 48, "relic_" .. id, color)
	else
		icon(self, x, y, 48, 48, "mark_" .. id .. "_a", gold)
		icon(self, x, y, 48, 48, "mark_" .. id .. "_b", ivory)
	end
end

local function control(self, node, command, key)
	self.controls[#self.controls + 1] = { node = node, command = command, key = key and hash(key) }
end

local function button(self, x, y, w, text, command, key, primary)
	local node = frame(self, x, y, w, 48)
	if primary then box(self, x, y, w - 2, 46, gold) end
	label(self, x, y, text, 22, primary and ink or ivory)
	control(self, node, command, key)
end

local function background(self)
	box(self, 480, 320, 960, 640, ink)
	box(self, 480, 9, 928, 2, brass)
	box(self, 480, 631, 928, 2, brass)
end

return {
	box=box, label=label, text_width=text_width, wrapped_height=wrapped_height, wrap=wrap, frame=frame, icon=icon, seal=seal, control=control,
	button=button, background=background, title_case=title_case, colors=colors,
	ink=ink, panel=panel, brass=brass, ivory=ivory, muted=muted, gold=gold, inset=inset, red=red, health=health, white=white,
}
