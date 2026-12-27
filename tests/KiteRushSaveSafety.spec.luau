-- Kite Rush save safety (#1565): every save shape the game has shipped (one fixture per
-- version) opens through Saves with Kite Rush's own config, keeps every currency, critter,
-- zone and rebirth exactly, and survives a hop through the hub, the dune place and the AFK
-- place (one store, one schema) without losing or duplicating a thing.
local FakeProfileStore = require("./FakeProfileStore")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not same(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function place(saved, sessions)
	return Saves.new({
		profileStore = FakeProfileStore(saved, sessions),
		storeName = Config.name,
		schema = SaveSchema.new({
			version = Config.saveVersion,
			defaults = Rules.defaults(Config),
			migrations = Rules.migrations,
		}),
		warn = function() end,
	})
end

local function player(id)
	return {
		UserId = id,
		Parent = "Players",
		Kick = function(self, message)
			self.kicked, self.Parent = message, nil
		end,
	}
end

-- Every value in `old` is in `new`, unchanged (`new` may add keys).
local function kept(old: any, new: any, path: string): string?
	for key, value in old do
		local at = `{path}.{key}`
		if type(value) == "table" and type(new[key]) == "table" then
			local problem = kept(value, new[key], at)
			if problem then
				return problem
			end
		elseif new[key] ~= value and key ~= "_version" then
			return `{at} was {value}, is {new[key]}`
		end
	end
	return nil
end

return function(t)
	for v = 1, Config.saveVersion do
		local fixture =
			serde.decode("json", fs.readFile(`tests/fixtures/saves/simulator/v{v}.json`))

		t.test(`kite-rush saves: a v{v} save opens with nothing lost`, function()
			local saved = { [Saves.key(v)] = serde.decode("json", serde.encode("json", fixture)) }
			local data = place(saved, {}).load(player(v))
			t.expect(data and data._version == Config.saveVersion, `v{v} migrates to the current`)
			local problem = kept(fixture, data, "save")
			t.expect(problem == nil, `v{v}: {problem}`)
			local defaults = Rules.defaults(Config)
			for key, value in data do
				local added = fixture[key] == nil and key ~= "_version"
				t.expect(not added or same(value, defaults[key]), `v{v}: {key} added as a default`)
			end
			for _, currency in Config.currencies do
				t.expect(type(data.currencies[currency]) == "number", `v{v} has {currency}`)
			end
		end)
	end

	t.test("kite-rush saves: a hop through hub, dune and AFK keeps every change once", function()
		local saved, sessions = {}, {}
		local hub, dune, afk =
			place(saved, sessions), place(saved, sessions), place(saved, sessions)
		local onHub = player(42)
		local data = hub.load(onHub)
		data.currencies.Breeze = 500
		data.inventory["1"], data.nextUid = { id = "puff_sprite" }, 1
		hub.release(onHub) -- PlayerRemoving as the teleport leaves
		local onDune = player(42)
		data = dune.load(onDune)
		t.expect(data.currencies.Breeze == 500 and data.inventory["1"].id == "puff_sprite")
		data.currencies.Spice = 3
		local onAfk = player(42)
		data = afk.load(onAfk) -- the AFK place arrives before the dune place let go
		t.expect(data.currencies.Spice == 3, "the dune place's change rides along")
		t.expect(dune.get(onDune) == nil, "the dune place stops granting")
		data.currencies.Breeze += 10
		dune.release(onDune)
		afk.release(onAfk)
		local final = saved[Saves.key(42)]
		t.expect(final.currencies.Breeze == 510 and final.currencies.Spice == 3)
		local critters = 0
		for _ in final.inventory do
			critters += 1
		end
		t.expect(critters == 1 and final.nextUid == 1, "one critter, never duplicated")
		t.expect(final.inventory["1"].id == "puff_sprite", "and the same critter")
	end)
end
