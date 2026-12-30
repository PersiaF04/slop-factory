--!strict
-- RaceLobbyCard (#1756): track, fill countdown/3-2-1 and eight seats, real racers first.
local PaperKit = require("./PaperKit")
local RaceLobbyCard = {}
RaceLobbyCard.SEATS = 8
RaceLobbyCard.PAINT_EVERY = 0.2 -- s between countdown repaints (it shows whole seconds)
RaceLobbyCard.TEXT = table.freeze({
	bot = "Patchwork Pilot · BOT",
	fallback = "Sky Race",
	fill = "0:%02d",
	go = "GO!",
	racer = "Racer %d",
	tod = "Track of the Day · %s",
})
local TEXT = RaceLobbyCard.TEXT
function RaceLobbyCard.clock(phase: string?, left: number): string
	if phase == "count" then
		return if left > 0 then tostring(math.ceil(left)) else TEXT.go
	end
	return string.format(TEXT.fill, math.max(0, math.ceil(left)))
end
function RaceLobbyCard.seats(ready: number?, of: number?): { any }
	local cap = if of and of > 0 then math.min(of, RaceLobbyCard.SEATS) else RaceLobbyCard.SEATS
	local humans = math.clamp(math.floor(ready or 0), 0, cap)
	local out = {}
	for i = 1, RaceLobbyCard.SEATS do
		local real = i <= humans
		local name = if real then string.format(TEXT.racer, i) else TEXT.bot
		out[i] = { real = real, name = name }
	end
	return out
end
function RaceLobbyCard.new(d: any)
	local rbx, Theme = d.rbx, d.theme
	local K, k = Theme.base, PaperKit.new({ rbx = rbx, theme = Theme, phone = d.phone })
	local UDim2 = rbx.UDim2
	local function at(o: any, x: number, y: number, w: number, h: number): any
		o.Position, o.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h) -- device-check: ignore (inside the slot-placed card)
		return o
	end
	local root = k.box(d.layer, K.paper, Theme.radius.large, Theme.stroke.regular)
	root.Name, root.Visible = "RaceLobbyCard", false
	d.fit(root, d.slots.raceLobby)
	local track = at(k.label(root, "heading", K.ink), 0.04, 0.03, 0.6, 0.19)
	track.Name, track.TextXAlignment, track.TextTruncate =
		"Track", rbx.Enum.TextXAlignment.Left, rbx.Enum.TextTruncate.AtEnd
	local countBox =
		at(k.box(root, K.accent, Theme.radius.small, Theme.stroke.hairline), 0.68, 0.04, 0.28, 0.19)
	countBox.Name = "Countdown"
	local count = at(k.label(countBox, "number", K.ink), 0, 0, 1, 1)
	count.Name = "Text"
	-- The daily banner over the seats: d.tod names today's pick (RaceTrackOfDay
	-- until the RaceTrackGen API lands).
	local tod = at(k.label(root, "label", K.chalk), 0.04, 0.24, 0.92, 0.11)
	tod.Name, tod.TextXAlignment, tod.TextTruncate =
		"TrackOfDay", rbx.Enum.TextXAlignment.Left, rbx.Enum.TextTruncate.AtEnd
	tod.Text = string.format(TEXT.tod, if d.tod then d.tod() else TEXT.fallback)
	local grid = at(k.box(root), 0.04, 0.36, 0.92, 0.6)
	grid.Name, grid.BackgroundTransparency = "Seats", 1
	for i = 1, RaceLobbyCard.SEATS do
		local cell = k.box(grid, K.kraft, Theme.radius.small, Theme.stroke.hairline)
		cell.Name = `Seat{i}`
		at(cell, ((i - 1) % 2) * 0.51, ((i - 1) // 2) * 0.25, 0.49, 0.24)
		local name = at(k.label(cell, "label", K.chalk), 0.02, 0, 0.96, 1)
		name.Name, name.TextXAlignment, name.TextTruncate =
			"Label", rbx.Enum.TextXAlignment.Left, rbx.Enum.TextTruncate.AtEnd
	end
	local api = { root = root }
	function api.render(state: any)
		local go = state and state.phase == "racing" and (state.left or -1) > -0.9
		if not state or (state.phase ~= "lobby" and state.phase ~= "count" and not go) then
			root.Visible = false
			return
		end
		root.Visible = true
		track.Text = d.trackName(state.track) or TEXT.fallback
		count.Text = if go then TEXT.go else RaceLobbyCard.clock(state.phase, state.left or 0)
		grid.Visible, tod.Visible = not go, not go
		local seats = RaceLobbyCard.seats(state.ready, state.of)
		for i = 1, RaceLobbyCard.SEATS do
			local cell, seat = grid[`Seat{i}`], seats[i]
			cell.BackgroundColor3 = k.hex(if seat.real then K.sky else K.kraft)
			cell.Label.Text = seat.name
			cell.Label.TextColor3 = k.hex(if seat.real then K.ink else K.chalk)
		end
	end
	return api
end
function RaceLobbyCard.mount(env: any)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local Framework, Sim = ReplicatedStorage.Framework, ReplicatedStorage.Simulator
	local Tracks = require(Sim.RaceTracks)
	local names = {}
	for _, track in Tracks do
		names[track.id] = track.name
	end
	local card = RaceLobbyCard.new({
		rbx = env.rbx,
		theme = require(Sim.Theme),
		phone = require(Framework.device.Device).read().smallScreen,
		layer = env.layers.get("Panels"),
		fit = require(Framework.device.Fit).apply,
		slots = require(Sim.Slots),
		trackName = function(id: string?)
			return id and names[id] or nil
		end,
		tod = function()
			local pick = require(Sim.RaceTrackOfDay).today()
			return pick and pick.name
		end,
	})
	local phase, ready, trackId, endsAt, racerCount = nil, 0, nil, 0, 0
	local function paint()
		local left = endsAt - os.clock()
		card.render({ phase = phase, left = left, ready = ready, of = racerCount, track = trackId })
	end
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		phase, trackId = state.phase, state.track or trackId
		ready, racerCount = state.ready or ready, state.of or racerCount
		if state.countdown then
			endsAt = os.clock() + state.countdown
		end
		paint()
	end)
	-- The countdown shows whole seconds, so a 5 Hz repaint keeps every value right while
	-- skipping the 55 no-op paints a second a per-frame loop ran (the sync still paints
	-- on each push).
	local since = RaceLobbyCard.PAINT_EVERY
	RunService.RenderStepped:Connect(function(dt)
		if phase ~= "lobby" and phase ~= "count" then
			return
		end
		since += dt
		if since < RaceLobbyCard.PAINT_EVERY then
			return
		end
		since = 0
		paint()
	end)
	return card
end
return table.freeze(RaceLobbyCard)
