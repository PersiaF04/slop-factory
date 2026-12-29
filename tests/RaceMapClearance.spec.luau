-- Kite Race across the map (#1756): the world-stud course must thread the real islands,
-- never run through them. Reads the live map file and keeps the tube's wall CLEAR studs
-- off every visible part (the sea of clouds below and the far horizon dressing aside).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local R = require("../templates/simulator/src/shared/RaceTrack")
local TRACKS = require("../templates/simulator/src/shared/RaceTracks")

local CLEAR, CELL = 30, 200
local WORLD = { meadow = true } -- the circuits drawn in world studs so far

-- Every part's box, bucketed by the CELL-stud columns its reach (box + tube + CLEAR) covers.
local function grid(reach: number)
	local root = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
	local cells: { [string]: { any } } = {}
	for _, part in root:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < 1
			and not part:FindFirstAncestor("CloudSea")
			and not part:FindFirstAncestor("HorizonIslands")
		then
			local r = part.Size.Magnitude / 2 + reach
			local c = part.CFrame.Position
			for gx = math.floor((c.X - r) / CELL), math.floor((c.X + r) / CELL) do
				for gz = math.floor((c.Z - r) / CELL), math.floor((c.Z + r) / CELL) do
					local key = `{gx},{gz}`
					cells[key] = cells[key] or {}
					table.insert(cells[key], part)
				end
			end
		end
	end
	return cells
end

-- Distance from q to a part's oriented box surface (0 inside).
local function gap(part: any, q: any): number
	local l = part.CFrame:PointToObjectSpace(q)
	local h = part.Size / 2
	local dx = math.max(math.abs(l.X) - h.X, 0)
	local dy = math.max(math.abs(l.Y) - h.Y, 0)
	local dz = math.max(math.abs(l.Z) - h.Z, 0)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

return function(t)
	t.test("the world-stud courses keep their tube clear of every island", function()
		local cells = grid(18 + CLEAR)
		for _, track in TRACKS do
			if WORLD[track.id] then
				local n = math.ceil(R.length(track) / 10) -- a sample every ~10 studs
				local worst, at = math.huge, nil
				for i = 0, n - 1 do
					local s = R.at(track, i / n)
					local q = roblox.Vector3.new(s.x, s.y, s.z)
					for _, part in cells[`{math.floor(s.x / CELL)},{math.floor(s.z / CELL)}`] or {} do
						local d = gap(part, q) - track.radius
						if d < worst then
							worst, at = d, part:GetFullName()
						end
					end
				end
				t.expect(
					worst >= CLEAR,
					`{track.id}'s wall runs {math.floor(worst)} studs off {at}`
				)
			end
		end
	end)
end
