-- server/Cutscenes (#1215): a report saves its id once and stamps the player; returning saves
-- skip the intro; island points go out as workspace attributes once the map has them.
local Cutscenes = require("../templates/simulator/src/server/Cutscenes")

local function attributed()
	local a = {}
	return {
		attrs = a,
		GetAttribute = function(_, k)
			return a[k]
		end,
		SetAttribute = function(_, k, v)
			a[k] = v
		end,
	}
end

local function started(ready: boolean)
	local h = { events = {}, world = attributed(), waits = 0 }
	Cutscenes.start({
		ids = { "intro", "zone_cliffs" },
		zones = { { id = "meadow" }, { id = "cliffs" } },
		remote = function(name, schema, handler)
			h.name, h.schema, h.handler = name, schema, handler
		end,
		analytics = {
			custom = function(_, name, value)
				table.insert(h.events, { name, value })
			end,
		},
		at = function(index)
			return if ready or index == 1 then { Position = index * 10 } else nil
		end,
		box = function(index)
			return {
				centre = { x = index, y = index, z = index },
				size = { x = 1, y = 1, z = 1 },
				top = index * 10 + 5,
			}
		end,
		world = h.world,
		spawn = function(fn)
			fn()
		end,
		wait = function()
			h.waits += 1
		end,
	})
	return h
end

return function(t)
	t.test("a report saves once, stamps the player and logs watched or skipped", function()
		local h = started(true)
		t.expect(h.name == "CutsceneSeen" and h.schema[1] == "enum(intro|zone_cliffs)")
		t.expect(h.schema[2] == "boolean")
		local player, data = attributed(), { cutscenes = {} }
		h.handler(player, data, "zone_cliffs", true)
		t.expect(data.cutscenes.zone_cliffs == true and player.attrs.Cutscene_zone_cliffs == true)
		t.expect(h.events[1][1] == "CutsceneSkipped" and h.events[1][2] == 2)
		h.handler(player, data, "zone_cliffs", false)
		t.expect(#h.events == 1, "a repeat report changes nothing")
		h.handler(player, {}, "intro", false)
		t.expect(h.events[2][1] == "CutsceneWatched", "an old save without the table still works")
	end)

	t.test("join stamps what the save saw; a returning save has seen the intro", function()
		started(true)
		local fresh, veteran = attributed(), attributed()
		local data = { cutscenes = { zone_cliffs = true, gone = true } }
		Cutscenes.publish(fresh, data, false)
		t.expect(fresh.attrs.Cutscene_zone_cliffs and not fresh.attrs.Cutscene_intro)
		t.expect(fresh.attrs.Cutscene_gone == nil, "only known ids")
		t.expect(fresh.attrs.CutscenesReady == true)
		local old = {}
		Cutscenes.publish(veteran, old, true)
		t.expect(veteran.attrs.Cutscene_intro and old.cutscenes.intro, "saved, not replayed")
	end)

	t.test("islands publish once the map has them, retrying while it loads", function()
		local h = started(false)
		t.expect(h.world.attrs.CutsceneAt_meadow == 10, "the hub at once")
		t.expect(h.world.attrs.CutsceneTop_meadow == 15, "its bounding top beside it")
		t.expect(h.world.attrs.CutsceneAt_cliffs == nil and h.waits == Cutscenes.TRIES)
		local ok = started(true)
		t.expect(ok.world.attrs.CutsceneAt_cliffs == 20 and ok.waits == 0)
		-- every zone with a CutsceneAt_ also carries its island's bounding box (#1569)
		t.expect(ok.world.attrs.CutsceneTop_cliffs == 25, "the island's top too (#1569)")
		t.expect(
			ok.world.attrs.CutsceneCentre_cliffs ~= nil
				and ok.world.attrs.CutsceneSize_cliffs ~= nil,
			"and the box the eyes frame"
		)
	end)
end
