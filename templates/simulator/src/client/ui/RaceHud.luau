--!strict
-- RaceHud (#1756 R3, #1853): the top-centre race line — the lobby countdown, then
-- "Lap 2/3 · 2nd of 4" over the lap's pips; overtakes light a brief ▲/▼.
local RaceHud = {}

RaceHud.TEXT = table.freeze({
	lobby = "Race in 0:%02d · %d ready",
	lap = "Lap %d/%d",
	place = "%s of %d",
	go = "GO!",
})
local SUFFIX = table.freeze({ "st", "nd", "rd" })

local function ordinal(n: number): string
	return n .. (SUFFIX[n] or "th")
end

function RaceHud.new(d: any)
	local rbx, Theme, S, text = d.rbx, d.theme, d.S, RaceHud.TEXT
	local t, UDim2 = Theme.base, rbx.UDim2 -- device-check: ignore (art inside the slot)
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
		new("UITextSizeConstraint", { MinTextSize = 14 }, l)
		return l
	end

	local strip = new("Frame", {
		Name = "RaceHud",
		Visible = false,
		BackgroundColor3 = hex("paper"),
		BackgroundTransparency = 0,
	})
	d.fit(strip, d.slots.raceHud)
	strip.Parent = d.layer("Panels") -- the HUD layer hides for the run (#1862)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, strip)
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, strip)
	local lap = label(strip, {
		Name = "Lap",
		Size = UDim2.fromScale(0.5, 0.42),
		Position = UDim2.fromScale(0.03, 0.06), -- device-check: ignore (rows inside the slot strip)
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
	}, "number")
	-- The place badge: chalk on ink, outlined — reads at a glance mid-flight (#1862).
	local pos = label(strip, {
		Name = "Place",
		Size = UDim2.fromScale(0.36, 0.42),
		Position = UDim2.fromScale(0.52, 0.06), -- device-check: ignore (rows inside the slot strip)
		TextXAlignment = rbx.Enum.TextXAlignment.Center,
		BackgroundColor3 = hex("ink"),
		BackgroundTransparency = 0,
		TextColor3 = hex("chalk"),
	}, "number")
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, pos)
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.regular }, pos)
	local arrow = label(strip, {
		Name = "Arrow",
		Size = UDim2.fromScale(0.08, 0.42),
		Position = UDim2.fromScale(0.9, 0.06), -- device-check: ignore (rows inside the slot strip)
	})
	local pips = d.pips(rbx, Theme, S, strip) -- RacePips.build: the lap's dot row
	-- The 3-2-1 is big and centred on Panels, not a small digit in the strip (#1881).
	local go = label(d.layer("Panels"), {
		Name = "Go",
		Visible = false,
		TextScaled = true,
		TextColor3 = hex("accent"),
	}, "heading")
	new("UIStroke", { Color = hex("ink"), Thickness = Theme.stroke.bold }, go)
	local cap = go:FindFirstChildOfClass("UITextSizeConstraint")
	if cap then
		cap.MaxTextSize = Theme.size("heading", d.phone) * 3
	end
	d.fit(go, d.slots.raceCount)

	local lastPlace, arrowGen = 0, 0
	local api = {}
	function api.hide()
		strip.Visible, go.Visible, lastPlace = false, false, 0
	end
	function api.render(state: any)
		if state == nil then
			return api.hide()
		end
		local racing = state.phase == "racing"
		-- The strip shows the lobby line or the lap row; the count is only `go`.
		strip.Visible = state.phase == "lobby" or racing
		go.Visible = state.phase == "count"
		if state.phase == "lobby" then
			lap.Text = string.format(text.lobby, state.left or 0, state.ready or 0)
		elseif state.phase == "count" then
			local left = state.left or 0
			go.Text = if left > 0 then tostring(math.ceil(left)) else text.go
		end
		lap.Visible, pos.Visible, arrow.Visible, pips.row.Visible =
			state.phase == "lobby" or racing, racing, racing and arrow.Visible, racing
		if not racing then
			return
		end
		lap.Text = string.format(text.lap, math.min(state.lap or 1, S.LAPS), S.LAPS)
		pos.Text = string.format(text.place, ordinal(state.place or 1), state.of or 1)
		local p = state.place or 1
		if lastPlace ~= 0 and p ~= lastPlace then -- an overtake lights the arrow briefly
			local up = p < lastPlace
			arrow.Text, arrow.TextColor3 =
				if up then "▲" else "▼", hex(if up then "accent" else "close")
			arrow.Visible = true
			arrowGen += 1
			local gen = arrowGen
			d.delay(1.2, function()
				if arrowGen == gen then
					arrow.Visible = false
				end
			end)
		end
		lastPlace = p
		pips.set((state.next or 1) - 1)
	end
	return api
end

return RaceHud
