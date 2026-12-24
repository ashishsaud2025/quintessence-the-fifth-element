-- Appended to a temporary copy of main/game.script by smoke.py.
local normal_update, input, message = update, on_input, on_message
local function settle()
	for _ = 1, 4 do coroutine.yield() end
end

-- casts real spells in the practice room and checks what they do to each other
local function reactions(self)
	local loadout_slots, aim = self.slots, self.aim
	-- casts here come far faster than anyone can play them, so without the sound
	local sfx = require "src.core.sfx"
	local play, cast_sound = sfx.play, sfx.cast
	sfx.play, sfx.cast = function() end, function() end
	local skillgen, spells = require "src.core.skillgen", require "src.game.spells"
	local function cast(first, second, shape)
		self.slots = { spells.new_slot(skillgen.make(first, second, shape, "", "bigger_slower"), "bigger_slower"), loadout_slots[2] }
		self.cast_request = 1
		coroutine.yield()
	end
	local function pool()
		for _, fx in ipairs(self.effects) do
			if fx.kind == "puddle" then return fx end
		end
	end
	local function has(names, name)
		for _, n in ipairs(names) do if n == name then return true end end
		return false
	end
	local function clear()
		for i = #self.effects, 1, -1 do visuals.remove_effect(table.remove(self.effects, i)) end
	end
	clear()
	-- aim at a spot in the room, not under the pointer
	local cursor = self.cursor
	self.cursor, self.aim = nil, { x = self.player.x + 60, y = self.player.y }
	cast("water", "water", "puddle")
	cast("fire", "fire", "burst")
	assert(pool().reaction and pool().reaction.id == "steam_vent" and has(pool().statuses, "blind"), "fire on a Tide pool vents steam")
	local infused = false
	for _, fx in ipairs(self.effects) do
		if fx.kind == "burst" then infused = fx.infused and fx.infused[1].compound == "Tide" and fx.infusion_shown end
	end
	assert(infused, "a nova inside a pool is infused")
	clear()
	cast("earth", "water", "puddle")
	cast("fire", "fire", "burst")
	assert(pool().burning and has(pool().statuses, "burn"), "fire ignites mud")
	clear()
	cast("fire", "fire", "puddle")
	cast("wind", "wind", "burst")
	assert(pool().cyclone, "wind on a fire pool starts a cyclone")
	clear()
	cast("fire", "water", "puddle")
	cast("earth", "wind", "puddle")
	local cloud = false
	for _, fx in ipairs(self.effects) do if fx.kind == "cloud" then cloud = true end end
	assert(cloud, "steam and dust make a dense cloud")
	clear()
	-- a bolt that hits something at once is gone before the next interaction tick:
	-- it must still light the mud it passed through
	local target = require("src.systems.spawn").enemy(self, "dummy", self.player.x + 40, self.player.y)
	cast("earth", "water", "puddle")
	self.interaction_timer = -10
	cast("fire", "fire", "projectile")
	for _ = 1, 3 do coroutine.yield() end
	local lit = pool().ignited
	self.interaction_timer = 0
	target.immortal, target.alive = nil, false
	assert(lit, "a fire bolt lights mud even when it hits at once")
	clear()
	-- every spell's art in every shape
	for _, shape in ipairs({ "projectile", "puddle", "orbit", "cone", "burst" }) do
		for key in pairs(data.COMPOUNDS) do
			local first, second = key:match("(%w+)%+(%w+)")
			cast(first, second, shape)
			settle()
		end
		clear()
	end
	sfx.play, sfx.cast = play, cast_sound
	self.slots, self.aim, self.cursor = loadout_slots, aim, cursor
	self.cast_count = 1
	print("REACTIONS PASSED")
end

