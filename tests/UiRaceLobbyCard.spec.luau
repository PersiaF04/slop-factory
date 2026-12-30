-- UiRaceLobbyCard (#1756): eight seats, countdown/3-2-1/GO, high on a landscape phone.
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
	d.tod = function()
		return "Toaster Orbit"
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
		t.expect(seat(root, 2) == "Racer 2", "real racers before bots")
		t.expect(seat(root, 3) == "Patchwork Pilot · BOT", "bot seats marked")
		t.expect(
			root.TrackOfDay.Text == "Track of the Day · Toaster Orbit",
			"the track-of-the-day banner"
		)
		t.expect(
			root.TrackOfDay.Position.Y.Scale < root.Seats.Position.Y.Scale,
			"the banner sits over the seats"
		)
		card.render({ phase = "count", left = 2.1, ready = 2, of = 8, track = "meadow" })
		t.expect(root.Countdown.Text.Text == "3", "the 3-2-1")
		card.render({ phase = "racing", left = 0.4, of = 8, track = "meadow" })
		t.expect(root.Countdown.Text.Text == "GO!", "GO as racing starts")
		t.expect(not root.Seats.Visible, "seats hidden on GO")
		t.expect(not root.TrackOfDay.Visible, "the banner hides with the seats on GO")
		card.render({ phase = "racing", left = -1, of = 8, track = "meadow" })
		t.expect(not root.Visible, "GO pops into the race")
		local seats = Card.seats(0, 8)
		t.expect(#seats == 8 and seats[1].name == "Patchwork Pilot · BOT", "empty seats are bots")
		local s = Fit.SCREENS.landscape
		local area = Layout.safeArea(s.viewport, s.topLeft, s.bottomRight)
		local r = Fit.rect(Slots.raceLobby, area)
		t.expect(r.y + r.height < area.y + area.height * 0.45, "clear of the thumb zones")
		t.expect(r.x >= area.x and r.x + r.width <= area.x + area.width, "inside safe area")
		local init = fs.readFile("templates/simulator/src/client/RaceMount.luau")
		local mount = "require(script.Parent.ui.RaceLobbyCard).mount(env)"
		t.expect(init:find(mount, 1, true) ~= nil, "mounted")
	end)
end
