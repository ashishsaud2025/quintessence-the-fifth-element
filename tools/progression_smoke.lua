-- Appended to a temporary copy of main/game.script by smoke.py.
local normal_update, input, message = update, on_input, on_message
local function settle()
	for _ = 1, 4 do coroutine.yield() end
end

local function walkthrough(self)
	local function menu(command, element)
		coroutine.yield()
		message(self, hash("menu_action"), {screen=self.state, command=command, element=element})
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
	input(self, hash("name_text"), {text="Test Wizard"})
	settle()
	press("restart")
	for _ = 1, 100 do coroutine.yield() end
	press("pick_1")
	assert(self.state == "home_dialog" and self.room.number == 0)
	menu("done")
	assert(self.state == "playing")
	pause(self)
	menu("hall")
	menu("practice")
	settle()
	assert(self.room.number == 10 and #self.enemies > 0)
	touch.handle(self, {{id=1, x=120, y=200, pressed=true}, {id=2, x=800, y=320, pressed=true}}, interact, pause)
	touch.handle(self, {{id=1, x=160, y=200}, {id=2, x=810, y=315}}, interact, pause)
	assert(self.keys.right and self.keys.fire)
	touch.handle(self, {{id=1, x=160, y=200, released=true}, {id=2, x=810, y=315, released=true}}, interact, pause)
	assert(not self.keys.right and not self.keys.fire)
	input(self, hash("skill_1"), {pressed=true})
	settle()
	assert(self.cast_count == 1)
	pause(self)
	local cd = self.slots[1].cd
	settle()
	assert(self.slots[1].cd == cd)
	menu("settings")
	menu("sfx_dec")
	menu("return")
	menu("hall")
	menu("start","water")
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
	assert(self.basic.skill.cooldown == 0.4)
	menu("done")
	use(self.room.exit)
	for n = 1, 9 do
		assert(self.room.number == n)
		while self.state == "playing" and not self.room.chest do
			for _, e in ipairs(self.enemies) do e.alive = false end
			coroutine.yield()
		end
		if n < 9 then
			assert(self.state == "reward")
			menu("pick_1")
			if self.state == "cauldron" then menu("restart") end
			assert(self.room.exit_open)
			self.player.x, self.player.y = self.room.exit.x, self.room.exit.y
			settle()
		end
	end
	use(self.room.chest)
	assert(self.state == "loot" and self.room.exit_open)
	menu("done")
	use(self.room.exit)
	assert(self.state == "won")
	settle()
	menu("start","fire")
	menu("done")
	settle()
	use(self.room.exit)
	contact_sys.hurt(self, self.player.max_hp)
	hud_sys.update(self)
	assert(self.state == "dead")
	menu("start","wind")
	menu("done")
	settle()
	assert(self.player.alive and self.room.number == 0)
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
