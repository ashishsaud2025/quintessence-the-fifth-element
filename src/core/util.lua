local M = {}

function M.merge(base, changes)
	local out = {}
	for k, v in pairs(base) do out[k] = v end
	for k, v in pairs(changes) do out[k] = v end
	return out
end

return M
