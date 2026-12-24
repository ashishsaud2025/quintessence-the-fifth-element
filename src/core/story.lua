-- /src/core/story.lua
-- Story text: the intro dialogue in the Lantern Hall, the chest at the end of the
-- dungeon, and the "journey has just begun" ending. Plain data, no engine calls.
-- Each page = { title = speaker/headline, body = text (\n for line breaks) }.
local M = {}

-- The cure needs these. The boss of the final room only drops the FIRST one.
M.INGREDIENTS = {
    "Fire Dragon's Bone",
    "Heart of the Frost Wyrm",
    "Horn of the Moonlit Calf",
    "Ashen Phoenix Feather",
    "Tear of the Archmage",
}

-- Intro dialogue. `wizard` is the player's chosen name; the wife is Valerie.
function M.intro(wizard)
    wizard = wizard or "Wizard"
    return {
        { title = "Valerie", body = "You're home. I tried to get up when I heard the door.\nMy strength is nearly gone." },
        { title = wizard, body = "Stay warm, my love. I found a cure in the old tomes.\nThe ingredients are scattered across the dungeon." },
        { title = wizard, body = "The first is a Fire Dragon's Bone. The guardian of the\nDungeon of Lucas may be our only hope of finding it." },
        { title = "Valerie", body = "No one returns from that place. Please, promise me\nyou'll find your way back." },
        { title = wizard, body = "I promise. I'll take my spells to the altar, then leave\nthrough the north door. Wait for me, Valerie." },
    }
end

-- Shown when the chest is opened (the boss only drops one ingredient).
function M.chest_pages()
    return {
        { title = "THE CHEST OPENS", art = "chest", body = "Inside you find the " .. M.INGREDIENTS[1] .. "!\n\nThe cure is still incomplete." },
    }
end

-- Shown at the exit door, right before the credits roll.
M.ENDING = {
    { title = "THE JOURNEY HAS JUST BEGUN", body = "Your journey is incomplete.\nYour wife still waits, and four ingredients remain.\n\nThe quest has only just begun..." },
}

return M