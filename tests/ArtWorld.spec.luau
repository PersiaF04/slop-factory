local ArtWorld = require("../packages/framework/src/ArtWorld")

local function instance(class: string, name: string, tags: { string }?, zone: number?): any
	local item = { ClassName = class, Name = name, CFrame = `at {name}`, Transparency = 0 }
	item.CanCollide, item.CanQuery = true, true
	function item.IsA(_, kind: string)
		return kind == class or (kind == "BasePart" and class ~= "Model")
	end
	function item.GetTags()
		return tags or {}
	end
	function item.GetAttribute(_, attribute: string)
		return if attribute == "zone" then zone else nil
	end
	return item
end

-- A loaded asset: LoadAsset's wrapper Model holding the map Model and its parts.
local function asset(parts: { any }): any
	local map, wrapper = instance("Model", "Islands"), instance("Model", "Asset")
	function map.GetDescendants()
		return parts
	end
	function wrapper.FindFirstChildWhichIsA()
		return map
	end
	return wrapper, map
end

local function complete(): { any }
	return {
		instance("Part", "Start", { "Spawn" }),
		instance("Part", "Pad", { "TrainPad" }),
		instance("Part", "Egg", { "HatchStation" }),
		instance("Part", "Stall", { "Shop" }),
		instance("Part", "Isle1", { "ZoneSpawn" }, 1),
		instance("Part", "Isle2", { "ZoneSpawn" }, 2),
	}
end

local CONFIG = { world = { map = 1234567 }, zones = { {}, {} } }

local function deps(load: (number) -> any)
	local log = { warnings = {}, made = {} }
	return {
		load = load,
		parent = "Workspace",
		new = function(class)
			local made = instance(class, "")
			table.insert(log.made, made)
			return made
		end,
		warn = function(message)
			table.insert(log.warnings, message)
		end,
	},
		log
end

return function(t)
	t.test("a map with every marker becomes the world and the builder never runs", function()
		local parts = complete()
		local wrapper, map = asset(parts)
		local d, log = deps(function(id)
			return id == 1234567 and wrapper
		end)
		local markers = ArtWorld.world(CONFIG, d, function()
			error("the primitive builder ran")
		end)
		t.expect(map.Name == "Map" and map.Parent == "Workspace", "parented as Map")
		t.expect(markers.cframe("ZoneSpawn", 2) == "at Isle2", "markers come from the map")
		t.expect(parts[1].Transparency == 1 and not parts[1].CanCollide, "markers hidden")
		local spawn = log.made[1]
		t.expect(spawn.ClassName == "SpawnLocation" and spawn.CFrame == "at Start", "a spawn")
		t.expect(spawn.Parent == map and spawn.Neutral and #log.warnings == 0, "added quietly")
	end)

	t.test("a map that fails to load or lacks a marker falls back and warns once", function()
		local built = { fallback = true }
		local broken, brokenLog = deps(function()
			error("asset not trusted")
		end)
		t.expect(ArtWorld.world(CONFIG, broken, function()
			return built
		end) == built, "load error builds the primitive world")
		t.expect(#brokenLog.warnings == 1, brokenLog.warnings[1])
		local parts = complete()
		table.remove(parts, 4) -- no Shop
		local wrapper, map = asset(parts)
		local partial, partialLog = deps(function()
			return wrapper
		end)
		t.expect(ArtWorld.world(CONFIG, partial, function()
			return built
		end) == built and map.Parent == nil, "missing marker: the map is not used")
		local warning = partialLog.warnings[1] or ""
		t.expect(#partialLog.warnings == 1 and string.find(warning, "missing Shop") ~= nil, warning)
	end)

	t.test("a spec without world.map never loads anything", function()
		local d, log = deps(function()
			error("loaded")
		end)
		t.expect(ArtWorld.world({ zones = {} }, d, function()
			return "built"
		end) == "built" and #log.warnings == 0, "template world, no warning")
	end)
end
