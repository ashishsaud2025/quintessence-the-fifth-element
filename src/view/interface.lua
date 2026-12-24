local data = require "src.core.data"

local function rgb(hex)
	return vmath.vector4(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
		tonumber(hex:sub(5, 6), 16) / 255, 1)
end

local ink, panel = rgb("120b26"), rgb("231645")
local ivory, muted, gold = rgb("f6efff"), rgb("c3b4e3"), rgb("f2c862")
local brass, inset, red = rgb("7a5bd0"), rgb("3a2670"), rgb("e4567d")
local colors = { fire = rgb("ff6a3d"), water = rgb("5b9dff"), wind = rgb("d6f0e6"), earth = rgb("d39a4a") }
local white = rgb("ffffff")
local function title_case(s) return s:sub(1, 1):upper() .. s:sub(2) end

-- Coordinates follow the reference's 960 x 640 artboard, measured from its top edge.
local function box(self, x, y, w, h, color)
	local node = gui.new_box_node(vmath.vector3(x, 640 - y, 0), vmath.vector3(w, h, 0))
	gui.set_parent(node, self.root)
	gui.set_color(node, color)
	return node
end

local function label(self, x, y, text, size, color, display, pivot)
	local node = gui.new_text_node(vmath.vector3(x, 640 - y, 0), text)
	gui.set_parent(node, self.root)
	gui.set_font(node, display and "display" or "body")
	local scale = size / (display and 80 or 32)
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
	else
		label(self, x, y, data.SHAPES[id] and data.SHAPES[id].name or "*", size / 3, gold, true)
	end
end

local function control(self, node, command, key)
	self.controls[#self.controls + 1] = { node = node, command = command, key = key and hash(key) }
end

local function button(self, x, y, w, text, command, key, primary)
	local node = frame(self, x, y, w, 48)
	if primary then box(self, x, y, w - 2, 46, gold) end
	label(self, x, y, text, 22, primary and ink or ivory, true)
	control(self, node, command, key)
end

local function background(self)
	box(self, 480, 320, 960, 640, ink)
	box(self, 480, 9, 928, 2, brass)
	box(self, 480, 631, 928, 2, brass)
end

return {
	box=box, label=label, frame=frame, icon=icon, seal=seal, control=control,
	button=button, background=background, title_case=title_case, colors=colors,
	ink=ink, ivory=ivory, muted=muted, gold=gold, inset=inset, red=red, white=white,
}
