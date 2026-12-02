local sfx = require "src.core.sfx"

local M = {}

-- every sound is a component on the "sfx" game object, named after its id
function M.install()
	sfx.backend = function(id, props) sound.play("/sfx#" .. id, props) end
	sfx.stop_backend = function(id) sound.stop("/sfx#" .. id) end
	sfx.gain_backend = function(id, gain) sound.set_gain("/sfx#" .. id, gain) end
	sfx.reset()
end

return M
