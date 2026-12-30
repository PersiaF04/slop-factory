--!strict
-- FriendsChip (#1212): the friends-in-server boost as a paper chip beside Train. The friends
-- medallion, then "+20% 2/3" (shared/FriendParty, from the server's "Friends" attribute: what
-- FriendBonus pays), and the invite envelope. The rim turns gold at the cap. A pennant tab
-- pops up on the top edge when Roblox party mates (Player.PartyId) share the server. A
-- counted friend joining flies paper confetti into the medallion. A tap or the gamepad
-- selection opens SocialService's invite prompt; the server logs the funnel, and only Roblox
-- join data pays an invite. Display only: no reward is decided here.
--
--   require(script.ui.FriendsChip).mount({ env = env, theme = SimTheme, icons = Icons,
--   	iconArt = IconArt, rules = FriendParty, spec = Config.social.friendBonus, player = player,
--   	players = Players, social = SocialService, remote = remotes.InvitePrompt, parent = gui,
--   	place = function(f) Fit.apply(f, slot) end, phone = Device.read().smallScreen })

local FriendsChip = {}

FriendsChip.RETRIES = 3 -- CanSendGameInviteAsync tries before the envelope stays hidden
FriendsChip.CONFETTI = 6 -- paper discs a friend joining flies in (FxPool caps at 8)

export type Options = {
	env: any, -- init.client's env: rbx, motion, fx
	theme: any, -- shared/Theme (tokens, font, size, stroke, radius)
	icons: any, -- shared/Icons
	iconArt: any, -- client/ui/IconArt
	rules: any, -- shared/FriendParty
	spec: any, -- Config.social.friendBonus
	player: any,
	players: any, -- Players: GetPlayers, PlayerAdded, PlayerRemoving
	social: any, -- SocialService
	remote: any, -- InvitePrompt ("open" | "sent"): funnel analytics only
	parent: any,
	place: (any) -> (), -- places the chip; the simulator draws it as a Friends tile instead
	phone: boolean?,
	onView: ((string) -> ())?, -- set, each new bonus text goes here too (a HUD tile that mirrors the chip)
	onInvite: ((boolean) -> ())?, -- set, told whether invites can open (a mirroring tile's gamepad reach)
	spawn: ((() -> ()) -> ())?, -- runs the invite check; task.spawn unless a spec runs it inline
}

function FriendsChip.mount(o: Options)
	local env, theme, rules = o.env, o.theme, o.rules
	local r, motion = env.rbx, env.motion
	local UDim2, Vector2, tokens = r.UDim2, r.Vector2, theme.base
	local conns: { any } = {}
	local function hex(token: string): any
		return r.Color3.fromHex(tokens[token])
	end
	local function inst(class: string, props: { [string]: any }, parent: any): any
		local x = r.Instance.new(class)
		for k, v in props do
			x[k] = v
		end
		x.Parent = parent
		return x
	end
	local function paper(frame: any, face: string, rim: string): any
		frame.BackgroundColor3, frame.BorderSizePixel = hex(face), 0
		inst("UICorner", { CornerRadius = r.UDim.new(0, theme.radius.small) }, frame)
		return inst("UIStroke", {
			ApplyStrokeMode = r.Enum.ApplyStrokeMode.Border,
			Color = hex(rim),
			Thickness = theme.stroke.regular,
		}, frame)
	end
	local function text(parent: any, role: string, surface: string): any
		local label = inst("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = r.Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			FontFace = theme.font(role, r.Font, r.Enum),
			TextSize = theme.size(role, o.phone),
			TextColor3 = r.Color3.fromHex(theme.textOn(tokens, surface)), -- readable on its face
		}, parent)
		inst("UITextSizeConstraint", { MinTextSize = theme.size(role, true) }, label)
		return label
	end
	local function row(parent: any)
		inst("UIListLayout", {
			FillDirection = r.Enum.FillDirection.Horizontal,
			VerticalAlignment = r.Enum.VerticalAlignment.Center,
			SortOrder = r.Enum.SortOrder.LayoutOrder,
			Padding = r.UDim.new(0.03, 0),
		}, parent)
	end
	local function medallion(name: string, parent: any, height: number, order: number): any
		local icon = o.iconArt.new({ rbx = r, motion = motion, theme = theme }, o.icons.ART[name])
		-- Square on the row's height (RelativeYY): no Scale width for an AutomaticSize row.
		icon.frame.SizeConstraint = r.Enum.SizeConstraint.RelativeYY
		icon.frame.Size, icon.frame.LayoutOrder = UDim2.fromScale(height, height), order
		icon.frame.Parent = parent
		return icon
	end

	local wrap = inst("Frame", { Name = "FriendsChip", BackgroundTransparency = 1 }, nil)
	o.place(wrap)
	inst("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, wrap) -- the touch floor
	local body = inst("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, wrap)
	local sheet = inst("Frame", { Size = UDim2.fromScale(1, 1) }, body)
	sheet.Position = UDim2.fromScale(0, 0.1) -- device-check: ignore (the under-sheet's drop)
	paper(sheet, "kraft", "ink") -- the darker sheet under the chip: cut card lifted off the HUD
	local chip = inst(
		"TextButton",
		{ Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1) },
		body
	)
	local rim = paper(chip, "paper", "ink")
	inst("UIGradient", { -- top-lit fibre, a multiply so the paper token keeps its hue
		Rotation = 90,
		Color = r.ColorSequence.new(
			hex("chalk"),
			r.Color3.fromHex(theme.mix(tokens.chalk, tokens.ink, 0.12))
		),
	}, chip)
	inst(
		"UIPadding",
		{ PaddingLeft = r.UDim.new(0.04, 0), PaddingRight = r.UDim.new(0.04, 0) },
		chip
	)
	row(chip)
	local friends = medallion("friends", chip, 0.84, 1)
	local label = text(chip, "number", "paper")
	label.LayoutOrder = 2
	local invite = medallion("invite", chip, 0.72, 3)
	invite.frame.Visible = false
	-- The party pennant: a tab on the chip's top edge, so it never squeezes the row.
	local tab = inst("Frame", {
		AnchorPoint = Vector2.new(0, 0.7),
		AutomaticSize = r.Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 0.6),
		Position = UDim2.fromScale(0.06, 0), -- device-check: ignore (chrome on the slot-placed chip)
		Visible = false,
		ZIndex = 2,
	}, body)
	paper(tab, "accent", "ink")
	inst("UIPadding", { PaddingRight = r.UDim.new(0, theme.radius.small) }, tab)
	row(tab)
	medallion("party", tab, 1, 1)
	local mates = text(tab, "label", "accent")
	mates.LayoutOrder = 2
	wrap.Parent = o.parent
	table.insert(conns, motion.press(chip, body))

	local last: any = nil
	local function refresh()
		local view = rules.view(o.spec, o.player:GetAttribute("Friends"))
		label.Text = view.text
		if o.onView then
			o.onView(view.text)
		end
		rim.Color = hex(if view.full then "premium" else "ink")
		rim.Thickness = if view.full then theme.stroke.bold else theme.stroke.regular
		local change = rules.change(last, view)
		last = view
		if change == "up" then
			motion.scale(body, "pulse")
			local fx = env.fx
			fx.coins(fx.centre(chip), fx.centre(friends.frame), {
				count = FriendsChip.CONFETTI,
				disc = tokens.premium,
				done = friends.bump,
			})
		elseif change == "down" then
			friends.wobble()
		end
	end
	table.insert(conns, o.player:GetAttributeChangedSignal("Friends"):Connect(refresh))
	refresh()

	-- Party mates here: PartyId is "" outside a party, and pcall'd where the API is missing.
	local watching: { [any]: any } = {}
	local function partyOf(p: any): any
		local ok, id = pcall(function()
			return p.PartyId
		end)
		return if ok then id else nil
	end
	local function refreshParty(leaving: any?)
		local ids = {}
		for _, other in o.players:GetPlayers() do
			local id = other ~= o.player and other ~= leaving and partyOf(other)
			if id then
				table.insert(ids, id)
			end
		end
		local n = rules.partySize(partyOf(o.player), ids)
		mates.Text = string.format(rules.TEXT.party, n)
		local was = tab.Visible
		tab.Visible = n > 0
		if tab.Visible and not was then
			motion.open(tab) -- the pennant pops up
		end
	end
	local function watch(p: any)
		local ok, signal = pcall(p.GetPropertyChangedSignal, p, "PartyId")
		if ok then
			watching[p] = signal:Connect(function()
				refreshParty()
			end)
		end
	end
	for _, p in o.players:GetPlayers() do
		watch(p)
	end
	table.insert(
		conns,
		o.players.PlayerAdded:Connect(function(p)
			watch(p)
			refreshParty()
		end)
	)
	table.insert(
		conns,
		o.players.PlayerRemoving:Connect(function(p)
			if watching[p] then
				watching[p]:Disconnect()
				watching[p] = nil
			end
			refreshParty(p)
		end)
	)
	refreshParty()

	-- The invite: CanSendGameInviteAsync yields and can error, so it retries off the mount path.
	local canInvite, prompting = false, false
	local function checkInvite()
		for attempt = 1, FriendsChip.RETRIES do
			local ok, can = pcall(o.social.CanSendGameInviteAsync, o.social, o.player)
			if ok then
				canInvite = can == true
				invite.frame.Visible, chip.Selectable = canInvite, canInvite
				if o.onInvite then
					o.onInvite(canInvite)
				end
				return
			end
			task.wait(attempt * 2)
		end
	end
	chip.Selectable = false -- device-check: ignore (flips on when the invite check lands)
	if o.spawn then
		o.spawn(checkInvite)
	else
		task.spawn(checkInvite)
	end
	-- A tap: the invite prompt when it can open, else a wobble. The chip's tap, or a tile's.
	local function inviteNow()
		if not canInvite or prompting then
			friends.wobble()
			return
		end
		invite.bump()
		o.remote:FireServer("open")
		prompting = pcall(o.social.PromptGameInvite, o.social, o.player)
	end
	table.insert(
		conns,
		chip.Activated:Connect(function()
			inviteNow()
		end)
	)
	table.insert(
		conns,
		o.social.GameInvitePromptClosed:Connect(function(who: any, ids: any)
			if who == o.player then
				prompting = false
				if type(ids) == "table" and #ids > 0 then
					o.remote:FireServer("sent")
					invite.bump()
				end
			end
		end)
	)

	return {
		frame = wrap,
		invite = inviteNow,
		destroy = function()
			for _, c in conns do
				if type(c) == "function" then
					c()
				else
					c:Disconnect()
				end
			end
			for _, c in watching do
				c:Disconnect()
			end
			wrap:Destroy()
		end,
	}
end

return table.freeze(FriendsChip)
