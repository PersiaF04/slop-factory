-- Max-save data safety (#1756): a max-progress kite-rush save — every zone unlocked, every
-- critter owned, currencies and levels maxed, 1e30 rebirths — survives the whole migration
-- chain (Rules.migrations v1→v10) and Saves.load → saves.get with no NaN/inf and no field
-- dropped or re-typed. Migrations are one-way: the only "back" is refusing a newer save.
local FakeProfileStore = require("./FakeProfileStore")
local Accessibility = require("../packages/framework/src/Accessibility")
local SaveSchema = require("../packages/framework/src/SaveSchema")
local Saves = require("../packages/framework/src/Saves")
local Config = require("../games/kite-rush/Config")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")
local Rules = require("../templates/simulator/src/shared/Rules")
local Workshop = require("../templates/simulator/src/shared/Workshop")
local serde = require("@lune/serde")

local MAX, DAY = 1e30, 21000

-- The DataStore serializes every write: decode(encode(x)) is the round-trip a save takes
-- (and a deep copy — every value here is JSON-safe data).
local function roundTrip(data: any): any
	return serde.decode("json", serde.encode("json", data))
end

-- First non-finite number's path (NaN, inf, -inf), or nil.
local function finite(value: any, path: string): string?
	if type(value) == "number" then
		return if value ~= value or math.abs(value) == math.huge then path else nil
	elseif type(value) ~= "table" then
		return nil
	end
	for key, inner in value do
		local bad = finite(inner, `{path}.{key}`)
		if bad then
			return bad
		end
	end
	return nil
end

-- First key/value in `old` missing or changed in `new`, or nil (`new` may add keys).
local function kept(old: any, new: any, path: string): string?
	for key, value in old do
		local at = `{path}.{key}`
		if type(value) == "table" and type(new[key]) == "table" then
			local bad = kept(value, new[key], at)
			if bad then
				return bad
			end
		elseif new[key] ~= value and key ~= "_version" then
			return `{at} was {value}, is {new[key]}`
		end
	end
	return nil
end

-- A save at the ceiling of every system; every field name comes from the real schema
-- (Rules.defaults + the server's additions) and the real content lists in Config.
local function maxSave(): any
	local save = Rules.defaults(Config)
	save._version = Config.saveVersion
	save.rebirths, save.upgrade, save.reach = MAX, 1e6, 500
	save.lastSeen, save.raceDaily, save.rebirthCarry = 1893456000, DAY, 0.6
	save.daily, save.streakGift = { day = DAY - 1, streak = 999 }, true
	local levels = #Config.atlas.episodes * 15
	save.atlas = { at = levels + 1, stars = {} }
	for level = 1, levels do
		save.atlas.stars[tostring(level)] = 3
	end
	for _, currency in Config.currencies do
		save.currencies[currency] = MAX
	end
	for _, zone in Config.zones do
		save.zones[zone.id] = true
	end
	for uid, pet in Config.collection.collectibles do
		save.inventory[tostring(uid)] = {
			id = pet.id,
			equipped = uid <= Config.inventory.slots,
			form = uid == 1 and Config.fuse.forms[1].id or nil,
		}
	end
	save.nextUid = #Config.collection.collectibles
	for _, entry in Config.codes do
		save.redeemed[string.upper(entry.code)] = true -- Rules.redeem stores canon() ids
	end
	local pick = {}
	for _, part in Config.workshop.parts do
		save.parts[part.id], save.parts[part.id .. Workshop.SHINY] = 9, 3
		pick[part.slot] = pick[part.slot] or part.id
	end
	save.kites = { { parts = pick, bonus = 1 }, { parts = pick, bonus = 1.5 } }
	local stats = { best = 9e8, stars = 3, plays = 9e3, wins = 5e3, xp = 1e7, level = 99 }
	for id in Config.minigames do
		save.tutorials[id] = true
		save.minigames[id] = roundTrip(stats)
		save.minigames[id].week, save.minigames[id].weekBest = 3e3, 9e8
	end
	for _, track in RaceTracks do
		save.raceLaps[track.id] = 60
	end
	save.raceLaps.gen60 = 42.5 -- generated track ids are "gen<n>" (RaceTrackGen)
	save.boostUntil = { breeze = 2e9, luck = 2e9 }
	-- The fields the server adds to the schema over Rules.defaults (init.server.luau).
	save.settings = Accessibility.defaults()
	save.settings.music = 40 -- reconcile must keep a tuned setting
	save.badges, save.pendingTrades, save.cutscenes = { firstHatch = true }, {}, { intro = true }
	return save
end

-- The same schema the server passes to Saves.new.
local function schema()
	local defaults = Rules.defaults(Config)
	defaults.settings, defaults.badges = Accessibility.defaults(), {}
	defaults.pendingTrades, defaults.cutscenes = {}, {}
	return SaveSchema.new({
		version = Config.saveVersion,
		defaults = defaults,
		migrations = Rules.migrations,
	})
end

-- The max save as a v1 store kept it: the pre-versioning fields plus runtime extras
-- (boostUntil, rebirthCarry, streakGift) that reconcile must not drop.
local function v1(save: any): any
	return {
		currencies = roundTrip(save.currencies),
		zones = roundTrip(save.zones),
		rebirths = save.rebirths,
		inventory = roundTrip(save.inventory),
		nextUid = save.nextUid,
		boostUntil = roundTrip(save.boostUntil),
		rebirthCarry = save.rebirthCarry,
		streakGift = save.streakGift,
	}
end

return function(t)
	t.test("every migration step keeps every field and stays finite", function()
		local data = v1(maxSave())
		for v = 1, Config.saveVersion - 1 do
			local before = roundTrip(data) -- what the store had persisted
			data = roundTrip(Rules.migrations[v](data))
			data._version = v + 1
			local bad = kept(before, data, `v{v}`)
			t.expect(bad == nil, bad)
			bad = finite(data, `v{v}`)
			t.expect(bad == nil, `not finite at {bad}`)
		end
		t.expect(data._version == Config.saveVersion, "the chain fell short of current")
	end)

	t.test("schema.load takes a v1 max save to the current version losing nothing", function()
		local old = v1(maxSave())
		local data, reason = schema():load(roundTrip(old))
		t.expect(data ~= nil, reason)
		t.expect(data._version == Config.saveVersion)
		local bad = kept(old, data, "save")
		t.expect(bad == nil, bad)
		for key in schema():fresh() do
			t.expect(data[key] ~= nil, `{key} missing after the chain`)
		end
		bad = finite(data, "save")
		t.expect(bad == nil, `not finite at {bad}`)
		t.expect(kept(data, roundTrip(data), "save") == nil, "JSON round-trip changed it")
	end)

	t.test("the max save loads through Saves and survives a write intact", function()
		local max = maxSave()
		local saved = { [Saves.key(7)] = roundTrip(max) }
		local saves = Saves.new({
			profileStore = FakeProfileStore(saved, {}),
			storeName = Config.name,
			schema = schema(),
			warn = function() end,
		})
		local who = { UserId = 7, Parent = "Players", Kick = function() end }
		local data = saves.load(who)
		t.expect(data ~= nil, "load refused the max save")
		t.expect(saves.get(who) == data, "saves.get lost the session")
		t.expect(finite(data, "save") == nil, "NaN/inf in the loaded save")
		local bad = kept(max, data, "save")
		t.expect(bad == nil, bad)
		t.expect(kept(data, max, "save") == nil, "load added fields the max save lacks")
		saves.release(who)
		t.expect(kept(max, saved[Saves.key(7)], "saved") == nil, "the write changed the save")
	end)

	t.test("a save newer than this build is refused, never silently downgraded", function()
		local newer = roundTrip(maxSave())
		newer._version = Config.saveVersion + 1
		local data, reason = schema():load(newer)
		t.expect(data == nil and reason ~= nil, `a v{Config.saveVersion + 1} save loaded`)
	end)
end
