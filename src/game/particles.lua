local M = {}

-- spec: x, y, vx, vy, life, color, alpha, scale, end_scale, art, rot (radians), mirror
function M.new(spec)
	return {
		x = spec.x, y = spec.y,
		vx = spec.vx or 0, vy = spec.vy or 0,
		life = spec.life, max_life = spec.life,
		color = spec.color, alpha = spec.alpha or 1,
		scale = spec.scale, end_scale = spec.end_scale or spec.scale,
		art = spec.art, rot = spec.rot, mirror = spec.mirror,
	}
end

-- true while the particle is still alive
function M.step(p, dt)
	p.life = p.life - dt
	p.x = p.x + p.vx * dt
	p.y = p.y + p.vy * dt
	return p.life > 0
end

-- how far through its life it is, 0 to 1
function M.progress(p)
	return 1 - math.max(0, p.life) / p.max_life
end

function M.scale_now(p)
	return p.scale + (p.end_scale - p.scale) * M.progress(p)
end

function M.alpha_now(p)
	return p.alpha * (1 - M.progress(p))
end

-- count sparks flying out from a point; random gives numbers from 0 to 1
function M.fan(x, y, color, count, speed_min, speed_max, life, art, scale, random)
	local list = {}
	for i = 1, count do
		local a = random() * 2 * math.pi
		local speed = speed_min + random() * (speed_max - speed_min)
		list[i] = M.new({
			x = x, y = y, vx = math.cos(a) * speed, vy = math.sin(a) * speed,
			life = life, color = color, scale = scale, end_scale = scale * 0.3, art = art,
		})
	end
	return list
end

-- an expanding ring or flash
function M.pulse(x, y, color, life, art, from, to, alpha)
	return M.new({ x = x, y = y, life = life, color = color, alpha = alpha or 0.9, scale = from, end_scale = to, art = art })
end

return M
