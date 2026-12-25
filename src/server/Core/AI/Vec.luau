--!strict
-- Small vector helpers so AI logic needs no Roblox types.

export type Vec = { x: number, y: number, z: number }

local Vec = {}

function Vec.new(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end

function Vec.add(a: Vec, b: Vec): Vec
	return { x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }
end

function Vec.sub(a: Vec, b: Vec): Vec
	return { x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }
end

function Vec.scale(a: Vec, factor: number): Vec
	return { x = a.x * factor, y = a.y * factor, z = a.z * factor }
end

-- Distance on the ground plane.
function Vec.flat(a: Vec, b: Vec): number
	local x, z = a.x - b.x, a.z - b.z
	return math.sqrt(x * x + z * z)
end

function Vec.distance(a: Vec, b: Vec): number
	local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(x * x + y * y + z * z)
end

-- Ground-plane unit vector from a to b; zero if they coincide.
function Vec.toward(a: Vec, b: Vec): Vec
	local x, z = b.x - a.x, b.z - a.z
	local length = math.sqrt(x * x + z * z)
	if length < 1e-6 then
		return { x = 0, y = 0, z = 0 }
	end
	return { x = x / length, y = 0, z = z / length }
end

return Vec
