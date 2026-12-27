-- KiteTiers (#852): the Kite Road card's shared table — tiers ascend with level, name, perk
-- and an ability line; each named mesh ships a model the card can preview.
local fs = require("@lune/fs")

local KiteTiers = require("../games/kite-rush/shared/KiteTiers")

return function(t)
	t.test("tiers climb, rows are complete and named meshes exist", function()
		local last = -1
		for i, tier in KiteTiers.TIERS do
			t.expect(tier.at > last, `tier {i} starts after the one before`)
			t.expect(#tier.name > 0 and #tier.perk > 0, `tier {i} names its perk`)
			t.expect(#KiteTiers.abilityText(i) > 0, `tier {i} describes its ability`)
			if tier.mesh then
				local path = `games/kite-rush/assets/KiteMeshes/{tier.mesh}.model.json`
				t.expect(fs.isFile(path), `{tier.mesh} has no KiteMeshes model`)
			end
			last = tier.at
		end
	end)

	t.test("tierFor and perksFor stack earlier abilities", function()
		local tier, index = KiteTiers.tierFor(20)
		t.expect(tier.name == "Flying Whale" and index == 5, "level 20 flies the whale")
		local p = KiteTiers.perksFor(index)
		t.expect(
			p.speed == 1.25 and p.jumps == 2 and p.glide == 1.3 and p.jump == 1.6,
			"earlier perks kept"
		)
	end)

	t.test("every kite glides, and bigger kites glide further (#968)", function()
		local last = KiteTiers.glideFor(1)
		t.expect(last.speed > 0 and last.sink > 0, "the first kite glides")
		for i = 2, #KiteTiers.TIERS do
			local g = KiteTiers.glideFor(i)
			-- distance per stud of drop never shrinks as kites get bigger
			t.expect(g.speed / g.sink >= last.speed / last.sink - 0.01, `tier {i} glides no worse`)
			last = g
		end
	end)

	t.test("event kite perks: bounce chain, glide speed and sink (#981)", function()
		local Config = require("../games/kite-rush/Config")
		local frisbee = KiteTiers.eventKite(Config, "frisbee")
		local hammer, cloak =
			KiteTiers.eventKite(Config, "hammer"), KiteTiers.eventKite(Config, "cloak")
		t.expect(frisbee and hammer and cloak and not KiteTiers.eventKite(Config, nil), "by id")
		local up, chain = KiteTiers.bounce(frisbee, 50, 0, 3)
		t.expect(up == nil and chain == 0, "a short hop does not bounce")
		local ups = {}
		chain = 0
		for _ = 1, 4 do
			up, chain = KiteTiers.bounce(frisbee, 50, chain, 20)
			table.insert(ups, up or 0)
		end
		t.expect(ups[1] == 90 and ups[2] == 90 and ups[3] == 90, "1.8x the jump velocity, 3x")
		t.expect(ups[4] == 0 and chain == 0, "the fourth landing ends the chain")
		t.expect(KiteTiers.bounce(hammer, 50, 0, 20) == nil, "only the frisbee bounces")
		local base = KiteTiers.glideFor(3)
		local fast, slow = KiteTiers.eventGlide(base, hammer), KiteTiers.eventGlide(base, cloak)
		t.expect(math.abs(fast.speed - base.speed * 1.6) < 1e-9 and fast.sink == base.sink, "x1.6")
		t.expect(math.abs(slow.sink - base.sink * 0.4) < 1e-9 and slow.speed == base.speed, "x0.4")
		t.expect(KiteTiers.eventGlide(base, nil).speed == base.speed, "no event kite")
		t.expect(KiteTiers.canDive(hammer, 0.1) and not KiteTiers.canDive(hammer, 1), "dive window")
		t.expect(not KiteTiers.canDive(cloak, 0), "only the hammer dives")
	end)

	t.test("PlayerKites reads EventKite and fires the raid's dive tap", function()
		local kites = fs.readFile("games/kite-rush/client/PlayerKites.client.luau")
		t.expect(string.find(kites, 'GetAttribute("EventKite")', 1, true), "reads the attribute")
		t.expect(string.find(kites, 'FindFirstChild("RaidTap")', 1, true), "the raid's remote")
		t.expect(string.find(kites, "raidTap:FireServer(true)", 1, true), "a dive, not a tap")
	end)

	t.test("event kites fly original code-built looks and the Cloak's foil trail", function()
		local kites = fs.readFile("games/kite-rush/client/PlayerKites.client.luau")
		local Config = require("../games/kite-rush/Config")
		local all = table.clone(Config.event.kites)
		table.move(Config.events[1].kites, 1, 3, #all + 1, all) -- the dune kites (#1017)
		for _, kite in all do
			t.expect(string.find(kites, `\n\t{kite.id} = function(m)`, 1, true), `{kite.id} look`)
		end
		t.expect(string.find(kites, 'local spice = on == "spice"', 1, true), "spice-dust trail")
		t.expect(string.find(kites, 'p:GetAttribute("Flap")', 1, true), "flapping wings")
		t.expect(string.find(kites, 'trail.Name = "FoilTrail"', 1, true), "the foil trail")
		t.expect(string.find(kites, "foilTrail(kite.root, event and event.trail)", 1, true))
		local lower = string.lower(kites)
		for _, word in { "marvel", "thor", "mjolnir", "loki", "vibranium", "avenger" } do
			t.expect(not string.find(lower, "%f[%a]" .. word .. "%f[%A]"), `no {word}`)
		end
	end)

	t.test("dune kites fold in everywhere: the Skiff's 4 jumps, Thopter speed (#1017)", function()
		local Config = require("../games/kite-rush/Config")
		local skiff, thopter =
			KiteTiers.eventKite(Config, "skiff"), KiteTiers.eventKite(Config, "thopter")
		t.expect(skiff and skiff.jumps == 4 and thopter and thopter.glideSpeed == 1.8)
		t.expect(KiteTiers.eventPerks(KiteTiers.perksFor(1), skiff).jumps == 4)
		local last = KiteTiers.perksFor(#KiteTiers.TIERS)
		t.expect(KiteTiers.eventPerks(last, skiff).jumps == math.max(4, last.jumps), "never fewer")
		t.expect(KiteTiers.eventPerks(last, nil).jumps == last.jumps, "no event kite: the tier's")
		local glide = KiteTiers.eventGlide(
			{ speed = 10, sink = 4 },
			KiteTiers.eventKite(Config, "wurm_rider")
		)
		t.expect(glide.speed == 10 and math.abs(glide.sink - 1.4) < 1e-9, "Wurm-Rider sink x0.35")
	end)

	t.test("a glider in a dune thermal rides it up at the shared lift (#1017)", function()
		local kites = fs.readFile("games/kite-rush/client/PlayerKites.client.luau")
		t.expect(
			string.find(kites, "Rules.inThermal(pos, at.X, at.Z, top, column.Size.Y / 2)", 1, true)
		)
		t.expect(string.find(kites, "Rules.thermalLift(riding, updraft(root.Position)", 1, true))
		t.expect(string.find(kites, 'dune and dune:FindFirstChild("Thermals")', 1, true), "folder")
		local Rules = require("../templates/simulator/src/shared/Rules")
		t.expect(Rules.inThermal({ X = 3, Y = 50, Z = 4 }, 0, 0, 60, 5), "inside, below the top")
		t.expect(not Rules.inThermal({ X = 3, Y = 50, Z = 4.1 }, 0, 0, 60, 5), "just outside")
		t.expect(not Rules.inThermal({ X = 0, Y = 73, Z = 0 }, 0, 0, 60, 5), "past top + 12")
	end)
	t.test("every event's questline hat has a look, and titles float over heads (#1017)", function()
		local wear = fs.readFile("games/kite-rush/client/EventWear.client.luau")
		local Config = require("../games/kite-rush/Config")
		local Rules = require("../templates/simulator/src/shared/Rules")
		for _, event in Rules.events(Config) do
			for _, q in event.quests do
				if q.reward.hat then
					t.expect(
						string.find(wear, `\n\t{q.reward.hat} = function(head)`, 1, true),
						q.reward.hat
					)
				end
			end
		end
		t.expect(string.find(wear, 'player:GetAttribute("EventTitle")', 1, true), "the title tag")
		t.expect(string.find(wear, "fit.MinTextSize, fit.MaxTextSize, fit.Parent = 14", 1, true))
	end)
	t.test(
		"a straight glide through a thermal climbs to its mesa, slow kite or fast (#1017)",
		function()
			local Rules = require("../templates/simulator/src/shared/Rules")
			local DuneWorld = require("../templates/simulator/src/server/DuneWorld")
			for i, m in DuneWorld.MESAS do
				local th = DuneWorld.THERMALS[i] -- the column beside this mesa
				for _, speed in { 36, 70 } do
					local state, y, x, high, now = {}, 8, th[1] - 40, 0, 0
					while x < th[1] + 14 + speed * 2 do -- straight through its middle, 2 s past, 60 fps
						now += 1 / 60
						x += speed / 60
						local inside = Rules.inThermal(
							{ X = x, Y = y, Z = th[2] },
							th[1],
							th[2],
							th[3],
							DuneWorld.THERMAL_RADIUS
						)
						local up = Rules.thermalLift(state, if inside then th[3] else nil, y, now)
						y += (if up then Rules.THERMAL.lift else -6) / 60
						high = math.max(high, y)
					end
					t.expect(
						high >= m[2] + 2,
						`mesa {i} at {speed} studs/s: peaked at {math.floor(high)}`
					)
				end
			end
		end
	)
	-- #1164: the carried kite used to fill the top of the screen. Seen from the default camera
	-- (about 12 studs behind and 3 above the root, 70° vertical FOV), it stays under the top
	-- 30% of the screen, where the phone HUD's counters and chips sit, and in front of you.
	t.test("a carried kite stays in frame below the HUD band, ahead of you", function()
		for _, scale in { 1, 1.5, 2, 2.4 } do
			local ahead, side, up = KiteTiers.carry(scale)
			t.expect(ahead >= 6 and side >= 0, "ahead along the camera")
			local rise = math.atan((up - 3) / (ahead + 12))
			local fromCentre = math.tan(rise) / math.tan(math.rad(35)) -- 1 = the screen's top edge
			t.expect(fromCentre > 0 and fromCentre < 0.4, `scale {scale}: {fromCentre}`)
		end
		local old = math.tan(math.atan((9 + 2 * 2 - 3) / (4 + 12))) / math.tan(math.rad(35))
		t.expect(old > 0.4, "the old overhead pose would fail this")
	end)

	-- #1170: your own kite filled the camera. It flies smaller, further and higher, so it covers
	-- far less of the view, and stays within the Sky Rings reach; others' kites are unchanged.
	t.test("your own kite flies smaller on a longer line, within ring reach", function()
		local reach = require("../templates/simulator/src/shared/SkyRings").SKY.reach
		for _, scale in { 1, 1.5, 2, 2.4 } do
			local size, ahead, up = KiteTiers.fly(scale, true)
			local was, wasAhead, wasUp = KiteTiers.fly(scale, false)
			t.expect(was == scale and wasAhead == 18 + scale * 5 and wasUp == 2 + scale * 1.5)
			t.expect(size < was and ahead > wasAhead and up > wasUp, `scale {scale}`)
			t.expect(size / ahead < 0.7 * was / wasAhead, "covers far less of the view")
			if scale <= 2 then -- the side sway reaches 10 studs; a rising gust adds 1.5
				t.expect(
					math.sqrt(ahead ^ 2 + 10 ^ 2 + (up + 1.5) ^ 2) <= reach,
					`in reach {scale}`
				)
			end
		end
	end)
end
