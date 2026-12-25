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

	t.test("a Spawn marker that is a disabled or team SpawnLocation gets a neutral one", function()
		for _, case in { { true, true, 0 }, { false, true, 1 }, { true, false, 1 } } do
			local parts = complete()
			parts[1] = instance("SpawnLocation", "Start", { "Spawn" })
			parts[1].Enabled, parts[1].Neutral = case[1], case[2]
			local d, log = deps(function()
				return (asset(parts))
			end)
			ArtWorld.load(CONFIG, d)
			t.expect(#log.made == case[3], `enabled {case[1]} neutral {case[2]}: {#log.made}`)
		end
	end)

	t.test("players spawn only once the world stands; EnterZone lands on ZoneSpawn", function()
		local parts = complete()
		local d = deps(function()
			return (asset(parts))
		end)
		local loaded, players, later = {}, { CharacterAutoLoads = true, list = {} }, nil
		function players.GetPlayers(self)
			return self.list
		end
		local function player(name: string, character: any?)
			local p = { Name = name, Character = character }
			function p.LoadCharacter(self)
				table.insert(loaded, self.Name)
			end
			table.insert(players.list, p)
		end
		local markers = ArtWorld.start(CONFIG, d, players, function(run)
			later = run -- a slow LoadAsset: the world is not ready yet
		end, function()
			error("built")
		end)
		player("left during the load")
		players.list[1].LoadCharacter = function()
			error("Player has left") -- LoadCharacter raises for a departed player
		end
		player("joined during the load")
		player("respawned", "character")
		t.expect(markers() == nil and players.CharacterAutoLoads == false, "spawning waits")
		t.expect(ArtWorld.landing(markers(), { { id = "a" } }, "a") == nil, "no landing yet")
		later()
		t.expect(
			players.CharacterAutoLoads and #loaded == 1 and loaded[1] == "joined during the load"
		)
		local zones = { { id = "meadow" }, { id = "storm" } }
		t.expect(ArtWorld.landing(markers(), zones, "storm") == "at Isle2", "zone id -> marker")
		t.expect(ArtWorld.landing(markers(), zones, "ghost") == nil, "unknown zone")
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
