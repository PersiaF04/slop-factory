--!strict
-- RaceHud (#1756 R3, #1853, relayout #1862): the race line lives in the Roblox top
-- bar's strip — Persia's call: nothing may obscure the centre of the view. Right of
-- Roblox's buttons a ~34 px row holds the place badge, the Lap chip and the lap's
-- pips; the lobby countdown and the "Overtake!" toast sit on it too. The 3-2-1 is
-- the only centre-screen element, flagged KitTransient, and pops off at GO.
local RaceHud = {}

RaceHud.TEXT = table.freeze({
	lobby = "Race in 0:%02d · %d ready",
	lap = "Lap %d/%d",
	go = "GO!",
	up = "▲ Overtake!",
	down = "▼ Overtaken!",
	missed = "Missed ring ↺",
	wrongWay = "Wrong way",
	returnTo = "Return to course %d",
	arrow = "▲",
})
RaceHud.RACERS = 8
local SUFFIX = table.freeze({ "st", "nd", "rd" })

local function ordinal(n: number): string
	return n .. (SUFFIX[n] or "th")
end

function RaceHud.new(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, RaceHud.TEXT
	local t, UDim2 = Theme.base, rbx.UDim2 -- device-check: ignore (the row is px art in the strip)
	local function hex(k: string): any
		return rbx.Color3.fromHex(t[k])
	end
	local function new(class: string, props: { [string]: any }, parent: any): any
		local o = rbx.Instance.new(class)
		for k, v in props do
			o[k] = v
		end
		o.Parent = parent
		return o
	end
	local function label(parent: any, props: { [string]: any }, role: string?): any
		local l = new("TextLabel", props, parent)
		l.BackgroundTransparency = props.BackgroundTransparency or 1
		l.TextStrokeTransparency, l.TextColor3 = 1, props.TextColor3 or hex("ink")
		l.FontFace = Theme.font(role or "label", rbx.Font, rbx.Enum)
		l.TextSize = Theme.size(role or "label", d.phone)
		new("UITextSizeConstraint", { MinTextSize = 12 }, l)
		return l
	end
	local function plate(o: any, thick: number?)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, o)
		new("UIStroke", { Color = hex("ink"), Thickness = thick or Theme.stroke.regular }, o)
	end

	-- The strip row: 16 px in from the TopbarSafeInsets edge, centred in the 58 px bar.
	-- Content sizes are Offset px — phone px are device-independent (the layout standard).
	local row = new("Frame", {
		Name = "RaceRow",
		Visible = false,
		Size = UDim2.fromOffset(268, 34), -- device-check: ignore (content sizes are Offset px per the strip layout)
		Position = UDim2.fromOffset(16, 12), -- device-check: ignore (the strip row, px per the standard)
		BackgroundTransparency = 1,
	})
	row.Parent = d.layer("Topbar")
	-- iPad (#1902 R7): the strip row takes the device scale — tablet 1.7.
	local rowScale = new("UIScale", { Name = "Scale", Scale = 1 }, row)
	local badge = label(row, {
		Name = "Place",
		Size = UDim2.fromOffset(46, 34), -- device-check: ignore (content sizes are Offset px per the strip layout)
		Text = "",
		BackgroundColor3 = hex("accent"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"),
	}, "heading")
	plate(badge)
	local lap = label(row, {
		Name = "Lap",
		Size = UDim2.fromOffset(64, 26), -- device-check: ignore (content sizes are Offset px per the strip layout)
		Position = UDim2.fromOffset(52, 4), -- device-check: ignore (the lap chip)
		BackgroundColor3 = hex("kraft"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"),
	})
	plate(lap, Theme.stroke.hairline)
	-- The lobby chip hangs BELOW the strip like the toast: in the strip it hid
	-- under the TopbarPlus menu icons, which show through the lobby phase (#1902
	-- R8). The toast only fires while racing, so the two never share the spot.
	local lobby = label(d.layer("Topbar"), {
		Name = "RaceLobby",
		Visible = false,
		Size = UDim2.fromOffset(230, 26), -- device-check: ignore (content sizes are Offset px per the strip layout)
		Position = UDim2.fromOffset(16, 54), -- device-check: ignore (under the strip, clear of the menu)
		BackgroundColor3 = hex("paper"),
		BackgroundTransparency = 0,
	})
	plate(lobby, Theme.stroke.hairline)
	local lobbyScale = new("UIScale", { Name = "Scale", Scale = 1 }, lobby)
	local pips = d.pips(rbx, Theme, S, row) -- RacePips.build: the lap's 8 px dots
	pips.row.Position = UDim2.fromOffset(122, 13) -- device-check: ignore (the pips after the chips)
	-- The toast hangs below the 58 px strip (children draw past it), short and fading.
	local toast = label(d.layer("Topbar"), {
		Name = "RaceToast",
		Visible = false,
		Size = UDim2.fromOffset(200, 22), -- device-check: ignore (content sizes are Offset px per the strip layout)
		Position = UDim2.fromOffset(16, 54), -- device-check: ignore (under the strip row)
		TextColor3 = hex("chalk"),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
	}, "number")
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, toast)
	local toastScale = new("UIScale", { Name = "Scale", Scale = 1 }, toast)

	-- The 3-2-1 is the only centre-screen element; KitTransient marks it for the sweep,
	-- and it pops off about a second after GO.
	local go = label(d.layer("Panels"), {
		Name = "Go",
		Visible = false,
		TextScaled = true,
		TextColor3 = hex("accent"),
	}, "heading")
	go:SetAttribute("KitTransient", true)
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.bold }, go)
	local cap = go:FindFirstChildOfClass("UITextSizeConstraint")
	if cap then
		cap.MaxTextSize = Theme.size("heading", d.phone) * 3
	end
	d.fit(go, d.slots.raceCount)

	-- Sky Race overlay on Game (never HUD): minimap strip + off-course alerts.
	local V2, UDim, topC = rbx.Vector2, rbx.UDim, rbx.Vector2.new(0.5, 0)
	local overlay = new("Frame", {
		Name = "RaceOverlay",
		Visible = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, d.layer("Game"))
	-- The racer strip is a slim bar hung under the strip row — it shares the row's
	-- scale and show/hide, no second dot row floating mid-screen (#1902 R11).
	local minimap = new("Frame", {
		Name = "RaceMinimap",
		AnchorPoint = V2.new(0, 0),
		Position = UDim2.fromOffset(0, 36), -- device-check: ignore (px strip art like the row)
		Size = UDim2.fromOffset(268, 6), -- device-check: ignore (the slim dot bar)
		BackgroundColor3 = hex("ink"),
		BackgroundTransparency = 0.35,
	}, row)
	plate(minimap, Theme.stroke.hairline)
	local dots = {}
	for i = 1, RaceHud.RACERS do
		local dot = new("Frame", {
			Name = `RacerDot{i}`,
			AnchorPoint = V2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.05, 0.5), -- device-check: ignore (a dot slides along the bar)
			Size = UDim2.fromScale(0.032, 0.72), -- device-check: ignore (px dot art in the strip)
			BackgroundColor3 = hex("sky"),
		}, minimap)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		new("UIAspectRatioConstraint", { AspectRatio = 1 }, dot)
		dots[i] = dot
	end
	-- One small banner at a time in the top band — never the centre of the view
	-- (#1902 R11: missed + wrong-way stacked mid-screen before).
	local alerts = new("Frame", {
		Name = "RaceAlerts",
		AnchorPoint = topC,
		Position = UDim2.fromScale(0.5, 0.02), -- device-check: ignore (the top band, not a panel slot)
		Size = UDim2.fromScale(0.34, 0.16), -- device-check: ignore (the top band, not a panel slot)
		BackgroundTransparency = 1,
	}, overlay)
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Vertical,
		HorizontalAlignment = rbx.Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.04, 0),
	}, alerts)
	local function alert(name: string, w: number, bg: string, fg: string, txt: string): any
		local b = label(alerts, {
			Name = name,
			Visible = false,
			Size = UDim2.fromScale(w, 0.24),
			BackgroundColor3 = hex(bg),
			BackgroundTransparency = 0,
			TextColor3 = hex(fg),
			Text = txt,
		})
		local c = b:FindFirstChildOfClass("UITextSizeConstraint")
		if c then
			c.MinTextSize = 14
		end
		plate(b, Theme.stroke.hairline)
		return b
	end
	local missedB = alert("MissedBanner", 0.84, "accent", "chalk", text.missed)
	local wrongB = alert("WrongWayBanner", 0.7, "close", "chalk", text.wrongWay)
	local retB = alert("ReturnCountdown", 0.94, "ink", "premium", "")
	local arrow = label(alerts, {
		Name = "RingArrow",
		Visible = false,
		Size = UDim2.fromScale(0.18, 0.24),
		TextColor3 = hex("accent"),
		Text = text.arrow,
	}, "heading")
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, arrow)

	local function updateDots(state: any)
		local list = state.racers or state.order
		local n = math.clamp(if list then #list else state.of or RaceHud.RACERS, 1, RaceHud.RACERS)
		local myU, myP = ((state.next or 1) - 1) / S.CHECKPOINTS, math.clamp(state.place or 1, 1, n)
		for i = 1, RaceHud.RACERS do
			local dot = dots[i]
			dot.Visible = i <= n
			if i <= n then
				local u, me = 0, i == myP
				if list then
					local e = list[i]
					u = if type(e) == "table" then ((e.next or 1) - 1) / S.CHECKPOINTS else e % 1
					me = type(e) == "table" and e.self == true
				elseif state.phase == "racing" then
					u = (myU + (myP - i) * 0.06) % 1
				end
				dot.Position = UDim2.fromScale(0.05 + u * 0.9, 0.5) -- device-check: ignore (a dot slides per frame)
				dot.BackgroundColor3, dot.ZIndex =
					hex(if me then "accent" else "sky"), if me then 3 else 2
			end
		end
	end

	local lastPlace, toastGen, goGen, live, nextCp = 0, 0, 0, false, 1
	local api = {}
	function api.hide()
		row.Visible, go.Visible, toast.Visible, lobby.Visible, lastPlace =
			false, false, false, false, 0
		live, overlay.Visible = false, false
		missedB.Visible, wrongB.Visible, retB.Visible, arrow.Visible = false, false, false, false
	end
	function api.step(clock: number)
		pips.step(clock) -- the next checkpoint's dot pulses
		local read = if live then d.attr else nil
		-- The tutorial teaches steering into the same frame the flags fire on —
		-- hush them while it runs; wrong way outranks a miss (#1902 R11).
		local tut = read ~= nil and read("RaceTutorial") == true
		local missed = read ~= nil and read("RaceMissed") == true and not tut
		local wrong = read ~= nil and read("RaceWrongWay") == true and not tut
		local ret = if read then read("RaceReturn") else nil
		local hasRet = type(ret) == "number"
		wrongB.Visible = wrong
		missedB.Visible = missed and not wrong
		retB.Visible = hasRet
		if hasRet then
			retB.Text = string.format(text.returnTo, math.max(1, math.ceil(ret)))
		end
		local guide = missed or wrong or hasRet
		arrow.Visible = guide
		if guide and d.ringAngle then
			arrow.Rotation = d.ringAngle(nextCp)
		end
	end
	function api.render(state: any)
		if d.scale then -- the device scale can change on a rotate mid-race (#1902 R7)
			local s = math.max(1, d.scale())
			rowScale.Scale, toastScale.Scale, lobbyScale.Scale = s, s, s
		end
		if state == nil then
			return api.hide()
		end
		local racing = state.phase == "racing"
		local active = state.phase == "count" or racing
		live, overlay.Visible = racing, active
		if active then
			updateDots(state)
		end
		row.Visible = racing
		lobby.Visible, badge.Visible, lap.Visible, pips.row.Visible =
			state.phase == "lobby", racing, racing, racing
		if state.phase == "lobby" then
			lobby.Text = string.format(text.lobby, state.left or 0, state.ready or 0)
			return
		elseif state.phase == "count" then
			local left = state.left or 0
			go.Text, go.Visible = if left > 0 then tostring(math.ceil(left)) else text.go, true
			if left <= 0 then -- GO pops off ~0.9 s into the run
				goGen += 1
				local gen = goGen
				d.delay(0.9, function()
					if goGen == gen then
						go.Visible = false
					end
				end)
			end
			return
		elseif not racing then
			return
		end
		nextCp = math.clamp(state.next or 1, 1, S.CHECKPOINTS)
		-- Racing can land between the last count tick and GO, stranding a digit (#1902):
		-- flip it to GO and let the same pop-off clear it.
		if go.Visible and go.Text ~= text.go then
			go.Text = text.go
			goGen += 1
			local gen = goGen
			d.delay(0.9, function()
				if goGen == gen then
					go.Visible = false
				end
			end)
		end
		badge.Text = ordinal(state.place or 1)
		lap.Text = string.format(text.lap, math.min(state.lap or 1, S.LAPS), S.LAPS)
		local p = state.place or 1
		if lastPlace ~= 0 and p ~= lastPlace then -- an overtake toasts under the row
			toast.Text = if p < lastPlace then text.up else text.down
			toast.Visible = true
			toastGen += 1
			local gen = toastGen
			d.delay(1.2, function()
				if toastGen == gen then
					toast.Visible = false
				end
			end)
		end
		lastPlace = p
		pips.set((state.next or 1) - 1)
	end
	return api
end

return RaceHud
