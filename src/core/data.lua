-- src/core/data.lua

local M = {}

M.TUNING = {
	PLAYER_SPEED = 220,
	ARENA_W = 960, 
	ARENA_H = 640,
	ARENA_MARGIN = 20,
	BOLT_SPEED = 450,
	BASIC_COOLDOWN = 0.35,
	BASIC_POWER = 10,
	MAX_ENEMIES = 8,
	SPAWN_EVERY = 1.5,
	PLAYER_HP = 100,
	PLAYER_RADIUS = 12,
	INVULN_TIME = 0.8,
	NOVA_LIFE = 0.3,
	POOL_TICK = 0.5,
	POOL_RANGE = 300,
}

M.LAYERS = { FLOOR = -0.5, EFFECT = -0.3, ENEMY = -0.01, PLAYER = 0, BOLT = 0.02, RETICLE = 0.2 }
M.RENDER = { TILE = 64, PLAYER_SCALE = 2, BOLT_SCALE = 0.25, RETICLE_SCALE = 0.2, CIRCLE_PX = 64 }

-- Identity rule: every table below is keyed by a stable id (a lowercase name).
-- Ids never change once hashes depend on them. Labels (name, desc) may change freely.

M.ELEMENTS = {
	fire  = { color = { r = 1.0, g = 0.3, b = 0.4 }, desc = "Fire burns" },
	water = { color = { r = 0.2, g = 0.3, b = 1.0 }, desc = "Water pulls" },
	wind  = { color = { r = 1.0, g = 1.0, b = 0.8 }, desc = "Wind pushes" },
	earth = { color = { r = 1.0, g = 0.7, b = 0.5 }, desc = "Earth stuns" },
}

-- Closed list of status ids. Behaviour is defined in Stage 9; descriptions here
-- are placeholders. Compounds may only name ids that exist here.
M.STATUSES = {
	burn = "damage over time", slow = "reduced speed", pull = "drags toward the spell",
	push = "knocks away", stun = "cannot act", root = "cannot move",
	blind = "cannot see", confuse = "moves randomly", spread = "passes to nearby enemies",
	hide_self = "hides the caster",
}

-- Key = the two element ids sorted alphabetically, joined by "+".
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

M.SHAPES = {
	projectile = { name = "Bolt",  cooldown = 0.6, radius = 10, duration = 0,   blurb = "Fast single target" },
	puddle     = { name = "Pool",  cooldown = 4.0, radius = 60, duration = 5,   blurb = "Area denial over time" },
	orbit      = { name = "Orbit", cooldown = 5.0, radius = 14, duration = 6,   blurb = "Orbs circle you" },
	cone       = { name = "Spray", cooldown = 1.5, radius = 90, duration = 0.3, arc = 70, blurb = "Cone in a line" },   -- arc is in DEGREES
	burst      = { name = "Nova",  cooldown = 2.5, radius = 70, duration = 0,   blurb = "Explosion all around" },
}

-- Quirk definitions. Behaviour comes in a later stage; for now only identity and label.
-- New quirks may be added here freely, but NEVER to QUIRK_ROLL_IDS (see skillgen).
M.QUIRKS = {
	split_in_two  = { label = "Splits in two" },
	leaves_trail  = { label = "Leaves a trail" },
	repeat_once   = { label = "Repeats once" },
	bigger_slower = { label = "Bigger but slower" },
	health_cost   = { label = "Costs 5% health" },
}

-- FROZEN: the quirks a skill can roll. Order and length must never change.
M.QUIRK_ROLL_IDS = { "split_in_two", "leaves_trail", "repeat_once", "bigger_slower", "health_cost" }

-- Starting skills: { element, element, shape id }. Slot 1 = key Q, slot 2 = key R.
M.LOADOUT = {
	{ "fire", "wind", "cone" },       -- Ember Spray  (put { "fire", "fire", "burst" } back for the Inferno Nova)
	{ "earth", "fire", "puddle" },   -- Magma Pool
}

return M