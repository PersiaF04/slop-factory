--!strict
-- The Go reply toast (#1756 U1): the server answers every GoMinigame tap with a GoReply
-- remote event — ok, or a refusal naming why. ok=false drops a paper pill in the mgReply
-- slot under the notice line, its line from MinigameSession.TEXT: `closed` ticks an
-- opensIn countdown and offers the board's Notify-me RSVP chip, `locked` names the zone
-- it waits behind, `cooldown` counts its seconds down. ok or an unknown why folds it.
-- Fully dep-injected (Lune-safe); the M1 lane wires the one mount line.
local GoReply = {}

local HOLD = 5 -- seconds a plain reason (missing / nopad / nochar / locked) stays up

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
	local line = new("TextLabel", {
		Name = "Line",
		Size = UDim2.fromScale(0.94, 0.9),
		Position = UDim2.fromScale(0.03, 0.05), -- device-check: ignore (inside the pill)
		BackgroundTransparency = 1,
		FontFace = Theme.font("body", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "paper")),
		TextTruncate = rbx.Enum.TextTruncate.AtEnd,
	}, face)

	-- The Notify-me chip under the pill: `closed` offers the board's RSVP (NotifyMe's action).
	local notify = new("TextButton", {
		Name = "Notify",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 6), -- device-check: ignore (hung under the pill)
		Size = UDim2.fromOffset(120, 44), -- device-check: ignore (the touch floor, declared)
		BackgroundColor3 = hex(tokens.accent),
		FontFace = Theme.font("body", rbx.Font, rbx.Enum),
		TextSize = Theme.size("body", d.phone),
		TextColor3 = hex(Theme.textOn(tokens, "accent")),
		Text = d.text.notify or "",
	}, root)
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
	local function refresh() -- repaint the line; fold when the countdown ends
		local left = endsAt and math.ceil(endsAt - d.now())
		if left and left <= 0 then
			root.Visible, notify.Visible = false, false
			return
		end
		local suffix = ""
		if kind == "closed" and left then
			suffix = ` · {d.opensIn(left)}`
		elseif kind == "cooldown" and left then
			suffix = string.format(" · %d:%02d", left // 60, left % 60)
		end
		line.Text = `{base}{suffix}`
	end
	function api.render(answer: any)
		local why = answer and not answer.ok and answer.why
		if not why or not d.text[why] then
			root.Visible, notify.Visible = false, false
			return
		end
		kind = why
		base = if why == "locked" and answer.unlock
			then string.format(d.text.lockedZone, d.zone(answer.unlock))
			else d.text[why]
		local left = (why == "closed" or why == "cooldown") and answer.left
		endsAt = d.now() + (if type(left) == "number" then left else HOLD)
		notify.Visible = why == "closed" and d.notify ~= nil
		root.Visible = true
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
	local social = game:GetService("SocialService")
	return {
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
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
		notify = function() -- the update board's RSVP (client/ui/NotifyMe's action)
			local id = workspace:GetAttribute("NextUpdateEvent")
			if type(id) == "string" then
				pcall(social.PromptRSVPToEventAsync, social, id)
			end
		end,
	}
end

return GoReply
