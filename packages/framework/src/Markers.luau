--!strict
-- World markers (#755): where gameplay hooks onto a world. An art-first map (spec `world.map`)
-- carries Parts or Attachments tagged with CollectionService tags; a template without a map
-- hands its primitive anchors to `Markers.anchors`. Systems read both through the same API:
-- `markers.get(tag, zone?)` and `markers.cframe(tag, zone?)`. `zone` is the zone's number
-- (its position in the spec's zone list), read from a marker's `zone` attribute.

local Markers = {}

Markers.TAGS = { "Spawn", "TrainPad", "HatchStation", "Shop", "ZoneGate", "ZoneSpawn", "Bounds" }
Markers.ZONED = { ZoneGate = true, ZoneSpawn = true } -- these need a numeric `zone` attribute
Markers.REQUIRED = { "Spawn", "TrainPad", "HatchStation", "Shop" } -- plus a ZoneSpawn per zone

local function key(tag: string, zone: number?): string
	return if zone then `{tag} zone {zone}` else tag
end

local function isMarker(item: any): boolean
	return item:IsA("BasePart") or item:IsA("Attachment")
end

-- Every tagged marker under `model` by key ("Spawn", "ZoneSpawn zone 2"), plus problems for
-- zoned markers without a numeric `zone` attribute.
function Markers.scan(model: any): ({ [string]: { any } }, { string })
	local found, problems = {}, {}
	for _, item in model:GetDescendants() do
		if isMarker(item) then
			for _, tag in item:GetTags() do
				if table.find(Markers.TAGS, tag) then
					local zone = if Markers.ZONED[tag] then item:GetAttribute("zone") else nil
					if Markers.ZONED[tag] and type(zone) ~= "number" then
						table.insert(problems, `{tag} {item.Name} has no numeric zone attribute`)
					else
						local at = key(tag, zone)
						found[at] = found[at] or {}
						table.insert(found[at], item)
					end
				end
			end
		end
	end
	return found, problems
end

-- Missing and duplicate markers for a map with `zones` zones, sorted; empty when it is usable.
function Markers.validate(model: any, zones: number?): { string }
	local found, problems = Markers.scan(model)
	local required = table.clone(Markers.REQUIRED)
	for zone = 1, zones or 0 do
		table.insert(required, key("ZoneSpawn", zone))
	end
	for _, at in required do
		if not found[at] then
			table.insert(problems, `missing {at}`)
		end
	end
	for at, items in found do
		if #items > 1 then
			table.insert(problems, `duplicate {at} ({#items})`)
		end
	end
	table.sort(problems)
	return problems
end

-- The markers API over a key -> instance table.
local function wrap(byKey: { [string]: any })
	local self = {}
	function self.get(tag: string, zone: number?): any?
		return byKey[key(tag, zone)]
	end
	function self.cframe(tag: string, zone: number?): any?
		local item = byKey[key(tag, zone)]
		return item and (if item:IsA("Attachment") then item.WorldCFrame else item.CFrame)
	end
	return self
end

-- Markers found in a loaded map (the first of each, should `validate` have let a duplicate by).
function Markers.fromMap(model: any)
	local byKey = {}
	for at, items in (Markers.scan(model)) do
		byKey[at] = items[1]
	end
	return wrap(byKey)
end

-- Markers from a template's own anchors: { Spawn = part, ZoneSpawn = { [1] = part, ... } }.
function Markers.anchors(anchors: { [string]: any })
	local byKey = {}
	for tag, value in anchors do
		if Markers.ZONED[tag] then
			for zone, item in value do
				byKey[key(tag, zone)] = item
			end
		else
			byKey[tag] = value
		end
	end
	return wrap(byKey)
end

-- Marker parts are guides, not scenery: invisible and out of the way unless `visible = true`.
function Markers.hide(model: any)
	for _, items in (Markers.scan(model)) do
		for _, item in items do
			if item:IsA("BasePart") and item:GetAttribute("visible") ~= true then
				item.Transparency, item.CanCollide, item.CanQuery = 1, false, false
			end
		end
	end
end

return Markers
