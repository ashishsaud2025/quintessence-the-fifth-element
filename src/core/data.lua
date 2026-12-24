local M = {}

M.TUNING = {
	PLAYER_SPEED = 220,
	ARENA_W = 960,
	ARENA_H = 640,
	BOLT_SPEED = 450,
	BOLT_RADIUS = 8,
	BOLT_TTL = 5,
	-- the basic attack is slow in the first room and a little quicker in every room after it
	BASIC_COOLDOWN = 0.70,
	BASIC_SPEEDUP = 0.02,
	BASIC_POWER = 8,
	PLAYER_HP = 100,
	PLAYER_RADIUS = 12,
	INVULN_TIME = 0.8,
	NOVA_LIFE = 0.3,
	POOL_TICK = 0.5,
	POOL_RANGE = 300,
	ORBIT_HIT_GAP = 0.5,
	BURN_TICK = 1.0,
	SPREAD_RANGE = 60,
	KNOCKBACK_DECAY = 4,
	DASH_SPEED = 620,
	DASH_TIME = 0.16,
	DASH_COOLDOWN = 1.0,
	ROOM_COUNT = 12,
	START_ROOM = 1,
	HEAL_ON_CLEAR = 25,
	CLEAR_DELAY = 2.0,
	TELEGRAPH = 0.5,
	TELEGRAPH_STEP = 0.15,
	WAVE2_TELEGRAPH = 0.8,
	BOSS_TELEGRAPH = 1.5,
	-- enemies grow tougher in every room after this one
	TOUGH_AFTER = 8,
	TOUGH_HP = 0.10,
	TOUGH_DAMAGE = 0.05,
	-- and walk faster in every room after the first
	ENEMY_SPEEDUP = 0.03,
	-- how long an enemy cannot be stunned again once a stun wears off
	STUN_REST = 2.0,
	ENEMY_BOLT_RADIUS = 4,
	ENEMY_BOLT_LIFE = 3,
	EXIT_RANGE = 52,
	REACTION_TIME = 3.0,
	INTERACTION_TICK = 0.15,
	BOLT_AREA = 12,
	INFUSE_DAMAGE_MUL = 1.25,
	INFUSE_GRACE = 1.0,
	BURNING_MUD_TIME = 3.0,
	CYCLONE_GROW = 26,
	CYCLONE_DECAY = 45,
	CYCLONE_MAX_RADIUS = 110,
	CYCLONE_BOLT_WIND = 1.0,
	DENSE_CLOUD_TIME = 2.0,
	DENSE_CLOUD_RADIUS = 80,
	DENSE_CLOUD_TICK = 0.5,
	MAX_CLOUDS = 6,
	MAX_PARTICLES = 260,
	MAX_ANIMS = 90,
	BANNER_TIME = 1.6,
	MINOR_BANNER_TIME = 0.9,
	CAMERA_ZOOM = 1.04,
	CAMERA_LEAN = 0.09,
	CAMERA_FOLLOW = 4,
	SLIDE_TIME = 0.9,
	SHAKE_MAX = 10,
	SHAKE_DECAY = 7,
}

M.LAYERS = {
	FLOOR = -0.5, SIGIL = -0.48, WALL = -0.45, DOOR = -0.44, EFFECT = -0.3, RING = -0.25,
	ENEMY = -0.01, PLAYER = 0, BOLT = 0.02, MOTE = 0.08, PARTICLE = 0.1, RETICLE = 0.2, VIGNETTE = 0.9, EXIT = 0.92,
}
M.RENDER = { TILE_PX = 64, PLAYER_SCALE = 3, RETICLE_SCALE = 0.4, CIRCLE_PX = 64 }

M.ELEMENTS = {
	fire  = { color = { r = 1.0, g = 0.3, b = 0.15 }, desc = "Fire burns" },
	water = { color = { r = 0.2, g = 0.5, b = 1.0 }, desc = "Water pulls" },
	wind  = { color = { r = 0.85, g = 0.95, b = 0.9 }, desc = "Wind pushes" },
	earth = { color = { r = 0.65, g = 0.45, b = 0.2 }, desc = "Earth stuns" },
}

M.STATUSES = {
	burn      = { duration = 3.0,  dps = 3,           color = { r = 1.0, g = 0.4, b = 0.0 } },
	slow      = { duration = 2.0,  speed_mul = 0.5,   color = { r = 0.2, g = 0.4, b = 1.0 } },
	stun      = { duration = 1.2,                     color = { r = 1.0, g = 1.0, b = 0.0 } },
	root      = { duration = 2.0,                     color = { r = 0.6, g = 0.2, b = 0.8 } },
	blind     = { duration = 2.0,                     color = { r = 0.5, g = 0.5, b = 0.5 } },
	confuse   = { duration = 3.0,  miss_chance = 0.5, color = { r = 0.8, g = 0.2, b = 0.8 } },
	push      = { duration = 0.25, knockback = 260,   color = { r = 0.9, g = 0.9, b = 0.2 } },
	pull      = { duration = 0.25, knockback = 260,   color = { r = 0.2, g = 0.9, b = 0.9 } },
	hide_self = { duration = 2.0,  on_player = true },
	spread    = { duration = 3.0 },
}

