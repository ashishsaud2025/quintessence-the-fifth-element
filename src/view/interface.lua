-- Building blocks for main/hud.gui_script. Frames, bars and keycaps are clones of the
-- template nodes in main/hud.gui, so their slices, pivots and anchors are set in the editor.
local data = require "src.core.data"
local theme = require "src.view.theme"
local colors, color, time = theme.element, theme.color, theme.time

local M = { colors = colors, color = color, size = theme.size, time = time }

function M.title_case(s) return s:sub(1, 1):upper() .. s:sub(2) end

-- Coordinates follow the reference's 960 x 640 artboard, measured from its top edge.
-- Inside M.within they stay the same, but the node becomes a child of the holder.
local function place(self, node, x, y)
	local holder = self.holder
	gui.set_parent(node, holder.node)
	gui.set_position(node, vmath.vector3(x - holder.x, 640 - y - holder.y, 0))
	gui.set_inherit_alpha(node, true)
	return node
end

function M.within(self, node, x, y, build)
	local outer = self.holder
	self.holder = { node = node, x = x, y = 640 - y }
	build()
	self.holder = outer
end

-- a top-level node of the screen: the artboard itself, the backdrop or a HUD corner
function M.layer(self, template)
	local node = gui.clone(gui.get_node(template))
	gui.set_enabled(node, true)
	self.layers[#self.layers + 1] = node
	return node
end

local function clone(self, template, x, y, w, h)
	local node = gui.clone(gui.get_node(template))
	gui.set_enabled(node, true)
	gui.set_size(node, vmath.vector3(w, h, 0))
	return place(self, node, x, y)
end

function M.box(self, x, y, w, h, tint)
	local node = gui.new_box_node(vmath.vector3(), vmath.vector3(w, h, 0))
	gui.set_color(node, tint)
	return place(self, node, x, y)
end

function M.label(self, x, y, text, size, tint, display, pivot)
	local node = gui.new_text_node(vmath.vector3(), text)
	gui.set_font(node, display and "display" or "body")
	local scale = size / (display and 80 or 32)
	gui.set_scale(node, vmath.vector3(scale, scale, 1))
	gui.set_color(node, tint or color.ivory)
	gui.set_outline(node, vmath.vector4(0, 0, 0, 0))
	gui.set_pivot(node, pivot or gui.PIVOT_CENTER)
	return place(self, node, x, y)
end

-- for text that sits straight on the room
function M.outline(node)
	gui.set_outline(node, color.ink)
	return node
end

function M.text_width(node)
	local font = gui.get_font_resource(gui.get_font(node))
	return resource.get_text_metrics(font, gui.get_text(node)).width * gui.get_scale(node).x
end

function M.frame(self, x, y, w, h, quiet)
	return clone(self, quiet and "panel_quiet" or "panel", x, y, w, h)
end

function M.plate(self, x, y, w, h)
	return clone(self, "plate", x, y, w, h)
end

function M.icon(self, x, y, w, h, id, tint)
	local node = M.box(self, x, y, w, h, tint or color.white)
	gui.set_texture(node, "symbols")
	gui.play_flipbook(node, hash(id))
	return node
end

-- the key's name on a keycap; pivot W puts its left edge at x, E its right edge
function M.keycap(self, x, y, key, pivot)
	local text = M.label(self, x, y, key, theme.size.caption, color.ink)
	local w = math.max(24, math.ceil(M.text_width(text)) + 14)
	if pivot == gui.PIVOT_W then x = x + w / 2 elseif pivot == gui.PIVOT_E then x = x - w / 2 end
	local cap = clone(self, "keycap", x, y, w, 24)
	gui.set_parent(text, cap)
	gui.set_position(text, vmath.vector3(0, 1, 0))
	return cap, w
end

function M.seal(self, x, y, size, id)
	local tint = colors[id] or color.gold
	for i = 0, 1 do
		local diameter = size - 4 * i
		local n = gui.new_pie_node(vmath.vector3(), vmath.vector3(diameter, diameter, 0))
		gui.set_perimeter_vertices(n, 64)
		gui.set_color(n, i == 0 and tint or color.ink)
		place(self, n, x, y)
	end
	if colors[id] then
		M.icon(self, x, y, size / 2, size / 2, id, tint)
	else
		M.label(self, x, y, data.SHAPES[id] and data.SHAPES[id].name or "*", size / 3, color.gold, true)
	end
end

-- a gold rule with a gem in the middle
function M.rule(self, x, y, w)
	for side = -1, 1, 2 do M.box(self, x + side * (w / 4 + 8), y, w / 2 - 16, 2, color.bronze) end
	M.icon(self, x, y, 18, 18, "gem")
end

function M.heading(self, y, text, tint)
	M.label(self, 480, y, text, theme.size.heading, tint or color.gold, true)
	M.rule(self, 480, y + 40, 320)
end

-- Meters ----------------------------------------------------------------------------------

-- lag adds a pale strip that shows how much was just lost
function M.meter(self, x, y, w, h, tint, lag)
	local meter = { width = w - 4, height = h - 4 }
	meter.back = clone(self, "bar_back", x + w / 2, y, w, h)
	if lag then
		meter.lag = clone(self, "bar_fill", x + 2, y, meter.width, meter.height)
		gui.set_color(meter.lag, color.lost)
	end
	meter.fill = clone(self, "bar_fill", x + 2, y, meter.width, meter.height)
	gui.set_color(meter.fill, tint)
	return meter
end

function M.fill(meter, part)
	part = math.max(0, math.min(1, part))
	if part == meter.part then return end
	local before = meter.part
	meter.part = part
	local size = vmath.vector3(meter.width * part, meter.height, 0)
	gui.set_enabled(meter.fill, part > 0)
	gui.set_size(meter.fill, size)
	if not meter.lag then return end
	gui.cancel_animations(meter.lag, "size.x")
	if before and part < before and time.bar > 0 then
		gui.animate(meter.lag, "size.x", size.x, gui.EASING_OUTQUAD, time.bar, 0.2)
	else
		gui.set_size(meter.lag, size)
	end
end

-- Controls --------------------------------------------------------------------------------

-- art is the template the node was cloned from; its _hot drawing is the hover state
function M.control(self, node, command, key, art, disabled)
	local c = { node = node, command = command, key = key and hash(key), art = art, disabled = disabled }
	self.controls[#self.controls + 1] = c
	if disabled then gui.set_color(node, color.disabled) end
	return c
end

function M.button(self, x, y, w, text, command, key, primary, options)
	options = options or {}
	local h = options.height or 48
	local art = primary and "button" or "button_quiet"
	local node = clone(self, art, x, y, w, h)
	M.within(self, node, x, y, function()
		if options.keycap then
			local name = M.label(self, x, y, text, 22, color.ivory, true)
			local cap, cap_w = M.keycap(self, x, y, options.keycap)
			local all = M.text_width(name) + 12 + cap_w
			gui.set_position(name, vmath.vector3(-(12 + cap_w) / 2, 0, 0))
			gui.set_position(cap, vmath.vector3((all - cap_w) / 2, 0, 0))
		elseif text then
			M.label(self, x, y, text, 22, color.ivory, true)
		end
	end)
	M.control(self, node, command, key, art, options.disabled)
	return node
end

-- Motion ----------------------------------------------------------------------------------

function M.pop(node, from, base)
	base = base or vmath.vector3(1)
	gui.cancel_animations(node, "scale")
	if not theme.moving then gui.set_scale(node, base); return end
	gui.set_scale(node, vmath.vector3(base.x * from, base.y * from, 1))
	gui.animate(node, "scale", base, gui.EASING_OUTBACK, time.press)
end

function M.fade(node, from, to, duration, done)
	gui.cancel_animations(node, "color.w")
	gui.set_alpha(node, from)
	if duration > 0 then
		gui.animate(node, "color.w", to, gui.EASING_OUTQUAD, duration, 0, done)
	else
		gui.set_alpha(node, to)
		if done then done(nil, node) end
	end
end

-- moves a node to where it already is, starting dx, dy away
function M.slide(node, dx, dy, delay)
	if not theme.moving then return end
	local home = gui.get_position(node)
	gui.set_position(node, home + vmath.vector3(dx, dy, 0))
	gui.animate(node, "position", home, gui.EASING_OUTCUBIC, time.enter, delay or 0)
end

function M.press(control)
	if control.disabled then
		if not theme.moving then return end
		-- a short shake says no
		local home = control.home or gui.get_position(control.node)
		control.home = home
		gui.cancel_animations(control.node, "position.x")
		gui.set_position(control.node, home + vmath.vector3(6, 0, 0))
		gui.animate(control.node, "position.x", home.x, gui.EASING_OUTELASTIC, 0.4)
		return
	end
	M.pop(control.node, 0.94)
	gui.set_color(control.node, color.pressed)
	gui.animate(control.node, "color", color.white, gui.EASING_OUTQUAD, time.press)
end

function M.hover(control, on)
	if control.hot == on or control.disabled or not control.art then return end
	control.hot = on
	gui.play_flipbook(control.node, hash(on and control.art .. "_hot" or control.art))
	gui.cancel_animations(control.node, "scale")
	gui.animate(control.node, "scale", vmath.vector3(on and 1.02 or 1), gui.EASING_OUTQUAD, time.hover)
end

return M
