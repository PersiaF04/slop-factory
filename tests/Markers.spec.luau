local Markers = require("../packages/framework/src/Markers")

-- A fake Part or Attachment with CollectionService tags and attributes.
local function marker(name: string, tags: { string }, attributes: any?, class: string?): any
	local item = { Name = name, CFrame = name, WorldCFrame = `world {name}`, Transparency = 0 }
	item.CanCollide, item.CanQuery = true, true
	function item.IsA(_, kind: string)
		return kind == (class or "BasePart")
	end
	function item.GetTags()
		return tags
	end
	function item.GetAttribute(_, attribute: string)
		return (attributes or {})[attribute]
	end
	return item
end

local function map(items: { any }): any
	return {
		GetDescendants = function()
			return items
		end,
	}
end

local function complete(): { any }
	return {
		marker("Spawn", { "Spawn" }),
		marker("Pad", { "TrainPad" }, { visible = true }),
		marker("Egg", { "HatchStation" }, nil, "Attachment"),
		marker("Shop", { "Shop" }),
		marker("Isle1", { "ZoneSpawn" }, { zone = 1 }),
		marker("Isle2", { "ZoneSpawn" }, { zone = 2 }),
		marker("Gate2", { "ZoneGate" }, { zone = 2 }),
		marker("Rock", { "Scenery" }),
	}
end

return function(t)
	t.test("a complete map validates and its markers are found by tag and zone", function()
		local items = complete()
		t.expect(#Markers.validate(map(items), 2) == 0, "no problems")
		local markers = Markers.fromMap(map(items))
		t.expect(markers.get("Shop") == items[4], "Shop")
		t.expect(markers.cframe("ZoneSpawn", 2) == "Isle2", "a part's CFrame")
		t.expect(markers.cframe("HatchStation") == "world Egg", "an attachment's WorldCFrame")
		t.expect(markers.get("ZoneGate", 1) == nil and markers.get("Bounds") == nil, "optional")
	end)

	t.test("validate lists missing, duplicate and zoneless markers", function()
		local items = complete()
		table.remove(items, 1) -- no Spawn
		table.insert(items, marker("Shop2", { "Shop" }))
		table.insert(items, marker("Gate", { "ZoneGate" }, { zone = "two" }))
		local problems = Markers.validate(map(items), 3)
		t.expect(table.concat(problems, "; ") == table.concat({
			"ZoneGate Gate has no numeric zone attribute",
			"duplicate Shop (2)",
			"missing Spawn",
			"missing ZoneSpawn zone 3",
		}, "; "), table.concat(problems, "; "))
	end)

	t.test("a template's anchors serve the same API without a map", function()
		local spawn, pad = marker("Spawn", {}), marker("TrainSpot", {})
		local markers = Markers.anchors({ Spawn = spawn, TrainPad = pad, ZoneSpawn = { pad } })
		t.expect(markers.get("Spawn") == spawn and markers.cframe("TrainPad") == "TrainSpot", "")
		t.expect(markers.cframe("ZoneSpawn", 1) == "TrainSpot", "zoned anchors by number")
	end)

	t.test("marker parts are hidden unless visible = true", function()
		local items = complete()
		Markers.hide(map(items))
		t.expect(items[1].Transparency == 1 and not items[1].CanCollide, "Spawn hidden")
		t.expect(not items[1].CanQuery, "out of raycasts")
		t.expect(items[2].Transparency == 0 and items[2].CanCollide, "visible = true stays")
		t.expect(items[8].Transparency == 0, "untagged scenery untouched")
	end)
end