-- what the player hears and presses around the pause menu and the cauldron
local function pausing(self)
	local sfx = require "src.core.sfx"
	local controls = require "src.core.controls"
	local loadout_slots = self.slots
	local function press(key)
		input(self, hash(key), { pressed = true })
		settle()
	end
	self.slots = { loadout_slots[1], loadout_slots[2] }
	self.inventory.elements.fire, self.inventory.shapes.orbit = 4, 2
	self.cauldron = { ea = "fire", eb = "fire", shape = "orbit" }
	self.state = "cauldron"
	hud_sys.update(self)
	settle()
	assert(sfx.is_playing("ui_cauldron_loop"), "the cauldron bubbles")
	press("pause")
	assert(self.state == "paused" and not sfx.is_playing("ui_cauldron_loop"), "Escape pauses the cauldron and its sound")
	press("pause")
	assert(self.state == "cauldron" and sfx.is_playing("ui_cauldron_loop"), "and Escape goes back to it")
	assert(controls.bind("skill_1", hash("key_F")))
	press("skill_1")
	assert(self.inventory.shapes.orbit == 2, "the old spell key does nothing")
	press("key_F")
	assert(self.inventory.shapes.orbit == 1, "the new spell key fills the slot")
	assert(controls.bind("skill_1", hash("skill_1")))
	press("skill_1")
	assert(self.inventory.shapes.orbit == 0 and self.state == "playing", "the last craft closes the cauldron")
	assert(not sfx.is_playing("ui_cauldron_loop"))
	self.cast_request = 1
	settle()
	assert(sfx.is_playing("loop_orbit"), "an orbit hums")
	press("pause")
	assert(not sfx.is_playing("loop_orbit"), "and is quiet while paused")
	press("pause")
	assert(sfx.is_playing("loop_orbit"), "and hums again")
	self.slots = loadout_slots
	self.cast_count = 1
	print("PAUSING PASSED")
end

