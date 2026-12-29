-- UiRaceLobbyCard (#1756): eight seats, real racers first, Patchwork Pilot bots,
-- the fill countdown turning 3-2-1, high on a 390 pt landscape phone.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Card = require("../templates/simulator/src/client/ui/RaceLobbyCard")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")
local function rig()
	local layer = roblox.Instance.new("Frame")
	local d = { rbx = roblox, theme = Theme, phone = true, layer = layer, slots = Slots }
	d.fit, d.trackName = function() end, function()
		return "Meadow Loop"
	end
	return Card.new(d)
end
local function seat(root, i)
	return root.Seats[`Seat{i}`]:FindFirstChild("Label").Text
end
return function(t)
	t.test("renders the lobby, count and landscape-safe mount", function()
		local card = rig()
		card.render({ phase = "lobby", left = 20, ready = 2, of = 0, track = "meadow" })
		local root = card.root
		t.expect(root.Visible, "the lobby card shows")
		t.expect(root.Track.Text == "Meadow Loop", "the track name")
		t.expect(root.Countdown.Text.Text == "0:20", "the fill countdown")
		t.expect(seat(root, 1) == "Racer 1", "the first real racer")
		t.expect(seat(root, 2) == "Racer 2", "real racers before bots")
		t.expect(seat(root, 3) == "Patchwork Pilot · BOT", "bot seats marked")
		t.expect(seat(root, 8) == "Patchwork Pilot · BOT", "eight seats")
		card.render({ phase = "count", left = 2.1, ready = 2, of = 8, track = "meadow" })
		t.expect(root.Countdown.Text.Text == "3", "the 3-2-1")
		card.render({ phase = "racing", of = 8, track = "meadow" })
		t.expect(not root.Visible, "hidden once racing")
		t.expect(Card.clock("count", 0) == "GO!", "GO after 3-2-1")
		local seats = Card.seats(0, 8)
		t.expect(#seats == 8 and seats[1].name == "Patchwork Pilot · BOT", "empty seats are bots")
		local s = Fit.SCREENS.landscape
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.raceLobby, area)
		t.expect(r.y + r.height < area.y + area.height * 0.45, "clear of the thumb zones")
		local inside = r.x >= area.x and r.x + r.width <= area.x + area.width
		t.expect(inside, "inside the landscape safe area")
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local mount = "require(script.ui.RaceLobbyCard).mount(env)"
		t.expect(init:find(mount, 1, true) ~= nil, "mounted")
	end)
end
