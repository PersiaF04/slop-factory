--!strict
-- A flat spatial hash for same-tick neighbourhood queries (#1756): bucket points by which
-- `cell`-sized cube holds them, so "who might be within reach" reads the 3x3x3 block of
-- cells around a point instead of every point. Candidates come back unordered and can
-- include near-misses; callers re-check the exact distance.
local SpatialGrid = {}

export type At = { x: number, y: number, z: number }

function SpatialGrid.new(cell: number)
	-- cells[x][y][z] -> bucket; nested tables keep a probe to plain indexing.
	local cells: { [number]: { [number]: { [number]: { any } } } } = {}
	local grid = {}

	-- Buckets `item` under `at`; add every item before any `near` query.
	function grid.add(at: At, item: any)
		local x, y, z = math.floor(at.x / cell), math.floor(at.y / cell), math.floor(at.z / cell)
		local bx: { [number]: { [number]: { any } } } = cells[x] or {}
		cells[x] = bx
		local by: { [number]: { any } } = bx[y] or {}
		bx[y] = by
		local bucket: { any } = by[z] or {}
		by[z] = bucket
		table.insert(bucket, item)
	end

	-- Appends the items in the 27 cells around `at`'s own to `into` and returns how many:
	-- everything within `cell` studs of `at` is among them (plus some farther items).
	function grid.near(at: At, into: { any }): number
		local x, y, z = math.floor(at.x / cell), math.floor(at.y / cell), math.floor(at.z / cell)
		local n = 0
		for dx = -1, 1 do
			local bx = cells[x + dx]
			if bx then
				for dy = -1, 1 do
					local by = bx[y + dy]
					if by then
						for dz = -1, 1 do
							local bucket = by[z + dz]
							if bucket then
								for _, item in bucket do
									n += 1
									into[n] = item
								end
							end
						end
					end
				end
			end
		end
		return n
	end

	return grid
end

return SpatialGrid
