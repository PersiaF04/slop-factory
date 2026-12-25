local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Analytics = require("../packages/framework/src/Analytics")

local function recorder()
	local log = {}
	return log,
		function(player, event)
			table.insert(log, `{player}|{event.kind}|{event.name}|{event.value}`)
		end
end

return function(t)
	t.test("onboarding steps log once each and session length is reported", function()
		local log, sink = recorder()
		local time = 10
		local analytics = Analytics.new(sink, function()
			return time
		end)
		analytics.joined("p1")
		analytics.onboarding("p1", "FirstCollect")
		analytics.onboarding("p1", "FirstCollect")
		time = 70
		analytics.left("p1")
		t.expect(#log == 6, `expected 6 events, got {#log}`)
		t.expect(log[1] == "p1|onboarding|Joined|1")
		t.expect(log[2] == "p1|onboarding|FirstCollect|2")
		t.expect(log[3] == "p1|custom|TimeToFirstReward|0")
		t.expect(log[4] == "p1|custom|SessionEnded|60")
		t.expect(log[5] == "p1|custom|SessionUnder3m|1", "a 60 s session bounced")
		t.expect(log[6] == "p1|custom|TutorialDropOff|2", "left before FirstUpgrade")
	end)

	t.test("time to first reward, once; no drop-off after the tutorial ends", function()
		local log, sink = recorder()
		local time = 100
		local analytics = Analytics.new(sink, function()
			return time
		end)
		analytics.joined("p1")
		time = 130
		analytics.onboarding("p1", "FirstCollect")
		time = 200
		analytics.onboarding("p1", "FirstCollect")
		analytics.onboarding("p1", "FirstUpgrade")
		analytics.left("p1")
		t.expect(log[3] == "p1|custom|TimeToFirstReward|30" and #log == 6, table.concat(log, ","))
		t.expect(log[5] == "p1|custom|SessionEnded|100", "no TutorialDropOff")
		t.expect(log[6] == "p1|custom|SessionUnder3m|1")
	end)

	t.test("drop-off reports the last step in order, even after a skipped one", function()
		local log, sink = recorder()
		local analytics = Analytics.new(sink, function()
			return 0
		end)
		analytics.joined("p2")
		analytics.onboarding("p2", "FirstPurchase")
		analytics.left("p2")
		t.expect(log[#log] == "p2|custom|TutorialDropOff|1", table.concat(log, ","))
		analytics.left("p3")
		t.expect(not string.find(log[#log], "p3", 1, true), "never joined: nothing logged")
	end)

	t.test("economy and custom events", function()
		local log, sink = recorder()
		local analytics = Analytics.new(sink)
		analytics.economy("p1", "Sink", "Coins", 50, 150, "Shop", "speed_upgrade")
		analytics.custom("p1", "Rebirth", 2)
		t.expect(log[1] == "p1|economy|Shop|50" and log[2] == "p1|custom|Rebirth|2")
		t.expect(not pcall(analytics.economy, "p1", "Steal", "Coins", 1, 1, "Shop"), "bad flow")
		t.expect(not pcall(analytics.custom, "p1", "Undocumented"), "unknown event")
		t.expect(not pcall(analytics.onboarding, "p1", "Nope"), "unknown step")
	end)

	t.test("session band edges are the verdict's bars", function()
		local bars = serde.decode("json", fs.readFile("tools/analytics/thresholds.json"))
		local edges = {}
		for _, band in Analytics.SESSION_BANDS do
			edges[band.upTo] = true
		end
		t.expect(edges[180] and edges[bars.keep.sessionMinutes * 60] and edges[math.huge])
		t.expect(edges[bars.scale.sessionBand[1] * 60] and edges[bars.scale.sessionBand[2] * 60])
	end)

	t.test("every event name is documented", function()
		local docs = fs.readFile("docs/analytics.md")
		for _, list in { Analytics.ONBOARDING, Analytics.CUSTOM } do
			for _, name in list do
				t.expect(
					string.find(docs, `\`{name}\``, 1, true),
					`{name} missing from docs/analytics.md`
				)
			end
		end
	end)

	t.test("a join through a promo deep link logs ClipJoin with its platform and clip", function()
		local events = {}
		local analytics = Analytics.new(function(player, event)
			table.insert(events, { player = player, event = event })
		end)
		local function player(launchData: any)
			return {
				GetJoinData = function()
					return { LaunchData = launchData }
				end,
			}
		end
		local fan = player("clip:tiktok:kite-rush-1-hook-payoff-a")
		analytics.joined(fan)
		local clip = events[2]
		t.expect(#events == 2 and clip.player == fan and clip.event.name == "ClipJoin")
		t.expect(clip.event.fields.platform == "tiktok", clip.event.fields.platform)
		t.expect(clip.event.fields.clip == "kite-rush-1-hook-payoff-a" and clip.event.value == 1)
		for _, other in { player("invite:abc"), player(nil), player(7), "no join data" } do
			analytics.joined(other)
			t.expect(events[#events].event.name == "Joined", "only Joined without a clip code")
		end
	end)
end
