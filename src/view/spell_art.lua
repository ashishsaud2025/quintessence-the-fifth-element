local M = {}
local elements = { fire = true, water = true, wind = true, earth = true }

-- The archived frames have square canvases. Sizes are in source pixels.
local sizes = {
  cast = { earth = 66, fire = 66, water = 66, wind = 66 },
  bolt = { earth = 48, fire = 32, water = 32, wind = 32 },
  puddle = { earth = 56, fire = 66, water = 56, wind = 56 },
  cone = { earth = 40, fire = 64, water = 40, wind = 64 },
  burst = { earth = 64, fire = 66, water = 60, wind = 64 },
  orbit = { earth = 32, fire = 32, water = 32, wind = 32 },
  hit = { earth = 56, fire = 56, water = 46, wind = 46 },
}

function M.get(shape, element)
  element = elements[element] and element or "fire"
  return "spell_" .. shape .. "_" .. element, sizes[shape][element]
end

return M