local function walkthrough(self)
	local function menu(command, first, second)
		coroutine.yield()
		message(self, hash("menu_action"), {screen=self.state, command=command, first=first, second=second})
		coroutine.yield()
	end
	local function use(point)
		self.player.x, self.player.y = point.x, point.y-30
		input(self, hash("interact"), {pressed=true})
	end
	local function press(key)
		input(self, hash(key), {pressed=true})
		settle()
	end
	press("restart")
	press("pick_1")
	press("restart")
	assert(self.state == "title", "one element is not enough")
	press("pick_1")
	-- many choices within one frame: the page is redrawn for each before old nodes are freed
	for _ = 1, 5 do input(self, hash("pick_3"), {pressed=true}) end
	settle()
	press("erase")
	press("erase")
	press("pick_2")
	press("erase")
	press("pick_2")
	press("pick_1")
	press("restart")
	input(self, hash("name_text"), {text="Test Wizard"})
	settle()
	press("restart")
	for _, i in ipairs({1, 3}) do
		assert(self.loadout[i][1] == "water" and self.loadout[i][2] == "fire", "the two chosen elements make the bolt")
	end
	assert(self.state == "home_dialog" and self.room.number == 0)
	press("interact")
	press("dash")
	for _ = 1, 3 do
		input(self, hash("basic"), {pressed=true, x=480, y=400})
		settle()
	end
	assert(self.state == "home_dialog", "the conversation has six pages")
	press("restart")
	assert(self.state == "playing")
	pause(self)
	menu("hall")
	menu("practice")
	settle()
	assert(self.room.number == rooms.PRACTICE and #self.enemies > 0)
	touch.handle(self, {{id=1, x=120, y=200, pressed=true}, {id=2, x=800, y=320, pressed=true}}, interact, pause)
	touch.handle(self, {{id=1, x=160, y=200}, {id=2, x=810, y=315}}, interact, pause)
	assert(self.keys.right and self.keys.fire)
	touch.handle(self, {{id=1, x=160, y=200, released=true}, {id=2, x=810, y=315, released=true}}, interact, pause)
	assert(not self.keys.right and not self.keys.fire)
	input(self, hash("skill_1"), {pressed=true})
	settle()
	assert(self.cast_count == 1)
	reactions(self)
	pausing(self)
	pause(self)
	local cd = self.slots[1].cd
	settle()
	assert(self.slots[1].cd == cd)
	menu("settings")
	menu("sfx_dec")
	menu("return")
	menu("hall")
	menu("start","water","earth")
	menu("done")
	settle()
	assert(self.room.number == 0)
	use(self.room.altar)
	assert(self.state == "editor")
	menu("slot_3")
	assert(self.edit_slot == 3)
	local quirk = self.basic.quirk
	menu("previous_quirk")
	menu("quirk")
	assert(self.basic.quirk == quirk)
	menu("first")
	assert(self.basic.skill.cooldown == T.BASIC_COOLDOWN)
	menu("done")
	use(self.room.exit)
	assert(self.slide and self.room.number == 1, "the hall slides into the first room")
	-- leaving halfway through a slide takes both rooms down
	coroutine.yield()
	pause(self)
	menu("hall")
	menu("start","water","earth")
	assert(not self.slide and self.room.number == 0)
	menu("done")
	use(self.room.exit)
	local last = T.ROOM_COUNT + 1
	for n = 1, last do
		assert(self.room.number == n)
		while self.state == "playing" do
			for _, e in ipairs(self.enemies) do e.alive = false end
			-- keep casting at the guardian, so spells are still out when it falls
			if n == last then self.slots[1].cd, self.cast_request = 0, 1 end
			coroutine.yield()
		end
		if n < last then
			assert(self.state == "reward")
			menu("pick_1")
			if self.state == "cauldron" then
				local c, inv = self.cauldron, self.inventory
				for id, owned in pairs(inv.elements) do
					local before, last = c.eb, c.ea
					menu("mix_" .. id)
					if owned > 0 then assert(c.ea == before and c.eb == id, "an element pushes out the older one")
					else assert(c.ea == last and c.eb == before, "an element that ran out cannot be chosen") end
				end
				for id, owned in pairs(inv.shapes) do
					menu("mix_" .. id)
					assert((c.shape == id) == (owned > 0), "only an owned shape can be chosen")
				end
				menu("restart")
			end
			assert(self.room.exit_open)
			self.player.x, self.player.y = self.room.exit.x, self.room.exit.y
			coroutine.yield()
			assert(self.slide and self.room.number == n + 1, "the camera slides into the next room")
			settle()
			local start = self.room.level.start
			assert(not self.slide and self.player.x == start.x and self.player.y == start.y, "the slide ends inside the door")
		end
	end
	assert(self.state == "finale" and self.room.fallen and not self.room.chest, "the guardian speaks before the chest appears")
	assert(#self.effects > 0, "a spell is still out when the guardian falls")
	for page = 1, 4 do
		assert(self.state == "finale", "the last conversation has four pages")
		press("interact")
	end
	assert(self.state == "playing" and self.room.chest and not self.room.fallen)
	for _ = 1, 60 do coroutine.yield() end
	assert(#self.effects == 0 and #self.pending == 0, "spells left over from the fight run out beside the chest")
	local casts = self.cast_count
	input(self, hash("skill_1"), {pressed=true})
	settle()
	assert(self.cast_count == casts + 1, "and new ones can be cast")
	use(self.room.chest)
	assert(self.state == "loot" and self.room.exit_open)
	menu("done")
	use(self.room.exit)
	assert(self.state == "won")
	settle()
	menu("start","fire","wind")
	menu("done")
	settle()
	use(self.room.exit)
	contact_sys.hurt(self, self.player.max_hp)
	hud_sys.update(self)
	assert(self.state == "dead")
	menu("start","earth","earth")
	menu("done")
	settle()
	assert(self.player.alive and self.room.number == 0)
	assert(self.loadout[1][1] == "earth" and self.loadout[1][2] == "earth", "an element can be doubled")
	print("PROGRESSION SMOKE PASSED")
	msg.post("@system:", "exit", {code=0})
end

function update(self, dt)
	if not self.smoke then self.smoke = coroutine.create(walkthrough) end
	normal_update(self, 0.35)
	local ok, err = coroutine.resume(self.smoke, self)
	if not ok then
		print("PROGRESSION SMOKE FAILED", err)
		msg.post("@system:", "exit", {code=1})
	end
end
