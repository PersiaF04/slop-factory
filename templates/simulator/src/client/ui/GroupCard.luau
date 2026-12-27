--!strict
-- GroupCard (#1211): the Codes panel's group card: the club-banner medallion, what joining pays,
-- and one 44 pt button. Join opens Roblox's join prompt, Claim asks the server, a paid save
-- reads Claimed. A win pulses the card and flies paper discs into the medallion; a refusal
-- wobbles it and the line says why. The server checks membership and pays. `refresh` repaints
-- on GroupClaimed.
local IconArt = require("./IconArt")
local PaperKit = require("./PaperKit")

local GroupCard = {}

GroupCard.CONFETTI = 6 -- paper discs a paid claim flies in (FxPool caps coins at 8)
-- The button for each state: its fill token and CodeDesk.TEXT line.
GroupCard.LOOK = table.freeze({ join = "accent", claim = "buy", claimed = "kraft" })

export type Options = {
	desk: any, -- shared/CodeDesk
	icons: any, -- shared/Icons
	prize: any, -- Config.social.groupReward
	bind: (inst: any, signal: string, fn: (...any) -> ()) -> () -> (), -- returns a disconnect
	claim: () -> any, -- ClaimGroupReward:InvokeServer, pcall'd: the reply, or nil
	join: () -> (), -- the funnel, then GroupService:PromptJoinAsync, pcall'd (yields)
	member: () -> boolean?, -- the local player's IsInGroup, pcall'd
	claimed: () -> boolean, -- the "GroupClaimed" attribute
	spawn: (fn: () -> ()) -> (),
}

-- env: rbx, theme, motion, fx and phone, as init.client's env carries them.
function GroupCard.new(env: any, o: Options)
	local r, theme, motion, desk = env.rbx, env.theme, env.motion, o.desk
	local T, K, UDim2, Vector2 = desk.TEXT, theme.base, r.UDim2, r.Vector2
	local k = PaperKit.new({ rbx = r, theme = theme, phone = env.phone })
	local frame = k.box(nil, K.paper, theme.radius.large, theme.stroke.regular)
	frame.Name, frame.Size = "GroupCard", UDim2.fromScale(1, 0.4)
	local medal = IconArt.new({ rbx = r, motion = motion, theme = theme }, o.icons.ART.group)
	k.square(medal.frame, 0.7, 0.13, 0.5)
	medal.frame.Parent = frame
	local function text(name: string, role: string, y: number, h: number): any
		local l = k.label(frame, role, theme.textOn(K, "paper"))
		l.Name, l.Size, l.TextWrapped = name, UDim2.fromScale(0.44, h), true
		l.TextXAlignment = r.Enum.TextXAlignment.Left
		k.at(l, 0, 0, 0.26, 0, y, 0)
		local floor = r.Instance.new("UITextSizeConstraint")
		floor.MinTextSize, floor.Parent = theme.size(role, true), l -- never below 14
		return l
	end
	text("Title", "label", 0.12, 0.3).Text = T.group
	local line = text("Line", "body", 0.44, 0.46)
	local paid = string.format(T.groupBody, desk.prize(nil, o.prize) or "")
	local go = k.label(frame, "label", K.ink, "TextButton")
	go.Name, go.AutoButtonColor, go.BackgroundTransparency = "Go", false, 0
	go.Size = UDim2.fromScale(0.26, 0.56)
	k.at(go, 1, 0.5, 0.96, 0, 0.5, 0)
	k.corner(go, theme.radius.small)
	local rim = r.Instance.new("UIStroke") -- Border: Contextual would outline the words
	rim.ApplyStrokeMode, rim.Thickness = r.Enum.ApplyStrokeMode.Border, theme.stroke.regular
	rim.Color, rim.Parent = k.hex(K.ink), go
	local floor = r.Instance.new("UISizeConstraint")
	floor.MinSize, floor.Parent = Vector2.new(44, 44), go
	local drops = { motion.press(go) }

	local state, member, busy = "join", nil :: boolean?, false
	local function paint()
		local paidNow = state == "claimed" or o.claimed() -- the attribute may lag the reply
		state = if paidNow then "claimed" elseif member then "claim" else state
		local fill = GroupCard.LOOK[state]
		go.Text, go.BackgroundColor3 = (T :: any)[state], k.hex(K[fill])
		go.TextColor3 = k.hex(theme.textOn(K, fill))
		go.Active, go.Selectable = state ~= "claimed", state ~= "claimed"
		if state == "claimed" and line.Text == paid then
			line.Text = T.joined
		end
	end
	local function claim()
		local v = desk.verdict(o.claim())
		line.Text = v.text
		state = if v.ok or v.kind == "claimed" then "claimed" else state
		if v.ok then
			motion.scale(frame, "pulse")
			env.fx.coins(env.fx.centre(go), env.fx.centre(medal.frame), {
				count = GroupCard.CONFETTI,
				disc = K.premium,
				done = medal.bump,
			})
		elseif v.kind ~= "claimed" then
			medal.wobble()
		end
		if v.kind == "notMember" then
			state, member = "join", false
		end
	end
	local function tap()
		if busy or state == "claimed" then
			return
		end
		busy = true
		o.spawn(function()
			if state == "join" then
				o.join() -- yields until the prompt closes; the server checks the rest
				state = "claim"
				line.Text = paid
			else
				line.Text = T.wait
				claim()
			end
			busy = false
			paint()
		end)
	end
	table.insert(drops, o.bind(go, "Activated", tap))
	line.Text = paid
	paint()
	o.spawn(function() -- IsInGroup yields: off the mount path
		member = o.member()
		paint()
	end)

	local function destroy()
		for _, drop in drops do
			drop()
		end
		frame:Destroy()
	end
	return { frame = frame, refresh = paint, destroy = destroy }
end

return table.freeze(GroupCard)
