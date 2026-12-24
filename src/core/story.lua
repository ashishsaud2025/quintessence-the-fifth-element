-- /src/core/story.lua
-- Story text: the intro dialogue in the Lantern Hall, the chest at the end of the
-- dungeon, and the "journey has just begun" ending. Plain data, no engine calls.
-- Each page = { title = speaker/headline, body = text (\n for line breaks) }. A line of
-- dialogue also names the portrait of whoever is speaking.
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
        { title = "Valerie", portrait = "valerie", body = "*cough* ... Is that you, my love?\nI am so tired. I can barely lift my head." },
        { title = wizard, portrait = "wizard", body = "Rest, my dear. I have read the old tomes all night.\nThere is a cure, but the ingredients are rare." },
        { title = wizard, portrait = "wizard", body = "I need the " .. M.INGREDIENTS[1] .. ", the " .. M.INGREDIENTS[2] .. ",\nthe "
            .. M.INGREDIENTS[3] .. ", an " .. M.INGREDIENTS[4] .. "\nand the " .. M.INGREDIENTS[5] .. "." },
        { title = "Valerie", portrait = "valerie", body = "But those can only be found in...\nthe Dungeon of Lucas? Nobody ever returns from there!" },
        { title = wizard, portrait = "wizard", body = "Then I will be the first.\nI will enter the Dungeon of Lucas tonight and bring them back." },
        { title = "Valerie", portrait = "valerie", body = "Please... come back to me." },
    }
end

-- Spoken when the guardian of the last room falls: the hope, and then the truth.
function M.finale(wizard)
    wizard = wizard or "Wizard"
    return {
        { title = wizard, portrait = "wizard", body = "It is over. The guardian has fallen.\nValerie... I can finally save you!" },
        { title = "The Guardian", portrait = "guardian", body = "Save her? Heh... foolish wizard.\nI guard but one piece of the cure. There are five." },
        { title = wizard, portrait = "wizard", body = "No... she cannot wait that long.\nTell me where the others are!" },
        { title = "The Guardian", portrait = "guardian", body = "Deeper than any wizard has ever walked.\nYou thought this was the end? Your journey has only just begun." },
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