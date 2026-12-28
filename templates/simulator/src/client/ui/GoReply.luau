--!strict
-- The Go reply toast (#1756 U1): the server answers every GoMinigame tap with a GoReply
-- remote event — ok, or a refusal naming why. ok=false drops a paper pill in the mgReply
-- slot under the notice line, its line from MinigameSession.TEXT: `closed` ticks an
-- opensIn countdown and offers the board's Notify-me RSVP chip, `locked` names the zone
-- it waits behind, `cooldown` counts its seconds down. ok or an unknown why folds it.
-- Fully dep-injected (Lune-safe); the M1 lane wires the one mount line.
local GoReply = {}

local HOLD = 5 -- seconds a plain reason (missing / nopad / nochar / locked) stays up

-- The medallion a refusal leads with, by why: a clock for waits, the padlock behind a
-- zone, the mallet while the pad's still being built.
local ICONS = {
	missing = "static",
	cooldown = "clock",
	closed = "clock",
	locked = "padlock",
	nopad = "hammer",
	nochar = "friends",
}

function GoReply.mount(d: any)
	local rbx, Theme, tokens = d.rbx, d.Theme, d.tokens
	local UDim2, Vector2, hex = rbx.UDim2, rbx.Vector2, rbx.Color3.fromHex
	local function new(class: string, props: { [string]: any }, parent: any): any
		local inst = rbx.Instance.new(class)
		for k, v in props do
			inst[k] = v
		end
		inst.Parent = parent
		return inst
	end

	-- A paper pill on a kraft sheet (the afk banner's shape) under the notice line.
	local root =
		new("Frame", { Name = "GoReply", BackgroundTransparency = 1, Visible = false }, d.layer)
	d.Fit.apply(root, d.slot)
	-- 44 px floor: the landscape pill is a 27 px sliver at 0.07 of 390 (12-28 capture).
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, root)
	local face
	for i, tone in { "kraft", "paper" } do
		face = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, if i == 1 then 3 else 0), -- device-check: ignore (the sheet's drop)
			BackgroundColor3 = hex(tokens[tone]),
		}, root)
		new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, face)
		if i == 2 then
			new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, face)
		end
	end
	-- The pill's inside is a row (AchievementCard's shape): the reason's medallion, then the
	-- line flexed to the space it leaves, then the RSVP chip at the right end.
	local gap = rbx.UDim.new(0, Theme.radius.small)
	new("UIPadding", { PaddingLeft = gap, PaddingRight = gap }, face)
	new("UIListLayout", {
		FillDirection = rbx.Enum.FillDirection.Horizontal,
		VerticalAlignment = rbx.Enum.VerticalAlignment.Center,
		SortOrder = rbx.Enum.SortOrder.LayoutOrder,
		Padding = gap,
	}, face)

	-- The reason's medallion: a square off the pill's height, first in the row.
	local iconHost = new("Frame", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.68, 0.68),
		SizeConstraint = rbx.Enum.SizeConstraint.RelativeYY, -- square off the pill's height
		LayoutOrder = 1,
	}, face)

	-- The line itself: the heading face in dark ink at ~60% of the pill's height.
	local line = new("TextLabel", {
		Name = "Line",
		Size = UDim2.fromScale(0, 0.6),
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		FontFace = Theme.font("heading", rbx.Font, rbx.Enum),
		TextScaled = true,
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
		TextXAlignment = rbx.Enum.TextXAlignment.Left,
		TextTruncate = rbx.Enum.TextTruncate.AtEnd,
	}, face)
	new("UIFlexItem", { FlexMode = rbx.Enum.UIFlexMode.Fill }, line) -- the width the rest leave
	new("UITextSizeConstraint", {
		MinTextSize = 14,
		MaxTextSize = Theme.size("heading", d.phone),
	}, line)

	-- The Notify chip inside the pill's right end: `closed` offers the board's RSVP.
	local notify = new("TextButton", {
		Name = "Notify",
		Visible = false,
		Size = UDim2.new(0, 64, 0.78, 0), -- device-check: ignore ("Notify" at the 14 pt floor)
		LayoutOrder = 3,
		BackgroundColor3 = hex(tokens.accent),
		FontFace = Theme.font("body", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "accent")),
		TextTruncate = rbx.Enum.TextTruncate.AtEnd,
		Text = d.text.notify or "",
	}, face)
	new("UITextSizeConstraint", { MinTextSize = 14 }, notify)
	new("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, notify)
	new("UICorner", { CornerRadius = rbx.UDim.new(0, Theme.radius.small) }, notify)
	new("UIStroke", { Color = hex(tokens.ink), Thickness = Theme.stroke.regular }, notify)
	if d.tap then
		d.tap(notify, function()
			if d.notify then
				d.notify()
			end
		end)
	end

	local api = {}
	local kind, base, endsAt = nil :: string?, nil :: string?, nil :: number?
	local iconNow: any = nil
	local function fold()
		root.Visible, notify.Visible = false, false
		if iconNow then
			iconNow:Destroy()
			iconNow = nil
		end
	end
	local function refresh() -- repaint the line; fold when the countdown ends
		local left = endsAt and math.ceil(endsAt - d.now())
		if left and left <= 0 then
			fold()
			return
		end
		-- `closed` drops its tail while the countdown shows: "Opens in 3:12" already says it
		-- (12-28 capture); `cooldown`'s timer keeps its reason, plain reasons show theirs.
		line.Text = if kind == "closed" and left
			then d.opensIn(left)
			elseif kind == "cooldown" and left then string.format(
				`{base} · %d:%02d`,
				left // 60,
				left % 60
			)
			else base
	end
	function api.render(answer: any)
		local why = answer and not answer.ok and answer.why
		if not why or not d.text[why] then
			fold()
			return
		end
		d.Fit.apply(root, d.slot) -- re-fit: the slot may have been resized since mount
		kind = why
		base = if why == "locked" and answer.unlock
			then string.format(d.text.lockedZone, d.zone(answer.unlock))
			else d.text[why]
		local left = (why == "closed" or why == "cooldown") and answer.left
		endsAt = d.now() + (if type(left) == "number" then left else HOLD)
		-- The RSVP chip only exists while the board published an event to RSVP to.
		local notifyOn = why == "closed"
			and d.notify ~= nil
			and d.eventId ~= nil
			and d.eventId() ~= nil
		notify.Visible = notifyOn -- the list layout flexes the line around it
		if iconNow then
			iconNow:Destroy()
			iconNow = nil
		end
		if d.icon then
			iconNow = d.icon(ICONS[why] or "static")
			iconNow.Position = UDim2.fromScale(0, 0) -- device-check: ignore (inside the pill's icon square)
			iconNow.Size = UDim2.fromScale(1, 1)
			iconNow.Parent = iconHost
		end
		root.Visible = true
		if d.motion then
			d.motion.scale(root, "open") -- pops in 0.85 -> 1, skipped under ReducedMotion
		end
		refresh()
	end
	api.tick = refresh
	-- The live wiring, when the deps carry it: the remote answers taps, the tick counts down.
	local remote = d.remote and d.remote()
	if remote then
		remote.OnClientEvent:Connect(function(answer: any)
			api.render(answer)
			if d.replied then
				d.replied(answer)
			end
		end)
	end
	if d.every then
		d.every(api.tick)
	end
	return api
end

-- The live game's side: Theme/Slots/MinigameSession from ReplicatedStorage, the GoReply
-- remote, the server's clock, and the NotifyMe RSVP on the closed chip.
function GoReply.roblox(env: any): any
	local RS = game:GetService("ReplicatedStorage")
	local Sim, Framework = RS.Simulator, RS.Framework
	local Theme: any = require(Sim.Theme)
	local Session, Config = require(Sim.MinigameSession), require(Sim.Config)
	local IconArt, Icons = require(script.Parent.IconArt) :: any, require(Sim.Icons) :: any
	local social = game:GetService("SocialService")
	return {
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		icon = function(name: string): any -- a reason medallion (shared/Icons)
			return IconArt.new(
				{ rbx = env.rbx, motion = env.motion, theme = Theme },
				Icons.ART[name] or Icons.ART.breeze
			).frame
		end,
		phone = require(Framework.device.Device).read().smallScreen,
		Fit = require(Framework.device.Fit),
		slot = require(Sim.Slots).mgReply,
		layer = env.layers.get("HUD"),
		text = Session.TEXT,
		opensIn = Session.opensIn,
		zone = function(id: any): string -- Config names the zone a GoReply's unlock names
			for _, zone in (Config.zones or {}) :: { any } do
				if zone.id == id then
					return zone.name
				end
			end
			return tostring(id)
		end,
		now = function(): number
			return math.floor(workspace:GetServerTimeNow())
		end,
		every = function(fn: () -> ())
			task.spawn(function()
				while true do
					task.wait(1)
					fn()
				end
			end)
		end,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		remote = function(): RemoteEvent?
			return RS:WaitForChild("Remotes"):WaitForChild("GoReply", 10) :: RemoteEvent?
		end,
		eventId = function(): string? -- the board's RSVP event, when it published one
			local id = workspace:GetAttribute("NextUpdateEvent")
			return if type(id) == "string" then id else nil
		end,
		notify = function() -- the update board's RSVP (client/ui/NotifyMe's action)
			local id = workspace:GetAttribute("NextUpdateEvent")
			if type(id) == "string" then
				pcall(social.PromptRSVPToEventAsync, social, id)
			end
		end,
	}
end

return GoReply
