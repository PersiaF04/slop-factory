-- Kite Race across the map (#1756): the world-stud course must thread the real islands,
-- never run through them. Reads the live map file and keeps every ring's rim (radius x
-- RING_SCALE, #1958) CLEAR studs off every visible part (the sea of clouds below and the
-- far horizon dressing aside), and a lap's far stretches never touch each other.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local R = require("../templates/simulator/src/shared/RaceTrack")
local Gen = require("../templates/simulator/src/shared/RaceTrackGen")
local TRACKS = table.clone(require("../templates/simulator/src/shared/RaceTracks"))
for _, n in { 7, 8, 9, 10, 11, 12, 60, 1000 } do -- generated circuits face the real map too
	table.insert(TRACKS, Gen.get(n))
end

local CLEAR, CELL = 30, 200
local SCALE = (R :: any).RING_SCALE or 2.5 -- #1958's ring size over the tube radius

-- Every part's box, bucketed by the CELL-stud columns its reach (box + tube + CLEAR) covers.
-- A box is a flat array — [1..12] position and rotation rows from GetComponents, [13..15]
-- half size, [16] the part for failure messages — so `gap` is pure maths: one
-- CFrame:PointToObjectSpace per part per sample was the suite's hot spot.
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
			local h, p = part.Size / 2, part.CFrame.Position
			local box = { part.CFrame:GetComponents() }
			box[13], box[14], box[15], box[16] = h.X, h.Y, h.Z, part
			for gx = math.floor((p.X - r) / CELL), math.floor((p.X + r) / CELL) do
				for gz = math.floor((p.Z - r) / CELL), math.floor((p.Z + r) / CELL) do
					local key = `{gx},{gz}`
					cells[key] = cells[key] or {}
					table.insert(cells[key], box)
				end
			end
		end
	end
	return cells
end

-- Distance from (x, y, z) to a box's oriented surface (0 inside): object-space coords are
-- the offset dotted with each rotation column (the transpose of the part's rotation).
local function gap(box: any, x: number, y: number, z: number): number
	local dx, dy, dz = x - box[1], y - box[2], z - box[3]
	local ox = math.max(math.abs(dx * box[4] + dy * box[7] + dz * box[10]) - box[13], 0)
	local oy = math.max(math.abs(dx * box[5] + dy * box[8] + dz * box[11]) - box[14], 0)
	local oz = math.max(math.abs(dx * box[6] + dy * box[9] + dz * box[12]) - box[15], 0)
	return math.sqrt(ox * ox + oy * oy + oz * oz)
end

return function(t)
	t.test("every world-stud course keeps its rings clear of every island", function()
		local cells = grid(22 * SCALE + CLEAR)
		for _, track in TRACKS do
			local n = math.ceil(R.length(track) / 10) -- a sample every ~10 studs
			local worst, at = math.huge, nil
			for i = 0, n - 1 do
				local s = R.at(track, i / n)
				for _, box in cells[`{math.floor(s.x / CELL)},{math.floor(s.z / CELL)}`] or {} do
					local d = gap(box, s.x, s.y, s.z) - track.radius * SCALE
					if d < worst then
						worst, at = d, box[16]:GetFullName()
					end
				end
			end
			t.expect(worst >= CLEAR, `{track.id}'s rings run {math.floor(worst)} studs off {at}`)
		end
	end)

	t.test("no course runs into itself", function()
		for _, track in TRACKS do
			local m, s = 300, {}
			for i = 0, m - 1 do
				s[i] = R.at(track, i / m)
			end
			for i = 0, m - 1 do
				for j = i + 1, m - 1 do
					local a, b = s[i], s[j]
					local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2)
					local far = math.min(j - i, m - (j - i)) > m * 0.08 -- not the same stretch
					t.expect(not far or d > 2 * track.radius * SCALE, `{track.id} meets itself`)
				end
			end
		end
	end)
end