-- key is the two element ids in alphabetical order, joined by "+"
M.COMPOUNDS = {
	["fire+fire"]   = { name = "Inferno", power = 14, statuses = { "burn" } },
	["water+water"] = { name = "Tide",    power = 6,  statuses = { "pull", "slow" } },
	["wind+wind"]   = { name = "Gale",    power = 8,  statuses = { "push" } },
	["earth+earth"] = { name = "Quake",   power = 12, statuses = { "stun" } },
	["fire+water"]  = { name = "Steam",   power = 7,  statuses = { "push", "blind" } },
	["fire+wind"]   = { name = "Ember",   power = 8,  statuses = { "burn", "spread" } },
	["earth+fire"]  = { name = "Magma",   power = 9,  statuses = { "burn", "slow" } },
	["water+wind"]  = { name = "Mist",    power = 3,  statuses = { "blind", "hide_self" } },
	["earth+water"] = { name = "Mud",     power = 4,  statuses = { "root" } },
	["earth+wind"]  = { name = "Dust",    power = 5,  statuses = { "confuse" } },
}

-- arc is in degrees; ring is the orbit radius in pixels, spin is revolutions per second
M.SHAPES = {
	projectile = { name = "Bolt",  cooldown = 0.6, radius = 10, duration = 0,   blurb = "Fast single target" },
	puddle     = { name = "Pool",  cooldown = 4.0, radius = 60, duration = 5,   blurb = "Area denial over time" },
	orbit      = { name = "Orbit", cooldown = 5.0, radius = 14, duration = 6,   orbs = 3, ring = 70, spin = 1.5, blurb = "Orbs circle you" },
	cone       = { name = "Spray", cooldown = 1.5, radius = 90, duration = 0.3, arc = 70, blurb = "Cone in a line" },
	burst      = { name = "Nova",  cooldown = 2.5, radius = 70, duration = 0,   blurb = "Explosion all around" },
}

M.QUIRKS = {
	split_in_two  = { label = "Splits in two" },
	leaves_trail  = { label = "Leaves a trail" },
	repeat_once   = { label = "Repeats once" },
	bigger_slower = { label = "Bigger but slower" },
	health_cost   = { label = "Costs 5% health" },
}

M.QUIRK_DATA = {
	split_in_two = {
		strength = 0.6, angle_deg = 15, cone_angle_deg = 20,
		pool_offset = 0.6, pool_scale = 0.72, orbit_inner = 0.85, orbit_outer = 1.15, burst_delay = 0.3,
	},
	leaves_trail = {
		patch_life = 0.9, patch_radius = 18, patch_power = 0.5, cap = 24,
		bolt_interval = 0.14, orbit_interval = 0.5, pool_patches = 3,
	},
	repeat_once = { delay = 0.25 },
	bigger_slower = { size_mul = 1.3, speed_mul = 0.8, puddle_tick_mul = 1.25 },
	health_cost = { hp_frac = 0.05, min_hp = 1, power_mul = 1.5 },
}

M.ELEMENT_ORDER = { "fire", "water", "wind", "earth" }
M.SHAPE_ORDER = { "projectile", "puddle", "orbit", "cone", "burst" }

M.RELIC_ORDER = { "inferno_heart", "echoing_crystal", "ancient_catalyst", "orbital_crown" }
M.RELICS = {
	inferno_heart = { name = "Inferno Heart", desc = "Fire spells +15% power", power_mul = 1.15 },
	echoing_crystal = { name = "Echoing Crystal", desc = "Every 5th cast echoes at 50%", every = 5, strength = 0.5, delay = 0.25 },
	ancient_catalyst = { name = "Ancient Catalyst", desc = "Statuses last 20% longer", duration_mul = 1.2 },
	orbital_crown = { name = "Orbital Crown", desc = "Orbit spells gain +1 orb", extra_orbs = 1 },
}

-- a relic card is offered after these rooms
M.REWARD_MILESTONES = { [3] = true, [6] = true, [9] = true }

-- a pure pool (two equal elements) hit by a spell of another element gains that compound's statuses
M.REACTIONS = {
	["fire+water"] = "steam_vent",
	["earth+fire"] = "molten_ground",
	["fire+wind"] = "firestorm",
	["water+wind"] = "squall",
	["earth+water"] = "quagmire",
	["earth+wind"] = "dust_devil",
}
M.REACTION_NAMES = {
	steam_vent = "STEAM VENT", molten_ground = "MOLTEN GROUND", firestorm = "FIRESTORM",
	squall = "SQUALL", quagmire = "QUAGMIRE", dust_devil = "DUST DEVIL",
}

M.COMBO_NAMES = { fire_cyclone = "FIRE CYCLONE", burning_mud = "BURNING MUD", dense_cloud = "DENSE CLOUD" }

-- changing the order or length of this list changes every existing skill
M.QUIRK_ROLL_IDS = { "split_in_two", "leaves_trail", "repeat_once", "bigger_slower", "health_cost" }

-- { element, element, shape, quirk }: the quirk is optional; slot 1 is Q, slot 2 is R
M.LOADOUT = {
	{ "fire", "water", "projectile" },
	{ "fire", "wind", "cone" },
}

return M
