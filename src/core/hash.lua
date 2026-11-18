-- src/core/hash.lua
-- FNV-1a, 32-bit: text -> whole number 0..2^32-1. Pure logic.
-- Lua numbers are doubles, exact only up to 2^53, and h * 16777619 can exceed that.
-- So the multiply is done as a sum of shifted copies
-- (prime = 2^24 + 2^8 + 2^7 + 2^4 + 2^1 + 2^0), each reduced to 32 bits.
local bit = require "bit"
local M = {}
local TWO32 = 4294967296

function M.hash(s)
	local h = 2166136261
	for i = 1, #s do
		h = bit.bxor(h, s:byte(i))
		local t = bit.lshift(h, 24) % TWO32
		+ bit.lshift(h, 8)  % TWO32
		+ bit.lshift(h, 7)  % TWO32
		+ bit.lshift(h, 4)  % TWO32
		+ bit.lshift(h, 1)  % TWO32
		+ (h % TWO32)
		h = t % TWO32
	end
	return h
end

return M