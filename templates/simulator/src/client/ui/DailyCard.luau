--!strict
-- DailyCard (#1756 U-DAILY): hub card for Daily Kite + Track of the Day; Theme tokens + 44pt targets.
-- The streak row rides the server's StreakSync view: a paper flame lit while the streak is
-- protected, today's claimable reward or tomorrow's preview, and a Claim button that sends
-- the ClaimStreak intent. A claim that lands slams the row and pulses the flame (Motion).
local TicketArt = require("./TicketArt")

local DailyCard = {}
function DailyCard.new(d: any)
	local rbx, Theme, Daily = d.rbx, d.Theme, d.DailyPick
	local tok, U2, Enum, UDim, Vector2 =
		d.tokens or Theme.base, rbx.UDim2, rbx.Enum, rbx.UDim, rbx.Vector2
	local hex, phone, T, names, cur =
		rbx.Color3.fromHex, d.phone == true, Daily.TEXT, {}, nil :: any
	for _, r in (d.list and d.list.TEXT and d.list.TEXT.rows) or {} do
		names[r[1]] = r[2]
	end
	local function mk(class: string, p: any, name: string?): any
		local i = rbx.Instance.new(class)
		i.Name, i.Parent = name or class, p
		return i
	end
	local function box(p: any, r: number, w: number)
		mk("UICorner", p).CornerRadius = UDim.new(0, r)
		local s = mk("UIStroke", p)
		s.Color, s.Thickness = hex(tok.ink), w
	end
	local function lbl(p: any, n: string, role: string, bg: string, sz: any, pos: any): any
		local l = mk("TextLabel", p, n)
		l.Size, l.Position, l.BackgroundTransparency = sz, pos, 1
		l.FontFace, l.TextSize, l.TextColor3 =
			Theme.font(role, rbx.Font, Enum), Theme.size(role, phone), hex(Theme.textOn(tok, bg))
		l.TextXAlignment, l.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
		mk("UITextSizeConstraint", l).MinTextSize = 14
		return l
	end
	local root = mk("Frame", d.parent, "DailyCard")
	root.Size, root.AutomaticSize, root.BackgroundColor3 =
		U2.fromScale(1, 0), Enum.AutomaticSize.Y, hex(tok.paper)
	box(root, Theme.radius.large, Theme.stroke.regular)
	local rl = mk("UIListLayout", root)
	rl.Padding, rl.SortOrder = UDim.new(0, 6), Enum.SortOrder.LayoutOrder
	local _ = d.Fit and d.slot and d.Fit.apply(root, d.slot)
	local head = mk("Frame", root, "Header")
	head.Size, head.BackgroundTransparency, head.LayoutOrder = U2.new(1, 0, 0, 26), 1, 1
	lbl(head, "Title", "heading", "paper", U2.fromScale(0.55, 1), U2.new()).Text = T.title
	local timer = lbl(head, "Reset", "label", "paper", U2.fromScale(0.45, 1), U2.fromScale(0.55, 0)) -- device-check: ignore (header)
	timer.TextXAlignment = Enum.TextXAlignment.Right
	local function makeRow(cfg: { any })
		local row = mk("Frame", root, cfg[1])
		row.Size, row.BackgroundColor3, row.LayoutOrder = U2.new(1, 0, 0, 72), hex(tok.sky), cfg[2]
		box(row, Theme.radius.small, Theme.stroke.hairline)
		lbl(row, "Kind", "label", "sky", U2.fromScale(0.65, 0.28), U2.fromScale(0.03, 0.06)).Text =
			cfg[3] -- device-check: ignore (row)
		local sub =
			lbl(row, "Sub", "body", "sky", U2.fromScale(0.65, 0.28), U2.fromScale(0.03, 0.36)) -- device-check: ignore (row)
		local best =
			lbl(row, "Best", "body", "sky", U2.fromScale(0.65, 0.28), U2.fromScale(0.03, 0.66)) -- device-check: ignore (row)
		local fn, on = cfg[5], cfg[5] ~= nil
		local bg, btn = if on then "accent" else "skyDeep", mk("TextButton", row, "Action")
		btn.Position, btn.Size, btn.Active, btn.AutoButtonColor =
			U2.fromScale(0.7, 0.16), U2.new(0.27, 0, 0, 44), on, on -- device-check: ignore (row)
		btn.BackgroundColor3, btn.TextColor3 = hex(tok[bg]), hex(Theme.textOn(tok, bg))
		btn.FontFace, btn.TextSize = Theme.font("label", rbx.Font, Enum), Theme.size("label", phone)
		btn.Text, btn.TextTransparency = if on then cfg[4] else T.soon, if on then 0 else 0.35
		box(btn, Theme.radius.small, Theme.stroke.regular)
		mk("UISizeConstraint", btn).MinSize = Vector2.new(44, 44)
		mk("UITextSizeConstraint", btn).MinTextSize = 14
		if on then
			local _ = d.motion and d.motion.press and d.motion.press(btn)
			local fire = function()
				local _ = cur and fn(cur[cfg[6]])
			end
			local _ = if d.tap then d.tap(btn, fire) else btn.Activated:Connect(fire)
		end
		return { row = row, sub = sub, best = best, btn = btn }
	end
	local kite = makeRow({ "DailyKite", 2, T.kite, T.play, d.onPlay, "level" })
	local track = makeRow({ "TrackOfTheDay", 3, T.track, T.race, d.onRace, "track" })
	-- The streak row: flame + day + today's claim or tomorrow's preview + the Claim button.
	local art = TicketArt.new(rbx, { theme = Theme, Font = rbx.Font, phone = phone })
	local streak = mk("Frame", root, "Streak")
	streak.Size, streak.BackgroundColor3, streak.LayoutOrder = U2.new(1, 0, 0, 56), hex(tok.sky), 4
	box(streak, Theme.radius.small, Theme.stroke.hairline)
	local flames = art.flame(streak)
	local flameBox = flames[1].Parent
	flameBox.AnchorPoint, flameBox.Position = Vector2.new(0, 0.5), U2.new(0.02, 0, 0.5, 0) -- device-check: ignore (row)
	local sday =
		lbl(streak, "Day", "label", "sky", U2.fromScale(0.32, 0.5), U2.fromScale(0.15, 0.08)) -- device-check: ignore (row)
	local snext =
		lbl(streak, "Next", "body", "sky", U2.fromScale(0.32, 0.44), U2.fromScale(0.15, 0.52)) -- device-check: ignore (row)
	local sbtn = mk("TextButton", streak, "Claim")
	sbtn.Position, sbtn.Size, sbtn.AutoButtonColor =
		U2.fromScale(0.7, 0.08), U2.new(0.27, 0, 0, 44), true -- device-check: ignore (row)
	sbtn.BackgroundColor3, sbtn.TextColor3 = hex(tok.accent), hex(Theme.textOn(tok, "accent"))
	sbtn.FontFace, sbtn.TextSize = Theme.font("label", rbx.Font, Enum), Theme.size("label", phone)
	sbtn.Text = T.claim
	box(sbtn, Theme.radius.small, Theme.stroke.regular)
	mk("UISizeConstraint", sbtn).MinSize = Vector2.new(44, 44)
	mk("UITextSizeConstraint", sbtn).MinTextSize = 14
	local _ = d.motion and d.motion.press and d.motion.press(sbtn)
	local lastView: any = nil
	local claimable = false
	local fire = function()
		if claimable and d.onClaim then
			d.onClaim()
		end
	end
	local _ = if d.tap then d.tap(sbtn, fire) else sbtn.Activated:Connect(fire)
	local api = { root = root, timer = timer, kite = kite, track = track, streakRow = streak }
	-- The StreakSync view: `day` is the claimable day when ready, else the days claimed.
	function api.streak(view: any)
		-- A ready view flips to claimed the moment the server pays (the day count is the same:
		-- `day` was the day being claimed, now the days claimed).
		local landed = lastView and lastView.ready and not view.ready
		lastView = view
		local day, rewards = view.day or 0, view.rewards or {}
		sday.Text = string.format(T.streak, math.max(1, day))
		local shorten = d.abbreviate or tostring
		claimable = view.ready == true
		sbtn.Text, sbtn.TextTransparency =
			if claimable then T.claim else T.claimed, if claimable then 0 else 0.35
		sbtn.Active = claimable
		if claimable then
			snext.Text = string.format(T.today, shorten(view.reward or 0))
		else
			local nextReward = #rewards > 0 and rewards[day % #rewards + 1] or nil
			snext.Text = if nextReward then string.format(T.tomorrow, shorten(nextReward)) else ""
		end
		art.light(flames, view.freezes == nil or (view.freezes or 0) > 0)
		if landed and d.motion then -- the claim landed: row slam + a flicker on the flame
			d.motion.scale(streak, "slam")
			d.motion.scale(flameBox, "pulse")
		end
	end
	function api.sync(now: number, opts: any?)
		local o = opts or {}
		cur = Daily.pick(o.day or Daily.dayKey(now), o.unlocked or d.unlocked, o.raceLevel)
		local lv = cur.level
		kite.sub.Text = string.format(T.lvl, lv.n, names[lv.type] or lv.type)
		kite.best.Text, track.sub.Text = Daily.line(o.kiteBest), cur.track.name
		track.best.Text = Daily.line(o.trackBest)
		timer.Text = string.format(T.reset, Daily.clock(Daily.resetAt(now)))
	end
	return api
end
function DailyCard.mount(env: any, o: { card: any, list: any, dev: any? })
	local RS = game:GetService("ReplicatedStorage")
	local opts = { rbx = env.rbx, motion = env.motion, parent = o.list } :: any
	opts.phone = o.dev and o.dev.smallScreen
	opts.Theme = require(RS.Simulator.Theme) :: any
	opts.DailyPick = require(RS.Simulator.DailyPick) :: any
	opts.list = require(RS.Simulator.MinigameList) :: any
	opts.onRace = function() -- GoMinigame intent; Daily Kite Play stays stubbed until Atlas E2/E6
		local r = RS:WaitForChild("Remotes"):FindFirstChild("GoMinigame") :: RemoteEvent?
		if r then
			r:FireServer("race")
			o.card.Visible = false
		end
	end
	local remotes = RS:WaitForChild("Remotes")
	opts.abbreviate = (require(RS.Simulator.Rules) :: any).abbreviate
	opts.onClaim = function() -- the streak claim intent; the server decides and pays
		local c = remotes:FindFirstChild("ClaimStreak") :: RemoteEvent?
		if c then
			c:FireServer()
		end
	end
	local card = DailyCard.new(opts)
	card.root.LayoutOrder = 0
	card.sync(workspace:GetServerTimeNow())
	local sync = remotes:FindFirstChild("StreakSync") :: RemoteEvent?
	if sync then -- the streak row's views; absent where liveops has no streak
		sync.OnClientEvent:Connect(function(view)
			card.streak(view)
		end)
	end
	task.spawn(function()
		while task.wait(1) do
			local _ = o.card.Visible and card.sync(workspace:GetServerTimeNow())
		end
	end)
	return card
end
return table.freeze(DailyCard)
