local M = {}

function M.merge(base, changes)
	local out = {}
	for k, v in pairs(base) do out[k] = v end
	for k, v in pairs(changes) do out[k] = v end
	return out
end

-- t = 0 gives a, t = 1 gives b
function M.mix_color(a, b, t)
	return { r = a.r + (b.r - a.r) * t, g = a.g + (b.g - a.g) * t, b = a.b + (b.b - a.b) * t }
end

return M
