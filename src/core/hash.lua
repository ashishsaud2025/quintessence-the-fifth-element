local bit = require "bit"

local M = {}
local TWO32 = 4294967296

-- FNV-1a. A plain h * 16777619 can pass 2^53 and lose bits in a Lua number,
-- so the multiply is a sum of shifted copies, each cut back to 32 bits.
function M.hash(s)
	local h = 2166136261
	for i = 1, #s do
		h = bit.bxor(h, s:byte(i))
		local t = bit.lshift(h, 24) % TWO32
			+ bit.lshift(h, 8) % TWO32
			+ bit.lshift(h, 7) % TWO32
			+ bit.lshift(h, 4) % TWO32
			+ bit.lshift(h, 1) % TWO32
			+ h % TWO32
		h = t % TWO32
	end
	return h
end

return M
