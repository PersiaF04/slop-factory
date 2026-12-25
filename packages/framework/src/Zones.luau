--!strict
-- Physics-free zones (#584), adapted from https://github.com/LDGerrits/QuickZone (MIT,
-- Copyright (c) 2026 Loek Gerrits): boxes and balls tested by arithmetic, never `.Touched`,
-- which fires per limb, misses fast players and costs physics. The server polls `Zones.step`
-- on a fixed rate (10 Hz); a zone's cframe or center may be a BasePart, re-read each call so a
-- moving pad still works.

local Zones = {}

export type Zone = { contains: (point: Vector3) -> boolean }

-- Rotated box: `cframeLike` is a CFrame or a BasePart; `size` is full extents in studs.
function Zones.box(cframeLike: any, size: Vector3): Zone
	local function contains(point: Vector3): boolean
		local cf = if typeof(cframeLike) == "CFrame" then cframeLike else cframeLike.CFrame
		local p = cf:PointToObjectSpace(point)
		return math.abs(p.X) <= size.X / 2
			and math.abs(p.Y) <= size.Y / 2
			and math.abs(p.Z) <= size.Z / 2
	end
	return { contains = contains }
end

-- Ball: `centerLike` is a Vector3 or a BasePart; `radius` in studs.
function Zones.ball(centerLike: any, radius: number): Zone
	local function contains(point: Vector3): boolean
		local c = if typeof(centerLike) == "Vector3" then centerLike else centerLike.Position
		return (point - c).Magnitude <= radius
	end
	return { contains = contains }
end

-- One poll. `positions` maps each tracked key (a player) to its current point; `inside` is the
-- caller's state table, key -> set of zones it is in. Mutates `inside`, drops keys absent from
-- `positions` (a player who left counts as exiting every zone) and returns entered/exited
-- lists, each key -> { zone }.
function Zones.step(
	zones: { Zone },
	positions: { [any]: Vector3 },
	inside: { [any]: { [Zone]: boolean } }
): ({ [any]: { Zone } }, { [any]: { Zone } })
	local entered, exited = {}, {}
	for key, point in positions do
		local inZones: { [Zone]: boolean } = inside[key] or {}
		inside[key] = inZones
		for _, zone in zones do
			if zone.contains(point) then
				if not inZones[zone] then
					inZones[zone] = true
					entered[key] = entered[key] or {}
					table.insert(entered[key], zone)
				end
			elseif inZones[zone] then
				inZones[zone] = nil
				exited[key] = exited[key] or {}
				table.insert(exited[key], zone)
			end
		end
	end
	for key, inZones in inside do
		if not positions[key] then
			for zone in inZones do
				exited[key] = exited[key] or {}
				table.insert(exited[key], zone)
			end
			inside[key] = nil
		end
	end
	return entered, exited
end

return Zones
